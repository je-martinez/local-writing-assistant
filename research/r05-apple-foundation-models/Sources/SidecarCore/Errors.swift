import Foundation
import FoundationModels

/// Typed error codes. They carry no input or output text, so they are safe to log.
public enum ErrorCode: String, Codable, Sendable, Error {
    // SystemLanguageModel.Availability.UnavailableReason
    case deviceNotEligible = "device_not_eligible"
    case appleIntelligenceNotEnabled = "apple_intelligence_not_enabled"
    case modelNotReady = "model_not_ready"
    case modelUnavailable = "model_unavailable"  // a reason this SDK does not define yet
    case assetsUnavailable = "assets_unavailable"
    // Request validation
    case invalidRequest = "invalid_request"
    case duplicateId = "duplicate_id"
    case busy  // too many model calls still running, counting cancelled ones not yet unwound
    case unsupportedLocale = "unsupported_locale"
    // Generation
    case guardrailViolation = "guardrail_violation"
    case refusal
    case contextWindowExceeded = "context_window_exceeded"
    case rateLimited = "rate_limited"
    case concurrentRequests = "concurrent_requests"
    case decodingFailure = "decoding_failure"
    case timeout
    case cancelled
    case generationFailed = "generation_failed"
}

public func errorCode(for reason: SystemLanguageModel.Availability.UnavailableReason) -> ErrorCode {
    switch reason {
    case .deviceNotEligible: .deviceNotEligible
    case .appleIntelligenceNotEnabled: .appleIntelligenceNotEnabled
    case .modelNotReady: .modelNotReady
    @unknown default: .modelUnavailable
    }
}

/// Maps any error to a code plus numeric detail. SDK messages are dropped: they may quote the prompt.
public func mapError(_ error: any Error) -> (code: ErrorCode, detail: [String: Int]?) {
    switch error {
    case let code as ErrorCode:
        return (code, nil)
    case is CancellationError:
        return (.cancelled, nil)
    case let error as LanguageModelError:
        switch error {
        case .contextSizeExceeded(let info):
            return (.contextWindowExceeded, ["context_size": info.contextSize, "token_count": info.tokenCount])
        case .guardrailViolation: return (.guardrailViolation, nil)
        case .refusal: return (.refusal, nil)
        case .rateLimited: return (.rateLimited, nil)
        case .timeout: return (.timeout, nil)
        case .unsupportedLanguageOrLocale: return (.unsupportedLocale, nil)
        case .unsupportedCapability, .unsupportedTranscriptContent, .unsupportedGenerationGuide:
            return (.generationFailed, nil)
        @unknown default: return (.generationFailed, nil)
        }
    case let error as SystemLanguageModel.Error:
        switch error {
        case .assetsUnavailable: return (.assetsUnavailable, nil)
        @unknown default: return (.modelUnavailable, nil)
        }
    case let error as LanguageModelSession.Error:
        switch error {
        case .concurrentRequests: return (.concurrentRequests, nil)
        default: return (.generationFailed, nil)
        }
    case is GeneratedContent.ParsingError:
        return (.decodingFailure, nil)
    default:
        return (.generationFailed, nil)
    }
}
