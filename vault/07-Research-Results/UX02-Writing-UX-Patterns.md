# Desktop writing UX and accessibility patterns

- Date: 2026-12-10
- Issue: [#89](https://github.com/je-martinez/local-writing-assistant/issues/89) (`UX02`), part 1 of 2; base `origin/main` @ `93f316a`
- Author: Antigravity (agy 1.5.28), Orca worker; independent reviewer: Claude Code
- Status: part 1 research only, framework-independent. Low-fidelity editable `.pen` concepts are deferred to part 2 until pen.dev answers the `fileToken` question and the maintainer clears `.pen` publication ([#88 decision](https://github.com/je-martinez/local-writing-assistant/issues/88#issuecomment-7608466655), [Pencil setup](../11-Design-System/Pencil-Setup.md)).

This note evaluates desktop writing interaction patterns, documents alternatives and recommendations across the four MVP user-facing surfaces, lists open validation questions for the AX and overlay prototypes ([#2](https://github.com/je-martinez/local-writing-assistant/issues/2), [#3](https://github.com/je-martinez/local-writing-assistant/issues/3), [#4](https://github.com/je-martinez/local-writing-assistant/issues/4)), and defines the part 2 `.pen` exploration plan. It aligns with [Product Vision](../../docs/strategy/Product-Vision.md), [Architecture](../../docs/strategy/Architecture.md), [Local AI](../../docs/strategy/Local-AI.md), [Design Strategy](../../docs/strategy/Design-Strategy.md), and [Decision Journal](../../docs/strategy/Decision-Journal.md).

## Evidence classification

To keep engineering evidence separate from design opinions and unvalidated prototype assumptions, this document distinguishes three categories throughout:

- **Validated facts:** Publicly documented OS/platform APIs, accessibility standards, reference product documentation checked on 2026-12-10, and accepted repository decisions in `docs/strategy/` and `vault/`.
- **Design recommendations (opinions):** Proposed interaction patterns and surface trade-offs for this product, pending maintainer approval and part 2 `.pen` exploration.
- **Open questions and hypotheses:** Runtime behaviors on macOS across target applications, display configurations, and assistive technologies that have **not** been tested yet and must be validated by [#2](https://github.com/je-martinez/local-writing-assistant/issues/2), [#3](https://github.com/je-martinez/local-writing-assistant/issues/3), [#4](https://github.com/je-martinez/local-writing-assistant/issues/4), and [#1](https://github.com/je-martinez/local-writing-assistant/issues/1).

No UI framework (GPUI, Tauri, or Tauri with native AppKit panels) is selected here (SD04 remains `VALIDATING` pending [#1](https://github.com/je-martinez/local-writing-assistant/issues/1) and [#10](https://github.com/je-martinez/local-writing-assistant/issues/10)). References to macOS platform APIs (AppKit `NSPanel`, Application Services `AXUIElement`, `NSWorkspace`) describe OS-level constraints that any macOS desktop shell must accommodate through platform adapters.

## Sources

### Repository documents and tracking issues

| Source | Scope used |
| --- | --- |
| [Product Vision](../../docs/strategy/Product-Vision.md) | Local-only principle, EN/ES and macOS Apple Silicon first, P0 surfaces, safe apply/undo, copy fallback |
| [Architecture](../../docs/strategy/Architecture.md) | Framework-independent core, platform adapter boundary, non-activating panels, click-through underlines, safe replacement |
| [Local AI](../../docs/strategy/Local-AI.md) | Hybrid rule + LLM inference, Apple Foundation Models system-managed status, curated downloadable registry, offline mode |
| [Design Strategy](../../docs/strategy/Design-Strategy.md) | Framework-independent concepts, required error/edge states, accessibility checks, EN/ES expansion, `design/` layout |
| [Decision Journal](../../docs/strategy/Decision-Journal.md) | Accepted constraints SD01–SD03, SD05, SD07; validating decisions SD04, SD06, SD14 |
| [Pencil setup](../11-Design-System/Pencil-Setup.md) and [design/README.md](../../design/README.md) | `.pen` publication hold (`fileToken`), single-owner workflow, `get_app_state` exact-URI rule, synthetic-only rule |
| Tracking issues [#1](https://github.com/je-martinez/local-writing-assistant/issues/1)–[#10](https://github.com/je-martinez/local-writing-assistant/issues/10), [#88](https://github.com/je-martinez/local-writing-assistant/issues/88)–[#93](https://github.com/je-martinez/local-writing-assistant/issues/93) | Scoped requirements and M01 coordination plan ([#10 comment](https://github.com/je-martinez/local-writing-assistant/issues/10#issuecomment-7610116954)) |

### Public external documentation (checked 2026-12-10)

| Topic | Source | Notes |
| --- | --- | --- |
| macOS Writing Tools (user workflow) | [Apple Support: Use Writing Tools on Mac](https://support.apple.com/guide/mac-help/use-writing-tools-mchl2c1d6390/mac), [Apple Intelligence overview](https://support.apple.com/en-us/121115) | Primary reference for system-level invocation, review loop, and device/language eligibility |
| macOS Writing Tools (developer APIs) | [AppKit Writing Tools](https://developer.apple.com/documentation/appkit/writing-tools), [`NSWritingToolsCoordinator`](https://developer.apple.com/documentation/appkit/nswritingtoolscoordinator), [`NSTextView.writingToolsBehavior`](https://developer.apple.com/documentation/appkit/nstextview/writingtoolsbehavior), [Foundation Models](https://developer.apple.com/documentation/foundationmodels) | Distinguishes native in-process text integration from cross-app accessibility overlays |
| AppKit floating panels and overlays | [`NSPanel`](https://developer.apple.com/documentation/appkit/nspanel), [`nonactivatingPanel`](https://developer.apple.com/documentation/appkit/nswindow/stylemask-swift.struct/nonactivatingpanel), [`CollectionBehavior`](https://developer.apple.com/documentation/appkit/nswindow/collectionbehavior-swift.struct) ([`canJoinAllSpaces`](https://developer.apple.com/documentation/appkit/nswindow/collectionbehavior-swift.struct/canjoinallspaces), [`fullScreenAuxiliary`](https://developer.apple.com/documentation/appkit/nswindow/collectionbehavior-swift.struct/fullscreenauxiliary)), [`ignoresMouseEvents`](https://developer.apple.com/documentation/appkit/nswindow/ignoresmouseevents) | Primary reference for non-activating overlay mechanics on macOS |
| macOS Accessibility APIs | [`AXUIElement`](https://developer.apple.com/documentation/applicationservices/axuielement), [`AXIsProcessTrustedWithOptions`](https://developer.apple.com/documentation/applicationservices/1459186-axisprocesstrustedwithoptions), [`kAXBoundsForRangeParameterizedAttribute`](https://developer.apple.com/documentation/applicationservices/kaxboundsforrangeparameterizedattribute), [`NSAccessibility`](https://developer.apple.com/documentation/appkit/nsaccessibility) | Primary reference for permission checks, text-range bounds, and assistive technology integration |
| macOS accessibility display settings and HIG | [Apple HIG: Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility), [Panels](https://developer.apple.com/design/human-interface-guidelines/panels), [Color](https://developer.apple.com/design/human-interface-guidelines/color), [Motion](https://developer.apple.com/design/human-interface-guidelines/motion), [Typography](https://developer.apple.com/design/human-interface-guidelines/typography), [Onboarding](https://developer.apple.com/design/human-interface-guidelines/onboarding), [Privacy](https://developer.apple.com/design/human-interface-guidelines/privacy), [`accessibilityDisplayShouldReduceMotion`](https://developer.apple.com/documentation/appkit/nsworkspace/accessibilitydisplayshouldreducemotion), [`accessibilityDisplayShouldIncreaseContrast`](https://developer.apple.com/documentation/appkit/nsworkspace/accessibilitydisplayshouldincreasecontrast), [`accessibilityDisplayShouldDifferentiateWithoutColor`](https://developer.apple.com/documentation/appkit/nsworkspace/accessibilitydisplayshoulddifferentiatewithoutcolor), [VoiceOver on Mac](https://support.apple.com/guide/mac-help/use-voiceover-on-mac-mh40576/mac) | System preferences, minimum type sizes, contrast, motion, and onboarding guidance |
| Accessibility standard | [W3C WCAG 2.2](https://www.w3.org/TR/WCAG22/) ([1.4.3 Contrast Minimum](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html), [1.4.11 Non-text Contrast](https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast.html), [2.4.11 Focus Not Obscured (Minimum)](https://www.w3.org/WAI/WCAG22/Understanding/focus-not-obscured-minimum.html)) | Baseline contrast and keyboard focus criteria |
| Grammarly desktop interaction model | [Grammarly for Mac](https://www.grammarly.com/desktop/mac), [Grammarly Support Center](https://support.grammarly.com/hc/en-us) | Public product overview of cross-app underlines, floating/docked widget, block lists, and macOS Accessibility permission |
| FluidVoice model discovery and download model | [altic-dev/FluidVoice](https://github.com/altic-dev/FluidVoice) (GPL-3.0, README checked at v1.6.13), [fluidvoice.com](https://fluidvoice.com) | UX inspiration only; zero code, copy, or assets reused due to independent design policy and GPL-3.0 licensing |

## 1. Evaluation of reference interaction patterns

All evaluations below are written in original prose from public documentation. No proprietary screenshots, icons, UI strings, or code are copied.

### 1.1 macOS system Writing Tools

**Validated facts (from Apple Support and AppKit documentation):**

- Users invoke macOS Writing Tools on selected text via the contextual menu (`Control-click` -> Writing Tools -> Show Writing Tools) or supported app toolbar/Edit menu entries.
- Core operations group into proofreading (spelling, grammar, clarity review), rewriting (tone adjustments such as professional, friendly, or concise), summarizing, and structural reformatting (lists, key points, tables).
- Standard AppKit text views (`NSTextView`, `NSTextField`) receive native in-process Writing Tools integration, while custom text engines integrate via `NSWritingToolsCoordinator` and configure scope with `NSWritingToolsBehavior` and `NSWritingToolsResultOptions`.
- In editable views, the system presents a review loop that lets the user compare the original and revised text, step through changes, revert to the original, or confirm with an explicit completion action; in read-only or non-editable contexts, the system offers a copyable result instead of mutating the document.
- Apple Intelligence availability is gated by hardware (Apple Silicon), OS version, system enablement, and matching device/Siri locale.

**Implications and recommendations for our product:**

- **System vs. third-party boundary:** Because macOS Writing Tools runs inside the OS text pipeline, it can coordinate directly with `NSTextView` layout and undo stacks without cross-process Accessibility APIs. A third-party assistant cannot rely on `NSWritingToolsCoordinator` inside other vendors' apps; it must achieve comparable predictability through explicit revision checks, non-activating overlays, and honest copy fallback where AX access is limited.
- **Explicit review-before-commit loop:** Adopting a clear `Original` / `Revised` comparison and explicit `Replace` vs. `Copy` actions matches macOS users' mental model while enforcing our safety invariant (never silently overwrite text).
- **Local-only divergence (SD02):** Unlike Apple Intelligence, which can route complex requests to Private Cloud Compute under Apple's settings, our product must never fall back to cloud inference. When Apple Foundation Models is used as an optional local provider (SD05), the UI must expose only local availability states and never imply cloud offload.

### 1.2 Grammarly-like inline correction flows

**Validated facts (from public Grammarly desktop documentation and macOS platform constraints):**

- Cross-app desktop writing assistants on macOS require user-granted macOS Accessibility permission (`System Settings > Privacy & Security > Accessibility`) to inspect active text fields across apps and apply replacements.
- The classic inline correction loop has four stages: passive detection (underlines drawn over flagged spans in the text), inspection (opening a suggestion card on click, hover, or keyboard command), decision (accept replacement, dismiss/ignore, or add a word to the personal dictionary), and recovery (undoing an accepted edit via standard host `Cmd+Z`).
- Grammarly's desktop UX evolved from a purely floating widget near the text field to include an edge-docked tab/drawer pattern, reflecting the real-world difficulty of positioning floating chrome reliably over arbitrary desktop apps and browsers.
- Desktop assistants provide per-app exclusion controls (pause or permanent block list) via the menu bar and settings so users can silence suggestions in terminals, password managers, or unsupported editors.

**Implications and recommendations for our product:**

- **Underlines only where geometry is trustworthy:** Per [Product Vision](../../docs/strategy/Product-Vision.md), render inline underlines only when text-range bounds are verified reliable for the host app; otherwise degrade cleanly to an anchored suggestion panel or selection-triggered toolbar rather than drifting highlights.
- **Color-independent issue encoding:** Underlines and card badges must never convey issue category through color alone (e.g., red vs. blue). Pair distinct underline patterns (such as solid, dashed, or dotted strokes) and explicit text category labels in the suggestion card to satisfy WCAG 2.2 and macOS "Differentiate without color".
- **Low-friction dismiss and undo:** Every suggestion card should support one-step accept, one-step dismiss, and personal dictionary addition for spelling hits. Accepting a suggestion must leave host `Cmd+Z` working wherever AX replacement preserves the native undo stack, and must disclose clearly when a host app requires copy fallback instead of direct replacement.
- **Strict privacy exclusions:** Beyond a user-managed per-app block list and quick menu-bar pause, automatically suppress capture and overlays in password/secure text fields (`AXSecureTextField` and recognized sensitive contexts) without requiring manual user setup.

### 1.3 Local model discovery and download patterns (FluidVoice-inspired)

**Validated facts (from `altic-dev/FluidVoice` README v1.6.13, GPL-3.0, and `docs/strategy/Local-AI.md`):**

- `altic-dev/FluidVoice` ships a lightweight macOS app binary without bundling large local model weights; models are discovered and downloaded on demand during onboarding or from the app dashboard, and run offline once downloaded.
- FluidVoice separates models by task stage (speech-to-text models such as Pro/Mini/Pico vs. optional on-device text-cleanup models such as Ripple/Splash vs. a separate edit model), letting users pair lightweight and accurate models independently.
- Its catalog surfaces practical decision metadata upfront: what each model is best for, supported languages, approximate download size (e.g., ~154 MiB to ~2.03 GiB), and hardware requirement (Apple Silicon vs. Intel fallback), along with explicit disk-space headroom guidance for installation and dashboard-level recommendations tailored to the user's Mac.
- System-provided Apple engines (Apple Speech in FluidVoice's case) are shown with OS and language availability caveats rather than fake download actions.
- FluidVoice explicitly notes that preview cleanup models should be reviewed before sending and permits optional user-configured cloud providers.

**Implications and recommendations for our product:**

- **Adopt the clarity, enforce stricter local-first guarantees:** Adopt task-separated selection, hardware-aware recommendations, and upfront size/RAM/language transparency (SD07), while keeping our stricter local-only policy (SD02: no automatic cloud fallback, no unapproved external providers) and supply-chain verification (`Local-AI.md`: curated versioned registry, SHA-256 verification, atomic install from temporary files, resumable downloads).
- **Separate three provider classes clearly:**
  1. **Deterministic local rules** (built-in dictionaries/native spellcheck and local grammar rules such as Harper or Spanish rule candidates): always fast, zero LLM RAM cost, clearly labeled as instant rule checks.
  2. **System-managed Apple Foundation Models** (SD05): displayed in a dedicated system-managed section with live runtime availability (`Ready`, `Unsupported hardware/OS`, `Apple Intelligence disabled`, `Language unavailable`, `Model downloading by macOS`), with no fake download or delete buttons.
  3. **Curated downloadable local models** (GGUF/local runtime candidates via [#6](https://github.com/je-martinez/local-writing-assistant/issues/6) and [#9](https://github.com/je-martinez/local-writing-assistant/issues/9)): explicit license, disk size, estimated RAM footprint, supported languages (EN/ES), measured quality/latency once benchmarked (never fabricated rankings, SD12), and full download lifecycle controls.
- **Explicit network boundary:** Model catalog refresh and artifact downloads are the only user-authorized network actions; an explicit **Offline mode** toggle disables all network paths while keeping already-installed models and rule engines working.

## 2. Surface alternatives and recommendations

The four MVP surfaces below are designed independently of any specific UI framework. Each surface evaluates architectural/UX alternatives, states a recommendation, and specifies the five mandatory cross-cutting behaviors.

### 2.1 Selection toolbar

The selection toolbar is the compact contextual trigger that appears near selected text (or on shortcut invocation) to launch quick actions such as Proofread, Rewrite, Tone, Clarity, or Copy-safe preview.

| Alternative | Strengths | Drawbacks |
| --- | --- | --- |
| **A. Auto-pop floating pill near selection** | Immediately discoverable on mouse/keyboard selection; minimal pointer travel | Can obscure adjacent lines (WCAG 2.4.11 risk), annoy users doing rapid copy/paste, and flicker when AX selection bounds lag |
| **B. Shortcut-only command palette (no auto-pop)** | Zero visual clutter; never obscures text or steals attention; works even without selection bounds | Low discoverability for non-shortcut users; requires memorizing a global hotkey |
| **C. Hybrid: compact unobtrusive chip or shortcut-triggered toolbar (Recommended)** | Lets users choose unobtrusive selection trigger (debounced, placed outside the selection line box) or shortcut-only mode; degrades gracefully to caret/window-edge anchor when bounds are unavailable | Slightly more preference surface (auto-show vs. shortcut-only toggle) and placement logic to test across apps |

**Recommendation:** Adopt **Alternative C (Hybrid)** with a short selection debounce (e.g., after pointer-up or keyboard selection pause, exact timing tuned during [#4](https://github.com/je-martinez/local-writing-assistant/issues/4)), a quick user toggle between "Show on selection" and "Shortcut only", and automatic fallback to a compact anchor near the active window or screen edge whenever selection bounds are unavailable. Keep primary actions to 3–5 concise controls (e.g., Proofread, Rewrite, Tone, More) so EN/ES strings stay compact without wrapping awkwardly.

- **Keyboard navigation and shortcuts:** Support a user-configurable global invocation shortcut (default must not collide with common macOS, Spotlight, Raycast, or editor bindings; e.g., configurable chord validated in [#4](https://github.com/je-martinez/local-writing-assistant/issues/4)). Once visible via keyboard invocation, support `Left`/`Right` or `Tab`/`Shift+Tab` across action buttons, `Return`/`Space` to run an action, single-letter or numeric quick-select hints while focused, and `Esc` to dismiss immediately. Never require pointer hover to reveal essential actions.
- **Focus behavior:** Must be a **non-activating floating panel** (`NSPanel` with `.nonactivatingPanel` on macOS). Clicking an action button must not activate the assistant app or collapse the host app's text selection. When invoked by keyboard shortcut, route navigation keys to the toolbar without forcing an app-switch animation or losing the host editor's selection state (exact mechanism is an open validation item for [#4](https://github.com/je-martinez/local-writing-assistant/issues/4)).
- **Multi-display, Spaces, and fullscreen constraints:** Convert AX screen coordinates (top-left primary-display origin) into AppKit display coordinates (bottom-left primary-display origin) on the display containing the selection rect, respecting mixed Retina/non-Retina backing scale factors. Clamp the toolbar inside the target display's `visibleFrame` (clearing menu bar, Dock, and MacBook notch). Prefer placing the toolbar *above* the selection when room exists and flipping *below* near the top edge so it never covers the selected text. Configure Space behavior (`canJoinAllSpaces` or `moveToActiveSpace` + `fullScreenAuxiliary`, to be validated in [#4](https://github.com/je-martinez/local-writing-assistant/issues/4)) so it can appear over fullscreen apps without dragging the user to another Space; immediately hide the toolbar on Space change, window move, scroll, or app switch.
- **Accessibility:** Expose semantic toolbar and button roles (`AXToolbar` / `AXButton`) with localized EN/ES labels and shortcut descriptions for VoiceOver. Ensure 4.5:1 text contrast and 3:1 non-text/border/focus-ring contrast in both light and dark appearances, with higher-contrast borders when `accessibilityDisplayShouldIncreaseContrast` is active. Under `accessibilityDisplayShouldReduceMotion`, replace pop/slide entrances with an instant appearance or brief opacity fade. Support Dynamic Type-like text scaling (adapting toolbar height and button padding to user text-size / Display Zoom settings) and avoid fixed pixel widths that clip Spanish labels (plan for ~30% text expansion over English).
- **User approval criteria:** Actions on the selection toolbar **trigger analysis or preview only**; they never mutate text directly on a single toolbar click. Every edit flows into the suggestion card or rewrite preview where the user inspects and explicitly approves replacement (or uses Copy fallback).

### 2.2 Suggestion card

The suggestion card presents either a single inline correction (triggered from an underline or keyboard next-issue command) or a multi-word rewrite/tone preview (triggered from the selection toolbar).

| Alternative | Strengths | Drawbacks |
| --- | --- | --- |
| **A. Inline hover-only tooltip card** | Very lightweight visually | Poor keyboard and VoiceOver accessibility; easily dismissed by accidental pointer movement; too cramped for rewrite diffs |
| **B. Separate docked side panel only** | Stable layout across every app; avoids overlay coordinate drift; generous space for long rewrites and explanations | Pulls user's gaze away from the sentence being edited; feels heavier for single-word typo fixes |
| **C. Contextual floating card near span, with automatic docked/centered fallback (Recommended)** | Preserves Grammarly-like inline ergonomics where bounds are reliable, while seamlessly falling back to a clean floating review card at a safe screen position when bounds are missing or a rewrite is long | Requires maintaining two responsive width/height layouts (compact single-edit card vs. expandable rewrite preview card) |

**Recommendation:** Adopt **Alternative C**. Separate the card into two clear visual modes sharing one component structure: (1) **Compact Correction Card** (category badge + icon, before/after inline diff, one-line rationale, primary `Apply` button, secondary `Dismiss` and `Add to dictionary` / `Ignore` controls) and (2) **Rewrite Preview Card** (streaming local generation indicator with `Cancel`, `Original` vs. `Revised` toggle or side-by-side/inline diff, provider/model pill, `Replace` primary action, `Copy` secondary action, and `Try again` / `Close`). When text bounds are unavailable or the host field is read-only/unsupported for AX mutation, automatically promote `Copy` to the primary action and display a concise inline notice explaining why direct replace is disabled.

- **Keyboard navigation and shortcuts:** Provide predictable keyboard controls when a card is open: `Return` (or `Cmd+Return` in multi-control preview cards to prevent accidental commits) to apply/replace, `Cmd+C` to copy suggested text, `Esc` to dismiss or cancel in-flight generation, `Tab`/`Shift+Tab` across buttons and diff toggles, and optional next/previous suggestion shortcuts when stepping through multiple rule hits. Visible focus indicators must meet WCAG 2.2 AA (minimum 3:1 contrast, never clipped by card corners).
- **Focus behavior:** Keep the suggestion card **non-activating** so inspecting, accepting, or dismissing a fix returns the user directly to typing in the host app without window-focus churn. Dismiss automatically if the user starts typing in the host field, moves the caret outside the target span, or switches applications. If a rewrite generation is in flight and the user edits the underlying selection, mark the suggestion **stale** immediately, disable `Replace`, and offer `Copy` or `Re-run` instead of silently applying to changed text.
- **Multi-display, Spaces, and fullscreen constraints:** Anchor the card near the underlined range or selection box on the same monitor, clamping strictly within `visibleFrame` and never overlapping the underlined words themselves (WCAG 2.4.11 Focus Not Obscured). On narrow viewports, scaled displays, or fullscreen split views, constrain max card height with an internal scroll region for long rewrites while keeping the action footer (`Replace` / `Copy` / `Cancel`) pinned and visible. Clear stale cards immediately when switching Spaces, entering Mission Control, or disconnecting a display.
- **Accessibility:** Announce card appearance, streaming completion, stale-selection invalidation, and copy/apply confirmation politely via `NSAccessibility` notifications without cutting off active screen-reader speech while typing. Render diffs with both color and structural cues (strikethrough + "Removed" semantics for deletions, bold/underline + "Added" semantics for insertions) so `accessibilityDisplayShouldDifferentiateWithoutColor` users can read edits unambiguously. Meet 4.5:1 body contrast and 3:1 UI/focus contrast; disable shimmer/typing-wave motion under `accessibilityDisplayShouldReduceMotion` (use a static "Generating locally..." status label + Cancel button); support Dynamic Type-like text scaling (reflowing card text and action buttons cleanly without clipping) and EN/ES expansion.
- **User approval criteria:** Enforce a strict four-part pre-commit gate immediately before any text mutation:
  1. **Explicit user confirmation:** Mutation occurs only on an intentional `Apply` / `Replace` click or keyboard confirmation, never on hover, timeout, or card close.
  2. **Target integrity verification:** Confirm the host application PID, focused `AXUIElement`, text revision/content snapshot, and selected `CFRange` still match the analyzed text right before writing.
  3. **Sensitive-field block:** Abort if the focused element is a secure field (`AXSecureTextField`), belongs to a user-blocked app, or fails sensitivity checks.
  4. **Safe failure and undo honesty:** If verification fails or the host app rejects the AX write, perform **zero partial writes**, keep the user's text untouched, explain briefly why replacement was skipped, and present the explicit `Copy` fallback. After a successful replacement, preserve host `Cmd+Z` undo whenever supported and avoid claiming undo works in apps where [#3](https://github.com/je-martinez/local-writing-assistant/issues/3) shows it does not.

### 2.3 Permissions onboarding

Permissions onboarding guides the user through granting macOS Accessibility access (the only system-wide permission currently anticipated for cross-app writing capture/replacement), explains local-only privacy guarantees upfront, and handles denial, revocation, and partial-functionality fallback.

| Alternative | Strengths | Drawbacks |
| --- | --- | --- |
| **A. Immediate system prompt on first launch** | Minimal code; fastest path if user already trusts the app | macOS Accessibility prompt gives almost no privacy context; users frequently deny unexpected prompts and get stuck without knowing how to recover |
| **B. Blocking modal wizard until permission is granted** | Forces full setup before using overlays | Hostile to privacy-cautious users who want to explore settings, model manager, or manual copy/paste mode first |
| **C. Progressive, transparent checklist with pre-permission rationale and non-blocking skip (Recommended)** | Explains *why* Accessibility is needed and *what never leaves the device* before calling `AXIsProcessTrustedWithOptions`; lets users skip into limited/manual mode; provides live status detection and one-click deep-link to System Settings | Requires designing and maintaining degraded-mode banners ("Accessibility off — system-wide capture paused") |

**Recommendation:** Adopt **Alternative C**. Follow Apple HIG Privacy and Onboarding principles: explain the value and local-only data boundary in plain language *before* triggering the OS prompt, request only Accessibility when the user clicks `Grant Accessibility Access`, open `System Settings > Privacy & Security > Accessibility` with live polling (avoiding manual app restarts where macOS permits, and clearly stating if a relaunch is required), and surface dedicated recovery states for **Denied**, **Revoked mid-session**, and **Limited mode (skipped)**. Include an inline preview of **Privacy exclusions** (automatic password-field exclusion + per-app block list) during onboarding so users immediately see how to restrict where the assistant operates. For **other permissions**, apply least privilege: defer optional **Notifications** permission until a user explicitly opts into background model-download alerts; defer browser extension permissions to the separate WebExtension flow ([#8](https://github.com/je-martinez/local-writing-assistant/issues/8)); and do **not** request Screen Recording, Full Disk Access, or Input Monitoring unless a validated prototype proves a concrete requirement and the maintainer approves it.

- **Keyboard navigation and shortcuts:** Standard activating window with full macOS keyboard navigation (`Tab`/`Shift+Tab` across steps, buttons, and disclosure links; `Return` on default primary CTA; `Esc` to dismiss or defer onboarding without trapping the user). Every status indicator ("Granted", "Not granted", "Waiting for System Settings") must be focusable or exposed to assistive tech as readable status text.
- **Focus behavior:** Unlike the floating overlays, permissions onboarding is an **explicit user-initiated activating window** (or sheet inside the main app window). When the user clicks `Open System Settings`, hand focus cleanly to System Settings; when Accessibility trust transitions to granted, update the onboarding state passively without aggressively yanking focus away if the user is still adjusting other System Settings panes.
- **Multi-display, Spaces, and fullscreen constraints:** Open centered on the active display (`NSScreen.main`) inside `visibleFrame`, never spanning displays. Because clicking `Open System Settings` opens a separate macOS window, keep the onboarding window compact enough to sit comfortably beside System Settings on a 13-inch laptop display (e.g., side-by-side legibility at default macOS display scaling). Do not force the onboarding window above fullscreen apps or onto all Spaces.
- **Accessibility:** Provide semantic headings, step numbers ("Step 1 of 3"), and clear VoiceOver announcements when permission status changes from "Not granted" to "Granted". Use icons + text labels (never a green/red dot alone) for permission status (`accessibilityDisplayShouldDifferentiateWithoutColor`). Respect `accessibilityDisplayShouldReduceMotion` on step transitions (instant swap or cross-fade instead of sliding panels) and `accessibilityDisplayShouldIncreaseContrast` on status badges and borders. Keep copy concise and tolerant of EN/ES expansion and Dynamic Type-like text scaling (>= 13 pt default body per Apple HIG macOS typography, expanding layout height without truncating controls).
- **User approval criteria:** Onboarding itself performs zero text replacement. Explicitly present the user's replacement safety contract during onboarding (manual approval before edits, automatic password-field exclusion, local-only processing, and per-app block list) and optionally offer a synthetic, in-app sandbox text box where the user can test a local suggestion safely without touching real personal documents.

### 2.4 Model manager

The model manager lets users inspect system-managed Apple Foundation Models, discover and download curated local models (GGUF/local runtime candidates), configure per-task routing and quality tiers, manage disk/RAM budgets, and operate strictly offline.

| Alternative | Strengths | Drawbacks |
| --- | --- | --- |
| **A. Hidden "Auto-only" single toggle** | Simplest initial UX | Violates product principles (user control over models and task preferences, SD07); hides multi-GB downloads, licenses, and hardware trade-offs |
| **B. Raw Hugging Face / arbitrary URL file picker** | Maximum power-user flexibility | High failure rate (wrong quantizations, OOM crashes, unverified checksums, unreviewed licenses); undermines curated quality and security |
| **C. Curated task-aware catalog with hardware recommendations and system-managed Apple section (Recommended)** | Matches FluidVoice's clarity while adding SHA-256 verification, license visibility, explicit RAM/disk budgets, and honest Apple Foundation Models status; supports both "Auto" mode and per-task overrides | Requires maintaining a versioned curated manifest and clear UI states for downloads, memory pressure, and unavailable runtimes |

**Recommendation:** Adopt **Alternative C** with three clearly demarcated sections inside the main app window:

1. **Routing and mode header:** Global mode selector (`Performance`, `Balanced`, `Maximum Quality`), explicit **Offline mode** toggle (disables all catalog checks and downloads), and per-task assignment (`Spelling & Grammar Rules`, `Contextual Correction`, `Rewrite & Tone`, `Translation / Explanation`) defaulting to `Auto (Recommended for this Mac)` with explicit per-task overrides.
2. **System-managed providers section:** Dedicated card for **Apple Foundation Models** (SD05) showing live local status (`Ready`, `Unavailable: Apple Intelligence off`, `Unavailable: macOS/hardware unsupported`, `Unavailable: locale unsupported`, or `Preparing on device`) with deep-link guidance to System Settings when disabled—never showing download, pause, or delete controls that the app does not own. Also summarize always-ready **Local Rule Engines** (dictionaries / grammar rules) with language coverage (EN/ES).
3. **Downloadable local models catalog:** Filterable/grouped cards showing model name, license identifier, supported languages (EN/ES), capability tags, approximate download size + required installation headroom, estimated runtime RAM, a `Recommended for your Mac` badge based on local RAM/Apple Silicon detection (no persistent hardware identifiers, per `Local-AI.md`), and measured speed/quality metrics once benchmarked (displaying `Unbenchmarked` or omitting rankings until [#6](https://github.com/je-martinez/local-writing-assistant/issues/6) supplies evidence). Support full download lifecycle states: `Not installed`, `Downloading` (bytes/percentage, speed, `Pause`, `Cancel`), `Verifying SHA-256`, `Installing` (atomic move), `Ready`, `Failed` (actionable reason + `Retry`), `Low disk space`, `Low memory warning`, and `Delete` (with confirmation and reclaimed-space summary).

- **Keyboard navigation and shortcuts:** Standard macOS window navigation: `Tab`/`Shift+Tab` across filters, mode pickers, and model rows; `Up`/`Down` arrow navigation within model lists; `Space`/`Return` to toggle actions or expand model details (license, SHA-256 checksum, supported tasks); `Cmd+F` to focus catalog filter; `Cmd+.` or `Esc` to cancel dialogs (never silently cancelling an active multi-GB download on accidental `Esc`—require explicit `Cancel download` button or confirmation).
- **Focus behavior:** Standard **activating app window** (opened from the menu bar item or main app). Background downloads continue reliably after the user switches back to another app or closes the Model Manager window, without stealing focus on download completion (use non-intrusive status updates or optional macOS notification).
- **Multi-display, Spaces, and fullscreen constraints:** Behave as a normal macOS document/utility window: remembers its last size and display within `visibleFrame`, respects native window resizing and macOS Split View/Stage Manager, adapts from two-column master-detail on wide displays to single-column stacked cards on narrow windows, and never sets `canJoinAllSpaces` or floating levels.
- **Accessibility:** Expose download progress bars with `AXProgressIndicator` values and throttled VoiceOver status announcements (e.g., announce start, completion, failure, and verification states rather than spamming every percentage tick). Pair every status badge (`Ready`, `Too large for RAM`, `Offline`, `Apple model unavailable`) with distinct iconography and text labels rather than color alone, maintaining 4.5:1 text and 3:1 UI/focus contrast (enhanced under `accessibilityDisplayShouldIncreaseContrast`). Under `accessibilityDisplayShouldReduceMotion`, disable animated progress stripes or card expand springs. Support Dynamic Type-like text scaling and EN/ES text expansion across metadata pills and action buttons (`Download` / `Descargar`, `Verify` / `Verificar`, `Delete` / `Eliminar`) without truncating critical warnings like RAM/disk requirements.
- **User approval criteria:** Model management never alters user documents, and it introduces two parallel **explicit user consent gates**: (1) **Network/storage consent**—no multi-hundred-MB or multi-GB download starts automatically without an explicit user click showing exact download size, disk headroom, and license; (2) **Inference policy transparency**—switching a task's provider or enabling/disabling Offline mode clearly states whether edits are generated by deterministic rules, Apple's local system model, or a downloaded local model, with zero automatic cloud fallback.

### 2.5 Cross-surface behavior summary

| Surface | Window activation | Primary trigger | Fallback when AX/bounds fail | Text mutation allowed |
| --- | --- | --- | --- | --- |
| Selection toolbar | Non-activating floating panel | Debounced selection or global shortcut | Window-edge / safe-anchor toolbar or shortcut palette | Never directly (opens preview/card) |
| Suggestion card | Non-activating floating panel | Click/keyboard on underline or toolbar action | Centered/docked review card + `Copy` promoted to primary | Only after explicit confirm + 4-part pre-commit check |
| Permissions onboarding | Activating standard window/sheet | First run or revoked-permission banner | Non-blocking skip into manual/limited mode | Never (optional synthetic sandbox only) |
| Model manager | Activating standard window | Menu bar or app navigation | Works fully offline for installed models; clear errors when offline/low disk/low RAM | Never |

## 3. Open questions for the AX and overlay prototypes

The research prototypes for [#2](https://github.com/je-martinez/local-writing-assistant/issues/2), [#3](https://github.com/je-martinez/local-writing-assistant/issues/3), and [#4](https://github.com/je-martinez/local-writing-assistant/issues/4) have **not** run yet. Every item below is an open question or hypothesis that those prototypes must validate before final design-system lock ([#90](https://github.com/je-martinez/local-writing-assistant/issues/90)–[#91](https://github.com/je-martinez/local-writing-assistant/issues/91)) and architecture ADR ([#10](https://github.com/je-martinez/local-writing-assistant/issues/10)).

### 3.1 Questions for #2 (`[R02]` macOS Accessibility text capture)

1. **Attribute support matrix:** Across the scoped test apps (Notes, TextEdit, Mail, Slack, and Chromium/Safari/Firefox browser fields), which apps expose `AXFocusedUIElement`, `AXSelectedText`, `AXSelectedTextRange`, `AXValue`, and `AXBoundsForRangeParameterizedAttribute` reliably, and which require fallback paths or browser extension integration ([#8](https://github.com/je-martinez/local-writing-assistant/issues/8))?
2. **Notification reliability and debounce thresholds:** Do `AXSelectedTextChangedNotification` and `AXValueChangedNotification` fire consistently across native AppKit views, Electron (Slack), and WebKit/Chromium editors, and what debounce window avoids selection-toolbar flicker without feeling sluggish?
3. **Secure and sensitive field detection:** Beyond standard `AXSecureTextField`, how do browser password inputs, OTP/passkey fields, and Electron credential prompts appear in the AX tree, and what heuristics prevent false-negative capture in sensitive fields?
4. **Permission lifecycle edge cases:** When a user toggles Accessibility permission on or off in System Settings (or after an app update/re-sign), does `AXIsProcessTrustedWithOptions` reflect the change immediately or require relaunch, and what UX recovery prompt is needed?
5. **Scroll and viewport clipping visibility:** Can AX attributes reliably determine whether a flagged text range is currently scrolled out of view inside a scrollable editor so hidden spans do not render floating underlines over unrelated UI?

### 3.2 Questions for #3 (`[R03]` Safe text replacement)

1. **Native undo (`Cmd+Z`) preservation:** In each tested target app, does writing to `AXSelectedText` (or replacing a range via AX) register a clean native undo entry so `Cmd+Z` restores the exact prior text and caret position, or does it break/flatten the host app's undo history?
2. **Rich-text formatting preservation:** When replacing a single word or sentence inside formatted text (bold, links, lists, inline code in Notes, Mail, Slack, or rich web editors), does AX replacement preserve surrounding attributes or strip formatting?
3. **Unicode and index-mapping safety:** How reliably do UTF-16 `CFRange` indices from AX map to Rust UTF-8 byte/scalar offsets on synthetic fixtures containing Spanish diacritics (`á`, `ñ`, decomposed NFD vs. NFC), multi-codepoint emoji, and CRLF/LF line endings without off-by-one corruption?
4. **Pre-commit race window:** How small is the window between reading the pre-commit verification snapshot (host PID, focused element, selection range, original substring) and committing the AX write, and how cleanly can a stale-selection race abort without partial mutation?
5. **Copy fallback ergonomics:** When AX write is unsupported or rejected (e.g., complex web editors or read-only views), what explicit Copy fallback UX works best without clobbering the user's clipboard unexpectedly?

### 3.3 Questions for #4 (`[R04]` Floating panels and underline overlays)

1. **Keyboard control inside non-activating panels:** Can a `.nonactivatingPanel` receive `Tab`, arrow keys, `Return`, and `Esc` (e.g., via temporary key-panel status or event tap) without activating the assistant app, clearing the host editor's selection highlight, or requiring extra permissions beyond Accessibility?
2. **Click-through underlines vs. interactive hit-testing:** If underline overlays use `ignoresMouseEvents = true` so typing and cursor selection pass straight through to the host editor, what interaction model best opens the suggestion card on underline click or hover without interfering with normal text selection?
3. **Multi-display coordinate conversion and mixed DPI:** Across heterogeneous display arrangements (e.g., built-in Retina display with notch + external 1x/2x monitor positioned left, right, or above), do `AXBoundsForRangeParameterizedAttribute` rects convert cleanly to AppKit screen coordinates without drift or off-screen clipping?
4. **Spaces, fullscreen, and Stage Manager stability:** How reliably do `canJoinAllSpaces`, `moveToActiveSpace`, and `fullScreenAuxiliary` behave over macOS native fullscreen apps, Split View, Stage Manager, and Mission Control, and what OS notifications reliably trigger stale-overlay teardown?
5. **VoiceOver interoperability with floating overlays:** When a non-activating selection toolbar or suggestion card appears while VoiceOver is active, how can a VoiceOver user reach the panel, inspect the diff, confirm/dismiss, and land back at the exact editing position in the host app?
6. **Latency and visual stability under scrolling/resizing:** During fast trackpad scrolling or window resizing, how quickly can stale underlines and anchored cards be hidden or repositioned so overlays never trail visibly behind moving text?

### 3.4 Downstream dependencies outside #2–#4

- **[#1](https://github.com/je-martinez/local-writing-assistant/issues/1) (GUI framework benchmark):** Must confirm whether GPUI, Tauri, or Tauri + native AppKit panels can satisfy the non-activating overlay, VoiceOver accessibility tree, display scaling, and warm overlay latency (<50 ms target, unmeasured) requirements above.
- **[#5](https://github.com/je-martinez/local-writing-assistant/issues/5), [#6](https://github.com/je-martinez/local-writing-assistant/issues/6), [#7](https://github.com/je-martinez/local-writing-assistant/issues/7), [#9](https://github.com/je-martinez/local-writing-assistant/issues/9):** Will supply real Apple Foundation Models error/availability states, measured GGUF RAM/latency figures, rule-engine latency/Spanish behavior, and cleared model licenses needed to populate real Model Manager metadata.
- **[#8](https://github.com/je-martinez/local-writing-assistant/issues/8):** Will clarify which browser writing flows move to a WebExtension surface rather than relying on macOS AX geometry.

## 4. Part 2 plan: low-fidelity `.pen` concepts

Part 2 of [#89](https://github.com/je-martinez/local-writing-assistant/issues/89) will produce low-fidelity, framework-independent editable `.pen` concept explorations after the blocker on [#88](https://github.com/je-martinez/local-writing-assistant/issues/88) is cleared.

### Prerequisites before Part 2 starts

1. pen.dev answers the `fileToken` question and the maintainer explicitly clears `.pen` files for publication in this public repository ([#88 decision](https://github.com/je-martinez/local-writing-assistant/issues/88#issuecomment-7608466655)).
2. All `.pen` work follows [design/README.md](../../design/README.md#rules-for-agents): human creates and saves each blank `.pen` file in Pen; agent verifies the exact `file://` URI with `get_app_state` before every `execute` or `save`; single file owner per worktree; synthetic placeholder copy only; `gitleaks dir --no-banner --redact .` passes before commit.
3. Findings from [#2](https://github.com/je-martinez/local-writing-assistant/issues/2)–[#4](https://github.com/je-martinez/local-writing-assistant/issues/4) are incorporated if available; if part 2 runs earlier, frames are annotated explicitly with the open prototype assumptions from Section 3.

### Planned low-fidelity `.pen` concept deliverables

Proposed location: `design/explorations/` (keeping concepts clearly separate from the later production design system in `design/system/` under [#90](https://github.com/je-martinez/local-writing-assistant/issues/90) and MVP screens in `design/desktop/` and `design/overlays/` under [#91](https://github.com/je-martinez/local-writing-assistant/issues/91)).

| Concept file (proposed) | Surface | Frames and states to include (synthetic EN/ES fixtures) |
| --- | --- | --- |
| `design/explorations/ux02-selection-toolbar.pen` | Selection toolbar | Compact pill (above/below selection placement), expanded "More" menu, shortcut-only palette fallback, loading state, visible keyboard focus ring, light/dark + high-contrast variants, Spanish label-expansion check |
| `design/explorations/ux02-suggestion-card.pen` | Suggestion card and underlines | Color-independent underline style matrix (spelling, grammar, clarity), compact single-edit card (diff, rationale, Apply/Dismiss/Add to dictionary), rewrite preview card (streaming + Cancel, Original/Revised diff, Replace/Copy), stale-selection / Copy-fallback state, reduced-motion annotation |
| `design/explorations/ux02-permissions-onboarding.pen` | Permissions onboarding | Welcome + local-only privacy promise, pre-permission Accessibility rationale + System Settings handoff, live waiting/granted states, permission-denied and revoked-mid-session recovery banners, non-blocking skip (limited mode), privacy exclusions (password fields + block list) preview |
| `design/explorations/ux02-model-manager.pen` | Model manager | Task routing & mode bar (Auto/Performance/Balanced/Maximum Quality + Offline toggle), system-managed Apple Foundation Models card (Ready, Disabled, Unsupported hardware/locale states), curated downloadable catalog cards (Recommended badge, size/RAM/EN-ES/license), download lifecycle (Progress/Pause/Cancel, Verifying SHA-256, Failed/Retry, Low disk, Low RAM warning), responsive narrow vs. wide layout |

## Limitations

- **Documentation-only evidence:** Part 1 is desk research grounded in public documentation and repository strategy documents. No macOS Accessibility, text-replacement, floating-panel, or VoiceOver runtime tests were executed in this task.
- **Deferred visual artifacts:** No `.pen` files were created and no Pencil MCP tools were called because `.pen` publication is paused pending pen.dev's `fileToken` answer on [#88](https://github.com/je-martinez/local-writing-assistant/issues/88). Acceptance criterion 2 of [#89](https://github.com/je-martinez/local-writing-assistant/issues/89) ("Link editable design files and relevant implementation issues") is therefore partially satisfied (implementation/research issues linked; editable `.pen` file links remain pending part 2).
- **Platform scope:** Platform-specific API references focus on macOS Apple Silicon (SD03). Windows UI Automation and Linux AT-SPI/Wayland constraints are out of scope for M01 and require separate research later (SD11).
- **Unmeasured timings and model rankings:** Latency figures, debounce timings, and hardware-tier model recommendations referenced here are design placeholders only; real thresholds depend on [#1](https://github.com/je-martinez/local-writing-assistant/issues/1), [#4](https://github.com/je-martinez/local-writing-assistant/issues/4), [#6](https://github.com/je-martinez/local-writing-assistant/issues/6), and [#7](https://github.com/je-martinez/local-writing-assistant/issues/7).

## Verification

Part 1 verification covers documentation quality, offline link/fragment integrity, secret scanning, and whitespace hygiene:

- `npx --yes markdownlint-cli2@0.24.2 "**/*.md"`
- `lychee --offline --no-progress --include-fragments "**/*.md"`
- `gitleaks dir --no-banner --redact .`
- `git diff --check`

Live HTTP checks were used during research to verify cited external documentation URLs; offline `lychee` verifies internal repository links and fragment anchors. Exact check outputs are recorded in the pull request for [#89](https://github.com/je-martinez/local-writing-assistant/issues/89) part 1.

## Next actions

- **Independent review (Claude Code):** Review this PR against [#89](https://github.com/je-martinez/local-writing-assistant/issues/89) part 1 scope, factual separation, and public-safety rules, then hand off for maintainer merge approval.
- **Feed Section 3 open questions into Wave 2/3 prototypes:** Use the checklists in Section 3 as explicit validation criteria when executing [#2](https://github.com/je-martinez/local-writing-assistant/issues/2), [#3](https://github.com/je-martinez/local-writing-assistant/issues/3), and [#4](https://github.com/je-martinez/local-writing-assistant/issues/4).
- **Part 2 of [#89](https://github.com/je-martinez/local-writing-assistant/issues/89):** After [#88](https://github.com/je-martinez/local-writing-assistant/issues/88) clears `.pen` publication, create the four low-fidelity `.pen` concept files listed in Section 4, link them from this note and [#89](https://github.com/je-martinez/local-writing-assistant/issues/89), and fold validated [#2](https://github.com/je-martinez/local-writing-assistant/issues/2)–[#4](https://github.com/je-martinez/local-writing-assistant/issues/4) constraints into [#90](https://github.com/je-martinez/local-writing-assistant/issues/90)–[#93](https://github.com/je-martinez/local-writing-assistant/issues/93).
