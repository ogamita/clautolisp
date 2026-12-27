#!/usr/bin/env python3
"""Source-linked command evidence and candidate fixtures; never a prompt automaton."""
import argparse
import csv
import hashlib
import importlib.util
import io
from pathlib import Path
import re

HERE = Path(__file__).resolve().parent
s = importlib.util.spec_from_file_location("alv_command_review", HERE / "review-spec.py")
review = importlib.util.module_from_spec(s)
s.loader.exec_module(review)
CAT = ("source-id", "source-sha256", "command", "aliases", "category",
       "autocad-documentation", "bricscad-documentation", "native-observations",
       "cador-effect-status", "cador-evidence", "compatibility", "options",
       "argument-sequence", "prompt-samples", "description")
CASE = ("case-id", "command", "rule-suffix", "status", "target-condition",
        "positive", "negative", "unknown", "source-sha256")

def flat(s):
    return " ".join(s.split())

def entries(text):
    lines = text.splitlines(keepends=True)
    records = list(review.inventory(text))
    seen = set()
    for i, r in enumerate(records):
        if r["kind"] != "command-entry":
            continue
        block = "".join(lines[r["line"]-1:records[i+1]["line"]-1 if i+1 < len(records) else len(lines)])
        if hashlib.sha256(block.encode()).hexdigest() != r["sha256"]:
            raise ValueError("Source digest mismatch: " + r["id"])
        f = review.sections(block)
        name = r["heading"].split(": ", 1)[1]
        if name in seen or f.get("Name") != name:
            raise ValueError("Duplicate or mismatched command: " + name)
        seen.add(name)
        av = f["Availability"].splitlines()
        native = [x for x in av if not x.startswith("- clautolisp:") and "(measured " in x]
        docs = {}
        for vendor in ("AutoCAD", "BricsCAD"):
            evidence = [x for x in av if x.startswith("- " + vendor) and "(measured " not in x]
            docs[vendor] = " | ".join(evidence)
        host = [x for x in av if x.startswith("- clautolisp:")]
        if len(host) != 1:
            raise ValueError("Missing or repeated cador evidence: " + name)
        raw = host[0]
        if raw.startswith("- clautolisp: Not yet implemented:"):
            status = "not-implemented"
        elif raw.startswith("- clautolisp: Recognised by the cador host as a model-only no-op"):
            status = "model-no-op"
        elif raw.startswith("- clautolisp: Implemented in the cador host"):
            status = "implemented-listed"
        else:
            status = "review-required"
        prompts = [k for k in f if k.startswith("Tested Behaviour")]
        yield (r["id"], r["sha256"], name, flat(f["Aliases"]), flat(f["Category"]),
               docs["AutoCAD"], docs["BricsCAD"], " | ".join(native), status, raw,
               flat(f["Compatibility"]), flat(f["Options"]), flat(f["Argument Sequence"]),
               " | ".join(prompts), flat(f["Description"]))

def cases(rows):
    for r in rows:
        _, sha, name, *rest = r
        status = r[8]
        if status not in ("not-implemented", "model-no-op"):
            continue
        rule = "CMD-020" if status == "not-implemented" else "CMD-021"
        effect = "required modeled effect cannot be executed" if status == "not-implemented" else "relied-upon effect is a model-only no-op"
        yield (name+":"+rule, name, rule, "draft-target-contract-required",
               "Pinned cador target/version confirms "+status+" and an explicit effect obligation; native availability is independent",
               'Reachable (command "_'+name+'" ...) with verified native dispatch and valid arguments as applicable; '+effect,
               'Same operation on a verified target implementing the required effect, or explicit test/log-only intent accepting no modeled effect',
               'Same command with unknown dispatch, target implementation or effect obligation; no confirmed diagnostic',
               sha)

def render(header, rows):
    stream = io.StringIO(newline="")
    w = csv.writer(stream, delimiter="\t", lineterminator="\n")
    w.writerow(header)
    w.writerows(rows)
    return stream.getvalue()

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("spec", type=Path)
    p.add_argument("--catalogue", type=Path, required=True)
    p.add_argument("--cases", type=Path, required=True)
    p.add_argument("--check", action="store_true")
    args = p.parse_args()
    rows = list(entries(args.spec.read_text()))
    outputs = [(args.catalogue, render(CAT, rows)), (args.cases, render(CASE, cases(rows)))]
    for path, data in outputs:
        if args.check:
            if not path.exists() or path.read_bytes() != data.encode():
                p.error("Stale generated file: " + str(path))
        else:
            path.write_bytes(data.encode())
    print(f"{len(rows)} command evidence records; {sum(1 for _ in cases(rows))} candidate effect scenarios")
if __name__ == "__main__":
    main()
