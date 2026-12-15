import Foundation
import FoundationModels

/// Structured output: the model fills this type through guided generation.
@Generable
struct GeneratedEdit {
    @Guide(description: "The complete corrected or rewritten text, in the same language as the input text.")
    var text: String
    @Guide(description: "A short list of the changes made, a few words each. Empty if nothing changed.", .maximumCount(8))
    var changes: [String]
}

/// The on-device system model only. There is no Private Cloud Compute model and no fallback of any kind.
public struct SystemModelBackend: ModelBackend {
    let model = SystemLanguageModel.default

    public init() {}

    public var availability: SystemLanguageModel.Availability { model.availability }
    public func supportsLocale(_ locale: Locale) -> Bool { model.supportsLocale(locale) }
    public var supportedLanguages: [String] { model.supportedLanguages.map(\.minimalIdentifier) }
    public var contextSize: Int { model.contextSize }

    public func generate(task: WritingTask, text: String, locale: Locale, tone: Tone) async throws -> Edit {
        // User text goes only in the prompt, never in the instructions (Apple's prompt-injection guidance).
        let session = LanguageModelSession(model: model, instructions: Self.instructions(task: task, locale: locale, tone: tone))
        let response = try await session.respond(
            to: "Text:\n\(text)", generating: GeneratedEdit.self,
            options: GenerationOptions(samplingMode: .greedy))
        return Edit(text: response.content.text, changes: response.content.changes)
    }

    static func instructions(task: WritingTask, locale: Locale, tone: Tone) -> String {
        let language = "The text is in the \(locale.identifier) locale. Answer in the same language as the text."
        switch task {
        case .proofread:
            return "You are a proofreader. Correct grammar, spelling and punctuation errors in the user's text. "
                + "Keep its language, meaning and wording otherwise unchanged. "
                + "If the text has no errors, return it exactly as it is. \(language)"
        case .rewrite:
            return "Rewrite the user's text to be shorter and clearer. "
                + "Keep the meaning, names, dates and numbers. \(language)"
        case .tone:
            return "Rewrite the user's text in a \(tone.rawValue) tone. "
                + "Keep the meaning, names, dates and numbers. \(language)"
        }
    }
}
