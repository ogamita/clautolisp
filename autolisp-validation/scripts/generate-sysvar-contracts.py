#!/usr/bin/env python3
"""Extract evidence-bearing sysvar draft contracts and additional scenarios.

The catalogue is not a verified target database: aggregate source fields,
vendor divergence summaries and presence statements have separate provenance.
No CAD runtime or input Lisp is executed. Do not infer historical availability
from "AutoCAD all", numeric width from "short", or bitmask membership from a
range. Tests are per-predicate scenario contracts requiring target evidence.
"""
import argparse
import collections
import csv
import hashlib
import importlib.util
import io
from pathlib import Path
import re
import sys
import json

HERE = Path(__file__).resolve().parent
def load_tool(name, path):
    s = importlib.util.spec_from_file_location(name, path)
    m = importlib.util.module_from_spec(s)
    s.loader.exec_module(m)
    return m

review = load_tool("alv_review_sysvar", HERE / "review-spec.py")
CAT_HEADER = ("source-id", "source-sha256", "variable", "aggregate-type", "aggregate-read-only",
              "aggregate-scope", "aggregate-default", "kind", "interval-low", "interval-high",
              "bit-coded-label", "native-autocad", "native-bricscad", "compatibility-evidence",
              "divergence-axes", "evidence-flags", "read-written-by", "description")
CASE_HEADER = ("case-id", "variable", "rule-suffix", "predicate", "status", "target-condition",
               "positive", "negative", "unknown", "source-sha256")
TYP = re.compile(r"(short integer|integer|real|string|2D point|3D point)( \(bit-coded\))?(?:, range (-?\d+) (?:to (-?\d+)|or greater))?", re.I)
AXES = ("type", "default", "read-only", "saved-in")
def flat(s):
    return " ".join(s.split())
def presence(c):
    # Only the exact stock statements are normalized; custom evidence remains raw.
    first = c.splitlines()[0] if c else ""
    if first == "AutoCAD and BricsCAD. AutoCAD all; BricsCAD V20+.":
        return "listed", "listed"
    if first == "AutoCAD only. AutoCAD all; BricsCAD: not present.":
        return "listed", "absent-listed"
    if first == "BricsCAD only. AutoCAD: not present; BricsCAD V20+.":
        return "absent-listed", "listed"
    if first.startswith("clautolisp extension;"):
        # Extension availability in an emulated dialect is not native availability.
        return "absent-listed", "absent-listed"
    return "review-required", "review-required"

def entries(text):
    lines = text.splitlines(keepends=True)
    records = list(review.inventory(text))
    seen = set()
    for i, record in enumerate(records):
        if record["kind"] != "system-variable-entry":
            continue
        block = "".join(lines[record["line"]-1:records[i+1]["line"]-1 if i+1 < len(records) else len(lines)])
        assert hashlib.sha256(block.encode("utf-8")).hexdigest() == record["sha256"]
        f = review.sections(block)
        name = record["heading"].split(": ", 1)[1]
        required = ("Name", "Type", "Read-Only", "Scope", "Default", "Description", "Compatibility")
        if not all(key in f for key in required) or f["Name"] != name or name in seen:
            raise ValueError("Invalid or duplicate sysvar section: " + name)
        seen.add(name)
        if f["Read-Only"] not in ("yes", "no"):
            raise ValueError("Unexpected read-only field: " + name)
        typ = f["Type"]
        m = TYP.fullmatch(typ)
        kind, bit, low, high = m.groups() if m else ("unknown", None, None, None)
        if low is not None and high is not None and int(low) > int(high):
            raise ValueError("Invalid interval: " + name)
        c = f["Compatibility"]
        ac, bc = presence(c)
        axes = tuple(a for a in AXES if re.search(r"(?:Divergence: |; )"+a+r" AutoCAD ", c))
        flags = []
        if m is None: flags.append("unparsed-type")
        if ac == "review-required": flags.append("nonstandard-compatibility")
        if axes: flags.append("vendor-divergence")
        if bit: flags.append("bit-label-not-mask")
        if f["Read-Only"] == "no" and re.search(r"(?i)\bread[- ]only\b", f["Description"]):
            flags.append("read-only-prose-conflict-review")
        if any(k in f for k in ("Measured", "Tested Behaviour", "clautolisp")):
            flags.append("additional-behavior-evidence")
        default = f["Default"]
        if low is not None and re.fullmatch(r"-?\d+(?:\.\d+)?", default):
            from decimal import Decimal
            if Decimal(default) < int(low) or (high is not None and Decimal(default) > int(high)):
                flags.append("aggregate-default-outside-interval")
        # A stock vendor list is not a version/platform proof. Always keep raw fields.
        yield dict(id=record["id"], sha=record["sha256"], name=name, f=f, kind=kind.lower(),
                   bit=bool(bit), low=low or "", high=high or "", ac=ac, bc=bc,
                   axes=axes, flags=flags)

def catalogue_rows(es):
    for e in es:
        f=e["f"]
        yield (e["id"], e["sha"], e["name"], f["Type"], f["Read-Only"], flat(f["Scope"]),
               flat(f["Default"]), e["kind"], e["low"], e["high"], "yes" if e["bit"] else "no",
               e["ac"], e["bc"], flat(f["Compatibility"]), ",".join(e["axes"]),
               ",".join(e["flags"]), flat(f.get("Read/Written By","")), flat(f["Description"]))

def cases(es):
    for e in es:
        n, f, sha=e["name"], e["f"], e["sha"]
        quoted='"'+n+'"'
        read=f'(getvar {quoted})'
        write=lambda value:f'(setvar {quoted} {value})'
        def row(rule, pred, condition, pos, neg, unknown):
            return (n+"-"+rule+"-"+pred, n, rule, pred, "draft-target-contract-required",
                    condition, pos, neg, unknown, sha)
        # Native-only availability test. Negative guard uses abstract branch facts
        # rather than inventing a portable sysvar-exists operator.
        for product,listed in (("autocad",e["ac"]),("bricscad",e["bc"])):
            if listed=="absent-listed":
                yield row("CAD-002",product+"-absent",
                          "Verified native "+product+" version/platform: variable absent; distinguish clautolisp emulation",
                          read+" reachable", read+" unreachable on absent target (guard proven false)",
                          read+" with target availability unknown")
        # The older draft interval/read-only suite retains its identity.
        # Add separate argument-kind cases, no duplicate range on integral closed intervals.
        if f["Read-Only"]=="no" and e["kind"]!="unknown" and "read-only" not in e["axes"] and "type" not in e["axes"] and "read-only-prose-conflict-review" not in e["flags"]:
            # Wrong kind deliberately not a conversion-like numeric string. Native
            # rejection still must be established, not inferred from the aggregate type.
            wrong="'(a . b)" if e["kind"]!="2d point" and e["kind"]!="3d point" else '"not-a-point"'
            yield row("CAD-103","kind",
                      "Verified writable target and rejected argument kind; aggregate declared "+e["kind"],
                      write(wrong), write(read)+" with verified valid returned value",
                      write(wrong)+" but target coercion or writability unknown")
        if (f["Read-Only"]=="no" and "read-only" not in e["axes"] and "type" not in e["axes"]
                and e["low"] and (e["kind"]=="real" or not e["high"])
                and "aggregate-default-outside-interval" not in e["flags"]):
            low=int(e["low"])
            if low>-2147483648:
                outside=str(low-1)+(".0" if e["kind"]=="real" else "")
                inside=str(low)+(".0" if e["kind"]=="real" else "")
                yield row("CAD-103","lower-bound",
                          "Verified target interval and exact representative values, no coercion changing membership",
                          write(outside), write(inside),
                          write(outside)+" but lower bound unknown")
        # These are conditional scenarios, not automatic conclusions from spelling
        # differences such as 0.0000 vs 0.0. Precise axes are preserved.
        if "read-only" in e["axes"]:
            yield row("CAD-102","vendor-writability",
                      "Verified target read-only on one product; writable on other under stated conditions",
                      write(read)+" on verified read-only target", read+" on same target",
                      write(read)+" but target read-only status unknown")

def tsv(header, rows):
    buf=io.StringIO(newline="")
    writer=csv.writer(buf, delimiter="\t", lineterminator="\n")
    writer.writerow(header)
    writer.writerows(rows)
    return buf.getvalue().encode("utf-8")

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("spec", type=Path)
    p.add_argument("--catalogue", type=Path, required=True)
    p.add_argument("--cases", type=Path, required=True)
    p.add_argument("--check", action="store_true")
    args=p.parse_args()
    es=list(entries(args.spec.read_text(encoding="utf-8")))
    cs=list(cases(es))
    if len({c[0] for c in cs})!=len(cs): raise ValueError("Duplicate case ID")
    for path, data in ((args.catalogue,tsv(CAT_HEADER,catalogue_rows(es))),(args.cases,tsv(CASE_HEADER,cs))):
        if args.check:
            if not path.exists() or path.read_bytes()!=data:
                print("Sysvar contract artefact stale: "+str(path),file=sys.stderr)
                return 1
        else: path.write_bytes(data)
    print(json.dumps({"catalogue":len(es),"cases":len(cs),"cases_by_predicate":dict(collections.Counter(c[3] for c in cs)),
                      "presence":dict(collections.Counter(e["ac"]+"/"+e["bc"] for e in es)),
                      "evidence_flags":dict(collections.Counter(flag for e in es for flag in e["flags"])),
                      "divergence_axes":dict(collections.Counter(a for e in es for a in e["axes"]))},indent=2))
    return 0
if __name__=="__main__":
    sys.exit(main())
