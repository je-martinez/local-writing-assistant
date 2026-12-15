import Foundation
import FoundationModels

/// Handles one JSON line at a time and emits exactly one response line per generate or status request.
/// Logs carry only a sidecar-generated sequence number, timings and error codes: never text, never wire ids.
public actor Sidecar {
    public static let defaultTimeoutMs = 120_000
    /// Model calls allowed at once, counting cancelled ones that have not unwound yet.
    public static let defaultMaxRunning = 4

    struct Pending {
        let seq: Int
        let started: ContinuousClock.Instant
        var generation: Task<Void, Never>?
        var timer: Task<Void, Never>?
    }

    let backend: any ModelBackend
    let emit: @Sendable (Data) -> Void
    let log: @Sendable (String) -> Void
    let maxRunning: Int
    /// Requests still waiting for their reply, by wire id.
    var inFlight: [String: Pending] = [:]
    /// Every model call until it actually ends, by sequence number, with the time the actor started handling
    /// its reply, before logging and writing it.
    var running: [Int: ContinuousClock.Instant?] = [:]
    var nextSeq = 0

    public init(backend: any ModelBackend, maxRunning: Int = defaultMaxRunning,
                emit: @escaping @Sendable (Data) -> Void, log: @escaping @Sendable (String) -> Void) {
        self.backend = backend
        self.maxRunning = maxRunning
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

    /// At end of input: waits up to `grace` for every model call, including cancelled ones still
    /// unwinding, then returns and logs only how many it abandons.
    @discardableResult
    public func drain(grace: Duration = .seconds(10)) async -> Int {
        let deadline = ContinuousClock.now + grace
        while !running.isEmpty && ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(10))
        }
        log("event=drain abandoned=\(running.count)")
        return running.count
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
        guard running.count < maxRunning else { return send(.failure(id, .busy)) }
        let timeoutMs = request.timeout_ms ?? Self.defaultTimeoutMs
        let locale = Locale(identifier: localeId)
        let tone = request.tone ?? .formal
        let backend = self.backend
        nextSeq += 1
        let seq = nextSeq
        var pending = Pending(seq: seq, started: ContinuousClock.now)
        running[seq] = .some(nil)
        log("req=\(seq) event=start task=\(task.rawValue)")
        // Both tasks inherit actor isolation, so neither runs before `inFlight[id]` is set below.
        pending.generation = Task {
            var enteredModel = false
            var response: Response
            do {
                // Availability and locale are checked before every request: the model can become unavailable at any time.
                if case .unavailable(let reason) = backend.availability { throw errorCode(for: reason) }
                guard backend.supportsLocale(locale) else { throw ErrorCode.unsupportedLocale }
                try Task.checkCancellation()  // never enter the backend path for a request already cancelled
                enteredModel = true  // entry into the backend path, set before the backend wrapper is called
                let edit = try await backend.generate(task: task, text: text, locale: locale, tone: tone)
                response = Response(id: id, ok: true, text: edit.text, changes: edit.changes)
            } catch {
                let (code, detail) = mapError(error)
                response = .failure(id, code, detail: detail)
            }
            if !complete(id, seq, response), let repliedAt = running[seq] ?? nil {
                // The reply was handled first (cancel or timeout). Log the rounded, sidecar-observed time from the
                // actor's reply handling to its handling of this completion. It does not time the SDK call itself.
                let ms = (ContinuousClock.now - repliedAt) / .milliseconds(1)
                log("req=\(seq) event=late after_reply_ms=\(String(format: "%.1f", ms)) entered_model=\(enteredModel) code=\(response.error?.rawValue ?? "ok")")
            }
            running[seq] = nil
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
        running[seq] = ContinuousClock.now
        pending.generation?.cancel()
        pending.timer?.cancel()
        var response = reply
        let elapsed = ContinuousClock.now - pending.started
        response.elapsed_ms = Double(elapsed.components.seconds) * 1000 + Double(elapsed.components.attoseconds) / 1e15
        log("req=\(seq) event=done ms=\(Int(response.elapsed_ms ?? 0)) code=\(response.error?.rawValue ?? "ok")")
        send(response)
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
