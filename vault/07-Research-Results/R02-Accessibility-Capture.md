# R02: macOS Accessibility text capture

- Date: 2026-12-14 local (UTC−6); runs from 2026-12-15 03:51 UTC.
- Issue: [#2](https://github.com/je-martinez/local-writing-assistant/issues/2); base commit `3bd90a0`
- Environment: Apple M2 Max, macOS 27.2.1 (`26B131`), Xcode 27.2 (`27B52`), Swift 6.4.2 (`swiftlang-6.4.2.1.9 clang-2100.4.1.1`, target `arm64-apple-macosx27.2.0`). App versions: TextEdit 1.21, Notes 4.13, Mail 16.0, Slack 4.49.89, Safari 27.2, Google Chrome 159.0.8154.59, Firefox Developer Edition 163.0.
- Probe: `dev.lwa.r02-probe`, ad hoc signed, CDHash `ed64a010f25f03e59245e95ed62936282a92a162`, installed at `~/.cache/local-writing-assistant/r02/R02Probe.app`.
- Status: partial. The probe is built and unit-tested, and the permission-denied behaviour is measured. The live capture runs wait for the Accessibility grant, which only the maintainer can give.

This note records a read-only probe that observes the focused editable element of seven allowlisted apps through the macOS Accessibility (AX) API. It records which attributes, ranges and notifications each app supports, and never records text. The code and raw results are in [`research/r02-accessibility-capture`](../../research/r02-accessibility-capture/README.md). Text replacement is [#3](https://github.com/je-martinez/local-writing-assistant/issues/3) and overlays are [#4](https://github.com/je-martinez/local-writing-assistant/issues/4); neither is in scope here.

## Probe and privacy design

The probe is a SwiftPM package with no third-party dependencies: tools version 6.2, platform macOS 27.0, only the Swift toolchain and the macOS SDK. A library, `CaptureCore`, holds everything that needs no permission. The app target adds the AX calls. The [folder README](../../research/r02-accessibility-capture/README.md#privacy-design) gives the design in full. In summary:

- **Grant scope.** Only the probe's own bundle gets the permission. It runs from a stable path outside the repository and is launched with `open`, so the bundle, not a terminal or an agent, is the responsible process.
- **Allowlist.** It reads only TextEdit, Notes, Mail, Slack, Safari, Google Chrome and Firefox Developer Edition, by bundle id. Another app only increments a counter: no bundle id, no event and no AX call to it.
- **Secure fields.** An element whose role or subrole is `AXSecureTextField` gets two reads, role and subrole, and is counted as skipped.
- **Editable elements only.** Values are read only from elements that look editable: a text role, a settable `AXValue` or `AXSelectedText`, or an `AXEditableAncestor`.
- **No text in any output.** Captured values and selections are compared in memory with committed synthetic fixtures, then dropped. The output keeps the fixture id or `non_fixture`, and, only in a fixture context, lengths, UTF-16 ranges and bounds. It also keeps roles, subroles, attribute names, settability, AX status codes, notification names and timings.
- **Read-only.** The probe sets no attribute that changes content or selection. It may set the web accessibility switches `AXManualAccessibility` and `AXEnhancedUserInterface` on browsers and Slack, and resets them to false at exit.

The fixtures are in English and Spanish, with accents, a flag, skin-tone and ZWJ emoji, line breaks, and one word to select in each. In every fixture the selected word sits at a different offset in UTF-16 code units, Unicode scalars and grapheme clusters, so a range counted in the wrong unit shows up as a mismatch.

## Method

1. **Unit tests without the permission.** An `ElementReader` protocol lets a fake element stand in for `AXUIElement` and log every attribute read. `swift test` runs 19 Swift Testing tests (24 cases). They cover:
   - the allowlist, and an app outside it that must be counted but neither read nor named;
   - secure fields, for both role and subrole, which must get only the role and subrole reads;
   - fixture matching: exact, contained in a longer value with its UTF-16 offset, canonical (NFD, CRLF, no-break space), partial, and `non_fixture`;
   - hand-counted word offsets in UTF-16, scalars and graphemes, bounds-checked slices, and a UTF-16 selection range confirmed three ways in five fixtures, while a grapheme-counted range is caught;
   - a non-fixture value, which must give no lengths and no selection read, and a non-editable element, which must not be read;
   - a web area that is read only when it is editable;
   - serialized output and every committed file under `results/`, which must hold no fixture string, fixture line, selected word or the password fixture;
   - the fixture files, which must carry the same strings as the Swift fixtures.
2. **Install.** `scripts/install-app.sh` builds the release binary once, copies it into the bundle and signs it ad hoc with a fixed identifier.
3. **Phase A, before any grant.** `status`, then a 10 s `watch`.
4. **Phase B, the grant.** A `watch --trust-only` samples `AXIsProcessTrusted()` every 0.5 s while the maintainer adds the bundle in System Settings. It reads no app, so the maintainer can switch apps freely.
5. **Phase C, synthetic files.** TextEdit with a fixture file, then Safari, Chrome and Firefox Developer Edition with a local page that has an input, a textarea, a contenteditable region, a password field and a one-time-code field. The page cycles focus and selection through the fields in JavaScript.
6. **Phase D, guided.** The maintainer pastes a fixture into a new note, an unsent Mail draft and an unsent Slack message, selects one word, and then deletes or discards each.

### Reproduction commands

```sh
cd research/r02-accessibility-capture
swift build && swift test
scripts/install-app.sh
APP="$HOME/.cache/local-writing-assistant/r02/R02Probe.app"; R="$PWD/results"
open -W -g -n --stdout "$R/logs/phase-a-status.out" --stderr "$R/logs/phase-a-status.err" "$APP" --args status --out "$R/phase-a-status.json"
open -W -g -n --stdout "$R/logs/phase-a-watch.out" --stderr "$R/logs/phase-a-watch.err" "$APP" --args watch --seconds 10 --out "$R/phase-a-watch.json"
open -g -n --stdout "$R/logs/phase-b-grant.out" --stderr "$R/logs/phase-b-grant.err" "$APP" --args watch --seconds 3600 --trust-only --out "$R/phase-b-grant.json"
```

## Results

### Unit tests

`swift build`: `Build complete!`. `swift test`: `Test run with 19 tests in 0 suites passed after 0.022 seconds.`

### Permission denied (Phase A)

From [`phase-a-status.json`](../../research/r02-accessibility-capture/results/phase-a-status.json) and [`phase-a-watch.json`](../../research/r02-accessibility-capture/results/phase-a-watch.json), with the final binary and no grant:

| Call | Result |
| --- | --- |
| `AXIsProcessTrusted()` | `false` |
| `AXIsProcessTrustedWithOptions`, prompt option false | `false`, and no prompt appeared |
| System-wide `AXFocusedApplication` | `-25204` (`kAXErrorCannotComplete`) |
| `AXFocusedUIElement` on an allowlisted app (Slack) | `-25211` (`kAXErrorAPIDisabled`) |
| `AXObserverCreate` for that app | success |
| `AXObserverAddNotification` on it | `-25211` (`kAXErrorAPIDisabled`) |

The frontmost app during the run, TextEdit, was recorded as an activation and nothing was read. Without the grant, an observer can be created but not registered, and a system-wide query fails with a different code from an app query. A capture service therefore has to treat `-25211` and `-25204` alike as "not trusted", and check `AXIsProcessTrusted()` rather than infer trust from `AXObserverCreate`.

### Grant lifecycle (Phase B)

Not measured yet. The trust-only watch started at 03:53:03 UTC; the grant had not arrived when this note was written.

### Per-app support (Phases C and D)

Not measured yet: these phases need the grant.

| App | Roles | Attributes | Settable | Selection | Ranges | Notifications | Enabling needed |
| --- | --- | --- | --- | --- | --- | --- | --- |
| TextEdit | not run | not run | not run | not run | not run | not run | not run |
| Notes | not run | not run | not run | not run | not run | not run | not run |
| Mail | not run | not run | not run | not run | not run | not run | not run |
| Slack | not run | not run | not run | not run | not run | not run | not run |
| Safari | not run | not run | not run | not run | not run | not run | not run |
| Google Chrome | not run | not run | not run | not run | not run | not run | not run |
| Firefox Developer Edition | not run | not run | not run | not run | not run | not run | not run |

### Secure fields

Unit-tested only: an element with the `AXSecureTextField` role or subrole gets exactly two reads, role and subrole. How browser password and one-time-code fields appear in the AX tree is not measured yet.

## UX02 Section 3.1 questions

The [UX02 questions for #2](UX02-Writing-UX-Patterns.md#31-questions-for-2-r02-macos-accessibility-text-capture):

1. **Attribute support matrix:** open; needs Phases C and D.
2. **Notification reliability:** open; needs Phases C and D.
3. **Secure and sensitive fields:** open for real apps. The probe's rule is tested with a fake element.
4. **Permission lifecycle:** partly answered. Without the grant, trust checks return false without a prompt, and AX calls fail with `-25211` or `-25204`. Whether a running process sees a grant without a relaunch is open until Phase B.
5. **Scroll and viewport clipping:** open. The probe records `AXVisibleCharacterRange` and `AXBoundsForRange` in a fixture context for this.

## Validated findings and hypotheses

Validated in this environment:

- Without the grant, `AXIsProcessTrusted()` and `AXIsProcessTrustedWithOptions` with the prompt option false both return false, and no prompt appears.
- Without the grant, an app's `AXFocusedUIElement` and `AXObserverAddNotification` fail with `-25211`, the system-wide `AXFocusedApplication` fails with `-25204`, and `AXObserverCreate` succeeds.
- The probe's privacy rules hold for a fake element: no read of a secure field's value, of a non-editable element or of an app outside the allowlist, and no fixture text in any output.

Hypotheses, not tested:

- Chromium browsers and Slack (Electron) expose their web fields only after `AXManualAccessibility` is set, and Firefox needs `AXEnhancedUserInterface` or nothing.
- A grant reaches a running process without a relaunch, and an ad hoc rebuild drops it.

## Limitations

- The live capture phases have not run, so the per-app table is empty and no app behaviour beyond the denied state is claimed.
- The host was under load from two system Open/Save panel services during the runs, so no timing here is clean.
- `open -W` cannot block on the `status` mode, which exits too quickly: it printed `Unable to block on application` and returned at once. The run still wrote its file.
- TCC ties an ad hoc grant to the code hash. Any rebuild of the probe after the grant needs the grant again.

## Next actions

- Run Phases B to D once the maintainer grants the permission, and fill the per-app table.
- After the runs, remove the grant: System Settings → Privacy & Security → Accessibility, select `R02Probe` and click the minus button, then `rm -rf ~/.cache/local-writing-assistant/r02`.
- [#3](https://github.com/je-martinez/local-writing-assistant/issues/3): treat `-25211` and `-25204` as "not trusted" and check trust before any write.
- [#4](https://github.com/je-martinez/local-writing-assistant/issues/4): wait for the `AXBoundsForRange` and `AXVisibleCharacterRange` results before relying on them for overlay placement.
