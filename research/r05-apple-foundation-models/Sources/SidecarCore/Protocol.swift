import Foundation
import FoundationModels

// Wire types of the JSON Lines protocol (README.md, "Protocol"). Field names are the wire names.

public enum WritingTask: String, Codable, Sendable {
    case proofread, rewrite, tone
}

public enum Tone: String, Codable, Sendable {
    case formal, friendly
}

public struct Request: Decodable, Sendable {
    public var type: String
    public var id: String
    public var task: WritingTask?
    public var text: String?
    public var locale: String?
    public var tone: Tone?
    public var timeout_ms: Int?
    public var locales: [String]?
}

public struct Edit: Sendable, Equatable {
    public var text: String
    public var changes: [String]
    public init(text: String, changes: [String]) {
        self.text = text
        self.changes = changes
    }
}

public struct Response: Encodable, Sendable, Equatable {
    public var id: String?
    public var type = "result"
    public var ok: Bool
    public var text: String?
    public var changes: [String]?
    public var error: ErrorCode?
    public var detail: [String: Int]?
    public var elapsed_ms: Double?
    // status only
    public var availability: String?
    public var supported_languages: [String]?
    public var locale_supported: [String: Bool]?
    public var context_size: Int?

    static func failure(_ id: String?, _ error: ErrorCode, detail: [String: Int]? = nil) -> Response {
        Response(id: id, ok: false, error: error, detail: detail)
    }
}

/// The model seam: the live implementation is `SystemModelBackend`; tests inject fakes, so `swift test` never needs the model.
public protocol ModelBackend: Sendable {
    var availability: SystemLanguageModel.Availability { get }
    func supportsLocale(_ locale: Locale) -> Bool
    var supportedLanguages: [String] { get }
    var contextSize: Int { get }
    func generate(task: WritingTask, text: String, locale: Locale, tone: Tone) async throws -> Edit
}
