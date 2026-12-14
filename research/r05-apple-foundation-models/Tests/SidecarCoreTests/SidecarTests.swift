import Foundation
import FoundationModels
import Synchronization
import Testing
@testable import SidecarCore

// No test touches SystemLanguageModel: availability, locales and generation come from FakeBackend.

struct FakeBackend: ModelBackend {
    var availability: SystemLanguageModel.Availability = .available
    var languages: Set<String> = ["en", "es"]
    var delay: Duration = .zero
    var ignoresCancellation = false
    var error: (any Error)?
    var output = Edit(text: "Synthetic output.", changes: ["synthetic change"])
    var calls = Calls()

    func supportsLocale(_ locale: Locale) -> Bool { languages.contains(locale.language.languageCode?.identifier ?? "") }
    var supportedLanguages: [String] { languages.sorted() }
    var contextSize: Int { 4096 }

    func generate(task: WritingTask, text: String, locale: Locale, tone: Tone) async throws -> Edit {
        calls.count.withLock { $0 += 1 }
        if ignoresCancellation {
            let ms = Int(delay / .milliseconds(1))
            await withCheckedContinuation { done in
                DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(ms)) { done.resume() }
            }
        } else {
            try await Task.sleep(for: delay)
        }
        if let error { throw error }
        return output
    }
}

final class Calls: Sendable {
    let count = Mutex(0)
}

extension Sidecar {
    /// Handles several lines in one actor turn, so no request task can start in between.
    func handleAtomically(_ lines: [String]) {
        for line in lines { handle(line) }
    }
}

final class Capture: Sendable {
    let lines = Mutex<[Data]>([])
    let logs = Mutex<[String]>([])

    var responses: [[String: Any]] {
        lines.withLock { $0 }.map { try! JSONSerialization.jsonObject(with: $0) as! [String: Any] }
    }
}

func run(_ backend: FakeBackend, _ lines: [String]) async -> Capture {
    let capture = Capture()
    let sidecar = Sidecar(
        backend: backend,
        emit: { data in capture.lines.withLock { $0.append(data) } },
        log: { line in capture.logs.withLock { $0.append(line) } })
    for line in lines { await sidecar.handle(line) }
    await sidecar.drain()
    return capture
}

func generate(_ id: String, task: String = "proofread", text: String = "Synthetic input.", locale: String = "en-US", extra: String = "") -> String {
    #"{"type":"generate","id":"\#(id)","task":"\#(task)","text":"\#(text)","locale":"\#(locale)"\#(extra)}"#
}

func expectError(_ response: [String: Any], _ code: ErrorCode, sourceLocation: SourceLocation = #_sourceLocation) {
    #expect(response["ok"] as? Bool == false, sourceLocation: sourceLocation)
    #expect(response["error"] as? String == code.rawValue, sourceLocation: sourceLocation)
    #expect(response["text"] == nil, "an error response must carry no text", sourceLocation: sourceLocation)
    #expect(response["changes"] == nil, sourceLocation: sourceLocation)
}

@Test func successReturnsStructuredEdit() async throws {
    let responses = await run(FakeBackend(), [generate("r1")]).responses
    #expect(responses.count == 1)
    let response = try #require(responses.first)
    #expect(response["id"] as? String == "r1")
    #expect(response["ok"] as? Bool == true)
    #expect(response["text"] as? String == "Synthetic output.")
    #expect(response["changes"] as? [String] == ["synthetic change"])
    #expect(response["elapsed_ms"] is Double)
}

@Test(arguments: [
    (SystemLanguageModel.Availability.UnavailableReason.deviceNotEligible, ErrorCode.deviceNotEligible),
    (.appleIntelligenceNotEnabled, .appleIntelligenceNotEnabled),
    (.modelNotReady, .modelNotReady),
])
func everyUnavailableReasonIsTyped(reason: SystemLanguageModel.Availability.UnavailableReason, code: ErrorCode) async throws {
    #expect(errorCode(for: reason) == code)
    let backend = FakeBackend(availability: .unavailable(reason))
    let capture = await run(backend, [generate("r1"), #"{"type":"status","id":"s1","locales":["en-US"]}"#])
    let byId = Dictionary(uniqueKeysWithValues: capture.responses.map { ($0["id"] as! String, $0) })
    expectError(try #require(byId["r1"]), code)
    #expect(byId["s1"]?["availability"] as? String == code.rawValue)
}

@Test func availabilityIsCheckedOnEveryRequest() async throws {
    // Same sidecar, model becomes unavailable between requests.
    final class Flip: @unchecked Sendable { var available = true }
    struct FlippingBackend: ModelBackend {
        let flip: Flip
        var availability: SystemLanguageModel.Availability { flip.available ? .available : .unavailable(.modelNotReady) }
        func supportsLocale(_ locale: Locale) -> Bool { true }
        var supportedLanguages: [String] { ["en"] }
        var contextSize: Int { 4096 }
        func generate(task: WritingTask, text: String, locale: Locale, tone: Tone) async throws -> Edit {
            Edit(text: "ok", changes: [])
        }
    }
    let flip = Flip()
    let capture = Capture()
    let sidecar = Sidecar(backend: FlippingBackend(flip: flip), emit: { d in capture.lines.withLock { $0.append(d) } }, log: { _ in })
    await sidecar.handle(generate("r1"))
    await sidecar.drain()
    flip.available = false
    await sidecar.handle(generate("r2"))
    await sidecar.drain()
    let responses = capture.responses
    #expect(responses[0]["ok"] as? Bool == true)
    expectError(responses[1], .modelNotReady)
}

@Test func statusReportsLocaleSupport() async throws {
    let line = #"{"type":"status","id":"s1","locales":["en-US","es-ES","ja-JP"]}"#
    let response = try #require(await run(FakeBackend(), [line]).responses.first)
    #expect(response["availability"] as? String == "available")
    #expect(response["locale_supported"] as? [String: Bool] == ["en-US": true, "es-ES": true, "ja-JP": false])
    #expect(response["supported_languages"] as? [String] == ["en", "es"])
    #expect(response["context_size"] as? Int == 4096)
}

@Test func unsupportedLocaleIsRejected() async throws {
    let response = try #require(await run(FakeBackend(), [generate("r1", locale: "ja-JP")]).responses.first)
    expectError(response, .unsupportedLocale)
}

@Test func cancelledRequestProducesNoText() async throws {
    let backend = FakeBackend(delay: .seconds(30))
    let started = ContinuousClock.now
    let capture = await run(backend, [generate("r1"), #"{"type":"cancel","id":"r1"}"#])
    #expect(ContinuousClock.now - started < .seconds(5), "cancellation must not wait for generation")
    let responses = capture.responses
    #expect(responses.count == 1)
    expectError(try #require(responses.first), .cancelled)
}

@Test(arguments: [
    (String?.some(#"{"type":"cancel","id":"r1"}"#), ErrorCode.cancelled),
    (nil, .timeout),
])
func nonCooperativeBackendDoesNotDelayTheReply(cancel: String?, code: ErrorCode) async throws {
    // The backend ignores cancellation and returns text after 1 s. The reply must not wait for it,
    // and the late text must never be emitted.
    let backend = FakeBackend(delay: .seconds(1), ignoresCancellation: true)
    let started = ContinuousClock.now
    let request = generate("r1", extra: cancel == nil ? #","timeout_ms":50"# : "")
    let capture = await run(backend, cancel.map { [request, $0] } ?? [request])
    #expect(ContinuousClock.now - started < .milliseconds(500), "the reply waited for the backend")
    expectError(try #require(capture.responses.first), code)
    try await Task.sleep(for: .milliseconds(1300))
    #expect(backend.calls.count.withLock { $0 } == 1, "the backend did run and finish")
    #expect(capture.responses.count == 1, "the late result must be discarded")
    let late = capture.logs.withLock { $0 }.filter { $0.contains("event=late") }
    #expect(late.count == 1 && late[0].hasPrefix("req=1 event=late ms=") && late[0].hasSuffix("code=ok"), "\(late)")
}

@Test func cancelledRequestNeverEntersTheModel() async throws {
    let backend = FakeBackend()
    let capture = Capture()
    let sidecar = Sidecar(backend: backend, emit: { d in capture.lines.withLock { $0.append(d) } }, log: { _ in })
    await sidecar.handleAtomically([generate("r1"), #"{"type":"cancel","id":"r1"}"#])
    await sidecar.drain()
    try await Task.sleep(for: .milliseconds(100))
    expectError(try #require(capture.responses.first), .cancelled)
    #expect(capture.responses.count == 1)
    #expect(backend.calls.count.withLock { $0 } == 0)
}

@Test func timeoutCancelsRequest() async throws {
    let backend = FakeBackend(delay: .seconds(30))
    let started = ContinuousClock.now
    let responses = await run(backend, [generate("r1", extra: #","timeout_ms":50"#)]).responses
    #expect(ContinuousClock.now - started < .seconds(5))
    expectError(try #require(responses.first), .timeout)
}

@Test func cancelOfUnknownIdIsANoOp() async throws {
    let capture = await run(FakeBackend(), [#"{"type":"cancel","id":"missing"}"#])
    #expect(capture.responses.isEmpty)
}

@Test(arguments: [
    #"{not json"#,
    #"{"type":"generate","id":"r1","task":"summarize","text":"x","locale":"en-US"}"#,
    #"{"type":"generate","id":"r1","task":"proofread","text":"","locale":"en-US"}"#,
    #"{"type":"generate","id":"r1","task":"proofread","text":"x"}"#,
    #"{"type":"generate","id":"r1","task":"tone","text":"x","locale":"en-US","tone":"angry"}"#,
    #"{"type":"translate","id":"r1"}"#,
])
func invalidRequestsAreTyped(line: String) async throws {
    let response = try #require(await run(FakeBackend(), [line]).responses.first)
    expectError(response, .invalidRequest)
    if line != #"{not json"# { #expect(response["id"] as? String == "r1", "the id is echoed when the line has one") }
}

@Test func duplicateInFlightIdIsRejected() async throws {
    let backend = FakeBackend(delay: .milliseconds(200))
    let responses = await run(backend, [generate("r1"), generate("r1")]).responses
    #expect(responses.count == 2)
    expectError(responses[0], .duplicateId)
    #expect(responses[1]["ok"] as? Bool == true)
}

@Test(arguments: [
    (LanguageModelError.guardrailViolation(.init(debugDescription: "synthetic")) as any Error, ErrorCode.guardrailViolation),
    (LanguageModelError.refusal(.init(explanation: "synthetic", debugDescription: "synthetic")), .refusal),
    (LanguageModelError.contextSizeExceeded(.init(contextSize: 4096, tokenCount: 5000, debugDescription: "synthetic")), .contextWindowExceeded),
    (LanguageModelError.rateLimited(.init(resetDate: nil, debugDescription: "synthetic")), .rateLimited),
    (LanguageModelError.timeout(.init(debugDescription: "synthetic")), .timeout),
    (LanguageModelError.unsupportedLanguageOrLocale(.init(languageCode: .init("xx"), debugDescription: "synthetic")), .unsupportedLocale),
    (LanguageModelError.unsupportedGenerationGuide(.init(schemaName: nil, debugDescription: "synthetic")), .generationFailed),
    (SystemLanguageModel.Error.assetsUnavailable(.init(debugDescription: "synthetic")), .assetsUnavailable),
    (LanguageModelSession.Error.concurrentRequests, .concurrentRequests),
    (GeneratedContent.ParsingError(rawContent: "synthetic", debugDescription: "synthetic"), .decodingFailure),
    (CancellationError(), .cancelled),
    (URLError(.notConnectedToInternet), .generationFailed),
])
func sdkErrorsMapToTypedCodes(error: any Error, code: ErrorCode) async throws {
    #expect(mapError(error).code == code)
    // And through the request pipeline, with no text in the response.
    let response = try #require(await run(FakeBackend(error: error), [generate("r1")]).responses.first)
    expectError(response, code)
}

@Test func contextOverflowReportsOnlyTokenCounts() async throws {
    let error = LanguageModelError.contextSizeExceeded(.init(contextSize: 4096, tokenCount: 5000, debugDescription: "synthetic"))
    let response = try #require(await run(FakeBackend(error: error), [generate("r1")]).responses.first)
    expectError(response, .contextWindowExceeded)
    #expect(response["detail"] as? [String: Int] == ["context_size": 4096, "token_count": 5000])
}

@Test func logsCarryNoTextAndNoWireIds() async throws {
    // Ids are caller-supplied, so they can carry text and control characters (a JSON-escaped newline here).
    let textId = #"SECRET-ID\nfm-sidecar forged line"#
    let backend = FakeBackend(delay: .milliseconds(100), output: Edit(text: "SECRET-OUTPUT", changes: ["SECRET-CHANGE"]))
    let capture = await run(backend, [
        generate("r1", text: "SECRET-INPUT"),
        generate("r2", text: "SECRET-INPUT", locale: "ja-JP"),
        generate(textId, text: "SECRET-INPUT"),
        #"{"type":"cancel","id":"\#(textId)"}"#,
        #"{"type":"cancel","id":"SECRET-UNKNOWN-ID"}"#,
    ])
    #expect(capture.responses.contains { $0["id"] as? String == "SECRET-ID\nfm-sidecar forged line" }, "the id still round-trips")
    let logs = capture.logs.withLock { $0 }
    #expect(logs.count == 9, "start and done for three requests, two cancels, one late model call: \(logs)")
    for line in logs {
        #expect(!line.contains("SECRET") && !line.contains("forged") && !line.contains("r1") && !line.contains("r2"),
                "log line leaks text or an id: \(line)")
        #expect(line.rangeOfCharacter(from: .newlines) == nil)
    }
}
