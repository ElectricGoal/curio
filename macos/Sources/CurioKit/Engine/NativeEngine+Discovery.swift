import Foundation

extension NativeEngine {
  /// Tags discovered in a folder's index from `words` (prototype; the app does not call it).
  /// Returns the discovery and the absolute path of each of its rows.
  public func discoverTags(
    folder: URL, words: [String] = TagVocabulary.words, rule: TagDiscovery.Rule = .init()
  ) async throws -> (discovery: TagDiscovery, paths: [String]) {
    let snapshot = try snapshot(for: folder)
    let vectors = try await wordVectors(words, model: snapshot.modelAlias)
    let discovery = await Task.detached {
      TagDiscovery(
        matrix: snapshot.matrix, rows: snapshot.paths.count, dimension: snapshot.dimension,
        words: words, vectors: vectors, rule: rule)
    }.value
    return (discovery, snapshot.paths.map { folder.appendingPathComponent($0).path })
  }

  /// Each word's prompt vector, phrased the way smart albums are.
  public func wordVectors(_ words: [String], model alias: String) async throws -> [[Float]] {
    let model = try await model(alias)
    var vectors: [[Float]] = []
    for word in words {
      try Self.checkCancelled()
      vectors.append(try await promptVector(Labels.album(word).prompt, model: model))
    }
    return vectors
  }
}
