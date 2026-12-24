import CurioKit
import SwiftUI

/// Browse and search the open folder.
struct LibraryView: View {
  @EnvironmentObject private var studio: Studio
  @FocusState private var searchFocused: Bool
  @State private var confirmingRebuild = false

  var body: some View {
    VStack(alignment: .leading, spacing: Theme.Space.m) {
      activityPanel
      if studio.folder == nil {
        // The first-run model sheet covers it; only its icon would peek out above.
        if !studio.needsModelSetup { welcome }
      } else {
        banners
        searchBar
        exampleSearches
        tagRow
        toolbar
        Hairline()
        content
      }
    }
    .padding(.horizontal, Theme.gutter)
    .onChange(of: studio.searchFocusRequests) { searchFocused = true }
    .confirmationDialog("Rebuild this folder’s search index?", isPresented: $confirmingRebuild) {
      Button("Rebuild with \(studio.selectedModelName)") { studio.indexFolder(rebuild: true) }
    } message: {
      Text(
        "Every image is read again using \(studio.selectedModelName). Your photos are not changed, and the current index is kept if you cancel."
      )
    }
  }

  // MARK: - Progress

  /// The running task, large enough to notice: banners give way to it.
  @ViewBuilder private var activityPanel: some View {
    if let activity = studio.activity {
      TimelineView(.periodic(from: .now, by: 0.25)) { context in
        VStack(alignment: .leading, spacing: Theme.Space.s) {
          Text(activity.isCancelling ? "Stopping…" : activity.kind.title).font(.swissTitle)
            .padding(.trailing, 96)  // room for the overlaid button, so a long title cannot run under it
            .frame(maxWidth: .infinity, alignment: .leading)
            // Overlaid, so the panel keeps its height when the button goes at 100%.
            .overlay(alignment: .trailing) {
              StopActivityButton(activity: activity)
                .buttonStyle(SwissButtonStyle(kind: .secondary, compact: true))
            }
          ProgressRule(value: activity.progress(at: context.date), label: activity.kind.title)
          Text(activity.detail(now: context.date)).font(.swissCaption.monospacedDigit())
            .foregroundStyle(Theme.mutedForeground).lineLimit(1)
        }
      }.panel()
    }
  }

  // MARK: - Banners

  /// At most one banner, most actionable first.
  @ViewBuilder private var banners: some View {
    if studio.activity == nil {
      if let problem = studio.engineProblem {
        banner(
          title: "Search is unavailable", tone: Theme.destructive,
          message: problem,
          action: ("Try Again", { studio.refreshIndexStatus(preparingSearch: true) }))
      } else if let notice = studio.notice, notice.offersResume {
        noticeBanner(notice)
      } else if let status = studio.indexStatus, !status.indexed, status.total > 0 {
        banner(
          title: "Index this folder to search it",
          message:
            "Curio reads each image once so you can search by description or by example. You can keep browsing meanwhile.",
          action: ("Index Now", { studio.indexFolder() }))
      } else if studio.indexNeedsRebuild {
        banner(
          title: "This folder needs a new index",
          message:
            (studio.indexStatus?.rebuildReason ?? "Its index cannot be used by this version.")
            + " Rebuilding reads every image again with \(studio.selectedModelName).",
          action: ("Rebuild Index", { studio.indexFolder(rebuild: true) }))
      } else if let status = studio.indexStatus, status.indexed, status.pending > 0 {
        banner(
          title: "\(Format.images(status.pending)) not searchable yet",
          message: "New or changed since the last index. Updating only reads those files.",
          action: ("Update Index", { studio.indexFolder() }))
      } else if let notice = studio.notice {
        noticeBanner(notice)
      } else if studio.indexUsesOtherModel, !studio.dismissedModelHint {
        banner(
          title: "Indexed with \(studio.indexStatus?.modelName ?? "another model")",
          message: "Search keeps using it. Rebuild to switch this folder to \(studio.selectedModelName).",
          action: ("Rebuild…", { confirmingRebuild = true }),
          dismiss: { studio.dismissedModelHint = true })
      }
    }
  }

  private func noticeBanner(_ notice: Notice) -> some View {
    banner(
      title: notice.title, message: notice.message,
      action: notice.offersResume ? ("Resume", { studio.indexFolder() }) : nil,
      dismiss: { studio.notice = nil })
  }

  /// One message with at most one action. `tone` colours the leading rule.
  private func banner(
    title: String, tone: Color = Theme.ink, message: String,
    action: (label: String, run: () -> Void)? = nil, dismiss: (() -> Void)? = nil
  ) -> some View {
    HStack(alignment: .center, spacing: Theme.Space.m) {
      VStack(alignment: .leading, spacing: Theme.Space.xs) {
        Text(title).font(.swissTitle)
        Text(message).font(.swissCaption).foregroundStyle(Theme.mutedForeground)
          .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
      }
      Spacer(minLength: Theme.Space.m)
      if let action { Button(action.label, action: action.run).buttonStyle(.swiss) }
      if let dismiss { IconButton(symbol: "xmark", label: "Dismiss", action: dismiss) }
    }.panel(emphasis: tone)
  }

  // MARK: - Search

  private var searchBar: some View {
    HStack(spacing: Theme.Space.s) {
      Image(systemName: "magnifyingglass").font(.system(size: Theme.Icon.medium))
        .foregroundStyle(Theme.mutedForeground).accessibilityHidden(true)
      if let reference = studio.reference { referenceChip(reference) }
      TextField(searchPrompt, text: $studio.query)
        .textFieldStyle(.plain).font(.title3).focused($searchFocused)
        .onSubmit { studio.submitSearch() }
        .onChange(of: studio.query) { studio.queryEdited() }
        .onExitCommand { studio.clearSearch() }
        .accessibilityLabel("Search this folder")
      if studio.isSearching {
        ProgressView().controlSize(.small).accessibilityLabel("Searching")
      }
      if !studio.query.isEmpty || studio.results != nil {
        IconButton(symbol: "xmark", label: "Clear search (Esc)") { studio.clearSearch() }
      }
      Rectangle().fill(Theme.border).frame(width: Theme.hairline, height: 18)
        .accessibilityHidden(true)
      IconButton(
        symbol: "photo", label: "Search with an image, or drop one anywhere in the window",
        action: studio.chooseReferenceImage
      ).disabled(studio.activity != nil)
    }
    .padding(.horizontal, Theme.Space.m).padding(.vertical, Theme.Space.s)
    .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.radius))
    // Drawn inside the frame, so focus thickens the edge without moving anything.
    .overlay(
      RoundedRectangle(cornerRadius: Theme.radius).strokeBorder(
        searchFocused ? Theme.ink : Theme.mutedForeground,
        lineWidth: searchFocused ? Theme.rule : Theme.hairline))
  }

  /// A few searches to try, whenever the search field is empty.
  @ViewBuilder private var exampleSearches: some View {
    if studio.query.isEmpty, studio.reference == nil, studio.hasIndex,
      !studio.indexNeedsRebuild, studio.engineProblem == nil
    {
      FlowLayout {
        // Set apart from the tag chips below, which filter rather than search.
        Text("Try").font(.swissCaption).foregroundStyle(Theme.mutedForeground).frame(minHeight: 26)
        // From what this album holds, so each one finds something here.
        ForEach(Labels.examples(for: studio.curation), id: \.self) { example in
          Chip(title: example, selected: false, symbol: "magnifyingglass") {
            studio.query = example
            studio.submitSearch()
          }
        }
      }
      .accessibilityElement(children: .contain).accessibilityLabel("Example searches")
    }
  }

  /// The image a search by example started from; typing then refines it.
  private func referenceChip(_ reference: ReferenceImage) -> some View {
    HStack(spacing: Theme.Space.xs) {
      Thumbnail(path: reference.path).frame(width: 22, height: 22)
        .clipShape(RoundedRectangle(cornerRadius: Theme.tagRadius))
      Text(reference.name).font(.callout).lineLimit(1).truncationMode(.middle)
        .frame(maxWidth: 160, alignment: .leading)
    }
    .padding(.trailing, Theme.Space.s)
    .overlay(RoundedRectangle(cornerRadius: Theme.tagRadius).strokeBorder(Theme.border, lineWidth: Theme.hairline))
    .help("Searching by this image. Type words to steer the results.")
    .accessibilityElement(children: .combine)
    .accessibilityLabel("Searching by example: \(reference.name)")
  }

  private var searchPrompt: String {
    if studio.reference != nil { return "Refine — “at night”, or “-people” to leave out" }
    if studio.engineProblem != nil { return "Search is unavailable — see the note above" }
    if studio.isFolderBusy { return "Search is available when the current task finishes" }
    if studio.indexNeedsRebuild { return "Rebuild this folder’s index to search it" }
    return studio.hasIndex
      ? "Describe an image — a quiet beach at sunset"
      : "Index this folder to search by description"
  }

  // MARK: - Tags

  /// The popover being edited: "new" for + Tag, otherwise a tag's label id
  /// ("description:" first to start in its description).
  @State private var editingTag: String?

  /// The user's tags and the folder's most common ones, pinned first; choosing
  /// one shows only its photos, choosing it again shows them all.
  @ViewBuilder private var tagRow: some View {
    let entries = studio.tagEntries
    let row = studio.tagRow(
      entries: entries, width: tagRowWidth, chipWidth: Self.chipWidth,
      trailing: Self.trailing(hidden: entries.filter(\.hidden).count, more: entries.count))
    if row.chips.isEmpty, row.hidden.isEmpty, studio.isCurating, studio.curation == nil {
      Text("Tagging your photos…").font(.swissCaption).foregroundStyle(Theme.mutedForeground)
    } else if !row.chips.isEmpty || !row.hidden.isEmpty || studio.hasIndex {
      FlowLayout {
        ForEach(row.chips, id: \.label.id) { entry in
          tagChip(entry).popover(isPresented: editing(entry), arrowEdge: .bottom) { tagEditor(entry) }
        }
        if !row.more.isEmpty {
          // Each tag here is a submenu with the same choices as a chip's context menu.
          Menu("\(row.more.count) more") {
            ForEach(row.more, id: \.label.id) { entry in
              Menu("\(entry.name)  \(Format.count(entry.count))") {
                Button("Show Photos") { studio.show(entry.label) }
                Divider()
                tagActions(entry)
              }
            }
          }
          .menuStyle(.borderlessButton).fixedSize().font(.callout).frame(minHeight: 26)
          .accessibilityLabel("More tags")
        }
        if !row.hidden.isEmpty {
          Menu("\(row.hidden.count) hidden") {
            ForEach(row.hidden, id: \.label.id) { entry in
              Button("Show “\(entry.name)”") { studio.setTag(entry.label, hidden: false) }
            }
          }
          .menuStyle(.borderlessButton).fixedSize().font(.callout).frame(minHeight: 26)
          .accessibilityLabel(Studio.hiddenTagsLabel(row.hidden.count)).help("Bring back a hidden tag")
        }
        Chip(title: "Tag", selected: false, symbol: "plus") { editingTag = "new" }
          .help("Add a tag that gathers photos of something you describe")
          .accessibilityLabel("Add tag")
          .popover(isPresented: editing("new"), arrowEdge: .bottom) {
            TagEditor(
              title: "New Tag", saveTitle: "Add Tag", focus: .name, counts: studio.matchCount,
              nameProblem: { studio.tagNameProblem($0) }
            ) {
              studio.addTag(name: $0, description: $1)
            }
          }
      }
      .accessibilityElement(children: .contain).accessibilityLabel("Tags")
      // Measures the room the row may use, not the rows it happens to draw.
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(GeometryReader { geometry in
        Color.clear
          .onAppear { tagRowWidth = geometry.size.width }
          .onChange(of: geometry.size.width) { tagRowWidth = geometry.size.width }
      })
      // A tag under "N more" has no chip to point at: its editor points at the row.
      .popover(isPresented: editingAny(row.more), arrowEdge: .bottom) {
        if let entry = row.more.first(where: { isEditing($0) }) { tagEditor(entry) }
      }
    }
  }

  @State private var tagRowWidth: CGFloat = 0

  /// A chip's width, measured the way `Chip` draws it (bold, as when selected), with a little to spare.
  private static func chipWidth(_ entry: TagEntry) -> CGFloat {
    let title = min(textWidth(entry.name, bold: true), Chip.maxTitleWidth)
    let icons: CGFloat = (entry.pinned ? 16 : 0) + (entry.isUser ? 16 : 0)
    return title + Theme.Space.xs + textWidth(Format.count(entry.count)) + icons + 2 * (Theme.Space.s + 2) + 6
  }

  /// Room the last row keeps for "N more", "N hidden" and + Tag.
  private static func trailing(hidden: Int, more: Int) -> CGFloat {
    let menu = { (title: String) in textWidth(title) + 24 + Theme.Space.s }
    return menu("\(more) more") + (hidden > 0 ? menu("\(hidden) hidden") : 0)
      + textWidth("Tag") + 16 + 2 * (Theme.Space.s + 2) + Theme.Space.s
  }

  private static func textWidth(_ text: String, bold: Bool = false) -> CGFloat {
    let size = NSFont.preferredFont(forTextStyle: .callout).pointSize
    let font = NSFont.systemFont(ofSize: size, weight: bold ? .semibold : .regular)
    return ceil((text as NSString).size(withAttributes: [.font: font]).width)
  }

  /// Rename, hide, pin and (for the user's own) edit and remove: a chip's context menu
  /// and its tag's submenu under "N more".
  @ViewBuilder private func tagActions(_ entry: TagEntry) -> some View {
    let label = entry.label
    // Opened once the menu has closed: a popover asked for while a menu is still up never shows.
    Button("Rename…") { DispatchQueue.main.async { editingTag = label.id } }
    if entry.isUser {
      Button("Edit Description…") { DispatchQueue.main.async { editingTag = "description:" + label.id } }
    }
    Button("Hide") { studio.setTag(label, hidden: true) }
    Button(entry.pinned ? "Unpin" : "Pin") { studio.setTag(label, pinned: !entry.pinned) }
    if entry.isUser {
      Divider()
      Button("Remove Tag") { studio.removeTag(label) }
    }
  }

  private func tagChip(_ entry: TagEntry) -> some View {
    let label = entry.label
    return Chip(
      title: entry.name, count: entry.count, selected: studio.results?.label?.id == label.id,
      symbol: entry.isUser ? "bookmark" : nil, pinned: entry.pinned
    ) {
      studio.show(label)
    }
    .contextMenu { tagActions(entry) }
    .accessibilityActions {
      Button("Rename") { editingTag = label.id }
      if entry.isUser { Button("Edit description") { editingTag = "description:" + label.id } }
      Button("Hide") { studio.setTag(label, hidden: true) }
      Button(entry.pinned ? "Unpin" : "Pin") { studio.setTag(label, pinned: !entry.pinned) }
      if entry.isUser { Button("Remove tag") { studio.removeTag(label) } }
    }
    .help(
      entry.isUser
        ? "\(entry.name): your tag, photos of \(description(of: entry) ?? entry.name). Right-click for more."
        : "\(entry.name). Right-click to rename, hide or pin.")
  }

  private func description(of entry: TagEntry) -> String? {
    studio.tagPreferences.first { $0.id == entry.label.id }?.description
  }

  private func tagEditor(_ entry: TagEntry) -> some View {
    let label = entry.label
    return TagEditor(
      title: entry.isUser ? "Edit Tag" : "Rename Tag", saveTitle: "Save", name: entry.name,
      description: entry.isUser ? description(of: entry) : nil,
      focus: editingTag == label.id ? .name : .description,
      counts: studio.matchCount, nameProblem: { studio.tagNameProblem($0, except: label.id) }
    ) { name, newDescription in
      studio.renameTag(label, to: name)
      if entry.isUser { studio.editTagDescription(label, to: newDescription) }
    }
  }

  private func isEditing(_ entry: TagEntry) -> Bool {
    editingTag == entry.label.id || editingTag == "description:" + entry.label.id
  }

  private func editing(_ entry: TagEntry) -> Binding<Bool> {
    Binding(get: { isEditing(entry) }, set: { if !$0 { editingTag = nil } })
  }

  private func editingAny(_ entries: [TagEntry]) -> Binding<Bool> {
    Binding(get: { entries.contains(where: isEditing) }, set: { if !$0 { editingTag = nil } })
  }

  private func editing(_ id: String) -> Binding<Bool> {
    Binding(get: { editingTag == id }, set: { if !$0 { editingTag = nil } })
  }

  // MARK: - Toolbar

  private var toolbar: some View {
    HStack(alignment: .center, spacing: Theme.Space.m) {
      if let results = studio.results {
        Eyebrow(text: "Results")
        // A typed search is already in the field above; repeating it leaves no room at the smallest size.
        if results.kind != .text {
          Text(results.title).font(.callout.weight(.medium)).lineLimit(1).truncationMode(.middle)
            .layoutPriority(1)
        }
        Text(
          results.isRanked
            ? "\(Format.count(results.photos.count)), closest first" : Format.images(results.photos.count)
        )
        .font(.swissCaption.monospacedDigit()).foregroundStyle(Theme.mutedForeground).lineLimit(1).fixedSize()
        Button("Show All") { studio.clearSearch() }
          .buttonStyle(SwissButtonStyle(kind: .secondary, compact: true)).fixedSize()
        if results.kind == .text {
          Button("Add as Tag") { studio.addSearchAsTag() }
            .buttonStyle(SwissButtonStyle(kind: .quiet, compact: true)).fixedSize()
            .help("Keep this search as a tag above. It updates itself as you add photos.")
        }
        if studio.isIndexing {
          // Short, so it fits beside the buttons at the smallest window size.
          Text("Partial results").font(.swissCaption).foregroundStyle(Theme.mutedForeground)
            .lineLimit(1).fixedSize().help("Results are partial until indexing finishes")
        }
      } else {
        Eyebrow(text: "Collection")
        Text(Format.count(studio.isScanning ? studio.scanCount : studio.library.count))
          .font(.swissCaption.monospacedDigit()).foregroundStyle(Theme.mutedForeground)
      }
      Spacer()
      if studio.results == nil {
        Menu {
          Picker("Sort", selection: $studio.sort) {
            ForEach(PhotoSort.allCases) { Text($0.label).tag($0) }
          }.pickerStyle(.inline).labelsHidden()
        } label: {
          Text("Sort: \(studio.sort.label)").font(.callout)
        }
        .menuStyle(.borderlessButton).fixedSize().help("Sort order")
      }
      Slider(
        value: $studio.thumbnailSize, in: Preferences.thumbnailRange,
        onEditingChanged: { editing in if !editing { studio.saveThumbnailSize() } }
      )
      .frame(width: 96).controlSize(.small)
      .accessibilityLabel("Thumbnail size").help("Thumbnail size")
      Button(studio.hasIndex ? "Update Index" : "Index for Search") { studio.indexFolder() }
        .buttonStyle(SwissButtonStyle(kind: .secondary, compact: true)).fixedSize()
        .disabled(studio.activity != nil || studio.isFolderBusy)
        .help("Make new and changed images searchable (⌘U)")
      Menu {
        Button("Reload Folder") { studio.reloadLibrary() }
        Button("Show Folder in Finder") { studio.revealFolder() }
        Divider()
        Button("Rebuild Index with \(studio.selectedModelName)…") { confirmingRebuild = true }
          .disabled(studio.activity != nil)
      } label: {
        Image(systemName: "ellipsis")
      }
      .menuStyle(.borderlessButton).fixedSize().accessibilityLabel("More actions")
    }
  }

  // MARK: - Content

  @ViewBuilder private var content: some View {
    let photos = studio.visiblePhotos
    if !photos.isEmpty {
      PhotoGrid(
        photos: photos, thumbnailSize: studio.thumbnailSize,
        showsScores: studio.results?.showsScores ?? false
      ) { photo in
        studio.showPreview(of: photo, in: photos)
      }.equatable()
    } else if studio.isScanning {
      emptyState(
        title: "Reading your library…",
        message: studio.scanCount > 0 ? "\(Format.images(studio.scanCount)) so far" : "")
    } else if let results = studio.results, !results.isRanked {
      let empty = studio.emptyTagState(results.title)
      emptyState(
        title: empty.title, message: empty.message,
        action: empty.offersIndexing ? ("Index Now", { studio.indexFolder() }) : nil)
    } else if studio.results != nil {
      emptyState(
        title: "No matches",
        message: "Try describing the scene, colours or subject differently.",
        action: ("Clear Search", { studio.clearSearch() }))
    } else {
      emptyState(
        title: "No images in this folder",
        message: "Curio shows JPEG, PNG, HEIC, WebP, TIFF, BMP and GIF files, including those in subfolders.",
        action: ("Add Album…", studio.chooseFolder))
    }
  }

  /// Set flush left on the page margin, like everything else, with one next step.
  private func emptyState(
    title: String, message: String, action: (label: String, run: () -> Void)? = nil
  ) -> some View {
    VStack(alignment: .leading, spacing: Theme.Space.s) {
      Text(title).font(.swissHeading)
      Text(message).font(.swissBody).foregroundStyle(Theme.mutedForeground)
        .frame(maxWidth: 440, alignment: .leading)
      if let action {
        Button(action.label, action: action.run).buttonStyle(.swiss).padding(.top, Theme.Space.s)
      }
    }
    .padding(.top, Theme.Space.l)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }

  private var welcome: some View {
    VStack(alignment: .leading, spacing: Theme.Space.m) {
      Image(systemName: "photo.stack").font(.system(size: 40, weight: .light))
        .foregroundStyle(Theme.mutedForeground).accessibilityHidden(true)
      Text("Add your first album").font(.title.weight(.semibold))
      Text("An album is a folder of photos. Add as many as you like, then search each by description, find duplicates, clean up clutter and filter in steps. Drop folders anywhere in this window, or use + in the sidebar. Nothing leaves your Mac.")
        .font(.swissBody).foregroundStyle(Theme.mutedForeground)
        .frame(maxWidth: 460, alignment: .leading)
      HStack(spacing: Theme.Space.s) {
        Button("Add Album…", action: studio.chooseFolder).buttonStyle(.swissPrimary)
        if studio.hasSamplePhotos {
          Button("Try with Sample Photos") { studio.addSampleAlbum() }.buttonStyle(.swiss)
            .help("Makes an album from the desktop pictures that come with macOS, to try search on.")
        }
      }
      .padding(.top, Theme.Space.s)
    }
    .padding(.top, Theme.Space.xl)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }
}

/// Names a tag and, for the user's own, says what it gathers, with a live count
/// of the photos it would take. Return saves, Esc cancels.
struct TagEditor: View {
  enum Field: Hashable { case name, description }

  let title: String
  let saveTitle: String
  @State var name = ""
  /// nil edits a built-in tag, which has only a name.
  @State var description: String?
  let focus: Field
  let counts: (String) async -> Int?
  /// Why a name cannot be used (taken by another tag), shown under the field.
  let nameProblem: (String) -> String?
  let save: (_ name: String, _ description: String) -> Void
  @Environment(\.dismiss) private var dismiss
  @FocusState private var focused: Field?
  @State private var count: Int?
  @State private var counting = false

  init(
    title: String, saveTitle: String, name: String = "", description: String? = "", focus: Field,
    counts: @escaping (String) async -> Int?, nameProblem: @escaping (String) -> String?,
    save: @escaping (String, String) -> Void
  ) {
    self.title = title
    self.saveTitle = saveTitle
    _name = State(initialValue: name)
    _description = State(initialValue: description)
    self.focus = focus
    self.counts = counts
    self.nameProblem = nameProblem
    self.save = save
  }

  private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
  private var problem: String? { trimmedName.isEmpty ? nil : nameProblem(trimmedName) }
  /// Left empty, a tag matches its name.
  private var matched: String {
    let words = (description ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    return words.isEmpty ? trimmedName : words
  }

  var body: some View {
    VStack(alignment: .leading, spacing: Theme.Space.s) {
      Text(title).font(.swissTitle)
      TextField("Name", text: $name, prompt: Text("Name"))
        .focused($focused, equals: .name).accessibilityLabel("Tag name")
        .onChange(of: name) { if name.count > Studio.tagNameLimit { name = String(name.prefix(Studio.tagNameLimit)) } }
      // Typing stops at the limit; say so before it does.
      if name.count > Studio.tagNameLimit - 10 {
        Text("\(name.count) of \(Studio.tagNameLimit) characters")
          .font(.swissCaption.monospacedDigit())
          .foregroundStyle(name.count >= Studio.tagNameLimit ? Theme.ink : Theme.mutedForeground)
      }
      if let problem {
        Text(problem).font(.swissCaption).foregroundStyle(Theme.destructive)
          .fixedSize(horizontal: false, vertical: true)
      }
      if description != nil {
        TextField(
          "Photos of…", text: Binding(get: { description ?? "" }, set: { description = $0 }),
          prompt: Text("Photos of… (the name, if left empty)")
        )
        .focused($focused, equals: .description).accessibilityLabel("Photos of")
        Text(countText).font(.swissCaption.monospacedDigit()).foregroundStyle(Theme.mutedForeground)
          .accessibilityLabel(countText)
      }
      HStack {
        Spacer()
        Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
          .buttonStyle(SwissButtonStyle(kind: .secondary, compact: true))
        Button(saveTitle) {
          save(trimmedName, description ?? "")
          dismiss()
        }
        .keyboardShortcut(.defaultAction).disabled(trimmedName.isEmpty || problem != nil)
        .buttonStyle(SwissButtonStyle(kind: .primary, compact: true))
      }
    }
    .textFieldStyle(.roundedBorder)
    .padding(Theme.Space.m).frame(width: 300)
    // A popover is not yet key while it appears; focusing a turn later makes it key, so typing lands here.
    .onAppear { DispatchQueue.main.async { focused = description == nil ? .name : focus } }
    .task(id: description == nil ? "" : matched) {
      count = nil
      guard description != nil, !matched.isEmpty else { return }
      counting = true
      try? await Task.sleep(for: .milliseconds(300))  // waits for typing to pause
      guard !Task.isCancelled else { return }
      count = await counts(matched)
      counting = false
    }
  }

  private var countText: String {
    if matched.isEmpty { return "Describe what the tag gathers" }
    guard let count else { return counting ? "Counting matching photos…" : "Index this album to count matches" }
    return "\(Format.images(count)) in this album match"
  }
}
