import AppKit
import ApplicationServices
import CaptureCore

// Read-only Accessibility probe for #2. Output is metadata only: stdout and stderr get counts and fixed messages, never text.
// Launch it with `open` (see README) so that the app bundle, not the terminal, is the process that holds the grant.

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("r02-probe: \(message)\n".utf8))
    exit(64)
}

func option(_ name: String, in args: [String]) -> String? {
    guard let i = args.firstIndex(of: name), i + 1 < args.count else { return nil }
    return args[i + 1]
}

func outURL(_ args: [String]) -> URL {
    guard let path = option("--out", in: args), path.hasPrefix("/") else { fail("--out <absolute path> is required") }
    return URL(fileURLWithPath: path)
}

let args = Array(CommandLine.arguments.dropFirst())
let os = ProcessInfo.processInfo.operatingSystemVersionString
let startedAt = ISO8601DateFormatter().string(from: Date())

switch args.first {
case "status":
    // Both checks are without a prompt: the option dictionary sets the prompt key to false.
    struct Status: Codable {
        var probe = "r02-probe", mode = "status"
        let checkedAt: String, osVersion: String, bundleID: String?, runningFromAppBundle: Bool
        let trusted: Bool, trustedWithNoPromptOption: Bool
    }
    let status = Status(checkedAt: startedAt, osVersion: os, bundleID: Bundle.main.bundleIdentifier,
                        runningFromAppBundle: Bundle.main.bundlePath.hasSuffix(".app"),
                        trusted: AXIsProcessTrusted(),
                        trustedWithNoPromptOption: AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": false] as CFDictionary))
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    do { try encoder.encode(status).write(to: outURL(args), options: .atomic) } catch { fail("write failed") }
    print("r02-probe status: trusted=\(status.trusted) bundle=\(status.bundleID ?? "none")")

case "watch":
    guard let s = option("--seconds", in: args), let seconds = Int(s), seconds > 0 else { fail("--seconds <N> is required") }
    let out = outURL(args)
    let enable = option("--enable", in: args) ?? "auto"
    guard enable == "auto" || enable == "off" else { fail("--enable auto|off") }
    let delay = option("--enable-delay-ms", in: args).flatMap(Double.init).map { $0 / 1000 } ?? 1.5
    let probe = Probe(recorder: Recorder(mode: "watch", plannedSeconds: seconds, osVersion: os, startedAt: startedAt),
                      out: out, enable: enable == "auto", enableDelay: delay, trustOnly: args.contains("--trust-only"))
    Probe.shared = probe
    signal(SIGTERM, SIG_IGN)
    let term = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
    term.setEventHandler { MainActor.assumeIsolated { Probe.shared?.finish(); exit(0) } }
    term.resume()
    // A background-only app: it can never become active, so it never takes focus from the app it watches.
    NSApplication.shared.setActivationPolicy(.prohibited)
    probe.start()
    Timer.scheduledTimer(withTimeInterval: TimeInterval(seconds), repeats: false) { _ in
        MainActor.assumeIsolated { Probe.shared?.finish(); exit(0) }
    }
    NSApplication.shared.run()

default:
    fail("usage: r02-probe status --out <file> | watch --seconds N --out <file> [--enable auto|off] [--enable-delay-ms N] [--trust-only]")
}
