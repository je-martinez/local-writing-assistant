# R07: Multilingual grammar engines

- Date: 2026-12-10
- Issue: [#7](https://github.com/je-martinez/local-writing-assistant/issues/7); base commit `93f316a`
- Environment: Apple M2 Max (`Mac14,5`, 12 CPU cores, 32 GiB RAM), macOS 27.2.1 (`arm64`), Python 3.13.5, Oracle GraalVM Java 21.0.6+8.1 (`java version "21.0.6" 2025-01-21 LTS`), `harper-cli 3.4.0`, LanguageTool 6.6 standalone (`2025-03-27 20:50:25 +0100`)

This note records local-only measurements of Harper for English (`en-US`) and LanguageTool standalone for English (`en-US`) and Spanish (`es`), plus redistribution constraints and untested local Spanish alternatives. All inputs are synthetic and public-safe.

## Method

1. **Pinned local installs outside the repository.** [`research/r07-grammar-engines/install.sh`](../../research/r07-grammar-engines/install.sh) installs both tools into `$HOME/.cache/local-writing-assistant/r07`:
   - **Harper 3.4.0:** `harper-cli` sets `publish = false` in its upstream manifest, so it is built from the tagged Git source with `cargo install harper-cli --git https://github.com/Automattic/harper --tag v3.4.0 --version 3.4.0 --locked --root "$HOME/.cache/local-writing-assistant/r07/harper"`.
   - **LanguageTool 6.6 standalone:** downloaded from `https://languagetool.org/download/LanguageTool-6.6.zip`. Computed SHA-256: `53600506b399bb5ffe1e4c8dec794fd378212f14aaf38ccef9b6f89314d11631` (trust-on-first-use: computed locally on 2026-12-10 to pin the archive against later changes; no upstream hash was found on `https://languagetool.org/download/`). LanguageTool n-gram data (~8 GB) was skipped.
2. **Synthetic corpus.** [`research/r07-grammar-engines/corpus/en-US.jsonl`](../../research/r07-grammar-engines/corpus/en-US.jsonl) and [`research/r07-grammar-engines/corpus/es.jsonl`](../../research/r07-grammar-engines/corpus/es.jsonl) each contain 16 synthetic sentences: 8 correct sentences (for false-positive measurement) and 8 sentences with single labeled errors across four categories (2 spelling, 2 agreement, 2 punctuation, 2 common confusions).
3. **Isolated local execution.** [`research/r07-grammar-engines/benchmark.py`](../../research/r07-grammar-engines/benchmark.py) uses only the Python 3 standard library. It runs `harper-cli` under macOS `sandbox-exec` with `(deny network*)`, isolated from user/file dictionaries, and runs LanguageTool's `org.languagetool.server.HTTPServer` bound to `127.0.0.1` on an ephemeral port under `sandbox-exec` restricted to loopback only, verifies `premium: false`, and terminates the server immediately after each language suite.
4. **Metrics and repetition.** Each run records false positives on correct sentences, seeded detection overlap and exact top-suggestion repair, cold start (first check including process/server startup), warm per-sentence and per-document medians over 5 rounds, peak RSS (`maximum resident set size` via `/usr/bin/time -l` for Harper and `os.wait4` `ru_maxrss` for LanguageTool), on-disk footprint, and reported language coverage. The full benchmark was executed twice (`run-1.json` and `run-2.json`) to measure run-to-run variation.

### Reproduction commands

```sh
sh research/r07-grammar-engines/install.sh
python3 research/r07-grammar-engines/benchmark.py --output research/r07-grammar-engines/results/run-1.json
python3 research/r07-grammar-engines/benchmark.py --output research/r07-grammar-engines/results/run-2.json
```

## Results

Raw outputs are stored in [`run-1.json`](../../research/r07-grammar-engines/results/run-1.json) and [`run-2.json`](../../research/r07-grammar-engines/results/run-2.json). Quality results were identical across both runs.

### Summary table (Run 1 / Run 2)

| Metric | Harper 3.4.0 (`en-US`) | LanguageTool 6.6 (`en-US`) | LanguageTool 6.6 (`es`) |
| --- | --- | --- | --- |
| False positives (flagged correct) | 0 / 8 (0 alerts) | 0 / 8 (0 alerts) | 0 / 8 (0 alerts) |
| Seeded error overlap | 4 / 8 | 6 / 8 | 7 / 8 |
| Seeded exact repair | 4 / 8 | 6 / 8 | 7 / 8 |
| Cold first check (ms) | 293.6 / 326.1 (+11.1%) | 3102.5 / 3011.2 (-2.9%) | 2018.5 / 2066.0 (+2.4%) |
| Warm per-sentence median (ms) | 11.15 / 10.85 (-2.7%) | 10.00 / 10.88 (+8.7%) | 6.91 / 6.69 (-3.1%) |
| Warm per-document median (ms) | 39.67 / 38.64 (-2.6%) | 40.53 / 47.51 (+17.2%) | 39.30 / 35.32 (-10.1%) |
| Peak RSS (MiB) | 194.3 / 194.7 (+0.4 MiB) | 705.8 / 800.9 (+95.1 MiB) | 575.2 / 614.9 (+39.7 MiB) |
| On-disk footprint (MiB) | 59.1 (single binary) | 386.3 unpacked (240.3 zip) | Shared with LT install |
| Language coverage | 5 English dialects (`en-AU`, `en-CA`, `en-GB`, `en-NZ`, `en-US`) | 60 language/region codes via `/v2/languages` | Includes `es`, `es-AR`, `es-ES` |

### Detection breakdown by category

| Category (2 seeded each) | Harper (`en-US`) | LanguageTool (`en-US`) | LanguageTool (`es`) |
| --- | --- | --- | --- |
| Spelling | 2 / 2 overlap, 2 / 2 repair | 2 / 2 overlap, 2 / 2 repair | 2 / 2 overlap, 2 / 2 repair |
| Agreement | 0 / 2 | 2 / 2 overlap, 2 / 2 repair | 2 / 2 overlap, 2 / 2 repair |
| Punctuation | 1 / 2 (space before comma caught; `??` missed) | 1 / 2 (space before comma caught; `??` missed) | 1 / 2 (space before comma caught; `??` missed) |
| Common confusions | 1 / 2 (`would of` caught; `There going` missed) | 1 / 2 (`would of` caught; `There going` missed) | 2 / 2 (`a ver`/`haber` both caught) |

### Key observations

- **False positives:** Neither engine flagged any of the 8 correct synthetic sentences in English or Spanish.
- **Detection coverage:** LanguageTool outperformed Harper on English subject-verb agreement (2/2 vs 0/2) and achieved 7/8 on Spanish (missing only `??`). Both engines missed `There going` (`en-15`); Harper does not use LanguageTool's n-gram data, and whether LanguageTool's optional n-gram rules would catch `en-15` is an untested hypothesis.
- **Latency and variation:** Harper cold-started ~10x faster than LanguageTool (`~300 ms` vs `~3000 ms` for `en-US` and `~2040 ms` for `es`). Warm per-sentence CLI latency for Harper (`~11 ms`, amortized across batched files in a single process invocation) was similar to LanguageTool's warm loopback HTTP latency (`~10 ms` `en-US`, `~6.8 ms` `es`); embedded `harper-core` in Rust would eliminate CLI process startup overhead. Run-to-run variation was small for Harper (`<= 3%` warm, `11.1%` cold) and larger for LanguageTool (`8.7%–17.2%` warm, `39.7–95.1 MiB` peak RSS) due to JVM JIT compilation and garbage collection.
- **Footprint:** Harper's standalone binary is 59.1 MiB on disk and ~194.5 MiB peak RSS. LanguageTool's unpacked distribution is 386.3 MiB (excluding a Java 17+ JRE, whose bundled footprint was not measured here and depends on the JRE distribution and `jlink` pruning) and 575–801 MiB peak RSS per JVM instance.

## Untested local Spanish alternatives

`hunspell` and `aspell` were not installed on the test machine, so the following local Spanish options are listed as untested:

- **Hunspell + Spanish dictionaries (e.g., LibreOffice / RLA-ES):** Lightweight C++ spellchecker covering Spanish spelling only (no grammar, agreement, or confusion rules). Suitable as a low-footprint spelling layer, not a full grammar engine.
- **macOS `NSSpellChecker` (AppKit):** Built into macOS with zero added bundle size for offline Spanish spellchecking (Spanish grammar check coverage is unverified in this run), but strictly Apple-platform-specific and not portable to Windows or Linux.
- **Local quantized LLM (evaluated in #6):** Can handle Spanish grammar, agreement, and contextual confusions locally, but at higher latency and memory cost than rule-based engines; best evaluated as a higher-tier rewrite/grammar pass rather than keystroke-rate linting.

## Redistribution constraints

The licenses below were verified from primary sources (note: formal license clearance is tracked separately in #9):

| Engine / Component | License | Primary source | Redistribution impact |
| --- | --- | --- | --- |
| Harper (`harper-core` 3.4.0, `harper-cli` 3.4.0) | Apache-2.0 | [Automattic/harper `LICENSE`](https://github.com/Automattic/harper/blob/v3.4.0/LICENSE), [`harper-core/Cargo.toml`](https://github.com/Automattic/harper/blob/v3.4.0/harper-core/Cargo.toml) | Permissive; can be statically linked into a Rust binary with NOTICE/license attribution. English-only. |
| LanguageTool 6.6 standalone | `LGPL-2.1-or-later` (core); mixed third-party jars and data (Apache-2.0, BSD, MIT, CDDL/GPLv2+CE, CC-BY-SA-4.0, GPL-2.0 for some language dicts; `org.softcatala:spanish-pos-dict:1.4` is LGPL-2.1) | `COPYING.txt` and `third-party-licenses/README.txt` in `LanguageTool-6.6.zip` | Copyleft obligations for `LGPL-2.1-or-later` (dynamic linking or separate process boundary plus source offer/relinking terms); bundling a Java 17+ runtime adds unmeasured installer size (not measured in this run) and JRE license compliance (e.g., OpenJDK GPLv2+CE). |
| Hunspell (untested) | Tri-license: MPL-1.1 / GPL-2.0 / LGPL-2.1 | [hunspell `license.hunspell` (`v1.7.6`)](https://github.com/hunspell/hunspell/blob/v1.7.6/license.hunspell) | Permissive-compatible under MPL-1.1 or LGPL-2.1 at a library boundary; Spanish dictionary packs (e.g., RLA-ES / LibreOffice) carry their own copyleft/tri-license terms that must be checked per pack. |
| macOS `NSSpellChecker` (untested) | Proprietary Apple OS framework | Apple AppKit SDK | No redistribution needed on macOS (system library), but unavailable on other platforms. |

## Limitations

- **Small synthetic corpus:** 16 sentences per language (8 correct, 8 seeded) cannot estimate real-world false-positive rates on technical prose, code-mixed English/Spanish text, or domain jargon.
- **No LanguageTool n-gram data:** Skipping the ~8 GB n-gram dataset omits LanguageTool's statistical confusion-pair rules (untested hypothesis: those rules might catch cases like `There`/`They're` in `en-15`).
- **CLI vs embedded library for Harper:** Measuring `harper-cli` includes CLI startup and JSON serialization overhead; linking `harper-core` directly in Rust (#11) will have lower per-check latency and potentially different memory behavior.
- **Single hardware and OS:** Measurements ran only on Apple Silicon macOS (M2 Max, 32 GiB RAM) with Oracle GraalVM JDK 21; JVM RSS and cold-start times vary across JRE distributions, heap flags (`-Xmx`), and lower-RAM machines.
- **Spanish alternatives untested:** Hunspell and `NSSpellChecker` were not benchmarked in this run.

## Next actions

1. Feed these license findings into [#9](https://github.com/je-martinez/local-writing-assistant/issues/9) to decide whether bundling LanguageTool (`LGPL-2.1-or-later` + JRE) is acceptable or whether LanguageTool should be an optional user-installed local backend.
2. Combine R07 results with [#6](https://github.com/je-martinez/local-writing-assistant/issues/6) (local GGUF models) in the [#10](https://github.com/je-martinez/local-writing-assistant/issues/10) architecture ADR to evaluate a hybrid strategy: embedded `harper-core` (Apache-2.0, fast, low footprint) for fast English linting, plus either an optional local LanguageTool sidecar or Hunspell + local LLM pass for Spanish.
3. Once the Rust workspace (#11) exists, benchmark `harper-core` embedded in-process against an expanded synthetic EN/ES corpus (including code-mixed sentences and technical terms).
