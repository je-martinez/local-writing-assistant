# R06 GGUF model benchmark

Benchmark for [#6](https://github.com/je-martinez/local-writing-assistant/issues/6). It measures the pinned GGUF models in [models.tsv](models.tsv) with a pinned llama.cpp build on the synthetic English and Spanish set in [eval/cases.jsonl](eval/cases.jsonl). The evidence summary is in [R06 GGUF models](../../vault/07-Research-Results/R06-GGUF-Models.md).

## Requirements

- macOS on Apple silicon, with Python 3 (standard library only), `curl`, `shasum` and `sandbox-exec`.
- About 24 GB of free disk in `~/.cache/local-writing-assistant/r06`, outside the repository. `install.sh` puts llama.cpp in `tools/` and the models in `models/` there.
- No Hugging Face account: all models are ungated and downloaded anonymously.

## Reproduce

```sh
cd research/r06-gguf-models
./install.sh                    # llama.cpp b12977 (release v1.1.1) and the six models, SHA-256 checked on every run
python3 test_benchmark.py       # scoring, manifest and install-cache self-checks, no model needed
python3 benchmark.py run --models qwen3.5-0.8b --cases 4 --out /tmp/smoke.json   # smoke test
python3 benchmark.py run --out results/run-1.json
python3 benchmark.py run --out results/run-2.json
python3 benchmark.py summary results/run-1.json results/run-2.json --csv results/summary.csv
```

Run the full benchmark only in a slot the coordinator grants, with no concurrent builds or inference on the host ([Benchmark scheduling](../../vault/12-DevOps/Worktrees-and-Handoffs.md#benchmark-scheduling)).

## What it measures

For each model, `benchmark.py run` does the following, one model at a time:

1. `llama-bench` with 512 prompt tokens and 128 generated tokens, 5 repetitions, all layers on Metal.
2. `llama-server` on `127.0.0.1` with a 4096-token context, one slot, reasoning off and prompt caching off, started under `/usr/bin/time -l`. One warm-up request, then every case in the set through the streaming chat endpoint with greedy decoding (temperature 0, seed 42, at most 256 tokens).
3. Quality per case against the references. Correction cases count exact matches after whitespace and quote normalization, misses (output equal to the input) and similarity. Correct sentences count false changes. Rewrites pass when they keep the required terms, get shorter and stay in the input language.
4. Latency per case: time to first token and total time measured by the client, and prompt and generation tokens per second reported by the server.
5. Memory: the server's maximum resident set size and peak memory footprint from `/usr/bin/time -l`, and the time from launch to a healthy server.

`benchmark.py summary` prints a Markdown table of both runs and the relative difference of each numeric metric between them, and counts outputs that changed between runs.

## Privacy

- The evaluation set is synthetic. The results files hold only that synthetic text and the model outputs for it.
- The server binds to `127.0.0.1` with `--offline`, under a `sandbox-exec` profile that denies every network operation except loopback. `llama-bench` runs under the same profile.
- Server logs go to a temporary directory that is deleted after each model. At the default verbosity they do not contain prompt text.
