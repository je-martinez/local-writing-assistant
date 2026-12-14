#!/usr/bin/env python3
"""Self-checks for the evaluation scoring. No model or sidecar needed."""

import json
import os
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

from evaluate import lang_of, late_model_calls, load_cases, normalize, p95, score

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
                         "fm-sidecar req=7 event=late ms=512 code=cancelled\n"]) == [
    {"req": 7, "code": "cancelled", "model_call_ms": 512, "after_reply_ms": 2}]

cases = load_cases()
assert len(cases) == 20 and len({c["id"] for c in cases}) == 20
for lang in ("en", "es"):
    assert sum(c["lang"] == lang for c in cases) == 10
for case in cases:
    if case["kind"] == "error":
        assert not score(case, case["input"]), case["id"]  # the seeded error must count as a miss
        assert all(score(case, ref) for ref in case["references"]), case["id"]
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
print("ok")
