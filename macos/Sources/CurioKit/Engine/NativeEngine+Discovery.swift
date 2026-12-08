import Foundation

extension NativeEngine {
  /// Tags discovered in a folder's index from `words`, for subjects the built-in tags do not
  /// cover (prototype; the app does not call it). Returns the discovery and the absolute path
  /// of each of its rows.
  public func discoverTags(
    folder: URL, words: [String] = TagVocabulary.words, rule: TagDiscovery.Rule = .init()
  ) async throws -> (discovery: TagDiscovery, paths: [String]) {
    let snapshot = try snapshot(for: folder)
    let inputs = TagDiscovery.inputs(words: words)
    let vectors = try await promptVectors(inputs.prompts, model: snapshot.modelAlias)
    let discovery = await Task.detached {
      TagDiscovery(
        matrix: snapshot.matrix, rows: snapshot.paths.count, dimension: snapshot.dimension,
        words: inputs.words, vectors: vectors, parents: TagVocabulary.parents, covered: inputs.covered,
        rule: rule)
    }.value
    return (discovery, snapshot.paths.map { folder.appendingPathComponent($0).path })
  }

  /// Each prompt's unit vector from `alias`, embedded once per model.
  public func promptVectors(_ prompts: [String], model alias: String) async throws -> [[Float]] {
    let model = try await model(alias)
    var vectors: [[Float]] = []
    for prompt in prompts {
      try Self.checkCancelled()
      vectors.append(try await promptVector(prompt, model: model))
    }
    return vectors
  }
}
