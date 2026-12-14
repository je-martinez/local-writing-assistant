#!/usr/bin/env python3
"""Self-checks for the evaluation scoring. No model or sidecar needed."""

import os
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

from evaluate import lang_of, load_cases, normalize, p95, score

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
print("ok")
