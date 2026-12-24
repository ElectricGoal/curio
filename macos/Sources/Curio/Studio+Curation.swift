import CurioKit
import SwiftUI

/// One chip of the tag row: a built-in tag found in the folder, or one of the user's.
struct TagEntry: Equatable {
  let label: CurationLabel
  let name: String
  let count: Int
  let hidden: Bool
  let pinned: Bool
  var isUser: Bool { label.kind == .album }
}

/// Tags and Clean Up: one pass of the model over the index labels them all.
extension Studio {
  /// The user's tags only add album labels: the built-in tags and clutter compete
  /// among themselves alone, so adding, hiding or renaming a tag never changes Clean Up.
  var curationLabels: [CurationLabel] { Labels.tags + Labels.junk + tagPreferences.compactMap(\.label) }

  static func junkGroups(_ curation: Curation?, in library: [Photo]) -> [(label: CurationLabel, photos: [Photo])] {
    guard let curation else { return [] }
    let byPath = Dictionary(library.map { ($0.path, $0) }, uniquingKeysWith: { first, _ in first })
    return curation.used(Labels.junk)
      .map { ($0.label, curation.paths(for: $0.label).compactMap { byPath[$0] }) }
      .filter { !$0.1.isEmpty }
  }

  var junkCount: Int { junkGroups.reduce(0) { $0 + $1.photos.count } }

  /// The user's tags and the built-in tags present in the folder: pinned first, then most photos.
  var tagEntries: [TagEntry] {
    let chosen = Dictionary(tagPreferences.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    let user = tagPreferences.compactMap(\.label).map { ($0, curation?.count(for: $0) ?? 0) }
    let builtIn = (curation?.used(Labels.tags) ?? []).map { ($0.label, $0.count) }
    return (user + builtIn).map { label, count in
      let choice = chosen[label.id]
      return TagEntry(
        label: label, name: choice?.name ?? label.name, count: count,
        hidden: choice?.hidden ?? false, pinned: choice?.pinned ?? false)
    }
    .sorted { ($0.pinned ? 1 : 0, $0.count, $1.name) > ($1.pinned ? 1 : 0, $1.count, $0.name) }
  }

  /// The tag row: chips that fit in `tagRows` rows of `width` (pinned first, then by count),
  /// the rest in an "N more" menu, hidden ones in their own. `chipWidth` measures a chip and
  /// `trailing` is what the last row keeps free for the menus and + Tag. The selected tag and
  /// the newest of the user's tags always get a chip, so a tag just added is seen at once.
  /// Before the width is known (0), the first `visibleTags` get chips. `entries` saves sorting
  /// `tagEntries` again when the caller has them.
  func tagRow(
    entries: [TagEntry]? = nil, width: CGFloat = 0, chipWidth: (TagEntry) -> CGFloat = { _ in 0 },
    trailing: CGFloat = 0
  ) -> (chips: [TagEntry], more: [TagEntry], hidden: [TagEntry]) {
    let entries = entries ?? tagEntries
    let shown = entries.filter { !$0.hidden }
    let promoted = Set(
      [results?.label?.id, tagPreferences.last(where: { $0.description != nil })?.id].compactMap { $0 })
    // The promoted ones first, so they always find room; shown in the usual order below.
    let candidates = shown.filter { promoted.contains($0.label.id) } + shown.filter { !promoted.contains($0.label.id) }
    var fitted = Set<String>()
    if width <= 0 {
      fitted = Set(candidates.prefix(Self.visibleTags).map(\.label.id))
    } else {
      // Rows are filled in display order, so pack the chosen set again whenever it grows.
      func fits(_ ids: Set<String>) -> Bool {
        var row = 1, x: CGFloat = 0
        for entry in shown where ids.contains(entry.label.id) {
          let w = min(chipWidth(entry), width)
          if x > 0, x + Theme.Space.s + w > width { row += 1; x = 0 }
          x += (x > 0 ? Theme.Space.s : 0) + w
        }
        return row < Self.tagRows || (row == Self.tagRows && x + Theme.Space.s + trailing <= width)
      }
      for entry in candidates {
        let next = fitted.union([entry.label.id])
        if fits(next) { fitted = next } else if promoted.contains(entry.label.id) { fitted = next } else { break }
      }
    }
    return (
      shown.filter { fitted.contains($0.label.id) }, shown.filter { !fitted.contains($0.label.id) },
      entries.filter(\.hidden)
    )
  }

  /// At most this many rows of tag chips, so the photos stay in view at the smallest window.
  static let tagRows = 3
  static let visibleTags = 10

  /// "1 hidden tag" / "3 hidden tags", for VoiceOver.
  static func hiddenTagsLabel(_ count: Int) -> String {
    "\(Format.count(count)) hidden tag" + (count == 1 ? "" : "s")
  }

  /// What a tag or album with no photos says: nothing fits, or (only while photos still
  /// wait to be indexed) they appear once indexed, with a way to index them.
  func emptyTagState(_ title: String) -> (title: String, message: String, offersIndexing: Bool) {
    if isIndexing {
      return ("Nothing here yet", "Photos matching “\(title)” appear here as they finish indexing.", false)
    }
    if hasIndex, (indexStatus?.pending ?? 0) == 0 {
      return ("No matches", "No photos in this album match “\(title)”.", false)
    }
    return ("Nothing here yet", "Photos matching “\(title)” appear here once they are indexed.", true)
  }

  /// What the user calls a tag: its new name if they renamed it.
  func displayName(of label: CurationLabel) -> String {
    tagPreferences.first { $0.id == label.id }?.name ?? label.name
  }

  // MARK: - Labelling

  /// Labels the folder in the background. Search keeps working if it fails,
  /// so failures stay quiet: tags and savedSearches are extras.
  func refreshCuration() {
    guard let folder, hasIndex, !indexNeedsRebuild else { return }
    curationGeneration += 1
    let generation = curationGeneration
    curationStamp = indexStatus?.updatedAt
    let labels = curationLabels
    let engine = engine
    isCurating = true
    Task {
      defer { if generation == curationGeneration { isCurating = false } }
      guard let scores = try? await engine.scores(folder: folder, prompts: labels.map(\.prompt))
      else { return }
      let built = await Task.detached { Curation(scores: scores, labels: labels) }.value
      guard generation == curationGeneration else { return }  // a newer pass, or another folder
      // Files trashed meanwhile stay out.
      let present = Set(library.map(\.path))
      curation = built.removing(Set(scores.paths).subtracting(present))
      junkSelection.formIntersection(present)
      refreshShownLabel()
      if let id = albumToOpen {
        albumToOpen = nil
        if let label = curationLabels.first(where: { $0.id == id }) { show(label) }
      }
    }
  }

  /// Re-labels when the index changed since the last pass. The count alone
  /// would miss five photos replaced by five others.
  func refreshCurationIfStale() {
    guard let status = indexStatus, status.indexed, !status.needsRebuild, !isCurating,
      curation?.imageCount != status.count || curationStamp != status.updatedAt
    else { return }
    refreshCuration()
  }

  private func photos(for label: CurationLabel, in curation: Curation) -> [Photo] {
    let byPath = Dictionary(library.map { ($0.path, $0) }, uniquingKeysWith: { first, _ in first })
    return curation.paths(for: label).compactMap { byPath[$0] }
  }

  // MARK: - Showing a tag or album

  /// Shows a tag's or album's photos in the library; showing it again goes back to all,
  /// unless `toggles` is false.
  func show(_ label: CurationLabel, toggles: Bool = true) {
    let name = displayName(of: label)
    if results?.label?.id == label.id, page == .library {
      guard toggles else { return }
      clearSearch()
      return
    }
    // Without an index there is nothing to sort; say what is needed instead of waiting forever.
    guard folder != nil else {
      status = "Open a folder to see “\(name)”."
      return
    }
    guard hasIndex else {
      needsIndexPrompt = true
      return
    }
    guard let curation else {
      status = "Still sorting your images. This takes a moment the first time."
      if label.kind == .album { albumToOpen = label.id }
      return
    }
    clearSearch()
    page = .library
    let photos = photos(for: label, in: curation)
    results = SearchResults(
      kind: label.kind == .album ? .album : .tag, title: name, photos: photos, label: label)
    status = photos.isEmpty ? "No images match “\(name)”" : Format.images(photos.count)
  }

  /// Keeps a tag on screen up to date after re-labelling or a rename; shows all photos
  /// once it leaves the tag row (removed, hidden, or no photos left).
  private func refreshShownLabel() {
    guard let shown = results?.label else { return }
    guard let label = tagEntries.first(where: { $0.label.id == shown.id && !$0.hidden })?.label
    else { return clearSearch() }
    results = SearchResults(
      kind: results?.kind ?? .tag, title: displayName(of: label),
      photos: curation.map { photos(for: label, in: $0) } ?? results?.photos ?? [], label: label)
  }

  // MARK: - User tags

  /// The longest tag name the popover and Rename accept.
  static let tagNameLimit = 40

  /// The tag already called `name` (any case), built-in or the user's, other than `except`.
  func tag(named name: String, except id: String? = nil) -> TagEntry? {
    let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
    let builtIn = Labels.tags.map { TagEntry(label: $0, name: displayName(of: $0), count: 0, hidden: false, pinned: false) }
    let user = tagPreferences.compactMap(\.label).map { TagEntry(label: $0, name: $0.name, count: 0, hidden: false, pinned: false) }
    // A tag may keep the name it has, even when an older file left another tag with the same name.
    if (user + builtIn).contains(where: { $0.label.id == id && $0.name == name }) { return nil }
    return (user + builtIn).first { $0.label.id != id && $0.name.caseInsensitiveCompare(name) == .orderedSame }
  }

  /// Why `name` cannot name a tag, in words for the popover; nil when it can.
  func tagNameProblem(_ name: String, except id: String? = nil) -> String? {
    tag(named: name, except: id).map { "There is already a tag called \($0.name)." }
  }

  /// Adds a tag matching `description` (the whole name, uncut, when left empty) and opens it once its photos are known.
  /// A name already taken opens that tag instead.
  func addTag(name rawName: String, description rawDescription: String = "") {
    let name = Self.tagName(rawName)
    guard !name.isEmpty else { return }
    let description = Self.description(rawDescription, or: rawName.trimmingCharacters(in: .whitespacesAndNewlines))
    if let existing = tag(named: name) {
      if tagPreferences.contains(where: { $0.id == existing.label.id && $0.hidden }) {
        setTag(existing.label, hidden: false)
      }
      show(existing.label, toggles: false)
      return
    }
    let tag = TagPreference(id: "album:" + UUID().uuidString, name: name, description: description)
    saveTags(tagPreferences + [tag])
    let cut = rawName.trimmingCharacters(in: .whitespacesAndNewlines).count > Self.tagNameLimit
    let cutNote = cut ? " Names are cut at \(Self.tagNameLimit) characters." : ""
    guard folder != nil, hasIndex else {
      status = "Added the tag “\(name)”. It fills in once a folder is indexed." + cutNote
      return
    }
    albumToOpen = tag.id
    status = "Gathering photos for “\(name)”…" + cutNote
    refreshCuration()
  }

  /// Keeps the current text search as a tag.
  func addSearchAsTag() {
    guard results?.kind == .text else { return }
    addTag(name: query)
  }

  /// Renames a tag; a user's tag keeps matching what it matched.
  func renameTag(_ label: CurationLabel, to rawName: String) {
    let name = Self.tagName(rawName)
    guard !name.isEmpty, tag(named: name, except: label.id) == nil else { return }
    changeTag(label) { $0.name = name }
  }

  /// Changes what a user's tag matches, and sorts the folder again.
  func editTagDescription(_ label: CurationLabel, to rawDescription: String) {
    guard label.kind == .album else { return }
    let description = Self.description(rawDescription, or: displayName(of: label))
    guard description != tagPreferences.first(where: { $0.id == label.id })?.description else { return }
    changeTag(label) { $0.description = description }
    refreshCuration()
  }

  func setTag(_ label: CurationLabel, hidden: Bool) { changeTag(label) { $0.hidden = hidden } }
  func setTag(_ label: CurationLabel, pinned: Bool) { changeTag(label) { $0.pinned = pinned } }

  func removeTag(_ label: CurationLabel) {
    guard label.kind == .album else { return }
    let name = displayName(of: label)
    saveTags(tagPreferences.filter { $0.id != label.id })
    status = "Removed the tag “\(name)”. No photos were changed."
  }

  /// How many photos in the open folder a description would tag, scored the way
  /// `Curation` scores user tags; nil without a usable index.
  func matchCount(for description: String) async -> Int? {
    guard let folder, hasIndex, !indexNeedsRebuild else { return nil }
    let label = Labels.album(description)
    let labels = Labels.tags + Labels.junk + [label]
    // Awaited here, so cancelling the caller's task (the popover's typing pause) stops the engine too.
    guard let scores = try? await engine.scores(folder: folder, prompts: labels.map(\.prompt)),
      !Task.isCancelled
    else { return nil }
    return await Task.detached { Curation(scores: scores, labels: labels).count(for: label) }.value
  }

  /// `raw` trimmed and cut to the name limit, trimmed again so the cut leaves no trailing space.
  private static func tagName(_ raw: String) -> String {
    String(raw.trimmingCharacters(in: .whitespacesAndNewlines).prefix(tagNameLimit))
      .trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private static func description(_ raw: String, or name: String) -> String {
    let words = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    return words.isEmpty ? name : words
  }

  private func changeTag(_ label: CurationLabel, _ change: (inout TagPreference) -> Void) {
    var tags = tagPreferences
    if let index = tags.firstIndex(where: { $0.id == label.id }) {
      change(&tags[index])
    } else {
      var tag = TagPreference(id: label.id, name: label.name)
      change(&tag)
      tags.append(tag)
    }
    saveTags(tags)
  }

  /// Any change to the tags clears the Clean Up selection, so nothing stays marked unseen.
  private func saveTags(_ tags: [TagPreference]) {
    tagPreferences = tags
    junkSelection = []
    updatePreferences {
      $0.tags = tags
      $0.albums = tags.compactMap(\.description)
    }
    refreshShownLabel()
  }

  // MARK: - Clean Up

  func toggleJunk(_ photo: Photo) {
    if junkSelection.contains(photo.path) {
      junkSelection.remove(photo.path)
    } else {
      junkSelection.insert(photo.path)
    }
  }

  func setJunk(_ photos: [Photo], selected: Bool) {
    let paths = Set(photos.map(\.path))
    if selected { junkSelection.formUnion(paths) } else { junkSelection.subtract(paths) }
  }

  var selectedJunk: [Photo] { library.filter { junkSelection.contains($0.path) } }
}
