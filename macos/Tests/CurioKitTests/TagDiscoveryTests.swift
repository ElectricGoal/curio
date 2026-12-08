import XCTest

@testable import CurioKit

final class TagDiscoveryTests: XCTestCase {
  /// A unit vector along `axes` (weights) in `dimension` dimensions.
  private func vector(_ axes: [Int: Float], dimension: Int = 8) -> [Float] {
    VectorMath.normalized((0..<dimension).map { axes[$0] ?? 0 })
  }

  private func discover(
    _ images: [[Float]], words: [String], vectors: [[Float]], parents: [String: String] = [:],
    covered: Set<String> = [], rule: TagDiscovery.Rule = .init()
  ) -> TagDiscovery {
    TagDiscovery(
      matrix: images.flatMap { $0 }, rows: images.count, dimension: images[0].count, words: words,
      vectors: vectors, parents: parents, covered: covered, rule: rule)
  }

  private var loose: TagDiscovery.Rule {
    var rule = TagDiscovery.Rule()
    rule.minimumImages = 1
    rule.minimumShare = 0
    rule.lead = 0.01  // so words an image does not resemble at all stay off it
    return rule
  }

  func testATagNeedsAClearLeadOverTheWordsBehindIt() {
    let words = ["beaches", "dogs", "cats", "cars", "trees"]
    let vectors = (0..<5).map { vector([$0: 1]) }
    let clear = vector([0: 1, 1: 0.1, 2: 0.1, 3: 0.1, 4: 0.1])
    let even = vector([0: 1, 1: 1, 2: 1, 3: 1, 4: 1])
    var rule = loose
    let found = discover([clear, even], words: words, vectors: vectors, rule: rule)
    XCTAssertEqual(found.tagsByRow[0].map { found.tags[$0].name }, ["beaches"])
    XCTAssertEqual(found.tagsByRow[1], [], "five words tied: none is clearly ahead")
    rule.lead = 0
    XCTAssertEqual(discover([clear], words: words, vectors: vectors, rule: rule).tagsByRow[0].count, 3, "rank alone")
  }

  func testNearIdenticalWordsVoteAsOneTag() {
    let dogs = vector([0: 1])
    let puppies = vector([0: 1, 5: 0.2])
    let words = ["dogs", "puppies", "cats", "cars", "trees"]
    let vectors = [dogs, puppies, vector([1: 1]), vector([2: 1]), vector([3: 1])]
    let image = vector([0: 1, 1: 0.9, 5: 0.1])
    let found = discover([image], words: words, vectors: vectors, rule: loose)
    XCTAssertEqual(found.tags.map(\.name).sorted(), ["cats", "dogs"])
    XCTAssertEqual(found.tags.first { $0.name == "dogs" }?.words, ["dogs", "puppies"])
    var apart = loose
    apart.synonymSimilarity = 1.01
    XCTAssertEqual(discover([image], words: words, vectors: vectors, rule: apart).tags.map(\.name).sorted(), ["cats", "dogs", "puppies"])
  }

  /// Additive: a word under a built-in tag, or nearly the same as one, feeds nothing new.
  func testBuiltInTagsOwnTheirSubjects() {
    let words = ["pasta", "meals", "boats", "trees", "cars", "Food"]
    let food = vector([0: 1])
    let vectors = [
      vector([0: 1, 5: 0.5]), vector([0: 1, 6: 0.05]), vector([1: 1]), vector([2: 1]), vector([3: 1]), food,
    ]
    let images = [vector([0: 1, 5: 0.6]), vector([0: 1, 6: 0.1]), vector([1: 1, 0: 0.3])]
    let found = discover(
      images, words: words, vectors: vectors, parents: ["pasta": "Food"], covered: ["Food"], rule: loose)
    XCTAssertEqual(found.tags.map(\.name), ["boats"], "pasta rolls up to Food; meals is a near-synonym of it")
    XCTAssertEqual(found.tagsByRow[0], [])
    XCTAssertEqual(found.tagsByRow[1], [])
    let alone = discover(images, words: words, vectors: vectors, rule: loose)
    XCTAssert(alone.tags.contains { $0.name == "pasta" }, "without the built-in, pasta would be offered")
  }

  func testWordsRollUpToTheirParent() {
    // "shoes" itself is not scored (as in a thinned vocabulary): its children still vote for it.
    let words = ["sneakers", "boots", "cats", "cars", "trees"]
    let vectors = [vector([0: 1]), vector([0: 1, 5: 1]), vector([1: 1]), vector([2: 1]), vector([3: 1])]
    let images = [vector([0: 1]), vector([0: 1, 5: 1])]
    let found = discover(
      images, words: words, vectors: vectors, parents: ["sneakers": "shoes", "boots": "shoes"], rule: loose)
    XCTAssertEqual(found.tags.map(\.name), ["shoes"])
    XCTAssertEqual(found.tags[0].words, ["sneakers", "boots"])
    XCTAssertEqual(found.tags[0].count, 2)
  }

  func testRareTagsArePrunedAndTheListIsCapped() {
    let words = ["beaches", "dogs", "cats"]
    let vectors = (0..<3).map { vector([$0: 1]) }
    let images = Array(repeating: vector([0: 1]), count: 5) + [vector([1: 1])]
    var rule = loose
    rule.minimumImages = 2
    XCTAssertEqual(discover(images, words: words, vectors: vectors, rule: rule).tags.map(\.name), ["beaches"])
    rule.minimumImages = 1
    rule.maximumTags = 1
    let capped = discover(images, words: words, vectors: vectors, rule: rule)
    XCTAssertEqual(capped.tags.map(\.name), ["beaches"], "most images first")
    XCTAssertEqual(capped.tagsByRow[5], [], "a pruned tag is not shown on its images")
  }

  func testBlockSizeDoesNotChangeTheResult() {
    let words = ["a", "b", "c", "d", "e", "f"]
    let vectors = (0..<6).map { vector([$0: 1, 7: 0.3]) }
    let images = (0..<50).map { vector([$0 % 6: 1, ($0 % 6 + 1 + $0 % 4) % 6: 0.5, 6: Float($0 % 5) / 10]) }
    var rule = loose
    rule.chunkRows = 1024
    let whole = discover(images, words: words, vectors: vectors, rule: rule)
    rule.chunkRows = 7
    let chunked = discover(images, words: words, vectors: vectors, rule: rule)
    XCTAssertEqual(whole.tags, chunked.tags)
    XCTAssertEqual(whole.tagsByRow, chunked.tagsByRow)
  }

  /// Clean Up is scored against the frozen built-in labels only. Were discovered
  /// words added to that softmax, they would take share from the clutter groups.
  func testDiscoveredTagsCannotChangeCleanUp() {
    let frozen = Labels.tags + Labels.junk
    let dimension = frozen.count + 2
    let labelVectors = frozen.indices.map { vector([$0: 1], dimension: dimension) }
    let screenshots = frozen.firstIndex { $0.name == "Screenshots" }!
    let image = vector([screenshots: 0.6, 0: 0.2], dimension: dimension)
    let path = "/shot.png"
    func cleanUp(_ labels: [CurationLabel], _ vectors: [[Float]]) -> [String: [String]] {
      let scores = PromptScores(
        paths: [path], prompts: labels.count,
        scores: VectorMath.scores(matrix: image, rows: 1, dimension: dimension, queries: vectors), model: "m")
      let curation = Curation(scores: scores, labels: labels)
      return Dictionary(uniqueKeysWithValues: Labels.junk.map { ($0.name, curation.paths(for: $0)) })
    }
    let before = cleanUp(frozen, labelVectors)
    XCTAssertEqual(before["Screenshots"], [path])

    // Vocabulary words that look just like the clutter prompt, and win the image as tags.
    let words = ["screenshots", "user interfaces", "dogs"]
    let wordVectors = [labelVectors[screenshots], labelVectors[screenshots], vector([frozen.count: 1], dimension: dimension)]
    let found = discover([image], words: words, vectors: wordVectors, rule: loose)
    XCTAssertEqual(found.tags.map(\.name), ["screenshots"])
    XCTAssertEqual(cleanUp(frozen, labelVectors), before, "Clean Up is unchanged by discovery")

    // What freezing prevents: the same words competing inside Curation's softmax.
    let mixed = frozen + words.map { CurationLabel(name: $0, prompt: $0, kind: .tag) }
    XCTAssertEqual(cleanUp(mixed, labelVectors + wordVectors)["Screenshots"], [], "share split three ways")
  }

  func testVocabularyIsEverydayWordsWithoutRepeats() {
    let words = TagVocabulary.words
    XCTAssert((1000...2000).contains(words.count), "\(words.count) words")
    XCTAssertEqual(Set(words).count, words.count)
    XCTAssert(words.allSatisfy { !$0.isEmpty && $0 == $0.lowercased() })
    XCTAssertEqual(TagVocabulary.subset(every: 2).count, (words.count + 1) / 2)
    XCTAssertEqual(Labels.album(words[0]).prompt, "a photo of dogs")
    let builtIn = Set(Labels.tags.map(\.name))
    for (word, parent) in TagVocabulary.parents {
      XCTAssert(builtIn.contains(parent) || (words.contains(parent) && TagVocabulary.parents[parent] == nil), "\(word) > \(parent)")
    }
    XCTAssertEqual(TagVocabulary.parents["pasta"], "Food")
    for ambiguous in ["honey", "whiskey", "mittens"] { XCTAssertFalse(words.contains(ambiguous), ambiguous) }
  }

  /// Headless: prints the tags found for a folder.
  /// `CURIO_DISCOVER_FOLDER=<folder> [CURIO_DISCOVER_MODEL=clip-vit-b32] [CURIO_DISCOVER_EVERY=2]`.
  /// Indexes the folder first (writing its `.curio` index) with models from the checkout.
  func testPrintTagsForFolder() async throws {
    let environment = ProcessInfo.processInfo.environment
    guard let path = environment["CURIO_DISCOVER_FOLDER"] else { throw XCTSkip("set CURIO_DISCOVER_FOLDER to run") }
    let folder = URL(fileURLWithPath: path)
    let model = environment["CURIO_DISCOVER_MODEL"] ?? "mobileclip-s4"
    let every = Int(environment["CURIO_DISCOVER_EVERY"] ?? "1") ?? 1
    let root = environment["CURIO_DATA_ROOT"].map(URL.init(fileURLWithPath:)) ?? ModelFixtures.checkout
    let engine = NativeEngine(dataRoot: root)
    let existing = IndexStore.exists(in: folder) ? try IndexStore(url: IndexStore.location(in: folder)) : nil
    let rebuild = existing.map { $0.modelAlias != model } ?? false
    existing?.close()
    _ = try await engine.index(folder: folder, model: model, rebuild: rebuild, expected: nil) { _ in }
    let (found, paths) = try await engine.discoverTags(folder: folder, words: TagVocabulary.subset(every: every))
    print("Tags for \(folder.path) with \(model), \(TagVocabulary.subset(every: every).count) words:")
    for tag in found.tags { print("  \(tag.name) (\(tag.count))" + (tag.words.count > 1 ? " = \(tag.words.joined(separator: ", "))" : "")) }
    for (row, tags) in found.tagsByRow.enumerated() {
      print("  \((paths[row] as NSString).lastPathComponent): \(tags.map { found.tags[$0].name }.joined(separator: ", "))")
    }
  }
}
