#!/usr/bin/env python3
"""Exhaustive *structural* review of a pinned AutoLISP Spec snapshot.

Produce a traceable candidate-contract triage ledger, not proof of semantic
coverage. Extract section evidence without running vendor code or analyzed Lisp.
The original review queue identity and digest are preserved. Rule links
are prospective associations, not claims that a contract has been verified.
"""
import argparse
import collections
import csv
import hashlib
import json
from pathlib import Path
import re
import sys
import importlib.util

HERE = Path(__file__).resolve().parent


def module(name, filename):
    spec = importlib.util.spec_from_file_location(name, HERE / filename)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


inventory = module("inventory", "inventory-spec.py").inventory
registry = module("registry", "generate-rule-docs.py")

# Map chapters to the existing generic analysis families. No per-entry
# diagnostic is implied; individual predicates still have to be established.
CHAPTERS = {
    1: "DIA-001", 2: "READ-002", 3: "BIND-001 CALL-007 CALL-004",
    4: "TYPE-001 TYPE-002", 5: "SYN-003 CALL-002 FLOW-001",
    6: "FLOW-003 FLOW-105", 7: "BIND-001 BIND-002 BIND-005",
    8: "TYPE-003 TYPE-101 TYPE-102", 9: "TYPE-004 TYPE-117 DIA-104",
    10: "TYPE-107 TYPE-108 TYPE-106", 11: "IO-003 RES-001 SEC-002",
    12: "RES-101 RES-103 TYPE-002", 13: "READ-002 CALL-007",
    14: "TYPE-103 DIA-105", 15: "ERR-001 FLOW-005 CAD-003",
    16: "CAD-002 CAD-103 CMD-008", 17: "SEL-001 DXF-001 DICT-001",
    18: "DCL-001 RES-104", 19: "DIA-001 DIA-004 OBJ-001",
    20: "OBJ-001 OBJ-002 RES-105", 21: "CALL-010 CAD-007 CAD-108",
    22: "DIA-007 PROJ-108 PROJ-110", 23: "DIA-001 EFF-005",
    24: "DIA-001 DIA-003", 25: "DIA-001 DIA-003 DIA-103",
    26: "PROJ-103 PROJ-104", 27: "DIA-001 DIA-102",
    28: "CAD-004 CMD-008 CMD-009 CMD-005", 29: "",
}
SIGNALS = {
    "measured": r"(?im)^\*{3,4} (?:Measured|Tested Behaviour)|\bmeasured\b|\bprobe\b",
    "divergence": r"(?i)vendor divergence|\bdivergence\b|\bdifferent(?:ly)?\b|\bnot on\b",
    "incomplete": r"(?i)vendor-defined|implementation-defined|host-defined|under-specified|not yet|not measured|presumed|not documented|unknown",
    "restriction": r"(?i)\bmust\b|\bmust not\b|\bcannot\b|\bonly\b|\bdo not\b|\bmay not\b",
    "exception": r"(?i)\berror\b|\berroneous\b|\bfailure\b|\bexception\b",
    "context": r"(?i)\bsystem variable\b|\bcurrent (?:document|drawing|layer|space|viewport|UCS)\b",
    "units": r"(?i)\bradians\b|\bdegrees\b|\bWCS\b|\bUCS\b|\bOCS\b|\bunit(?:s)?\b",
    "state": r"(?i)\bstate\b|\brelease\b|\bownership\b|\bside effects\b|\bmutat\w*\b",
}
FIELD = re.compile(r"(?m)^\*\*\* (.+)$")
PLACEHOLDER = re.compile(r"(?i)\b(?:vendor-defined|host-defined|not documented|not specified|not yet|unknown|see source notes|not applicable|varies)\b")


def sections(block):
    fields = list(FIELD.finditer(block))
    return {m.group(1).strip(): block[m.end():fields[i+1].start() if i+1 < len(fields) else len(block)].strip()
            for i, m in enumerate(fields)}


def field_ok(value):
    return bool(value.strip()) and not PLACEHOLDER.search(value)


def target_mentions(fields, product):
    # Not availability booleans. A mention, a negative measurement and "presumed"
    # all count as mentions; flags make that distinction visible to a human.
    parts = [v for k, v in fields.items() if k in {"Availability", "Compatibility", "Source Notes"}
             or k.startswith(("Measured", "Tested Behaviour", "Vendor Divergence"))]
    return bool(re.search(product, "\n".join(parts), re.I))


def explicit_map(rules):
    result = collections.defaultdict(set)
    for rule in rules:
        for reference in rule["references"]:
            m = re.search(r"AutoLISP Spec(?: [0-9.]+)? / ((?:Function|Special Form|Command|System Variable|Type|Reader Syntax) Entry: .+)$", reference)
            if m:
                result[m.group(1).upper()].add(rule["id"])
    return result


def sysvar_cases(records, text):
    """Derive *draft* range/read-only fixtures from exact spec fields.

    One aggregate row per rule/variable. Not an executable vendor probe:
    a range may contain holes, platform restrictions or coercions, and the
    aggregate spec fields still need target-specific corroboration.
    """
    lines = text.splitlines(keepends=True)
    full = list(inventory(text))
    by_id = {r["id"]: i for i, r in enumerate(full)}
    for r in records:
        if r["kind"] != "system-variable-entry":
            continue
        i = by_id[r["id"]]
        block = "".join(lines[r["line"]-1:full[i+1]["line"]-1 if i+1 < len(full) else len(lines)])
        f = sections(block)
        name = r["heading"].split(": ", 1)[1]
        typ = f.get("Type", "")
        readonly = f.get("Read-Only", "").lower()
        compat = f.get("Compatibility", "")
        readonly_divergence = bool(re.search(r"(?:Divergence: |; )read-only AutoCAD ", compat))
        # Conflicting vendor writability belongs to the target-qualified suite;
        # never treat the merged read-only flag as a universal property.
        if readonly == "yes" and name != "ERRNO" and not readonly_divergence:
            yield (name, "CAD-102", "draft-target-contract-required",
                   '(setvar "' + name + '" (getvar "' + name + '"))',
                   '(getvar "' + name + '")', "Same source but read-only status unknown", r["sha256"])
        if readonly != "no" or readonly_divergence:
            continue
        m = re.fullmatch(r"(?:short )?integer(?: \(bit-coded\))?, range (-?\d+) to (-?\d+)", typ, re.I)
        # Match only simple closed integral intervals. Choose one representable
        # exact outside value; the inside value is negative for the RANGE
        # predicate only, not a promise the vendor accepts the assignment.
        if m:
            low, high = map(int, m.groups())
            default = f.get("Default", "")
            # Internal aggregate contradiction: defer any range finding until
            # target-specific range evidence is available.
            if re.fullmatch(r"-?\d+", default) and not low <= int(default) <= high:
                continue
            outside = low-1 if low > -2147483648 else high+1
            if -2147483648 <= outside <= 2147483647 and low <= high:
                yield (name, "CAD-103", "draft-range-only-target-contract-required",
                       f'(setvar "{name}" {outside})',
                       f'(setvar "{name}" {low})',
                       "Same call but target range or reaching value unknown", r["sha256"])


def render_sysvar_cases(records, text):
    header = "variable\trule-suffix\tstatus\tpositive\tnegative\tunknown\tsource-sha256"
    return "\n".join([header] + ["\t".join(x) for x in sysvar_cases(records, text)]) + "\n"


def load_decisions(path, records, rules):
    """Fail closed on stale evidence, duplicate identities or invalid links."""
    if path is None or not path.exists():
        return {}
    known = {r["id"] for r in rules}
    digests = {r["id"]: r["sha256"] for r in records}
    decisions = {}
    with path.open(encoding="utf-8", newline="") as stream:
        reader = csv.DictReader(stream, delimiter="\t")
        if reader.fieldnames != ["id", "sha256", "status", "rule-suffixes", "note"]:
            raise ValueError("Invalid semantic-decision header")
        for r in reader:
            ident = r["id"]
            links = ["ALV-"+x for x in r["rule-suffixes"].split(",") if x]
            if (ident in decisions or digests.get(ident) != r["sha256"]
                    or r["status"] not in {"mapped", "candidate", "unresolved", "no-new-rule"}
                    or not r["note"].strip() or not set(links) <= known
                    or (not links and r["status"] != "no-new-rule")):
                raise ValueError("Invalid or stale semantic decision: " + ident)
            decisions[ident] = dict(status=r["status"], rules=links, note=r["note"])
    return decisions


def review(text, rules, decisions=None):
    source_lines = text.splitlines(keepends=True)
    records = list(inventory(text))
    exact = explicit_map(rules)
    known = {r["id"] for r in rules}
    for i, entry in enumerate(records):
        start = entry["line"] - 1
        end = records[i+1]["line"] - 1 if i+1 < len(records) else len(source_lines)
        block = "".join(source_lines[start:end])
        assert hashlib.sha256(block.encode("utf-8")).hexdigest() == entry["sha256"], entry["id"]
        f = sections(block)
        h = entry["heading"]
        kind = entry["kind"]
        chapter = re.match(r"^(\d+) ", entry["id"])
        refs = set()
        flags = {k for k, rx in SIGNALS.items() if re.search(rx, block)}
        specifics = sorted(exact.get(h.upper(), ()))
        if kind == "system-variable-entry":
            refs.update(("CAD-002", "CAD-103"))
            if f.get("Read-Only", "").lower() == "yes":
                if h == "System Variable Entry: ERRNO":
                    flags.add("documented-measured-conflict")
                else:
                    refs.add("CAD-102")
                flags.add("read-only")
                if re.search(r"(?:Divergence: |; )read-only AutoCAD ", f.get("Compatibility", "")):
                    flags.add("target-writability-divergence")
            elif f.get("Read-Only", "").lower() == "no":
                refs.add("CAD-001")
                flags.add("writable")
            if re.search(r"\brange\b", f.get("Type", ""), re.I):
                flags.add("range")
            if re.search(r"bit.?cod", f.get("Type", ""), re.I):
                flags.add("bit-coded-label")
            if all(field_ok(f.get(k, "")) for k in ("Type", "Read-Only", "Scope")):
                flags.add("domain-fields")
        elif kind == "command-entry":
            refs.update(("CAD-004", "CMD-001"))
            if field_ok(f.get("Options", "")):
                refs.add("CMD-002")
                flags.add("option-inventory")
            if field_ok(f.get("Argument Sequence", "")):
                refs.update(("CMD-005", "CMD-008", "CMD-009"))
                flags.add("sequence-prose")
            if any(k.startswith("Tested Behaviour") for k in f):
                flags.add("prompt-sample")
            flags.add("automaton-unverified")
        elif kind in {"function-entry", "special-form-entry"}:
            refs.update(("CALL-002", "TYPE-001", "DIA-001") if kind == "function-entry"
                        else ("SYN-003", "DIA-103"))
            if field_ok(f.get("Syntax", "")):
                flags.add("signature-prose")
            if field_ok(f.get("Arguments and Values", "")):
                flags.add("argument-prose")
            if re.search(r"(?i)\bor\s+[`~=]*nil\b|\bnil\b.{0,50}(?:failure|not found|unsuccessful)", f.get("Return Values", "")):
                refs.add("TYPE-002")
                flags.add("nullable-result")
            if f.get("Side Effects") and not re.fullmatch(r"(?is)none\.?\s*", f["Side Effects"]):
                flags.add("effect-prose")
        elif chapter:
            refs.update(CHAPTERS.get(int(chapter.group(1)), "").split())
        if "divergence" in flags and kind in {"function-entry", "system-variable-entry", "command-entry", "special-form-entry"}:
            refs.add("DIA-003")
        generic = sorted("ALV-"+x for x in refs)
        assert set(generic + specifics) <= known, (h, generic, specifics)
        if specifics:
            disposition = "specific-candidate"
        elif kind in {"function-entry", "special-form-entry", "system-variable-entry", "command-entry"}:
            disposition = "generic-triage"
        elif generic:
            disposition = "chapter-triage"
        else:
            disposition = "context-only"
        # Useful source field values for the sysvar review, not normalized
        # per-target facts. Keep divergence separate from aggregate type.
        domain = {k: f.get(k, "") for k in ("Type", "Read-Only", "Scope", "Default")} if kind == "system-variable-entry" else {}
        yield dict(entry, disposition=disposition, signals=sorted(flags), domain=domain,
                   generic=generic, specific=specifics,
                   semantic=(decisions or {}).get(entry["id"], {}),
                   autocad_mention=target_mentions(f, "AutoCAD"),
                   bricscad_mention=target_mentions(f, "BricsCAD"))


def render_ledger(records):
    # Compact TSV to make the large coverage ledger diffable. Identity and
    # digest match inventory-spec; rule IDs share the ALV- prefix.
    rows = ["line\tkind\tid\tsha256\tdisposition\tautocad-mentioned\tbricscad-mentioned\tsignals\tgeneric-rule-suffixes\tspecific-rule-suffixes\tsysvar-type\tsysvar-read-only\tsysvar-scope\tsysvar-default\tsemantic-status\tsemantic-rule-suffixes\tsemantic-note"]
    for r in records:
        vals = [str(r["line"]), r["kind"], r["id"], r["sha256"], r["disposition"],
                str(int(r["autocad_mention"])), str(int(r["bricscad_mention"])),
                ",".join(r["signals"]), ",".join(x[4:] for x in r["generic"]),
                ",".join(x[4:] for x in r["specific"])] + [re.sub(r"\s+", " ", r["domain"].get(k, "")).strip() for k in ("Type", "Read-Only", "Scope", "Default")]
        decision = r["semantic"]
        vals += [decision.get("status", "pending"), ",".join(x[4:] for x in decision.get("rules", [])), decision.get("note", "")]
        assert all("\t" not in v and "\n" not in v for v in vals)
        rows.append("\t".join(vals))
    return "\n".join(rows) + "\n"


BINARY_OPERATOR = re.compile(r"Function Entry: (VLE-(READ|WRITE)-(U?INT(8|16|32|64)|FLOAT|DOUBLE)(-BE)?)$")


def binary_cases(records, text):
    """Draft per-operator field-contract cases, never run vendor code.

    Only generate cases when the exact source description corroborates width,
    endianness and representation; keep 64-bit representability explicit.
    """
    lines = text.splitlines(keepends=True)
    for i, record in enumerate(records):
        m = BINARY_OPERATOR.fullmatch(record["heading"])
        if not m:
            continue
        name, op, kind, width, be = m.groups()
        bits = int(width or (32 if kind == "FLOAT" else 64))
        endian = "big" if be else "little"
        signed = "unsigned" if kind.startswith("UINT") else "signed"
        end = records[i+1]["line"]-1 if i+1 < len(records) else len(lines)
        fields = sections("".join(lines[record["line"]-1:end]))
        desc = fields.get("Description", "")
        if f"{bits}-bit" not in desc or f"{endian}-endian" not in desc:
            raise ValueError("Binary field evidence changed: "+name)
        if width and not re.search(r"\b" + signed + r" integer\b", desc):
            raise ValueError("Binary signedness evidence changed: "+name)
        if not width and "IEEE 754" not in desc:
            raise ValueError("Binary floating format evidence changed: "+name)
        if op == "WRITE" and width and "wrapped into it" not in desc:
            raise ValueError("Binary overflow evidence changed: "+name)
        if op == "READ" and "NIL at end of file" not in fields.get("Return Values", ""):
            raise ValueError("Binary EOF evidence changed: "+name)

        def case(rule, pos, neg, unknown):
            return (name, rule, str(bits), endian, signed if width else "ieee754",
                    "draft-target-schema-required", pos, neg, unknown, record["sha256"])

        lisp = name.lower()
        if op == "WRITE" and width and not (bits == 64 and signed == "signed"):
            # Avoid a signed-64 overflow literal not representable in a
            # 64-bit Lisp. Negative -1 is representable for unsigned fields.
            bad = -1 if signed == "unsigned" else 2**(bits-1)
            good = 0 if signed == "unsigned" else bad-1
            yield case("IO-032", f"Exact field required; ({lisp} f {bad})",
                       f"Exact field required; ({lisp} f {good})",
                       "Field width/signedness or exact target integer not established")
        if bits > 8:
            opposite = "little" if be else "big"
            call = f"({lisp} f" + (" 258)" if op == "WRITE" else ")")
            yield case("IO-033", f"{op} {bits}-bit {opposite}-endian schema; {call}",
                       f"{op} {bits}-bit {endian}-endian schema; {call}",
                       "External schema byte order unknown")
        if op == "READ" and width:
            other = "signed" if signed == "unsigned" else "unsigned"
            yield case("IO-034", f"All-one bytes, {other} schema (and exact representation verified); ({lisp} f)",
                       f"Same bytes, {signed} schema (and exact representation verified); ({lisp} f)",
                       "Schema signedness or host representability unknown")
        if op == "READ":
            yield case("IO-035", f"Known EOF; (+ 1 ({lisp} f))",
                       f"(setq v ({lisp} f)) (if (numberp v) (+ 1 v))",
                       "Stream state or EOF feasibility unknown")
        if op == "WRITE" and kind == "FLOAT":
            yield case("IO-039", f"Exact round trip required; ({lisp} f 16777217)",
                       f"Exact round trip required; ({lisp} f 16777216)",
                       "Precision obligation or reaching value unknown")


def render_binary_cases(records, text):
    header = "operator\trule-suffix\tbits\tendian\trepresentation\tstatus\tpositive\tnegative\tunknown\tsource-sha256"
    return "\n".join([header] + ["\t".join(x) for x in binary_cases(records, text)]) + "\n"


def summary(records, text, rules):
    by_kind = collections.Counter(r["kind"] for r in records)
    by_disposition = collections.Counter(r["disposition"] for r in records)
    by_signal = collections.Counter(s for r in records for s in r["signals"])
    core = [r for r in records if r["kind"] in {"function-entry", "special-form-entry", "system-variable-entry", "command-entry"}]
    return {
        "spec_version": re.search(r"(?m)^#\+VERSION: (.+)$", text).group(1),
        "spec_sha256": hashlib.sha256(text.encode("utf-8")).hexdigest(),
        "sections": len(records), "entry_sections": len(core),
        "rule_count": len(rules),
        "semantic_decisions": dict(sorted(collections.Counter(r["semantic"].get("status", "pending") for r in records).items())),
        "by_kind": dict(sorted(by_kind.items())),
        "by_disposition": dict(sorted(by_disposition.items())),
        "signals": dict(sorted(by_signal.items())),
        "entries_mentioning_autocad": sum(r["autocad_mention"] for r in core),
        "entries_mentioning_bricscad": sum(r["bricscad_mention"] for r in core),
        "explicit_rule_links": len({i for r in records for i in r["specific"]}),
        "draft_binary_scenarios_by_rule": dict(sorted(collections.Counter(
            case[1] for case in binary_cases(records, text)).items())),
        "draft_sysvar_scenarios_by_rule": dict(sorted(collections.Counter(
            case[1] for case in sysvar_cases(records, text)).items())),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("spec", type=Path)
    parser.add_argument("--root", type=Path, default=HERE.parent)
    parser.add_argument("--decisions", type=Path)
    parser.add_argument("--ledger", type=Path)
    parser.add_argument("--sysvar-cases", type=Path)
    parser.add_argument("--binary-cases", type=Path)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    text = args.spec.read_text(encoding="utf-8")
    _, rules = registry.load_registry(args.root / "rules")
    decisions = load_decisions(args.decisions or args.root / "rules" / "spec-review-decisions.tsv", list(inventory(text)), rules)
    records = list(review(text, rules, decisions))
    if args.ledger:
        rendered = render_ledger(records).encode("utf-8")
        if args.check:
            if args.ledger.read_bytes() != rendered:
                print("Spec review ledger stale", file=sys.stderr)
                return 1
        else:
            args.ledger.write_bytes(rendered)
    if args.sysvar_cases:
        rendered = render_sysvar_cases(records, text).encode("utf-8")
        if args.check:
            if args.sysvar_cases.read_bytes() != rendered:
                print("Spec sysvar scenarios stale", file=sys.stderr)
                return 1
        else:
            args.sysvar_cases.write_bytes(rendered)
    if args.binary_cases:
        rendered = render_binary_cases(records, text).encode("utf-8")
        if args.check:
            if args.binary_cases.read_bytes() != rendered:
                print("Spec binary scenarios stale", file=sys.stderr)
                return 1
        else:
            args.binary_cases.write_bytes(rendered)
    print(json.dumps(summary(records, text, rules), indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
