#!/usr/bin/env python3
"""Generate evidence debt and fixture worklists; never execute CAD or Lisp."""
import argparse
import csv
import io
from pathlib import Path
import runpy

ROOT = Path(__file__).resolve().parents[1]
registry = runpy.run_path(str(ROOT / "scripts/generate-rule-docs.py"))


def tsv(rows):
    out = io.StringIO(newline="")
    csv.writer(out, delimiter="\t", lineterminator="\n").writerows(rows)
    return out.getvalue()


def evidence(rows):
    yield ["id", "sha256", "kind", "rule-suffixes", "obligation", "verification"]
    for row in rows:
        if row["semantic-status"] == "unresolved":
            yield [row["id"], row["sha256"], row["kind"],
                   row["semantic-rule-suffixes"], row["semantic-note"], "unverified"]


def fixtures(rules):
    yield ["id", "rule", "kind", "expected", "facts", "applicability", "parameters", "scenario", "execution"]
    for rule in rules:
        for kind in ("positive", "negative", "unknown"):
            case = rule["test-map"][kind]
            yield [case["id"], rule["id"], kind, case["expect"],
                   ",".join(rule["requires"]), ",".join(rule["applicability"]),
                   ",".join(rule["param-map"]), case["fixture"], "scenario-only"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    with (ROOT / "documentation/alv-spec-review-0.14.87.tsv").open(encoding="utf-8", newline="") as stream:
        rows = list(csv.DictReader(stream, delimiter="\t"))
    if any(row["semantic-status"] == "pending" for row in rows):
        raise SystemExit("Section decisions incomplete")
    _, rules = registry["load_registry"](ROOT / "rules")
    outputs = {
        "rules/spec-evidence-backlog-0.14.87.tsv": tsv(evidence(rows)),
        "tests/rule-fixture-worklist.tsv": tsv(fixtures(rules)),
    }
    for name, content in outputs.items():
        path = ROOT / name
        if args.check:
            if not path.exists() or path.read_text(encoding="utf-8") != content:
                raise SystemExit("Stale generated inventory: " + name)
        else:
            path.write_text(content, encoding="utf-8")


if __name__ == "__main__":
    main()
