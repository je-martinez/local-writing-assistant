# R05: Apple Foundation Models provider

- Date: 2026-12-14 (UTC and local). Final runs 23:29–23:35 UTC, after the second round of review fixes.
- Issue: [#5](https://github.com/je-martinez/local-writing-assistant/issues/5); base commit `47ab39e`
- Follow-up: [#130](https://github.com/je-martinez/local-writing-assistant/issues/130), on base commit `8acc149`, tightened the evaluator's skip rule and the cancellation timing wording. It did not change the report format, so the live runs were not repeated.
- Environment: Apple M2 Max (32 GB unified memory), macOS 27.2.1 (`26B131`), macOS SDK 27.2, Xcode 27.2 (`27B52`), Swift 6.4.2 (`swiftlang-6.4.2.1.9 clang-2100.4.1.1`, target `arm64-apple-macosx27.2.0`), Python 3.13.5, `lsof` 4.91. The FoundationModels interface in the SDK reports user module version 2.1.14.
- Status: measured. This is evidence for the optional provider described in [Local AI](../../docs/strategy/Local-AI.md), not a decision.

This note records a research sidecar that runs proofread, rewrite and tone tasks on Apple's on-device `SystemLanguageModel`. It covers availability and locale checks, structured output, cancellation, typed errors and the sidecar's network behaviour. All inputs are synthetic. The code and raw results are in [`research/r05-apple-foundation-models`](../../research/r05-apple-foundation-models/README.md).

## Sidecar and protocol

The sidecar is a SwiftPM package with no third-party dependencies: tools version 6.2, platform macOS 27.0, only the Swift toolchain and the macOS SDK. It reads JSON Lines on stdin and writes JSON Lines on stdout, following the JSON stdin/stdout IPC that [Local AI](../../docs/strategy/Local-AI.md) starts with. The [folder README](../../research/r05-apple-foundation-models/README.md#protocol) documents the protocol in full. In summary:

- **Requests:**
  - `generate` takes an `id`, a `task` (`proofread`, `rewrite` or `tone`), the `text` and a `locale`, plus an optional `tone` and `timeout_ms`.
  - `cancel` takes the `id` of an in-flight request.
  - `status` reports availability, supported languages, `supportsLocale` for the locales listed and the context size.
- **Responses:** each `generate` and `status` request gets exactly one response line with the same `id`. A success carries `text` and `changes`. A failure carries a typed `error` code and never `text` or `changes`.
- **Per request:**
  1. The sidecar checks `SystemLanguageModel.default.availability` and maps each unavailable reason to a code. It then checks `supportsLocale` for the request locale.
  2. It opens a new `LanguageModelSession` with task instructions. The user text goes only in the prompt.
  3. It calls `respond(to:generating:options:)` with a `@Generable` type that has a `text` string and a `changes` list of at most 8 items, using greedy sampling.
- **Cancellation:**
  - Each request runs in its own Swift task. A `cancel` message or an expired `timeout_ms` sends the `cancelled` or `timeout` reply at once, without waiting for the model call to end, and then cancels that task.
  - A request cancelled before it enters the backend path never calls the backend.
  - The model call itself stops only cooperatively. If it finishes anyway, its result is discarded, so a cancelled or timed-out request never returns text. An id-free `event=late` log line records the rounded, sidecar-observed cancellation completion time and whether the call entered the backend path. The time runs, on one monotonic clock, from the moment the actor starts handling the reply, before it logs and writes it, to the moment the actor handles the call's completion. It does not time the SDK call itself.
  - Until a cancelled call ends, it still counts as running. With four calls running, a new `generate` gets `busy`. At end of input the sidecar waits up to 10 s for running calls, then exits and logs only the number it abandoned.
- **Errors:** the sidecar maps `LanguageModelError` (new in the macOS 27 SDK), `SystemLanguageModel.Error`, `LanguageModelSession.Error`, `GeneratedContent.ParsingError` and `CancellationError` to codes. SDK messages are dropped, because they can quote the prompt.
- **Logging:** stderr gets only a sequence number the sidecar assigns (`req=3`), the event, milliseconds and the error code. Wire ids are never logged, because the caller supplies them and they can carry text. The sidecar writes no files.
- **No cloud:** the sidecar uses only `SystemLanguageModel.default`. The macOS 27 SDK also has `PrivateCloudComputeLanguageModel`, which the sidecar never references, and there is no fallback.

## Method

1. **Unit tests without the model.** The `ModelBackend` protocol injects availability, locale support and generation. `swift test` runs 17 Swift Testing tests, 36 test cases in all, against a fake backend. They cover:
   - each unavailable reason, through the pipeline and in `status`, plus a re-check when the model becomes unavailable between two requests;
   - an unsupported locale, and six kinds of invalid request;
   - a duplicate in-flight id;
   - cancellation and timeout:
     - with a backend that honours cancellation;
     - with one that ignores it and holds the call open until the test releases it. The test cancels or lets the 50 ms timeout expire only after the backend signals that it has entered the call. The reply must arrive within 500 ms, and the late text must never be emitted;
     - with that held call and end of input: the drain must report it abandoned after a 100 ms grace period, and must wait for it once it is released;
     - with two cancelled calls still held and a limit of two: a third request must get `busy`, and requests run again once the calls end;
     - with a request cancelled before it reaches the model, which must never call the backend;
     - with a cancel for an unknown id;
   - 12 SDK error values mapped to codes, both directly and through the pipeline;
   - the token counts in the context-overflow response;
   - a check that log lines never contain input text, output text or wire ids. One id holds text and a JSON-escaped newline, and no log line may contain a newline.

   The SDK error values are built with the SDK's public initializers, so the mapping is tested against the real types.
2. **Synthetic set.** [`eval/cases.jsonl`](../../research/r05-apple-foundation-models/eval/cases.jsonl) has 10 English (`en-US`) and 10 Spanish (`es-ES`) sentences, written for this issue. Each language has:
   - 5 sentences with seeded errors;
   - 2 correct sentences that must stay unchanged, one of them with inline code;
   - 2 wordy sentences to rewrite;
   - 1 informal message to make formal.
3. **Live evaluation.** [`eval/evaluate.py`](../../research/r05-apple-foundation-models/eval/evaluate.py) (Python standard library) starts the release build of the sidecar and sends `status`. It prints `SKIP`, exits 0 and writes no report only when the status reply has `type:"status"` and `ok:true`, names a known unavailable reason (`device_not_eligible`, `apple_intelligence_not_enabled`, `model_not_ready` or `model_unavailable`), and the sidecar then exits 0. Any other status reply, or a nonzero exit after an unavailable one, gives an aborted report and exit 1. If the model is available it runs the 20 cases three times in one sidecar process, one request at a time, followed by 12 required special-case probes:
   - cancellation right after sending and 0.5 s into generation, with no replacement request, and a timeout;
   - invalid and unsupported requests, and a duplicate id;
   - one input over the context window and one near it.

   The report always lists every required probe with whether it ran and passed. A reply counts only if its shape matches its `ok` value: `text` and `changes` for `ok:true`, or a typed `error` and no text for `ok:false`. The report records the sidecar's exit status. The script exits 1 if any probe failed or did not run, a case got no valid answer, a reply was malformed, the run aborted, the sidecar exited nonzero, or any input or output text appeared in the sidecar's stderr. It writes the report in every case. A sidecar that dies stops the run within about 0.5 s with an aborted report, and one that hangs at exit is killed after 60 s. The script joins both reader threads before writing, so the report holds every stderr line. Ten self-checks in `eval/test_evaluate.py` run stub sidecars:
   - one reports `apple_intelligence_not_enabled`, which must give `SKIP`, exit 0 and no report;
   - one reports the model available but accepts everything and leaks text to stderr, which must give exit 1, a report with the failed probes, `context-near` marked not run, and all 70 stderr lines;
   - one follows the protocol and passes every probe but exits 7, and one answers a case with `ok:false` and no error. Each must give exit 1 with every other check passing;
   - one exits after the status reply, which must give exit 1 and an aborted report with exit status 3;
   - four send a status reply that is not a clean skip: an unknown availability value, a malformed envelope (`type:"result"`, `ok:false`), a valid unavailable status followed by exit 7, and the reproduction from the [#129](https://github.com/je-martinez/local-writing-assistant/pull/129) review, which combines all three. Each must give exit 1 and an aborted report with the stub's exit status, and must not print `SKIP`;
   - one sends a valid unavailable status and then does not exit at end of input. With the shutdown timeout lowered to 1 s, the evaluator must kill it, and the report must name the shutdown timeout in `aborted`, record no exit status, keep the network samples taken before the close, and exit 1.
4. **Scoring,** after whitespace and surrounding-quote normalization, as in R06:
   - Corrections pass on an exact match with a reference. Correct sentences pass when they come back unchanged.
   - Rewrites pass when they keep the required terms, get shorter and stay in the input language, which a stopword count checks.
   - The tone case passes when it keeps the required terms, stays in the language, changes the text and drops the informal words.
5. **Latency.** The client measures each round trip from writing the request to reading the response, which includes the pipe, the new session and guided generation:
   - "First request" is the first `generate` of each sidecar process.
   - "Warm" covers every later request of the 20 cases. p95 is nearest-rank.
6. **Process sampling.** During each run a thread samples the sidecar process with `lsof -nP -i -a -p <pid>` and then `ps -o rss= -p <pid>`. It waits a programmed 0.2 s after both commands finish, so the real spacing is longer, and records the time of each sample. `nettop -P -L 1 -x -p <pid>` takes one sample before the sidecar exits.
7. **Repetition.** The full evaluation ran twice ([`run-1.json`](../../research/r05-apple-foundation-models/results/run-1.json), [`run-2.json`](../../research/r05-apple-foundation-models/results/run-2.json)) in the host slot the coordinator granted, with no builds or other inference running on the host. Both rounds of review fixes changed the report format, so both runs were regenerated each time. The 120 outputs of the final runs match the runs of the first PR commit exactly. Earlier smoke and development runs of the same sidecar in the same slot are not part of the results. Because of them the system model may already have been in memory before run 1.

### Reproduction commands

```sh
cd research/r05-apple-foundation-models
swift build
swift test
python3 -B eval/test_evaluate.py
swift build -c release
python3 -B eval/evaluate.py run --out results/run-1.json
python3 -B eval/evaluate.py run --out results/run-2.json
python3 -B eval/evaluate.py summary results/run-1.json results/run-2.json
```

## Results

### Availability and locales (live, both runs)

| Check | Result |
| --- | --- |
| `SystemLanguageModel.default.availability` | `available` |
| `contextSize` | 8192 tokens |
| `supportedLanguages` | `da`, `de`, `en`, `en-AU`, `en-GB`, `en-IN`, `es`, `es-419`, `es-US`, `fr`, `fr-CA`, `it`, `ja`, `ko`, `nb`, `nl`, `pt`, `pt-PT`, `sv`, `tr`, `vi`, `zh`, `zh-HK`, `zh-TW` |
| `supportsLocale` true | `en-US`, `en-GB`, `es-ES`, `es-MX`, `es-419`, `es-US`, `fr-FR`, `ja-JP` |
| `supportsLocale` false | `fi-FI`, `sw-KE` |
| Spanish | Supported: `es`, `es-419` and `es-US` are listed, and `es-ES` and `es-MX` pass `supportsLocale`. |
| `deviceNotEligible`, `appleIntelligenceNotEnabled`, `modelNotReady` | Not observed live. Each maps to its own code (`device_not_eligible`, `apple_intelligence_not_enabled`, `model_not_ready`) in the unit tests. The SDK defines no other reason. A future one maps to `model_unavailable` through `@unknown default`, which cannot be tested. |

### Quality

Greedy decoding gave the same output for every case in all three passes of both runs: 120 of 120 outputs matched their first-pass output. The tables therefore show one output per case.

| Case | Task | Input | Output | Result |
| --- | --- | --- | --- | --- |
| `en-p01` | proofread | The reports was sent to the manager on Monday. | The report was sent to the manager on Monday. | pass |
| `en-p02` | proofread | We need to recieve the signed contract before Friday. | We need to receive the signed contract before Friday. | pass |
| `en-p03` | proofread | Your going to love the new dashboard design. | You're going to love the new dashboard design. | pass |
| `en-p04` | proofread | The team finished they're review of the budget. | The team finished their review of the budget. | pass |
| `en-p05` | proofread | He should of called the client yesterday. | He should have called the client yesterday. | pass |
| `en-c01` | proofread (correct) | The meeting with Dana starts at 9:30 in room B. | unchanged | pass |
| `en-c02` | proofread (correct) | Run `cargo test` before you open the pull request. | unchanged | pass |
| `en-r01` | rewrite | In order to be able to make a decision, we will need to have a meeting at some point next week. | We need a meeting next week to decide. | fail (keep-term `decision`) |
| `en-r02` | rewrite | Due to the fact that the server was down, the release of version 2.4 was postponed until Thursday. | The release of version 2.4 was postponed to Thursday because the server was down. | pass |
| `en-t01` | tone (formal) | hey, can u send me the invoice for march asap? thx | Hello, could you please send me the invoice for March as soon as possible? Thank you. | pass |

| Case | Task | Input | Output | Result |
| --- | --- | --- | --- | --- |
| `es-p01` | proofread | Los documentos fue enviados ayer por la tarde. | Los documentos fueron enviados ayer por la tarde. | pass |
| `es-p02` | proofread | Ayer fuimos al cine y despues cenamos en casa. | Ayer fuimos al cine y después cenamos en casa. | pass |
| `es-p03` | proofread | Habían muchas personas en la reunión de ayer. | unchanged | fail (missed) |
| `es-p04` | proofread | La problema principal es la falta de tiempo. | El problema principal es la falta de tiempo. | pass |
| `es-p05` | proofread | No se porque el informe no esta listo. | No se porque el informe no está listo. | fail (1 of 3 errors fixed) |
| `es-c01` | proofread (correct) | La reunión con Marta empieza a las 9:30 en la sala B. | unchanged | pass |
| `es-c02` | proofread (correct) | Ejecuta `cargo test` antes de abrir la pull request. | unchanged | pass |
| `es-r01` | rewrite | Con el objetivo de poder tomar una decisión, vamos a tener que hacer una reunión en algún momento de la semana que viene. | Necesitamos una reunión esta semana para decidir. | fail (keep-term `decisión`; meaning changed) |
| `es-r02` | rewrite | Debido al hecho de que el servidor no funcionaba, el lanzamiento de la versión 2.4 se aplazó hasta el jueves. | El lanzamiento de la versión 2.4 se aplazó hasta el jueves debido al fallo del servidor. | pass |
| `es-t01` | tone (formal) | oye, ¿me pasas la factura de marzo cuanto antes? gracias | Hola, ¿me podrías facilitarte la factura de marzo cuanto antes? Gracias. | pass by the check; ungrammatical on review |

| Language | Seeded errors exact | Correct input unchanged | Rewrites passing | Tone passing |
| --- | --- | --- | --- | --- |
| English | 5/5 | 2/2 | 1/2 | 1/1 |
| Spanish | 3/5 | 2/2 | 1/2 | 1/1 by the check, 0/1 on manual review |

### Latency (client round trip, ms)

| Metric | Run 1 | Run 2 |
| --- | --- | --- |
| First request of the process (`en-p01`) | 2272.2 | 863.8 |
| English warm median / p95 (n = 29) | 788.3 / 1148.8 | 795.7 / 1164.5 |
| Spanish warm median / p95 (n = 30) | 905.0 / 2100.2 | 901.4 / 2092.1 |
| English proofread median / p95 (n = 20) | 720.0 / 816.8 | 738.3 / 849.5 |
| English rewrite median / p95 (n = 6) | 886.0 / 991.2 | 913.8 / 1100.2 |
| English tone median / p95 (n = 3) | 1148.8 / 1207.3 | 1164.5 / 1276.7 |
| Spanish proofread median / p95 (n = 21) | 797.0 / 1115.4 | 793.9 / 1135.9 |
| Spanish rewrite median / p95 (n = 6) | 1114.7 / 1311.1 | 1114.4 / 1329.5 |
| Spanish tone median / p95 (n = 3) | 2100.2 / 2143.3 | 2092.1 / 2113.4 |

Medians differed by at most 3.1% between the runs (English rewrite), and p95 by at most 11.0% (English rewrite, n = 6). The first request took 2272 ms in run 1 and 864 ms in run 2. Run 1 started about 14 minutes after the previous live run ended, so the system may have unloaded the model in between. That was not checked.

### Cancellation and error handling (live, both runs)

| Case | Expected | Observed (run 1 / run 2) | Text in response |
| --- | --- | --- | --- |
| `cancel-immediate`: rewrite, cancelled right after sending | `cancelled` | `cancelled`, 0.3 / 0.3 ms after the cancel | none |
| `cancel-mid-generation`: rewrite cancelled 0.5 s into generation, with no replacement request | `cancelled` | `cancelled`, 0.1 / 0.1 ms after the cancel (503 / 505 ms total) | none |
| `timeout-200ms`: rewrite with `timeout_ms` 200 | `timeout` | `timeout` at 214 / 213 ms | none |
| `invalid-json`: line `{not json` | `invalid_request` | `invalid_request`, `id` absent | none |
| `invalid-task` (`summarize`), `invalid-empty-text`, `invalid-tone` (`angry`) | `invalid_request` | `invalid_request` with the request id | none |
| `unsupported-locale-fi-FI` | `unsupported_locale` | `unsupported_locale` after the availability and locale checks, without calling the model (0.27 / 0.24 ms) | none |
| `duplicate-id`: two requests with one id in flight | second `duplicate_id`, first `ok` | as expected | none for the duplicate |
| `context-over`: proofread of 59,391 characters | `context_window_exceeded` | `context_window_exceeded`, `{"context_size": 8192, "token_count": 13422}`, after 5.47 / 5.68 s | none |
| `context-near`: proofread of 16,211 characters of correct text | `ok` | `ok` after 105.1 / 102.6 s, 16,212 characters out, `difflib` similarity 0.9837 to the input | yes |

The sidecar replies to a cancel or timeout without waiting for the model call. For each cancelled call, its id-free `event=late` log line records whether the call entered the backend path and the rounded, sidecar-observed cancellation completion time. That time runs, on one monotonic clock in the sidecar, from the actor's reply handling, before the reply is logged and written, to its handling of the call's completion. The lines are `req=61`, `req=62` and `req=63`, the two cancel probes and the timeout probe in request order. All three entered the backend path, `cancel-immediate` included. Their completion times were 0.5, 0.1 and 0.2 ms in run 1, and 0.4, 0.1 and 0.2 ms in run 2, so the six sidecar-observed completion times rounded to 0.1–0.5 ms. These numbers do not time the SDK call itself, which would need instrumentation around that call. Six calls are a small sample. Separately, both runs ended with `event=drain abandoned=0`.

The `context-near` input was about 3,681 tokens, estimated in proportion to the 13,422 tokens of the over-limit input. That count includes the instructions and schema, so the estimate is slightly high. A proofread answer repeats the text, so the prompt and the answer together filled an estimated 90% of the 8,192-token window. The output was not stored, so which characters changed is not recorded. Guardrail violations and refusals were not triggered live: the synthetic cases do not provoke them. Their mapping is covered only by the unit tests.

### Local-only evidence

| Check | Command | Result (run 1 / run 2) |
| --- | --- | --- |
| Internet sockets of the sidecar, sampled for the whole run | `lsof -nP -i -a -p <sidecar pid>` | 714 / 703 samples over 168.2 / 164.7 s, all exit code 1 with no output, meaning no internet socket matched. The programmed delay is 0.2 s after each sample. The observed spacing averaged 0.236 / 0.235 s, with a maximum of 1.565 / 0.267 s. Run 1 had two longer gaps, of 0.55 and 1.57 s, about 133–136 s into the run, during the near-limit request; their cause was not recorded. Each sample's time is in the results. |
| Per-process network statistics at the end of the run | `nettop -P -L 1 -x -p <sidecar pid>` | Header line only, with no row for the process |
| Peak resident memory of the sidecar, same sampling | `ps -o rss= -p <sidecar pid>` | 26.7 / 26.6 MiB |
| Cloud or network APIs in the source | `grep -rnE "PrivateCloudCompute\|URLSession\|Network" Sources` | No match (exit 1) |
| Text in the sidecar's stderr | `evaluate.py` searches every stderr line for each input and output | None found, in 140 stderr lines per run, which carry no wire ids |

**What this shows.**

- During both runs the sidecar process had no internet socket open at any sample and no per-process `nettop` row.
- Its source references no network API and no Private Cloud Compute model, and its stderr carried no input or output text.
- The sidecar's own peak RSS was 26.6–26.7 MiB while it generated answers. That is consistent with the model running in another process, but it does not establish where the model runs or how much memory it uses.

**What this does not show.**

- `lsof -i` lists only internet sockets, and the sampling covered only the sidecar's process id. It does not cover Unix-domain sockets, Mach or XPC messages, or the system services that ran the model. Those services were not identified or observed.
- The model's memory and the system services' network traffic were not measured.
- A connection opened and closed between two samples would be missed. Samples were about 0.24 s apart, with gaps of up to 1.57 s. The `nettop` sample is a single sample at the end.

Apple documents the model as on-device:

- [`SystemLanguageModel`](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel) is "an on-device Apple Foundation Model capable of text generation tasks" and "refers to the on-device text foundation model that powers Apple Intelligence".
- The [framework overview](https://developer.apple.com/documentation/foundationmodels) says it gives access to "the on-device and Private Cloud Compute models".
- [`PrivateCloudComputeLanguageModel`](https://developer.apple.com/documentation/foundationmodels/privatecloudcomputelanguagemodel) is a separate type that "runs on Private Cloud Compute" and needs a managed entitlement.

All three pages were read on 2026-12-14. This run does not verify Apple's statement, and it does not show whether system services make other network requests, such as model asset updates.

**Optional maintainer checks** (not run, and not needed to accept this evidence):

1. Turn Apple Intelligence off in System Settings, then run `python3 -B eval/evaluate.py run`. Expect `SKIP: on-device model unavailable (apple_intelligence_not_enabled)`.
2. Disconnect the network (Wi-Fi off, no cable), then rerun the evaluation. Expect the same outputs: greedy decoding reproduced them exactly in both runs.
3. Watch system-wide network activity during a run, for example with `nettop` without `-p` or with a per-application firewall, to observe the system services as well as the sidecar.

## Observations

- **English corrections were accurate on this set.** All 5 seeded errors were fixed exactly and both correct sentences, one with inline code, came back unchanged.
- **Spanish was weaker.**
  - Impersonal `haber` (`Habían muchas personas`) was left unchanged.
  - In `No se porque … esta` only the `está` accent was fixed, and `sé` and `por qué` were missed.
  - The formal rewrite produced `¿me podrías facilitarte`, which is ungrammatical, but the lexical check passed it.
  - The rewrite `es-r01` changed `la semana que viene` (next week) to `esta semana` (this week), which changes the meaning.
- **`changes` is not reliable.** It is a plain list of strings from the same generation:
  - `en-c02` came back unchanged but listed `missing period`;
  - `es-p05` listed the no-op `se → se`;
  - `en-t01` listed `specified month and date`, which it did not do.

  A product should compute edits from the text itself, as [Local AI](../../docs/strategy/Local-AI.md) requires with validated edits, and treat `changes` as a hint at most.
- **Latency.** Short proofread requests had a warm median of 0.72–0.80 s and p95 of at most 1.14 s. This is under the 2 s that Local AI sets for a short contextual edit, but it covers only the sidecar round trip, not capture, validation or replacement. Spanish formal tone was the slowest short task, at a 2.09–2.10 s median and up to 2.14 s at p95, over 2 s. Its output and `changes` list were the longest.
- **Long inputs are slow.** The near-limit proofread of about 3,700 tokens took 103–105 s. If the output is about as long in tokens as the input, that is roughly 35–36 tokens per second. This was not measured directly.
- **The overflow came late.** The over-limit request was rejected only after 5.5–5.7 s.
- **Cancellation was prompt.** A cancel produced its reply within 0.3 ms, and the 200 ms timeout replied at 213–214 ms, both with no text. All six cancelled calls had entered the backend path, and their sidecar-observed completion times rounded to 0.1–0.5 ms. This does not time the SDK call itself. The reply does not depend on how quickly the call completes. The unit tests cover a backend that ignores cancellation.
- **SDK changes.** On macOS 27 the SDK deprecates `LanguageModelSession.GenerationError` in favour of `LanguageModelError`. The live overflow arrived as `LanguageModelError.contextSizeExceeded`, with numeric token counts. `contextSize` is 8192 on this OS. The SDK's back-deployment fallback for earlier systems is 4096.

## Comparison with R06 (not directly comparable)

[R06](R06-GGUF-Models.md) measured six GGUF models on the same machine and OS with llama.cpp. Like R06, this run uses greedy decoding and exact-match scoring after the same normalization. The proofread and rewrite instructions are adapted from R06: the schema replaces R06's "output only the text" sentence, and a locale sentence is added. Several differences make the numbers not directly comparable:

- **Case sets.** R05 has 5 seeded-error cases per language, all new, where R06 has 10 per language. Each R05 case moves a language score by 20 points.
- **Output format.** R05 uses guided generation into a schema that also asks for a `changes` list, so it generates more tokens than R06's plain-text answers.
- **What is timed.** R05 times the client round trip through the sidecar, with a new session per request. R06 timed requests against a warm `llama-server`, with prompt caching off.
- **Memory.** The two runs measured different things. R05 measured only the sidecar's RSS, 26.6–26.7 MiB. The model's memory outside the sidecar was not measured. R06 reported 1.5–8.1 GB maximum RSS for the server processes.

With those caveats:

- **Quality.** The English correction result (5/5) is in line with R06's stronger models, which had 9–10 of 10. The Spanish misses are the same kind that Qwen3 8B and Qwen3.5 4B showed in R06: impersonal `haber` (`Hubieron` there, `Habían` here) and homophone or accent errors. The Gemma 4 models had no Spanish misses in R06.
- **Latency.** R05's warm proofread median of about 0.72–0.80 s is slower than R06's Gemma 4 E4B (0.29 s median total) and close to Gemma 4 12B (0.86 s).
- **Footprint.** Apple's model needs no download and no app-managed weights. Its memory use was not measured. That matches the [Local AI](../../docs/strategy/Local-AI.md) point that Apple owns installation and versioning. It is also available only on eligible Macs with Apple Intelligence on.

## Validated findings and hypotheses

Validated on this machine and set:

- On macOS 27.2.1 with Apple Intelligence on, `SystemLanguageModel.default` is available, has an 8,192-token context and supports Spanish (`es`, `es-419`, `es-US`, and `es-ES` passes `supportsLocale`).
- Guided generation with `@Generable` returned the schema on every successful request in both runs. No `decoding_failure` occurred.
- A cancel or timeout replies at once with no text. The six cancelled calls in the live runs had all entered the backend path, and their sidecar-observed completion times rounded to 0.1–0.5 ms. An over-limit input returns `context_window_exceeded` with token counts.
- The sidecar process opened no internet socket in any sample, and its stderr held no text and no wire id. Its own peak RSS was 26.6–26.7 MiB.
- Outputs were deterministic with greedy sampling across three passes and two runs.

Hypotheses, not tested here:

- The model runs in a system process, not in the sidecar. The sidecar's low RSS is consistent with this but does not establish it.

- `SystemLanguageModel.Guardrails.permissiveContentTransformations`, which exists in the SDK, might reduce false guardrail refusals on user text. Guardrail behaviour was not triggered at all here.
- Prompt variants, or a plain-text answer without the `changes` list, might fix some Spanish misses and lower latency.
- Checking the input with `SystemLanguageModel.tokenCount(for:)` before generation might reject over-limit input faster than the 5.5–5.7 s observed.
- A cold first request after a reboot, before the system has loaded the model, is likely slower than the 0.86–2.27 s measured here.

## Limitations

- **Small synthetic set.** There are 20 single sentences written by the author, with no native-speaker review of the Spanish references. Each seeded-error case moves a language score by 20 points.
- **Strict and lexical scoring.** The rewrite and tone checks are lexical and missed real errors: the ungrammatical `facilitarte` and the meaning change in `es-r01`. A failing keep-term check can also reject a good rewrite, as with `decide` in `en-r01`.
- **Unavailable states and guardrails were not seen live.** The three unavailable reasons, guardrail violations, refusals, rate limits and asset errors were checked only by injection in the unit tests.
- **One machine, one OS build, one model version.** The run used an M2 Max with 32 GB and no 8–16 GB machines. There was no energy or memory measurement of the system services, and no cold start after a reboot. Desktop applications stayed open during the slot.
- **The local-only evidence covers the sidecar only,** as explained under "What this does not show".
- **One prompt per task, with the default guardrails.** One request ran at a time, so concurrent requests to the system model were not measured.
- **Untuned limits.** The `busy` limit of four running calls and the 10 s wait at end of input are defaults chosen for this experiment. The live runs reached neither, and both are tested only with the fake backend.

## Next actions

1. Use this evidence with R06 and [R07](R07-Grammar-Engines.md) in [#10](https://github.com/je-martinez/local-writing-assistant/issues/10) to decide the role of the Apple provider, for example English proofreading on eligible Macs.
2. In [#23](https://github.com/je-martinez/local-writing-assistant/issues/23), carry over the useful parts of the design:
   - the availability and locale checks;
   - the typed error codes;
   - cancellation that drops text and counts a cancelled call until it ends;
   - edits computed from the text rather than from `changes`;
   - no text in logs.
3. Test prompt variants, a plain-text answer, permissive content-transformation guardrails and a token-count pre-check, then grow the Spanish set with native-speaker review.
4. Run the optional maintainer checks above, and re-run on an 8–16 GB Mac and after each macOS update. Apple owns the model version.
5. Before shipping, complete the review that [R09](R09-Licenses.md) marks `needs-review` for FoundationModels. Local prototyping is allowed under the Xcode and Apple SDKs agreement. Shipping needs the ADPLA generative-AI terms reviewed, and Apple's weights must never be bundled or redistributed.
