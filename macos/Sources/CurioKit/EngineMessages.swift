import Foundation

/// Progress reported while a request runs.
public struct EngineProgress: Sendable, Equatable {
  public enum Unit: String, Sendable { case images, bytes }

  public let message: String
  /// How much of the thing being counted is done ("128 of 1,024 images").
  public let current: Int?
  public let total: Int?
  public let unit: Unit?
  /// Share of the whole task done, 0–1, across all of its phases.
  public let fraction: Double?
  /// Estimated seconds remaining.
  public let eta: Double?
  /// How far the bar may advance before the next report (the end of this phase).
  public let ceiling: Double?

  public init(
    message: String, current: Int? = nil, total: Int? = nil, unit: Unit? = nil,
    fraction: Double? = nil, eta: Double? = nil, ceiling: Double? = nil
  ) {
    self.message = message
    self.current = current
    self.total = total
    self.unit = unit
    self.fraction = fraction
    self.eta = eta
    self.ceiling = ceiling
  }

  /// Share of the counted items done; a fallback when no overall position is sent.
  public var countFraction: Double? {
    guard let current, let total, total > 0 else { return nil }
    return min(1, max(0, Double(current) / Double(total)))
  }
}

public enum EngineError: Error, Equatable, LocalizedError {
  case cancelled
  /// The engine is doing something that this request would disturb.
  case busy(String)
  case failed(String)

  public var errorDescription: String? {
    switch self {
    case .cancelled: return "Cancelled"
    case .busy(let message), .failed(let message): return message
    }
  }
}

/// Turns an engine failure into something a person can act on.
public enum EngineDiagnosis {
  public static let permissionHint =
    "macOS is blocking access to a drive this app needs. Choose Allow if it asks, or turn on Curio under System Settings › Privacy & Security › Files and Folders, then try again."

  public static func message(for error: Error) -> String {
    let description = error.localizedDescription
    return isPermissionProblem(description) ? permissionHint : description
  }

  /// A denied privacy prompt surfaces as an ordinary "not permitted" file error.
  static func isPermissionProblem(_ text: String) -> Bool {
    let lowered = text.lowercased()
    return lowered.contains("operation not permitted") || lowered.contains("permission denied")
      || lowered.contains("don’t have permission") || lowered.contains("don't have permission")
  }
}

// MARK: - Results

public struct ImageRecord: Decodable, Sendable, Equatable {
  public let path: String
  public let name: String
  public let size: Int64
  public let modified: Double
  public let similarity: Double?
  public let keep: Bool?

  public init(path: String, name: String, size: Int64, modified: Double, similarity: Double? = nil, keep: Bool? = nil) {
    self.path = path
    self.name = name
    self.size = size
    self.modified = modified
    self.similarity = similarity
    self.keep = keep
  }
}

public struct SearchResponse: Decodable, Sendable, Equatable {
  public let images: [ImageRecord]
  public let total: Int
  public let model: String

  public init(images: [ImageRecord], total: Int, model: String) {
    self.images = images
    self.total = total
    self.model = model
  }
}

public struct IndexResponse: Decodable, Sendable, Equatable {
  public let count: Int
  public let added: Int
  public let skipped: Int
  public let removed: Int
  public let remaining: Int
  public let cancelled: Bool
  public let model: String
  public let modelName: String
  public let seconds: Double

  public init(count: Int, added: Int, skipped: Int, removed: Int, remaining: Int, cancelled: Bool, model: String, modelName: String, seconds: Double) {
    self.count = count
    self.added = added
    self.skipped = skipped
    self.removed = removed
    self.remaining = remaining
    self.cancelled = cancelled
    self.model = model
    self.modelName = modelName
    self.seconds = seconds
  }
}

public struct IndexStatus: Decodable, Sendable, Equatable {
  public let indexed: Bool
  public let total: Int
  public let count: Int
  public let pending: Int
  public let missing: Int
  public let unreadable: Int
  public let model: String?
  public let modelName: String?
  /// False when the index was built with a model the app no longer offers.
  public let modelAvailable: Bool?
  public let updatedAt: Double?
  /// Why the index must be rebuilt, in words for the user, when it must be.
  public let rebuildReason: String?

  public init(
    indexed: Bool, total: Int, count: Int, pending: Int, missing: Int, unreadable: Int,
    model: String?, modelName: String?, modelAvailable: Bool?, updatedAt: Double?,
    rebuildReason: String? = nil
  ) {
    self.indexed = indexed
    self.total = total
    self.count = count
    self.pending = pending
    self.missing = missing
    self.unreadable = unreadable
    self.model = model
    self.modelName = modelName
    self.modelAvailable = modelAvailable
    self.updatedAt = updatedAt
    self.rebuildReason = rebuildReason
  }

  /// The index exists but cannot be searched or updated until it is rebuilt.
  public var needsRebuild: Bool { indexed && modelAvailable == false }
}

public struct ModelInfo: Decodable, Sendable, Equatable, Identifiable {
  public let alias: String
  public let id: String
  public let name: String
  public let family: String
  public let summary: String
  public let isDefault: Bool
  public let installed: Bool
  public let available: Bool
  public let availabilityMessage: String
  public let size: Int64
  /// Bytes of an unfinished download kept for the next attempt (whole files only).
  public var staged: Int64 = 0
  /// Where its files are downloaded from; nil when this copy of the app has nowhere to get them.
  public let source: ModelSource?

  public init(
    alias: String, id: String, name: String, family: String, summary: String, isDefault: Bool,
    installed: Bool, available: Bool, availabilityMessage: String, size: Int64,
    staged: Int64 = 0, source: ModelSource? = nil
  ) {
    self.alias = alias
    self.id = id
    self.name = name
    self.family = family
    self.summary = summary
    self.isDefault = isDefault
    self.installed = installed
    self.available = available
    self.availabilityMessage = availabilityMessage
    self.size = size
    self.staged = staged
    self.source = source
  }

  /// What an unfinished download left for next time, or nil when nothing was kept.
  /// The count is whole files only, so "from there" is exactly where a retry starts.
  public var keptNote: String? {
    guard !installed, staged > 0 else { return nil }
    return "\(Format.bytes(staged)) kept, the next download picks up from there"
  }

  enum CodingKeys: String, CodingKey {
    case alias, id, name, family, summary, installed, available, availabilityMessage, size, source
    case isDefault = "default"
  }
}

public struct ModelsResponse: Decodable, Sendable, Equatable {
  /// The models that power search; a folder is indexed with one of them.
  public let models: [ModelInfo]
  public let storage: String
  /// Models that answer filter steps by looking at each image.
  public let decision: [ModelInfo]

  public init(models: [ModelInfo], storage: String, decision: [ModelInfo] = []) {
    self.models = models
    self.storage = storage
    self.decision = decision
  }

  enum CodingKeys: String, CodingKey { case models, storage, decision }

  public init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    models = try values.decode([ModelInfo].self, forKey: .models)
    storage = try values.decode(String.self, forKey: .storage)
    decision = try values.decodeIfPresent([ModelInfo].self, forKey: .decision) ?? []
  }
}

/// What the decision model has said about a set of images.
public struct DecisionScores: Sendable, Equatable {
  public let model: String
  public let questions: [String]
  /// For each image (absolute path) with at least one answer: how likely "yes"
  /// is for each question, in order; nil where it has not been asked or the
  /// image could not be read.
  public let answers: [String: [Double?]]
  /// Images still waiting for an answer to at least one question.
  public let unanswered: [String]
  /// Images the model could not read; asking again will not help until they change.
  public let unreadable: [String]

  public init(
    model: String, questions: [String], answers: [String: [Double?]], unanswered: [String] = [],
    unreadable: [String] = []
  ) {
    self.model = model
    self.questions = questions
    self.answers = answers
    self.unanswered = unanswered
    self.unreadable = unreadable
  }

  public static func empty(model: String, questions: [String]) -> DecisionScores {
    DecisionScores(model: model, questions: questions, answers: [:])
  }
}

public struct ModelChange: Decodable, Sendable, Equatable {
  public let model: String
  public let installed: Bool

  public init(model: String, installed: Bool) {
    self.model = model
    self.installed = installed
  }
}

public struct WarmResponse: Decodable, Sendable, Equatable {
  public let model: String
}

public struct DuplicateGroup: Decodable, Sendable, Equatable {
  public let kind: String
  public let similarity: Double
  public let files: [ImageRecord]
  /// The path of the keeper when it was chosen as the best shot of similar photos.
  public let bestShot: String?

  public var isExact: Bool { kind == "exact" }

  public init(kind: String, similarity: Double, files: [ImageRecord], bestShot: String? = nil) {
    self.kind = kind
    self.similarity = similarity
    self.files = files
    self.bestShot = bestShot
  }
}

/// How closely every indexed image matches each of a list of prompts.
public struct PromptScores: Sendable, Equatable {
  /// Absolute paths, one per row.
  public let paths: [String]
  public let prompts: Int
  /// Cosine similarities, `paths.count × prompts`, row-major.
  public let scores: [Float]
  public let model: String

  public init(paths: [String], prompts: Int, scores: [Float], model: String) {
    self.paths = paths
    self.prompts = prompts
    self.scores = scores
    self.model = model
  }
}

/// The pictures in another folder, sorted by whether an album already has them.
public struct FolderComparison: Sendable, Equatable {
  public struct Match: Sendable, Equatable {
    /// The picture in the other folder.
    public let file: ImageRecord
    /// The album's own copy of it.
    public let existing: String
    /// Byte for byte the same file; otherwise the same picture saved again.
    public let isExact: Bool
    public let similarity: Double

    public init(file: ImageRecord, existing: String, isExact: Bool, similarity: Double) {
      self.file = file
      self.existing = existing
      self.isExact = isExact
      self.similarity = similarity
    }
  }

  /// Not in the album.
  public let new: [ImageRecord]
  /// Already in the album.
  public let present: [Match]
  /// Could not be opened as pictures, so nothing is known about them.
  public let unreadable: [String]

  public init(new: [ImageRecord], present: [Match], unreadable: [String] = []) {
    self.new = new
    self.present = present
    self.unreadable = unreadable
  }
}

public struct DuplicatesResponse: Decodable, Sendable, Equatable {
  public let groups: [DuplicateGroup]
  public let redundant: Int
  public let reclaimable: Int64
  public let threshold: Double

  public init(groups: [DuplicateGroup], redundant: Int, reclaimable: Int64, threshold: Double) {
    self.groups = groups
    self.redundant = redundant
    self.reclaimable = reclaimable
    self.threshold = threshold
  }
}
