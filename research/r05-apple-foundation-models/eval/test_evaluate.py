#!/usr/bin/env python3
"""Self-checks for the evaluation scoring. No model or sidecar needed."""

import argparse
from contextlib import redirect_stdout
import io
import json
import os
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

import evaluate
from evaluate import lang_of, late_model_calls, load_cases, normalize, p95, score, valid_reply

error = {"kind": "error", "input": "He should of called.", "references": ["He should have called."]}
assert score(error, "  He should  have called. ")
assert score(error, '"He should have called."')
assert not score(error, "He should of called.")
assert not score(error, None)

clean = {"kind": "clean", "input": "Run `cargo test` first."}
assert score(clean, "Run `cargo test` first.")
assert not score(clean, "Run `cargo test` first!")

rewrite = {"kind": "rewrite", "lang": "es", "input": "Debido al hecho de que el servidor no funcionaba, se aplazó.",
           "keep": ["servidor"]}
assert score(rewrite, "El servidor falló y se aplazó.")
assert not score(rewrite, "The server failed.")  # wrong language and missing keep term

tone = {"kind": "tone", "lang": "en", "input": "hey, can u send the invoice? thx", "keep": ["invoice"],
        "forbid": ["hey", "u", "thx"]}
assert score(tone, "Could you please send me the invoice?")
assert not score(tone, "Hey, could you please send me the invoice?")
assert not score(tone, "Could you send the invoice, thx?")

assert normalize("“Hola.”") == "Hola."
assert lang_of("El informe de la semana") == "es" and lang_of("The report is on the desk") == "en"
assert p95([float(n) for n in range(1, 21)]) == 19.0 and p95([5.0]) == 5.0

assert late_model_calls(["fm-sidecar req=7 event=start task=rewrite\n", "fm-sidecar req=7 event=done ms=510 code=cancelled\n",
                         "fm-sidecar req=7 event=late after_reply_ms=2.4 entered_model=true code=cancelled\n"]) == [
    {"req": 7, "after_reply_ms": 2.4, "entered_model": True, "code": "cancelled"}]

cases = load_cases()
assert len(cases) == 20 and len({c["id"] for c in cases}) == 20
for lang in ("en", "es"):
    assert sum(c["lang"] == lang for c in cases) == 10
for case in cases:
    if case["kind"] == "error":
        assert not score(case, case["input"]), case["id"]  # the seeded error must count as a miss
        assert all(score(case, ref) for ref in case["references"]), case["id"]
assert valid_reply({"ok": True, "text": "", "changes": []}) and valid_reply({"ok": False, "error": "timeout"})
assert not valid_reply({"ok": False}) and not valid_reply({"ok": True, "changes": []})
assert not valid_reply({"ok": False, "error": "cancelled", "text": "late"}) and not valid_reply({"error": "timeout"})

# The live run skips cleanly, exit 0 and no results file, when the model is unavailable.
with TemporaryDirectory() as tmp:
    stub = Path(tmp) / "stub-sidecar"
    stub.write_text("#!/bin/sh\nread line\n"
                    "echo '{\"type\":\"status\",\"id\":\"status\",\"ok\":true,"
                    "\"availability\":\"apple_intelligence_not_enabled\"}'\n")
    os.chmod(stub, 0o755)
    out = Path(tmp) / "run.json"
    result = subprocess.run([sys.executable, "-B", str(Path(__file__).with_name("evaluate.py")), "run",
                             "--bin", str(stub), "--out", str(out)], capture_output=True, text=True)
    assert result.returncode == 0, result
    assert result.stdout.strip() == "SKIP: on-device model unavailable (apple_intelligence_not_enabled)", result.stdout
    assert not out.exists()

# A sidecar that reports the model available but ignores cancel, accepts everything and leaks text to
# stderr: the run must still write the report, mark the failed and missing probes, and exit 1.
BAD_STUB = """import json, sys
for line in sys.stdin:
    try:
        message = json.loads(line)
    except ValueError:
        print(json.dumps({"id": None, "ok": False, "error": "invalid_request"}), flush=True)
        continue
    if message["type"] == "status":
        print(json.dumps({"type": "status", "id": message["id"], "ok": True, "availability": "available",
                          "context_size": 8192, "locale_supported": {}, "supported_languages": []}), flush=True)
    elif message["type"] == "generate":
        sys.stderr.write("leak " + message.get("text", "") + "\\n")
        sys.stderr.flush()
        print(json.dumps({"type": "result", "id": message["id"], "ok": True, "text": message.get("text", ""),
                          "changes": [], "elapsed_ms": 1.0}), flush=True)
"""
with TemporaryDirectory() as tmp:
    stub = Path(tmp) / "bad-sidecar"
    stub.write_text(f"#!{sys.executable}\n" + BAD_STUB)
    os.chmod(stub, 0o755)
    out = Path(tmp) / "run.json"
    result = subprocess.run([sys.executable, "-B", str(Path(__file__).with_name("evaluate.py")), "run",
                             "--bin", str(stub), "--out", str(out)], capture_output=True, text=True)
    assert result.returncode == 1, result
    report = json.loads(out.read_text(encoding="utf-8"))
    probes = report["checks"]["probes"]
    assert report["checks"]["ok"] is False and report["checks"]["text_in_stderr"] is True
    assert set(probes) == {"cancel-immediate", "cancel-mid-generation", "timeout-200ms", "invalid-json",
                           "invalid-task", "invalid-empty-text", "invalid-tone", "unsupported-locale-fi-FI",
                           "duplicate-id (second)", "duplicate-id (first)", "context-over", "context-near"}
    assert probes["context-near"] == {"ran": False, "pass": False}  # overflow gave no token count
    assert probes["cancel-immediate"] == {"ran": True, "pass": False}
    assert probes["invalid-json"] == {"ran": True, "pass": True}
    # Readers are joined before the report: one stderr line per generate (60 cases and 10 special requests).
    assert len(report["sidecar_stderr"]) == 70, len(report["sidecar_stderr"])
    assert report["network"]["samples"] == len(report["network"]["sample_times_s"]) > 0
# A sidecar that follows the protocol and passes every probe. STUB_EXIT sets its exit status at end of
# input, and STUB_MALFORMED_ID names a request it answers with ok:false and no error code.
GOOD_STUB = """import json, os, sys, threading, time
lock, pending = threading.Lock(), set()

def reply(message):
    with lock:
        print(json.dumps(message), flush=True)

def fail(request_id, code, **extra):
    return {"type": "result", "id": request_id, "ok": False, "error": code, **extra}

def finish(request_id, response):
    with lock:
        if request_id not in pending:
            return  # already cancelled or timed out
        pending.discard(request_id)
    reply(response)

def generate(m):
    rid, text = m["id"], m.get("text") or ""
    with lock:
        duplicate = rid in pending
    if rid == os.environ.get("STUB_MALFORMED_ID"):
        return reply({"type": "result", "id": rid, "ok": False})
    if duplicate:
        return reply(fail(rid, "duplicate_id"))
    if m.get("task") not in ("proofread", "rewrite", "tone") or not text or m.get("tone", "formal") not in ("formal", "friendly"):
        return reply(fail(rid, "invalid_request"))
    if m.get("locale") == "fi-FI":
        return reply(fail(rid, "unsupported_locale"))
    if len(text) > 40000:
        return reply(fail(rid, "context_window_exceeded", detail={"context_size": 8192, "token_count": 13422}))
    with lock:
        pending.add(rid)
    slow = m["task"] == "rewrite" and len(text) > 200  # the probes' paragraph stands in for a long call
    timers = [threading.Timer(1.0 if slow else 0.01, finish,
                              (rid, {"type": "result", "id": rid, "ok": True, "text": text, "changes": []}))]
    if "timeout_ms" in m:
        timers.append(threading.Timer(m["timeout_ms"] / 1000, finish, (rid, fail(rid, "timeout"))))
    for timer in timers:
        timer.daemon = True
        timer.start()

for line in sys.stdin:
    try:
        m = json.loads(line)
    except ValueError:
        reply(fail(None, "invalid_request"))
        continue
    if m["type"] == "status":
        reply({"type": "status", "id": m["id"], "ok": True, "availability": "available", "context_size": 8192,
               "locale_supported": {}, "supported_languages": []})
    elif m["type"] == "cancel":
        with lock:
            found = m["id"] in pending
            pending.discard(m["id"])
        if found:
            reply(fail(m["id"], "cancelled"))
    elif m["type"] == "generate":
        generate(m)
while pending:
    time.sleep(0.01)
sys.exit(int(os.environ.get("STUB_EXIT", "0")))
"""


def run_stub(source, **env):
    with TemporaryDirectory() as tmp:
        stub = Path(tmp) / "stub-sidecar"
        stub.write_text(source)
        os.chmod(stub, 0o755)
        out = Path(tmp) / "run.json"
        result = subprocess.run([sys.executable, "-B", str(Path(__file__).with_name("evaluate.py")), "run",
                                 "--bin", str(stub), "--out", str(out)], capture_output=True, text=True,
                                env={**os.environ, **env}, timeout=120)
        return result, json.loads(out.read_text(encoding="utf-8")) if out.exists() else None


def other_checks_pass(checks, exit_code=0, answered=True):
    assert all(p == {"ran": True, "pass": True} for p in checks["probes"].values()), checks["probes"]
    assert checks["all_cases_answered"] is answered and checks["sidecar_exit_code"] == exit_code, checks
    assert not checks["text_in_stderr"] and not checks["aborted"] and not checks["malformed_stdout_lines"], checks


# Everything answered, then exit 7: the exit status alone fails the run.
result, report = run_stub(f"#!{sys.executable}\n" + GOOD_STUB, STUB_EXIT="7")
assert result.returncode == 1 and report["checks"]["ok"] is False, result
other_checks_pass(report["checks"], exit_code=7)

# One case answered ok:false with no error code: that case counts as unanswered and fails the run.
result, report = run_stub(f"#!{sys.executable}\n" + GOOD_STUB, STUB_MALFORMED_ID="en-p01")
assert result.returncode == 1 and report["checks"]["ok"] is False, result
other_checks_pass(report["checks"], answered=False)
assert next(c for c in report["cases"] if c["id"] == "en-p01")["errors"] == ["malformed_reply"] * 3

# A sidecar that dies after the status reply: the run aborts promptly, writes the report and exits 1.
result, report = run_stub("#!/bin/sh\nread line\n"
                          "echo '{\"type\":\"status\",\"id\":\"status\",\"ok\":true,\"availability\":\"available\"}'\n"
                          "exit 3\n")
assert result.returncode == 1, result
assert report["checks"]["aborted"] and report["checks"]["sidecar_exit_code"] == 3, report["checks"]

# Only a well-formed status naming a known unavailable reason, then exit 0, is a skip (the first stub above).
# An unknown availability, a malformed envelope or a nonzero exit gives an aborted report and exit 1.
for status, exit_code in [
    ('{"type":"status","id":"status","ok":true,"availability":"model_sleeping"}', 0),
    ('{"type":"result","id":"status","ok":false,"availability":"apple_intelligence_not_enabled"}', 0),
    ('{"type":"status","id":"status","ok":true,"availability":"apple_intelligence_not_enabled"}', 7),
    ('{"type":"result","id":"status","ok":false,"availability":"model_sleeping"}', 7),  # #129 review reproduction
]:
    result, report = run_stub(f"#!/bin/sh\nread line\necho '{status}'\nexit {exit_code}\n")
    assert result.returncode == 1 and "SKIP" not in result.stdout, (status, exit_code, result)
    assert report["checks"]["ok"] is False and report["checks"]["aborted"], (status, report)
    assert report["checks"]["sidecar_exit_code"] == exit_code, (status, report["checks"])

# A valid unavailable status, then no exit at end of input: with the shutdown timeout lowered to 1 s the
# sidecar is killed, and the report must name the timeout, record no exit status, keep the network samples
# taken before the close, and exit 1. `exec` makes the kill reach the process that holds the pipes.
evaluate.CLOSE_TIMEOUT_S = 1
with TemporaryDirectory() as tmp, redirect_stdout(io.StringIO()) as printed:
    stub = Path(tmp) / "stub-sidecar"
    stub.write_text("#!/bin/sh\nread line\n"
                    "echo '{\"type\":\"status\",\"id\":\"status\",\"ok\":true,\"availability\":\"model_not_ready\"}'\n"
                    "exec sleep 120\n")  # outlasts the default 60 s, so only the lowered timeout can end it
    os.chmod(stub, 0o755)
    out = Path(tmp) / "run.json"
    code = evaluate.run(argparse.Namespace(bin=str(stub), passes=3, out=str(out)))
    report = json.loads(out.read_text(encoding="utf-8"))
assert code == 1 and "SKIP" not in printed.getvalue(), printed.getvalue()
assert report["aborted"] == "unavailable status, then no exit within 1 s at shutdown, killed", report["aborted"]
assert report["sidecar_exit_code"] is None and report["checks"]["sidecar_exit_code"] is None, report["checks"]
assert report["checks"]["ok"] is False and report["network"]["samples"] > 0 and "nettop" in report["network"]
print("ok")
