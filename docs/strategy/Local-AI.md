# Local AI and model management

## Hybrid inference

Use local dictionaries/native spelling and Harper (English candidate) for fast deterministic corrections; investigate Spanish grammar alternatives such as local LanguageTool and specialized ONNX models. Use LLMs for contextual corrections, rewriting, tone, clarity, translation and explanation. Do not invoke an LLM for every keystroke.

## Provider contract

Common Rust interface: id, availability, capabilities, generate/stream, cancel and benchmark. Requests include task, language, text revision and protected spans. Responses contain validated edits or preview text, typed errors and provider metadata. Rule engines may implement a separate suggestion interface if appropriate.

Apple Foundation Models is an approved optional provider design: Swift sidecar using local SystemLanguageModel, runtime availability checks (compatible macOS/hardware, enabled and ready model, supported locale), structured output, cancellation and typed errors. No Private Cloud Compute or automatic cloud fallback. Apple owns model installation/versioning; no pretend download/delete controls. Start with JSON stdin/stdout IPC; FFI only if evidence warrants. Verify SDK/API behavior on target OS (#5, #23).

GGUF via llama.cpp / llama-cpp-2 is the principal downloadable candidate; Metal on macOS, portable CPU/GPU backends where supported. ONNX/Candle/MLX and Ollama optional candidates; do not require external runtimes without a decision. Models to evaluate: Qwen3 4B, Qwen3.5 small/medium variants, Gemma 3 1B/4B/12B and grammar-specialized GRMR candidates. Exact artifact availability, licenses, quantization and compatibility must be verified. No unmeasured quality ranking.

## Model Manager

Curated versioned registry: artifact identity/URL, SHA-256, format, quantization, license, tasks/languages, RAM/disk estimates, runtime and measured quality/latency. Resumable downloads with temporary files, atomic install, integrity checks, cancellation and disk checks. Hardware detection without persistent identifiers. System-managed Apple model shown separately. Users choose Auto or a provider per task; Performance/Balanced/Maximum Quality modes. Router filters by availability, language, task, memory and offline policy, then ranks by measured results and user preferences. Local-only fallback; explain unavailable models. Manage residency, idle eviction, concurrency and stale task cancellation.

## Evaluation

Pinned synthetic/licensed English and Spanish fixtures; consider CoNLL-2014, BEA-2019 and JFLEG subject to terms. Measure valid edits, false positives, semantic/format preservation, technical terms, latency, memory and battery. Rebenchmark after model/runtime/OS changes. Goals (not measurements): <30 ms short rule check, <2 s short contextual edit, <5 s paragraph rewrite on suitable hardware. Benchmark isolated from concurrent builds/inference.

## Privacy

No external requests during writing; no private text in logs, CI, benchmarks or third-party tools. Separate explicitly authorized downloads/update checks from inference; offline mode disables network paths. Never store writing history by default. #20–#36, #46–#49.
