#!/usr/bin/env python3
"""Read the ALV data-only S-expression registry and generate Org documentation.

No Common Lisp evaluation, reader macros, packages, filesystem references
outside the registry directory, or external dependencies. Build-time only.
"""
import argparse
import pathlib
import re
import sys


class Keyword(str):
    """Distinguish a keyword from a quoted string."""


class RegistryError(ValueError):
    pass


def read_data(text):
    """Restricted CL-compatible subset: lists, keywords, strings, integers, T/NIL."""
    i = 0

    def whitespace():
        nonlocal i
        while i < len(text):
            if text[i].isspace():
                i += 1
            elif text[i] == ";":
                end = text.find("\n", i)
                i = len(text) if end < 0 else end + 1
            else:
                break

    def read(depth=0):
        nonlocal i
        whitespace()
        if depth > 64 or i == len(text):
            raise RegistryError("excessive nesting or unexpected EOF")
        ch = text[i]
        i += 1
        if ch == "(":
            result = []
            while True:
                whitespace()
                if i == len(text):
                    raise RegistryError("unclosed list")
                if text[i] == ")":
                    i += 1
                    return result
                result.append(read(depth + 1))
        if ch == '"':
            chars = []
            while i < len(text):
                ch = text[i]
                i += 1
                if ch == '"':
                    return "".join(chars)
                if ch == "\\":
                    if i == len(text) or text[i] not in '"\\':
                        raise RegistryError("unsupported string escape")
                    ch = text[i]
                    i += 1
                chars.append(ch)
            raise RegistryError("unclosed string")
        start = i - 1
        while i < len(text) and not text[i].isspace() and text[i] not in '();"':
            i += 1
        token = text[start:i]
        if re.fullmatch(r":[a-z][a-z0-9-]*", token):
            return Keyword(token[1:])
        if re.fullmatch(r"-?(0|[1-9][0-9]*)", token):
            return int(token)
        if token.lower() == "nil":
            return False
        if token.lower() == "t":
            return True
        raise RegistryError("unsupported token: " + repr(token))

    result = read()
    whitespace()
    if i != len(text):
        raise RegistryError("trailing data")
    return result


def require(condition, message):
    if not condition:
        raise RegistryError(message)


def plist(value, fields, context):
    require(isinstance(value, list) and len(value) % 2 == 0,
            context + ": expected property list")
    result = {}
    for key, val in zip(value[::2], value[1::2]):
        require(isinstance(key, Keyword) and key not in result,
                context + ": invalid/duplicate key " + repr(key))
        require(key in fields, context + ": unknown key " + key)
        result[key] = val
    require(set(result) == set(fields),
            context + ": missing keys " + repr(set(fields) - set(result)))
    return result


def tagged(value, tag, fields):
    require(isinstance(value, list) and value and
            isinstance(value[0], Keyword) and value[0] == tag, "expected :" + tag)
    return plist(value[1:], fields, tag)


def unique_strings(values, context, keyword=False):
    require(isinstance(values, list) and all(
        type(x) is (Keyword if keyword else str) and x for x in values),
        context + ": invalid list")
    require(len(values) == len(set(values)), context + ": duplicate list value")


def lookup_graph(entries, context, key_type):
    graph = {}
    for name, edges in entries:
        require(type(name) is key_type and name not in graph, context + ": duplicate/invalid ID")
        unique_strings(edges, context, key_type is Keyword)
        graph[name] = edges
    visiting, visited = set(), set()

    def visit(name):
        require(name in graph, context + ": unknown dependency " + name)
        require(name not in visiting, context + ": dependency cycle at " + name)
        if name not in visited:
            visiting.add(name)
            for dep in graph[name]:
                visit(dep)
            visiting.remove(name)
            visited.add(name)
    for name in graph:
        visit(name)
    return graph


def load_registry(root):
    root = root.resolve()

    def load(name):
        require(type(name) is str and re.fullmatch(r"[a-z-]+\.sexp", name),
                "invalid registry filename")
        path = (root / name).resolve()
        require(path.parent == root, "registry file escapes root")
        return read_data(path.read_text(encoding="utf-8"))

    registry = tagged(load("registry.sexp"), "alv-registry",
                      "schema revision default-profiles volumes profiles facts ownership command-alternatives".split())
    require(type(registry["schema"]) is int and registry["schema"] == 1, "unsupported schema")
    require(type(registry["revision"]) is str and registry["revision"], "invalid revision")
    profiles = [plist(x, "id description includes".split(), "profile") for x in registry["profiles"]]
    require(all(type(x["description"]) is str and x["description"] for x in profiles), "missing profile description")
    pg = lookup_graph([(x["id"], x["includes"]) for x in profiles], "profile", str)
    facts = [plist(x, "id requires".split(), "fact") for x in registry["facts"]]
    fg = lookup_graph([(x["id"], x["requires"]) for x in facts], "fact", Keyword)
    unique_strings(registry["default-profiles"], "default profiles")
    require(set(registry["default-profiles"]) <= pg.keys(), "unknown default profile")
    alternatives = tagged(load(registry["command-alternatives"]), "alv-command-alternatives", ["schema", "entries"])
    require(type(alternatives["schema"]) is int and alternatives["schema"] == 2, "alternative schema")
    require(isinstance(alternatives["entries"], list), "alternative entries")
    entries, ids = [], set()
    for raw in alternatives["entries"]:
        a = plist(raw, "id command drivers family trace apis status match obligations suggestion references".split(), "alternative")
        ident = a["id"]
        require(type(ident) is str and re.fullmatch(r"[A-Z0-9]+(?:-[A-Z0-9]+)*", ident)
                and ident not in ids, "invalid or duplicate alternative ID")
        ids.add(ident)
        for key in ("command", "match", "obligations", "suggestion"):
            require(type(a[key]) is str and a[key], ident + ": missing " + key)
        trace = a["trace"]
        require(isinstance(trace, list) and 0 < len(trace) <= 32
                and all(type(x) is str and re.fullmatch(r"[A-Z][A-Z0-9-]*", x) for x in trace)
                and ("NONE" not in trace or trace == ["NONE"]), ident + ": invalid prompt trace")
        for key in ("apis", "references"):
            unique_strings(a[key], ident + ": " + key)
        require(a["references"], ident + ": missing references")
        unique_strings(a["drivers"], ident + ": drivers", True)
        require(a["drivers"] and set(a["drivers"]) <= {"command", "command-s", "vl-cmdf"}, ident + ": drivers")
        require(type(a["family"]) is Keyword and type(a["status"]) is Keyword, ident + ": tags")
        require((a["status"] == "candidate" and a["family"] in {"autolisp", "activex"} and a["apis"])
                or (a["status"] == "no-direct-alternative" and a["family"] == "none" and not a["apis"]),
                ident + ": inconsistent status, family or APIs")
        entries.append(a)
    registry["alternatives-data"] = entries
    unique_strings(registry["volumes"], "volumes")
    seen, seen_volumes = set(), set()
    rules = []
    for filename in registry["volumes"]:
        volume = tagged(load(filename), "alv-rules", "schema volume rules".split())
        require(type(volume["schema"]) is int and volume["schema"] == 1, "unsupported volume schema")
        v = volume["volume"]
        require(type(v) is Keyword and v in {"language", "cad", "project"} and
                v not in seen_volumes, "invalid or duplicate volume")
        seen_volumes.add(v)
        for raw in volume["rules"]:
            r = plist(raw, ("id revision category volume title class scope requires applicability "
                            "status implementation severity profiles waiver parameters message "
                            "anchor references tests").split(), filename)
            ident = r["id"]
            require(type(ident) is str and re.fullmatch(r"ALV-[A-Z]+-[0-9]{3}", ident)
                    and ident not in seen, "duplicate/invalid rule ID " + repr(ident))
            seen.add(ident)
            require(type(r["revision"]) is int and r["revision"] >= 1, ident + ": revision")
            require(type(r["category"]) is Keyword and r["category"] == ident.split("-")[1].lower()
                    and type(r["volume"]) is Keyword and r["volume"] == v, ident + ": category/volume")
            for key, values in {
                "class": {"r", "s", "f", "c", "j", "p"},
                "scope": {"token", "file", "form", "binding", "invocation", "function",
                          "path", "project", "command-token"},
                "status": {"candidate", "verified", "retired"},
                "implementation": {"none", "available"},
                "waiver": {"policy", "never"},
            }.items():
                require(type(r[key]) is Keyword and r[key] in values, ident + ": invalid " + key)
            require(r["status"] != "verified" or r["implementation"] == "available",
                    ident + ": verified but not implemented")
            for key in ["title", "message", "anchor"]:
                require(type(r[key]) is str and r[key], ident + ": empty " + key)
            unique_strings(r["requires"], ident + ": requires", True)
            require(r["requires"] and set(r["requires"]) <= fg.keys(), ident + ": unknown/missing fact")
            unique_strings(r["applicability"], ident + ": applicability", True)
            require(r["applicability"] and set(r["applicability"]) <=
                    {"source-available", "input-supplied", "reachable-or-project-obligation",
                     "verified-target-contract", "project-model-available", "policy-selected",
                     "required-parameters-resolved"}, ident + ": unknown applicability")
            unique_strings(r["profiles"], ident + ": profiles")
            require(r["profiles"] and set(r["profiles"]) <= pg.keys(), ident + ": unknown/missing profile")
            unique_strings(r["references"], ident + ": references")
            require(r["references"], ident + ": references empty")
            levels = plist(r["severity"], ["confirmed", "possible", "unresolved"], ident)
            allowed = {"off", "info", "warning", "error"}
            require(all(type(x) is Keyword and x in allowed for x in levels.values())
                    and levels["possible"] != "error" and levels["unresolved"] == "off",
                    ident + ": invalid severity/evidence")
            params = {}
            for rawparam in r["parameters"]:
                require(isinstance(rawparam, list) and rawparam and type(rawparam[0]) is Keyword,
                        ident + ": invalid parameter")
                name = rawparam[0]
                require(name not in params, ident + ": duplicate parameter")
                pp = plist(rawparam[1:], ["type", "default", "unit", "description"], ident)
                typ, default = pp["type"], pp["default"]
                require(type(typ) is Keyword and typ in
                        {"positive-integer", "nonnegative-integer", "percent",
                         "string-list", "contract-ref"}, ident + ": invalid parameter type")
                require(type(pp["unit"]) is Keyword and type(pp["description"]) is str
                        and pp["description"], ident + ": parameter unit/description")
                if type(default) is Keyword and default == "required":
                    require("required-parameters-resolved" in r["applicability"],
                            ident + ": required parameter missing applicability guard")
                elif typ in {"positive-integer", "nonnegative-integer", "percent"}:
                    require(type(default) is int and default >= (1 if typ == "positive-integer" else 0)
                            and (typ != "percent" or default <= 100), ident + ": parameter range")
                elif typ == "string-list":
                    unique_strings(default, ident + ": list default")
                else:
                    require(type(default) is str and default, ident + ": contract reference")
                params[name] = pp
            tests = {}
            for rawtest in r["tests"]:
                t = plist(rawtest, ["id", "kind", "status", "fixture", "expect"], ident)
                kind = t["kind"]
                expected = {"positive": ("POS", "finding"), "negative": ("NEG", "no-finding"),
                            "unknown": ("UNKNOWN", "inconclusive")}
                require(type(kind) is Keyword and kind in expected and kind not in tests, ident + ": test kind")
                suffix, outcome = expected[kind]
                require(t["id"] == ident + "-" + suffix and type(t["id"]) is str
                        and type(t["expect"]) is Keyword and t["expect"] == outcome
                        and type(t["status"]) is Keyword and t["status"] == "scenario"
                        and type(t["fixture"]) is str and t["fixture"], ident + ": test schema")
                tests[kind] = t
            require(set(tests) == {"positive", "negative", "unknown"}, ident + ": incomplete test triple")
            require(tests["positive"]["fixture"] != tests["negative"]["fixture"], ident + ": identical tests")
            r["levels"], r["param-map"], r["test-map"] = levels, params, tests
            rules.append(r)
    require(seen_volumes == {"language", "cad", "project"}, "missing volume")
    edges = {ident: [] for ident in seen}
    for raw in registry["ownership"]:
        o = plist(raw, ["generic", "specific", "relation", "when", "description"], "ownership")
        require(type(o["generic"]) is str and o["generic"] in seen, "unknown ownership generic")
        unique_strings(o["specific"], "ownership specific")
        require(set(o["specific"]) <= seen and o["generic"] not in o["specific"], "unknown/self ownership")
        require(type(o["relation"]) is Keyword and o["relation"] in {"more-specific", "distinct"}
                and type(o["when"]) is Keyword and o["when"] == "same-cause"
                and type(o["description"]) is str and o["description"], "invalid ownership relation")
        if o["relation"] == "more-specific":
            edges[o["generic"]].extend(o["specific"])
    lookup_graph([(k, list(dict.fromkeys(v))) for k, v in edges.items()], "ownership", str)
    return registry, sorted(rules, key=lambda x: x["id"])


TITLES = {"language": "Language, dialect, binding and data flow",
          "cad": "Effects, resources, operator and CAD command contracts",
          "project": "Project, metrics, style and security"}


def display(value):
    if isinstance(value, Keyword):
        return ":" + value
    if isinstance(value, list):
        return "(" + " ".join(display(x) for x in value) + ")"
    if isinstance(value, str):
        return '"' + value.replace("\\", "\\\\").replace('"', '\\"') + '"'
    return str(value)


def render(registry, rules, volume):
    subset = [r for r in rules if r["volume"] == volume]
    lines = ["#+title: ALV — Atomic Rules: " + TITLES[volume],
             "#+language: en", "#+options: toc:t num:t ^:nil", "",
             "# Generated by scripts/generate-rule-docs.py; edit rules/*.sexp instead.",
             "Catalogue revision " + registry["revision"] + ". Consult the execution report for selected rules and coverage.",
             str(len(subset)) + " rules; each has POS, NEG and UNKNOWN test scenarios.",
             "See [[file:alv-rule-catalogue.org][catalogue design]] and",
             "[[file:alv-registry-specification.org][registry schema]].", ""]
    current = None
    for r in subset:
        if current != r["category"]:
            current = r["category"]
            lines += ["* " + current.upper(), ""]
        lines += ["** " + r["id"] + " — " + r["title"], "",
                  "- Revision: " + str(r["revision"]) + "; status: " + r["status"] + "; scope: " + r["scope"],
                  "- Class: " + r["class"].upper() + "; prerequisites: " + ", ".join(r["requires"]),
                  "- Applicability: " + ", ".join(r["applicability"]),
                  "- Profiles: " + ", ".join(r["profiles"]),
                  "- Proposed levels (confirmed / possible / unresolved): " +
                  " / ".join(r["levels"][k] for k in ("confirmed", "possible", "unresolved")),
                  "- Waiver: " + r["waiver"] + "; primary anchor: " + r["anchor"],
                  "- Parameters:"]
        if not r["param-map"]:
            lines.append("  - No rule-specific parameters.")
        for name, pp in r["param-map"].items():
            lines.append("  - =" + name + "=: " + pp["type"] + "; default " +
                         display(pp["default"]) + "; unit " + pp["unit"] + ". " + pp["description"])
        lines.append("- References: " + "; ".join(r["references"]))
        lines.append("- Acceptance scenarios (not executable fixtures):")
        for kind in ("positive", "negative", "unknown"):
            t = r["test-map"][kind]
            lines.append("  - =" + t["id"] + "= [" + t["expect"] + "]: " + t["fixture"])
        lines.append("")
    return "\n".join(lines) + "\n"


def render_summary(registry, rules):
    lines = ["#+title: ALV — Registry Summary", "#+language: en",
             "# Generated by scripts/generate-rule-docs.py; edit rules/*.sexp instead.",
             "", "Revision " + registry["revision"] + "; " + str(len(rules)) +
             " rules; " + str(len(rules)*3) + " acceptance scenarios.", "",
             "| Volume | Rules | POS/NEG/UNKNOWN scenarios |", "|--------+-------+---------------------------|"]
    for vol, title in TITLES.items():
        n = sum(r["volume"] == vol for r in rules)
        lines.append(f"| [[file:alv-rules-{vol}.org][{title}]] | {n} | {3*n} |")
    lines += ["", "| Category | Rules |", "|----------+-------|"]
    for cat in sorted({r["category"] for r in rules}):
        lines.append(f"| ALV-{cat.upper()} | {sum(r['category'] == cat for r in rules)} |")
    lines += ["", "Direct profile memberships (includes are expanded at runtime):", "",
              "| Profile | Direct rules | Includes |", "|---------+--------------+----------|"]
    for raw in registry["profiles"]:
        p = plist(raw, ["id", "description", "includes"], "profile")
        lines.append(f"| {p['id']} | {sum(p['id'] in r['profiles'] for r in rules)} | {', '.join(p['includes']) or '-'} |")
    return "\n".join(lines) + "\n"


def render_alternatives(registry):
    lines = ["#+title: ALV — Command-to-API alternatives", "#+language: en",
             "# Generated by scripts/generate-rule-docs.py; edit rules/command-alternatives.sexp.",
             "", "Independent candidate recipes, not verified equivalent rewrites.",
             "See [[file:alv-command-migration.org][migration design]]; no runtime validation is implied.", ""]
    for a in registry["alternatives-data"]:
        lines += ["* " + a["id"], "",
                  "- Command: =" + a["command"] + "=; drivers: " + ", ".join(a["drivers"]),
                  "- Prompt trace: " + " → ".join(a["trace"]),
                  "- Status: " + a["status"] + "; family: " + a["family"],
                  "- APIs: " + (", ".join(a["apis"]) or "none"),
                  "- Match: " + a["match"],
                  "- Proof obligations: " + a["obligations"],
                  "- Suggestion: " + a["suggestion"],
                  "- References: " + "; ".join(a["references"]), ""]
    return "\n".join(lines) + "\n"


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="validate and check generated files for drift")
    parser.add_argument("--root", type=pathlib.Path,
                        default=pathlib.Path(__file__).resolve().parents[1])
    args = parser.parse_args(argv)
    try:
        registry, rules = load_registry(args.root / "rules")
        stale = []
        outputs = {"alv-rules-" + v + ".org": render(registry, rules, v) for v in TITLES}
        outputs["alv-rule-summary.org"] = render_summary(registry, rules)
        outputs["alv-command-alternatives.org"] = render_alternatives(registry)
        for filename, rendered in outputs.items():
            path = args.root / "documentation" / filename
            if args.check:
                if not path.exists() or path.read_bytes() != rendered.encode("utf-8"):
                    stale.append(path.name)
            else:
                path.write_bytes(rendered.encode("utf-8"))
        require(not stale, "stale generated documentation: " + ", ".join(stale))
        print(f"{len(rules)} unique rules, {3*len(rules)} scenarios; registry and documentation valid")
        return 0
    except (OSError, RegistryError) as error:
        print("ALV registry: " + str(error), file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
