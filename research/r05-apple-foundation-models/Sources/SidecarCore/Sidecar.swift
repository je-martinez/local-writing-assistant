import Foundation
import FoundationModels

/// Handles one JSON line at a time and emits exactly one response line per generate or status request.
/// Logs carry only ids, timings and error codes, never text.
public actor Sidecar {
    public static let defaultTimeoutMs = 120_000

    let backend: any ModelBackend
    let emit: @Sendable (Data) -> Void
    let log: @Sendable (String) -> Void
    var inFlight: [String: Task<Void, Never>] = [:]

    public init(backend: any ModelBackend, emit: @escaping @Sendable (Data) -> Void, log: @escaping @Sendable (String) -> Void) {
        self.backend = backend
        self.emit = emit
        self.log = log
    }

    public func handle(_ line: String) {
        guard let request = try? JSONDecoder().decode(Request.self, from: Data(line.utf8)) else {
            // Recover the id if the line is JSON with a string id, so the client can match the error.
            let id = (try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any])?["id"] as? String
            return send(.failure(id, .invalidRequest))
        }
        switch request.type {
        case "generate": start(request)
        case "cancel":
            log("id=\(request.id) event=cancel found=\(inFlight[request.id] != nil)")
            inFlight[request.id]?.cancel()
        case "status": send(status(request))
        default: send(.failure(request.id, .invalidRequest))
        }
    }

    /// Waits for every in-flight request, for a clean exit at end of input.
    public func drain() async {
        for task in inFlight.values { await task.value }
    }

    func status(_ request: Request) -> Response {
        let availability: String
        switch backend.availability {
        case .available: availability = "available"
        case .unavailable(let reason): availability = errorCode(for: reason).rawValue
        }
        let locales = request.locales ?? []
        return Response(
            id: request.id, type: "status", ok: true,
            availability: availability,
            supported_languages: backend.supportedLanguages.sorted(),
            locale_supported: Dictionary(locales.map { ($0, backend.supportsLocale(Locale(identifier: $0))) }, uniquingKeysWith: { a, _ in a }),
            context_size: backend.contextSize)
    }

    func start(_ request: Request) {
        let id = request.id
        guard inFlight[id] == nil else { return send(.failure(id, .duplicateId)) }
        guard !id.isEmpty, let task = request.task, let text = request.text, !text.isEmpty,
              let localeId = request.locale, !localeId.isEmpty
        else { return send(.failure(id, .invalidRequest)) }
        let timeoutMs = request.timeout_ms ?? Self.defaultTimeoutMs
        let locale = Locale(identifier: localeId)
        let tone = request.tone ?? .formal
        let backend = self.backend
        log("id=\(id) event=start task=\(task.rawValue)")
        inFlight[id] = Task {
            let clock = ContinuousClock()
            let started = clock.now
            var response: Response
            do {
                let edit = try await withTimeout(ms: timeoutMs) {
                    // Availability and locale are checked before every request: the model can become unavailable at any time.
                    if case .unavailable(let reason) = backend.availability { throw errorCode(for: reason) }
                    guard backend.supportsLocale(locale) else { throw ErrorCode.unsupportedLocale }
                    return try await backend.generate(task: task, text: text, locale: locale, tone: tone)
                }
                response = Response(id: id, ok: true, text: edit.text, changes: edit.changes)
            } catch {
                let (code, detail) = mapError(error)
                response = .failure(id, code, detail: detail)
            }
            // A cancelled request never returns text, even if the model finished first.
            if Task.isCancelled { response = .failure(id, .cancelled) }
            let elapsed = clock.now - started
            response.elapsed_ms = Double(elapsed.components.seconds) * 1000 + Double(elapsed.components.attoseconds) / 1e15
            finish(response)  // the Task inherits actor isolation
        }
    }

    func finish(_ response: Response) {
        guard let id = response.id else { return }
        inFlight[id] = nil
        log("id=\(id) event=done ms=\(Int(response.elapsed_ms ?? 0)) code=\(response.error?.rawValue ?? "ok")")
        send(response)
    }

    func send(_ response: Response) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        guard var data = try? encoder.encode(response) else { return }
        data.append(0x0A)
        emit(data)
    }
}

/// Runs `operation`, throwing `ErrorCode.timeout` if it takes longer than `ms`.
func withTimeout<T: Sendable>(ms: Int, _ operation: @escaping @Sendable () async throws -> T) async throws -> T {
    try await withThrowingTaskGroup(of: T.self) { group in
        group.addTask { try await operation() }
        group.addTask {
            try await Task.sleep(for: .milliseconds(ms))
            throw ErrorCode.timeout
        }
        defer { group.cancelAll() }
        return try await group.next()!
    }
}
