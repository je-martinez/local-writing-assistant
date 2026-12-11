# R06: Downloadable GGUF models

- Date: 2026-12-11 (UTC) / 2026-12-10 (local). Benchmark window 05:28–05:36 UTC.
- Issue: [#6](https://github.com/je-martinez/local-writing-assistant/issues/6); base commit `93f316a`
- Environment: Apple M2 Max (12 CPU cores, 32 GB unified memory), macOS 27.2.1 (`26B131`), Python 3.13.5. llama.cpp `1.1.1-dev (build 12977, commit 1579b0254)`, which is the build release `v1.1.1` points to.
- Status: measured. This is evidence for [#10](https://github.com/je-martinez/local-writing-assistant/issues/10), which makes the decision.

This note records local measurements of six GGUF models from the Qwen3, Qwen3.5 and Gemma 4 families. The license audit clears these six exact artifacts, each a repository, revision, file and SHA-256 tuple, not the families as a whole. They are listed in the [cleared GGUF artifact allowlist](https://github.com/je-martinez/local-writing-assistant/blob/4bb358935b98230e2cdf36463440995760b162d2/vault/07-Research-Results/R09-Licenses.md#L94-L105) in `vault/07-Research-Results/R09-Licenses.md` at PR [#121](https://github.com/je-martinez/local-writing-assistant/pull/121) head `4bb3589` (issue [#9](https://github.com/je-martinez/local-writing-assistant/issues/9)). Any other repository, revision or file is outside that allowlist, including similarly named Qwen repositories such as `Qwen/Qwen3.8-Flash-Next` and `Qwen/Qwen3-Omni-30B-A3B-Instruct`, which #121 lists as not cleared. All inputs are synthetic.

## Runtime

Release `v1.1.1` of llama.cpp (MIT) has no binaries of its own. Its tag commit is `1579b02545274244eb159d204218d8dfab37baf0`, and its `nightly-tag.txt` asset names build `b12977`, which has the same commit. [`install.sh`](../../research/r06-gguf-models/install.sh) downloads `llama-b12977-bin-macos-arm64.tar.gz` from that GitHub release. It checks SHA-256 `3eca6041c3a4e1a42c56136c34b88c55f5dc52028b8947f3e688548de1d7b1c9`, which matches the digest GitHub records for the asset. On every run, including a repeat install, it re-checks the archive, recreates the runtime from it and confirms the build and commit, and it re-checks every cached model against its SHA-256. Tools and models live in `~/.cache/local-writing-assistant/r06`, outside the repository.

## Models

All six files are ungated and Apache-2.0, and each tuple below matches a `clear` row of the [#121 allowlist](https://github.com/je-martinez/local-writing-assistant/blob/4bb358935b98230e2cdf36463440995760b162d2/vault/07-Research-Results/R09-Licenses.md#L94-L105). Each was downloaded anonymously at a pinned revision and its SHA-256 was checked. [`models.tsv`](../../research/r06-gguf-models/models.tsv) holds the full revisions and hashes. #121 was still under independent review during the run, so these statuses are as of that open PR.

| Model | Tier | Repository @ revision | File | Size (GB) | Quantization | License |
| --- | --- | --- | --- | --- | --- | --- |
| Qwen3 4B | small | `Qwen/Qwen3-4B-GGUF` @ `bc640142c66e` | `Qwen3-4B-Q4_K_M.gguf` | 2.50 | Q4_K_M | Apache-2.0 |
| Qwen3 8B | medium | `Qwen/Qwen3-8B-GGUF` @ `7c41481f57cb` | `Qwen3-8B-Q4_K_M.gguf` | 5.03 | Q4_K_M | Apache-2.0 |
| Qwen3.5 0.8B | small | `ggml-org/Qwen3.5-0.8B-GGUF` @ `1c0b5292de5c` | `Qwen3.5-0.8B-Q8_0.gguf` | 0.83 | Q8_0 | Apache-2.0 |
| Qwen3.5 4B | medium | `ggml-org/Qwen3.5-4B-GGUF` @ `8d43d974efc4` | `Qwen3.5-4B-Q4_K_M.gguf` | 3.03 | Q4_K_M | Apache-2.0 |
| Gemma 4 E4B | small | `google/gemma-4-E4B-it-qat-q4_0-gguf` @ `4b4a2c1d584b` | `gemma-4-E4B_q4_0-it.gguf` | 5.15 | Q4_0 (QAT) | Apache-2.0 |
| Gemma 4 12B | medium | `google/gemma-4-12B-it-qat-q4_0-gguf` @ `29d097773436` | `gemma-4-12b-it-qat-q4_0.gguf` | 6.98 | Q4_0 (QAT) | Apache-2.0 |

The total download is 23.5 GB, under the 40 GB budget. Reasons for each choice:

- **Qwen3 4B and 8B, Q4_K_M:** [Local AI](../../docs/strategy/Local-AI.md) names Qwen3 4B. Qwen publishes both GGUF files. Q4_K_M is the smallest quantization Qwen publishes for these sizes, and using it for both keeps the size comparison clean.
- **Qwen3.5 0.8B Q8_0 and 4B Q4_K_M:** Qwen publishes no Qwen3.5 GGUF. ggml-org, the llama.cpp maintainers, publish 0.8B, 4B and 35B-A3B. The only 35B-A3B file is Q8_0 at 36.9 GB, which fits neither 32 GB of memory nor the budget, so 4B is the medium tier. The 0.8B file is under 1 GB at Q8_0, so a lower quantization would save little and cost quality. A Hugging Face search found no Qwen or ggml-org GGUF for the 2B and 9B sizes, and third-party quantizations were not considered.
- **Gemma 4 E4B and 12B, QAT Q4_0:** Google publishes quantization-aware-trained Q4_0 GGUFs, so these are the publisher's own 4-bit files. E4B is the small tier because its effective size matches the 4B tier of the other families. 12B fits in 32 GB with room for context. The vision projector (`mmproj`) files were not downloaded, because the benchmark is text only.

Gemma 3 (`needs-review`, gated) and the GRMR grammar models (`needs-review` or `blocked`) in #121 were excluded. This run therefore has no grammar-specialized candidate.

## Method

1. **Synthetic set.** [`eval/cases.jsonl`](../../research/r06-gguf-models/eval/cases.jsonl) has 20 English and 20 Spanish single sentences. Each language has 10 sentences with one or two seeded errors, 6 correct sentences that must stay unchanged and 4 wordy sentences to rewrite. Every case has one or more reference outputs. The seeded errors cover agreement, homophones, verb forms, accents, spelling and articles. The correct sentences include a name and time, inline code, library names and RAE-correct `solo` without an accent.
2. **Two tasks, one prompt each.** Corrections and correct sentences use the same proofreading system prompt, which says to return error-free text unchanged. Rewrites use a prompt that asks for a shorter, clearer text in the same language. Both prompts are in [`benchmark.py`](../../research/r06-gguf-models/benchmark.py).
3. **Isolated local execution.** Models run one at a time. For each model, `llama-bench` runs first (512 prompt tokens, 128 generated tokens, 5 repetitions, all layers on Metal). Then `llama-server` starts on `127.0.0.1` with these settings:
   - `--offline` and a 4096-token context with one slot;
   - reasoning off and prompt caching off, so every request processes its full prompt;
   - a `sandbox-exec` profile that denies all network access except loopback, the same profile [R07](https://github.com/je-martinez/local-writing-assistant/pull/122) uses;
   - started under `/usr/bin/time -l`.

   After one warm-up request, each case goes through the streaming chat endpoint with greedy decoding (temperature 0, seed 42, at most 256 tokens). Prompts were 73–93 tokens and outputs 8–31 tokens.
4. **Metrics.** The harness records these:
   - **Quality**, after whitespace and surrounding-quote normalization. For corrections it counts exact matches with a reference and misses, meaning output identical to the input. For correct sentences it counts false changes. A rewrite passes when it keeps the required terms, is shorter than the input and stays in the input language, which a stopword count checks.
   - **Latency.** The client measures time to first token (TTFT) and total time. The server reports prompt and generation tokens per second.
   - **Memory.** The server's maximum resident set size and peak memory footprint, from `/usr/bin/time -l`.
   - **Load time**, from server launch until `/health` returns 200.
5. **Repetition.** The full benchmark ran twice in a host slot the coordinator granted ([Benchmark scheduling](../12-DevOps/Worktrees-and-Handoffs.md#benchmark-scheduling)). No builds or inference ran on the host during the slot. Raw results are in [`run-1.json`](../../research/r06-gguf-models/results/run-1.json) and [`run-2.json`](../../research/r06-gguf-models/results/run-2.json). Per-run rows and the run-to-run difference are in [`summary.csv`](../../research/r06-gguf-models/results/summary.csv).

### Reproduction commands

```sh
cd research/r06-gguf-models
./install.sh
python3 test_benchmark.py
python3 benchmark.py run --out results/run-1.json
python3 benchmark.py run --out results/run-2.json
python3 benchmark.py summary results/run-1.json results/run-2.json --csv results/summary.csv
```

## Results

### Quality (identical in both runs)

Greedy decoding produced the same output for every case in both runs (0 of 240 outputs changed).

| Model | EN corrections exact | ES corrections exact | Missed (output = input) | False changes on correct input | Rewrites passing |
| --- | --- | --- | --- | --- | --- |
| Qwen3 4B | 6/10 | 2/10 | 10/20 | 0/12 | 8/8 |
| Qwen3 8B | 10/10 | 7/10 | 3/20 | 0/12 | 8/8 |
| Qwen3.5 0.8B | 5/10 | 2/10 | 13/20 | 0/12 | 8/8 |
| Qwen3.5 4B | 10/10 | 8/10 | 2/20 | 0/12 | 8/8 |
| Gemma 4 E4B | 9/10 | 10/10 | 0/20 | 1/12 | 7/8 |
| Gemma 4 12B | 10/10 | 10/10 | 0/20 | 0/12 | 8/8 |

### Latency, throughput and memory (mean of the two runs)

TTFT and total time are per-case medians and p95 over the 40 cases. Prompt and generation rates are the server's per-case medians. `pp512` and `tg128` are `llama-bench` averages.

| Model | TTFT median (ms) | TTFT p95 (ms) | Total median (ms) | Total p95 (ms) | Prompt t/s (server) | Generation t/s (server) | `pp512` t/s | `tg128` t/s | Max RSS (GB) | Peak footprint (GB) | Load (s) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Qwen3 4B | 153.2 | 174.9 | 328.2 | 477.5 | 535.5 | 72.0 | 873.7 | 67.0 | 3.36 | 0.79 | 0.78 |
| Qwen3 8B | 287.7 | 328.4 | 561.0 | 820.8 | 283.6 | 44.1 | 437.6 | 34.5 | 5.88 | 0.83 | 1.04 |
| Qwen3.5 0.8B | 45.2 | 53.8 | 112.2 | 152.1 | 1829.5 | 175.3 | 5241.3 | 180.9 | 1.51 | 0.67 | 0.52 |
| Qwen3.5 4B | 218.2 | 271.1 | 406.7 | 550.8 | 370.8 | 64.2 | 859.8 | 53.0 | 4.32 | 1.23 | 0.91 |
| Gemma 4 E4B | 119.5 | 152.4 | 289.7 | 422.4 | 661.5 | 65.6 | 1557.3 | 62.7 | 5.49 | 0.28 | 1.17 |
| Gemma 4 12B | 527.9 | 674.5 | 863.2 | 1193.2 | 158.7 | 34.6 | 291.3 | 26.5 | 8.12 | 1.29 | 1.42 |

### Run-to-run variation

- Per-model medians of TTFT, total time and server tokens per second differed by 0–8% between the runs. p95 values differed by up to 16%.
- `llama-bench` rates differed by 0–7%, except for the first model of each run. For Qwen3 4B, `pp512` was 946 then 801 t/s (17%) and `tg128` 70.5 then 63.5 t/s (11%).
- Maximum RSS differed by at most 4%. Load times of 0.5–1.6 s differed by up to 66%, which is under 0.6 s in absolute terms.

### Observations

- **Under-correction is the main failure.** Qwen3 4B and Qwen3.5 0.8B returned the input unchanged for 10 and 13 of the 20 seeded-error sentences. The Qwen3 8B and Qwen3.5 4B misses were all Spanish: `Hubieron` and `Haber si` in both, plus `Las problemas` in Qwen3 8B. The prompt tells the model to return error-free text unchanged, and this prompt may push models toward that. Prompt variants were not tested.
- **Gemma 4 had no misses.** Gemma 4 12B matched every reference with no false changes. Gemma 4 E4B had three cases scored as failures:
  - In `en-c09` it fixed both misspellings and added a comma.
  - In `en-u04` it capitalized the library name `serde`, which counts as a false change.
  - In `es-r02` it wrote `reembolsar` where the lexical keep-term check expects `reembolso`. The rewrite itself was shorter, in Spanish and kept the meaning.
- **False changes were rare.** No model changed a correct sentence except the one Gemma 4 E4B case. That includes inline code, `pull request` in Spanish and `solo` without an accent.
- **Latency.** Every model's p95 total time on these short sentences was at most 1.23 s in either run (Gemma 4 12B, run 2). These are warm model requests against a ready server. They are under the 2 s that [Local AI](../../docs/strategy/Local-AI.md) sets for a short contextual edit on this machine, but the complete edit latency in the product path also includes capture, routing, validation and replacement, which were not measured. Paragraph rewrites, where the goal is under 5 s, were not measured.
- **Memory.** Maximum RSS ranged from 1.5 GB (Qwen3.5 0.8B) to 8.1 GB (Gemma 4 12B). It includes the memory-mapped weights, which `llama-bench` had already paged in. Peak footprint excludes file-backed weights and stayed between 0.3 and 1.3 GB.
- **Gemma 4 E4B speed.** Its `pp512` rate (1557 t/s) was higher than either 4B Qwen model (860–874 t/s), although its file is larger. Its total time was the lowest after Qwen3.5 0.8B.

## Recommendation (evidence, not a decision)

Issue #10 makes the decision. On this synthetic set and this machine, the evidence points this way:

- **Highest accuracy:** Gemma 4 12B, the only model with every correction exact in both languages and no false changes. It had a median total of 0.86 s and 8.1 GB maximum RSS.
- **Quality for latency and memory:** Gemma 4 E4B, with 19/20 exact (its one non-exact correction also fixed both errors), 1/12 false changes and a 0.29 s median total, at 5.5 GB maximum RSS.
- **Qwen alternatives:** Qwen3.5 4B (18/20 exact, 0.41 s, 4.3 GB) and Qwen3 8B (17/20, 0.56 s, 5.9 GB). Both missed common Spanish errors.
- **Not suited as correctors with this prompt:** Qwen3 4B and Qwen3.5 0.8B, which returned the input unchanged for 10/20 and 13/20 of the seeded-error sentences.

These rankings should be re-checked with a larger set and prompt variants, and on 8–16 GB machines, before they feed the Model Manager registry defaults.

## Limitations

- **Small synthetic set.** There are 40 single-sentence cases, so each correction case moves a score by 10 percentage points. The author wrote the references, and no native speaker has reviewed them. The set has no paragraphs, code-mixed text or real-world error distributions.
- **Strict and lexical scoring.** Exact match counts any extra edit as a failure, such as the added comma in `en-c09`. The rewrite check is weak: it checks keep-terms, length and language by stopword count. It does not judge fluency or meaning.
- **One prompt per task, with reasoning off.** Prompt sensitivity, few-shot prompts and Qwen's thinking mode were not tested. Thinking may change quality at a large latency cost.
- **Memory.** Maximum RSS counts resident memory-mapped weights, and peak footprint leaves them out. Neither isolates Metal-wired memory. The KV cache is sized for a 4096-token context and one slot.
- **Warm loads.** `llama-bench` ran just before each server, so the model file was in the page cache. Cold loads from disk were not measured.
- **One host and two runs.** The runs used only an M2 Max with 32 GB, with no 8–16 GB machines and no energy or battery measurement. Desktop applications stayed open during the slot: a browser, editors, idle agent sessions and an idle Java service from another project. No builds or inference ran. The first model of each run showed the largest `llama-bench` variation.
- **Coverage.** There is no grammar-specialized model, no Gemma 3, no Qwen3.5 2B or 9B, and no comparison with prompt caching on. The product would likely cache the system prompt, which would lower TTFT.

## Next actions

1. Use these results with [R07](https://github.com/je-martinez/local-writing-assistant/pull/122) (rule engines) in #10 to decide the hybrid strategy and the default local models.
2. Grow the evaluation set:
   - more cases per error category, paragraph rewrites and code-mixed text;
   - native-speaker review of the Spanish references;
   - test prompt variants and thinking on versus off.
3. Re-run on 8 GB and 16 GB Apple silicon machines, and measure energy.
4. If a Qwen3.5 2B or 9B GGUF from Qwen or ggml-org appears, add it after the #121 allowlist covers its exact tuple. Otherwise ask for approval to use a third-party file with recorded provenance.
5. If a grammar-specialized candidate is still wanted, resolve the `needs-review` items in #121 (GRMR-V3-Q4B, Gemma 3) first.
6. After #11, measure in-process inference through `llama-cpp-2` and compare it with these server numbers.
