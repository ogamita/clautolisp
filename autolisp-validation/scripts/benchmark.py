"""Measure standalone runs. Only independently labelled sites enter the score."""
import argparse
from collections import Counter
import json
from pathlib import Path
import statistics
import subprocess
import time

ROOT = Path(__file__).resolve().parents[1] / "tests" / "bench"


def run(binary, project, repetitions, policy=None):
    cmd = [binary, "--advanced", "--format", "json"]
    if policy:
        cmd.extend(["--config", policy])
    elapsed = []
    previous = None
    for _ in range(repetitions):
        start = time.perf_counter()
        proc = subprocess.run([*cmd, project], capture_output=True, timeout=90)
        elapsed.append(time.perf_counter() - start)
        if proc.returncode not in (0, 1, 2) or not proc.stdout:
            raise RuntimeError(proc.stderr.decode(errors="replace"))
        report = json.loads(proc.stdout)
        if report["exit"] != proc.returncode or (previous and report != previous):
            raise RuntimeError(f"Inconsistent run for {project}")
        previous = report
    print(f"{project.name} {project.parent.name}: {len(report['sources'])} sources, "
          f"{len(report['metrics'])} bodies, {len(report['findings'])} findings, "
          f"exit {report['exit']}, median {statistics.median(elapsed):.3f}s")
    return report


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("binary", type=Path)
    parser.add_argument("projects", nargs="*", type=Path)
    parser.add_argument("--runs", type=int, default=3, choices=range(1, 21))
    args = parser.parse_args()
    labels = json.loads((ROOT / "labels.json").read_text())
    ids = sorted({key for rules in labels.values() for key in rules})
    expected, actual = Counter(), Counter()
    for name, rules in labels.items():
        directory = ROOT / name
        report = run(args.binary.resolve(), directory / "app.alpm", args.runs, directory / "policy.sexp")
        if len(report["sources"]) != 2 or not report["metrics"]:
            raise RuntimeError("Project expansion or analysis failed")
        for rule, lines in rules.items():
            expected.update((rule, name, "app.lsp", line) for line in lines)
        actual.update((f["id"], name, Path(f["path"]).name, f["line"])
                      for f in report["findings"] if f["id"] in ids)
    print("Rule TP FP FN")
    for rule in ids:
        print(rule, *(sum(n for key, n in counts.items() if key[0] == rule)
                      for counts in (actual & expected, actual - expected, expected - actual)))
    for path in args.projects:
        run(args.binary.resolve(), path.resolve(), args.runs)
    if actual != expected:
        raise SystemExit(f"Extra {actual - expected}, missed {expected - actual}")


if __name__ == "__main__":
    main()
