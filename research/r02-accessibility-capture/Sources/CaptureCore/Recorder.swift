import Foundation

/// Collects one run's metadata and writes it as JSON. It is the only path from an element to the output, so the
/// allowlist check comes before any element is read.
public final class Recorder {
    public struct EnableStep: Codable, Equatable, Sendable {
        public var tMs: Int
        /// `none` for the check before any flag, otherwise the flag set before this check.
        public var flag: String
        public var setStatus: String?
        public var focusStatus: String
        public var focusedRole: String?
        public var focusedSubrole: String?
        public var reachedField: Bool
    }

    public struct AppInfo: Codable, Equatable, Sendable {
        public var version: String?
        public var registrations: [String: String] = [:]
        public var enablement: [EnableStep] = []
        public var flagsRestored: [String: String] = [:]
    }

    public struct Event: Codable, Equatable, Sendable {
        public var tMs: Int
        public var app: String?
        /// `activation`, `query`, `notification`, `focus_query` or `trust`.
        public var kind: String
        public var name: String?
        /// For notifications: `app` or `element`, the level the notification was registered on.
        public var via: String?
        /// Key into `elementKinds`.
        public var element: String?
        public var snapshot: ElementSnapshot?
        public var trusted: Bool?
        public var status: String?
    }

    public struct Output: Codable, Equatable, Sendable {
        public var probe = "r02-probe"
        public var mode: String
        public var startedAt: String
        public var osVersion: String
        public var plannedSeconds: Int?
        public var endedAtMs: Int?
        public var trustedAtStart: Bool?
        public var denied: [String: String] = [:]
        public var apps: [String: AppInfo] = [:]
        public var elementKinds: [String: ElementKind] = [:]
        public var events: [Event] = []
        public var nonAllowlistedActivations = 0
        public var nonAllowlistedEvents = 0
        public var secureSkipped = 0
        public var fixtureWordOffsets = Fixtures.wordOffsets
    }

    public private(set) var output: Output
    public private(set) var dirty = false
    private let start = ContinuousClock.now

    public init(mode: String, plannedSeconds: Int?, osVersion: String, startedAt: String) {
        output = Output(mode: mode, startedAt: startedAt, osVersion: osVersion, plannedSeconds: plannedSeconds)
    }

    public var elapsedMs: Int {
        let c = (ContinuousClock.now - start).components
        return Int(c.seconds) * 1000 + Int(c.attoseconds / 1_000_000_000_000_000)
    }

    private func append(_ e: Event) {
        output.events.append(e)
        dirty = true
    }

    /// True for an allowlisted app. Any other app is only counted.
    @discardableResult
    public func activation(bundleID: String?, version: String?) -> Bool {
        guard let id = bundleID, Allowlist.permits(id) else {
            output.nonAllowlistedActivations += 1
            dirty = true
            return false
        }
        if output.apps[id] == nil { output.apps[id] = AppInfo(version: version) }
        append(Event(tMs: elapsedMs, app: id, kind: "activation"))
        return true
    }

    /// Reads `element` through `Snapshot` and records the result. Returns nil, without reading, for an app that is not allowlisted.
    @discardableResult
    public func snapshot(app: String, kind: String, name: String?, via: String?, element: ElementReader) -> ElementSnapshot? {
        guard Allowlist.permits(app) else {
            output.nonAllowlistedEvents += 1
            dirty = true
            return nil
        }
        let (snap, elementKind) = Snapshot.take(element)
        let key = Self.kindKey(app: app, snap)
        if let elementKind, output.elementKinds[key] == nil { output.elementKinds[key] = elementKind }
        if snap.secureSkipped == true { output.secureSkipped += 1 }
        append(Event(tMs: elapsedMs, app: app, kind: kind, name: name, via: via, element: key, snapshot: snap))
        return snap
    }

    public static func kindKey(app: String, _ s: ElementSnapshot) -> String {
        "\(app)|\(s.role ?? "-")|\(s.subrole ?? "-")"
    }

    public func registration(app: String, name: String, status: String) {
        guard Allowlist.permits(app) else { return }
        output.apps[app, default: AppInfo()].registrations[name] = status
        dirty = true
    }

    public func elementRegistration(key: String, notification: String, status: String) {
        guard output.elementKinds[key] != nil else { return }
        output.elementKinds[key]?.elementNotifications[notification] = status
        dirty = true
    }

    public func enableStep(app: String, flag: String, setStatus: String?, focusStatus: String,
                           role: String?, subrole: String?, reachedField: Bool) {
        guard Allowlist.permits(app) else { return }
        output.apps[app, default: AppInfo()].enablement.append(
            EnableStep(tMs: elapsedMs, flag: flag, setStatus: setStatus, focusStatus: focusStatus,
                       focusedRole: role, focusedSubrole: subrole, reachedField: reachedField))
        dirty = true
    }

    public func flagRestored(app: String, flag: String, status: String) {
        guard Allowlist.permits(app) else { return }
        output.apps[app, default: AppInfo()].flagsRestored[flag] = status
        dirty = true
    }

    public func focusQueryFailed(app: String, status: String) {
        guard Allowlist.permits(app) else { return }
        append(Event(tMs: elapsedMs, app: app, kind: "focus_query", status: status))
    }

    public func trust(_ trusted: Bool, status: String) {
        if output.trustedAtStart == nil { output.trustedAtStart = trusted }
        append(Event(tMs: elapsedMs, kind: "trust", trusted: trusted, status: status))
    }

    public func denied(_ name: String, _ status: String) {
        output.denied[name] = status
        dirty = true
    }

    public func json() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(output)
    }

    public func write(to url: URL, ended: Bool = false) throws {
        if ended { output.endedAtMs = elapsedMs }
        try json().write(to: url, options: .atomic)
        dirty = false
    }
}
