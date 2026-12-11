# R09 — Dependency and model license audit

- Date: 2026-12-11 (UTC) / 2026-12-10 (local)
- Issue: [#9](https://github.com/je-martinez/local-writing-assistant/issues/9) (M01 wave 1; feeds [#1](https://github.com/je-martinez/local-writing-assistant/issues/1), [#5](https://github.com/je-martinez/local-writing-assistant/issues/5), [#6](https://github.com/je-martinez/local-writing-assistant/issues/6), [#7](https://github.com/je-martinez/local-writing-assistant/issues/7), [#8](https://github.com/je-martinez/local-writing-assistant/issues/8), [#10](https://github.com/je-martinez/local-writing-assistant/issues/10))
- Base commit: `93f316a` (`origin/main`)
- Environment: macOS 27.2.1 (`26B131`), Antigravity (`agy 1.5.28`) via Orca; public web/API inspection only (no model weights, archives, or packages downloaded)
- Status: revised after independent review on PR [#121](https://github.com/je-martinez/local-writing-assistant/pull/121); maintainer and legal review required for flagged items

> [!WARNING]
> This note is a technical engineering inventory, **not legal advice**. Items marked `needs-review` or `blocked` require maintainer decision and, where noted, qualified legal review before bundling, redistributing, or shipping in any release.

## Scope and methodology

This audit inventories the candidate UI frameworks, Apple SDKs, inference runtimes, downloadable model weights, grammar engines, spelling dictionaries, and browser native-messaging distribution policies named in [SPEC.md](../../SPEC.md), [Architecture](../../docs/strategy/Architecture.md), [Local AI](../../docs/strategy/Local-AI.md), and M01 issues `#1`–`#10`.

- **Source code vs. model weights:** Software source licenses and model weight redistribution terms are audited separately. A permissive runtime (`MIT`) does not relax custom or gated terms on model weights, and fine-tuned or quantized derivatives inherit upstream base-model obligations.
- **Explicit allowlist rule (no family wildcards):** Model clearance applies **only** to the exact repository IDs, full 40-character revision SHAs, and (for GGUF) exact filenames and SHA-256 hashes listed as `clear` in Sections 4.1 and 4.2. Sibling models in the same naming family can carry restrictive licenses (for example, `Qwen/Qwen3.8-Flash-Next` uses the Qwen Community License 1.0 and `Qwen/Qwen3-Omni-30B-A3B-Instruct` uses `license: other`). Any repository, revision, or quantized file not explicitly listed below is **not cleared** until audited.
- **Public-only evidence:** Every SPDX identifier, version/tag/commit, SHA-256 digest, and policy requirement below was verified directly against public upstream license files, repository manifests, Hugging Face revision/tree APIs, or official vendor documentation on `2026-12-11` (UTC). No weights or binary packages were downloaded.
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
| `#6` GGUF model benchmark | **Explicit allowlist cleared** | **Cleared allowlist only:** the 10 pinned `Apache-2.0` base/instruct repos in Section 4.1 and the 6 pinned `Apache-2.0` GGUF repos (with exact filenames and SHA-256 hashes) in Section 4.2 (`Qwen/Qwen3-4B-GGUF`, `Qwen/Qwen3-8B-GGUF`, `ggml-org/Qwen3.5-0.8B-GGUF`, `ggml-org/Qwen3.5-4B-GGUF`, `google/gemma-4-E4B-it-qat-q4_0-gguf`, `google/gemma-4-12B-it-qat-q4_0-gguf`). **Not cleared (`needs-review`):** `Qwen/Qwen3.8-Flash-Next`, `Qwen/Qwen3-Omni-30B-A3B-Instruct`, the five pinned `google/gemma-3` repos, and `qingy2024/GRMR-V3-Q4B` / `GRMR-V3-Q1.7B`. **Blocked:** `qingy2024/GRMR-V3-G4B`, `qingy2024/GRMR-2B-Instruct`, `qingy2024/GRMR-V3-L3B`, and `grammarly/coedit-large`. |
| `#7` Grammar engines | **Clear (Harper) / Needs review (LanguageTool)** | `harper-core` / `harper-cli` (`v3.4.0`, `Apache-2.0`) is clear. `LanguageTool` `v6.6` (used in `#7`) and `v6.8` (`LGPL-2.1-or-later` + mixed resource licenses + JVM requirement) and optional `CC-BY-3.0` n-gram data are usable for isolated localhost testing in `#7` but require legal/packaging review before any bundling. |
| `#8` Browser native messaging | **Needs review before store release** | Both Chrome Web Store and Firefox AMO prohibit hosting native binaries in the store, mandate upfront companion-app disclosure, and apply store privacy/data rules to data sent over `nativeMessaging`. |
| Dictionaries (EN / ES) | **Clear (pinned `en_US` + full README / SCOWL) / Needs review (`RLA-ES`, Hunspell)** | LibreOffice `en_US.aff`/`en_US.dic` is clear **when shipped with the complete pinned `README_en_US.txt`** (do not copy `en/` wholesale). Upstream SCOWL (`en-wl/wordlist` `rel-2026.02.25`) is clear when paired with the applicable sections of its pinned `Copyright` file. Spanish `RLA-ES` (`GPL-3.0-or-later OR LGPL-3.0-or-later OR MPL-1.1`, exclude `LGPL-2.1-only` thesaurus) and `hunspell` are `needs-review`. |

## 1. UI frameworks and components

| Item | Version / commit | SPDX / license | Primary source URL | Accessed (UTC) | Obligations | Commercial / redistribution constraints | Status |
| --- | --- | --- | --- | --- | --- | --- | --- |
| GPUI (`zed-industries/gpui`) | `0.3.0` (`96d5a490dcbda44d216a09ef2865414f26aa94d2`) | `Apache-2.0` | [LICENSE-APACHE](https://github.com/zed-industries/gpui/blob/96d5a490dcbda44d216a09ef2865414f26aa94d2/LICENSE-APACHE), [crates/gpui/Cargo.toml](https://github.com/zed-industries/gpui/blob/96d5a490dcbda44d216a09ef2865414f26aa94d2/crates/gpui/Cargo.toml) | 2026-12-11 | Retain copyright notice, Apache-2.0 text, and mark modified files. | Commercial use and redistribution allowed; patent grant and retaliation clause apply. Now standalone from `zed-industries/zed` (whose root includes `LICENSE-GPL`). | `clear` |
| GPUI Component / GPUI Kit (`longbridge/gpui-kit`, formerly `gpui-component`) | `v0.13.0` (`gpui-component 0.13.0`) | `Apache-2.0` (code); `CC-BY-4.0` (docs option) | [LICENSE-APACHE](https://github.com/longbridge/gpui-kit/blob/v0.13.0/LICENSE-APACHE), [crates/component/Cargo.toml](https://github.com/longbridge/gpui-kit/blob/v0.13.0/crates/component/Cargo.toml) | 2026-12-11 | Retain Apache-2.0 notice for crate/code; if reusing website prose/illustrations under `LICENSE-DOCS.md`, give CC BY 4.0 credit. | Software crates and code snippets remain `Apache-2.0`; commercial use and redistribution allowed. | `clear` |
| Tauri 2 (`tauri-apps/tauri`) | `tauri-v2.13.0` (`tauri 2.13.0`) | `Apache-2.0 OR MIT` | [LICENSE-APACHE-2.0](https://github.com/tauri-apps/tauri/blob/tauri-v2.13.0/LICENSE-APACHE-2.0), [LICENSE-MIT](https://github.com/tauri-apps/tauri/blob/tauri-v2.13.0/LICENSE-MIT), [Cargo.toml](https://github.com/tauri-apps/tauri/blob/tauri-v2.13.0/Cargo.toml) | 2026-12-11 | Comply with either MIT or Apache-2.0 notice preservation. | Commercial use and redistribution allowed under chosen license. | `clear` |
| WRY (`tauri-apps/wry`, Tauri WebView wrapper) | `wry-v0.58.2` (`0.58.2`) | `Apache-2.0 OR MIT` | [LICENSE-APACHE](https://github.com/tauri-apps/wry/blob/wry-v0.58.2/LICENSE-APACHE), [Cargo.toml](https://github.com/tauri-apps/wry/blob/wry-v0.58.2/Cargo.toml) | 2026-12-11 | Comply with either MIT or Apache-2.0 notice preservation. | Commercial use and redistribution allowed; links macOS system `WKWebView` dynamically rather than bundling WebKit. | `clear` |
| TAO (`tauri-apps/tao`, Tauri windowing) | `tao-v0.38.0` (`0.38.0`) | `Apache-2.0` | [LICENSE](https://github.com/tauri-apps/tao/blob/tao-v0.38.0/LICENSE), [Cargo.toml](https://github.com/tauri-apps/tao/blob/tao-v0.38.0/Cargo.toml) | 2026-12-11 | Retain Apache-2.0 license text and copyright notices. | Commercial use and redistribution allowed; patent grant applies. | `clear` |
| macOS `WKWebView` (WebKit system framework) | System OS component (macOS) | Terms of use (no SPDX) | [WKWebView documentation](https://developer.apple.com/documentation/webkit/wkwebview), [Apple Legal SLAs](https://www.apple.com/legal/sla/) | 2026-12-11 | Dynamically link OS framework; follow Xcode/Apple SDKs Agreement and ADPLA. | Not bundled or redistributed by the app; macOS-only system dependency (future Linux/Windows ports use WebKitGTK/WebView2 under separate terms). | `clear` |
| React (`react/react`, Tauri frontend candidate) | `v19.3.1` | `MIT` | [LICENSE](https://github.com/react/react/blob/v19.3.1/LICENSE) | 2026-12-11 | Retain MIT copyright and permission notice. | Commercial use and redistribution allowed. | `clear` |
| TypeScript (`microsoft/TypeScript`, Tauri frontend candidate) | `v7.0.2` | `Apache-2.0` | [LICENSE.txt](https://github.com/microsoft/TypeScript/blob/v7.0.2/LICENSE.txt) | 2026-12-11 | Retain Apache-2.0 notice if distributing compiler/runtime files (transpiled output is developer code). | Commercial use and redistribution allowed. | `clear` |

## 2. Apple SDKs (terms of use, no SPDX)

Apple system frameworks are proprietary platform SDKs governed by contract, not open-source SPDX licenses.

| Item | Version / target | Terms of use | Primary source URL | Accessed (UTC) | Obligations | Commercial / redistribution constraints | Status |
| --- | --- | --- | --- | --- | --- | --- | --- |
| AppKit (including `NSSpellChecker`, non-activating `NSPanel`) | macOS SDK (Xcode) | Xcode and Apple SDKs Agreement; Apple Developer Program License Agreement (ADPLA) | [AppKit](https://developer.apple.com/documentation/appkit), [Xcode SLA PDF](https://www.apple.com/legal/sla/docs/xcode.pdf), [ADPLA](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/) | 2026-12-11 | Use public APIs only; do not redistribute SDK binaries/headers; for direct distribution outside the Mac App Store, sign with a Developer ID certificate, enable Hardened Runtime, and submit for Apple notarization (with optional ticket stapling for offline Gatekeeper verification). | Commercial distribution permitted for Apple Developer Program members ($99/yr); see [Notarizing macOS software before distribution](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) (Gatekeeper checks notarization tickets online and uses a stapled ticket when offline). | `clear` |
| Accessibility (`ApplicationServices` / `AXUIElement` / `AXObserver`) | macOS SDK (Xcode) | Xcode and Apple SDKs Agreement; ADPLA | [ApplicationServices](https://developer.apple.com/documentation/applicationservices), [Protecting user data with App Sandbox](https://developer.apple.com/documentation/security/protecting-user-data-with-app-sandbox), [Notarizing macOS software before distribution](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) | 2026-12-11 | Runtime TCC user authorization required; use public APIs only and respect user consent; outside the Mac App Store, Developer ID signing, Hardened Runtime, and notarization apply (with ticket stapling for offline verification). | **Sandbox consequence (distribution choice belongs to maintainer):** Apple's App Sandbox documentation restricts sandboxed apps from controlling other apps through Accessibility APIs, and Mac App Store distribution requires App Sandbox. Consequently, the proposed cross-app `AXUIElement` capture/replacement design cannot be shipped in a standard Mac App Store sandbox; the maintainer must decide whether to distribute directly via Developer ID + notarization (requiring a paid Apple Developer Program membership) or alter scope for Mac App Store compatibility. | `needs-review` |
| FoundationModels (`SystemLanguageModel`) | macOS SDK (Apple Intelligence-capable Apple Silicon macOS) | Xcode and Apple SDKs Agreement; ADPLA (including Apple Intelligence / generative-model terms) | [FoundationModels](https://developer.apple.com/documentation/foundationmodels), [ADPLA](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/), [Xcode SLA PDF](https://www.apple.com/legal/sla/docs/xcode.pdf) | 2026-12-11 | Invoke only through public on-device APIs; check runtime availability, supported locales, and OS readiness; follow Apple safety/privacy and entitlement terms. | **No model weight redistribution:** Apple owns installation, versioning, and licensing of the system model. The app must never extract, bundle, or mimic download/delete ownership of Apple weights. Verify current ADPLA terms for any custom adapters or commercial entitlements before release. | `needs-review` |

## 3. Inference runtimes and bindings

| Item | Version / commit | SPDX / license | Primary source URL | Accessed (UTC) | Obligations | Commercial / redistribution constraints | Status |
| --- | --- | --- | --- | --- | --- | --- | --- |
| llama.cpp (`ggml-org/llama.cpp`) | `v1.1.1` (build release `b12977`) | `MIT` | [LICENSE](https://github.com/ggml-org/llama.cpp/blob/v1.1.1/LICENSE) | 2026-12-11 | Retain MIT copyright/permission notice and bundled third-party notice (`licenses/LICENSE-jsonhpp`, MIT). | Commercial use and bundling allowed. Covers runtime code only, **not** GGUF model weights. | `clear` |
| ggml (`ggml-org/ggml`) | `v1.2.0` | `MIT` | [LICENSE](https://github.com/ggml-org/ggml/blob/v1.2.0/LICENSE) | 2026-12-11 | Retain MIT copyright and permission notice. | Commercial use and bundling allowed. | `clear` |
| `llama-cpp-2` / `llama-cpp-sys-2` (`utilityai/llama-cpp-rs`) | `0.1.161` | `MIT OR Apache-2.0` | [LICENSE-MIT](https://github.com/utilityai/llama-cpp-rs/blob/0.1.161/LICENSE-MIT), [LICENSE-APACHE](https://github.com/utilityai/llama-cpp-rs/blob/0.1.161/LICENSE-APACHE) | 2026-12-11 | Comply with MIT or Apache-2.0 notice preservation; also carry vendored `llama.cpp` MIT notice. | Commercial use and bundling allowed. Note: optional `llguidance`/`toktrie` feature adds extra transitive crates to verify with `cargo-deny` if enabled. | `clear` |
| ONNX Runtime (`microsoft/onnxruntime`, optional candidate) | `v1.32.0` | `MIT` | [LICENSE](https://github.com/microsoft/onnxruntime/blob/v1.32.0/LICENSE) | 2026-12-11 | Retain MIT notice and `ThirdPartyNotices.txt` if redistributing binaries. | Commercial use and bundling allowed; optional execution providers (e.g., proprietary GPU SDKs) have separate terms. | `clear` |
| Candle (`huggingface/candle`, optional candidate) | `0.11.0` | `MIT OR Apache-2.0` | [LICENSE-APACHE](https://github.com/huggingface/candle/blob/0.11.0/LICENSE-APACHE) | 2026-12-11 | Comply with MIT or Apache-2.0 notice preservation. | Commercial use and bundling allowed. | `clear` |
| MLX (`ml-explore/mlx`, optional candidate) | `v0.32.5` | `MIT` | [LICENSE](https://github.com/ml-explore/mlx/blob/v0.32.5/LICENSE) | 2026-12-11 | Retain MIT notice and bundled third-party notices. | Commercial use and bundling allowed (Apple Silicon / Metal focused). | `clear` |
| Ollama (`ollama/ollama`, optional external candidate) | `v0.40.21` | `MIT` | [LICENSE](https://github.com/ollama/ollama/blob/v0.40.21/LICENSE) | 2026-12-11 | Retain MIT notice if integrating/bundling Ollama itself. | Ollama source is MIT, but [Local AI](../../docs/strategy/Local-AI.md) forbids requiring an external runtime without a decision, and models pulled via Ollama carry their own model licenses. | `needs-review` |

## 4. Model weights (explicit pinned allowlist and non-cleared candidates)

Model weight terms are independent of `llama.cpp` (`MIT`). Clearance below is **strictly per exact repository ID, full revision SHA, and (for GGUF) exact filename and SHA-256 digest**—never by model-family prefix or wildcard.

### 4.1 Cleared base and instruction model allowlist (`clear`)

Every row below was checked at its exact 40-character Hugging Face revision on `2026-12-11` (UTC) with `cardData.license == "apache-2.0"`, `gated == false`, and verified `Apache-2.0` root base lineage.

| Repository ID | Full revision SHA | Card `license` / SPDX / gating | Base-model lineage | Primary source URL | Accessed (UTC) | Obligations & commercial/redistribution notes | Status |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `Qwen/Qwen3-1.7B` | `70d244cc86ccca08cf5af4e1e306ecf908b1ad5e` | `apache-2.0` / `Apache-2.0` / `gated: false` | `Qwen/Qwen3-1.7B-Base` (`ea980cb0a6c2ae4b936e82123acc929f1cec04c1`, `apache-2.0`) | [LICENSE](https://huggingface.co/Qwen/Qwen3-1.7B/blob/70d244cc86ccca08cf5af4e1e306ecf908b1ad5e/LICENSE) | 2026-12-11 | Retain Apache-2.0 text/notices; mark modifications if re-quantizing. Commercial use and redistribution allowed. | `clear` |
| `Qwen/Qwen3-4B` | `1cfa9a7208912126459214e8b04321603b3df60c` | `apache-2.0` / `Apache-2.0` / `gated: false` | `Qwen/Qwen3-4B-Base` (`906bfd4b4dc7f14ee4320094d8b41684abff8539`, `apache-2.0`) | [LICENSE](https://huggingface.co/Qwen/Qwen3-4B/blob/1cfa9a7208912126459214e8b04321603b3df60c/LICENSE) | 2026-12-11 | Retain Apache-2.0 text/notices; mark modifications if re-quantizing. Commercial use and redistribution allowed. | `clear` |
| `Qwen/Qwen3-8B` | `b968826d9c46dd6066d109eabc6255188de91218` | `apache-2.0` / `Apache-2.0` / `gated: false` | `Qwen/Qwen3-8B-Base` (`49e3418fbbbca6ecbdf9608b4d22e5a407081db4`, `apache-2.0`) | [LICENSE](https://huggingface.co/Qwen/Qwen3-8B/blob/b968826d9c46dd6066d109eabc6255188de91218/LICENSE) | 2026-12-11 | Retain Apache-2.0 text/notices; mark modifications if re-quantizing. Commercial use and redistribution allowed. | `clear` |
| `Qwen/Qwen3.5-0.8B` | `2fc06364715b967f1860aea9cf38778875588b17` | `apache-2.0` / `Apache-2.0` / `gated: false` | `Qwen/Qwen3.5-0.8B-Base` (`dc7cdfe2ee4154fa7e30f5b51ca41bfa40174e68`, `apache-2.0`) | [LICENSE](https://huggingface.co/Qwen/Qwen3.5-0.8B/blob/2fc06364715b967f1860aea9cf38778875588b17/LICENSE) | 2026-12-11 | Retain Apache-2.0 text/notices; mark modifications if re-quantizing. Commercial use and redistribution allowed. | `clear` |
| `Qwen/Qwen3.5-2B` | `15852e8c16360a2fea060d615a32b45270f8a8fc` | `apache-2.0` / `Apache-2.0` / `gated: false` | `Qwen/Qwen3.5-2B-Base` (`b1485b2fa6dfa1287294f269f5fb618e03d52d7c`, `apache-2.0`) | [LICENSE](https://huggingface.co/Qwen/Qwen3.5-2B/blob/15852e8c16360a2fea060d615a32b45270f8a8fc/LICENSE) | 2026-12-11 | Retain Apache-2.0 text/notices; mark modifications if re-quantizing. Commercial use and redistribution allowed. | `clear` |
| `Qwen/Qwen3.5-4B` | `851bf6e806efd8d0a36b00ddf55e13ccb7b8cd0a` | `apache-2.0` / `Apache-2.0` / `gated: false` | `Qwen/Qwen3.5-4B-Base` (`1001bb4d826a52d1f399e183466143f4da7b741b`, `apache-2.0`) | [LICENSE](https://huggingface.co/Qwen/Qwen3.5-4B/blob/851bf6e806efd8d0a36b00ddf55e13ccb7b8cd0a/LICENSE) | 2026-12-11 | Retain Apache-2.0 text/notices; mark modifications if re-quantizing. Commercial use and redistribution allowed. | `clear` |
| `Qwen/Qwen3.5-9B` | `c202236235762e1c871ad0ccb60c8ee5ba337b9a` | `apache-2.0` / `Apache-2.0` / `gated: false` | `Qwen/Qwen3.5-9B-Base` (`68c46c4b3498877f3ef123c856ecfde50c39f404`, `apache-2.0`) | [LICENSE](https://huggingface.co/Qwen/Qwen3.5-9B/blob/c202236235762e1c871ad0ccb60c8ee5ba337b9a/LICENSE) | 2026-12-11 | Retain Apache-2.0 text/notices; mark modifications if re-quantizing. Commercial use and redistribution allowed. | `clear` |
| `google/gemma-4-E2B-it` | `4adf15748de9e1a0097b6274cee9c15836c41c37` | `apache-2.0` / `Apache-2.0` / `gated: false` | `google/gemma-4-E2B` (`433813a669639fd7eaa83155828e9000ed357d53`, `apache-2.0`) | [README.md](https://huggingface.co/google/gemma-4-E2B-it/blob/4adf15748de9e1a0097b6274cee9c15836c41c37/README.md), [Gemma 4 License](https://ai.google.dev/gemma/docs/gemma_4_license) | 2026-12-11 | Retain Apache-2.0 text/notices (no legacy Gemma Terms pass-through; Google refers Gemma 4 directly to Apache 2.0). Commercial use and redistribution allowed. | `clear` |
| `google/gemma-4-E4B-it` | `4ecc2ba63bcac23ba4a767fc87025b1450f84c9c` | `apache-2.0` / `Apache-2.0` / `gated: false` | `google/gemma-4-E4B` (`11b8250ef59eb3ebc5dae7b21144d7b84f2c06dd`, `apache-2.0`) | [README.md](https://huggingface.co/google/gemma-4-E4B-it/blob/4ecc2ba63bcac23ba4a767fc87025b1450f84c9c/README.md), [Gemma 4 License](https://ai.google.dev/gemma/docs/gemma_4_license) | 2026-12-11 | Retain Apache-2.0 text/notices (no legacy Gemma Terms pass-through). Commercial use and redistribution allowed. | `clear` |
| `google/gemma-4-12B-it` | `43c9d014b231474fa7212dbb48a762566c2b255d` | `apache-2.0` / `Apache-2.0` / `gated: false` | `google/gemma-4-12B` (`1a2c7729392586f5ecddae8807ee2ef741eabb9a`, `apache-2.0`) | [README.md](https://huggingface.co/google/gemma-4-12B-it/blob/43c9d014b231474fa7212dbb48a762566c2b255d/README.md), [Gemma 4 License](https://ai.google.dev/gemma/docs/gemma_4_license) | 2026-12-11 | Retain Apache-2.0 text/notices (no legacy Gemma Terms pass-through). Commercial use and redistribution allowed. | `clear` |

### 4.2 Cleared GGUF artifact allowlist for `#6` (`clear`)

The six exact GGUF artifacts below match the `#6` benchmark pins (`research/r06-gguf-models/models.tsv`, summarized in [issue #6 comment 7611009700](https://github.com/je-martinez/local-writing-assistant/issues/6#issuecomment-7611009700)). Each artifact's full 40-character revision SHA, filename, exact byte size, LFS SHA-256 digest, `license: apache-2.0`, `gated: false`, and full Apache-2.0 base-model lineage were independently verified via the Hugging Face revision and tree APIs on `2026-12-11` (UTC) without downloading weights. Any other GGUF repository, revision, quantization, or auxiliary file (`mmproj-*.gguf`, `mtp-*.gguf`) is **not cleared** until audited.

| Repository ID | Full revision SHA | Exact GGUF filename | Quant | Bytes | LFS SHA-256 hash | Card `license` / SPDX / gating | Verified base-model lineage | Primary source URL | Accessed (UTC) | Obligations & notes | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `Qwen/Qwen3-4B-GGUF` | `bc640142c66e1fdd12af0bd68f40445458f3869b` | `Qwen3-4B-Q4_K_M.gguf` | `Q4_K_M` | `2497280256` | `7485fe6f11af29433bc51cab58009521f205840f5b4ae3a32fa7f92e8534fdf5` | `apache-2.0` / `Apache-2.0` / `gated: false` | `Qwen/Qwen3-4B` -> `Qwen/Qwen3-4B-Base` (all `apache-2.0`) | [LICENSE](https://huggingface.co/Qwen/Qwen3-4B-GGUF/blob/bc640142c66e1fdd12af0bd68f40445458f3869b/LICENSE) | 2026-12-11 | Official Qwen GGUF; retain Apache-2.0 `LICENSE` text/notices. | `clear` |
| `Qwen/Qwen3-8B-GGUF` | `7c41481f57cb95916b40956ab2f0b139b296d974` | `Qwen3-8B-Q4_K_M.gguf` | `Q4_K_M` | `5027783488` | `d98cdcbd03e17ce47681435b5150e34c1417f50b5c0019dd560e4882c5745785` | `apache-2.0` / `Apache-2.0` / `gated: false` | `Qwen/Qwen3-8B` -> `Qwen/Qwen3-8B-Base` (all `apache-2.0`) | [LICENSE](https://huggingface.co/Qwen/Qwen3-8B-GGUF/blob/7c41481f57cb95916b40956ab2f0b139b296d974/LICENSE) | 2026-12-11 | Official Qwen GGUF; retain Apache-2.0 `LICENSE` text/notices. | `clear` |
| `ggml-org/Qwen3.5-0.8B-GGUF` | `1c0b5292de5ccd62235595d1557c0d70d46c3d9d` | `Qwen3.5-0.8B-Q8_0.gguf` | `Q8_0` | `833590240` | `49738991d8d1441056f9048043a518bf61ff8c83bb51eed9b621358f7797da30` | `apache-2.0` / `Apache-2.0` / `gated: false` | `Qwen/Qwen3.5-0.8B` (`.src_sha` `2fc06364715b967f1860aea9cf38778875588b17`) -> `Qwen/Qwen3.5-0.8B-Base` (all `apache-2.0`) | [README.md](https://huggingface.co/ggml-org/Qwen3.5-0.8B-GGUF/blob/1c0b5292de5ccd62235595d1557c0d70d46c3d9d/README.md) | 2026-12-11 | Repo omits standalone `LICENSE`; include upstream Apache-2.0 text from `Qwen/Qwen3.5-0.8B` if redistributing. | `clear` |
| `ggml-org/Qwen3.5-4B-GGUF` | `8d43d974efc48399cb58957ad49c8b26bf5a109c` | `Qwen3.5-4B-Q4_K_M.gguf` | `Q4_K_M` | `3032091584` | `217002fa8008ef4fc6d548353a3aebef055a96e6ff8e0e2c0953ef8254a89c14` | `apache-2.0` / `Apache-2.0` / `gated: false` | `Qwen/Qwen3.5-4B` (`.src_sha` `851bf6e806efd8d0a36b00ddf55e13ccb7b8cd0a`) -> `Qwen/Qwen3.5-4B-Base` (all `apache-2.0`) | [README.md](https://huggingface.co/ggml-org/Qwen3.5-4B-GGUF/blob/8d43d974efc48399cb58957ad49c8b26bf5a109c/README.md) | 2026-12-11 | Repo omits standalone `LICENSE`; include upstream Apache-2.0 text from `Qwen/Qwen3.5-4B` if redistributing. | `clear` |
| `google/gemma-4-E4B-it-qat-q4_0-gguf` | `4b4a2c1d584be7264f87aac328a1bc739ce81b6c` | `gemma-4-E4B_q4_0-it.gguf` | `Q4_0 (QAT)` | `5154941280` | `676c35070db6dbe52f93e9c864ee0fba4eddea94b9c875d9cb10daff453fbaee` | `apache-2.0` / `Apache-2.0` / `gated: false` | `google/gemma-4-E4B-it-qat-q4_0-unquantized` (`476025a01dbf`) -> `google/gemma-4-E4B-it` -> `google/gemma-4-E4B` (all `apache-2.0`) | [README.md](https://huggingface.co/google/gemma-4-E4B-it-qat-q4_0-gguf/blob/4b4a2c1d584be7264f87aac328a1bc739ce81b6c/README.md), [Gemma 4 License](https://ai.google.dev/gemma/docs/gemma_4_license) | 2026-12-11 | Official Google QAT GGUF; retain Apache-2.0 text/notices (no legacy Gemma Terms pass-through). | `clear` |
| `google/gemma-4-12B-it-qat-q4_0-gguf` | `29d097773436b69ff9feafd636ab4cf873786537` | `gemma-4-12b-it-qat-q4_0.gguf` | `Q4_0 (QAT)` | `6975879296` | `93567e57a8fe10b23569b9d9ec38cd005deedf71e29477c421a4b83f418a538b` | `apache-2.0` / `Apache-2.0` / `gated: false` | `google/gemma-4-12B-it-qat-q4_0-unquantized` (`b6ed86275a6a`) -> `google/gemma-4-12B-it` -> `google/gemma-4-12B` (all `apache-2.0`) | [README.md](https://huggingface.co/google/gemma-4-12B-it-qat-q4_0-gguf/blob/29d097773436b69ff9feafd636ab4cf873786537/README.md), [Gemma 4 License](https://ai.google.dev/gemma/docs/gemma_4_license) | 2026-12-11 | Official Google QAT GGUF; retain Apache-2.0 text/notices (no legacy Gemma Terms pass-through). | `clear` |

### 4.3 Non-cleared models (`needs-review` and `blocked`)

None of the repositories below are covered by the cleared allowlist.

| Repository ID | Full revision SHA (and GGUF files where applicable) | Card `license` / SPDX / gating | Base-model lineage | Primary source URL | Accessed (UTC) | Obligations and commercial/redistribution constraints | Status |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `Qwen/Qwen3.8-Flash-Next` | `812d96e10a0dd82b69d749e68693698cf6c36daa` | `other` (`qwen-community-1.0`) / `custom` / `gated: false` | None declared | [LICENSE](https://huggingface.co/Qwen/Qwen3.8-Flash-Next/blob/812d96e10a0dd82b69d749e68693698cf6c36daa/LICENSE) | 2026-12-11 | **Qwen Community License 1.0:** Clause 2 requires a separate commercial license from Qwen if the licensee conducts a Model-as-a-Service or **"AI Work Assistant"** business (defined as an independent AI product primarily designed for AI-assisted coding or **office productivity**); Clause 1 requires prominent UI display above 100M MAU or $20M/month revenue. Must **not** be cleared under Qwen3 family assumptions. | `needs-review` |
| `Qwen/Qwen3-Omni-30B-A3B-Instruct` | `26291f793822fb6be9555850f06dfe95f2d7e695` | `other` (free-text `license_name: apache-2.0`) / `custom` (unverified metadata) / `gated: false` | None declared | [README.md](https://huggingface.co/Qwen/Qwen3-Omni-30B-A3B-Instruct/blob/26291f793822fb6be9555850f06dfe95f2d7e695/README.md) | 2026-12-11 | Card declares `license: other` rather than canonical `apache-2.0`; requires manual text inspection before any clearance and must not be matched by any Qwen3 family prefix. | `needs-review` |
| `google/gemma-3-1b-it` | `dcc83ea841ab6100d6b47a070329e1ba4cf78752` | `gemma` / `custom` (Gemma Terms of Use, 2026-04-01) / `gated: manual` | `google/gemma-3-1b-pt` | [gemma-3-1b-it](https://huggingface.co/google/gemma-3-1b-it), [Gemma Terms of Use](https://ai.google.dev/gemma/terms), [Gemma Prohibited Use Policy](https://ai.google.dev/gemma/prohibited_use_policy) | 2026-12-11 | Section 3.1 requires: (1) providing a copy of the Gemma Terms of Use, (2) incorporating Section 3.2 Use Restrictions (Prohibited Use Policy) as an **enforceable provision** in downstream user agreements, (3) prominent modification notices on modified files, and (4) a `Notice` file reading `"Gemma is provided under and subject to the Gemma Terms of Use found at gemma.ai/resources/terms"`. Manually gated on Hugging Face; requires legal/EULA review before redistribution. | `needs-review` |
| `google/gemma-3-4b-it` | `093f9f388b31de276ce2de164bdc2081324b9767` | `gemma` / `custom` (Gemma Terms of Use, 2026-04-01) / `gated: manual` | `google/gemma-3-4b-pt` | [gemma-3-4b-it](https://huggingface.co/google/gemma-3-4b-it), [Gemma Terms of Use](https://ai.google.dev/gemma/terms) | 2026-12-11 | Same Gemma Terms of Use Section 3.1/3.2 obligations and manual Hugging Face gating as `google/gemma-3-1b-it`. | `needs-review` |
| `google/gemma-3-12b-it` | `96b6f1eccf38110c56df3a15bffe176da04bfd80` | `gemma` / `custom` (Gemma Terms of Use, 2026-04-01) / `gated: manual` | `google/gemma-3-12b-pt` | [gemma-3-12b-it](https://huggingface.co/google/gemma-3-12b-it), [Gemma Terms of Use](https://ai.google.dev/gemma/terms) | 2026-12-11 | Same Gemma Terms of Use Section 3.1/3.2 obligations and manual Hugging Face gating as `google/gemma-3-1b-it`. | `needs-review` |
| `google/gemma-3-4b-it-qat-q4_0-gguf` | `15f73f5eee9c28f53afefef5723e29680c2fc78a` (`gemma-3-4b-it-q4_0.gguf`; LFS SHA-256 redacted unauthenticated due to gating) | `gemma` / `custom` (Gemma Terms of Use, 2026-04-01) / `gated: manual` | `google/gemma-3-4b-it` -> `google/gemma-3-4b-pt` | [gemma-3-4b-it-qat-q4_0-gguf](https://huggingface.co/google/gemma-3-4b-it-qat-q4_0-gguf), [Gemma Terms of Use](https://ai.google.dev/gemma/terms) | 2026-12-11 | Same Gemma Terms of Use Section 3.1/3.2 obligations + prominent modification notice for quantized files + manual gating. | `needs-review` |
| `google/gemma-3-12b-it-qat-q4_0-gguf` | `7929e34ac7c459bbfd1f38d7358e6839f204578b` (`gemma-3-12b-it-q4_0.gguf`; LFS SHA-256 redacted unauthenticated due to gating) | `gemma` / `custom` (Gemma Terms of Use, 2026-04-01) / `gated: manual` | `google/gemma-3-12b-it` -> `google/gemma-3-12b-pt` | [gemma-3-12b-it-qat-q4_0-gguf](https://huggingface.co/google/gemma-3-12b-it-qat-q4_0-gguf), [Gemma Terms of Use](https://ai.google.dev/gemma/terms) | 2026-12-11 | Same Gemma Terms of Use Section 3.1/3.2 obligations + prominent modification notice for quantized files + manual gating. | `needs-review` |
| `qingy2024/GRMR-V3-Q4B` | `27358021e5751bd7f3a8a654722338fcf164e9b4` | `apache-2.0` / `Apache-2.0` (card; dataset provenance unverified) / `gated: false` | `unsloth/Qwen3-4B-Base` | [GRMR-V3-Q4B](https://huggingface.co/qingy2024/GRMR-V3-Q4B), [grmr-v4-60k](https://huggingface.co/datasets/qingy2024/grmr-v4-60k) | 2026-12-11 | English-only (`language: en`). Fine-tuned on `qingy2024/grmr-v4-60k` (`0bb6d469fd99`, card `apache-2.0`), whose schema includes a `model` column indicating synthetic LLM outputs without documented teacher-model ToS/distillation clearance. Requires provenance/legal review before product registry inclusion. | `needs-review` |
| `qingy2024/GRMR-V3-Q1.7B` | `42e1313c339b817c5114403d874d4a734691e387` | `apache-2.0` / `Apache-2.0` (card; dataset provenance unverified) / `gated: false` | `unsloth/Qwen3-1.7B-Base` | [GRMR-V3-Q1.7B](https://huggingface.co/qingy2024/GRMR-V3-Q1.7B), [grmr-v4-60k](https://huggingface.co/datasets/qingy2024/grmr-v4-60k) | 2026-12-11 | Same synthetic dataset provenance caveat as `qingy2024/GRMR-V3-Q4B`; requires provenance/legal review before product registry inclusion. | `needs-review` |
| `qingy2024/GRMR-V3-G4B` | `9929d836c3ded807a3be9faa5118d24738bae54f` | Card claims `apache-2.0` — **conflicts with Gemma Terms of Use** (`custom`) / `gated: false` | `unsloth/gemma-3-4b-pt` | [GRMR-V3-G4B](https://huggingface.co/qingy2024/GRMR-V3-G4B), [Gemma Terms of Use](https://ai.google.dev/gemma/terms) | 2026-12-11 | Gemma Terms Section 3.1 forbids conflicting terms on Model Derivatives and mandates Gemma Terms + Prohibited Use Policy pass-through + Notice file. **Blocked** under the claimed Apache-2.0 tag (including community GGUFs mirroring that tag). | `blocked` |
| `qingy2024/GRMR-2B-Instruct` | `f9c9429d04f14eff262a1b80d025195f92d817eb` | Card claims `apache-2.0` — **conflicts with Gemma Terms of Use** (`custom`) / `gated: false` | `unsloth/gemma-2-2b-bnb-4bit` | [GRMR-2B-Instruct](https://huggingface.co/qingy2024/GRMR-2B-Instruct), [Gemma Terms of Use](https://ai.google.dev/gemma/terms) | 2026-12-11 | Same upstream Gemma Terms conflict as `qingy2024/GRMR-V3-G4B`. **Blocked** for redistribution or registry inclusion. | `blocked` |
| `qingy2024/GRMR-V3-L3B` | `b0e9f7814a713258cab309db3908421bd5c0ecad` | Card claims `apache-2.0` — **conflicts with Meta Llama 3.2 Community License** (`custom`) / `gated: false` | `unsloth/Llama-3.2-3B` | [GRMR-V3-L3B](https://huggingface.co/qingy2024/GRMR-V3-L3B) | 2026-12-11 | Upstream Meta Llama 3.2 Community License prohibits relicensing derivatives under plain Apache-2.0 or omitting upstream notices/use restrictions. **Blocked** for redistribution or registry inclusion. | `blocked` |
| `grammarly/coedit-large` | `5637bcdf9d8d4419f97c8cfea36f7d35c79232b6` | `cc-by-nc-4.0` / `CC-BY-NC-4.0` / `gated: false` | None declared | [grammarly/coedit-large](https://huggingface.co/grammarly/coedit-large) | 2026-12-11 | Attribution + **NonCommercial** restriction. **Blocked** for commercial or permissive-licensed distribution. | `blocked` |

> [!NOTE]
> Evaluation datasets mentioned in [Local AI](../../docs/strategy/Local-AI.md) (`CoNLL-2014`, `BEA-2019`, `JFLEG`) are research benchmarks with dataset-specific research/non-commercial or registration terms. Keep them strictly outside distributed product artifacts and verify each corpus license before adding any benchmark script in `#6` or `#7`.

## 5. Grammar engines and optional data

| Item | Version / commit | SPDX / license | Primary source URL | Accessed (UTC) | Obligations | Commercial / redistribution constraints | Status |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Harper (`Automattic/harper`, `harper-core`, `harper-cli`) | `v3.4.0` | `Apache-2.0` | [LICENSE](https://github.com/Automattic/harper/blob/v3.4.0/LICENSE), [harper-core/Cargo.toml](https://github.com/Automattic/harper/blob/v3.4.0/harper-core/Cargo.toml) | 2026-12-11 | Retain Apache-2.0 license text and copyright notices; mark modified files. | Commercial use, static linking, and bundling permitted. Note: English-focused; bundled `harper-core/dictionary.dict` has no separate notice file in the repo root (verify transitive crate licenses via `cargo-deny` when pinned). | `clear` |
| LanguageTool (`languagetool-org/languagetool`, `#7` benchmark build) | `v6.6` (`f13e71a7fe85a122290826fd691d267d64e97c33`) | `LGPL-2.1-or-later` (core source); mixed resource & JAR licenses | [COPYING.txt](https://github.com/languagetool-org/languagetool/blob/v6.6/COPYING.txt), [third-party-licenses README](https://github.com/languagetool-org/languagetool/blob/v6.6/languagetool-standalone/src/main/resources/third-party-licenses/README.txt) | 2026-12-11 | Core source is `LGPL-2.1-or-later` (`JLanguageTool.java` header, `pom.xml`). LGPL-2.1 requires retaining notices, sharing source for modifications to LanguageTool itself, and allowing users to replace/relink the LGPL component (cleanest via separate process/localhost IPC). `pom.xml` warns resources carry separate licenses; `third-party-licenses/README.txt` lists `CC-BY-SA-4.0` (`german-pos-dict`), `LGPL` (`openregex`, `mariadb-java-client`), `EPL-1.0`/`LGPL` (`logback`), `CDDL-1.1`/`GPL-2.0-with-classpath-exception` (`istack-commons-runtime`, JAXB/javax APIs), `Apache-2.0`, `MIT`, `BSD-3-Clause`, and `ICU`. | Version pinned by the `#7` handoff for isolated localhost testing. Commercial use is permitted only if LGPL-2.1, per-language resource licenses, and JVM runtime terms (e.g., Eclipse Temurin `GPL-2.0-with-classpath-exception`, separately audited) are satisfied. **Limitation:** the standalone release zip was not downloaded or unpacked in `#9`; inspect all bundled `org/languagetool/resource/<xx>/hunspell/README*` and JAR notices in the selected zip before any bundling or distribution. | `needs-review` |
| LanguageTool (`languagetool-org/languagetool`, latest release tag) | `v6.8` (`e807fcde6a6506191e1470744d2345da28c26be6`) | `LGPL-2.1-or-later` (core source); identical third-party manifest to `v6.6` | [COPYING.txt](https://github.com/languagetool-org/languagetool/blob/v6.8/COPYING.txt), [third-party-licenses README](https://github.com/languagetool-org/languagetool/blob/v6.8/languagetool-standalone/src/main/resources/third-party-licenses/README.txt) | 2026-12-11 | Identical `COPYING.txt`, `pom.xml` `<licenses>`, and `third-party-licenses/README.txt` (verified via `diff -u` against `v6.6`). | Same LGPL-2.1, resource-module (strip unused non-EN/ES modules to avoid `CC-BY-SA-4.0` German POS data), JVM runtime, and unpacked-archive notice verification requirements as `v6.6`. | `needs-review` |
| LanguageTool optional n-gram data (`ngrams-en`, `ngrams-es`) | `ngrams-en-20150817.zip` (~8.96 GB), `ngrams-es-20150915.zip` (~1.72 GB) | `CC-BY-3.0` (upstream Google Books Ngrams); archive notice unverified | [LT n-gram index](https://languagetool.org/download/ngram-data/), [LT n-gram docs](https://dev.languagetool.org/finding-errors-using-n-gram-data.html), [Google Books Ngrams v3](https://storage.googleapis.com/books/ngrams/books/datasetsv3.html) | 2026-12-11 | Attribution to Google Books Ngram dataset under `CC-BY-3.0` (*Creative Commons Attribution 3.0 Unported*). | LT docs link to retired `datasetsv2.html` (HTTP 404); live Google `datasetsv3.html` states `CC-BY-3.0`. The LT download directory contains no standalone `LICENSE` file—inspect any bundled README/license inside the zip if downloaded. Multi-GB size makes bundling impractical; treat as optional user-initiated download only if `#7` proves value. | `needs-review` |

## 6. Spelling engines and dictionaries (English and Spanish)

| Item | Version / commit | SPDX / license | Primary source URL | Accessed (UTC) | Obligations | Commercial / redistribution constraints | Status |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Hunspell (`hunspell/hunspell`) | `v1.7.6` | `MPL-1.1 OR GPL-2.0-or-later OR LGPL-2.1-or-later` | [license.hunspell](https://github.com/hunspell/hunspell/blob/v1.7.6/license.hunspell) | 2026-12-11 | Elect one license from the disjunctive tri-license: under `MPL-1.1`, file-level copyleft applies (disclose source of any modified Hunspell files + notices); under `LGPL-2.1-or-later`, dynamic linking/relinkability + source offer for Hunspell applies. | Commercial use allowed under `MPL-1.1` or `LGPL-2.1-or-later` with compliance, but copyleft/linking obligations and compatibility with the undecided outbound license require review (or evaluate permissive Rust spellcheckers / native `NSSpellChecker` first). | `needs-review` |
| English Hunspell dictionary (`en_US.aff`, `en_US.dic`) — LibreOffice bundle | LibreOffice `79195b017e6d70151337856c59e7d13d311d6630` (SCOWL `2020.12.07`) | `custom` (composite permissive notices in `README_en_US.txt`) | [LibreOffice README_en_US.txt](https://github.com/LibreOffice/dictionaries/blob/79195b017e6d70151337856c59e7d13d311d6630/en/README_en_US.txt) | 2026-12-11 | **Ship the complete pinned `README_en_US.txt` alongside `en_US.aff` and `en_US.dic`.** The README aggregates multiple distinct notice obligations: Kevin Atkinson / Benjamin Titze VarCon & SCOWL notices, Geoff Kuenning's modified Ispell BSD notice (mark modified versions; no endorsement), **Princeton University's WordNet 1.6 license** (preserve copyright notice, statements, and warranty disclaimer on all copies; no use of Princeton's name in advertising/publicity), **J Ross Beresford's UKACD notice** (prominently display copyright notice and include notice text verbatim where applicable; accent data is derived from UKACD), and Public Domain notices (Moby, 12Dicts, ENABLE). | Commercial use and bundling permitted for the `en_US.aff`/`en_US.dic` pair when accompanied by the complete pinned `README_en_US.txt`. **Do not copy `LibreOffice/dictionaries/en/` wholesale:** the same folder contains `en_GB` (unversioned **LGPL** per `README_en_GB.txt`), `license.txt` (`GPL-2.0-only`), and Lightproof (`MPL-1.1 OR GPL-3.0-or-later OR LGPL-3.0-or-later`). | `clear` |
| SCOWL / ESDB dictionary generator (`en-wl/wordlist`) | `rel-2026.02.25` | `custom` (composite permissive; notices keyed to build options) | [Copyright](https://github.com/en-wl/wordlist/blob/rel-2026.02.25/Copyright) | 2026-12-11 | Include the root Kevin Atkinson notice + mandatory **COCA** attribution notice (required so a separate COCA license is not needed). Additional sections of `Copyright` apply based on generation options: include `=== AU` if using `D` spelling or `AU` region; include `=== UKACD` verbatim if generating size `> 80`; include `== Affix file` (Ispell BSD notice) for any Hunspell/Aspell dictionary using an affix file; include `=== WordNet` if distributing the database/POS-derived outputs rather than a plain generated wordlist. | Commercial use and bundling permitted for freshly generated `en_US` or `en_GB` Hunspell dictionaries when the exact build flags and matching sections of the pinned `Copyright` file are shipped together. | `clear` |
| English (`en_GB`) — LibreOffice bundle | LibreOffice `79195b017e6d70151337856c59e7d13d311d6630` | `LGPL` (version unspecified in `README_en_GB.txt`) | [README_en_GB.txt](https://github.com/LibreOffice/dictionaries/blob/79195b017e6d70151337856c59e7d13d311d6630/en/README_en_GB.txt) | 2026-12-11 | LGPL copyleft obligations; exact LGPL version is ambiguous in the README. | Avoid bundling LibreOffice's `en_GB` when permissive British English dictionaries can be generated directly from `en-wl/wordlist` (`rel-2026.02.25`) above. | `needs-review` |
| Spanish Hunspell dictionary (`es_ANY` / regional `es_*`) — LibreOffice / RLA-ES | `sbosio/rla-es` `v2.9`; LibreOffice `79195b017e6d70151337856c59e7d13d311d6630` | `GPL-3.0-or-later OR LGPL-3.0-or-later OR MPL-1.1` (upstream text says "MPL versión 1.1 o posterior") | [LibreOffice es/LICENSE.md](https://github.com/LibreOffice/dictionaries/blob/79195b017e6d70151337856c59e7d13d311d6630/es/LICENSE.md), [rla-es LICENSE.md](https://github.com/sbosio/rla-es/blob/v2.9/LICENSE.md) | 2026-12-11 | Elect one license from the disjunctive tri-license. Under `MPL-1.1` (file-level copyleft), preserve license/copyright notices and make source available for the `.dic`/`.aff` files (and any modifications to them). **Exclude** the Spanish thesaurus (`th_es_*`), which is separately licensed under `LGPL-2.1-only`. | Commercial use and bundling of unmodified `.dic`/`.aff` data files are generally feasible under `MPL-1.1` without copylefting separate application code, subject to legal review once the project's outbound license is chosen. | `needs-review` |

## 7. Browser native messaging (API and store distribution constraints)

Per issue `#8` and `#9` scope, this section records only API and store-policy constraints affecting distribution.

| Platform / store | API / policy scope | Primary source URL | Accessed (UTC) | Distribution and store-policy constraints | Status |
| --- | --- | --- | --- | --- | --- |
| Chrome / Chrome Web Store (CWS) | Manifest V3 `nativeMessaging` API + CWS Developer Program Policies | [Chrome Native Messaging](https://developer.chrome.com/docs/extensions/develop/concepts/native-messaging), [CWS Program Policies](https://developer.chrome.com/docs/webstore/program-policies/policies) | 2026-12-11 | (1) **Separate native binary distribution:** CWS does not host, bundle, or sign native executables; the desktop app installer must install the native host binary and host manifest separately. (2) **Origin allowlist:** Host manifest must pin `allowed_origins` to explicit `chrome-extension://<id>/` entries. (3) **Disclosure & privacy:** Store listing must upfront-disclose the required companion native binary; CWS Single Purpose and Limited Use / User Data Privacy policies govern all user text transferred over the bridge; no remotely hosted or obfuscated code. (4) **Runtime & enterprise limits:** Host-to-extension messages are capped at 1 MB (64 MiB extension-to-host); enterprise Chrome policies (`NativeMessagingAllowlist`, `NativeMessagingUserLevelHosts`) can restrict or block hosts. | `needs-review` |
| Firefox / Add-ons for Firefox (AMO) | WebExtensions `nativeMessaging` API + Mozilla Add-on Policies | [MDN Native Messaging](https://developer.mozilla.org/en-US/docs/Mozilla/Add-ons/WebExtensions/Native_messaging), [Mozilla Add-on Policies](https://extensionworkshop.com/documentation/publish/add-on-policies/), [AMO Signing & Distribution](https://extensionworkshop.com/documentation/publish/signing-and-distribution-overview/) | 2026-12-11 | (1) **Extension signing vs. native binary:** Firefox requires extensions (`.xpi`) to be signed through AMO (listed or unlisted self-distributed), while **AMO does not review, sign, or host companion native binaries**—the desktop app installer owns native host distribution and manifest registration. (2) **Extension ID allowlist:** Host manifest must pin `allowed_extensions` to the extension's `browser_specific_settings.gecko.id`. (3) **Policy extension to native app:** Mozilla Add-on Policies explicitly state that all privacy, data-collection, and user-consent rules apply equally to **any data sent to the native application**. (4) **Review requirements:** Upfront disclosure that a companion app is required, readable non-obfuscated JS (source submission required if minified/bundled), and reviewer testing notes. | `needs-review` |

## Unresolved items for maintainer and legal review

> [!IMPORTANT]
> Resolve these open items before bundling affected dependencies or publishing a release (none block Wave 2 `#6` benchmarking of the exact cleared allowlist in Sections 4.1–4.2 or Wave 1 `#7` isolated localhost runs).

1. **Undecided outbound project license (`needs legal + maintainer decision`):** The repository is public without a license ([Decision Journal SD12](../../docs/strategy/Decision-Journal.md)). Choosing permissive (`MIT`/`Apache-2.0`), copyleft (`GPL`/`AGPL`), or proprietary licensing determines how `LGPL-2.1-or-later` (LanguageTool), `MPL-1.1` (RLA-ES / Hunspell), and `Apache-2.0` (GPUI / Harper / cleared Qwen3, Qwen3.5, and Gemma 4 weights — notably incompatible with `GPL-2.0-only`) can be combined.
2. **Model allowlist discipline & non-cleared Qwen / Gemma 3 variants (`needs maintainer + legal review`):**
   - Never clear models by family wildcard: `Qwen/Qwen3.8-Flash-Next` (`Qwen Community License 1.0`, "AI Work Assistant" commercial restriction) and `Qwen/Qwen3-Omni-30B-A3B-Instruct` (`license: other`) are explicitly excluded from the cleared allowlist.
   - The five pinned `google/gemma-3` repositories are manually gated and require enforceable Section 3.2 Prohibited Use Policy pass-through plus Notice files on redistribution. **Maintainer decision:** prefer the exact cleared `Apache-2.0` artifacts in Section 4.2 (`Qwen/Qwen3-4B-GGUF`, `Qwen/Qwen3-8B-GGUF`, `ggml-org/Qwen3.5-0.8B-GGUF`, `ggml-org/Qwen3.5-4B-GGUF`, `google/gemma-4-E4B-it-qat-q4_0-gguf`, `google/gemma-4-12B-it-qat-q4_0-gguf`) unless Gemma 3 benchmarks uniquely justify legal review and EULA pass-through UI.
3. **GRMR grammar-model licensing (`blocked` for Gemma/Llama variants; `needs legal review` for Qwen3 variants):**
   - `qingy2024/GRMR-V3-G4B`, `qingy2024/GRMR-2B-Instruct`, and `qingy2024/GRMR-V3-L3B` are **`blocked`** because their `apache-2.0` cards contradict upstream Gemma/Llama base-model terms.
   - `qingy2024/GRMR-V3-Q4B` and `qingy2024/GRMR-V3-Q1.7B` use Apache-2.0 Qwen3 bases, but their fine-tuning dataset (`qingy2024/grmr-v4-60k`) contains synthetic `model`-generated outputs with undocumented teacher-model terms; do not ship in the product registry without provenance/legal sign-off.
4. **LanguageTool `v6.6` / `v6.8` bundling vs. process isolation (`needs legal + architecture review`):** If `#7` recommends LanguageTool for Spanish, confirm (a) `LGPL-2.1-or-later` compliance via isolated localhost process + source offer for any modifications, (b) unpacking and inspecting the selected standalone release zip's internal `org/languagetool/resource/<xx>/hunspell/README*` and JAR notices, (c) stripping unused non-EN/ES modules to avoid `CC-BY-SA-4.0` German POS data, (d) JVM runtime licensing if bundling a JRE, and (e) internal notices inside the optional `ngrams-es` zip before recommending or linking it.
5. **Spanish spelling dictionary and spellchecker engine (`needs legal review`):** `sbosio/rla-es` (`MPL-1.1` option) and `hunspell` (`MPL-1.1` / `LGPL-2.1-or-later`) carry file-level or library-level copyleft obligations. Confirm whether macOS `NSSpellChecker` suffices for MVP or whether bundling unmodified `rla-es` `.dic`/`.aff` under `MPL-1.1` with notice + source link is approved.
6. **macOS distribution channel & Apple SDK agreements (`needs maintainer + legal review`):** Because Apple's App Sandbox restricts cross-app Accessibility (`AXUIElement`) control, the maintainer must choose the distribution strategy (direct Developer ID distribution + Hardened Runtime + notarization under a paid Apple Developer Program membership, with optional stapling for offline ticket verification, vs. redesigning/limiting features for Mac App Store sandbox compliance). Review ADPLA generative-model terms before shipping `FoundationModels` integration (`#5`, `#23`).
7. **Browser store policies (`needs maintainer review before #8 release`):** Verify CWS and AMO privacy disclosures, user-consent flows, and external installer documentation before publishing any browser extension.
8. **Transitive dependency graph not yet audited:** No `Cargo.lock`, `package-lock.json`, or `pom.xml` exists in the repository yet. Transitive crates (e.g., inside `gpui`, `tauri`, `harper-core`, `llama-cpp-2`) must be audited automatically once `#11` initializes the workspace.

## Repeatable verification steps

Re-run these copy-pasteable, fail-fast commands (compatible with `bash` and `zsh`) whenever a dependency, model revision, or runtime is pinned in M01 (`#1`, `#5`–`#8`) or M02 (`#11`, `#20`–`#28`). All commands read public metadata only and download no model weights.

### 1. Re-verify pinned GitHub licenses and manifests (`?ref=`, actual file paths)

Avoid GitHub's `/license` heuristic endpoint (which returns `NOASSERTION` for dual-licensed workspaces such as `tauri-apps/tauri`) and fetch the exact manifest or license file at the pinned tag or commit SHA:

```bash
set -euo pipefail

while IFS='|' read -r repo ref file_path pattern; do
  content="$(gh api "repos/${repo}/contents/${file_path}?ref=${ref}" --jq '.content' | base64 -d)"
  printf '%s' "$content" | grep -qiE "$pattern" || { echo "FAIL: ${repo}@${ref}:${file_path}" >&2; exit 1; }
  echo "OK: ${repo}@${ref}:${file_path}"
done <<'EOF'
zed-industries/gpui|96d5a490dcbda44d216a09ef2865414f26aa94d2|crates/gpui/Cargo.toml|license\s*=\s*"Apache-2\.0"
longbridge/gpui-kit|v0.13.0|crates/component/Cargo.toml|license\s*=\s*"Apache-2\.0"
tauri-apps/tauri|tauri-v2.13.0|Cargo.toml|license\s*=\s*"Apache-2\.0 OR MIT"
tauri-apps/wry|wry-v0.58.2|Cargo.toml|license\s*=\s*"Apache-2\.0 OR MIT"
tauri-apps/tao|tao-v0.38.0|Cargo.toml|license\s*=\s*"Apache-2\.0"
ggml-org/llama.cpp|v1.1.1|LICENSE|MIT License
ggml-org/ggml|v1.2.0|LICENSE|MIT License
utilityai/llama-cpp-rs|0.1.161|llama-cpp-2/Cargo.toml|license\s*=\s*"MIT OR Apache-2\.0"
Automattic/harper|v3.4.0|harper-core/Cargo.toml|license\s*=\s*"Apache-2\.0"
languagetool-org/languagetool|v6.6|COPYING.txt|GNU LESSER GENERAL PUBLIC LICENSE
languagetool-org/languagetool|v6.8|COPYING.txt|GNU LESSER GENERAL PUBLIC LICENSE
hunspell/hunspell|v1.7.6|license.hunspell|MPL 1\.1/GPL 2\.0/LGPL 2\.1
LibreOffice/dictionaries|79195b017e6d70151337856c59e7d13d311d6630|en/README_en_US.txt|WordNet 1\.6
LibreOffice/dictionaries|79195b017e6d70151337856c59e7d13d311d6630|es/LICENSE.md|MPL versión 1\.1
sbosio/rla-es|v2.9|LICENSE.md|MPL versión 1\.1
en-wl/wordlist|rel-2026.02.25|Copyright|Copyright 2000-2026 by Kevin Atkinson
EOF
```

### 2. Re-verify pinned Hugging Face revisions, licenses, gating, and GGUF SHA-256 digests

Always query `/api/models/<repo>/revision/<full-sha>` with `curl -fsSL` and assert exact SHA, `license`, and `gated` values so API errors or metadata changes fail fast instead of printing `null`:

```bash
set -euo pipefail

while IFS='|' read -r repo sha expected_license expected_gated; do
  curl -fsSL "https://huggingface.co/api/models/${repo}/revision/${sha}" | python3 -c '
import json, sys
repo, exp_sha, exp_lic, exp_gated = sys.argv[1:5]
m = json.load(sys.stdin)
actual_sha = m.get("sha")
actual_lic = (m.get("cardData") or {}).get("license")
actual_gated = str(m.get("gated")).lower()
assert actual_sha == exp_sha, f"{repo}: sha {actual_sha!r} != {exp_sha!r}"
assert actual_lic == exp_lic, f"{repo}: license {actual_lic!r} != {exp_lic!r}"
assert actual_gated == exp_gated, f"{repo}: gated {actual_gated!r} != {exp_gated!r}"
print(f"OK: {repo}@{actual_sha[:12]} license={actual_lic} gated={actual_gated}")
' "$repo" "$sha" "$expected_license" "$expected_gated"
done <<'EOF'
Qwen/Qwen3-1.7B|70d244cc86ccca08cf5af4e1e306ecf908b1ad5e|apache-2.0|false
Qwen/Qwen3-4B|1cfa9a7208912126459214e8b04321603b3df60c|apache-2.0|false
Qwen/Qwen3-8B|b968826d9c46dd6066d109eabc6255188de91218|apache-2.0|false
Qwen/Qwen3-4B-GGUF|bc640142c66e1fdd12af0bd68f40445458f3869b|apache-2.0|false
Qwen/Qwen3-8B-GGUF|7c41481f57cb95916b40956ab2f0b139b296d974|apache-2.0|false
Qwen/Qwen3.5-0.8B|2fc06364715b967f1860aea9cf38778875588b17|apache-2.0|false
Qwen/Qwen3.5-2B|15852e8c16360a2fea060d615a32b45270f8a8fc|apache-2.0|false
Qwen/Qwen3.5-4B|851bf6e806efd8d0a36b00ddf55e13ccb7b8cd0a|apache-2.0|false
Qwen/Qwen3.5-9B|c202236235762e1c871ad0ccb60c8ee5ba337b9a|apache-2.0|false
ggml-org/Qwen3.5-0.8B-GGUF|1c0b5292de5ccd62235595d1557c0d70d46c3d9d|apache-2.0|false
ggml-org/Qwen3.5-4B-GGUF|8d43d974efc48399cb58957ad49c8b26bf5a109c|apache-2.0|false
google/gemma-4-E2B-it|4adf15748de9e1a0097b6274cee9c15836c41c37|apache-2.0|false
google/gemma-4-E4B-it|4ecc2ba63bcac23ba4a767fc87025b1450f84c9c|apache-2.0|false
google/gemma-4-12B-it|43c9d014b231474fa7212dbb48a762566c2b255d|apache-2.0|false
google/gemma-4-E4B-it-qat-q4_0-gguf|4b4a2c1d584be7264f87aac328a1bc739ce81b6c|apache-2.0|false
google/gemma-4-12B-it-qat-q4_0-gguf|29d097773436b69ff9feafd636ab4cf873786537|apache-2.0|false
EOF
```

To verify exact `#6` GGUF filenames, byte sizes, and LFS SHA-256 hashes at each pinned revision without downloading weights:

```bash
set -euo pipefail

while IFS='|' read -r repo sha filename expected_bytes expected_sha256; do
  curl -fsSL "https://huggingface.co/api/models/${repo}/tree/${sha}" | python3 -c '
import json, sys
repo, fname, exp_bytes, exp_hash = sys.argv[1:5]
entry = next((e for e in json.load(sys.stdin) if e.get("path") == fname), None)
assert entry is not None, f"{repo}/{fname}: missing"
actual_size = str(entry.get("size"))
assert actual_size == exp_bytes, f"{repo}/{fname}: size {actual_size!r} != {exp_bytes!r}"
actual_hash = (entry.get("lfs") or {}).get("oid")
assert actual_hash == exp_hash, f"{repo}/{fname}: sha256 {actual_hash!r} != {exp_hash!r}"
print(f"OK: {repo}/{fname} bytes={actual_size} sha256={actual_hash}")
' "$repo" "$filename" "$expected_bytes" "$expected_sha256"
done <<'EOF'
Qwen/Qwen3-4B-GGUF|bc640142c66e1fdd12af0bd68f40445458f3869b|Qwen3-4B-Q4_K_M.gguf|2497280256|7485fe6f11af29433bc51cab58009521f205840f5b4ae3a32fa7f92e8534fdf5
Qwen/Qwen3-8B-GGUF|7c41481f57cb95916b40956ab2f0b139b296d974|Qwen3-8B-Q4_K_M.gguf|5027783488|d98cdcbd03e17ce47681435b5150e34c1417f50b5c0019dd560e4882c5745785
ggml-org/Qwen3.5-0.8B-GGUF|1c0b5292de5ccd62235595d1557c0d70d46c3d9d|Qwen3.5-0.8B-Q8_0.gguf|833590240|49738991d8d1441056f9048043a518bf61ff8c83bb51eed9b621358f7797da30
ggml-org/Qwen3.5-4B-GGUF|8d43d974efc48399cb58957ad49c8b26bf5a109c|Qwen3.5-4B-Q4_K_M.gguf|3032091584|217002fa8008ef4fc6d548353a3aebef055a96e6ff8e0e2c0953ef8254a89c14
google/gemma-4-E4B-it-qat-q4_0-gguf|4b4a2c1d584be7264f87aac328a1bc739ce81b6c|gemma-4-E4B_q4_0-it.gguf|5154941280|676c35070db6dbe52f93e9c864ee0fba4eddea94b9c875d9cb10daff453fbaee
google/gemma-4-12B-it-qat-q4_0-gguf|29d097773436b69ff9feafd636ab4cf873786537|gemma-4-12b-it-qat-q4_0.gguf|6975879296|93567e57a8fe10b23569b9d9ec38cd005deedf71e29477c421a4b83f418a538b
EOF
```

For any newly proposed derivative or third-party GGUF quantization, **always trace `base_model` recursively** back to the root base weights and verify both license compatibility and `gated: false` before adding it to the allowlist.

### 3. Re-verify vendor terms and store policies (manual check at release)

Re-read the canonical vendor URLs before signing/notarizing or submitting extensions:

- Apple: [Apple Legal SLAs](https://www.apple.com/legal/sla/), [Xcode SLA PDF](https://www.apple.com/legal/sla/docs/xcode.pdf), [ADPLA](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/), [Protecting user data with App Sandbox](https://developer.apple.com/documentation/security/protecting-user-data-with-app-sandbox), [Notarizing macOS software before distribution](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)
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
- **No archive extraction performed:** Consistent with `#9` rules (no downloads), binary archives such as LanguageTool `v6.6`/`v6.8` standalone zips and `ngrams-*.zip` were not downloaded or unpacked; internal notice files inside those archives must be inspected when downloaded or before any bundling.
- **Allowlist scope (`#6` GGUF artifacts):** Section 4.2 clears only the six exact GGUF filenames, byte sizes, and SHA-256 digests pinned by `#6` (`research/r06-gguf-models/models.tsv`); any other quantization, revision, repository, or auxiliary file (`mmproj`/`mtp`) requires separate verification before download or registry inclusion.
- **Gated model cards:** Unauthenticated raw README fetches for the five pinned `google/gemma-3` repos return an access-restricted response and redact LFS SHA-256 hashes; license metadata was verified via the public Hugging Face model API (`cardData.license: gemma`, `gated: manual`) and the public [Gemma Terms of Use](https://ai.google.dev/gemma/terms).
- **Point-in-time snapshot:** Upstream licenses, Apple agreements, and browser store policies can change; re-verification is required whenever versions are pinned or before release.

## Next actions

1. **Cross-reference `#6` (Wave 2):** `#6` may cite the exact pinned GGUF rows in Section 4.2 (`Qwen/Qwen3-4B-GGUF`, `Qwen/Qwen3-8B-GGUF`, `ggml-org/Qwen3.5-0.8B-GGUF`, `ggml-org/Qwen3.5-4B-GGUF`, `google/gemma-4-E4B-it-qat-q4_0-gguf`, `google/gemma-4-12B-it-qat-q4_0-gguf`). Audit any additional repo, revision, or filename before adding it; exclude `blocked` `qingy2024/GRMR-V3-G4B`, `GRMR-2B-Instruct`, `GRMR-V3-L3B`, and `grammarly/coedit-large`.
2. **Inform `#7` and `#10`:** Factor LanguageTool `v6.6`/`v6.8`'s `LGPL-2.1-or-later` + mixed-resource + JVM footprint, RLA-ES's `MPL-1.1` option, and Apple App Sandbox consequences for cross-app `AXUIElement` into ADR-level architecture and distribution decisions.
3. **Maintainer decision (SD12 and distribution channel):** Select the repository's outbound license, commercial policy, and macOS distribution channel, then obtain legal review on any `needs-review` component kept after `#10` ADRs.
4. **Automate in `#11` / `#14`:** Configure `cargo-deny` with an approved SPDX allowlist and pin exact model/dictionary repository IDs, revision SHAs, filenames, SHA-256 hashes, and license metadata in the Model Manager registry (`#20`).
