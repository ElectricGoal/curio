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

  /// Re-labels when the index changed since the last pass.
  func refreshCurationIfStale() {
    guard let status = indexStatus, status.indexed, !status.needsRebuild, !isCurating,
      curation?.imageCount != status.count
    else { return }
    refreshCuration()
  }

  private func photos(for label: CurationLabel, in curation: Curation) -> [Photo] {
    let byPath = Dictionary(library.map { ($0.path, $0) }, uniquingKeysWith: { first, _ in first })
    return curation.paths(for: label).compactMap { byPath[$0] }
  }

  // MARK: - Showing a tag or album

  /// Shows a tag's or album's photos in the library; showing it again goes back to all.
  func show(_ label: CurationLabel) {
    let name = displayName(of: label)
    if results?.label?.id == label.id, page == .library {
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
    status = photos.isEmpty ? "No images match “\(name)” yet" : Format.images(photos.count)
  }

  /// Keeps a tag on screen up to date after re-labelling or a rename; drops it once removed.
  private func refreshShownLabel() {
    guard let shown = results?.label else { return }
    guard let label = curationLabels.first(where: { $0.id == shown.id }) else { return clearSearch() }
    results = SearchResults(
      kind: results?.kind ?? .tag, title: displayName(of: label),
      photos: curation.map { photos(for: label, in: $0) } ?? results?.photos ?? [], label: label)
  }

  // MARK: - User tags

  /// Adds a tag matching `description` (its name, when left empty) and opens it once its photos are known.
  func addTag(name rawName: String, description rawDescription: String = "") {
    let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !name.isEmpty else { return }
    let description = Self.description(rawDescription, or: name)
    if let existing = tagPreferences.first(where: {
      $0.description != nil && $0.name.caseInsensitiveCompare(name) == .orderedSame
    }), let label = existing.label {
      show(label)
      return
    }
    let tag = TagPreference(id: "album:" + UUID().uuidString, name: name, description: description)
    saveTags(tagPreferences + [tag])
    guard folder != nil, hasIndex else {
      status = "Added the tag “\(name)”. It fills in once a folder is indexed."
      return
    }
    albumToOpen = tag.id
    status = "Gathering photos for “\(name)”…"
    refreshCuration()
  }

  /// Keeps the current text search as a tag.
  func addSearchAsTag() {
    guard results?.kind == .text else { return }
    addTag(name: query)
  }

  /// Renames a tag; a user's tag keeps matching what it matched.
  func renameTag(_ label: CurationLabel, to rawName: String) {
    let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !name.isEmpty else { return }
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
    guard let scores = try? await engine.scores(folder: folder, prompts: labels.map(\.prompt)) else { return nil }
    return Curation(scores: scores, labels: labels).count(for: label)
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
