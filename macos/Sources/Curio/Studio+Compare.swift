import AppKit
import CurioKit
import SwiftUI

/// "Do I already have these?": checking a camera card or a downloads folder
/// against the open album, and copying in only what is new.
extension Studio {
  func chooseFolderToCheck() {
    guard folder != nil, activity == nil else { return }
    guard hasIndex else {
      needsIndexPrompt = true
      return
    }
    let panel = NSOpenPanel()
    panel.canChooseDirectories = true
    panel.canChooseFiles = false
    panel.prompt = "Check"
    panel.message = "Choose a folder, such as a camera card or Downloads. Curio shows which of its photos this album already has. Nothing in it is changed."
    if panel.runModal() == .OK, let url = panel.url { checkFolder(url) }
  }

  func checkFolder(_ other: URL) {
    guard let folder, activity == nil else { return }
    let engine = engine
    Task {
      let found = await perform(.comparing(folderName: other.lastPathComponent)) { progress in
        try await engine.compare(folder: folder, with: other, onProgress: progress)
      }
      guard let found, folder == self.folder else { return }
      folderCheck = FolderCheck(source: other, result: found)
      status = "\(Format.count(found.new.count)) new · \(Format.count(found.present.count)) already here"
    }
  }

  /// Where the new photos go: a folder inside the album named after the one
  /// they came from, so they are easy to find and nothing in the album is touched.
  var folderCheckDestination: URL? {
    guard let folder, let check = folderCheck else { return nil }
    return folder.appendingPathComponent(check.source.lastPathComponent)
  }

  /// Copies the photos the album does not have into it. The originals stay where they are.
  func copyNewPhotos() {
    guard let check = folderCheck, let destination = folderCheckDestination, activity == nil,
      !check.result.new.isEmpty
    else { return }
    let paths = check.result.new.map(\.path)
    Task {
      do {
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
      } catch {
        alert = AlertMessage(title: "The photos could not be copied", message: error.localizedDescription)
        return
      }
      let outcome = await perform(.exporting(.copy)) { progress in
        FileExport.run(paths, to: destination, mode: .copy, isCancelled: { Task.isCancelled }) {
          done, total in
          progress(
            EngineProgress(
              message: "Into \(destination.lastPathComponent)", current: done, total: total,
              unit: .images, fraction: Double(done) / Double(max(1, total))))
        }
      }
      guard let outcome else { return }
      status = "Copied \(Format.images(outcome.done.count)) into this album"
        + (outcome.cancelled ? " before stopping" : "")
      if !outcome.failed.isEmpty {
        alert = AlertMessage(
          title: "Some images could not be copied",
          message: outcome.failed.prefix(5).map { URL(fileURLWithPath: $0).lastPathComponent }
            .joined(separator: "\n"))
      }
      // What was copied is the album's now; what was not is still new.
      let copied = Set(outcome.done)
      let left = check.result.new.filter { !copied.contains($0.path) }
      folderCheck =
        left.isEmpty
        ? nil
        : FolderCheck(
          source: check.source,
          result: FolderComparison(
            new: left, present: check.result.present, unreadable: check.result.unreadable))
      if !outcome.done.isEmpty { reloadLibrary() }
    }
  }
}
