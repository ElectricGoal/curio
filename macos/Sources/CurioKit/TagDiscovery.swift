import Foundation

/// Tags found in an album from an open vocabulary (`TagVocabulary`), rather than
/// the fixed `Labels.tags`. Prototype: measured headless, not used by the app.
///
/// Clean Up never sees these words: it stays scored against the frozen
/// `Labels.tags + Labels.junk` by `Curation`, so discovery cannot move a photo
/// in or out of a Clean Up group.
public struct TagDiscovery: Sendable {
  public struct Rule: Sendable, Equatable {
    /// A word applies when it is among an image's best `perImage` (after synonyms vote together)…
    public var perImage = 3
    /// …and beats the best word outside them by this cosine (0.01 is 2.7× the odds at CLIP's
    /// logit scale of 100, as in `Curation`). Measured at 0.005–0.02, any lead cost recall
    /// without raising precision on MobileCLIP-S4, so the album-wide vote below does the filtering.
    public var lead: Float = 0
    /// Words whose prompts are at least this similar, once the vocabulary's shared direction
    /// ("a photo of …") is removed, count as one tag. Measured on both models: true synonyms
    /// (dogs/puppies, boats/sailboats) score 0.6–0.85, neighbours (dogs/cats, cars/trucks) under 0.5.
    public var synonymSimilarity: Float = 0.6
    /// A tag must be won by this many images…
    public var minimumImages = 3
    /// …and by this share of the album, so big albums are not flooded with rare words.
    public var minimumShare = 0.005
    /// Most tags offered for one album, most images first. At 40, whole subjects that split
    /// into many specific words (food, people) fell off the list.
    public var maximumTags = 80
    /// Images scored per block: memory is `chunkRows × words` cosines, whatever the album size.
    public var chunkRows = 1024

    public init() {}
  }

  public struct Tag: Sendable, Equatable {
    /// The shown word: the first of its synonyms in vocabulary order.
    public let name: String
    /// Every word that voted for it.
    public let words: [String]
    /// Images it applies to.
    public let count: Int
  }

  /// Kept tags, most images first.
  public let tags: [Tag]
  /// For each image row, indices into `tags`, best first.
  public let tagsByRow: [[Int]]

  /// Groups of near-identical words, by index. A word joins the first group whose
  /// leader it matches; leaders only, so chains of loose matches do not snowball.
  static func synonymGroups(_ raw: [[Float]], similarity: Float) -> [[Int]] {
    // Raw prompt vectors all look alike (cosine 0.6–0.9 for any two words): compare what differs.
    let sum = raw.reduce([Float](repeating: 0, count: raw.first?.count ?? 0)) { zip($0, $1).map(+) }
    let vectors = raw.map { VectorMath.normalized(zip($0, sum).map { $0 - $1 / Float(raw.count) }) }
    var groups: [[Int]] = []
    for (index, vector) in vectors.enumerated() {
      if let group = groups.firstIndex(where: { VectorMath.dot(vectors[$0[0]], vector) >= similarity }) {
        groups[group].append(index)
      } else {
        groups.append([index])
      }
    }
    return groups
  }

  /// - Parameters:
  ///   - matrix: image vectors, `rows × dimension`, as in `IndexSnapshot`.
  ///   - words: the vocabulary, with `vectors` its prompts' unit text vectors.
  public init(
    matrix: [Float], rows: Int, dimension: Int, words: [String], vectors: [[Float]], rule: Rule = Rule()
  ) {
    precondition(words.count == vectors.count && matrix.count == rows * dimension)
    let groups = Self.synonymGroups(vectors, similarity: rule.synonymSimilarity)
    let groupOf = groups.enumerated().reduce(into: [Int](repeating: 0, count: words.count)) { result, group in
      for word in group.element { result[word] = group.offset }
    }
    let wordColumns = VectorMath.transposed(vectors.flatMap { $0 }, rows: words.count, dimension: dimension)
    // At least one word is left to lead over, even with a tiny vocabulary.
    let keep = max(0, min(rule.perImage, groups.count - 1))
    // Only each image's winning groups are kept: memory grows by `perImage` ints per image.
    var winners = [[Int]](repeating: [], count: rows)
    var best = [Float](repeating: 0, count: groups.count)
    for start in stride(from: 0, to: rows, by: max(1, rule.chunkRows)) {
      let count = min(rule.chunkRows, rows - start)
      let block = VectorMath.scores(
        matrix: matrix, transposed: wordColumns, rows: words.count, dimension: dimension,
        blockStart: start, blockCount: count)
      for row in 0..<count {
        // Synonyms vote together: a group scores as its best word.
        for group in best.indices { best[group] = -.infinity }
        let offset = row * words.count
        for word in 0..<words.count { best[groupOf[word]] = max(best[groupOf[word]], block[offset + word]) }
        // The best `keep + 1` groups, by insertion: `keep` is tiny.
        var top: [(group: Int, score: Float)] = []
        for (group, score) in best.enumerated() where top.count <= keep || score > top[keep].score {
          let at = top.firstIndex { score > $0.score } ?? top.count
          top.insert((group, score), at: at)
          if top.count > keep + 1 { top.removeLast() }
        }
        let next = top.count > keep ? top[keep].score : -.infinity
        winners[start + row] = top.prefix(keep).filter { $0.score - next >= rule.lead }.map(\.group)
      }
    }
    var counts = [Int](repeating: 0, count: groups.count)
    for row in winners { for group in row { counts[group] += 1 } }
    let minimum = max(rule.minimumImages, Int((rule.minimumShare * Double(rows)).rounded(.up)))
    let kept = counts.indices.filter { counts[$0] >= minimum }
      .sorted { (counts[$0], $1) > (counts[$1], $0) }.prefix(rule.maximumTags)
    let position = Dictionary(uniqueKeysWithValues: kept.enumerated().map { ($0.element, $0.offset) })
    tags = kept.map { Tag(name: words[groups[$0][0]], words: groups[$0].map { words[$0] }, count: counts[$0]) }
    tagsByRow = winners.map { $0.compactMap { position[$0] } }
  }
}
