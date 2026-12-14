import Foundation
import FoundationModels

/// Handles one JSON line at a time and emits exactly one response line per generate or status request.
/// Logs carry only a sidecar-generated sequence number, timings and error codes: never text, never wire ids.
public actor Sidecar {
    public static let defaultTimeoutMs = 120_000

    struct Pending {
        let seq: Int
        let started: ContinuousClock.Instant
        var generation: Task<Void, Never>?
        var timer: Task<Void, Never>?
    }

    let backend: any ModelBackend
    let emit: @Sendable (Data) -> Void
    let log: @Sendable (String) -> Void
    var inFlight: [String: Pending] = [:]
    var nextSeq = 0
    var drainWaiters: [CheckedContinuation<Void, Never>] = []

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
            guard let pending = inFlight[request.id] else { return log("event=cancel found=false") }
            log("req=\(pending.seq) event=cancel")
            complete(request.id, pending.seq, .failure(request.id, .cancelled))
        case "status": send(status(request))
        default: send(.failure(request.id, .invalidRequest))
        }
    }

    /// Waits until every in-flight request has replied, for a clean exit at end of input.
    /// It does not wait for a backend that ignores cancellation: its late result is discarded.
    public func drain() async {
        while !inFlight.isEmpty {
            await withCheckedContinuation { drainWaiters.append($0) }
        }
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
        nextSeq += 1
        let seq = nextSeq
        var pending = Pending(seq: seq, started: ContinuousClock.now)
        log("req=\(seq) event=start task=\(task.rawValue)")
        // Both tasks inherit actor isolation, so neither runs before `inFlight[id]` is set below.
        pending.generation = Task {
            let started = ContinuousClock.now
            var response: Response
            do {
                // Availability and locale are checked before every request: the model can become unavailable at any time.
                if case .unavailable(let reason) = backend.availability { throw errorCode(for: reason) }
                guard backend.supportsLocale(locale) else { throw ErrorCode.unsupportedLocale }
                try Task.checkCancellation()  // never enter the SDK for a request already cancelled
                let edit = try await backend.generate(task: task, text: text, locale: locale, tone: tone)
                response = Response(id: id, ok: true, text: edit.text, changes: edit.changes)
            } catch {
                let (code, detail) = mapError(error)
                response = .failure(id, code, detail: detail)
            }
            if !complete(id, seq, response) {
                // The reply already went out (cancel or timeout); record when the model call actually ended.
                log("req=\(seq) event=late ms=\(Int((ContinuousClock.now - started) / .milliseconds(1))) code=\(response.error?.rawValue ?? "ok")")
            }
        }
        // The timeout replies on its own, without waiting for the backend to unwind.
        pending.timer = Task {
            try? await Task.sleep(for: .milliseconds(timeoutMs))
            if !Task.isCancelled { complete(id, seq, .failure(id, .timeout)) }
        }
        inFlight[id] = pending
    }

    /// Sends the first reply for request `seq` and ignores later ones, so a cancelled or timed-out
    /// request never returns text, even if the backend finishes afterwards.
    @discardableResult
    func complete(_ id: String, _ seq: Int, _ reply: Response) -> Bool {
        guard let pending = inFlight[id], pending.seq == seq else { return false }
        inFlight[id] = nil
        pending.generation?.cancel()
        pending.timer?.cancel()
        var response = reply
        let elapsed = ContinuousClock.now - pending.started
        response.elapsed_ms = Double(elapsed.components.seconds) * 1000 + Double(elapsed.components.attoseconds) / 1e15
        log("req=\(seq) event=done ms=\(Int(response.elapsed_ms ?? 0)) code=\(response.error?.rawValue ?? "ok")")
        send(response)
        if inFlight.isEmpty {
            drainWaiters.forEach { $0.resume() }
            drainWaiters.removeAll()
        }
        return true
    }

    func send(_ response: Response) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        guard var data = try? encoder.encode(response) else { return }
        data.append(0x0A)
        emit(data)
    }
}
