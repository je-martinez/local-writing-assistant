#!/usr/bin/env python3
"""Measure the pinned GGUF models on the synthetic EN/ES set with llama.cpp on macOS.

  benchmark.py run --out results/run-1.json [--models id ...] [--cases N] [--no-bench]
  benchmark.py summary results/run-1.json results/run-2.json [--csv results/summary.csv]
"""

import argparse
from contextlib import contextmanager
import csv
import difflib
import http.client
import json
from pathlib import Path
import platform
import re
import socket
import statistics
import subprocess
import sys
from tempfile import TemporaryDirectory
from time import perf_counter, sleep

HERE = Path(__file__).resolve().parent
CACHE = Path.home() / ".cache/local-writing-assistant/r06"
TOOLS = CACHE / "tools/llama-b12977"
HOST = "127.0.0.1"
# Same loopback-only profile as research/r07-grammar-engines: no network beyond localhost.
LOOPBACK_ONLY = (
    '(version 1) (allow default) (deny network*) '
    '(allow network-bind (local ip "localhost:*")) '
    '(allow network-inbound (local ip "localhost:*")) '
    '(allow network-outbound (remote ip "localhost:*"))'
)
SERVER_ARGS = ["-c", "4096", "-np", "1", "-ngl", "99", "--no-webui", "--offline",
               "--reasoning", "off", "--no-cache-prompt"]
BENCH_ARGS = ["-p", "512", "-n", "128", "-r", "5", "-ngl", "99", "-o", "json"]
SAMPLING = {"temperature": 0, "seed": 42, "max_tokens": 256}
PROMPTS = {
    "correct": "You are a proofreader. Correct grammar, spelling and punctuation errors in "
               "the user's text. Keep its language, meaning and wording otherwise unchanged. "
               "If the text has no errors, return it exactly as it is. Output only the text, "
               "with no explanation.",
    "rewrite": "Rewrite the user's text to be shorter and clearer, in the same language. Keep "
               "the meaning, names, dates and numbers. Output only the rewritten text, with "
               "no explanation.",
}
WARMUP = "This sentence are only used to warm up the model."
STOPWORDS = {
    "en": set("the and is are to of you we it for at on has have be with this that".split()),
    "es": set("el la los las de que y es en un una por para se al del con su".split()),
}


def load_models(ids=None):
    with open(HERE / "models.tsv", encoding="utf-8") as f:
        rows = list(csv.DictReader(f, delimiter="\t"))
    unknown = set(ids or []) - {r["id"] for r in rows}
    if unknown:
        sys.exit(f"unknown model id: {', '.join(sorted(unknown))}")
    return [r for r in rows if not ids or r["id"] in ids]


def load_cases(limit=None):
    lines = (HERE / "eval/cases.jsonl").read_text(encoding="utf-8").splitlines()
    return [json.loads(line) for line in lines if line.strip()][:limit]


def normalize(text):
    text = " ".join(text.split())
    if len(text) > 1 and text[0] + text[-1] in ('""', "“”", "«»", "''"):
        text = text[1:-1].strip()
    return text


def lang_of(text):
    words = re.findall(r"[a-záéíóúñü]+", text.lower())
    en, es = (sum(w in STOPWORDS[k] for w in words) for k in ("en", "es"))
    return "en" if en > es else "es" if es > en else "?"


def similarity(output, references):
    return max(difflib.SequenceMatcher(None, output, r).ratio() for r in references)


def score(case, output):
    out, src = normalize(output), normalize(case["input"])
    refs = [normalize(r) for r in case["references"]]
    if case["kind"] == "error":
        return {"exact": out in refs, "missed": out == src, "similarity": similarity(out, refs)}
    if case["kind"] == "clean":
        return {"changed": out != src}
    keep = all(k.lower() in out.lower() for k in case["keep"])
    shorter = 0 < len(out) < len(src)
    same_lang = lang_of(out) == case["lang"]
    return {"keep": keep, "shorter": shorter, "same_lang": same_lang,
            "ok": keep and shorter and same_lang, "similarity": similarity(out, refs)}


def parse_time_stats(text):
    """Read `/usr/bin/time -l` output (macOS, values in bytes)."""
    def grab(label):
        m = re.search(rf"(\d+)\s+{label}", text)
        return int(m.group(1)) if m else None
    return {"max_rss_bytes": grab("maximum resident set size"),
            "peak_footprint_bytes": grab("peak memory footprint")}


def free_port():
    with socket.socket() as s:
        s.bind((HOST, 0))
        return s.getsockname()[1]


def sandboxed(cmd):
    return ["sandbox-exec", "-p", LOOPBACK_ONLY, *cmd]


@contextmanager
def server(model_path, stats):
    """Run llama-server on 127.0.0.1 under /usr/bin/time; fill `stats` when it stops."""
    port = free_port()
    with TemporaryDirectory() as tmp:
        time_file, log_file = Path(tmp, "time.txt"), Path(tmp, "server.log")
        cmd = ["/usr/bin/time", "-l", "-o", str(time_file), str(TOOLS / "llama-server"),
               "-m", str(model_path), "--host", HOST, "--port", str(port), *SERVER_ARGS]
        start = perf_counter()
        with open(log_file, "w") as log:
            proc = subprocess.Popen(sandboxed(cmd), stdout=log, stderr=subprocess.STDOUT)
        try:
            while request(port, "GET", "/health")[0] != 200:
                if proc.poll() is not None or perf_counter() - start > 600:
                    raise RuntimeError("llama-server failed to start:\n"
                                       + log_file.read_text(errors="replace")[-2000:])
                sleep(0.25)
            stats["load_s"] = round(perf_counter() - start, 2)
            yield port
        finally:
            # /usr/bin/time does not forward signals: stop its child, the server.
            subprocess.run(["pkill", "-TERM", "-P", str(proc.pid)], check=False)
            proc.wait(timeout=60)
            if time_file.exists():
                stats.update(parse_time_stats(time_file.read_text()))


def request(port, method, path, body=None):
    conn = http.client.HTTPConnection(HOST, port, timeout=300)
    try:
        conn.request(method, path, body=json.dumps(body) if body else None,
                     headers={"Content-Type": "application/json"})
        resp = conn.getresponse()
        return resp.status, resp.read()
    except OSError:
        return None, b""
    finally:
        conn.close()


def chat(port, system, text):
    """Stream one chat completion; return the text, client timings and server timings."""
    body = {"messages": [{"role": "system", "content": system}, {"role": "user", "content": text}],
            "stream": True, **SAMPLING}
    conn = http.client.HTTPConnection(HOST, port, timeout=300)
    start = perf_counter()
    ttft, parts, timings = None, [], {}
    try:
        conn.request("POST", "/v1/chat/completions", body=json.dumps(body),
                     headers={"Content-Type": "application/json"})
        resp = conn.getresponse()
        if resp.status != 200:
            raise RuntimeError(f"HTTP {resp.status}")
        while line := resp.readline():
            if not line.startswith(b"data: ") or line.strip() == b"data: [DONE]":
                continue
            chunk = json.loads(line[6:])
            timings = chunk.get("timings", timings)
            for choice in chunk.get("choices", []):
                piece = choice.get("delta", {}).get("content") or ""
                if piece and ttft is None:
                    ttft = perf_counter() - start
                parts.append(piece)
    finally:
        conn.close()
    total = perf_counter() - start
    return "".join(parts), {
        "ttft_ms": round(ttft * 1000, 1) if ttft is not None else None,
        "total_ms": round(total * 1000, 1),
        "prompt_n": timings.get("prompt_n"),
        "prompt_tps": round(timings.get("prompt_per_second", 0), 1),
        "predicted_n": timings.get("predicted_n"),
        "gen_tps": round(timings.get("predicted_per_second", 0), 1),
    }


def bench(model_path):
    out = subprocess.run(sandboxed([str(TOOLS / "llama-bench"), "-m", str(model_path), *BENCH_ARGS]),
                         capture_output=True, text=True, check=True).stdout
    result = {}
    for row in json.loads(out):
        name = f"pp{row['n_prompt']}" if row["n_gen"] == 0 else f"tg{row['n_gen']}"
        result[name] = {"avg_ts": round(row["avg_ts"], 2), "stddev_ts": round(row["stddev_ts"], 2)}
    return result


def p95(values):
    return statistics.quantiles(values, n=20, method="inclusive")[18] if len(values) > 1 else values[0]


def aggregate(cases):
    quality = {}
    for lang in sorted({c["lang"] for c in cases}):
        mine = [c for c in cases if c["lang"] == lang]
        err = [c for c in mine if c["kind"] == "error"]
        clean = [c for c in mine if c["kind"] == "clean"]
        rew = [c for c in mine if c["kind"] == "rewrite"]
        quality[lang] = {
            "correct_exact": sum(c["exact"] for c in err), "correct_total": len(err),
            "correct_missed": sum(c["missed"] for c in err),
            "correct_similarity": round(statistics.mean(c["similarity"] for c in err), 3) if err else None,
            "false_changes": sum(c["changed"] for c in clean), "clean_total": len(clean),
            "rewrite_ok": sum(c["ok"] for c in rew), "rewrite_total": len(rew),
        }
    ttft = [c["ttft_ms"] for c in cases if c["ttft_ms"] is not None]
    total = [c["total_ms"] for c in cases]
    latency = {
        "ttft_ms_median": statistics.median(ttft) if ttft else None,
        "ttft_ms_p95": p95(ttft) if ttft else None,
        "total_ms_median": statistics.median(total),
        "total_ms_p95": p95(total),
        "prompt_tps_median": statistics.median(c["prompt_tps"] for c in cases),
        "gen_tps_median": statistics.median(c["gen_tps"] for c in cases),
    }
    return quality, {k: v if v is None else round(v, 1) for k, v in latency.items()}


def environment():
    def sh(*cmd):
        done = subprocess.run(cmd, capture_output=True, text=True)
        return (done.stdout + done.stderr).strip()
    version = sh(str(TOOLS / "llama-server"), "--version") or ""
    return {
        "chip": sh("sysctl", "-n", "machdep.cpu.brand_string"),
        "memory_gb": round(int(sh("sysctl", "-n", "hw.memsize")) / 2**30),
        "os": f"macOS {platform.mac_ver()[0]} ({sh('sw_vers', '-buildVersion')})",
        "llama_cpp": next((l for l in version.splitlines() if l.startswith("version")), ""),
        "server_args": SERVER_ARGS, "bench_args": BENCH_ARGS, "sampling": SAMPLING,
    }


def run(args):
    cases = load_cases(args.cases)
    report = {"environment": environment(), "models": []}
    for model in load_models(args.models):
        path = CACHE / "models" / model["file"]
        if not path.exists():
            sys.exit(f"missing {model['file']}: run ./install.sh {model['id']}")
        print(f"[{model['id']}]", file=sys.stderr)
        entry = {k: model[k] for k in ("id", "family", "tier", "repo", "revision", "file",
                                       "bytes", "sha256", "quant", "license")}
        if not args.no_bench:
            entry["bench"] = bench(path)
        stats, results = {}, []
        with server(path, stats) as port:
            chat(port, PROMPTS["correct"], WARMUP)
            for case in cases:
                output, timing = chat(port, PROMPTS[case["task"]], case["input"])
                results.append({"id": case["id"], "lang": case["lang"], "kind": case["kind"],
                                "output": output, **timing, **score(case, output)})
        entry["quality"], entry["latency"] = aggregate(results)
        entry["memory"] = stats
        entry["cases"] = results
        report["models"].append(entry)
        print(json.dumps({"quality": entry["quality"], "latency": entry["latency"],
                          "memory": stats, "bench": entry.get("bench")}), file=sys.stderr)
    Path(args.out).parent.mkdir(parents=True, exist_ok=True)
    Path(args.out).write_text(json.dumps(report, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")


def flat(entry):
    q, lat, mem, b = entry["quality"], entry["latency"], entry["memory"], entry.get("bench", {})
    row = {"model": entry["id"], "quant": entry["quant"], "file_gb": round(int(entry["bytes"]) / 1e9, 2)}
    for lang in (k for k in ("en", "es") if k in q):
        row[f"{lang}_exact"] = f"{q[lang]['correct_exact']}/{q[lang]['correct_total']}"
        row[f"{lang}_false_changes"] = f"{q[lang]['false_changes']}/{q[lang]['clean_total']}"
        row[f"{lang}_rewrite_ok"] = f"{q[lang]['rewrite_ok']}/{q[lang]['rewrite_total']}"
    row.update({k: lat[k] for k in ("ttft_ms_median", "ttft_ms_p95", "total_ms_median",
                                     "total_ms_p95", "prompt_tps_median", "gen_tps_median")})
    row["pp512_ts"] = b.get("pp512", {}).get("avg_ts")
    row["tg128_ts"] = b.get("tg128", {}).get("avg_ts")
    row["load_s"] = mem.get("load_s")
    row["max_rss_gb"] = round(mem["max_rss_bytes"] / 1e9, 2) if mem.get("max_rss_bytes") else None
    row["peak_footprint_gb"] = (round(mem["peak_footprint_bytes"] / 1e9, 2)
                                if mem.get("peak_footprint_bytes") else None)
    return row


def summary(args):
    runs = [json.loads(Path(p).read_text(encoding="utf-8")) for p in args.runs]
    rows = []
    for i, report in enumerate(runs, 1):
        for entry in report["models"]:
            rows.append({"run": i, **flat(entry)})
    # Variation between the first two runs: relative difference of each numeric metric,
    # and how many outputs changed (greedy decoding should repeat them).
    if len(runs) >= 2:
        first = {e["id"]: e for e in runs[0]["models"]}
        for entry in runs[1]["models"]:
            a, b = flat(first[entry["id"]]), flat(entry)
            var = {"run": "diff%", "model": entry["id"]}
            for k, v in b.items():
                if isinstance(v, (int, float)) and isinstance(a.get(k), (int, float)) and k != "file_gb":
                    mean = (a[k] + v) / 2
                    var[k] = round(abs(a[k] - v) / mean * 100, 1) if mean else 0.0
            outputs = {c["id"]: c["output"] for c in first[entry["id"]]["cases"]}
            var["outputs_changed"] = sum(outputs.get(c["id"]) != c["output"] for c in entry["cases"])
            rows.append(var)
    fields = list(dict.fromkeys(k for r in rows for k in r))
    print("| " + " | ".join(fields) + " |")
    print("|" + "---|" * len(fields))
    for r in rows:
        print("| " + " | ".join(str(r.get(k, "")) for k in fields) + " |")
    if args.csv:
        with open(args.csv, "w", newline="", encoding="utf-8") as f:
            writer = csv.DictWriter(f, fieldnames=fields, lineterminator="\n")
            writer.writeheader()
            writer.writerows(rows)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    p_run = sub.add_parser("run")
    p_run.add_argument("--out", required=True)
    p_run.add_argument("--models", nargs="*")
    p_run.add_argument("--cases", type=int, help="use only the first N cases (smoke test)")
    p_run.add_argument("--no-bench", action="store_true", help="skip llama-bench")
    p_sum = sub.add_parser("summary")
    p_sum.add_argument("runs", nargs="+")
    p_sum.add_argument("--csv")
    args = parser.parse_args()
    run(args) if args.command == "run" else summary(args)


if __name__ == "__main__":
    main()
