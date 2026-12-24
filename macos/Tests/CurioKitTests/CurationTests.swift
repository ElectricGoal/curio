import XCTest

@testable import CurioKit

final class CurationTests: XCTestCase {
  private let beach = CurationLabel(name: "Beach", prompt: "beach", kind: .tag)
  private let food = CurationLabel(name: "Food", prompt: "food", kind: .tag)
  private let screenshot = CurationLabel(name: "Screenshots", prompt: "screen", kind: .junk)
  private let receipts = Labels.album("receipts")

  /// Rows of cosines in label order: beach, food, screenshot, receipts.
  private func curation(_ rows: [String: [Float]]) -> Curation {
    let paths = rows.keys.sorted()
    return Curation(
      scores: PromptScores(paths: paths, prompts: 4, scores: paths.flatMap { rows[$0]! }, model: "m"),
      labels: [beach, food, screenshot, receipts])
  }

  func testClearMatchesAreTaggedAndWeakOnesAreNot() {
    let result = curation([
      "/a.jpg": [0.30, 0.20, 0.10, 0.10],  // clearly a beach
      "/b.jpg": [0.25, 0.25, 0.10, 0.10],  // half beach, half food: both tags
      "/c.jpg": [0.10, 0.12, 0.35, 0.10],  // a screenshot
    ])
    XCTAssertEqual(result.tags(of: "/a.jpg"), [beach])
    XCTAssertEqual(Set(result.tags(of: "/b.jpg")), [beach, food])
    XCTAssertEqual(result.tags(of: "/c.jpg"), [], "clutter is not a tag")
    XCTAssertEqual(result.paths(for: screenshot), ["/c.jpg"])
    XCTAssertEqual(result.paths(for: beach).first, "/a.jpg", "best match first")
    XCTAssertEqual(result.imageCount, 3)
  }

  func testExampleSearchesComeFromWhatTheFolderHolds() {
    let result = curation([
      "/a.jpg": [0.30, 0.20, 0.10, 0.10],  // beach
      "/b.jpg": [0.25, 0.25, 0.10, 0.10],  // beach and food
      "/c.jpg": [0.10, 0.12, 0.35, 0.10],  // screenshot
    ])
    XCTAssertEqual(
      Labels.examples(for: result), ["a quiet beach", "a plate of food", "screenshots"],
      "most common label first; nothing this folder has none of")
    XCTAssertEqual(Labels.examples(for: result, limit: 1), ["a quiet beach"])
    XCTAssertEqual(Labels.examples(for: nil), Labels.defaultExamples, "before the folder is labelled")
    XCTAssertEqual(Labels.examples(for: curation([:])), Labels.defaultExamples, "and when nothing is")
  }

  func testEveryTagHasAnExampleSearch() {
    for tag in Labels.tags { XCTAssertNotNil(Labels.exampleSearches[tag.name], tag.name) }
    let known = Set((Labels.tags + Labels.junk).map(\.name))
    XCTAssertEqual(Set(Labels.exampleSearches.keys).subtracting(known), [], "no example for a label that is gone")
  }

  func testClutterNeedsToBeTheClearBestLabel() {
    let result = curation(["/x.jpg": [0.30, 0.10, 0.299, 0.10]])
    XCTAssertEqual(result.paths(for: screenshot), [], "a beach that looks a bit like a screen is kept")
  }

  func testAlbumsTakeImagesTheyMatchAboutAsWellAsTheBestLabel() {
    let result = curation([
      "/receipt.jpg": [0.10, 0.20, 0.25, 0.30],
      "/close.jpg": [0.10, 0.10, 0.25, 0.245],
      "/beach.jpg": [0.30, 0.10, 0.10, 0.15],
    ])
    XCTAssertEqual(result.paths(for: receipts), ["/receipt.jpg", "/close.jpg"])
  }

  func testUserTagsNeverChangeClutterOrBuiltInTags() {
    let rows: [String: [Float]] = [
      "/shot.jpg": [0.10, 0.12, 0.35], "/beach.jpg": [0.30, 0.10, 0.10], "/mixed.jpg": [0.25, 0.10, 0.24],
    ]
    let paths = rows.keys.sorted()
    let builtIn = [beach, food, screenshot]
    let before = Curation(
      scores: PromptScores(paths: paths, prompts: 3, scores: paths.flatMap { rows[$0]! }, model: "m"),
      labels: builtIn)
    // A user's tag matching the clutter better than the clutter label itself.
    let tag = Labels.album("screens", name: "Renamed", id: "album:stable")
    let after = Curation(
      scores: PromptScores(paths: paths, prompts: 4, scores: paths.flatMap { rows[$0]! + [0.5] }, model: "m"),
      labels: builtIn + [tag])
    XCTAssertEqual(after.paths(for: screenshot), before.paths(for: screenshot))
    XCTAssertEqual(after.tagsByPath, before.tagsByPath)
    XCTAssertEqual(after.paths(for: tag), paths)
  }

  func testRemovingDropsFilesEverywhere() {
    let result = curation(["/a.jpg": [0.30, 0.20, 0.10, 0.10]]).removing(["/a.jpg"])
    XCTAssertEqual(result.paths(for: beach), [])
    XCTAssertEqual(result.tags(of: "/a.jpg"), [])
  }

  func testAlbumsArePhrasedTheWayTheModelMatchesBest() {
    XCTAssertEqual(Labels.album("flowers").prompt, "a photo of flowers")
    XCTAssertEqual(Labels.album("A dog on a sofa").prompt, "A dog on a sofa")
  }

  func testRefinementParsing() {
    let refinement = SearchRefinement(parsing: " at night, -people , without cars, no snow,, ")
    XCTAssertEqual(refinement.adding, ["at night"])
    XCTAssertEqual(refinement.removing, ["people", "cars", "snow"])
    XCTAssertEqual(refinement.summary, "+ at night − people − cars − snow")
    XCTAssertTrue(SearchRefinement(parsing: " , - ").isEmpty)
  }

  func testScoresAgainstSeveralQueries() {
    // Two rows, two queries: each row's dot product with each query.
    let scores = VectorMath.scores(
      matrix: [1, 0, 0, 1], rows: 2, dimension: 2, queries: [[1, 0], [0.6, 0.8]])
    XCTAssertEqual(scores, [1, 0.6, 0, 0.8])
  }

  func testSimilarShotsKeepTheBestLookingButResavesKeepTheLargest() {
    let size: (String) -> Int64 = { ["burst1.jpg": 90, "burst2.jpg": 50, "big.jpg": 90, "small.jpg": 10][$0] ?? 0 }
    let quality: (String) -> Float? = { ["burst1.jpg": 0.01, "burst2.jpg": 0.05, "big.jpg": 0, "small.jpg": 1][$0] }
    let groups = DuplicateFinder.groups(
      identical: [], near: [(paths: ["burst1.jpg", "burst2.jpg"], similarity: 0.95), (paths: ["big.jpg", "small.jpg"], similarity: 0.99)],
      size: size, quality: quality)
    let burst = groups.first { $0.duplicates.contains("burst1.jpg") || $0.keeper == "burst1.jpg" }!
    XCTAssertEqual(burst.keeper, "burst2.jpg")
    XCTAssertTrue(burst.isBestShot)
    let resave = groups.first { $0.keeper == "big.jpg" || $0.keeper == "small.jpg" }!
    XCTAssertEqual(resave.keeper, "big.jpg", "a re-save keeps the largest file")
    XCTAssertFalse(resave.isBestShot)
  }
}
