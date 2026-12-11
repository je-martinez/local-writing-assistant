# R09 — Dependency and model license audit

- Date: 2026-12-11 (UTC) / 2026-12-10 (local)
- Issue: [#9](https://github.com/je-martinez/local-writing-assistant/issues/9) (M01 wave 1; feeds [#1](https://github.com/je-martinez/local-writing-assistant/issues/1), [#5](https://github.com/je-martinez/local-writing-assistant/issues/5), [#6](https://github.com/je-martinez/local-writing-assistant/issues/6), [#7](https://github.com/je-martinez/local-writing-assistant/issues/7), [#8](https://github.com/je-martinez/local-writing-assistant/issues/8), [#10](https://github.com/je-martinez/local-writing-assistant/issues/10))
- Base commit: `93f316a` (`origin/main`)
- Environment: macOS 27.2.1 (`26B131`), Antigravity (`agy 1.5.28`) via Orca; public web/API inspection only (no model weights, archives, or packages downloaded)
- Status: initial audit; maintainer and legal review required for flagged items

> [!WARNING]
> This note is a technical engineering inventory, **not legal advice**. Items marked `needs-review` or `blocked` require maintainer decision and, where noted, qualified legal review before bundling, redistributing, or shipping in any release.

## Scope and methodology

This audit inventories the candidate UI frameworks, Apple SDKs, inference runtimes, downloadable model weights, grammar engines, spelling dictionaries, and browser native-messaging distribution policies named in [SPEC.md](../../SPEC.md), [Architecture](../../docs/strategy/Architecture.md), [Local AI](../../docs/strategy/Local-AI.md), and M01 issues `#1`–`#10`.

- **Source code vs. model weights:** Software source licenses and model weight redistribution terms are audited separately. A permissive runtime (`MIT`) does not relax custom or gated terms on model weights, and fine-tuned derivatives inherit upstream base-model obligations.
- **Public-only evidence:** Every SPDX identifier, version/tag/commit, and policy requirement below was verified directly against public upstream license files, repository metadata, Hugging Face model cards, or official vendor documentation on `2026-12-11` (UTC). No weights or binary packages were downloaded.
- **Outbound project license context:** Per [Decision Journal](../../docs/strategy/Decision-Journal.md) (SD12), this repository is public but has **no finalized outbound license or commercial policy yet**. Any copyleft, weak-copyleft, or non-commercial dependency must therefore be re-evaluated once the maintainer selects the project's outbound license.

Status legend:

- **`clear`**: Permissive terms compatible with local evaluation and typical commercial or open-source distribution when standard copyright/license notices are preserved.
- **`needs-review`**: Usable for isolated local M01 evaluation (subject to any gating/consent), but distribution, bundling, or commercial use carries obligations or policy constraints requiring maintainer/legal review.
- **`blocked`**: Do not redistribute or rely on the claimed license as-is (license conflict with upstream base model or explicit non-commercial restriction).

## Executive summary for M01 gates

| M01 gate / issue | Readiness summary | Key licensing action |
| --- | --- | --- |
| `#1` UI prototypes (GPUI vs. Tauri) | **Clear for code** | `zed-industries/gpui` (`Apache-2.0`, now split from GPL-licensed `zed`), `longbridge/gpui-kit` (`Apache-2.0` code), `tauri`/`wry` (`Apache-2.0 OR MIT`), `tao` (`Apache-2.0`), `WKWebView` (OS framework). |
| `#5` Apple Foundation Models | **Needs review for shipping** | Local prototyping is allowed under Xcode/Apple SDK terms; shipping requires ADPLA generative-AI compliance and never bundling/redistributing Apple weights. |
| `#6` GGUF model benchmark | **Cleared subset available** | **Clear to download/redistribute:** `Qwen/Qwen3-*`, `Qwen/Qwen3.5-*`, and newly discovered `google/gemma-4-*` (all `Apache-2.0`, ungated). **Needs review:** `google/gemma-3-*` (gated, custom Gemma Terms of Use) and `qingy2024/GRMR-V3-Q4B` (synthetic dataset provenance). **Blocked:** `GRMR-V3-G4B`, `GRMR-2B-Instruct`, `GRMR-V3-L3B` (upstream base-model license mismatch), `grammarly/coedit-large` (`CC-BY-NC-4.0`). |
| `#7` Grammar engines | **Clear (Harper) / Needs review (LanguageTool)** | `harper-core` / `harper-cli` (`Apache-2.0`) is clear. `LanguageTool` (`LGPL-2.1-or-later` + mixed resource licenses + JVM requirement) and its optional `CC-BY-3.0` n-gram data are fine for isolated localhost testing in `#7` but require legal/architectural review before any bundling. |
| `#8` Browser native messaging | **Needs review before store release** | Both Chrome Web Store and Firefox AMO prohibit hosting native binaries in the store, mandate upfront companion-app disclosure, and apply store privacy/data rules to data sent over `nativeMessaging`. |
| Dictionaries (EN / ES) | **Clear (SCOWL `en_US`) / Needs review (`RLA-ES`, Hunspell)** | Use SCOWL `en_US` (`custom` permissive) with required notices; do **not** copy LibreOffice's `en/` directory wholesale (mixes GPL/LGPL). Spanish `RLA-ES` is `GPL-3.0-or-later OR LGPL-3.0-or-later OR MPL-1.1` (file-level copyleft under `MPL-1.1`, exclude `LGPL-2.1-only` thesaurus). |

## 1. UI frameworks and components

| Item | Version / commit | SPDX / license | Primary source URL | Accessed (UTC) | Obligations | Commercial / redistribution constraints | Status |
| --- | --- | --- | --- | --- | --- | --- | --- |
| GPUI (`zed-industries/gpui`) | `0.3.0` (`96d5a490dcbda44d216a09ef2865414f26aa94d2`) | `Apache-2.0` | [LICENSE-APACHE](https://github.com/zed-industries/gpui/blob/96d5a490dcbda44d216a09ef2865414f26aa94d2/LICENSE-APACHE) | 2026-12-11 | Retain copyright notice, Apache-2.0 text, and mark modified files. | Commercial use and redistribution allowed; patent grant and retaliation clause apply. Now standalone from `zed-industries/zed` (whose root includes `LICENSE-GPL`). | `clear` |
| GPUI Component / GPUI Kit (`longbridge/gpui-kit`, formerly `gpui-component`) | `v0.13.0` (`gpui-component 0.13.0`) | `Apache-2.0` (code); `CC-BY-4.0` (docs option) | [LICENSE-APACHE](https://github.com/longbridge/gpui-kit/blob/v0.13.0/LICENSE-APACHE) | 2026-12-11 | Retain Apache-2.0 notice for crate/code; if reusing website prose/illustrations under `LICENSE-DOCS.md`, give CC BY 4.0 credit. | Software crates and code snippets remain `Apache-2.0`; commercial use and redistribution allowed. | `clear` |
| Tauri 2 (`tauri-apps/tauri`) | `tauri-v2.13.0` (`tauri 2.13.0`) | `Apache-2.0 OR MIT` | [LICENSE-APACHE-2.0](https://github.com/tauri-apps/tauri/blob/tauri-v2.13.0/LICENSE-APACHE-2.0), [LICENSE-MIT](https://github.com/tauri-apps/tauri/blob/tauri-v2.13.0/LICENSE-MIT) | 2026-12-11 | Comply with either MIT or Apache-2.0 notice preservation. | Commercial use and redistribution allowed under chosen license. | `clear` |
| WRY (`tauri-apps/wry`, Tauri WebView wrapper) | `wry-v0.58.2` (`0.58.2`) | `Apache-2.0 OR MIT` | [LICENSE-APACHE](https://github.com/tauri-apps/wry/blob/wry-v0.58.2/LICENSE-APACHE) | 2026-12-11 | Comply with either MIT or Apache-2.0 notice preservation. | Commercial use and redistribution allowed; links macOS system `WKWebView` dynamically rather than bundling WebKit. | `clear` |
| TAO (`tauri-apps/tao`, Tauri windowing) | `tao-v0.38.0` (`0.38.0`) | `Apache-2.0` | [LICENSE](https://github.com/tauri-apps/tao/blob/tao-v0.38.0/LICENSE) | 2026-12-11 | Retain Apache-2.0 license text and copyright notices. | Commercial use and redistribution allowed; patent grant applies. | `clear` |
| macOS `WKWebView` (WebKit system framework) | System OS component (macOS) | Terms of use (no SPDX) | [WKWebView documentation](https://developer.apple.com/documentation/webkit/wkwebview), [Apple Legal SLAs](https://www.apple.com/legal/sla/) | 2026-12-11 | Dynamically link OS framework; follow Xcode/Apple SDKs Agreement and ADPLA. | Not bundled or redistributed by the app; macOS-only system dependency (future Linux/Windows ports use WebKitGTK/WebView2 under separate terms). | `clear` |
| React (`react/react`, Tauri frontend candidate) | `v19.3.1` | `MIT` | [LICENSE](https://github.com/react/react/blob/v19.3.1/LICENSE) | 2026-12-11 | Retain MIT copyright and permission notice. | Commercial use and redistribution allowed. | `clear` |
| TypeScript (`microsoft/TypeScript`, Tauri frontend candidate) | `v7.0.2` | `Apache-2.0` | [LICENSE.txt](https://github.com/microsoft/TypeScript/blob/v7.0.2/LICENSE.txt) | 2026-12-11 | Retain Apache-2.0 notice if distributing compiler/runtime files (transpiled output is developer code). | Commercial use and redistribution allowed. | `clear` |

## 2. Apple SDKs (terms of use, no SPDX)

Apple system frameworks are proprietary platform SDKs governed by contract, not open-source SPDX licenses.

| Item | Version / target | Terms of use | Primary source URL | Accessed (UTC) | Obligations | Commercial / redistribution constraints | Status |
| --- | --- | --- | --- | --- | --- | --- | --- |
| AppKit (including `NSSpellChecker`, non-activating `NSPanel`) | macOS SDK (Xcode) | Xcode and Apple SDKs Agreement; Apple Developer Program License Agreement (ADPLA) | [AppKit](https://developer.apple.com/documentation/appkit), [Xcode SLA PDF](https://www.apple.com/legal/sla/docs/xcode.pdf), [ADPLA](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/) | 2026-12-11 | Use public APIs only; do not redistribute SDK binaries/headers; sign with Developer ID, enable Hardened Runtime, and notarize/staple for direct distribution. | Commercial distribution permitted for Apple Developer Program members ($99/yr); subject to [Notarization](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) requirements outside the Mac App Store. | `clear` |
| Accessibility (`ApplicationServices` / `AXUIElement` / `AXObserver`) | macOS SDK (Xcode) | Xcode and Apple SDKs Agreement; ADPLA | [ApplicationServices](https://developer.apple.com/documentation/applicationservices), [Xcode SLA PDF](https://www.apple.com/legal/sla/docs/xcode.pdf), [Notarization](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) | 2026-12-11 | Runtime TCC user authorization required; must not misuse private APIs or bypass user consent; Hardened Runtime + notarization required for direct distribution. | **Distribution constraint:** global cross-app Accessibility capture/mutation is incompatible with Mac App Store App Sandbox rules, so MVP distribution must be **direct (Developer ID + notarization + stapling)** rather than Mac App Store. Paid Apple Developer Program enrollment required before public release. | `needs-review` |
| FoundationModels (`SystemLanguageModel`) | macOS SDK (Apple Intelligence-capable Apple Silicon macOS) | Xcode and Apple SDKs Agreement; ADPLA (including Apple Intelligence / generative-model terms) | [FoundationModels](https://developer.apple.com/documentation/foundationmodels), [ADPLA](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/), [Xcode SLA PDF](https://www.apple.com/legal/sla/docs/xcode.pdf) | 2026-12-11 | Invoke only through public on-device APIs; check runtime availability, supported locales, and OS readiness; follow Apple safety/privacy and entitlement terms. | **No model weight redistribution:** Apple owns installation, versioning, and licensing of the system model. The app must never extract, bundle, or mimic download/delete ownership of Apple weights. Verify current ADPLA terms for any custom adapters or commercial entitlements before release. | `needs-review` |

## 3. Inference runtimes and bindings

| Item | Version / commit | SPDX / license | Primary source URL | Accessed (UTC) | Obligations | Commercial / redistribution constraints | Status |
| --- | --- | --- | --- | --- | --- | --- | --- |
| llama.cpp (`ggml-org/llama.cpp`) | `v1.1.1` | `MIT` | [LICENSE](https://github.com/ggml-org/llama.cpp/blob/v1.1.1/LICENSE) | 2026-12-11 | Retain MIT copyright/permission notice and bundled third-party notice (`licenses/LICENSE-jsonhpp`, MIT). | Commercial use and bundling allowed. Covers runtime code only, **not** GGUF model weights. | `clear` |
| ggml (`ggml-org/ggml`) | `v1.2.0` | `MIT` | [LICENSE](https://github.com/ggml-org/ggml/blob/v1.2.0/LICENSE) | 2026-12-11 | Retain MIT copyright and permission notice. | Commercial use and bundling allowed. | `clear` |
| `llama-cpp-2` / `llama-cpp-sys-2` (`utilityai/llama-cpp-rs`) | `0.1.161` | `MIT OR Apache-2.0` | [LICENSE-MIT](https://github.com/utilityai/llama-cpp-rs/blob/0.1.161/LICENSE-MIT), [LICENSE-APACHE](https://github.com/utilityai/llama-cpp-rs/blob/0.1.161/LICENSE-APACHE) | 2026-12-11 | Comply with MIT or Apache-2.0 notice preservation; also carry vendored `llama.cpp` MIT notice. | Commercial use and bundling allowed. Note: optional `llguidance`/`toktrie` feature adds extra transitive crates to verify with `cargo-deny` if enabled. | `clear` |
| ONNX Runtime (`microsoft/onnxruntime`, optional candidate) | `v1.32.0` | `MIT` | [LICENSE](https://github.com/microsoft/onnxruntime/blob/v1.32.0/LICENSE) | 2026-12-11 | Retain MIT notice and `ThirdPartyNotices.txt` if redistributing binaries. | Commercial use and bundling allowed; optional execution providers (e.g., proprietary GPU SDKs) have separate terms. | `clear` |
| Candle (`huggingface/candle`, optional candidate) | `0.11.0` | `MIT OR Apache-2.0` | [LICENSE-APACHE](https://github.com/huggingface/candle/blob/0.11.0/LICENSE-APACHE) | 2026-12-11 | Comply with MIT or Apache-2.0 notice preservation. | Commercial use and bundling allowed. | `clear` |
| MLX (`ml-explore/mlx`, optional candidate) | `v0.32.5` | `MIT` | [LICENSE](https://github.com/ml-explore/mlx/blob/v0.32.5/LICENSE) | 2026-12-11 | Retain MIT notice and bundled third-party notices. | Commercial use and bundling allowed (Apple Silicon / Metal focused). | `clear` |
| Ollama (`ollama/ollama`, optional external candidate) | `v0.40.21` | `MIT` | [LICENSE](https://github.com/ollama/ollama/blob/v0.40.21/LICENSE) | 2026-12-11 | Retain MIT notice if integrating/bundling Ollama itself. | Ollama source is MIT, but [Local AI](../../docs/strategy/Local-AI.md) forbids requiring an external runtime without a decision, and models pulled via Ollama carry their own model licenses. | `needs-review` |

## 4. Model weights (redistribution and use terms)

Model weight terms are independent of `llama.cpp` (`MIT`). Hugging Face community GGUF quantizations do **not** supersede upstream base-model licenses; every derivative must satisfy the strictest applicable upstream terms.

| Model / family | Version / HF revision | Model card `license` / SPDX | Primary source URL | Accessed (UTC) | Obligations | Commercial / redistribution constraints | Status |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Qwen3 (`Qwen/Qwen3-4B`, `Qwen3-4B-GGUF`, `1.7B`, `8B`) | `1cfa9a720891` (`4B`), `bc640142c66e` (`4B-GGUF`) | `apache-2.0` / `Apache-2.0` | [Qwen3-4B LICENSE](https://huggingface.co/Qwen/Qwen3-4B/blob/1cfa9a720891/LICENSE), [Qwen3-4B-GGUF LICENSE](https://huggingface.co/Qwen/Qwen3-4B-GGUF/blob/bc640142c66e/LICENSE) | 2026-12-11 | Retain Apache-2.0 license text and copyright notices; mark modifications if re-quantizing. | Ungated (`gated: False`); commercial use, user-initiated download, and redistribution permitted. | `clear` |
| Qwen3.5 (`Qwen/Qwen3.5-0.8B`, `2B`, `4B`, `9B`) | `2fc06364715b` (`0.8B`), `15852e8c1636` (`2B`), `851bf6e806ef` (`4B`), `c20223623576` (`9B`) | `apache-2.0` / `Apache-2.0` | [Qwen3.5-4B LICENSE](https://huggingface.co/Qwen/Qwen3.5-4B/blob/851bf6e806ef/LICENSE) | 2026-12-11 | Retain Apache-2.0 license text and notices; mark modifications if producing GGUF quantizations. | Ungated (`gated: False`); commercial use and redistribution permitted. Verify individual GGUF repo cards/checksums when pinned in `#6`. | `clear` |
| Gemma 3 (`google/gemma-3-1b-it`, `4b-it`, `12b-it`, `4b-it-qat-q4_0-gguf`, `12b-it-qat-q4_0-gguf`) | `dcc83ea841ab` (`1b`), `093f9f388b31` (`4b`), `96b6f1eccf38` (`12b`), `15f73f5eee9c` (`4b-gguf`) | `gemma` / `custom` (Gemma Terms of Use, last modified 2026-04-01) | [gemma-3-4b-it](https://huggingface.co/google/gemma-3-4b-it), [Gemma Terms of Use](https://ai.google.dev/gemma/terms), [Gemma Prohibited Use Policy](https://ai.google.dev/gemma/prohibited_use_policy) | 2026-12-11 | Section 3.1 requires: (1) providing a copy of the Gemma Terms of Use, (2) incorporating Section 3.2 Use Restrictions (Prohibited Use Policy) as an **enforceable provision** in downstream user agreements, (3) prominent modification notices on modified files (including quantizations), and (4) a `Notice` file stating `"Gemma is provided under and subject to the Gemma Terms of Use found at gemma.ai/resources/terms"`. | Commercial use is permitted subject to the Prohibited Use Policy, but official Hugging Face repos are **`gated: manual`** (unauthenticated download fails without user acceptance/token) and redistribution/re-hosting requires legal review of EULA flow-down obligations. | `needs-review` |
| Gemma 4 (`google/gemma-4-E2B-it`, `E4B-it`, `12B-it`, `12B-it-qat-q4_0-gguf`) | `4adf15748de9` (`E2B`), `4ecc2ba63bca` (`E4B`), `43c9d014b231` (`12B`), `29d097773436` (`12B-gguf`) | `apache-2.0` / `Apache-2.0` | [gemma-4-E4B-it](https://huggingface.co/google/gemma-4-E4B-it), [Gemma 4 License](https://ai.google.dev/gemma/docs/gemma_4_license) | 2026-12-11 | Retain Apache-2.0 license text and notices; mark modifications if re-quantizing. | Ungated (`gated: False`); commercial use, user-initiated download, and redistribution permitted. Discovered via the Gemma Terms header; strong clean-license alternative to Gemma 3 for `#6`. | `clear` |
| GRMR Qwen3-based (`qingy2024/GRMR-V3-Q4B`, `GRMR-V3-Q1.7B`) | `27358021e575` (`V3-Q4B`) | `apache-2.0` / `Apache-2.0` (card); dataset provenance unverified | [GRMR-V3-Q4B](https://huggingface.co/qingy2024/GRMR-V3-Q4B), [grmr-v4-60k](https://huggingface.co/datasets/qingy2024/grmr-v4-60k) | 2026-12-11 | Retain Apache-2.0 notice; base model `unsloth/Qwen3-4B-Base` is Apache-2.0. | Card is ungated and English-only (`language: en`). However, fine-tuning dataset `qingy2024/grmr-v4-60k` (`0bb6d469fd99`, card `apache-2.0`) contains a `model` column indicating synthetic LLM outputs without documented teacher-model license/ToS clearance. Acceptable for local `#6` evaluation; requires provenance/legal review before product registry inclusion. | `needs-review` |
| GRMR Gemma- & Llama-based (`qingy2024/GRMR-V3-G4B`, `GRMR-2B-Instruct`, `GRMR-V3-L3B`, and community GGUFs) | `9929d836c3de` (`V3-G4B`), `f9c9429d04f1` (`2B`), `b0e9f7814a71` (`V3-L3B`) | Card claims `apache-2.0` — **conflicts with upstream base-model terms** (`custom`) | [GRMR-V3-G4B](https://huggingface.co/qingy2024/GRMR-V3-G4B), [GRMR-V3-L3B](https://huggingface.co/qingy2024/GRMR-V3-L3B), [Gemma Terms of Use](https://ai.google.dev/gemma/terms) | 2026-12-11 | Base models are `unsloth/gemma-3-4b-pt` (`G4B`), `unsloth/gemma-2-2b-bnb-4bit` (`2B`), and `unsloth/Llama-3.2-3B` (`L3B`). Upstream Gemma Terms (Section 3.1) and Meta Llama 3.2 Community License prohibit relicensing derivatives under conflicting plain Apache-2.0 terms or omitting required notices/use restrictions. | **Blocked for redistribution or product registry** under the claimed Apache-2.0 label. Do not distribute or rely on community GGUFs carrying the mismatched `apache-2.0` tag. | `blocked` |
| CoEdIT (`grammarly/coedit-large`, grammar-specialized reference) | `5637bcdf9d8d` | `cc-by-nc-4.0` / `CC-BY-NC-4.0` | [grammarly/coedit-large](https://huggingface.co/grammarly/coedit-large) | 2026-12-11 | Attribution + **NonCommercial** restriction. | **Blocked** for commercial or permissive-licensed distribution; also avoid mixing into any potentially commercial product artifact. | `blocked` |

> [!NOTE]
> Evaluation datasets mentioned in [Local AI](../../docs/strategy/Local-AI.md) (`CoNLL-2014`, `BEA-2019`, `JFLEG`) are research benchmarks with dataset-specific research/non-commercial or registration terms. Keep them strictly outside distributed product artifacts and verify each corpus license before adding any benchmark script in `#6` or `#7`.

## 5. Grammar engines and optional data

| Item | Version / commit | SPDX / license | Primary source URL | Accessed (UTC) | Obligations | Commercial / redistribution constraints | Status |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Harper (`Automattic/harper`, `harper-core`, `harper-cli`) | `v3.4.0` | `Apache-2.0` | [LICENSE](https://github.com/Automattic/harper/blob/v3.4.0/LICENSE) | 2026-12-11 | Retain Apache-2.0 license text and copyright notices; mark modified files. | Commercial use, static linking, and bundling permitted. Note: English-focused; bundled `harper-core/dictionary.dict` has no separate notice file in the repo root (verify transitive crate licenses via `cargo-deny` when pinned). | `clear` |
| LanguageTool (`languagetool-org/languagetool`) | `v6.8` (HEAD checked: `d3da09ca74c0`) | `LGPL-2.1-or-later` (core source); mixed resource & JAR licenses | [COPYING.txt](https://github.com/languagetool-org/languagetool/blob/v6.8/COPYING.txt), [third-party-licenses README](https://github.com/languagetool-org/languagetool/blob/v6.8/languagetool-standalone/src/main/resources/third-party-licenses/README.txt) | 2026-12-11 | Core source is `LGPL-2.1-or-later` (`JLanguageTool.java` header). LGPL-2.1 requires retaining notices, sharing source for modifications to LanguageTool itself, and allowing users to replace/relink the LGPL component (cleanest via separate process/localhost IPC). `pom.xml` explicitly warns resources carry separate licenses (`third-party-licenses/README.txt` includes `CC-BY-SA-4.0` German POS dict, `EPL-1.0`/`LGPL` Logback, `CDDL-1.1`/`GPL-2.0-with-classpath-exception` `istack-commons-runtime`, `Apache-2.0`, `MIT`, `BSD-3-Clause`, `ICU`). | Commercial use permitted if LGPL-2.1 and all bundled resource/dependency obligations are met. Bundling also requires a JVM runtime (e.g., Eclipse Temurin `GPL-2.0-with-classpath-exception`, separately audited). Fine for isolated localhost `#7` evaluation; **requires legal and packaging review before any distribution or bundling** (and strip unused non-EN/ES language modules to avoid `CC-BY-SA-4.0` German data). | `needs-review` |
| LanguageTool optional n-gram data (`ngrams-en`, `ngrams-es`) | `ngrams-en-20150817.zip` (~8.96 GB), `ngrams-es-20150915.zip` (~1.72 GB) | `CC-BY-3.0` (upstream Google Books Ngrams); archive notice unverified | [LT n-gram index](https://languagetool.org/download/ngram-data/), [LT n-gram docs](https://dev.languagetool.org/finding-errors-using-n-gram-data.html), [Google Books Ngrams v3](https://storage.googleapis.com/books/ngrams/books/datasetsv3.html) | 2026-12-11 | Attribution to Google Books Ngram dataset under `CC-BY-3.0` (*Creative Commons Attribution 3.0 Unported*). | LT docs link to retired `datasetsv2.html` (HTTP 404); live Google `datasetsv3.html` states `CC-BY-3.0`. The LT download directory contains no standalone `LICENSE` file—inspect any bundled README/license inside the zip if downloaded. Multi-GB size makes bundling impractical; treat as optional user-initiated download only if `#7` proves value. | `needs-review` |

## 6. Spelling engines and dictionaries (English and Spanish)

| Item | Version / commit | SPDX / license | Primary source URL | Accessed (UTC) | Obligations | Commercial / redistribution constraints | Status |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Hunspell (`hunspell/hunspell`) | `v1.7.6` | `MPL-1.1 OR GPL-2.0-or-later OR LGPL-2.1-or-later` | [license.hunspell](https://github.com/hunspell/hunspell/blob/v1.7.6/license.hunspell) | 2026-12-11 | Elect one license from the disjunctive tri-license: under `MPL-1.1`, file-level copyleft applies (disclose source of any modified Hunspell files + notices); under `LGPL-2.1-or-later`, dynamic linking/relinkability + source offer for Hunspell applies. | Commercial use allowed under `MPL-1.1` or `LGPL-2.1-or-later` with compliance, but copyleft/linking obligations and compatibility with the undecided outbound license require review (or evaluate permissive Rust spellcheckers / native `NSSpellChecker` first). | `needs-review` |
| English Hunspell dictionary (`en_US`) — LibreOffice / SCOWL | LibreOffice `79195b017e6d` (SCOWL `2020.12.07`); upstream `en-wl/wordlist` `rel-2026.02.25` | `custom` (composite permissive: MIT-like + modified BSD-3-Clause-like + Public Domain) | [LibreOffice README_en_US.txt](https://github.com/LibreOffice/dictionaries/blob/79195b017e6d70151337856c59e7d13d311d6630/en/README_en_US.txt), [SCOWL/ESDB Copyright](https://github.com/en-wl/wordlist/blob/rel-2026.02.25/Copyright) | 2026-12-11 | Preserve Kevin Atkinson / Benjamin Titze permission notices and Geoff Kuenning Ispell BSD notice (mark modified versions; no endorsement). If generating from upstream `en-wl/wordlist` (`rel-2026.02.25`), also preserve the required COCA notice in `Copyright` and avoid Australian/size->80 extras unless their sub-notices are included. | Commercial use and bundling permitted for `en_US.{aff,dic}` alone. **Do not copy `LibreOffice/dictionaries/en/` wholesale:** the same folder contains `en_GB` (unversioned **LGPL** per `README_en_GB.txt`), `license.txt` (`GPL-2.0-only`), and Lightproof (`MPL-1.1 OR GPL-3.0-or-later OR LGPL-3.0-or-later`). | `clear` |
| English (`en_GB`) — LibreOffice bundle | LibreOffice `79195b017e6d` | `LGPL` (version unspecified in `README_en_GB.txt`) | [README_en_GB.txt](https://github.com/LibreOffice/dictionaries/blob/79195b017e6d70151337856c59e7d13d311d6630/en/README_en_GB.txt) | 2026-12-11 | LGPL copyleft obligations; exact LGPL version is ambiguous in the README. | Avoid bundling LibreOffice's `en_GB` when permissive British English dictionaries can be generated directly from SCOWL (`en-wl/wordlist`). | `needs-review` |
| Spanish Hunspell dictionary (`es_*`) — LibreOffice / RLA-ES | `sbosio/rla-es` `v2.9`; LibreOffice `79195b017e6d` | `GPL-3.0-or-later OR LGPL-3.0-or-later OR MPL-1.1` (upstream text says "MPL versión 1.1 o posterior") | [LibreOffice es/LICENSE.md](https://github.com/LibreOffice/dictionaries/blob/79195b017e6d70151337856c59e7d13d311d6630/es/LICENSE.md), [rla-es LICENSE.md](https://github.com/sbosio/rla-es/blob/v2.9/LICENSE.md) | 2026-12-11 | Elect one license from the disjunctive tri-license. Under `MPL-1.1` (file-level copyleft), preserve license/copyright notices and make source available for the `.dic`/`.aff` files (and any modifications to them). **Exclude** the Spanish thesaurus (`th_es_*`), which is separately licensed under `LGPL-2.1-only`. | Commercial use and bundling of unmodified `.dic`/`.aff` data files are generally feasible under `MPL-1.1` without copylefting separate application code, subject to legal review once the project's outbound license is chosen. | `needs-review` |

## 7. Browser native messaging (API and store distribution constraints)

Per issue `#8` and `#9` scope, this section records only API and store-policy constraints affecting distribution.

| Platform / store | API / policy scope | Primary source URL | Accessed (UTC) | Distribution and store-policy constraints | Status |
| --- | --- | --- | --- | --- | --- |
| Chrome / Chrome Web Store (CWS) | Manifest V3 `nativeMessaging` API + CWS Developer Program Policies | [Chrome Native Messaging](https://developer.chrome.com/docs/extensions/develop/concepts/native-messaging), [CWS Program Policies](https://developer.chrome.com/docs/webstore/program-policies/policies) | 2026-12-11 | (1) **Separate native binary distribution:** CWS does not host, bundle, or sign native executables; the desktop app installer must install the native host binary and host manifest separately. (2) **Origin allowlist:** Host manifest must pin `allowed_origins` to explicit `chrome-extension://<id>/` entries. (3) **Disclosure & privacy:** Store listing must upfront-disclose the required companion native binary; CWS Single Purpose and Limited Use / User Data Privacy policies govern all user text transferred over the bridge; no remotely hosted or obfuscated code. (4) **Runtime & enterprise limits:** Host-to-extension messages are capped at 1 MB (64 MiB extension-to-host); enterprise Chrome policies (`NativeMessagingAllowlist`, `NativeMessagingUserLevelHosts`) can restrict or block hosts. | `needs-review` |
| Firefox / Add-ons for Firefox (AMO) | WebExtensions `nativeMessaging` API + Mozilla Add-on Policies | [MDN Native Messaging](https://developer.mozilla.org/en-US/docs/Mozilla/Add-ons/WebExtensions/Native_messaging), [Mozilla Add-on Policies](https://extensionworkshop.com/documentation/publish/add-on-policies/), [AMO Signing & Distribution](https://extensionworkshop.com/documentation/publish/signing-and-distribution-overview/) | 2026-12-11 | (1) **Extension signing vs. native binary:** Firefox requires extensions (`.xpi`) to be signed through AMO (listed or unlisted self-distributed), while **AMO does not review, sign, or host companion native binaries**—the desktop app installer owns native host distribution and manifest registration. (2) **Extension ID allowlist:** Host manifest must pin `allowed_extensions` to the extension's `browser_specific_settings.gecko.id`. (3) **Policy extension to native app:** Mozilla Add-on Policies explicitly state that all privacy, data-collection, and user-consent rules apply equally to **any data sent to the native application**. (4) **Review requirements:** Upfront disclosure that a companion app is required, readable non-obfuscated JS (source submission required if minified/bundled), and reviewer testing notes. | `needs-review` |

## Unresolved items for maintainer and legal review

> [!IMPORTANT]
> Resolve these open items before bundling affected dependencies or publishing a release (none block Wave 2 `#6` benchmarking of Apache-2.0 Qwen3/Qwen3.5/Gemma 4 models or Wave 1 `#7` isolated localhost runs).

1. **Undecided outbound project license (`needs legal + maintainer decision`):** The repository is public without a license ([Decision Journal SD12](../../docs/strategy/Decision-Journal.md)). Choosing permissive (`MIT`/`Apache-2.0`), copyleft (`GPL`/`AGPL`), or proprietary licensing determines how `LGPL-2.1-or-later` (LanguageTool), `MPL-1.1` (RLA-ES / Hunspell), and `Apache-2.0` (GPUI / Harper / Qwen / Gemma 4 — notably incompatible with `GPL-2.0-only`) can be combined.
2. **Gemma 3 gating and pass-through terms (`needs legal review` if used beyond local testing):** `google/gemma-3-*` requires manual Hugging Face gating plus enforceable Section 3.2 Prohibited Use Policy pass-through and Notice files on any redistribution. **Maintainer decision:** prefer ungated `Apache-2.0` **`google/gemma-4-*`** and **`Qwen/Qwen3*` / `Qwen/Qwen3.5*`** in `#6` and the future Model Manager registry unless Gemma 3 benchmarks uniquely justify legal review and EULA pass-through UI.
3. **GRMR grammar-model licensing (`blocked` for Gemma/Llama variants; `needs legal review` for Qwen3 variant):**
   - `qingy2024/GRMR-V3-G4B`, `GRMR-2B-Instruct`, and `GRMR-V3-L3B` are **`blocked`** because their `apache-2.0` cards contradict upstream Gemma/Llama base-model terms.
   - `qingy2024/GRMR-V3-Q4B` uses an Apache-2.0 Qwen3 base, but its fine-tuning dataset (`qingy2024/grmr-v4-60k`) contains synthetic `model`-generated outputs with undocumented teacher-model terms; do not ship in the product registry without provenance/legal sign-off.
4. **LanguageTool bundling vs. process isolation (`needs legal + architecture review`):** If `#7` recommends LanguageTool for Spanish, confirm (a) `LGPL-2.1-or-later` compliance via isolated localhost process + source offer for any modifications, (b) removal/exclusion of unused language modules with incompatible/share-alike data (such as `CC-BY-SA-4.0` German POS dict), (c) JVM runtime license if bundling a JRE, and (d) inspection of any license inside the optional `ngrams-es` zip before recommending or linking it.
5. **Spanish spelling dictionary and spellchecker engine (`needs legal review`):** `sbosio/rla-es` (`MPL-1.1` option) and `hunspell` (`MPL-1.1` / `LGPL-2.1-or-later`) carry file-level or library-level copyleft obligations. Confirm whether macOS `NSSpellChecker` suffices for MVP or whether bundling unmodified `rla-es` `.dic`/`.aff` under `MPL-1.1` with notice + source link is approved.
6. **Apple Developer Program and distribution channel (`needs maintainer + legal review`):** Accessibility (`AXUIElement`) precludes Mac App Store sandboxing, committing macOS distribution to Developer ID signing + Hardened Runtime + Apple notarization (requires paid Apple Developer Program membership). Review ADPLA generative-model terms before shipping `FoundationModels` integration (`#5`, `#23`).
7. **Browser store policies (`needs maintainer review before #8 release`):** Verify CWS and AMO privacy disclosures, user-consent flows, and external installer documentation before publishing any browser extension.
8. **Transitive dependency graph not yet audited:** No `Cargo.lock`, `package-lock.json`, or `pom.xml` exists in the repository yet. Transitive crates (e.g., inside `gpui`, `tauri`, `harper-core`, `llama-cpp-2`) must be audited automatically once `#11` initializes the workspace.

## Repeatable verification steps

Re-run these commands whenever a dependency, model revision, or runtime is pinned in M01 (`#1`, `#5`–`#8`) or M02 (`#11`, `#20`–`#28`). All commands read public metadata only and download no model weights.

### 1. Re-verify GitHub repository licenses at a pinned tag or commit

```bash
# Replace <owner>/<repo> and <ref> with the pinned tag or commit SHA
gh api repos/<owner>/<repo>/license --jq '{repo: .html_url, spdx: .license.spdx_id, path: .path}'
gh api "repos/<owner>/<repo>/contents/Cargo.toml?ref=<ref>" --jq '.content' | base64 -d | grep -i "license"
```

Example pinned targets audited in this note:

- `zed-industries/gpui` @ `96d5a490dcbda44d216a09ef2865414f26aa94d2`
- `longbridge/gpui-kit` @ `v0.13.0`
- `tauri-apps/tauri` @ `tauri-v2.13.0`, `tauri-apps/wry` @ `wry-v0.58.2`, `tauri-apps/tao` @ `tao-v0.38.0`
- `ggml-org/llama.cpp` @ `v1.1.1`, `ggml-org/ggml` @ `v1.2.0`, `utilityai/llama-cpp-rs` @ `0.1.161`
- `Automattic/harper` @ `v3.4.0`, `languagetool-org/languagetool` @ `v6.8`
- `hunspell/hunspell` @ `v1.7.6`, `LibreOffice/dictionaries` @ `79195b017e6d70151337856c59e7d13d311d6630`, `sbosio/rla-es` @ `v2.9`, `en-wl/wordlist` @ `rel-2026.02.25`

### 2. Re-verify Hugging Face model card licenses, gating, and base models

```bash
# Inspect license, gating, commit SHA, and base_model without downloading weights
for repo in \
  "Qwen/Qwen3-4B" \
  "Qwen/Qwen3-4B-GGUF" \
  "Qwen/Qwen3.5-4B" \
  "google/gemma-3-4b-it" \
  "google/gemma-4-E4B-it" \
  "qingy2024/GRMR-V3-Q4B" \
  "qingy2024/GRMR-V3-G4B"; do
  curl -sSL "https://huggingface.co/api/models/${repo}" | python3 -c '
import sys, json
m = json.load(sys.stdin)
cd = m.get("cardData", {})
print(m.get("id"), "sha=" + str(m.get("sha", ""))[:12], "license=" + str(cd.get("license")), "base_model=" + str(cd.get("base_model")), "gated=" + str(m.get("gated")))
'
done
```

For any derivative or third-party GGUF quantization, **always trace `base_model` recursively** back to the original weights and verify that the derivative's `license` field does not conflict with the upstream terms.

### 3. Re-verify vendor terms and store policies (manual check at release)

Re-read the canonical vendor URLs before signing/notarizing or submitting extensions:

- Apple: [Apple Legal SLAs](https://www.apple.com/legal/sla/), [Xcode SLA PDF](https://www.apple.com/legal/sla/docs/xcode.pdf), [ADPLA](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/), [Notarization](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)
- Google Gemma: [Gemma Terms of Use](https://ai.google.dev/gemma/terms), [Gemma Prohibited Use Policy](https://ai.google.dev/gemma/prohibited_use_policy), [Gemma 4 License](https://ai.google.dev/gemma/docs/gemma_4_license)
- Browser stores: [Chrome Native Messaging](https://developer.chrome.com/docs/extensions/develop/concepts/native-messaging), [CWS Program Policies](https://developer.chrome.com/docs/webstore/program-policies/policies), [MDN Native Messaging](https://developer.mozilla.org/en-US/docs/Mozilla/Add-ons/WebExtensions/Native_messaging), [Mozilla Add-on Policies](https://extensionworkshop.com/documentation/publish/add-on-policies/)

### 4. Automated transitive dependency checks once code exists (`#11`, `#14`)

Once `#11` initializes the Rust workspace and `#14` configures CI:

```bash
# Enforce allowlisted SPDX licenses across the full Cargo dependency graph
cargo deny check licenses

# Generate third-party attribution notices for bundled binaries
cargo about generate about.hbs > THIRD_PARTY_NOTICES.html
```

If a Tauri JS/TS frontend or LanguageTool Java artifact is adopted, add equivalent lockfile license checks (`license-checker` / `pnpm licenses list` for JS; Maven license report for Java) to CI before any beta release.

## Limitations

- **No transitive graph audit yet:** Only top-level candidate repos and explicitly named sub-crates (`wry`, `tao`, `llama-cpp-2`, `harper-core`) were audited because no lockfiles exist in the repository yet.
- **No archive extraction performed:** Consistent with `#9` rules (no downloads), binary archives such as LanguageTool standalone zips and `ngrams-*.zip` were not downloaded or unpacked; internal notice files inside those archives must be inspected when downloaded in `#7` or later.
- **Gated model cards:** Unauthenticated raw README fetches for `google/gemma-3-*` return an access-restricted response; license metadata was verified via the public Hugging Face model API (`cardData.license: gemma`, `gated: manual`) and the public [Gemma Terms of Use](https://ai.google.dev/gemma/terms).
- **Point-in-time snapshot:** Upstream licenses, Apple agreements, and browser store policies can change; re-verification is required whenever versions are pinned or before release.

## Next actions

1. **Unblock `#6` (Wave 2):** Proceed with `Apache-2.0`, ungated `Qwen/Qwen3-*`, `Qwen/Qwen3.5-*`, and `google/gemma-4-*` candidates; decide whether `google/gemma-3-*` (gated/custom terms) or `qingy2024/GRMR-V3-Q4B` (synthetic dataset provenance) merit evaluation given their `needs-review` status; exclude `blocked` `GRMR-V3-G4B`/`GRMR-2B-Instruct`/`GRMR-V3-L3B` and `coedit-large`.
2. **Inform `#7` and `#10`:** Factor LanguageTool's `LGPL-2.1-or-later` + mixed-resource + JVM footprint and RLA-ES's `MPL-1.1` option into ADR-level Spanish grammar and spelling decisions.
3. **Maintainer decision (SD12):** Select the repository's outbound license and commercial policy, then obtain legal review on any `needs-review` component kept after `#10` ADRs.
4. **Automate in `#11` / `#14`:** Configure `cargo-deny` with an approved SPDX allowlist and pin exact model/dictionary revision SHAs and license metadata in the Model Manager registry (`#20`).
