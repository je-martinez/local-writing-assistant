#!/usr/bin/env python3
"""Live evaluation of the R05 sidecar on the synthetic EN/ES set. Python 3 standard library only.

  evaluate.py run [--bin .build/release/fm-sidecar] [--passes 3] [--out results/run-1.json]
  evaluate.py summary results/run-1.json [results/run-2.json ...]

`run` exits 0 with a SKIP line, and no report, only when the status reply is well formed, names a
known unavailable reason, and the sidecar then exits 0. Otherwise it always writes the report, and
exits 1 if a required probe failed or did not run, a case got no valid answer, a
reply was malformed, the run aborted, the sidecar exited nonzero, or input or output text appeared
in the sidecar's stderr. While the sidecar runs,
`lsof -nP -i -a -p <pid>` samples its internet sockets and `ps -o rss= -p <pid>` its resident
memory, waiting 0.2 s after each sample; `nettop` takes one sample at the end.
"""

import argparse
import difflib
import json
import math
from pathlib import Path
import platform
import queue
import re
import statistics
import subprocess
import sys
import threading
from time import perf_counter, sleep, strftime, gmtime

HERE = Path(__file__).resolve().parent
PACKAGE = HERE.parent
LOCALES = ["en-US", "en-GB", "es-ES", "es-MX", "es-419", "es-US", "fr-FR", "ja-JP", "fi-FI", "sw-KE"]
STOPWORDS = {
    "en": set("the and is are to of you we it for at on has have be with this that".split()),
    "es": set("el la los las de que y es en un una por para se al del con su".split()),
}
PARAGRAPH = " ".join(["The quarterly report was prepared by the operations team, and it describes in some detail "
                      "the many different steps that were taken during the period."] * 6)
REQUIRED_PROBES = ("cancel-immediate", "cancel-mid-generation", "timeout-200ms", "invalid-json", "invalid-task",
                   "invalid-empty-text", "invalid-tone", "unsupported-locale-fi-FI", "duplicate-id (second)",
                   "duplicate-id (first)", "context-over", "context-near")
UNAVAILABLE = ("device_not_eligible", "apple_intelligence_not_enabled", "model_not_ready", "model_unavailable")
LSOF = ["lsof", "-nP", "-i", "-a", "-p"]
NETTOP = ["nettop", "-P", "-L", "1", "-x", "-p"]
PS_RSS = ["ps", "-o", "rss=", "-p"]
CLOSE_TIMEOUT_S = 60  # how long close() waits for the sidecar to exit before killing it; the self-tests lower it


def load_cases():
    lines = (HERE / "cases.jsonl").read_text(encoding="utf-8").splitlines()
    return [json.loads(line) for line in lines if line.strip()]


def normalize(text):
    text = " ".join(text.split())
    if len(text) > 1 and text[0] + text[-1] in ('""', "“”", "«»", "''"):
        text = text[1:-1].strip()
    return text


def lang_of(text):
    words = re.findall(r"[a-záéíóúñü]+", text.lower())
    en, es = (sum(w in STOPWORDS[k] for w in words) for k in ("en", "es"))
    return "en" if en > es else "es" if es > en else "?"


def score(case, output):
    """Pass/fail of one output. Exact match after normalization for corrections, as R06 did."""
    if output is None:
        return False
    out, inp = normalize(output), normalize(case["input"])
    if case["kind"] == "error":
        return out in {normalize(r) for r in case["references"]}
    if case["kind"] == "clean":
        return out == inp
    words = set(re.findall(r"\w+", out.casefold()))
    kept = all(term.casefold() in out.casefold() for term in case["keep"])
    same_lang = lang_of(out) == case["lang"]
    if case["kind"] == "rewrite":
        return kept and same_lang and len(out) < len(inp)
    if case["kind"] == "tone":
        return kept and same_lang and out != inp and not words & {w.casefold() for w in case["forbid"]}
    raise ValueError(case["kind"])


def valid_reply(response):
    """The shape the protocol promises: ok:true with text and changes, or ok:false with an error and no text."""
    if response.get("ok") is True:
        return isinstance(response.get("text"), str) and isinstance(response.get("changes"), list) \
            and "error" not in response
    if response.get("ok") is False:
        return isinstance(response.get("error"), str) and bool(response["error"]) \
            and "text" not in response and "changes" not in response
    return False


def p95(values):
    """Nearest-rank 95th percentile."""
    ordered = sorted(values)
    return ordered[max(0, math.ceil(0.95 * len(ordered)) - 1)]


def stats(values):
    return {"n": len(values), "median_ms": round(statistics.median(values), 1), "p95_ms": round(p95(values), 1)} if values else None


class Sidecar:
    """JSON Lines client. Responses are queued per id (None for unparseable requests)."""

    def __init__(self, binary):
        self.proc = subprocess.Popen([binary], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                     stderr=subprocess.PIPE, text=True, encoding="utf-8")
        self.queues, self.lock, self.stderr, self.malformed_lines = {}, threading.Lock(), [], 0
        self.readers = [threading.Thread(target=self._read, daemon=True),
                        threading.Thread(target=lambda: self.stderr.extend(self.proc.stderr), daemon=True)]
        for reader in self.readers:
            reader.start()

    def _queue(self, key):
        with self.lock:
            return self.queues.setdefault(key, queue.Queue())

    def _read(self):
        for line in self.proc.stdout:
            try:
                response = json.loads(line)
            except ValueError:
                response = None
            if not isinstance(response, dict):
                self.malformed_lines += 1  # not a protocol reply; it fails the run
                continue
            self._queue(response.get("id")).put((perf_counter(), response))

    def send(self, message):
        self.proc.stdin.write((message if isinstance(message, str) else json.dumps(message)) + "\n")
        self.proc.stdin.flush()
        return perf_counter()

    def wait(self, key, timeout=900):
        """The next reply for `key`. Raises promptly once the sidecar's stdout has closed, or after `timeout`."""
        deadline, replies = perf_counter() + timeout, self._queue(key)
        while True:
            try:
                return replies.get(timeout=0.5)
            except queue.Empty:
                if not self.readers[0].is_alive():
                    try:
                        return replies.get_nowait()  # a reply queued just before stdout closed
                    except queue.Empty:
                        raise EOFError("sidecar stdout closed") from None
                if perf_counter() > deadline:
                    raise

    def request(self, message, timeout=900):
        sent = self.send(message)
        received, response = self.wait(message["id"], timeout)
        return response, (received - sent) * 1000

    def close(self):
        """Ends input, waits a bounded time for the sidecar (killing it if needed) and joins both readers,
        so every stdout and stderr line is in. Returns its exit status, or None if it had to be killed."""
        try:
            self.proc.stdin.close()
        except OSError:
            pass  # the sidecar already exited
        try:
            code = self.proc.wait(timeout=CLOSE_TIMEOUT_S)
        except subprocess.TimeoutExpired:
            self.proc.kill()
            self.proc.wait()
            code = None
        for reader in self.readers:
            reader.join(timeout=10)
        return code


class NetworkSampler:
    """Samples the sidecar's internet sockets with lsof, and its resident memory, until stopped."""

    def __init__(self, pid, delay=0.2):
        self.pid, self.delay, self.times, self.lines, self.peak_rss_kib = pid, delay, [], [], 0
        self.codes, self.stopped, self.start = {}, threading.Event(), perf_counter()
        self.thread = threading.Thread(target=self._run, daemon=True)
        self.thread.start()

    def _run(self):
        while not self.stopped.is_set():
            self.times.append(round(perf_counter() - self.start, 3))
            try:
                result = subprocess.run(LSOF + [str(self.pid)], capture_output=True, text=True, timeout=10)
                self.codes[result.returncode] = self.codes.get(result.returncode, 0) + 1
                self.lines += [line for line in result.stdout.splitlines() if line.strip()]
                rss = subprocess.run(PS_RSS + [str(self.pid)], capture_output=True, text=True, timeout=10).stdout.strip()
                self.peak_rss_kib = max(self.peak_rss_kib, int(rss or 0))
            except subprocess.TimeoutExpired:
                self.codes["timeout"] = self.codes.get("timeout", 0) + 1
            self.stopped.wait(self.delay)

    def stop(self):
        self.stopped.set()
        self.thread.join()
        gaps = [b - a for a, b in zip(self.times, self.times[1:])]
        return {"command": " ".join(LSOF) + " <sidecar pid>", "delay_after_sample_s": self.delay,
                "samples": len(self.times), "span_s": round(self.times[-1] - self.times[0], 3) if self.times else 0,
                "mean_gap_s": round(statistics.mean(gaps), 3) if gaps else None,
                "max_gap_s": round(max(gaps), 3) if gaps else None, "sample_times_s": self.times,
                "exit_codes": {str(k): v for k, v in self.codes.items()},
                "output_lines": self.lines,
                "sidecar_peak_rss_mib": round(self.peak_rss_kib / 1024, 1), "rss_command": " ".join(PS_RSS) + " <sidecar pid>"}


def long_text(sentences):
    return " ".join(f"Item {i}: the team reviewed the quarterly plan and agreed on three clear priorities."
                    for i in range(1, sentences + 1))


def special_cases(sidecar, context_size):
    """Cancellation, timeout, invalid and context-limit requests. Returns the records and probe errors."""
    results, errors = [], {}

    def record(case_id, expect, response, **extra):
        ok = response.get("error") == expect if expect != "ok" else response.get("ok") is True
        no_text = expect == "ok" or ("text" not in response and "changes" not in response)
        results.append({"id": case_id, "expect": expect, "ok": response.get("ok"), "error": response.get("error"),
                        "detail": response.get("detail"), "has_text": "text" in response,
                        "elapsed_ms": response.get("elapsed_ms"), "valid_reply": valid_reply(response),
                        "pass": ok and no_text and valid_reply(response), **extra})

    base = {"type": "generate", "task": "rewrite", "text": PARAGRAPH, "locale": "en-US"}

    def cancel(case_id, delay):
        # Cancel right after sending, or 0.5 s into generation. No replacement request follows.
        sidecar.send({**base, "id": case_id})
        sleep(delay)
        cancelled_at = sidecar.send({"type": "cancel", "id": case_id})
        received, response = sidecar.wait(case_id, timeout=60)
        record(case_id, "cancelled", response, cancel_to_response_ms=round((received - cancelled_at) * 1000, 1))

    def simple(case_id, expect, change, **kw):
        response, _ = sidecar.request({**base, "id": case_id, **change, **kw}, timeout=120)
        record(case_id, expect, response)

    def invalid_json():
        sidecar.send("{not json")
        record("invalid-json", "invalid_request", sidecar.wait(None, timeout=60)[1])

    def duplicate():
        sidecar.send({**base, "id": "duplicate-id", "task": "proofread", "text": "This sentence is fine."})
        sidecar.send({**base, "id": "duplicate-id", "task": "proofread", "text": "This sentence is fine."})
        first, second = sidecar.wait("duplicate-id", timeout=120)[1], sidecar.wait("duplicate-id", timeout=120)[1]
        record("duplicate-id (second)", "duplicate_id", first)
        record("duplicate-id (first)", "ok", second)

    def context():
        # One input well over the window, then one sized from its token count to fill it.
        over = long_text(700)
        response, _ = sidecar.request({**base, "id": "context-over", "task": "proofread", "text": over}, timeout=300)
        record("context-over", "context_window_exceeded", response, input_chars=len(over))
        tokens = (response.get("detail") or {}).get("token_count")
        if not tokens:
            return  # context-near cannot be sized, so it is reported as not run
        # A proofread answer repeats the input, so prompt plus answer is about twice the input.
        sentences = int(700 * (0.45 * context_size) / tokens)
        near = long_text(sentences)
        response, _ = sidecar.request({**base, "id": "context-near", "task": "proofread", "text": near,
                                       "timeout_ms": 600_000}, timeout=900)
        similarity = difflib.SequenceMatcher(None, normalize(near), normalize(response.get("text", ""))).ratio()
        record("context-near", "ok", response, input_chars=len(near), output_chars=len(response.get("text", "")),
               estimated_input_tokens=round(tokens * sentences / 700), similarity=round(similarity, 4))

    probes = [
        ("cancel-immediate", lambda: cancel("cancel-immediate", 0.0)),
        ("cancel-mid-generation", lambda: cancel("cancel-mid-generation", 0.5)),
        ("timeout-200ms", lambda: simple("timeout-200ms", "timeout", {}, timeout_ms=200)),
        ("invalid-json", invalid_json),
        ("invalid-task", lambda: simple("invalid-task", "invalid_request", {"task": "summarize"})),
        ("invalid-empty-text", lambda: simple("invalid-empty-text", "invalid_request", {"text": ""})),
        ("invalid-tone", lambda: simple("invalid-tone", "invalid_request", {"task": "tone", "tone": "angry"})),
        ("unsupported-locale-fi-FI", lambda: simple("unsupported-locale-fi-FI", "unsupported_locale", {"locale": "fi-FI"})),
        ("duplicate-id", duplicate),
        ("context", context),
    ]
    for name, probe in probes:
        try:
            probe()
        except Exception as error:  # a probe that breaks is reported, and the run goes on
            errors[name] = type(error).__name__
    return results, errors


def late_model_calls(stderr):
    """Calls whose reply went out first (cancel or timeout), from the sidecar's id-free log lines. `after_reply_ms`
    is the rounded time the sidecar observed from starting to handle the reply to handling the call's completion;
    `entered_model` means the call entered the backend path. Neither times the SDK call itself."""
    pattern = r"fm-sidecar req=(\d+) event=late after_reply_ms=([\d.]+) entered_model=(true|false) code=(\S+)"
    return [{"req": int(m[1]), "after_reply_ms": float(m[2]), "entered_model": m[3] == "true", "code": m[4]}
            for m in (re.match(pattern, line) for line in stderr) if m]


def checks(result, probe_errors):
    """What must hold for exit 0. Every required probe is listed, whether it ran or not."""
    by_id = {s["id"]: s for s in result["special"]}
    probes = {name: {"ran": name in by_id, "pass": by_id.get(name, {}).get("pass", False)} for name in REQUIRED_PROBES}
    answered = all(len(r["errors"]) == result["passes"] and all(e is None for e in r["errors"]) for r in result["cases"])
    ok = (all(p["ran"] and p["pass"] for p in probes.values()) and answered
          and not result["text_in_stderr"] and not result["aborted"]
          and result["sidecar_exit_code"] == 0 and result["malformed_stdout_lines"] == 0)
    return {"ok": ok, "probes": probes, "probe_errors": probe_errors, "all_cases_answered": answered,
            "text_in_stderr": result["text_in_stderr"], "aborted": result["aborted"],
            "sidecar_exit_code": result["sidecar_exit_code"], "malformed_stdout_lines": result["malformed_stdout_lines"]}


def environment():
    def out(*cmd):
        return subprocess.run(cmd, capture_output=True, text=True).stdout.strip()
    return {
        "macos": out("sw_vers", "-productVersion"), "macos_build": out("sw_vers", "-buildVersion"),
        "chip": out("sysctl", "-n", "machdep.cpu.brand_string"),
        "memory_gb": int(out("sysctl", "-n", "hw.memsize")) // 2**30,
        "sdk": out("xcrun", "--show-sdk-version"), "swift": out("swift", "--version").splitlines()[0],
        "python": platform.python_version(),
    }


def run(args):
    cases = load_cases()
    sidecar = Sidecar(args.bin)
    sampler = NetworkSampler(sidecar.proc.pid)
    status, special, probe_errors, aborted, network, exit_code = {}, [], {}, None, None, None
    try:
        status, _ = sidecar.request({"type": "status", "id": "status", "locales": LOCALES}, timeout=60)
        if status.get("type") != "status" or status.get("ok") is not True \
                or status.get("availability") not in ("available", *UNAVAILABLE):
            raise ValueError("malformed status reply")
    except Exception as error:  # a sidecar that dies or answers garbage gives an aborted report
        aborted = type(error).__name__
    if not aborted and status["availability"] != "available":
        network, exit_code = sampler.stop(), sidecar.close()  # kept for the report: a second close() would differ
        if exit_code == 0:
            print(f"SKIP: on-device model unavailable ({status['availability']})")
            return 0
        aborted = "unavailable status, then " + (f"exit {exit_code}" if exit_code is not None
                                                  else f"no exit within {CLOSE_TIMEOUT_S} s at shutdown, killed")
    started = strftime("%Y-%m-%dT%H:%M:%SZ", gmtime())
    rows = {c["id"]: {**c, "outputs": [], "changes": [], "passes": [], "client_ms": [], "sidecar_ms": [], "errors": []}
            for c in cases}
    try:
        if aborted:
            raise RuntimeError(aborted)
        for _ in range(args.passes):
            for case in cases:
                message = {"type": "generate", "id": case["id"], "task": case["task"], "text": case["input"],
                           "locale": case["locale"], **({"tone": case["tone"]} if "tone" in case else {})}
                response, client_ms = sidecar.request(message, timeout=300)
                row = rows[case["id"]]
                row["outputs"].append(response.get("text"))
                row["changes"].append(response.get("changes"))
                row["errors"].append(response.get("error") if valid_reply(response) else "malformed_reply")
                row["passes"].append(valid_reply(response) and score(case, response.get("text")))
                row["client_ms"].append(round(client_ms, 1))
                row["sidecar_ms"].append(round(response.get("elapsed_ms", 0), 1))
        special, probe_errors = special_cases(sidecar, status["context_size"])
    except Exception as error:  # still write the report, and fail the run
        aborted = aborted or type(error).__name__
    try:
        nettop = subprocess.run(NETTOP + [str(sidecar.proc.pid)], capture_output=True, text=True, timeout=30)
        nettop = {"exit_code": nettop.returncode, "output": nettop.stdout.splitlines()}
    except subprocess.TimeoutExpired:
        nettop = {"exit_code": None, "output": []}
    if network is None:  # the unavailable path above already stopped the sampler and closed the sidecar
        network, exit_code = sampler.stop(), sidecar.close()
    network["nettop"] = {"command": " ".join(NETTOP) + " <sidecar pid>", **nettop}
    texts = [PARAGRAPH] + [c["input"] for c in cases] + [o for r in rows.values() for o in r["outputs"] if o]
    result = {
        "started_utc": started, "finished_utc": strftime("%Y-%m-%dT%H:%M:%SZ", gmtime()),
        "environment": environment(), "status": status, "passes": args.passes,
        "cases": list(rows.values()), "special": special, "network": network,
        "sidecar_stderr": sidecar.stderr, "aborted": aborted, "sidecar_exit_code": exit_code,
        "malformed_stdout_lines": sidecar.malformed_lines,
        "text_in_stderr": any(t in line for t in texts for line in sidecar.stderr),
    }
    result["latency"] = latency(result)
    result["late_model_calls"] = late_model_calls(sidecar.stderr)
    result["checks"] = checks(result, probe_errors)
    Path(args.out).parent.mkdir(parents=True, exist_ok=True)
    Path(args.out).write_text(json.dumps(result, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(summary(result))
    return 0 if result["checks"]["ok"] else 1


def latency(result):
    """First request of the process, then warm median and p95 per language over every later request."""
    rows = result["cases"]
    first = rows[0]["client_ms"][0] if rows[0]["client_ms"] else None

    def warm_ms(keep):
        return [ms for n, r in enumerate(rows) if keep(r) for i, ms in enumerate(r["client_ms"]) if (n, i) != (0, 0)]
    warm = {lang: warm_ms(lambda r: r["lang"] == lang) for lang in ("en", "es")}
    by_task = {f"{lang}-{task}": warm_ms(lambda r: r["lang"] == lang and r["task"] == task)
               for lang in ("en", "es") for task in ("proofread", "rewrite", "tone")}
    return {"first_request_ms": first, "warm": {k: stats(v) for k, v in warm.items()},
            "warm_by_task": {k: stats(v) for k, v in by_task.items()}}


def summary(result):
    lines = [f"run {result['started_utc']}: {result['passes']} passes, model {result['status'].get('availability')}"]
    for lang in ("en", "es"):
        rows = [r for r in result["cases"] if r["lang"] == lang]
        for kind in ("error", "clean", "rewrite", "tone"):
            kind_rows = [r for r in rows if r["kind"] == kind]
            ran = min(len(r["passes"]) for r in kind_rows)  # fewer than `passes` if the run aborted
            per_pass = [sum(r["passes"][i] for r in kind_rows) for i in range(ran)]
            lines.append(f"  {lang} {kind:8} pass per run: {per_pass} of {len(kind_rows)}")
        stable = sum(len({o for o in r["outputs"]}) == 1 for r in rows)
        lines.append(f"  {lang} outputs identical across passes: {stable}/{len(rows)}")
    lat = result["latency"]
    lines.append(f"  first request {lat['first_request_ms']} ms; warm {lat['warm']}")
    for s in result["special"]:
        lines.append(f"  special {s['id']}: expect {s['expect']}, got {s['error'] or 'ok'}, "
                     f"text={s['has_text']}, pass={s['pass']}")
    net = result["network"]
    lines.append(f"  lsof samples {net['samples']} exit codes {net['exit_codes']} socket lines {len(net['output_lines'])}; "
                 f"nettop lines {len(net['nettop']['output'])}; sidecar peak RSS {net.get('sidecar_peak_rss_mib')} MiB; "
                 f"text in stderr {result['text_in_stderr']}")
    for late in result.get("late_model_calls", []):
        lines.append(f"  late model call req {late.get('req')}: completed {late.get('after_reply_ms')} ms after reply "
                     f"handling (sidecar-observed), entered backend path {late.get('entered_model')}, code {late.get('code')}")
    if "checks" in result:
        c = result["checks"]
        failed = [n for n, p in c["probes"].items() if not (p["ran"] and p["pass"])]
        lines.append(f"  checks ok={c['ok']}: probes failed or not run {failed}, probe errors {c['probe_errors']}, "
                     f"all cases answered {c['all_cases_answered']}, aborted {c['aborted']}, "
                     f"sidecar exit {c.get('sidecar_exit_code')}, malformed stdout lines {c.get('malformed_stdout_lines')}")
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    run_parser = sub.add_parser("run")
    run_parser.add_argument("--bin", default=str(PACKAGE / ".build/release/fm-sidecar"))
    run_parser.add_argument("--passes", type=int, default=3)
    run_parser.add_argument("--out", default=str(PACKAGE / "results/run.json"))
    summary_parser = sub.add_parser("summary")
    summary_parser.add_argument("files", nargs="+")
    args = parser.parse_args()
    if args.command == "run":
        return run(args)
    for name in args.files:
        print(summary(json.loads(Path(name).read_text(encoding="utf-8"))))
    return 0


if __name__ == "__main__":
    sys.exit(main())
