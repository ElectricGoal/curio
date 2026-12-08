import CurioKit
import XCTest

@testable import Curio

/// The user's own tags: they change what the tag row shows, never Clean Up.
@MainActor
final class StudioTagTests: XCTestCase {
  private var folder: URL!
  private var engine: FakeEngine!
  private func path(_ name: String) -> String { folder.appendingPathComponent(name).path }

  override func setUp() async throws {
    folder = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
      .appendingPathComponent("curio-" + UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let names = ["shot.jpg", "beach.jpg", "receipt.jpg", "mixed.jpg"]
    for name in names { try Data("x".utf8).write(to: folder.appendingPathComponent(name)) }
    engine = FakeEngine()
    engine.status = .success(
      IndexStatus(
        indexed: true, total: 3, count: 3, pending: 0, missing: 0, unreadable: 0, model: "clip-vit-b32",
        modelName: "Some Model", modelAvailable: true, updatedAt: 1))
    engine.paths = names.map(path)
    let screenshot = Labels.junk[0].prompt, receipt = Labels.junk[3].prompt, beach = Labels.tags[0].prompt
    let shot = path("shot.jpg"), beachPhoto = path("beach.jpg"), mixed = path("mixed.jpg")
    engine.cosine = { path, prompt in
      switch (path, prompt) {
      case (shot, screenshot), (beachPhoto, beach): return 0.35
      // Barely more beach than screen: clutter only if Beach stopped competing.
      case (mixed, beach): return 0.305
      case (mixed, screenshot): return 0.30
      case (_, receipt) where path.hasSuffix("receipt.jpg"): return 0.33
      // Any user tag fits every image as well as its best label: it takes them all.
      case (_, let prompt) where prompt.hasPrefix("a photo of my"): return 0.4
      default: return 0.1
      }
    }
    Studio.completionHold = .milliseconds(10)
  }

  override func tearDown() async throws {
    Studio.completionHold = .milliseconds(600)
    try? FileManager.default.removeItem(at: folder)
  }

  private func wait(_ what: String, until condition: () -> Bool) async throws {
    let deadline = Date().addingTimeInterval(10)
    while !condition() {
      guard Date() < deadline else { return XCTFail("timed out waiting for \(what)") }
      try await Task.sleep(for: .milliseconds(10))
    }
  }

  private func studio() async throws -> Studio {
    let studio = Studio(
      dataRoot: folder, preferencesURL: folder.appendingPathComponent(".prefs.json"), engine: engine)
    studio.open(folder)
    try await wait("the folder to be sorted") { studio.curation != nil && !studio.isCurating }
    return studio
  }

  /// Sorts the folder again with the current labels, as the app does after the index changes.
  private func relabel(_ studio: Studio) async throws {
    studio.refreshCuration()
    try await wait("re-labelling") { !studio.isCurating }
  }

  private func cleanUp(_ studio: Studio) -> [String: [String]] {
    Dictionary(uniqueKeysWithValues: studio.junkGroups.map { ($0.label.id, $0.photos.map(\.path).sorted()) })
  }

  func testAddingHidingAndRenamingTagsLeavesCleanUpAsItWasAndClearsItsSelection() async throws {
    let studio = try await studio()
    let before = cleanUp(studio)
    XCTAssertEqual(before["junk:Screenshots"], [path("shot.jpg")])
    XCTAssertEqual(before["junk:Receipts"], [path("receipt.jpg")])
    XCTAssertTrue(studio.junkSelection.isEmpty, "Clean Up preselects nothing")

    studio.toggleJunk(studio.junkGroups[0].photos[0])
    studio.addTag(name: "Mine", description: "my things")
    XCTAssertTrue(studio.junkSelection.isEmpty, "a tag change clears the Clean Up selection")
    try await wait("the tag to fill") { studio.tagEntries.first { $0.name == "Mine" }?.count == 4 }
    XCTAssertEqual(cleanUp(studio), before)

    let mine = try XCTUnwrap(studio.tagEntries.first { $0.isUser }).label
    let beach = try XCTUnwrap(studio.tagEntries.first { $0.name == "Beach" }).label
    for change in [
      { studio.setTag(beach, hidden: true) }, { studio.setTag(mine, hidden: true) },
      { studio.renameTag(beach, to: "Seaside") }, { studio.renameTag(mine, to: "Stuff") },
      { studio.setTag(beach, pinned: true) },
    ] {
      studio.toggleJunk(studio.junkGroups[0].photos[0])
      change()
      XCTAssertTrue(studio.junkSelection.isEmpty)
      try await relabel(studio)
      XCTAssertEqual(cleanUp(studio), before)
    }
    XCTAssertEqual(studio.curationLabels.filter { $0.kind != .album }, Labels.tags + Labels.junk)
  }

  func testRenamingAUserTagKeepsItsDescriptionPhotosAndSelection() async throws {
    let studio = try await studio()
    studio.addTag(name: "Mine", description: "my things")
    try await wait("the tag to open") { studio.results?.title == "Mine" }
    let label = try XCTUnwrap(studio.results?.label)

    studio.renameTag(label, to: "Stuff")
    let tag = try XCTUnwrap(studio.tagPreferences.first { $0.id == label.id })
    XCTAssertEqual(tag.name, "Stuff")
    XCTAssertEqual(tag.description, "my things")
    XCTAssertEqual(studio.results?.label?.id, label.id, "the chip stays selected")
    XCTAssertEqual(studio.results?.title, "Stuff")
    XCTAssertEqual(studio.results?.photos.count, 4)
    XCTAssertEqual(studio.tagEntries.first { $0.label.id == label.id }?.count, 4)

    // And after a relaunch.
    let reopened = try await self.studio()
    XCTAssertEqual(reopened.tagEntries.first { $0.label.id == label.id }?.name, "Stuff")
    XCTAssertEqual(reopened.tagEntries.first { $0.label.id == label.id }?.count, 4)
  }

  func testPinnedTagsComeFirstThenTheMostPhotosAndAnEmptyDescriptionUsesTheName() async throws {
    let studio = try await studio()
    studio.addTag(name: "my stuff")
    XCTAssertEqual(studio.tagPreferences.last?.description, "my stuff")
    try await wait("the tag to fill") { studio.tagEntries.first?.name == "my stuff" }
    XCTAssertEqual(studio.tagEntries.map(\.name), ["my stuff", "Beach"])
    studio.setTag(studio.tagEntries[1].label, pinned: true)
    XCTAssertEqual(studio.tagEntries.map(\.name), ["Beach", "my stuff"])
    let things = await studio.matchCount(for: "my things"), cars = await studio.matchCount(for: "cars")
    XCTAssertEqual(things, 4)
    XCTAssertEqual(cars, 0)
  }

  func testNamesAreUniqueAndAnExistingNameOpensThatTagWithoutToggling() async throws {
    let studio = try await studio()
    XCTAssertEqual(studio.tagNameProblem("beach"), "There is already a tag called Beach.")
    XCTAssertNil(studio.tagNameProblem("Mine"))
    studio.addTag(name: "Mine", description: "my things")
    try await wait("the tag to open") { studio.results?.title == "Mine" }
    let mine = try XCTUnwrap(studio.results?.label)
    XCTAssertEqual(studio.tagNameProblem("MINE"), "There is already a tag called Mine.")
    XCTAssertNil(studio.tagNameProblem("mine", except: mine.id), "renaming to its own name in another case is fine")

    studio.addTag(name: "mine")
    XCTAssertEqual(studio.results?.label?.id, mine.id, "adding it again keeps it selected")
    XCTAssertEqual(studio.tagPreferences.filter { $0.description != nil }.count, 1)
    studio.addTag(name: "BEACH")
    XCTAssertEqual(studio.results?.label?.id, "tag:Beach", "a built-in name opens the built-in tag")

    studio.renameTag(mine, to: "Beach")
    XCTAssertEqual(studio.displayName(of: mine), "Mine", "a taken name is refused")
    studio.renameTag(mine, to: String(repeating: "x", count: 60))
    XCTAssertEqual(studio.displayName(of: mine).count, Studio.tagNameLimit)
  }

  func testALegacyDuplicateNameCanBeKeptButNotTakenFromAnother() async throws {
    let studio = try await studio()
    // Older files could hold names that clash: two user tags in different case, and one equal to a built-in.
    studio.tagPreferences = [
      TagPreference(id: "album:a", name: "Beach", description: "sand"),
      TagPreference(id: "album:b", name: "beach", description: "waves"),
      TagPreference(id: "album:c", name: "Food", description: "dinner"),
    ]
    let a = try XCTUnwrap(studio.tagPreferences[0].label), c = try XCTUnwrap(studio.tagPreferences[2].label)
    XCTAssertNil(studio.tagNameProblem("Beach", except: a.id), "keeping its own name is fine")
    XCTAssertNil(studio.tagNameProblem("Food", except: c.id))
    XCTAssertEqual(studio.tagNameProblem("beach", except: a.id), "There is already a tag called beach.")

    studio.renameTag(a, to: "Beach")
    studio.editTagDescription(a, to: "sand and dunes")
    XCTAssertEqual(studio.tagPreferences.first { $0.id == a.id }?.description, "sand and dunes")
    studio.renameTag(a, to: "Food")
    XCTAssertEqual(studio.displayName(of: a), "Beach", "another tag's name is still refused")
  }

  func testALongSearchKeepsItsWholeTextAsTheDescription() async throws {
    let studio = try await studio()
    let search = String(repeating: "a", count: 39) + " " + String(repeating: "b", count: 20)
    XCTAssertEqual(search.count, 60)
    studio.query = "  " + search + " "
    studio.submitSearch()
    try await wait("the search") { studio.results?.kind == .text }
    studio.addSearchAsTag()
    let tag = try XCTUnwrap(studio.tagPreferences.last)
    XCTAssertEqual(tag.name, String(repeating: "a", count: 39), "cut at the limit, with no trailing space")
    XCTAssertEqual(tag.description, search)
  }

  func testHidingTheSelectedTagShowsAllPhotos() async throws {
    let studio = try await studio()
    let beach = try XCTUnwrap(studio.tagEntries.first { $0.name == "Beach" }).label
    studio.show(beach)
    XCTAssertEqual(studio.results?.label?.id, beach.id)
    studio.setTag(beach, hidden: true)
    XCTAssertNil(studio.results)
    studio.addTag(name: "beach")
    XCTAssertEqual(studio.results?.label?.id, beach.id, "adding a hidden tag's name brings it back")
    XCTAssertEqual(studio.tagEntries.first { $0.label.id == beach.id }?.hidden, false)
  }

  func testFortyUserTagsKeepToThreeRowsAndATagUnderMoreCanBeManaged() async throws {
    let studio = try await studio()
    for index in 1...40 { studio.addTag(name: "Mine \(index)", description: "cars \(index)") }
    try await wait("the tags to be sorted") { studio.tagEntries.count == 41 && !studio.isCurating }
    // 150-point chips in a 700-point row: four to a row, and the third keeps 400 points for the menus.
    let layout = { studio.tagRow(width: 700, chipWidth: { _ in 150 }, trailing: 400) }
    var row = layout()
    XCTAssertEqual(row.chips.count, 9, "three rows: 4 + 4 + 1, the last leaving room for the menus")
    XCTAssertEqual(row.chips.count + row.more.count, 41)
    XCTAssertEqual(
      studio.tagRow(width: 700, chipWidth: { _ in 150 }, trailing: 0).chips.count, 12, "no reserve: 4 + 4 + 4")
    XCTAssertEqual(studio.tagRow(width: 1400, chipWidth: { _ in 150 }, trailing: 400).chips.count, 22, "8 + 8 + 6")
    let newest = try XCTUnwrap(studio.tagEntries.first { $0.name == "Mine 40" })
    XCTAssertEqual(newest.count, 0, "it sorts last, so only being newest gives it a chip")
    XCTAssertTrue(row.chips.contains { $0.label.id == newest.label.id }, "the newest tag has a chip")
    XCTAssertEqual(studio.tagRow().chips.count, Studio.visibleTags, "before the width is known")

    // Everything a chip offers works on a tag under "N more".
    let mine = try XCTUnwrap(row.more.first { $0.isUser }).label
    studio.show(mine)
    XCTAssertEqual(studio.results?.label?.id, mine.id)
    XCTAssertTrue(layout().chips.contains { $0.label.id == mine.id }, "a tag being shown gets a chip")
    studio.renameTag(mine, to: "Renamed")
    studio.editTagDescription(mine, to: "boats")
    XCTAssertEqual(studio.tagPreferences.first { $0.id == mine.id }?.description, "boats")
    studio.clearSearch()
    studio.setTag(mine, pinned: true)
    XCTAssertEqual(layout().chips.first?.name, "Renamed", "pinned comes first")
    studio.setTag(mine, hidden: true)
    XCTAssertEqual(layout().hidden.map(\.name), ["Renamed"])
    studio.removeTag(mine)
    XCTAssertNil(studio.tagEntries.first { $0.label.id == mine.id })
    row = layout()
    XCTAssertEqual(row.chips.count + row.more.count, 40)
  }

  func testAddingALongNameWithoutAnIndexSaysItWasCut() {
    let studio = Studio(
      dataRoot: folder, preferencesURL: folder.appendingPathComponent(".prefs.json"), engine: engine)
    studio.addTag(name: String(repeating: "x", count: 50))
    XCTAssertEqual(studio.tagPreferences.last?.name.count, Studio.tagNameLimit)
    XCTAssertTrue(studio.status.hasSuffix("Names are cut at 40 characters."), studio.status)
  }

  func testATagWithNoPhotosSaysNothingMatchesUnlessPhotosAwaitIndexing() async throws {
    let studio = try await studio()
    let empty = studio.emptyTagState("cars")
    XCTAssertEqual(empty.title, "No matches")
    XCTAssertEqual(empty.message, "No photos in this album match “cars”.")
    XCTAssertFalse(empty.offersIndexing)

    studio.indexStatus = IndexStatus(
      indexed: true, total: 4, count: 3, pending: 1, missing: 0, unreadable: 0, model: "clip-vit-b32",
      modelName: "Some Model", modelAvailable: true, updatedAt: 1)
    XCTAssertTrue(studio.emptyTagState("cars").offersIndexing, "new photos may still match once indexed")
  }

  func testHiddenTagsAreCountedInWords() {
    XCTAssertEqual(Studio.hiddenTagsLabel(1), "1 hidden tag")
    XCTAssertEqual(Studio.hiddenTagsLabel(2), "2 hidden tags")
  }
}
