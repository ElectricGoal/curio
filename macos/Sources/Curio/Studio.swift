import AppKit
import CurioKit
import SwiftUI

enum Page: String, CaseIterable, Identifiable {
  case library, duplicates, cleanup, filter
  /// Appearance and the models the app runs: not about the open folder, but
  /// kept in the same window as everything else.
  case settings

  var id: String { rawValue }

  /// The tabs inside an album. Settings is reached from the footer.
  static let tabs: [Page] = [.library, .duplicates, .cleanup, .filter]

  var title: String {
    switch self {
    case .library: return "Photos"
    case .duplicates: return "Duplicates"
    case .cleanup: return "Clean Up"
    case .filter: return "Filter"
    case .settings: return "Settings"
    }
  }
}

/// What the grid shows instead of the whole library.
struct SearchResults: Equatable {
  enum Kind { case text, image, tag, album }

  let kind: Kind
  let title: String
  let photos: [Photo]
  /// The tag or album shown, when the results are one.
  var label: CurationLabel? = nil

  /// Searches rank the whole folder; tags and savedSearches are just their members.
  var isRanked: Bool { kind == .text || kind == .image }

  /// Image-to-image scores read naturally as "how alike"; text-to-image
  /// scores sit in a narrow low band that looks like a poor match even for
  /// the best result, so they are used for ranking only.
  var showsScores: Bool { kind == .image }

  func removing(_ paths: Set<String>) -> SearchResults {
    SearchResults(
      kind: kind, title: title, photos: photos.filter { !paths.contains($0.path) }, label: label)
  }
}

/// The image a search by example started from, which typed words then refine.
struct ReferenceImage: Equatable {
  let path: String
  let name: String
}

struct AlertMessage: Identifiable, Equatable {
  let id = UUID()
  let title: String
  let message: String
}

/// A dismissible summary of the last finished task.
struct Notice: Equatable {
  enum Style { case success, paused }

  let style: Style
  let title: String
  let message: String
  var offersResume: Bool { style == .paused }
}

/// The photo open in the full-window viewer, and the list it pages through.
struct PreviewState: Equatable {
  let photos: [Photo]
  let index: Int

  var photo: Photo { photos[index] }
  var hasPrevious: Bool { index > 0 }
  var hasNext: Bool { index < photos.count - 1 }

  func moved(by offset: Int) -> PreviewState {
    PreviewState(photos: photos, index: min(max(index + offset, 0), photos.count - 1))
  }
}

/// App state. Views read it; every change goes through its methods.
@MainActor
final class Studio: ObservableObject {
  static let resultLimit = 120
  static let idleStatus = "Your images, rediscovered."

  // Library
  @Published private(set) var folder: URL?
  @Published var library: [Photo] = []
  @Published private(set) var isScanning = false
  @Published private(set) var scanCount = 0
  /// The albums: folders the user added, in the order they were added. Ones on
  /// a disconnected drive stay listed, so they come back when it does.
  @Published private(set) var albumFolders: [URL] = []
  /// Images in each album when it was last read, by path, for the sidebar.
  @Published var albumCounts: [String: Int] = [:]
  @Published var sort: PhotoSort {
    didSet {
      guard sort != oldValue else { return }
      updatePreferences { $0.sort = sort }
      resortLibrary()
    }
  }
  @Published var thumbnailSize: Double
  /// Light, dark, or whatever macOS is set to.
  @Published private(set) var appearance: Appearance
  /// Puts an appearance on the app's windows, menus and dialogs; tests replace it.
  var applyAppearance: (Appearance) -> Void = Studio.applyToApp

  // Search
  @Published var query = ""
  @Published var results: SearchResults?
  @Published var isSearching = false
  @Published var searchFocusRequests = 0
  @Published var reference: ReferenceImage?
  /// The refinement of the search by example on screen, so it is not run twice.
  var shownRefinement: SearchRefinement?

  // Index and engine
  @Published var indexStatus: IndexStatus?
  /// Why search cannot be used right now, in words for the user; nil when fine.
  @Published var engineProblem: String?
  @Published var activity: Activity?
  @Published var notice: Notice?
  @Published var models: [ModelInfo] = []
  @Published private(set) var selectedModel: String
  @Published var modelStorage: String?
  /// Models that answer careful filter steps by looking at each image.
  @Published var decisionModels: [ModelInfo] = []
  /// Which of them careful steps use.
  @Published private(set) var selectedDecisionModel: String

  // Duplicates
  @Published var duplicates: DuplicateReport?
  /// Changing the level clears the results: they were found at the old one,
  /// and must not sit under the new one's description with Trash still offered.
  @Published var duplicateMode: DuplicateMode = .nearIdentical {
    didSet { if duplicateMode != oldValue { duplicates = nil } }
  }
  /// What checking another folder against this album found, until it is dismissed.
  @Published var folderCheck: FolderCheck?
  /// Each batch of photos moved to the Trash or to another folder since the
  /// app was opened, oldest first, while it can still be put back.
  @Published var removals: [Removal] = []
  var lastRemoval: Removal? { removals.last }
  /// A long clean-up makes many batches; the oldest are let go.
  static let removalsKept = 20

  // Tags, savedSearches and Clean Up
  @Published var curation: Curation? { didSet { junkGroups = Studio.junkGroups(curation, in: library) } }
  /// Clutter groups found in the open folder, largest first. Kept, not computed:
  /// the sidebar reads it on every redraw.
  @Published private(set) var junkGroups: [(label: CurationLabel, photos: [Photo])] = []
  @Published var isCurating = false
  /// The user's tags and their choices for built-in ones, as stored in `Preferences.tags`.
  @Published var tagPreferences: [TagPreference]
  /// Clutter the user has marked for the Trash.
  @Published var junkSelection: Set<String> = []
  var curationGeneration = 0
  /// A user's tag (by label id) asked for before its members were known; opened once they are.
  var albumToOpen: String?

  // Filter
  @Published var filterSteps: [FilterStep]
  @Published var filterRun: FilterRun?
  @Published var isFiltering = false
  /// Why the chain could not run, in words for the user.
  @Published var filterProblem: String?
  /// The step whose output is previewed; nil for the final result.
  @Published var filterFocus: UUID?
  @Published var filterShowsRemoved = false
  /// The photo whose way through the chain is shown, by path.
  @Published var filterTraced: String?
  /// The photos the preview shows, kept so the grid is not rebuilt on every redraw.
  @Published var filterPreview: [Photo] = []
  @Published var exportFolder: URL?
  @Published var exportMode: FileExport.Mode = .copy
  var filterGeneration = 0
  var filterTask: Task<Void, Never>?

  // Presentation
  @Published var page: Page = .library
  @Published var preview: PreviewState?
  @Published var alert: AlertMessage?
  @Published var needsIndexPrompt = false
  @Published var dismissedModelHint = false
  /// The first-launch model prompt was answered or put off, for this session.
  @Published var dismissedModelSetup = false
  @Published var status = Studio.idleStatus { didSet { statusPage = page } }
  /// The page `status` was written on: the footer shows it only there.
  var statusPage: Page = .library

  let engine: any SearchEngine
  /// Stops the task behind the visible activity, while there is one.
  var cancelCurrentActivity: (() -> Void)?
  private let store: PreferencesStore
  private var preferences: Preferences
  private var scanWorker: Task<[Photo]?, Never>?
  private var started = false
  /// Bumped whenever the open folder changes, so late replies can be ignored.
  private(set) var folderGeneration = 0
  var searchGeneration = 0
  /// The kind of search currently waiting on the engine, if any.
  var pendingSearch: SearchResults.Kind?
  /// The search in flight, so a newer one can cancel it.
  var searchTask: Task<Void, Never>?
  var liveSearch: Task<Void, Never>?
  /// True from the click on Index until the engine task is visible.
  @Published var isPreparingIndex = false
  /// A newly added album, indexed by itself once its status shows it needs it.
  var autoIndexCandidate: URL?
  /// A newly added album waiting for the model download to finish.
  var indexAfterDownload: URL?
  var isTrashing = false
  /// Counts re-reads of the open folder, so a newer one replaces an older one
  /// without making work on the folder itself (an index run) look out of date.
  var scanGeneration = 0
  /// The index update the tags were made from.
  var curationStamp: Double?

  /// The pictures a sample album is made from: the desktop pictures every Mac has.
  static var sampleSource = URL(fileURLWithPath: "/System/Library/Desktop Pictures/.thumbnails")
  /// Where the sample album is kept, with the app's own data.
  let sampleFolder: URL
  /// Whether there is anything to make a sample album from, looked up once.
  private(set) lazy var hasSamplePhotos = !Studio.samples(in: Studio.sampleSource).isEmpty

  struct FolderCheck: Equatable {
    /// The folder that was checked.
    let source: URL
    let result: FolderComparison
  }

  struct Removal: Equatable, Identifiable {
    let id = UUID()
    let files: [MovedFile]
    /// "Trash", or the folder's name.
    let destination: String
    /// The album they were taken from.
    let album: URL
    let date = Date()

    /// "3 images from Holiday to the Trash, 10:42", for the Put Back menu.
    var title: String {
      "\(Format.images(files.count)) from \(album.lastPathComponent) to \(destination == "Trash" ? "the Trash" : destination), \(date.formatted(date: .omitted, time: .shortened))"
    }
  }

  /// Remembers a batch so it can be put back; one that moved nothing is not worth a line.
  func remember(_ files: [MovedFile], to destination: String) {
    guard !files.isEmpty, let folder else { return }
    removals.append(Removal(files: files, destination: destination, album: folder))
    removals.removeFirst(max(0, removals.count - Studio.removalsKept))
  }

  /// The app as launched. Models, caches and settings live in the source
  /// checkout for a development build, or in Application Support for an
  /// installed copy (see `Installation`). `CURIO_PREFERENCES` moves the
  /// settings file and `CURIO_MODELS_URL` names a host for model downloads.
  convenience init() {
    let dataRoot = AppEnvironment.installation.dataRoot
    self.init(
      dataRoot: dataRoot,
      preferencesURL: AppEnvironment.environment["CURIO_PREFERENCES"]
        .map(URL.init(fileURLWithPath:)),
      engine: NativeEngine(
        dataRoot: dataRoot, bundledModels: AppEnvironment.bundledModels,
        remoteModels: AppEnvironment.remoteModels, shaders: AppEnvironment.shaders))
  }

  /// - Parameters:
  ///   - dataRoot: where settings are kept (and models, for the default engine).
  ///   - engine: the search backend; tests pass a stand-in.
  init(dataRoot: URL, preferencesURL: URL? = nil, engine: (any SearchEngine)? = nil) {
    sampleFolder = dataRoot.appendingPathComponent(".runtime/Sample Photos")
    self.engine = engine ?? NativeEngine(dataRoot: dataRoot)
    store = PreferencesStore(
      url: preferencesURL ?? dataRoot.appendingPathComponent(".runtime/preferences.json"))
    preferences = store.load()
    selectedModel = preferences.model
    selectedDecisionModel = preferences.decisionModel
    sort = preferences.sort
    thumbnailSize = preferences.thumbnailSize
    appearance = preferences.appearance
    albumFolders = Studio.albums(preferences.recentFolders)
    tagPreferences = preferences.tags
    filterSteps = FilterStep.numbered(preferences.filterSteps)
  }

  // MARK: - Derived state

  /// Photos currently on screen: search results, or the whole library.
  var visiblePhotos: [Photo] { results?.photos ?? library }

  var hasIndex: Bool {
    if let indexStatus { return indexStatus.indexed && indexStatus.count > 0 }
    // Until the engine has answered, go by whether an index is on disk.
    guard let folder else { return false }
    return IndexStore.exists(in: folder)
  }

  /// Whether the open folder's index is being built right now.
  var isIndexing: Bool {
    activity?.kind == .indexing || activity?.kind == .rebuilding
  }

  /// Whether a folder-bound task blocks indexing, searching and switching folders.
  var isFolderBusy: Bool { isPreparingIndex || (activity?.kind.usesFolder ?? false) }

  var selectedModelName: String {
    models.first { $0.alias == selectedModel }?.name ?? selectedModel
  }

  /// The index was built with a different (still available) model than the one selected.
  var indexUsesOtherModel: Bool {
    guard let indexStatus, indexStatus.indexed, !indexStatus.needsRebuild,
      let model = indexStatus.model
    else { return false }
    return model != selectedModel
  }

  /// No model is on this Mac yet, so search needs a download first.
  var needsModelSetup: Bool {
    !dismissedModelSetup && !models.isEmpty && !models.contains(where: \.installed)
      && models.contains(where: \.available)
  }

  /// The index was built with a model this app no longer includes.
  var indexNeedsRebuild: Bool { indexStatus?.needsRebuild ?? false }

  // MARK: - Launch

  /// Opens the folder passed on the command line, or the last one used.
  func start() {
    guard !started else { return }
    started = true
    applyAppearance(appearance)
    refreshModels()  // tells whether a model must be downloaded first
    let argument = CommandLine.arguments.dropFirst().first { !$0.hasPrefix("-") }
    if folder != nil {
      return  // a folder was already opened through Finder
    } else if let argument, Studio.isDirectory(URL(fileURLWithPath: argument)) {
      open(URL(fileURLWithPath: argument))
    } else if let path = preferences.folder, Studio.isDirectory(URL(fileURLWithPath: path)) {
      open(URL(fileURLWithPath: path))
    }
  }

  // MARK: - Folders

  /// Adds one or more folders as albums and opens the first of them.
  func chooseFolder() {
    let panel = NSOpenPanel()
    panel.canChooseDirectories = true
    panel.canChooseFiles = false
    panel.allowsMultipleSelection = true
    panel.prompt = "Add"
    panel.message = "Choose folders of images to add as albums. Select several to add them at once."
    guard panel.runModal() == .OK else { return }
    addAlbums(panel.urls)
  }

  nonisolated static func samples(in folder: URL) -> [URL] {
    ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
      .filter(LibraryScanner.isImage).sorted { $0.lastPathComponent < $1.lastPathComponent }
  }

  /// Makes an album of sample pictures and opens it, so search can be tried
  /// before choosing a folder of one's own. The pictures are copied: the album
  /// keeps its index beside them, and the system's folder is not ours to write in.
  func addSampleAlbum() {
    let source = Studio.sampleSource
    let folder = sampleFolder
    Task {
      let ready = await Task.detached { () -> Bool in
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for picture in Studio.samples(in: source) {
          // What is already there stays, so adding the album again costs nothing.
          try? FileManager.default.copyItem(
            at: picture, to: folder.appendingPathComponent(picture.lastPathComponent))
        }
        return !Studio.samples(in: folder).isEmpty
      }.value
      guard ready else {
        alert = AlertMessage(
          title: "The sample photos could not be added",
          message: "Curio could not copy the desktop pictures that come with macOS. Add a folder of your own instead.")
        return
      }
      addAlbums([folder])
    }
  }

  /// Adds folders as albums and opens the first; one not already an album may index itself.
  func addAlbums(_ urls: [URL]) {
    guard let first = urls.first else { return }
    let firstIsNew = !isAlbum(first)
    // All of them, the first included: in the order chosen, and kept even if a running task stops it opening now.
    for url in urls {
      updatePreferences { $0.recentFolders = $0.opening(folder: url.standardizedFileURL.path).recentFolders }
    }
    albumFolders = Studio.albums(preferences.recentFolders)
    open(first, newlyAdded: firstIsNew)
  }

  private func isAlbum(_ url: URL) -> Bool {
    albumFolders.contains { $0.standardizedFileURL.path == url.standardizedFileURL.path }
  }

  /// Takes an album off the list. The folder and its photos are not touched.
  func removeAlbumFolder(_ url: URL) {
    let wasOpen = url == folder
    forget(url)
    guard wasOpen, !isFolderBusy else { return }
    if let next = albumFolders.first(where: Studio.isDirectory) {
      open(next)
    } else {
      closeFolder()
    }
  }

  /// Shows no album: what the window looks like before any is added.
  private func closeFolder() {
    scanWorker?.cancel()
    folderGeneration += 1
    folder = nil
    library = []
    isScanning = false
    results = nil
    query = ""
    reference = nil
    indexStatus = nil
    duplicates = nil
    folderCheck = nil
    curation = nil
    filterRun = nil
    filterPreview = []
    preview = nil
    if page != .settings { page = .library }
    updatePreferences { $0.folder = nil }
  }

  /// `newlyAdded` (worked out from the album list when nil) lets a new album index itself.
  func open(_ url: URL, newlyAdded: Bool? = nil) {
    let url = url.standardizedFileURL
    guard Studio.isDirectory(url) else {
      // Kept in the list: a drive that is unplugged now may be back later.
      alert = AlertMessage(
        title: "Album not found",
        message:
          "“\(url.lastPathComponent)” has been moved or deleted, or its drive is not connected. Reconnect the drive, or remove the album from the sidebar."
      )
      return
    }
    // Already open: choosing it again is the way back from Settings, not a
    // request to throw away the search, the duplicates found and what is selected.
    if url == folder {
      if page == .settings { page = .library }
      return
    }
    guard !isFolderBusy else {
      status = "Wait for the current task to finish, or cancel it, before switching folders."
      return
    }
    liveSearch?.cancel()
    searchGeneration += 1
    pendingSearch = nil
    // Only an album added just now indexes itself; reopening one does not.
    autoIndexCandidate = (newlyAdded ?? !isAlbum(url)) ? url : nil
    indexAfterDownload = nil
    scanWorker?.cancel()
    folderGeneration += 1
    folder = url
    // The previous album's photos must not show under this one's name while it is read.
    library = []
    updatePreferences { $0 = $0.opening(folder: url.path) }
    albumFolders = Studio.albums(preferences.recentFolders)
    // Switching albums keeps the tab: Duplicates in one album, then in the next.
    if page == .settings { page = .library }
    query = ""
    results = nil
    isSearching = false
    duplicates = nil
    folderCheck = nil
    reference = nil
    shownRefinement = nil
    curation = nil
    isCurating = false
    curationGeneration += 1
    junkSelection = []
    albumToOpen = nil
    filterRun = nil
    filterPreview = []
    filterTraced = nil
    filterProblem = nil
    isFiltering = false
    filterTask?.cancel()
    filterGeneration += 1
    indexStatus = nil
    engineProblem = nil
    notice = nil
    preview = nil
    dismissedModelHint = false
    reloadLibrary()
  }

  func forget(_ url: URL) {
    // Every stored spelling of this folder goes, or another would bring it back.
    let target = url.standardizedFileURL.path
    for path in preferences.recentFolders
    where URL(fileURLWithPath: path).standardizedFileURL.path == target {
      updatePreferences { $0 = $0.forgetting(folder: path) }
    }
    albumFolders = Studio.albums(preferences.recentFolders)
  }

  /// Re-reads the folder from disk and refreshes what is known about its index.
  func reloadLibrary() {
    guard let folder else { return }
    scanWorker?.cancel()
    scanGeneration += 1
    let generation = scanGeneration
    isScanning = true
    scanCount = 0
    status = "Reading your library…"
    let sort = sort
    let report: @Sendable (Int) -> Void = { [weak self] count in
      Task { @MainActor [weak self] in
        guard let self, self.scanGeneration == generation else { return }
        self.scanCount = count
      }
    }
    let worker = Task.detached(priority: .userInitiated) { () -> [Photo]? in
      LibraryScanner.scan(folder, onProgress: report).map(sort.sorted)
    }
    scanWorker = worker
    Task {
      guard let photos = await worker.value, generation == scanGeneration, folder == self.folder
      else { return }
      // The sort order may have changed while scanning.
      library = self.sort == sort ? photos : self.sort.sorted(photos)
      // Duplicates found earlier must not list files that have since gone:
      // with its keeper deleted, a group's "extras" would be every copy left.
      if let report = duplicates {
        let present = Set(photos.map(\.path))
        duplicates = report.removing(Set(report.sets.flatMap(\.photos).map(\.path)).subtracting(present))
      }
      albumCounts[folder.path] = photos.count
      isScanning = false
      status = library.isEmpty ? "No images in this folder" : Format.images(library.count)
      refreshIndexStatus(preparingSearch: true)
    }
  }

  /// Sorting tens of thousands of names is slow enough to do off the main thread.
  private func resortLibrary() {
    let sort = sort
    let photos = library
    let generation = folderGeneration
    Task {
      let sorted = await Task.detached(priority: .userInitiated) { sort.sorted(photos) }.value
      // Skip if the folder or the order changed again while sorting.
      guard generation == folderGeneration, sort == self.sort, !isScanning else { return }
      library = sorted
    }
  }

  func revealFolder() {
    guard let folder else { return }
    NSWorkspace.shared.activateFileViewerSelecting([folder])
  }

  /// Folders drop in to open; images drop in to search by example.
  func handleDrop(_ urls: [URL]) -> Bool {
    let urls = urls.filter(\.isFileURL)  // a dragged web link is not a local image
    let directories = urls.filter(Studio.isDirectory)
    if !directories.isEmpty {
      // Every dropped folder becomes an album; the first one opens.
      addAlbums(directories)
      return true
    }
    if let image = urls.first(where: LibraryScanner.isImage), folder != nil {
      page = .library
      searchSimilar(toImageAt: image.path, named: image.lastPathComponent)
      return true
    }
    return false
  }

  // MARK: - Preferences

  func selectModel(_ alias: String) {
    guard alias != selectedModel else { return }
    selectedModel = alias
    dismissedModelHint = false
    updatePreferences { $0.model = alias }
  }

  /// Careful steps use this decision model from now on. Each model keeps its
  /// own answers, so the chain is read again with what this one has said.
  func selectDecisionModel(_ alias: String) {
    guard alias != selectedDecisionModel else { return }
    selectedDecisionModel = alias
    updatePreferences { $0.decisionModel = alias }
    if filterRun != nil { runFilter(immediately: true) }
  }

  func setAppearance(_ chosen: Appearance) {
    guard chosen != appearance else { return }
    appearance = chosen
    updatePreferences { $0.appearance = chosen }
    applyAppearance(chosen)
  }

  /// With no appearance of its own, the app follows macOS.
  static func applyToApp(_ appearance: Appearance) {
    switch appearance {
    case .system: NSApplication.shared.appearance = nil
    case .light: NSApplication.shared.appearance = NSAppearance(named: .aqua)
    case .dark: NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
    }
  }

  /// Called when the size slider is released, so dragging does not hit the disk.
  func saveThumbnailSize() {
    updatePreferences { $0.thumbnailSize = thumbnailSize }
  }

  func updatePreferences(_ change: (inout Preferences) -> Void) {
    var updated = preferences
    change(&updated)
    guard updated != preferences else { return }
    preferences = updated
    do {
      try store.save(updated)
    } catch {
      status = "Could not save preferences: \(error.localizedDescription)"
    }
  }

  // MARK: - Viewer

  func showPreview(of photo: Photo, in photos: [Photo]) {
    guard let index = photos.firstIndex(where: { $0.path == photo.path }) else { return }
    // The viewer's arrow and space keys must not be typed into the search field.
    NSApp.keyWindow?.makeFirstResponder(nil)
    preview = PreviewState(photos: photos, index: index)
  }

  func focusSearch() {
    preview = nil
    page = .library
    searchFocusRequests += 1
  }

  // MARK: - Helpers

  /// Album paths in one spelling (/private/tmp and /tmp are the same folder),
  /// each once, in the order they were added.
  static func albums(_ paths: [String]) -> [URL] {
    var seen: Set<String> = []
    return paths.map { URL(fileURLWithPath: $0).standardizedFileURL }
      .filter { seen.insert($0.path).inserted }
  }

  static func isDirectory(_ url: URL) -> Bool {
    var isDirectory: ObjCBool = false
    return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)
      && isDirectory.boolValue
  }

}
