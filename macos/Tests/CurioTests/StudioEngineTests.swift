import Combine
import CurioKit
import XCTest

@testable import Curio

/// A scriptable search backend, so app behaviour can be tested without a model.
final class FakeEngine: SearchEngine, @unchecked Sendable {
  private let lock = NSLock()
  private var storedStatus: Result<IndexStatus, Error> = .success(FakeEngine.notIndexed)
  private var storedModels: [ModelInfo] = [FakeEngine.model("clip-vit-b32", installed: true)]
  private var storedIndexCalls: [(model: String, rebuild: Bool, expected: Int?)] = []
  private var storedSearches: [String] = []
  private var storedDecisions: [String: Double] = [:]
  private var storedLeads: [String: Float] = [:]
  private var storedLabelLeads: [String: Float] = [:]
  private var storedDecisionModels: [ModelInfo] = [FakeEngine.model("d1-2b", installed: true, isDefault: true)]
  /// What the stand-in model would say once asked; `decisionAnswers` holds what it has said.
  var decisionTruth: [String: Double] = [:]
  /// When set, asking waits until it is cancelled, like a long real run.
  var decidingRunsUntilCancelled = false
  private var storedDecisionRequests: [(paths: [String], questions: [String], asking: Bool)] = []
  private var storedDecisionModelsAsked: [String] = []
  var statusDelay: Duration?
  /// When set, an index call waits until it is cancelled, like a long real one.
  var indexRunsUntilCancelled = false
  /// While set, a download waits; it then fails if `downloadFails` is set.
  var holdDownload = false
  var downloadFails = false

  static let notIndexed = IndexStatus(
    indexed: false, total: 1, count: 0, pending: 1, missing: 0, unreadable: 0, model: nil,
    modelName: nil, modelAvailable: nil, updatedAt: nil)

  static func indexed(model: String = "clip-vit-b32", available: Bool = true, reason: String? = nil)
    -> IndexStatus
  {
    IndexStatus(
      indexed: true, total: 1, count: 1, pending: 0, missing: 0, unreadable: 0, model: model,
      modelName: "Some Model", modelAvailable: available, updatedAt: 1, rebuildReason: reason)
  }

  static func model(_ alias: String, installed: Bool, available: Bool = true, isDefault: Bool = false)
    -> ModelInfo
  {
    ModelInfo(
      alias: alias, id: alias, name: alias.uppercased(), family: "coreml", summary: "", isDefault: isDefault,
      installed: installed, available: available,
      availabilityMessage: available ? "" : "Not included in this copy of the app.", size: 0)
  }

  var status: Result<IndexStatus, Error> {
    get { lock.withLock { storedStatus } }
    set { lock.withLock { storedStatus = newValue } }
  }
  var modelList: [ModelInfo] {
    get { lock.withLock { storedModels } }
    set { lock.withLock { storedModels = newValue } }
  }
  var indexCalls: [(model: String, rebuild: Bool, expected: Int?)] { lock.withLock { storedIndexCalls } }
  var searches: [String] { lock.withLock { storedSearches } }

  func status(folder: URL) async throws -> IndexStatus {
    if let statusDelay { try? await Task.sleep(for: statusDelay) }
    return try status.get()
  }

  /// What the stand-in decision model says for each image path; unset paths are unanswered.
  var decisionAnswers: [String: Double] {
    get { lock.withLock { storedDecisions } }
    set { lock.withLock { storedDecisions = newValue } }
  }
  var decisionRequests: [(paths: [String], questions: [String], asking: Bool)] {
    lock.withLock { storedDecisionRequests }
  }
  var decisionList: [ModelInfo] {
    get { lock.withLock { storedDecisionModels } }
    set { lock.withLock { storedDecisionModels = newValue } }
  }

  /// The decision model each request named, in order.
  var decisionModelsAsked: [String] { lock.withLock { storedDecisionModelsAsked } }

  func decisions(
    folder: URL, model: String, paths: [String], questions: [String], asking: Bool,
    onProgress: @escaping ProgressHandler
  ) async throws -> DecisionScores {
    lock.withLock {
      storedDecisionRequests.append((paths, questions, asking))
      storedDecisionModelsAsked.append(model)
    }
    if asking {
      if decidingRunsUntilCancelled {
        // One answer lands, then the run is stopped: what it gave must be kept.
        if let first = paths.first, let truth = decisionTruth[first] { decisionAnswers[first] = truth }
        while !Task.isCancelled { try? await Task.sleep(for: .milliseconds(5)) }
        throw EngineError.cancelled
      }
      for path in paths { if let truth = decisionTruth[path] { decisionAnswers[path] = truth } }
    }
    let known = decisionAnswers
    var answers: [String: [Double?]] = [:]
    for path in paths {
      if let probability = known[path] {
        answers[path] = [Double?](repeating: probability, count: questions.count)
      }
    }
    return DecisionScores(
      model: "d1-2b", questions: questions, answers: answers,
      unanswered: paths.filter { known[$0] == nil })
  }

  func prepare(folder: URL) async throws {}

  func index(
    folder: URL, model: String, rebuild: Bool, expected: Int?,
    onProgress: @escaping ProgressHandler
  ) async throws -> IndexResponse {
    lock.withLock { storedIndexCalls.append((model, rebuild, expected)) }
    onProgress(EngineProgress(message: "Indexing images", current: 1, total: 4, unit: .images, fraction: 0.25, eta: 3, ceiling: 0.9))
    if indexRunsUntilCancelled {
      while !Task.isCancelled { try? await Task.sleep(for: .milliseconds(10)) }
      return IndexResponse(
        count: 1, added: 1, skipped: 0, removed: 0, remaining: 3, cancelled: true, model: model,
        modelName: "Some Model", seconds: 0.1)
    }
    status = .success(FakeEngine.indexed(model: model))
    return IndexResponse(
      count: 1, added: 1, skipped: 0, removed: 0, remaining: 0, cancelled: false, model: model,
      modelName: "Some Model", seconds: 0.1)
  }

  func search(folder: URL, text: String, limit: Int, onProgress: @escaping ProgressHandler)
    async throws -> SearchResponse
  {
    lock.withLock { storedSearches.append(text) }
    return SearchResponse(images: [], total: 0, model: "clip-vit-b32")
  }

  func search(
    folder: URL, similarTo imagePath: String, limit: Int, onProgress: @escaping ProgressHandler
  ) async throws -> SearchResponse {
    lock.withLock { storedImageSearches.append(imagePath) }
    return SearchResponse(images: [], total: 0, model: "clip-vit-b32")
  }

  /// The image each search by example was given.
  var imageSearches: [String] { lock.withLock { storedImageSearches } }
  private var storedImageSearches: [String] = []

  func search(
    folder: URL, similarTo imagePath: String, adding: [String], removing: [String], limit: Int,
    onProgress: @escaping ProgressHandler
  ) async throws -> SearchResponse {
    lock.withLock { storedImageSearches.append(imagePath) }
    lock.withLock { storedSearches.append((adding + removing.map { "-" + $0 }).joined(separator: ",")) }
    return SearchResponse(images: [], total: 0, model: "clip-vit-b32")
  }

  /// How well each image (absolute path) fits every step's description; unset, nothing is indexed.
  var descriptionLeads: [String: Float] {
    get { lock.withLock { storedLeads } }
    set { lock.withLock { storedLeads = newValue } }
  }

  /// How much better than the step each image fits `FilterRun.labels`; unset, they fit equally.
  var labelLeads: [String: Float] {
    get { lock.withLock { storedLabelLeads } }
    set { lock.withLock { storedLabelLeads = newValue } }
  }

  /// When set, the cosine of each image (absolute path) with each prompt, instead of `descriptionLeads`.
  var cosine: ((_ path: String, _ prompt: String) -> Float)?
  var paths: [String] = []

  func scores(folder: URL, prompts: [String]) async throws -> PromptScores {
    if let cosine {
      return PromptScores(
        paths: paths, prompts: prompts.count, scores: paths.flatMap { path in prompts.map { cosine(path, $0) } },
        model: "clip-vit-b32")
    }
    let leads = descriptionLeads
    let labelLeads = labelLeads
    let paths = leads.keys.sorted()
    // The first prompt is the baseline every step is compared with.
    let rows = paths.flatMap { path in
      [Float(0.2)]
        + prompts.dropFirst().map {
          0.2 + leads[path]! + (FilterRun.labels.contains($0) ? labelLeads[path] ?? 0 : 0)
        }
    }
    return PromptScores(paths: paths, prompts: prompts.count, scores: rows, model: "clip-vit-b32")
  }

  func duplicates(
    folder: URL, threshold: Double, exactOnly: Bool, onProgress: @escaping ProgressHandler
  ) async throws -> DuplicatesResponse {
    DuplicatesResponse(groups: duplicateGroups, redundant: 0, reclaimable: 0, threshold: threshold)
  }
  /// What checking another folder finds, and which folders were checked.
  var comparison = FolderComparison(new: [], present: [])
  var compared: [URL] { lock.withLock { storedCompared } }
  private var storedCompared: [URL] = []

  func compare(folder: URL, with other: URL, onProgress: @escaping ProgressHandler) async throws
    -> FolderComparison
  {
    lock.withLock { storedCompared.append(other) }
    return comparison
  }

  /// What a duplicate search finds.
  var duplicateGroups: [DuplicateGroup] = []

  func models() async throws -> ModelsResponse {
    ModelsResponse(models: modelList, storage: "/models", decision: decisionList)
  }

  func downloadModel(_ alias: String, onProgress: @escaping ProgressHandler) async throws
    -> ModelChange
  {
    while holdDownload {
      if Task.isCancelled { throw EngineError.cancelled }
      try? await Task.sleep(for: .milliseconds(10))
    }
    if downloadFails { throw EngineError.failed("The connection was lost.") }
    modelList = modelList.map { $0.alias == alias ? FakeEngine.model(alias, installed: true) : $0 }
    return ModelChange(model: alias, installed: true)
  }

  func deleteModel(_ alias: String) async throws -> ModelChange {
    ModelChange(model: alias, installed: false)
  }
}

/// How the app behaves around its engine: problems, model choices, rebuilds, pausing.
@MainActor
final class StudioEngineTests: XCTestCase {
  private var folder: URL!
  private var engine: FakeEngine!

  override func setUp() async throws {
    folder = FileManager.default.temporaryDirectory.appendingPathComponent("curio-" + UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try Data("x".utf8).write(to: folder.appendingPathComponent("a.jpg"))
    engine = FakeEngine()
    Studio.completionHold = .milliseconds(10)
  }

  override func tearDown() async throws {
    Studio.completionHold = .milliseconds(600)
    Studio.engineStartPatience = .seconds(5)
    try? FileManager.default.removeItem(at: folder)
  }

  private func studio(preferences: String? = nil) throws -> Studio {
    let url = folder.appendingPathComponent(".prefs.json")
    if let preferences { try Data(preferences.utf8).write(to: url) }
    return Studio(dataRoot: folder, preferencesURL: url, engine: engine)
  }

  private func wait(_ what: String, until condition: () -> Bool) async throws {
    let deadline = Date().addingTimeInterval(10)
    while !condition() {
      guard Date() < deadline else { return XCTFail("timed out waiting for \(what)") }
      try await Task.sleep(for: .milliseconds(10))
    }
  }

  // MARK: - First minute

  func testASampleAlbumIsMadeFromTheSystemsPicturesAndOpened() async throws {
    let pictures = folder.appendingPathComponent("system")
    try FileManager.default.createDirectory(at: pictures, withIntermediateDirectories: true)
    for name in ["one.heic", "two.heic", "notes.txt"] {
      try Data(name.utf8).write(to: pictures.appendingPathComponent(name))
    }
    let before = Studio.sampleSource
    Studio.sampleSource = pictures
    defer { Studio.sampleSource = before }
    let studio = try studio()
    XCTAssertTrue(studio.hasSamplePhotos)

    studio.addSampleAlbum()
    try await wait("the sample album to open") { studio.folder != nil && studio.library.count == 2 }

    XCTAssertEqual(studio.folder?.lastPathComponent, "Sample Photos")
    XCTAssertEqual(studio.albumFolders.count, 1)
    XCTAssertEqual(Set(studio.library.map(\.name)), ["one.heic", "two.heic"], "pictures only")

    // Asking again reuses the album and what was copied.
    studio.addSampleAlbum()
    try await Task.sleep(for: .milliseconds(200))
    XCTAssertEqual(studio.albumFolders.count, 1)
    XCTAssertEqual(studio.library.count, 2)
  }

  func testNoSampleAlbumIsOfferedWhereThereAreNoPictures() throws {
    let before = Studio.sampleSource
    Studio.sampleSource = folder.appendingPathComponent("missing")
    defer { Studio.sampleSource = before }
    XCTAssertFalse(try studio().hasSamplePhotos)
  }

  func testSearchingByPartOfAPhotoSearchesWithThatPartCutOut() async throws {
    let picture = folder.appendingPathComponent("room.png")
    let bitmap = try XCTUnwrap(
      NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: 40, pixelsHigh: 20, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
    try XCTUnwrap(bitmap.representation(using: .png, properties: [:])).write(to: picture)
    engine.status = .success(FakeEngine.indexed())
    let studio = try studio()
    studio.open(folder)
    try await wait("the index to be known") { studio.hasIndex && studio.library.count == 2 }
    let photo = try XCTUnwrap(studio.library.first { $0.name == "room.png" })

    studio.searchSimilar(toPartOf: photo, region: CGRect(x: 0.5, y: 0, width: 0.5, height: 1))
    try await wait("the search") { engine.imageSearches.count == 1 }

    let cut = try XCTUnwrap(engine.imageSearches.first)
    XCTAssertNotEqual(cut, picture.path, "the part, not the whole photo")
    XCTAssertEqual(NSImageRep(contentsOfFile: cut)?.pixelsWide, 20)
    XCTAssertEqual(studio.reference?.name, "Part of room.png")
    XCTAssertEqual(studio.reference?.path, cut, "typed words then refine the same part")

    // a.jpg is not a picture: said plainly, and the search on screen is left alone.
    let broken = try XCTUnwrap(studio.library.first { $0.name == "a.jpg" })
    studio.searchSimilar(toPartOf: broken, region: CGRect(x: 0, y: 0, width: 1, height: 1))
    XCTAssertEqual(studio.alert?.title, "That area could not be searched")
    XCTAssertEqual(studio.reference?.path, cut)
  }

  // MARK: - Checking another folder

  func testNewPhotosFromAnotherFolderAreCopiedIntoTheAlbumAndTheRestLeftAlone() async throws {
    let card = folder.deletingLastPathComponent().appendingPathComponent("card-" + UUID().uuidString)
    try FileManager.default.createDirectory(at: card, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: card) }
    func file(_ name: String) throws -> ImageRecord {
      let url = card.appendingPathComponent(name)
      try Data(name.utf8).write(to: url)
      return ImageRecord(path: url.path, name: name, size: 1, modified: 0)
    }
    engine.status = .success(FakeEngine.indexed())
    engine.comparison = FolderComparison(
      new: [try file("IMG_3.jpg"), try file("IMG_5.jpg")],
      present: [
        FolderComparison.Match(
          file: try file("IMG_1.jpg"), existing: folder.appendingPathComponent("a.jpg").path, isExact: true,
          similarity: 1)
      ])
    let studio = try studio()
    studio.open(folder)
    try await wait("the index to be known") { studio.hasIndex && studio.library.count == 1 }

    studio.checkFolder(card)
    try await wait("the check") { studio.folderCheck != nil && studio.activity == nil }
    XCTAssertEqual(engine.compared, [card])
    XCTAssertEqual(studio.status, "2 new · 1 already here")

    studio.copyNewPhotos()
    try await wait("the copy") { studio.library.count == 3 && studio.activity == nil }

    let inside = folder.appendingPathComponent(card.lastPathComponent)
    XCTAssertEqual(
      Set(try FileManager.default.contentsOfDirectory(atPath: inside.path)), ["IMG_3.jpg", "IMG_5.jpg"],
      "only the new ones, in a folder named after where they came from")
    XCTAssertTrue(FileManager.default.fileExists(atPath: card.appendingPathComponent("IMG_3.jpg").path), "copied, not moved")
    XCTAssertNil(studio.folderCheck, "nothing new is left to show")
  }

  func testAFolderCheckBelongsToTheAlbumItWasMadeFor() async throws {
    engine.status = .success(FakeEngine.indexed())
    let other = folder.appendingPathComponent("other")
    try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)
    try Data("x".utf8).write(to: other.appendingPathComponent("b.jpg"))
    let studio = try studio()
    studio.open(folder)
    try await wait("the index to be known") { studio.hasIndex }
    studio.checkFolder(folder.deletingLastPathComponent())
    try await wait("the check") { studio.folderCheck != nil && studio.activity == nil }

    studio.open(other)
    XCTAssertNil(studio.folderCheck)
  }

  // MARK: - Removing photos safely

  /// An indexed album with a.jpg and its copy, and the duplicates found in it.
  private func studioWithDuplicates() async throws -> (Studio, keeper: URL, copy: URL) {
    let keeper = folder.appendingPathComponent("a.jpg")
    let copy = folder.appendingPathComponent("a copy.jpg")
    try Data("x".utf8).write(to: copy)
    engine.status = .success(FakeEngine.indexed())
    engine.duplicateGroups = [
      DuplicateGroup(
        kind: "exact", similarity: 1,
        files: [
          ImageRecord(path: keeper.path, name: "a.jpg", size: 1, modified: 0, keep: true),
          ImageRecord(path: copy.path, name: "a copy.jpg", size: 1, modified: 0, keep: false),
        ])
    ]
    let studio = try studio()
    studio.open(folder)
    try await wait("the index to be known") { studio.hasIndex && studio.library.count == 2 }
    studio.findDuplicates()
    try await wait("duplicates") { studio.duplicates != nil && studio.activity == nil }
    return (studio, keeper, copy)
  }

  func testChangingTheDuplicateLevelClearsWhatWasFoundAtTheOldOne() async throws {
    let (studio, _, _) = try await studioWithDuplicates()
    XCTAssertEqual(studio.duplicates?.sets.count, 1)

    studio.duplicateMode = studio.duplicateMode
    XCTAssertNotNil(studio.duplicates, "choosing the same level again changes nothing")
    studio.duplicateMode = .similar
    XCTAssertNil(studio.duplicates, "the old list must not sit under the new level's description")
  }

  func testExtrasAreNotTrashedWhenTheCopyToKeepHasGone() async throws {
    let (studio, keeper, copy) = try await studioWithDuplicates()
    try FileManager.default.removeItem(at: keeper)

    studio.trashExtras()

    XCTAssertTrue(FileManager.default.fileExists(atPath: copy.path), "the only copy left stays")
    XCTAssertEqual(studio.duplicates?.sets.count, 0)
    XCTAssertEqual(studio.alert?.title, "This folder has changed")
  }

  func testReloadingDropsDuplicatesThatAreNoLongerInTheFolder() async throws {
    let (studio, keeper, _) = try await studioWithDuplicates()
    try FileManager.default.removeItem(at: keeper)

    studio.reloadLibrary()
    try await wait("the folder to be read again") { !studio.isScanning }

    XCTAssertEqual(studio.duplicates?.sets.count, 0)
  }

  func testTrashedPhotosCanBePutBack() async throws {
    let probe = folder.appendingPathComponent("probe.jpg")
    try Data("x".utf8).write(to: probe)
    var landed: NSURL?
    guard (try? FileManager.default.trashItem(at: probe, resultingItemURL: &landed)) != nil else {
      throw XCTSkip("no Trash available")
    }
    if let landed { try? FileManager.default.removeItem(at: landed as URL) }
    let (studio, keeper, copy) = try await studioWithDuplicates()

    studio.trashExtras()
    try await wait("the copy to be trashed") { studio.library.count == 1 }
    XCTAssertFalse(FileManager.default.fileExists(atPath: copy.path))
    XCTAssertEqual(studio.lastRemoval?.files.map(\.from), [copy.path])

    studio.undoLastRemoval()
    try await wait("the copy to be back") { studio.library.count == 2 }
    XCTAssertTrue(FileManager.default.fileExists(atPath: copy.path))
    XCTAssertTrue(FileManager.default.fileExists(atPath: keeper.path))
    XCTAssertNil(studio.lastRemoval, "one undo per removal")
  }

  func testEachBatchRemovedCanBePutBackOnItsOwn() async throws {
    let probe = folder.appendingPathComponent("probe.jpg")
    try Data("x".utf8).write(to: probe)
    var landed: NSURL?
    guard (try? FileManager.default.trashItem(at: probe, resultingItemURL: &landed)) != nil else {
      throw XCTSkip("no Trash available")
    }
    if let landed { try? FileManager.default.removeItem(at: landed as URL) }
    for name in ["b.jpg", "c.jpg"] { try Data("x".utf8).write(to: folder.appendingPathComponent(name)) }
    let studio = try studio()
    studio.open(folder)
    try await wait("the folder to be read") { studio.library.count == 3 && !studio.isScanning }
    func photo(_ name: String) throws -> Photo { try XCTUnwrap(studio.library.first { $0.name == name }) }

    studio.moveToTrash([try photo("b.jpg")])
    try await wait("the first batch") { studio.removals.count == 1 }
    studio.moveToTrash([try photo("c.jpg")])
    try await wait("the second batch") { studio.removals.count == 2 }
    XCTAssertTrue(studio.removals[0].title.hasPrefix("1 image from \(folder.lastPathComponent) to the Trash"))

    // The older batch goes back; the newer one is still there to put back.
    studio.putBack(studio.removals[0])
    try await wait("b.jpg to be back") { studio.library.contains { $0.name == "b.jpg" } }
    XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("c.jpg").path))
    XCTAssertEqual(studio.removals.map { $0.files.map(\.from) }, [[folder.appendingPathComponent("c.jpg").path]])

    studio.undoLastRemoval()
    try await wait("c.jpg to be back") { studio.library.contains { $0.name == "c.jpg" } }
    XCTAssertTrue(studio.removals.isEmpty)
  }

  func testChoosingTheOpenAlbumAgainKeepsWhatIsOnScreen() async throws {
    let (studio, _, _) = try await studioWithDuplicates()
    studio.page = .settings

    studio.open(folder)

    XCTAssertEqual(studio.page, .library, "it is the way back from Settings")
    XCTAssertNotNil(studio.duplicates)
    XCTAssertEqual(studio.library.count, 2)
  }

  func testReloadingWhileIndexingStillReportsTheEndOfTheRun() async throws {
    let studio = try studio()
    studio.open(folder)
    try await wait("the folder to be read") { studio.indexStatus != nil }
    engine.indexRunsUntilCancelled = true
    studio.indexFolder()
    try await wait("indexing to start") { studio.activity?.kind == .indexing }

    studio.reloadLibrary()
    try await wait("the folder to be read again") { !studio.isScanning }
    engine.status = .success(FakeEngine.indexed())
    studio.cancelActivity()
    try await wait("indexing to stop") { studio.activity == nil }

    try await wait("the paused run to be reported") { studio.hasIndex }
  }

  func testADriveMacOSIsBlockingIsExplainedAndBrowsingStillWorks() async throws {
    engine.status = .failure(
      NSError(domain: NSCocoaErrorDomain, code: 257, userInfo: [NSLocalizedDescriptionKey: "Operation not permitted"]))
    let studio = try studio()

    studio.open(folder)
    try await wait("the problem to be reported") { studio.engineProblem != nil }

    XCTAssertEqual(studio.engineProblem, EngineDiagnosis.permissionHint)
    XCTAssertEqual(studio.library.count, 1, "browsing still works")
    XCTAssertNil(studio.alert, "a banner explains it; no alert on every folder open")
  }

  func testAFolderWithAnIndexOffersSearchEvenBeforeTheStatusCheckAnswers() async throws {
    let index = IndexStore.location(in: folder)
    try FileManager.default.createDirectory(at: index.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data("index".utf8).write(to: index)
    engine.status = .failure(EngineError.failed("the status check did not answer"))
    let studio = try studio()

    studio.open(folder)
    try await wait("the status check to fail") { studio.engineProblem != nil }

    XCTAssertNil(studio.indexStatus)
    XCTAssertTrue(studio.hasIndex, "the index on disk is recognised without the engine's answer")
  }

  func testASlowStatusCheckIsAnnouncedAndThenRecovers() async throws {
    Studio.engineStartPatience = .milliseconds(100)
    engine.statusDelay = .milliseconds(700)
    let studio = try studio()

    studio.open(folder)
    try await wait("the wait to be explained") { studio.status.hasPrefix("Checking the index") }
    XCTAssertNil(studio.indexStatus)
    try await wait("the answer") { studio.indexStatus != nil }
    XCTAssertFalse(studio.status.hasPrefix("Checking the index"))
  }

  // MARK: - Appearance

  func testTheAppFollowsTheSystemUntilAnAppearanceIsChosen() throws {
    let studio = try studio()
    var applied: [Appearance] = []
    studio.applyAppearance = { applied.append($0) }
    XCTAssertEqual(studio.appearance, .system)

    studio.start()
    XCTAssertEqual(applied, [.system], "the saved choice is put in place at launch")

    studio.setAppearance(.dark)
    XCTAssertEqual(studio.appearance, .dark)
    XCTAssertEqual(applied, [.system, .dark])
    let saved = PreferencesStore(url: folder.appendingPathComponent(".prefs.json")).load().appearance
    XCTAssertEqual(saved, .dark)

    studio.setAppearance(.dark)
    XCTAssertEqual(applied.count, 2, "choosing the same again does nothing")
  }

  func testAChosenAppearanceIsRememberedAndAppliedAtLaunch() throws {
    let studio = try studio(preferences: #"{"appearance":"light"}"#)
    var applied: [Appearance] = []
    studio.applyAppearance = { applied.append($0) }
    XCTAssertEqual(studio.appearance, .light)
    studio.start()
    XCTAssertEqual(applied, [.light])
  }

  func testAnAppearanceIsPutOnTheWholeApp() async throws {
    addTeardownBlock { @MainActor in NSApplication.shared.appearance = nil }
    // A window with no appearance of its own, like the app's.
    let window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 100, height: 100), styleMask: [.titled], backing: .buffered,
      defer: false)
    window.isReleasedWhenClosed = false
    window.orderFrontRegardless()
    addTeardownBlock { @MainActor in window.close() }
    func shown() -> NSAppearance.Name? { window.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) }

    // Both ways, so the result cannot be the Mac's own setting showing through.
    Studio.applyToApp(.dark)
    XCTAssertEqual(NSApplication.shared.appearance?.name, .darkAqua)
    try await wait("the window to turn dark") { shown() == .darkAqua }
    Studio.applyToApp(.light)
    XCTAssertEqual(NSApplication.shared.appearance?.name, .aqua)
    try await wait("the window to turn light") { shown() == .aqua }
    Studio.applyToApp(.system)
    XCTAssertNil(NSApplication.shared.appearance, "nothing of its own: macOS decides")
  }

  func testARememberedModelThatNoLongerExistsFallsBackAndIsSaved() async throws {
    let studio = try studio(preferences: #"{"model":"siglip-so400m"}"#)
    XCTAssertEqual(studio.selectedModel, "siglip-so400m")

    await studio.loadModels()

    XCTAssertEqual(studio.selectedModel, "clip-vit-b32")
    let saved = PreferencesStore(url: folder.appendingPathComponent(".prefs.json")).load().model
    XCTAssertEqual(saved, "clip-vit-b32")
  }

  func testAModelThisCopyCannotGetGivesWayToOneThatIsInstalled() async throws {
    // A release build that ships only one model: the default is not included.
    engine.modelList = [
      FakeEngine.model("mobileclip-s4", installed: false, available: false, isDefault: true),
      FakeEngine.model("clip-vit-b32", installed: true),
    ]
    let studio = try studio(preferences: #"{"model":"mobileclip-s4"}"#)

    await studio.loadModels()

    XCTAssertEqual(studio.selectedModel, "clip-vit-b32")
  }

  func testAChosenModelThatCanBeDownloadedIsKept() async throws {
    engine.modelList = [
      FakeEngine.model("mobileclip-s4", installed: false, available: true, isDefault: true),
      FakeEngine.model("clip-vit-b32", installed: true),
    ]
    let studio = try studio(preferences: #"{"model":"mobileclip-s4"}"#)
    await studio.loadModels()
    XCTAssertEqual(studio.selectedModel, "mobileclip-s4", "it will be downloaded when first needed")
  }

  func testAnIndexThisVersionCannotReadIsRebuiltNotSearched() async throws {
    engine.status = .success(
      FakeEngine.indexed(model: "old", available: false, reason: "Its index was made by an earlier version of the app."))
    let studio = try studio()
    studio.open(folder)
    try await wait("index status") { studio.indexStatus != nil }

    XCTAssertTrue(studio.indexNeedsRebuild)
    XCTAssertFalse(studio.indexUsesOtherModel, "not the 'switch models' hint: this one cannot be used")
    studio.query = "a beach"
    studio.submitSearch()
    XCTAssertEqual(studio.alert?.title, "This folder needs a new index")
    XCTAssertTrue(studio.alert?.message.contains("earlier version") ?? false)
    XCTAssertEqual(engine.searches, [], "the engine is not asked to search it")
    studio.alert = nil

    studio.indexFolder()  // "Update" on such a folder replaces the index
    try await wait("the rebuild") { studio.indexStatus?.needsRebuild == false && studio.activity == nil }
    XCTAssertEqual(engine.indexCalls.map(\.rebuild), [true])
    XCTAssertEqual(engine.indexCalls.first?.model, "clip-vit-b32", "with the selected model")
    XCTAssertEqual(engine.indexCalls.first?.expected, 1)
  }

  func testTheIndexBannerDoesNotFlashBackWhenIndexingFinishes() async throws {
    let studio = try studio()
    studio.open(folder)
    try await wait("index status") { studio.indexStatus != nil }

    // What the banners and footer read the moment the activity ends (willSet: before views update).
    var indexedWhenDone: Bool?
    let watch = studio.$activity.dropFirst().sink { if $0 == nil { indexedWhenDone = studio.indexStatus?.indexed } }
    defer { watch.cancel() }
    studio.indexFolder()
    try await wait("the index to finish") { indexedWhenDone != nil }

    XCTAssertEqual(indexedWhenDone, true, "not the stale 'Index this folder' state")
  }

  func testPausingStopsTheEngineTaskAndOffersToResume() async throws {
    engine.indexRunsUntilCancelled = true
    let studio = try studio()
    studio.open(folder)
    try await wait("index status") { studio.indexStatus != nil }

    studio.indexFolder()
    try await wait("progress to show") { (studio.activity?.fraction ?? 0) > 0 }
    XCTAssertEqual(studio.activity?.kind, .indexing)
    studio.cancelActivity()
    XCTAssertEqual(studio.activity?.isCancelling, true)

    try await wait("the pause to land") { studio.activity == nil && studio.notice != nil }
    XCTAssertEqual(studio.notice?.title, "Indexing paused")
    XCTAssertEqual(studio.notice?.offersResume, true)
  }

  func testIndexingDownloadsTheModelFirstWhenItIsNotInstalled() async throws {
    engine.modelList = [FakeEngine.model("clip-vit-b32", installed: false, available: true, isDefault: true)]
    let studio = try studio(preferences: #"{"model":"clip-vit-b32"}"#)
    studio.open(folder)
    try await wait("index status") { studio.indexStatus != nil }

    studio.indexFolder()
    try await wait("the index to finish") { studio.notice?.title == "Index ready" }

    XCTAssertTrue(studio.isInstalled("clip-vit-b32"))
    XCTAssertEqual(engine.indexCalls.count, 1)
  }

  func testIndexingWithAModelThatCannotBeObtainedExplainsWhy() async throws {
    engine.modelList = [FakeEngine.model("mobileclip-s4", installed: false, available: false, isDefault: true)]
    let studio = try studio(preferences: #"{"model":"mobileclip-s4"}"#)
    studio.open(folder)
    try await wait("index status") { studio.indexStatus != nil }

    studio.indexFolder()
    try await wait("the explanation") { studio.alert != nil }

    XCTAssertTrue(studio.alert?.message.contains("Not included") ?? false)
    XCTAssertEqual(engine.indexCalls.count, 0)
  }

  // MARK: - Indexing a new album by itself

  func testTheAutoIndexDecision() {
    func decide(
      _ status: IndexStatus = FakeEngine.notIndexed, writable: Bool = true, installed: Bool = false,
      downloading: Bool = false, busy: Bool = false
    ) -> Studio.AutoIndex {
      Studio.autoIndex(status, writable: writable, modelInstalled: installed, downloadingModel: downloading, busy: busy)
    }
    XCTAssertEqual(decide(installed: true), .start)
    XCTAssertEqual(decide(installed: true, busy: true), .none, "another task: the banner asks")
    XCTAssertEqual(decide(downloading: true, busy: true), .afterDownload)
    XCTAssertEqual(decide(), .none, "no model and no download: the banner asks")
    XCTAssertEqual(decide(FakeEngine.indexed(), installed: true), .none)
    XCTAssertEqual(decide(Self.status(images: 0), installed: true), .none)
    XCTAssertEqual(decide(Self.status(images: Studio.autoIndexLimit), installed: true), .start)
    XCTAssertEqual(decide(Self.status(images: Studio.autoIndexLimit + 1), installed: true), .none)
    XCTAssertEqual(decide(writable: false, installed: true), .none)
    XCTAssertEqual(decide(writable: false, downloading: true), .none)
  }

  private static func status(images: Int) -> IndexStatus {
    IndexStatus(
      indexed: false, total: images, count: 0, pending: images, missing: 0, unreadable: 0, model: nil,
      modelName: nil, modelAvailable: nil, updatedAt: nil)
  }

  /// Opens the folder as a new album while a download of `alias` is held, and waits for its status.
  private func openDuring(download alias: String, studio: Studio) async throws {
    await studio.loadModels()
    engine.holdDownload = true
    studio.downloadModel(alias)
    try await wait("the download to start") { studio.activity != nil }
    studio.open(folder)
    try await wait("index status") { studio.indexStatus != nil }
    try await Task.sleep(for: .milliseconds(50))
  }

  func testAnotherModelsDownloadDoesNotHoldANewAlbum() async throws {
    engine.modelList = [
      FakeEngine.model("clip-vit-b32", installed: false, available: true, isDefault: true),
      FakeEngine.model("mobileclip-s4", installed: false, available: true),
    ]
    engine.decisionList = [FakeEngine.model("d1-2b", installed: false, isDefault: true)]
    let studio = try studio(preferences: #"{"model":"clip-vit-b32"}"#)
    try await openDuring(download: "d1-2b", studio: studio)
    XCTAssertNil(studio.indexAfterDownload, "the decision model's download is not waited for")
    engine.holdDownload = false
    try await wait("the download to end") { studio.activity == nil }

    let other = try self.studio(preferences: #"{"model":"clip-vit-b32"}"#)
    try FileManager.default.removeItem(at: folder.appendingPathComponent(".prefs.json"))
    try await openDuring(download: "mobileclip-s4", studio: other)
    XCTAssertNil(other.indexAfterDownload, "nor another search model's")
    engine.holdDownload = false
    try await wait("the download to end") { other.activity == nil }
    try await Task.sleep(for: .milliseconds(50))
    XCTAssertEqual(engine.indexCalls.count, 0)
  }

  func testAnInstalledModelDoesNotQueueBehindAnotherDownload() async throws {
    engine.decisionList = [FakeEngine.model("d1-2b", installed: false, isDefault: true)]
    let studio = try studio()
    try await openDuring(download: "d1-2b", studio: studio)
    XCTAssertNil(studio.indexAfterDownload)
    engine.holdDownload = false
    try await Task.sleep(for: .milliseconds(100))
    // The download held the app busy, so the banner asks instead of a queue.
    XCTAssertEqual(engine.indexCalls.count, 0)
  }

  func testABigFolderIsLeftForTheUserToIndex() async throws {
    engine.status = .success(Self.status(images: Studio.autoIndexLimit + 1))
    let studio = try studio()
    studio.open(folder)
    try await wait("index status") { studio.indexStatus != nil }
    try await Task.sleep(for: .milliseconds(100))
    XCTAssertEqual(engine.indexCalls.count, 0)
  }

  func testAReadOnlyFolderIsLeftForTheUserToIndex() async throws {
    let studio = try studio()
    try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
    addTeardownBlock { [folder] in
      try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder!.path)
    }
    studio.open(folder)
    try await wait("index status") { studio.indexStatus != nil }
    try await Task.sleep(for: .milliseconds(100))
    XCTAssertEqual(engine.indexCalls.count, 0)
  }

  func testACancelledDownloadDropsTheQueuedIndex() async throws {
    engine.modelList = [FakeEngine.model("clip-vit-b32", installed: false, available: true, isDefault: true)]
    let studio = try studio(preferences: #"{"model":"clip-vit-b32"}"#)
    try await openDuring(download: "clip-vit-b32", studio: studio)
    XCTAssertNotNil(studio.indexAfterDownload)

    studio.cancelActivity()
    try await wait("the download to stop") { studio.activity == nil }
    try await Task.sleep(for: .milliseconds(50))
    XCTAssertNil(studio.indexAfterDownload)
    XCTAssertEqual(engine.indexCalls.count, 0)
  }

  func testSwitchingAlbumsDropsTheQueuedIndex() async throws {
    engine.modelList = [FakeEngine.model("clip-vit-b32", installed: false, available: true, isDefault: true)]
    let other = folder.appendingPathComponent("other")
    try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)
    let studio = try studio(preferences: #"{"model":"clip-vit-b32","recentFolders":["\#(other.standardizedFileURL.path)"]}"#)
    try await openDuring(download: "clip-vit-b32", studio: studio)
    XCTAssertEqual(studio.indexAfterDownload, folder.standardizedFileURL)

    studio.open(other)  // already an album: it does not queue itself
    XCTAssertNil(studio.indexAfterDownload)
    engine.holdDownload = false
    try await wait("the download to finish") { studio.activity == nil && studio.isInstalled("clip-vit-b32") }
    try await Task.sleep(for: .milliseconds(100))
    XCTAssertEqual(engine.indexCalls.count, 0, "neither the first album nor the open one is indexed")
  }

  func testAddedAlbumsAreSavedInTheOrderChosenEvenWhileATaskRuns() async throws {
    func album(_ name: String) throws -> URL {
      let url = folder.appendingPathComponent(name).standardizedFileURL
      try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
      return url
    }
    let (a, b, c, d, e) = (try album("a"), try album("b"), try album("c"), try album("d"), try album("e"))
    engine.indexRunsUntilCancelled = true
    let studio = try studio()
    func saved() -> [String] {
      PreferencesStore(url: folder.appendingPathComponent(".prefs.json")).load().recentFolders
    }

    studio.addAlbums([b, a, c])
    XCTAssertEqual(saved(), [b, a, c].map(\.path))
    XCTAssertEqual(studio.folder?.path, b.path)

    studio.open(folder)  // a new album with an image: it indexes itself, and the index keeps running
    try await wait("the index to run") { studio.activity?.kind == .indexing }
    studio.addAlbums([e, d])
    XCTAssertEqual(saved(), [b, a, c, folder.standardizedFileURL, e, d].map(\.path), "the first is kept too")
    XCTAssertEqual(studio.folder, folder.standardizedFileURL, "it does not open while the index runs")
    studio.cancelActivity()
    try await wait("the pause") { studio.activity == nil }
  }

  func testAddingAlbumsIndexesOnlyANewOne() async throws {
    let studio = try studio()
    studio.addAlbums([folder])
    try await wait("the index to finish") { studio.notice?.title == "Index ready" }
    XCTAssertEqual(engine.indexCalls.count, 1)

    engine.status = .success(FakeEngine.notIndexed)
    studio.addAlbums([folder])  // already an album
    try await wait("index status") { studio.indexStatus != nil }
    try await Task.sleep(for: .milliseconds(100))
    XCTAssertEqual(engine.indexCalls.count, 1)
  }

  func testANewAlbumIndexesItselfWhenAModelIsInstalled() async throws {
    let studio = try studio()
    studio.open(folder)
    try await wait("the index to finish") { studio.notice?.title == "Index ready" }
    XCTAssertEqual(engine.indexCalls.count, 1)
  }

  func testReopeningAnAlbumDoesNotIndexIt() async throws {
    let studio = try studio(preferences: #"{"recentFolders":["\#(folder.standardizedFileURL.path)"]}"#)
    studio.open(folder)
    try await wait("index status") { studio.indexStatus != nil }
    try await Task.sleep(for: .milliseconds(100))
    XCTAssertEqual(engine.indexCalls.count, 0)
  }

  func testANewAlbumWaitsForTheModelDownloadThenIndexes() async throws {
    engine.modelList = [FakeEngine.model("clip-vit-b32", installed: false, available: true, isDefault: true)]
    engine.holdDownload = true
    let studio = try studio(preferences: #"{"model":"clip-vit-b32"}"#)
    studio.downloadModel("clip-vit-b32")
    try await wait("the download to start") { studio.activity != nil }

    studio.open(folder)
    try await wait("the index to be queued") { studio.indexAfterDownload != nil }
    XCTAssertEqual(engine.indexCalls.count, 0)

    engine.holdDownload = false
    try await wait("the index to finish") { studio.notice?.title == "Index ready" }
    XCTAssertEqual(engine.indexCalls.count, 1)
  }

  func testACancelledDownloadSaysWhatIsKept() async throws {
    engine.modelList = [FakeEngine.model("clip-vit-b32", installed: false, available: true, isDefault: true)]
    engine.holdDownload = true
    let studio = try studio(preferences: #"{"model":"clip-vit-b32"}"#)
    studio.downloadModel("clip-vit-b32")
    try await wait("the download to start") { studio.activity != nil }
    // Some files arrived before the cancel.
    engine.modelList = [
      ModelInfo(
        alias: "clip-vit-b32", id: "clip-vit-b32", name: "CLIP", family: "coreml", summary: "",
        isDefault: true, installed: false, available: true, availabilityMessage: "", size: 0,
        staged: 176_000_000)
    ]
    studio.cancelActivity()
    try await wait("the cancel") { studio.activity == nil && studio.status.hasPrefix("Cancelled ·") }
    XCTAssertEqual(
      studio.status, "Cancelled · \(Format.bytes(176_000_000)) kept, the next download picks up from there")
  }

  func testAFailedDownloadDropsTheQueuedIndex() async throws {
    engine.modelList = [FakeEngine.model("clip-vit-b32", installed: false, available: true, isDefault: true)]
    engine.holdDownload = true
    engine.downloadFails = true
    let studio = try studio(preferences: #"{"model":"clip-vit-b32"}"#)
    studio.downloadModel("clip-vit-b32")
    try await wait("the download to start") { studio.activity != nil }

    studio.open(folder)
    try await wait("the index to be queued") { studio.indexAfterDownload != nil }
    engine.holdDownload = false
    try await wait("the failure") { studio.alert != nil && studio.activity == nil }
    try await Task.sleep(for: .milliseconds(100))

    XCTAssertNil(studio.indexAfterDownload)
    XCTAssertEqual(engine.indexCalls.count, 0)
  }
}
