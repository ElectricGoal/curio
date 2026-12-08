import Foundation

/// Tags found in an album from an open vocabulary (`TagVocabulary`), offered only for
/// subjects the built-in `Labels.tags` do not cover. Prototype: measured headless, not
/// used by the app.
///
/// Additive: the built-in tags score alongside the vocabulary and own their subjects.
/// A word rolled up under one (pasta → Food), or whose meaning is nearly the same as
/// one, never becomes a discovered tag. Clean Up never sees these words: it stays scored
/// against the frozen `Labels.tags + Labels.junk` by `Curation`, so discovery cannot
/// move a photo in or out of a Clean Up group.
public struct TagDiscovery: Sendable {
  public struct Rule: Sendable, Equatable {
    /// A subject applies when it is among an image's best `perImage` (after roll-up and synonyms)…
    public var perImage = 3
    /// …and beats the best subject outside them by this cosine (0.01 is 2.7× the odds at CLIP's
    /// logit scale of 100, as in `Curation`). Measured at 0.005–0.02, any lead cost recall
    /// without raising precision on MobileCLIP-S4, so the album-wide vote below does the filtering.
    public var lead: Float = 0
    /// Subjects whose prompts are at least this similar, once the vocabulary's shared direction
    /// ("a photo of …") is removed, count as one. Measured on both models: true synonyms
    /// (dogs/puppies, boats/sailboats) score 0.6–0.85, neighbours (dogs/cats, cars/trucks) under 0.5.
    public var synonymSimilarity: Float = 0.6
    /// A tag must be won by this many images…
    public var minimumImages = 3
    /// …and by this share of the album, so big albums are not flooded with rare words.
    public var minimumShare = 0.005
    /// Most tags offered for one album, most images first.
    public var maximumTags = 80
    /// Images scored per block: memory is `chunkRows × words` cosines, whatever the album size.
    public var chunkRows = 1024

    public init() {}
  }

  public struct Tag: Sendable, Equatable {
    /// The shown word: the parent the words rolled up to.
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

  /// What to score: the vocabulary, phrased like smart albums, then the built-in tags with
  /// their own prompts. `covered` names the built-in ones.
  public static func inputs(words: [String]) -> (words: [String], prompts: [String], covered: Set<String>) {
    (words + Labels.tags.map(\.name), words.map { Labels.album($0).prompt } + Labels.tags.map(\.prompt),
     Set(Labels.tags.map(\.name)))
  }

  /// Groups of near-identical vectors, by index. A vector joins the first group whose
  /// leader it matches; leaders only, so chains of loose matches do not snowball.
  static func synonymGroups(_ vectors: [[Float]], similarity: Float) -> [[Int]] {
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
  ///   - words: what is scored, with `vectors` their prompts' unit text vectors.
  ///   - parents: a word's parent, if it rolls up (`TagVocabulary.parents`).
  ///   - covered: subjects the built-in tags own; they compete but are never offered.
  public init(
    matrix: [Float], rows: Int, dimension: Int, words: [String], vectors: [[Float]],
    parents: [String: String] = [:], covered: Set<String> = [], rule: Rule = Rule()
  ) {
    precondition(words.count == vectors.count && matrix.count == rows * dimension)
    // Roll-up: each word votes for its parent, represented by the parent's own vector when scored.
    let index = Dictionary(words.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
    var subjects: [String] = []
    var subjectIndex: [String: Int] = [:]
    var representative: [Int] = []
    let subjectOf = words.enumerated().map { word, name -> Int in
      let subject = parents[name] ?? name
      if let known = subjectIndex[subject] { return known }
      subjectIndex[subject] = subjects.count
      subjects.append(subject)
      representative.append(index[subject] ?? word)
      return subjects.count - 1
    }
    // Built-in subjects lead, so a near-synonym of one joins it instead of becoming a tag.
    let order = subjects.indices.filter { covered.contains(subjects[$0]) }
      + subjects.indices.filter { !covered.contains(subjects[$0]) }
    // Raw prompt vectors all look alike (cosine 0.6–0.9 for any two words): compare what differs.
    let sum = vectors.reduce([Float](repeating: 0, count: dimension)) { zip($0, $1).map(+) }
    let centred = order.map { subject in
      VectorMath.normalized(zip(vectors[representative[subject]], sum).map { $0 - $1 / Float(vectors.count) })
    }
    let groups = Self.synonymGroups(centred, similarity: rule.synonymSimilarity).map { $0.map { order[$0] } }
    var groupOfSubject = [Int](repeating: 0, count: subjects.count)
    for (group, members) in groups.enumerated() { for subject in members { groupOfSubject[subject] = group } }
    let groupOf = subjectOf.map { groupOfSubject[$0] }
    let isCovered = groups.map { covered.contains(subjects[$0[0]]) }

    let wordColumns = VectorMath.transposed(vectors.flatMap { $0 }, rows: words.count, dimension: dimension)
    // At least one subject is left to lead over, even with a tiny vocabulary.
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
        // A subject scores as its best word.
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
        // Built-in subjects keep their rank but are the built-in tags' to show.
        winners[start + row] = top.prefix(keep)
          .filter { $0.score - next >= rule.lead && !isCovered[$0.group] }.map(\.group)
      }
    }
    var counts = [Int](repeating: 0, count: groups.count)
    for row in winners { for group in row { counts[group] += 1 } }
    let minimum = max(rule.minimumImages, Int((rule.minimumShare * Double(rows)).rounded(.up)))
    let kept = counts.indices.filter { counts[$0] >= minimum }
      .sorted { (counts[$0], $1) > (counts[$1], $0) }.prefix(rule.maximumTags)
    let position = Dictionary(uniqueKeysWithValues: kept.enumerated().map { ($0.element, $0.offset) })
    tags = kept.map { group in
      Tag(
        name: subjects[groups[group][0]],
        words: words.indices.filter { groupOf[$0] == group }.map { words[$0] }, count: counts[group])
    }
    tagsByRow = winners.map { $0.compactMap { position[$0] } }
  }
}
