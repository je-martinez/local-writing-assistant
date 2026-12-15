# R02 macOS Accessibility capture probe

Research probe for [#2](https://github.com/je-martinez/local-writing-assistant/issues/2). It observes the focused editable element of a few allowlisted apps through the macOS Accessibility (AX) API and records which attributes, ranges and notifications they support. It records metadata only, never text. The evidence summary is in [R02 Accessibility capture](../../vault/07-Research-Results/R02-Accessibility-Capture.md). This is research code, not product code. It never writes to a text field: replacement is [#3](https://github.com/je-martinez/local-writing-assistant/issues/3).

## Privacy design

- **Grant scope.** Only the probe's own app bundle, `dev.lwa.r02-probe`, gets the Accessibility permission. It is installed outside the repository and launched with `open`, so the bundle, not a terminal or an agent, is the responsible process.
- **Allowlist.** It reads only TextEdit, Notes, Mail, Slack, Safari, Google Chrome and Firefox Developer Edition, by bundle id ([`Allowlist.swift`](Sources/CaptureCore/Allowlist.swift)). For any other app it only increments a counter: no bundle id, no event, no AX call to that app.
- **Secure fields.** An element whose role or subrole is `AXSecureTextField` gets two calls, for its role and subrole, and is recorded as `secureSkipped`. Its value, selection, settability and attribute names are not read.
- **Editable elements only.** Values are read only from elements that look editable: a text role, a settable `AXValue` or `AXSelectedText`, or an `AXEditableAncestor`. A read-only view, such as a mail message viewer, is never read.
- **No text in any output.** The probe compares a captured value and selection with the synthetic fixtures in [`Fixtures.swift`](Sources/CaptureCore/Fixtures.swift) in memory, then drops them. It records:
  - the fixture id, or `non_fixture`;
  - lengths, UTF-16 ranges and selection bounds, but only in a fixture context;
  - roles, subroles, attribute and parameterized-attribute names, and settability;
  - AX status codes, notification names and timings.

  A non-fixture value gets no length, range or selection reading. stdout and stderr carry only counts and fixed messages. Two tests assert that no fixture string, fixture line or selected word appears in serialized output or in any file under `results/`.
- **Read-only.** The probe never sets an attribute that changes content or selection. The only attributes it sets are the web accessibility switches `AXManualAccessibility` and `AXEnhancedUserInterface`, on browsers and Slack, when the focused web field is not reachable without them. It sets them back to false at exit.
- **Synthetic content only.** The fixtures were written for this issue, in English and Spanish, with accents and emoji before each selected word.

## Requirements

- macOS 27 on Apple silicon. The package targets macOS 27.0 (`Package.swift`, tools version 6.2).
- Xcode 27.2 or its toolchain (Swift 6.4.2 was used). There are no third-party dependencies: only the Swift toolchain and the macOS SDK (ApplicationServices, AppKit).
- The live runs need the Accessibility permission for the installed app bundle. `swift build` and `swift test` do not.

## Layout

- `Sources/CaptureCore/`: the logic that needs no permission. It covers the allowlist and field policy, the fixtures and their matching, UTF-16 range handling, the `ElementReader` protocol, element snapshots, and the recorder that serializes a run.
- `Sources/r02-probe/`: the app. `AXElement.swift` implements `ElementReader` over `AXUIElement`; `Probe.swift` tracks the frontmost app, registers `AXObserver` notifications and enables web accessibility; `main.swift` parses the modes.
- `Tests/CaptureCoreTests/`: Swift Testing tests against a fake element.
- `fixtures/fields.html`: a local page with an input, a textarea, a contenteditable region, a password field and a one-time-code field. On load it focuses the input and selects a word, then cycles focus and selection through the fields in JavaScript. `fixtures/textedit.txt`: the TextEdit fixture.
- `app/Info.plist`, `scripts/install-app.sh`: the app bundle and its ad hoc signed install.
- `results/`: the metadata the live runs wrote, and their stdout and stderr.

## Build, test and install

```sh
cd research/r02-accessibility-capture
swift build
swift test                   # no permission needed: a fake element stands in for AX
scripts/install-app.sh       # release build, installed at ~/.cache/local-writing-assistant/r02/R02Probe.app
```

TCC ties an ad hoc grant to the binary's code hash, so install once before the grant and do not rebuild after it. A rebuilt binary needs the grant again.

## Run

```sh
APP="$HOME/.cache/local-writing-assistant/r02/R02Probe.app"
OUT="$PWD/results"
open -W -g -n --stdout "$OUT/logs/status.out" --stderr "$OUT/logs/status.err" "$APP" --args status --out "$OUT/status.json"
open -W -g -n --stdout "$OUT/logs/watch.out" --stderr "$OUT/logs/watch.err" "$APP" --args watch --seconds 60 --out "$OUT/watch.json"
pkill -TERM -x R02Probe      # stops a watch early; it writes the file and resets the flags it set
```

- `status` reports `AXIsProcessTrusted()` and `AXIsProcessTrustedWithOptions` with the prompt option false. It never prompts.
- `watch --seconds N --out <file>` runs for N seconds as a background-only app (activation policy `.prohibited`), so it never takes focus. It:
  - samples trust every 0.5 s, and records the AX status of a system-wide query at each change;
  - when untrusted, records the AX status of the calls it would make;
  - when trusted, creates an `AXObserver` for each allowlisted app that becomes frontmost. It registers `AXFocusedUIElementChanged`, `AXValueChanged` and `AXSelectedTextChanged` on the app element, and the last two again on the focused editable element;
  - snapshots the focused element at activation and at each notification;
  - writes the file whenever it changed, and at exit.
- `--enable off` skips the web accessibility steps. `--enable-delay-ms N` sets the wait before each check, 1500 ms by default.
- `--trust-only` samples trust and nothing else: it tracks no app and reads no element. It is for watching a grant or a revocation take effect in a running process, while the maintainer may switch to any app.

The probe needs `open`: run directly from a terminal, the terminal would be the responsible process for TCC. Two `open` details:

- `--stdout` and `--stderr` append to an existing file, so delete old logs before a run that should have its own.
- `status` exits so quickly that `open -W` may print `Unable to block on application` and return at once. The run still completes and writes its file.

To stage the fixtures outside the repository and open them, so that no edit can reach the committed files:

```sh
F="$HOME/.cache/local-writing-assistant/r02/fixtures"
mkdir -p "$F" && cp fixtures/fields.html fixtures/textedit.txt "$F/"
xattr -w com.apple.TextEncoding 'utf-8;134217984' "$F/textedit.txt"
open -a TextEdit "$F/textedit.txt"
open -a Safari "$F/fields.html"      # likewise "Google Chrome" and "Firefox Developer Edition"
```

## Output

One JSON object per run, with sorted keys:

- `trustedAtStart`, `denied` (AX status of each call when untrusted), `nonAllowlistedActivations`, `nonAllowlistedEvents`, `secureSkipped`.
- `apps`: per allowlisted bundle id, its version, the status of each observer registration (`app:<notification>`), the web accessibility steps (`enablement`) and the flags reset at exit.
- `elementKinds`: per `app|role|subrole`, the attribute and parameterized-attribute names, the settability of `AXValue`, `AXSelectedText` and `AXSelectedTextRange`, and the status of each element-level registration.
- `events`: activations, focus queries, notifications (`via` is `app` or `element`) and trust changes, each with `tMs` from the start. Element events carry a snapshot:
  - the value's read status, fixture id and match kind (`exact`, `contains`, `canonical` or `partial`);
  - in a fixture context, the UTF-16 length, `AXNumberOfCharacters` and `AXVisibleCharacterRange`;
  - the selection: whether it is the fixture word, its UTF-16 range, and where the word is in the value counted as UTF-16 code units, scalars and graphemes. Then whether the range matches the UTF-16 count, whether the value's code units at that range equal the selection, whether `AXStringForRange` agrees, and `AXBoundsForRange`.
- `fixtureWordOffsets`: where each selected word sits in its fixture, counted three ways.

## Removing the grant

System Settings → Privacy & Security → Accessibility: select `R02Probe` and click the minus button. Then remove the app and the staged fixtures with `rm -rf ~/.cache/local-writing-assistant/r02`.
