import AppKit
import ApplicationServices
import CaptureCore

// The refcon tells the two registration levels apart.
private let viaApp = 1, viaElement = 2

/// AX delivers notifications on the run loop the observer's source was added to: the main one.
let probeCallback: AXObserverCallback = { _, element, notification, refcon in
    let via = refcon.map { Int(bitPattern: $0) } == viaApp ? "app" : "element"
    let name = notification as String
    nonisolated(unsafe) let element = element  // the callback already runs on the main thread
    MainActor.assumeIsolated { Probe.shared?.notified(element, name: name, via: via) }
}

/// Watches the frontmost allowlisted app. It reads Accessibility attributes and never sets one that changes content or
/// selection. The only attributes it sets are the web accessibility switches (`AXManualAccessibility`,
/// `AXEnhancedUserInterface`) on browsers and Slack, which it resets to false at exit.
@MainActor
final class Probe {
    static var shared: Probe?

    static let appNotifications = [AXName.focusedUIElementChanged, AXName.valueChanged, AXName.selectedTextChanged]
    static let elementNotifications = [AXName.valueChanged, AXName.selectedTextChanged]
    /// Checked in order until the focused element is a field. The first retry sets nothing, to tell a lazy tree from a flag.
    static let enableFlags: [String?] = [nil, "AXManualAccessibility", "AXEnhancedUserInterface"]

    let recorder: Recorder
    let out: URL
    let enable: Bool
    let enableDelay: Double
    /// Samples the grant only: no app is tracked and no element is read.
    let trustOnly: Bool
    var trusted = false
    var lastFront: pid_t = 0
    var observers: [pid_t: AXObserver] = [:]
    var bundleIDs: [pid_t: String] = [:]  // allowlisted pids only
    var watched: [pid_t: (AXUIElement, String)] = [:]
    var flagsSet: [(pid_t, String)] = []
    var finished = false

    init(recorder: Recorder, out: URL, enable: Bool, enableDelay: Double, trustOnly: Bool) {
        (self.recorder, self.out, self.enable, self.enableDelay, self.trustOnly) = (recorder, out, enable, enableDelay, trustOnly)
    }

    func start() {
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 1.0)
        trusted = AXIsProcessTrusted()
        recorder.trust(trusted, status: systemWideStatus())
        Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            MainActor.assumeIsolated { Probe.shared?.tick() }
        }
        if trustOnly {
            flush()
            return
        }
        if !trusted { recordDenied() }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { note in
            let pid = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier
            MainActor.assumeIsolated { if let pid { Probe.shared?.frontmost(pid) } }
        }
        if let front = NSWorkspace.shared.frontmostApplication { frontmost(front.processIdentifier) }
        flush()
    }

    /// Samples trust, catches activations the notification missed, and writes the file when it changed.
    func tick() {
        let now = AXIsProcessTrusted()
        if now != trusted {
            trusted = now
            recorder.trust(now, status: systemWideStatus())
            lastFront = 0
        }
        if !trustOnly, let front = NSWorkspace.shared.frontmostApplication?.processIdentifier, front != lastFront { frontmost(front) }
        if recorder.dirty { flush() }
    }

    func frontmost(_ pid: pid_t) {
        guard pid != lastFront else { return }
        lastFront = pid
        let app = NSRunningApplication(processIdentifier: pid)
        let id = app?.bundleIdentifier
        let version = Allowlist.permits(id) ? app?.bundleURL.flatMap { Bundle(url: $0)?.infoDictionary?["CFBundleShortVersionString"] as? String } : nil
        guard recorder.activation(bundleID: id, version: version), let id, trusted else { return }
        bundleIDs[pid] = id
        let appElement = AXUIElementCreateApplication(pid)
        if observers[pid] != nil {
            queryFocused(pid, reason: "activation")
            return
        }
        var observer: AXObserver?
        let err = AXObserverCreate(pid, probeCallback, &observer)
        recorder.registration(app: id, name: "observer_create", status: AXStatus.describe(err.rawValue))
        guard err == .success, let observer else { return }
        observers[pid] = observer
        for n in Self.appNotifications {
            let e = AXObserverAddNotification(observer, appElement, n as CFString, UnsafeMutableRawPointer(bitPattern: viaApp))
            recorder.registration(app: id, name: "app:" + n, status: AXStatus.describe(e.rawValue))
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode)
        if enable && Allowlist.webContent.contains(id) {
            after(enableDelay) { $0.enableStep(pid, step: 0, setStatus: nil) }
        } else {
            queryFocused(pid, reason: "activation")
        }
    }

    /// Checks the focused element, and if no field is reached sets the next web accessibility flag and checks again.
    func enableStep(_ pid: pid_t, step: Int, setStatus: String?) {
        guard let id = bundleIDs[pid] else { return }
        let app = AXUIElementCreateApplication(pid)
        var value: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(app, "AXFocusedUIElement" as CFString, &value)
        var role: String?, subrole: String?, reached = false
        if err == .success, let value, CFGetTypeID(value) == AXUIElementGetTypeID() {
            let element = AXElement(ref: value as! AXUIElement)
            role = element.string(AXName.role).value
            subrole = element.string(AXName.subrole).value
            if FieldPolicy.isSecure(role: role, subrole: subrole) {
                reached = true  // a secure field gets no further call
            } else {
                var settable: [String: Bool] = [:]
                for a in Snapshot.settableChecked { settable[a] = element.isSettable(a).value }
                reached = FieldPolicy.isEditable(role: role, settable: settable) { element.hasElement(AXName.editableAncestor) }
            }
        }
        let label = step == 0 ? "none" : (Self.enableFlags[step - 1] ?? "none_retry")
        recorder.enableStep(app: id, flag: label, setStatus: setStatus,
                            focusStatus: AXStatus.describe(err.rawValue), role: role, subrole: subrole, reachedField: reached)
        guard !reached, step < Self.enableFlags.count else {
            queryFocused(pid, reason: "activation")
            return
        }
        var status: String?
        if let flag = Self.enableFlags[step] {
            let set = AXUIElementSetAttributeValue(app, flag as CFString, kCFBooleanTrue)
            if set == .success { flagsSet.append((pid, flag)) }
            status = AXStatus.describe(set.rawValue)
        }
        after(enableDelay) { [status] in $0.enableStep(pid, step: step + 1, setStatus: status) }
    }

    func queryFocused(_ pid: pid_t, reason: String) {
        guard let id = bundleIDs[pid] else { return }
        var value: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(AXUIElementCreateApplication(pid), "AXFocusedUIElement" as CFString, &value)
        guard err == .success, let value, CFGetTypeID(value) == AXUIElementGetTypeID() else {
            recorder.focusQueryFailed(app: id, status: AXStatus.describe(err.rawValue))
            return
        }
        let element = value as! AXUIElement
        let snap = recorder.snapshot(app: id, kind: "query", name: reason, via: nil, element: AXElement(ref: element))
        watch(element, pid: pid, app: id, snap)
    }

    func notified(_ element: AXUIElement, name: String, via: String) {
        var pid: pid_t = 0
        guard AXUIElementGetPid(element, &pid) == .success, let id = bundleIDs[pid] else { return }
        let snap = recorder.snapshot(app: id, kind: "notification", name: name, via: via, element: AXElement(ref: element))
        if name == AXName.focusedUIElementChanged { watch(element, pid: pid, app: id, snap) }
    }

    /// Moves the element-level registrations to the newly focused editable element.
    func watch(_ element: AXUIElement, pid: pid_t, app: String, _ snap: ElementSnapshot?) {
        guard let observer = observers[pid] else { return }
        if let (old, _) = watched[pid] {
            if CFEqual(old, element) { return }
            for n in Self.elementNotifications { AXObserverRemoveNotification(observer, old, n as CFString) }
            watched[pid] = nil
        }
        guard let snap, snap.editable == true, snap.secureSkipped != true else { return }
        let key = Recorder.kindKey(app: app, snap)
        for n in Self.elementNotifications {
            let e = AXObserverAddNotification(observer, element, n as CFString, UnsafeMutableRawPointer(bitPattern: viaElement))
            recorder.elementRegistration(key: key, notification: n, status: AXStatus.describe(e.rawValue))
        }
        watched[pid] = (element, key)
    }

    func recordDenied() {
        var value: CFTypeRef?
        let sw = AXUIElementCopyAttributeValue(AXUIElementCreateSystemWide(), "AXFocusedApplication" as CFString, &value)
        recorder.denied("system_wide_focused_application", AXStatus.describe(sw.rawValue))
        guard let app = NSWorkspace.shared.runningApplications.first(where: { Allowlist.permits($0.bundleIdentifier) }),
              let id = app.bundleIdentifier else { return }
        recorder.denied("allowlisted_app_used", id)
        let element = AXUIElementCreateApplication(app.processIdentifier)
        let focused = AXUIElementCopyAttributeValue(element, "AXFocusedUIElement" as CFString, &value)
        recorder.denied("app_focused_ui_element", AXStatus.describe(focused.rawValue))
        var observer: AXObserver?
        let create = AXObserverCreate(app.processIdentifier, probeCallback, &observer)
        recorder.denied("observer_create", AXStatus.describe(create.rawValue))
        if let observer {
            let add = AXObserverAddNotification(observer, element, AXName.focusedUIElementChanged as CFString, UnsafeMutableRawPointer(bitPattern: viaApp))
            recorder.denied("observer_add_notification", AXStatus.describe(add.rawValue))
        }
    }

    func systemWideStatus() -> String {
        var value: CFTypeRef?
        return AXStatus.describe(AXUIElementCopyAttributeValue(AXUIElementCreateSystemWide(), "AXFocusedApplication" as CFString, &value).rawValue)
    }

    func after(_ seconds: Double, _ body: @escaping @MainActor (Probe) -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
            MainActor.assumeIsolated { if let p = Probe.shared, !p.finished { body(p) } }
        }
    }

    func flush() {
        do { try recorder.write(to: out) } catch { FileHandle.standardError.write(Data("r02-probe: write failed\n".utf8)) }
    }

    func finish() {
        guard !finished else { return }
        finished = true
        for (pid, flag) in flagsSet {
            let e = AXUIElementSetAttributeValue(AXUIElementCreateApplication(pid), flag as CFString, kCFBooleanFalse)
            if let id = bundleIDs[pid] { recorder.flagRestored(app: id, flag: flag, status: AXStatus.describe(e.rawValue)) }
        }
        do { try recorder.write(to: out, ended: true) } catch { FileHandle.standardError.write(Data("r02-probe: write failed\n".utf8)) }
        let o = recorder.output
        print("r02-probe watch: trusted_at_start=\(o.trustedAtStart ?? false) events=\(o.events.count) apps=\(o.apps.count) "
              + "non_allowlisted_activations=\(o.nonAllowlistedActivations) secure_skipped=\(o.secureSkipped)")
    }
}
