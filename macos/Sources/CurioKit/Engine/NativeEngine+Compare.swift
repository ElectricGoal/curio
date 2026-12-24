import Accelerate
import Foundation

/// "Do I already have these?": which pictures in another folder (a camera
/// card, Downloads) are already in an indexed album.
extension NativeEngine {
  public func compare(folder: URL, with other: URL, onProgress: @escaping ProgressHandler) async throws
    -> FolderComparison
  {
    let album = folder.standardizedFileURL.path
    let source = other.standardizedFileURL.path
    guard source != album, !source.hasPrefix(album + "/") else {
      throw EngineError.failed("That folder is part of this album. Choose one outside it.")
    }
    onProgress(EngineProgress("Reading \(other.lastPathComponent)", estimate: .start))
    let store = try openForReading(folder)
    let known = try store.knownFiles()
    store.close()
    let snapshot = try snapshot(for: folder)
    let model = try await model(snapshot.modelAlias)
    // An album inside the chosen folder would only be compared with itself.
    let files = await Task.detached {
      LibraryScanner.files(in: other).filter { !$0.url.standardizedFileURL.path.hasPrefix(album + "/") }
    }.value
    var byHash: [String: [String]] = [:]
    for (path, file) in known { byHash[file.sha1, default: []].append(path) }

    // A match only counts while the album's file is still there, as it was indexed.
    var checked: [String: ImageRecord?] = [:]
    func current(_ relative: String) -> ImageRecord? {
      if let seen = checked[relative] { return seen }
      let found = record(for: folder, relative).flatMap { $0.modified == known[relative]?.modified ? $0 : nil }
      checked[relative] = found
      return found
    }

    var new: [ImageRecord] = []
    var present: [FolderComparison.Match] = []
    var unreadable: [String] = []
    var estimator = RateProgressEstimator()
    let side = model.manifest.imageSize
    for start in stride(from: 0, to: files.count, by: Self.batchSize) {
      try Self.checkCancelled()
      let batch = Array(files[start..<min(start + Self.batchSize, files.count)])
      let prepared = await Self.prepare(batch, side: side)
      for (file, result) in zip(batch, prepared) {
        guard case .success(let image) = result else {
          unreadable.append(file.url.path)
          continue
        }
        let its = ImageRecord(
          path: file.url.path, name: file.url.lastPathComponent, size: file.size, modified: file.modified)
        if let same = (byHash[image.sha1] ?? []).sorted().lazy.compactMap(current).first {
          present.append(FolderComparison.Match(file: its, existing: same.path, isExact: true, similarity: 1))
          continue
        }
        let vector = try await model.embed(image: image.tensor)
        let scores = VectorMath.scores(
          matrix: snapshot.matrix, rows: snapshot.paths.count, dimension: snapshot.dimension, query: vector)
        // The same picture saved again (resized, re-compressed), as in Duplicates.
        if let best = scores.indices.max(by: { scores[$0] < scores[$1] }),
          Double(scores[best]) >= DuplicateFinder.resaveSimilarity,
          let same = current(snapshot.paths[best])
        {
          present.append(
            FolderComparison.Match(
              file: its, existing: same.path, isExact: false, similarity: Double(scores[best])))
        } else {
          new.append(its)
        }
      }
      let done = min(start + Self.batchSize, files.count)
      onProgress(
        EngineProgress(
          "Comparing with this album", estimate: estimator.at(done: Double(done), of: Double(files.count)),
          current: done, total: files.count, unit: .images))
    }
    return FolderComparison(new: new, present: present, unreadable: unreadable)
  }
}
