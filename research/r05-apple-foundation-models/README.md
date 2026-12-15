# R05 Apple Foundation Models sidecar

Research sidecar for [#5](https://github.com/je-martinez/local-writing-assistant/issues/5). It runs proofread, rewrite and tone tasks on Apple's on-device `SystemLanguageModel` and speaks JSON Lines on stdin and stdout. The evidence summary is in [R05 Apple Foundation Models](../../vault/07-Research-Results/R05-Apple-Foundation-Models.md). This is research code, not product code.

## Requirements

- macOS 27 on Apple silicon, with Apple Intelligence enabled and the model ready. The package targets macOS 27.0 (`Package.swift`, tools version 6.2).
- Xcode 27.2 or its toolchain (Swift 6.4.2 was used). There are no third-party dependencies: the package uses only the Swift toolchain and the macOS SDK.
- Python 3 (standard library only) for the live evaluation.
- Local prototyping falls under the Xcode and Apple SDKs agreement. Shipping needs the review recorded in [R09](../../vault/07-Research-Results/R09-Licenses.md).

## Reproduce

```sh
cd research/r05-apple-foundation-models
swift build
swift test                                   # no model needed: availability and generation are injected
python3 -B eval/test_evaluate.py             # scoring and exit-code self-checks against stub sidecars, no model needed
swift build -c release
python3 -B eval/evaluate.py run --out results/run-1.json   # live; SKIP and exit 0 only for a clean unavailable status
python3 -B eval/evaluate.py summary results/run-1.json
```

Run the live evaluation only in a host slot with no concurrent builds or inference, as for R06 ([Benchmark scheduling](../../vault/12-DevOps/Worktrees-and-Handoffs.md#benchmark-scheduling)).

## Layout

- `Sources/SidecarCore/`: the protocol types, error mapping, request handling (`Sidecar` actor) and the live `SystemModelBackend`.
- `Sources/fm-sidecar/main.swift`: the executable, a stdin loop around `Sidecar`.
- `Tests/SidecarCoreTests/`: Swift Testing tests against a fake backend.
- `eval/cases.jsonl`: 20 synthetic cases, 10 English and 10 Spanish, written for this issue.
- `eval/evaluate.py`: the live evaluation, network and memory sampling, and summary. It prints `SKIP`, exits 0 and writes no report only when the status reply has `type:"status"` and `ok:true`, names a known unavailable reason (`device_not_eligible`, `apple_intelligence_not_enabled`, `model_not_ready` or `model_unavailable`), and the sidecar then exits 0. Otherwise it always writes the report. It exits 1 if a required probe failed or did not run, a case got no valid answer, a reply was malformed, the run aborted, the sidecar exited nonzero, or input or output text appeared in the sidecar's stderr; `checks` in the report says which. A reply is valid when `ok:true` comes with `text` and `changes`, or `ok:false` with an `error` and no text.
- `results/`: raw results of the live runs. They hold only the synthetic inputs and the model's outputs for them.

## Protocol

One JSON object per line in each direction. Every `generate` and `status` request gets exactly one response line with the same `id`. Requests run concurrently, so responses can arrive out of order.

### Requests

| `type` | Fields | Effect |
| --- | --- | --- |
| `generate` | `id`, `task` (`proofread`, `rewrite` or `tone`), `text`, `locale` (for example `en-US`, `es-ES`); optional `tone` (`formal` or `friendly`, default `formal`) and `timeout_ms` (default 120000) | Runs one task on a new `LanguageModelSession`. |
| `cancel` | `id` of an in-flight `generate` | That request answers `cancelled` at once, with no text. An unknown or finished id is ignored and gets no response. |
| `status` | `id`; optional `locales` (list of identifiers) | Reports availability, supported languages, `supportsLocale` for each listed locale and the context size. |

```json
{"type":"generate","id":"r1","task":"proofread","text":"He should of called.","locale":"en-US"}
{"type":"cancel","id":"r1"}
{"type":"status","id":"s1","locales":["en-US","es-ES"]}
```

### Responses

```json
{"type":"result","id":"r1","ok":true,"text":"He should have called.","changes":["of → have"],"elapsed_ms":812.4}
{"type":"result","id":"r1","ok":false,"error":"cancelled","elapsed_ms":291.0}
{"type":"result","id":"r2","ok":false,"error":"context_window_exceeded","detail":{"context_size":8192,"token_count":13420},"elapsed_ms":5508.9}
{"type":"status","id":"s1","ok":true,"availability":"available","context_size":8192,"locale_supported":{"en-US":true,"es-ES":true},"supported_languages":["en","es"]}
```

A failed request never carries `text` or `changes`. `text` and `changes` come from guided generation into a `@Generable` type, so they are always a string and a list of strings.

### Error codes

| Code | Cause |
| --- | --- |
| `device_not_eligible`, `apple_intelligence_not_enabled`, `model_not_ready` | `SystemLanguageModel.Availability.unavailable` with that reason. Checked before every request. |
| `model_unavailable` | An unavailable reason this SDK does not define (`@unknown default`). |
| `assets_unavailable` | `SystemLanguageModel.Error.assetsUnavailable`. |
| `unsupported_locale` | `supportsLocale` is false for the request locale, or `LanguageModelError.unsupportedLanguageOrLocale`. |
| `invalid_request` | Unparseable JSON, unknown `type`, `task` or `tone`, or a missing or empty `id`, `text` or `locale`. |
| `duplicate_id` | A `generate` reused the id of a request still in flight. |
| `busy` | Four model calls are already running, counting cancelled or timed-out calls that have not ended yet. |
| `guardrail_violation`, `refusal` | `LanguageModelError.guardrailViolation` and `.refusal`. |
| `context_window_exceeded` | `LanguageModelError.contextSizeExceeded`. `detail` holds the context size and token count. |
| `rate_limited`, `timeout`, `concurrent_requests` | The matching SDK errors, and `timeout` also when `timeout_ms` passes. |
| `decoding_failure` | `GeneratedContent.ParsingError`: the output did not fit the schema. |
| `cancelled` | A `cancel` message, or Swift task cancellation. |

| `generation_failed` | Any other error. |

A `cancel` or an expired `timeout_ms` sends the reply at once, without waiting for the model call to end. The model call is then cancelled cooperatively. A request cancelled before it enters the backend path never calls the backend. If the model call finishes later anyway, its result is discarded, so a cancelled or timed-out request never returns text. An id-free line such as `fm-sidecar req=61 event=late after_reply_ms=0.4 entered_model=true code=cancelled` then records the rounded, sidecar-observed cancellation completion time. It runs, on one monotonic clock, from the moment the actor starts handling the reply, before it logs and writes it, to the moment the actor handles the call's completion. `entered_model=true` means the call entered the backend path. Neither value times the SDK call itself, which would need instrumentation around that call. Until it ends, the call still counts toward the four-call `busy` limit. At end of input the sidecar waits up to 10 s for running calls, then exits and logs only their count, such as `event=drain abandoned=0`.

## Privacy

- The sidecar uses only `SystemLanguageModel.default`. It never uses `PrivateCloudComputeLanguageModel`, has no fallback and makes no network calls of its own. Check with `grep -rnE "PrivateCloudCompute|URLSession|Network" Sources`, which finds nothing.
- stderr gets one line per event with a sequence number that the sidecar assigns, the timing and the error code only, for example `fm-sidecar req=3 event=done ms=812 code=ok`. Wire ids are never logged, because the caller supplies them and they can carry text. Input and output text are never logged and no files are written. SDK error messages are dropped because they can quote the prompt.
- User text goes only in the prompt, never in the session instructions.
- The evaluation set is synthetic. During the run, `evaluate.py` samples the sidecar with `lsof -nP -i -a -p <pid>` for internet sockets and `ps -o rss= -p <pid>` for resident memory. It waits 0.2 s after each sample's two commands finish and records each sample's time. It takes one `nettop -P -L 1 -x -p <pid>` sample at the end. These samples cover the sidecar process only, not the system services that run the model.
