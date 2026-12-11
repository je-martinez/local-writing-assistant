#!/usr/bin/env python3
"""Measure the pinned engines on the checked-in synthetic corpus on macOS."""

import argparse
from collections import Counter
from contextlib import contextmanager
from dataclasses import dataclass
import http.client
import json
import os
from pathlib import Path
import platform
import re
import socket
from statistics import median
import subprocess
import sys
from tempfile import TemporaryDirectory
from time import perf_counter, sleep
from urllib.parse import urlencode


HERE = Path(__file__).resolve().parent
CACHE = Path.home() / ".cache/local-writing-assistant/r07"
HARPER = CACHE / "harper/bin/harper-cli"
LT = CACHE / "LanguageTool-6.6"
LT_ARCHIVE = CACHE / "LanguageTool-6.6.zip"
ROUNDS = 5
BATCHES = 4
HOST = "127.0.0.1"
LOOPBACK_ONLY = (
    '(version 1) (allow default) (deny network*) '
    '(allow network-bind (local ip "localhost:*")) '
    '(allow network-inbound (local ip "localhost:*")) '
    '(allow network-outbound (remote ip "localhost:*"))'
)


@dataclass(frozen=True)
class Match:
    rule: str
    start: int
    end: int
    suggestions: list[str]


def load_cases(language):
    lines = (HERE / "corpus" / f"{language}.jsonl").read_text(encoding="utf-8")
    cases = [json.loads(line) for line in lines.splitlines()]
    ids = set()
    for case in cases:
        if case["id"] in ids:
            raise ValueError(f"Duplicate ID {case['id']}")
        ids.add(case["id"])
        if "category" in case and case["text"].count(case["target"]) != 1:
            raise ValueError(f"Expected one target in {case['id']}")
    return cases


def score(cases, matches_by_case):
    counts = Counter(correct=0, flagged_correct=0, alerts_on_correct=0)
    by_category = {}
    details = {}
    for case, matches in zip(cases, matches_by_case, strict=True):
        detail = {"rules": [match.rule for match in matches]}
        details[case["id"]] = detail
        if "category" not in case:
            counts["correct"] += 1
            counts["flagged_correct"] += bool(matches)
            counts["alerts_on_correct"] += len(matches)
            continue
        text, target = case["text"], case["target"]
        start = text.index(target)
        end = start + len(target)
        corrected = text[:start] + case["replacement"] + text[end:]
        overlaps = [
            m for m in matches
            if (m.start < end and start < m.end)
            or (m.start == m.end and start <= m.start <= end)
        ]
        repair = any(
            text[:m.start] + suggestion + text[m.end:] == corrected
            for m in overlaps for suggestion in m.suggestions
        )
        category = case["category"]
        totals = by_category.setdefault(category, Counter(seeded=0, overlap=0, repair=0))
        totals.update(seeded=1, overlap=bool(overlaps), repair=repair)
        detail.update(category=category, overlap=bool(overlaps), repair=repair)
    return {
        "correct": dict(counts),
        "seeded": dict(sum(by_category.values(), Counter())),
        "categories": {name: dict(totals) for name, totals in by_category.items()},
        "cases": details,
    }


def elapsed_ms(start):
    return (perf_counter() - start) * 1000


def timings(samples):
    return {
        "median_ms": round(median(samples), 3),
        "samples_ms": [round(sample, 3) for sample in samples],
    }


def harper_suggestion(suggestion):
    if suggestion == "Remove error":
        return ""
    if suggestion.startswith("Replace with: \u201c") and suggestion.endswith("\u201d"):
        return suggestion[len("Replace with: \u201c"):-1]
    return suggestion


def harper_check(paths, scratch):
    command = [
        "/usr/bin/time", "-l", "/usr/bin/sandbox-exec", "-p",
        '(version 1) (allow default) (deny network*)', str(HARPER),
        "--no-color", "lint", "--format", "json", "--quiet", "--no-parallel",
        "--dialect", "us", "--user-dict-path", str(scratch / "no-user-dict"),
        "--file-dict-path", str(scratch / "no-file-dicts"),
        *map(str, paths),
    ]
    start = perf_counter()
    result = subprocess.run(command, capture_output=True, text=True, timeout=60)
    elapsed = elapsed_ms(start)
    if result.returncode and "Error: Lints were found" not in result.stderr:
        raise RuntimeError(f"Harper failed with exit {result.returncode}")
    outputs = json.loads(result.stdout)
    if [Path(item["file"]).name for item in outputs] != [path.name for path in paths]:
        raise RuntimeError("Unexpected Harper output ordering")
    if any("error" in item for item in outputs):
        raise RuntimeError("Harper reported a per-input error")
    rss = re.search(r"(?m)^\s*(\d+)\s+maximum resident set size$", result.stderr)
    if not rss:
        raise RuntimeError("Missing macOS time peak RSS measurement")
    matches = [
        [
            Match(lint["rule"], lint["span"]["char_start"], lint["span"]["char_end"],
                  [harper_suggestion(s) for s in lint["suggestions"]])
            for lint in item["lints"]
        ]
        for item in outputs
    ]
    return matches, elapsed, int(rss[1])


def measure_harper(cases, scratch):
    paths = []
    for case in cases:
        path = scratch / f"{case['id']}.txt"
        path.write_text(case["text"], encoding="utf-8")
        paths.append(path)
    document = scratch / "document.txt"
    document.write_text(" ".join(case["text"] for case in cases), encoding="utf-8")
    _, cold, peak = harper_check(paths[:1], scratch)
    quality, _, rss = harper_check(paths, scratch)
    peak = max(peak, rss)
    measured = {}
    for name, batch in {"sentence": paths * BATCHES, "document": [document] * 16}.items():
        samples = []
        for _ in range(ROUNDS):
            _, elapsed, rss = harper_check(batch, scratch)
            samples.append(elapsed / len(batch))
            peak = max(peak, rss)
        measured[name] = timings(samples)
    return {
        "cold_first_check_ms": round(cold, 3),
        "warm": measured,
        "peak_rss_bytes": peak,
        "quality": score(cases, quality),
    }


def stop_server(process):
    process.terminate()
    deadline = perf_counter() + 5
    while perf_counter() < deadline:
        pid, status, usage = os.wait4(process.pid, os.WNOHANG)
        if pid:
            break
        sleep(0.02)
    else:
        process.kill()
        _, status, usage = os.wait4(process.pid, 0)
    process.returncode = os.waitstatus_to_exitcode(status)
    return usage.ru_maxrss


@contextmanager
def local_server(java):
    with socket.socket() as sock:
        sock.bind((HOST, 0))
        port = sock.getsockname()[1]
    command = [
        "/usr/bin/sandbox-exec", "-p", LOOPBACK_ONLY, java,
        "-Djava.net.preferIPv4Stack=true", "-cp", "languagetool-server.jar",
        "org.languagetool.server.HTTPServer", "--port", str(port),
    ]
    start = perf_counter()
    process = subprocess.Popen(
        command, cwd=LT, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL
    )
    measurements = {}
    try:
        while True:
            if process.poll() is not None:
                raise RuntimeError(f"LanguageTool exited with status {process.returncode}")
            try:
                with socket.create_connection((HOST, port), timeout=0.2):
                    break
            except OSError:
                if elapsed_ms(start) > 60_000:
                    raise RuntimeError("LanguageTool did not listen on loopback within 60 s")
                sleep(0.02)
        yield port, start, measurements
    finally:
        if process.returncode is None:
            measurements["peak_rss_bytes"] = stop_server(process)


def request(port, endpoint, fields=None):
    # Direct TCP connection with a fixed numeric address. No proxy or redirects.
    connection = http.client.HTTPConnection(HOST, port, timeout=60)
    try:
        if fields is None:
            connection.request("GET", endpoint)
        else:
            connection.request(
                "POST", endpoint, urlencode(fields),
                {"Content-Type": "application/x-www-form-urlencoded"},
            )
        reply = connection.getresponse()
        if reply.status != 200:
            raise RuntimeError(f"LanguageTool {endpoint} returned HTTP {reply.status}")
        return json.load(reply)
    finally:
        connection.close()


def check_lt(port, language, text):
    response = request(port, "/v2/check", {"language": language, "text": text})
    if response["warnings"]["incompleteResults"]:
        raise RuntimeError("LanguageTool returned incomplete results")
    return response


def lt_matches(text, response):
    # Java offsets count UTF-16 code units. The scorer uses Python code points.
    characters = {0: 0}
    units = 0
    for index, char in enumerate(text, start=1):
        units += 1 + (ord(char) > 0xFFFF)
        characters[units] = index
    return [
        Match(match["rule"]["id"], characters[match["offset"]],
              characters[match["offset"] + match["length"]],
              [replacement["value"] for replacement in match["replacements"]])
        for match in response["matches"]
    ]


def measure_lt(java, language, cases):
    texts = [case["text"] for case in cases]
    document = " ".join(texts)
    with local_server(java) as (port, start, measurement):
        cold = check_lt(port, language, texts[0])
        measurement["cold_first_check_ms"] = round(elapsed_ms(start), 3)
        software = cold["software"]
        if software["version"] != "6.6" or software["premium"]:
            raise RuntimeError("Expected standalone, non-premium LanguageTool 6.6")
        languages = sorted({item["longCode"] for item in request(port, "/v2/languages")})
        quality = [lt_matches(text, check_lt(port, language, text)) for text in texts]
        check_lt(port, language, document)
        samples = {"sentence": [], "document": []}
        for _ in range(ROUNDS):
            for text in texts:
                start = perf_counter()
                check_lt(port, language, text)
                samples["sentence"].append(elapsed_ms(start))
            for _ in range(2):
                start = perf_counter()
                check_lt(port, language, document)
                samples["document"].append(elapsed_ms(start))
    measurement.update(
        warm={name: timings(values) for name, values in samples.items()},
        quality=score(cases, quality),
    )
    return software, languages, measurement


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if platform.system() != "Darwin":
        parser.error("This benchmark uses macOS sandboxing and RSS units.")
    java = os.environ.get("R07_JAVA", "java")
    version = subprocess.check_output([HARPER, "--version"], text=True).strip()
    if version != "harper-cli 3.4.0":
        raise RuntimeError("Expected harper-cli 3.4.0")
    java_version = subprocess.check_output([java, "-version"], stderr=subprocess.STDOUT, text=True)
    suites = {language: load_cases(language) for language in ("en-US", "es")}
    with TemporaryDirectory(prefix="r07-") as directory:
        harper = measure_harper(suites["en-US"], Path(directory))
    software, languages, english = measure_lt(java, "en-US", suites["en-US"])
    _, _, spanish = measure_lt(java, "es", suites["es"])
    results = {
        "environment": {
            "macos": platform.mac_ver()[0],
            "architecture": platform.machine(),
            "python": platform.python_version(),
            "java": java_version.splitlines(),
        },
        "harper": {
            "version": version,
            "language_coverage": ["en-AU", "en-CA", "en-GB", "en-NZ", "en-US"],
            "installed_bytes": HARPER.stat().st_size,
            "en-US": harper,
        },
        "languagetool": {
            "version": software["version"],
            "build_date": software["buildDate"],
            "language_coverage": languages,
            "installed_bytes": sum(p.stat().st_size for p in LT.rglob("*") if p.is_file()),
            "archive_bytes": LT_ARCHIVE.stat().st_size,
            "en-US": english,
            "es": spanish,
        },
    }
    args.output.write_text(json.dumps(results, indent=2) + "\n", encoding="utf-8")
    for engine, suite in (("Harper/en-US", harper), ("LanguageTool/en-US", english),
                          ("LanguageTool/es", spanish)):
        quality = suite["quality"]
        correct, seeded = quality["correct"], quality["seeded"]
        print(f"{engine} flagged {correct['flagged_correct']}/{correct['correct']} correct, "
              f"overlap {seeded['overlap']}/{seeded['seeded']}, "
              f"repair {seeded['repair']}/{seeded['seeded']}")
    print(f"Saved {args.output.name}")


if __name__ == "__main__":
    sys.exit(main())
