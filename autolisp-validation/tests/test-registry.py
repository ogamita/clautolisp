#!/usr/bin/env python3
"""Build-time registry and documentation tests, not ALV analyzer tests."""
import importlib.util
from pathlib import Path
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


def module(name, filename):
    spec = importlib.util.spec_from_file_location(name, ROOT / "scripts" / filename)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


doc = module("alv_docs", "generate-rule-docs.py")
review = module("alv_review", "inventory-spec.py")
triage = module("alv_triage", "review-spec.py")


class RegistryTests(unittest.TestCase):
    def test_reader_subset(self):
        self.assertEqual(doc.read_data('(:x "a\\\\b" 12 nil t)'),
                         [doc.Keyword("x"), "a\\b", 12, False, True])

    def test_reader_rejects_executable_or_trailing_forms(self):
        for text in ['#.(delete-file "x")', "'(:x)", '(:x . :y)', '(:x) (:y)',
                     '(:x #1=(:y))', '(:x "bad\\n")', '(:x foo::bar)', '(']:
            with self.subTest(text=text), self.assertRaises(doc.RegistryError):
                doc.read_data(text)

    def test_duplicate_fields_and_dependency_cycle(self):
        with self.assertRaises(doc.RegistryError):
            doc.plist(doc.read_data("(:x 1 :x 2)"), ["x"], "example")
        a, b = doc.Keyword("a"), doc.Keyword("b")
        with self.assertRaises(doc.RegistryError):
            doc.lookup_graph([(a, [b]), (b, [a])], "cycle", doc.Keyword)

    def test_registry_and_generated_docs(self):
        registry, rules = doc.load_registry(ROOT / "rules")
        self.assertEqual(len(rules), len({r["id"] for r in rules}))
        self.assertGreaterEqual(len(rules), 301)
        self.assertTrue(all(len(r["test-map"]) == 3 for r in rules))
        for volume in doc.TITLES:
            path = ROOT / "documentation" / ("alv-rules-" + volume + ".org")
            self.assertEqual(path.read_bytes(), doc.render(registry, rules, volume).encode("utf-8"))

    def test_command_alternatives_and_generated_docs(self):
        registry, rules = doc.load_registry(ROOT / "rules")
        rule = next(r for r in rules if r["id"] == "ALV-CMD-015")
        self.assertIn("refactoring", rule["profiles"])
        self.assertNotIn("refactoring", registry["default-profiles"])
        self.assertIn("command-alternatives", rule["requires"])
        entries = registry["alternatives-data"]
        self.assertEqual(len(entries), len({a["id"] for a in entries}))
        self.assertTrue(any(a["status"] == "no-direct-alternative" for a in entries))
        self.assertTrue(all(a["status"] != "verified" for a in entries))
        self.assertEqual(len(entries), 34)
        self.assertEqual({tuple(a["trace"]) for a in entries if a["command"] == "ERASE"},
                         {("ENTITY", "END"), ("ALL", "END")})
        path = ROOT / "documentation" / "alv-command-alternatives.org"
        self.assertEqual(path.read_bytes(), doc.render_alternatives(registry).encode("utf-8"))

    def test_command_alternatives_reject_duplicate_and_unverified_status(self):
        import shutil
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "rules"
            shutil.copytree(ROOT / "rules", root)
            p = root / "command-alternatives.sexp"
            original = p.read_text()
            for modified in (original.replace(':trace ("ENTITY" "END")', ':trace ()', 1),
                             original.replace(':trace ("ENTITY" "END")', ':trace ("NONE" "END")', 1),
                             original.replace('"LINE-SEGMENT"', '"ERASE-SINGLE"', 1),
                             original.replace(":status :candidate", ":status :verified", 1)):
                with self.subTest(modified=modified[:80]), self.assertRaises(doc.RegistryError):
                    p.write_text(modified)
                    doc.load_registry(root)

    def test_dictionary_key_contract(self):
        _, rules = doc.load_registry(ROOT / "rules")
        r = next(r for r in rules if r["id"] == "ALV-DICT-001")
        self.assertIn("name-refinements", r["requires"])
        self.assertIn("SNVALID", r["test-map"]["negative"]["fixture"])
        self.assertEqual(r["status"], "candidate")

    def test_code_flow_contract(self):
        _, rules = doc.load_registry(ROOT / "rules")
        for ident in ["ALV-CALL-007", "ALV-CALL-107", "ALV-BIND-002"]:
            r = next(r for r in rules if r["id"] == ident)
            self.assertIn("code-flow", r["requires"])
            self.assertIn("correctness", r["profiles"])

    def test_spec_review_covers_all_sections_and_links_known_rules(self):
        _, rules = doc.load_registry(ROOT / "rules")
        source = ("#+VERSION: test\n* 17 Selection Sets and Entity Access\n"
                  "** Function Entry: ENTDEL\n*** Syntax\n(entdel ename)\n"
                  "*** Return Values\nEntity name or nil\n*** Availability\n"
                  "AutoCAD documented; BricsCAD presumed\n"
                  "** Command Entry: LINE\n*** Options\nClose\n"
                  "*** Argument Sequence\npoints then Enter\n")
        records = list(triage.review(source, rules))
        self.assertEqual(len(records), len(list(review.inventory(source))))
        entdel = next(r for r in records if r["heading"].endswith("ENTDEL"))
        self.assertIn("ALV-CAD-118", entdel["specific"])
        self.assertIn("ALV-TYPE-002", entdel["generic"])
        self.assertIn("incomplete", entdel["signals"])
        self.assertTrue(entdel["autocad_mention"] and entdel["bricscad_mention"])
        line = next(r for r in records if r["heading"].endswith("LINE"))
        self.assertIn("automaton-unverified", line["signals"])
        self.assertEqual(len(triage.render_ledger(records).splitlines()), len(records)+1)

    def test_spec_review_sysvar_cases_are_guarded_drafts(self):
        _, rules = doc.load_registry(ROOT / "rules")
        source = ("#+VERSION: test\n* 16 Host Interaction\n"
                  "** System Variable Entry: RO\n*** Type\ninteger\n*** Read-Only\nyes\n"
                  "** System Variable Entry: RW\n*** Type\nshort integer, range 0 to 2\n*** Read-Only\nno\n"
                  "** System Variable Entry: UNCLEAR\n*** Type\ninteger, range 1 or greater\n*** Read-Only\nno\n")
        records = list(triage.review(source, rules))
        cases = list(triage.sysvar_cases(records, source))
        self.assertEqual(len(cases), 2)
        self.assertEqual(cases[0][1], "CAD-102")
        self.assertEqual(cases[1][1], "CAD-103")
        self.assertIn('(setvar "RW" -1)', cases[1])
        self.assertIn('(setvar "RW" 0)', cases[1])
        self.assertTrue(all(c[2].startswith("draft-") for c in cases))

    def test_semantic_decisions_reject_stale_digest_and_unknown_rule(self):
        _, rules = doc.load_registry(ROOT / "rules")
        source = "#+VERSION: test\n* 7 Symbols\n** Function Entry: BOUNDP\n*** Description\nNIL ambiguity.\n"
        records = list(review.inventory(source))
        record = records[-1]
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp) / "decisions.tsv"
            header = "id\tsha256\tstatus\trule-suffixes\tnote\n"
            line = f'{record["id"]}\t{record["sha256"]}\tcandidate\tBIND-114\tNIL ambiguity.\n'
            p.write_text(header + line)
            decisions = triage.load_decisions(p, records, rules)
            ledger = list(triage.review(source, rules, decisions))
            self.assertEqual(ledger[-1]["semantic"]["rules"], ["ALV-BIND-114"])
            for bad in (line.replace(record["sha256"], "0"*64),
                        line.replace("BIND-114", "BAD-999"),
                        line.replace("BIND-114", ""), line + line):
                p.write_text(header + bad)
                with self.assertRaises(ValueError):
                    triage.load_decisions(p, records, rules)
            p.write_text(header + line.replace("candidate", "no-new-rule").replace("BIND-114", ""))
            self.assertEqual(triage.load_decisions(p, records, rules)[record["id"]]["rules"], [])

    def test_errno_documented_readonly_conflict_not_generated_as_rejected_write(self):
        _, rules = doc.load_registry(ROOT / "rules")
        source = "#+VERSION: test\n* 16 Host\n** System Variable Entry: ERRNO\n*** Type\ninteger\n*** Read-Only\nyes\n"
        records = list(triage.review(source, rules))
        self.assertIn("documented-measured-conflict", records[-1]["signals"])
        self.assertNotIn("ALV-CAD-102", records[-1]["generic"])
        self.assertIn("ALV-CAD-136", records[-1]["specific"])
        self.assertEqual(list(triage.sysvar_cases(records, source)), [])

    def test_binary_field_cases_are_target_qualified_and_deterministic(self):
        import csv
        with (ROOT / "tests" / "spec-binary-cases-0.14.87.tsv").open() as stream:
            cases = list(csv.DictReader(stream, delimiter="\t"))
        self.assertEqual(len(cases), 84)
        self.assertEqual(len({(r["operator"], r["rule-suffix"]) for r in cases}), len(cases))
        self.assertFalse(any(r["bits"] == "8" and r["rule-suffix"] == "IO-033" for r in cases))
        self.assertFalse(any(r["operator"] in ("VLE-WRITE-INT64", "VLE-WRITE-INT64-BE")
                             and r["rule-suffix"] == "IO-032" for r in cases))
        self.assertTrue(all(r["status"] == "draft-target-schema-required" for r in cases))
        _, rules = doc.load_registry(ROOT / "rules")
        known = {r["id"]: r for r in rules}
        for c in cases:
            self.assertIn("AutoLISP Spec 0.14.87 / Function Entry: "+c["operator"],
                          known["ALV-"+c["rule-suffix"]]["references"])
            self.assertEqual(len(c["source-sha256"]), 64)

    def test_binary_field_evidence_change_fails_closed(self):
        source = ("#+VERSION: test\n* 24 BricsCAD Extensions\n"
                  "** Function Entry: VLE-WRITE-UINT8\n*** Description\n"
                  "Writes VALUE as a 8-bit unsigned integer, little-endian; one outside the field is wrapped into it.\n"
                  "*** Return Values\nVALUE.\n")
        _, rules = doc.load_registry(ROOT / "rules")
        records = list(triage.review(source, rules))
        cases = list(triage.binary_cases(records, source))
        self.assertEqual(len(cases), 1)
        self.assertEqual(cases[0][1], "IO-032")
        self.assertIn("f -1", cases[0][6])
        for bad in (source.replace("unsigned", "signed"),
                    source.replace("8-bit", "16-bit"),
                    source.replace("wrapped into it", "rejected")):
            with self.assertRaises(ValueError):
                list(triage.binary_cases(list(triage.review(bad, rules)), bad))

    def test_cad_contracts_distinguish_independent_causes(self):
        registry, rules = doc.load_registry(ROOT / "rules")
        by_id = {r["id"]: r for r in rules}
        for suffix, fact, sample in (
            ("DIA-148", "host-state", "T"),
            ("DIA-149", "object-contracts", "NIL"),
            ("OBJ-016", "object-contracts", "0"),
            ("SEL-013", "selection-contracts", "erased"),
            ("DCL-009", "dcl-tiles", "1+"),
            ("GEO-014", "geometry-contracts", "GETPOINTATPARAM"),
            ("CAD-146", "event-contracts", "VLR-PERS-RELEASE")):
            rule = by_id["ALV-"+suffix]
            self.assertIn(fact, rule["requires"])
            self.assertIn(sample.lower(), rule["test-map"]["positive"]["fixture"].lower())
            self.assertEqual(set(rule["test-map"]), {"positive", "negative", "unknown"})
        decisions = (ROOT / "rules" / "spec-review-decisions.tsv").read_text()
        self.assertIn("DIA-144,DIA-145,DIA-146,DIA-151,DIA-152", decisions)
        self.assertIn("DIA-149,DIA-150", decisions)

    def test_spec_derived_candidate_rules(self):
        _, rules = doc.load_registry(ROOT / "rules")
        ids = {r["id"]: r for r in rules}
        for ident in ("ALV-DIA-107", "ALV-CAD-118", "ALV-DCL-002", "ALV-BIND-112", "ALV-DXF-013"):
            r = ids[ident]
            self.assertIn("verified-target-contract", r["applicability"])
            self.assertEqual(r["status"], "candidate")
            self.assertEqual(r["implementation"], "none")
            self.assertTrue(any("AutoLISP Spec" in ref for ref in r["references"]))
            self.assertEqual(set(r["test-map"]), {"positive", "negative", "unknown"})

    def test_extension_contracts_and_measurement_limits(self):
        _, rules = doc.load_registry(ROOT / "rules")
        by_id = {r["id"]: r for r in rules}
        for suffix, fact, sample in (
            ("GEO-016", "geometry-contracts", "island"),
            ("CAD-168", "host-state", "third element"),
            ("TYPE-147", "def-use", "7 No"),
            ("IO-043", "file-contracts", "macOS"),
            ("DIA-161", "abstract-values", "AutoCAD 2022"),
            ("SEL-019", "object-contracts", "already erased"),
            ("CAD-182", "command-traces", "autoEnd NIL")):
            rule = by_id["ALV-"+suffix]
            self.assertIn(fact, rule["requires"])
            self.assertIn(sample.lower(), rule["test-map"]["positive"]["fixture"].lower())
            self.assertEqual(set(rule["test-map"]), {"positive", "negative", "unknown"})
        import csv
        with (ROOT / "rules" / "spec-review-decisions.tsv").open() as stream:
            decisions = {r["id"]: r for r in csv.DictReader(stream, delimiter="\t")}
        for name in ("VL-NANP", "VLE-SUNID", "ACET-UCS-GET"):
            self.assertEqual(decisions["24 BricsCAD Extensions / Function Entry: "+name+"#1"]["status"], "unresolved")

    def test_final_bricscad_extension_review(self):
        registry, rules = doc.load_registry(ROOT / "rules")
        by_id = {r["id"]: r for r in rules}
        for suffix, fact, sample in (
            ("CAD-185", "abstract-values", "1.5"),
            ("DIA-166", "geometry-contracts", "different centers"),
            ("GEO-034", "object-contracts", "without bulge"),
            ("TYPE-157", "def-use", "selectionset records"),
            ("DIA-179", "project-contracts", "equal-key"),
            ("CAD-200", "host-state", "CMDDIA=0"),
            ("IO-050", "file-contracts", "/p/")):
            r = by_id["ALV-"+suffix]
            self.assertIn(fact, r["requires"])
            self.assertIn(sample.lower(), r["test-map"]["positive"]["fixture"].lower())
            self.assertEqual(set(r["test-map"]), {"positive", "negative", "unknown"})
        import csv
        with (ROOT / "rules" / "spec-review-decisions.tsv").open() as stream:
            decisions = {r["id"]: r for r in csv.DictReader(stream, delimiter="\t")}
        with (ROOT / "documentation" / "alv-spec-review-0.14.87.tsv").open() as stream:
            entries = [r for r in csv.DictReader(stream, delimiter="\t")
                       if r["id"].startswith("24 BricsCAD Extensions / Function Entry:")]
        self.assertEqual(len(entries), 534)
        self.assertTrue(all(r["id"] in decisions for r in entries))
        for name in ("DOC_CLIPBOARD", "VL-ENABLE-USER-CANCEL", "VLE-FILE-ENCODING"):
            self.assertEqual(decisions["24 BricsCAD Extensions / Function Entry: "+name+"#1"]["status"], "unresolved")
        for suffix in ("IO-047", "IO-048"):
            r = by_id["ALV-"+suffix]
            self.assertIn("required-parameters-resolved", r["applicability"])

    def test_sysvar_contract_catalogue_is_qualified_and_complete(self):
        import csv
        with (ROOT / "rules" / "spec-sysvar-contracts-0.14.87.tsv").open() as stream:
            catalog = {r["variable"]: r for r in csv.DictReader(stream, delimiter="\t")}
        with (ROOT / "tests" / "spec-sysvar-contract-cases-0.14.87.tsv").open() as stream:
            cases = list(csv.DictReader(stream, delimiter="\t"))
        self.assertEqual(len(catalog), 1840)
        self.assertEqual(len({r["case-id"] for r in cases}), len(cases))
        for r in cases:
            self.assertEqual(r["source-sha256"], catalog[r["variable"]]["source-sha256"])
            self.assertEqual(r["status"], "draft-target-contract-required")
            self.assertTrue(all(r[k] for k in ("target-condition", "positive", "negative", "unknown")))
        self.assertEqual(catalog["CLAUTOLISPCASEINSENSITIVEPATHS"]["native-autocad"], "absent-listed")
        self.assertEqual(catalog["CLAUTOLISPCASEINSENSITIVEPATHS"]["native-bricscad"], "absent-listed")
        self.assertEqual(catalog["OSMODE"]["bit-coded-label"], "yes")
        self.assertIn("bit-label-not-mask", catalog["OSMODE"]["evidence-flags"])
        for n in ("PICKADD", "HPMAXAREAS", "SMOOTHMESHCONVERT"):
            self.assertIn("aggregate-default-outside-interval", catalog[n]["evidence-flags"])
        for n in ("SECURELOAD", "TRUSTEDPATHS", "BACKZ"):
            self.assertIn("read-only", catalog[n]["divergence-axes"])
            self.assertTrue(any(r["variable"] == n and r["predicate"] == "vendor-writability" for r in cases))
        self.assertIn("read-only-prose-conflict-review", catalog["VENDORNAME"]["evidence-flags"])
        self.assertFalse(any(r["variable"] == "VENDORNAME" and r["predicate"] == "kind" for r in cases))
        self.assertEqual(catalog["SAVEFORMAT"]["kind"], "unknown")
        with (ROOT / "tests" / "spec-sysvar-cases-0.14.87.tsv").open() as stream:
            legacy = list(csv.DictReader(stream, delimiter="\t"))
        self.assertFalse(any(r["variable"] in ("SECURELOAD", "TRUSTEDPATHS", "PICKADD", "HPMAXAREAS", "SMOOTHMESHCONVERT") for r in legacy))
        _, rules = doc.load_registry(ROOT / "rules")
        known = {r["id"][4:] for r in rules}
        self.assertTrue(all(r["rule-suffix"] in known for r in cases))

    def test_sysvar_profile_predicates_remain_independent(self):
        _, rules = doc.load_registry(ROOT / "rules")
        by_id = {r["id"]: r for r in rules}
        for suffix, fact, sample in (
            ("SEC-115", "sysvar-contracts", "warns and proceeds"),
            ("DIA-182", "availability", "--autocad"),
            ("CAD-207", "host-state", "drawing A"),
            ("CAD-208", "file-contracts", ".dxf"),
            ("GEO-038", "geometry-contracts", "millimeters"),
            ("IO-053", "file-contracts", "two distinct")):
            r = by_id["ALV-"+suffix]
            self.assertIn(fact, r["requires"])
            self.assertIn(sample.lower(), r["test-map"]["positive"]["fixture"].lower())
            self.assertEqual(set(r["test-map"]), {"positive", "negative", "unknown"})

    def test_command_evidence_catalogue(self):
        import csv
        from collections import Counter
        with (ROOT / "rules" / "spec-command-contracts-0.14.87.tsv").open() as stream:
            catalog = {r["command"]: r for r in csv.DictReader(stream, delimiter="\t")}
        with (ROOT / "tests" / "spec-command-contract-cases-0.14.87.tsv").open() as stream:
            cases = list(csv.DictReader(stream, delimiter="\t"))
        self.assertEqual(len(catalog), 1621)
        self.assertEqual(Counter(r["cador-effect-status"] for r in catalog.values()),
                         {"not-implemented": 1281, "model-no-op": 33, "implemented-listed": 307})
        self.assertEqual(len(cases), 1314)
        self.assertEqual(len({r["case-id"] for r in cases}), len(cases))
        self.assertIn("not documented", catalog["-TEXT"]["autocad-documentation"])
        self.assertIn("present", catalog["-TEXT"]["native-observations"])
        self.assertIn("accoreconsole", catalog["INSERT"]["native-observations"])
        for r in cases:
            source = catalog[r["command"]]
            self.assertEqual(r["source-sha256"], source["source-sha256"])
            self.assertEqual(r["status"], "draft-target-contract-required")
            self.assertEqual(r["rule-suffix"], {"not-implemented": "CMD-020",
                "model-no-op": "CMD-021"}[source["cador-effect-status"]])
            self.assertTrue(all(r[k] for k in ("target-condition", "positive", "negative", "unknown")))
        self.assertEqual(catalog["BIMCLASSIFY"]["cador-effect-status"], "not-implemented")
        self.assertEqual(catalog["-PDFIMPORT"]["cador-effect-status"], "model-no-op")

    def test_command_and_sysvar_cross_contract_rules(self):
        import csv
        _, rules = doc.load_registry(ROOT / "rules")
        by_id = {r["id"]: r for r in rules}
        for suffix, fact, sample in (
            ("CMD-020", "effects", "logging"),
            ("CMD-021", "project-contracts", "imported geometry"),
            ("CMD-022", "host-state", "Blocks palette"),
            ("CMD-023", "host-state", "fixed-height"),
            ("CMD-026", "sysvar-contracts", "BLOCKEDITLOCK"),
            ("CMD-028", "project-contracts", "entire drawing"),
            ("CAD-215", "sysvar-contracts", "PDFIMPORTUSECLIPPING"),
            ("GEO-042", "object-contracts", "BIMOSMODE")):
            r = by_id["ALV-"+suffix]
            self.assertIn(fact, r["requires"])
            fixtures = " ".join(x["fixture"] for x in r["test-map"].values())
            self.assertIn(sample.lower(), fixtures.lower())
            self.assertEqual(set(r["test-map"]), {"positive", "negative", "unknown"})
        with (ROOT / "documentation" / "alv-spec-review-0.14.87.tsv").open() as stream:
            entries = list(csv.DictReader(stream, delimiter="\t"))
        for kind, count in (("command-entry", 50), ("system-variable-entry", 223)):
            self.assertGreaterEqual(sum(r["kind"] == kind and r["semantic-status"] != "pending" for r in entries), count)
        unresolved = {r["id"].split("Entry: ")[-1].split("#")[0] for r in entries
                      if r["semantic-status"] == "unresolved"}
        self.assertTrue({"UNDOCTL", "DYNMODE", "PLINETYPE", "PDFIMPORTMODE"} <= unresolved)

    def test_annotation_and_hatch_review(self):
        import csv
        _, rules = doc.load_registry(ROOT / "rules")
        by_id = {r["id"]: r for r in rules}
        for suffix, fact, sample in (
            ("CAD-217", "sysvar-contracts", "DIMASO"),
            ("CAD-219", "host-state", "DIMLUNIT"),
            ("CAD-221", "object-contracts", "fixed"),
            ("CAD-223", "abstract-values", "::"),
            ("CAD-224", "geometry-contracts", "gap"),
            ("CAD-227", "host-state", "1001"),
            ("CMD-032", "command-traces", "inherited"),
            ("CMD-036", "availability", "obsolete"),
            ("CMD-042", "project-contracts", "subset"),
            ("CMD-044", "object-contracts", "alternate"),
            ("CMD-046", "def-use", "3DSOLID"),
            ("CAD-229", "code-values", "(* pi 2)"),
            ("CALL-007", "code-flow", "TEXTEVAL"),
            ("SEC-001", "taint", "TEXTEVAL")):
            r = by_id["ALV-"+suffix]
            self.assertIn(fact, r["requires"])
            fixtures = " ".join(x["fixture"] for x in r["test-map"].values())
            self.assertIn(sample.lower(), fixtures.lower())
            self.assertEqual(set(r["test-map"]), {"positive", "negative", "unknown"})
        with (ROOT / "documentation" / "alv-spec-review-0.14.87.tsv").open() as stream:
            entries = list(csv.DictReader(stream, delimiter="\t"))
        for kind, count in (("command-entry", 125), ("system-variable-entry", 369)):
            self.assertGreaterEqual(sum(r["kind"] == kind and r["semantic-status"] != "pending" for r in entries), count)
        v = next(r for r in entries if r["id"].endswith("System Variable Entry: TEXTEVAL#1"))
        self.assertTrue({"CAD-229", "CALL-007", "SEC-001"} <= set(v["semantic-rule-suffixes"].split(",")))
        for n in ("DIMLWD", "DIMLWE", "DIMUNIT", "DIMSHO", "ANNOAUTOSCALE"):
            v = next(r for r in entries if r["id"].endswith("System Variable Entry: "+n+"#1"))
            self.assertEqual(v["semantic-status"], "unresolved")

    def test_geometry_command_review_and_source_fixtures(self):
        import csv
        from collections import Counter
        _, rules = doc.load_registry(ROOT / "rules")
        by_id = {r["id"]: r for r in rules}
        for suffix, fact, sample in (
            ("CMD-047", "sysvar-contracts", "CHAMMODE"),
            ("CMD-049", "command-traces", "Quick"),
            ("CMD-050", "lifetimes", "OFFSETERASE"),
            ("CMD-059", "availability", "Lite"),
            ("CMD-064", "abstract-values", "five"),
            ("CMD-070", "project-contracts", "parent"),
            ("CMD-075", "object-contracts", "fixed point"),
            ("CAD-233", "geometry-contracts", "auto-calibration"),
            ("CMD-078", "project-contracts", "protected property")):
            r = by_id["ALV-"+suffix]
            self.assertIn(fact, r["requires"])
            fixtures = " ".join(x["fixture"] for x in r["test-map"].values())
            self.assertIn(sample.lower(), fixtures.lower())
            self.assertEqual(set(r["test-map"]), {"positive", "negative", "unknown"})
        with (ROOT / "tests" / "geometry-command-fixtures.tsv").open() as stream:
            cases = list(csv.DictReader(stream, delimiter="\t"))
        self.assertEqual(len(cases), 24)
        self.assertEqual(len({r["case-id"] for r in cases}), len(cases))
        for r in cases:
            self.assertIn("ALV-"+r["rule-suffix"], by_id)
            self.assertEqual(r["status"], "scenario")
            self.assertEqual(r["expect"], {"positive": "finding", "negative": "no-finding", "unknown": "inconclusive"}[r["kind"]])
            self.assertTrue(r["source"].startswith("(") and r["context"])
        for suffix in {r["rule-suffix"] for r in cases}:
            self.assertEqual(Counter(r["kind"] for r in cases if r["rule-suffix"] == suffix),
                             {"positive": 1, "negative": 1, "unknown": 1})
        with (ROOT / "documentation" / "alv-spec-review-0.14.87.tsv").open() as stream:
            entries = list(csv.DictReader(stream, delimiter="\t"))
        for kind, count in (("command-entry", 224), ("system-variable-entry", 543)):
            self.assertGreaterEqual(sum(r["kind"] == kind and r["semantic-status"] != "pending" for r in entries), count)
        unresolved = {r["id"].split("Entry: ")[-1].split("#")[0] for r in entries if r["semantic-status"] == "unresolved"}
        self.assertTrue({"SELECTIONMODES", "LOFTNORMALS", "SPLINESEGS", "MASSPROPACCURACY"} <= unresolved)

    def test_exchange_command_review_and_source_fixtures(self):
        import csv
        from collections import Counter
        _, rules = doc.load_registry(ROOT / "rules")
        by_id = {r["id"]: r for r in rules}
        for suffix, fact, sample in (
            ("CMD-081", "project-contracts", "xref"),
            ("CMD-083", "geometry-contracts", "units"),
            ("CMD-088", "host-state", "document"),
            ("CAD-237", "sysvar-contracts", "sheet"),
            ("CAD-247", "abstract-values", "DPI"),
            ("CAD-251", "file-contracts", "IDS"),
            ("CAD-255", "geometry-contracts", "coordinates"),
            ("CAD-262", "file-contracts", "relative")):
            r = by_id["ALV-"+suffix]
            self.assertIn(fact, r["requires"])
            fixtures = " ".join(x["fixture"] for x in r["test-map"].values())
            self.assertIn(sample.lower(), fixtures.lower())
            self.assertEqual(set(r["test-map"]), {"positive", "negative", "unknown"})
        with (ROOT / "tests" / "exchange-command-fixtures.tsv").open() as stream:
            cases = list(csv.DictReader(stream, delimiter="\t"))
        self.assertEqual(len(cases), 24)
        self.assertEqual(len({r["case-id"] for r in cases}), len(cases))
        for r in cases:
            self.assertIn("ALV-"+r["rule-suffix"], by_id)
            self.assertEqual(r["status"], "scenario")
            self.assertEqual(r["expect"], {"positive": "finding", "negative": "no-finding", "unknown": "inconclusive"}[r["kind"]])
            self.assertTrue(r["source"].startswith("(") and r["context"])
        for suffix in {r["rule-suffix"] for r in cases}:
            self.assertEqual(Counter(r["kind"] for r in cases if r["rule-suffix"] == suffix),
                             {"positive": 1, "negative": 1, "unknown": 1})
        with (ROOT / "documentation" / "alv-spec-review-0.14.87.tsv").open() as stream:
            entries = list(csv.DictReader(stream, delimiter="\t"))
        for kind, count in (("command-entry", 324), ("system-variable-entry", 701)):
            self.assertGreaterEqual(sum(r["kind"] == kind and r["semantic-status"] != "pending" for r in entries), count)
        unresolved = {r["id"].split("Entry: ")[-1].split("#")[0] for r in entries if r["semantic-status"] == "unresolved"}
        self.assertTrue({"DWFVERSION", "EXPORTACISFORMATVERSION", "EXPORTGEOMETRYFLAGS", "RECOVERAUTO"} <= unresolved)

    def test_reference_command_review_and_source_fixtures(self):
        import csv
        from collections import Counter
        _, rules = doc.load_registry(ROOT / "rules")
        by_id = {r["id"]: r for r in rules}
        for suffix, fact, sample in (
            ("CMD-098", "project-contracts", "source"),
            ("CMD-102", "def-use", "default"),
            ("CMD-104", "object-contracts", "xdata"),
            ("CMD-107", "sysvar-contracts", "BACTIONBARMODE"),
            ("CMD-118", "file-contracts", "spreadsheet"),
            ("CMD-124", "host-state", "partial"),
            ("CMD-132", "object-contracts", "instance"),
            ("CAD-267", "project-contracts", "reassociate"),
            ("CAD-282", "geometry-contracts", "DMUPDATE"),
            ("CAD-284", "project-contracts", "interference")):
            r = by_id["ALV-"+suffix]
            self.assertIn(fact, r["requires"])
            fixtures = " ".join(x["fixture"] for x in r["test-map"].values())
            self.assertIn(sample.lower(), fixtures.lower())
            self.assertEqual(set(r["test-map"]), {"positive", "negative", "unknown"})
        refs = by_id["ALV-CMD-092"]["references"]
        for command in ("-INSERTLAYOUT", "INSERTLAYOUT", "-INSERTMULTIPLELAYOUT"):
            self.assertIn("AutoLISP Spec 0.14.87 / Command Entry: "+command, refs)
        with (ROOT / "tests" / "reference-command-fixtures.tsv").open() as stream:
            cases = list(csv.DictReader(stream, delimiter="\t"))
        self.assertEqual(len(cases), 30)
        self.assertEqual(len({r["case-id"] for r in cases}), len(cases))
        for r in cases:
            self.assertIn("ALV-"+r["rule-suffix"], by_id)
            self.assertEqual(r["status"], "scenario")
            self.assertEqual(r["expect"], {"positive": "finding", "negative": "no-finding", "unknown": "inconclusive"}[r["kind"]])
            self.assertTrue(r["source"].startswith("(") and r["context"])
        for suffix in {r["rule-suffix"] for r in cases}:
            self.assertEqual(Counter(r["kind"] for r in cases if r["rule-suffix"] == suffix),
                             {"positive": 1, "negative": 1, "unknown": 1})
        with (ROOT / "documentation" / "alv-spec-review-0.14.87.tsv").open() as stream:
            entries = list(csv.DictReader(stream, delimiter="\t"))
        for kind, count in (("command-entry", 490), ("system-variable-entry", 805)):
            self.assertGreaterEqual(sum(r["kind"] == kind and r["semantic-status"] != "pending" for r in entries), count)
        unresolved = {r["id"].split("Entry: ")[-1].split("#")[0] for r in entries if r["semantic-status"] == "unresolved"}
        self.assertTrue({"PARAMETERCOPYMODE", "CONSTRAINTBARMODE", "DMRECOGNIZE", "BOMFILTERSETTINGS"} <= unresolved)

    def test_bim_mechanical_review_and_source_fixtures(self):
        import csv
        from collections import Counter
        _, rules = doc.load_registry(ROOT / "rules")
        by_id = {r["id"]: r for r in rules}
        for suffix, fact, sample in (
            ("CMD-142", "geometry-contracts", "UCS"),
            ("CMD-154", "project-contracts", "Entire drawing"),
            ("CMD-162", "geometry-contracts", "coplanar"),
            ("CMD-164", "def-use", "Automatic"),
            ("CMD-171", "object-contracts", "nonassociative"),
            ("CMD-175", "geometry-contracts", "point"),
            ("CMD-184", "command-traces", "tube radius"),
            ("CMD-188", "lifetimes", "edge"),
            ("CMD-205", "file-contracts", "units"),
            ("CAD-293", "abstract-values", "minimum"),
            ("CAD-303", "geometry-contracts", "bend"),
            ("CAD-307", "geometry-contracts", "thickness")):
            r = by_id["ALV-"+suffix]
            self.assertIn(fact, r["requires"])
            fixtures = " ".join(x["fixture"] for x in r["test-map"].values())
            self.assertIn(sample.lower(), fixtures.lower())
            self.assertEqual(set(r["test-map"]), {"positive", "negative", "unknown"})
        refs = by_id["ALV-CMD-154"]["references"]
        self.assertIn("AutoLISP Spec 0.14.87 / Command Entry: BIMPROPAGATE", refs)
        pairs = by_id["ALV-CAD-307"]["references"]
        self.assertEqual(len(pairs), 38)
        self.assertIn("AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTTABLENGTHTYPE", pairs)
        self.assertIn("AutoLISP Spec 0.14.87 / System Variable Entry: SMDEFAULTTABLENGTHVALUE", pairs)
        with (ROOT / "tests" / "bim-mechanical-fixtures.tsv").open() as stream:
            cases = list(csv.DictReader(stream, delimiter="\t"))
        self.assertEqual(len(cases), 36)
        self.assertEqual(len({r["case-id"] for r in cases}), len(cases))
        for r in cases:
            self.assertIn("ALV-"+r["rule-suffix"], by_id)
            self.assertEqual(r["status"], "scenario")
            self.assertEqual(r["expect"], {"positive": "finding", "negative": "no-finding", "unknown": "inconclusive"}[r["kind"]])
            self.assertTrue(r["source"].startswith("(") and r["context"])
        for suffix in {r["rule-suffix"] for r in cases}:
            self.assertEqual(Counter(r["kind"] for r in cases if r["rule-suffix"] == suffix),
                             {"positive": 1, "negative": 1, "unknown": 1})
        with (ROOT / "documentation" / "alv-spec-review-0.14.87.tsv").open() as stream:
            entries = list(csv.DictReader(stream, delimiter="\t"))
        for kind, count in (("command-entry", 667), ("system-variable-entry", 967)):
            self.assertGreaterEqual(sum(r["kind"] == kind and r["semantic-status"] != "pending" for r in entries), count)
        unresolved = {r["id"].split("Entry: ")[-1].split("#")[0] for r in entries if r["semantic-status"] == "unresolved"}
        pending_bim = [r["id"] for r in entries if r["kind"] == "command-entry" and r["semantic-status"] == "pending" and r["id"].split("Entry: ")[-1].startswith(("BIM", "BM", "DM", "SM", "DC", "GC", "AUTOCONSTRAIN", "GEOMCONSTRAINT", "DIMCONSTRAINT"))]
        self.assertEqual(pending_bim, [])
        self.assertTrue({"SMDEFAULTHEMGAPVALUE", "SMDEFAULTGUSSETDEPTHVALUE", "SMSMARTFEATURES", "BIMPATCH"} <= unresolved)

    def test_reactor_render_review_and_source_fixtures(self):
        import csv
        from collections import Counter
        _, rules = doc.load_registry(ROOT / "rules")
        by_id = {r["id"]: r for r in rules}
        for suffix, fact, sample in (
            ("CAD-313", "event-contracts", "commandWillStart"),
            ("CAD-314", "callback-graph", "dotted"),
            ("CAD-319", "project-contracts", "reactor"),
            ("CAD-320", "def-use", "group"),
            ("CAD-323", "event-contracts", "ename"),
            ("CAD-325", "host-state", "ENTMOD"),
            ("CAD-326", "callback-graph", "BricsCAD"),
            ("CAD-330", "event-contracts", "will-change"),
            ("CMD-220", "sysvar-contracts", "perspective"),
            ("CMD-222", "file-contracts", "disk image"),
            ("CMD-247", "project-contracts", "layout"),
            ("CAD-337", "object-contracts", "draft"),
            ("CAD-339", "geometry-contracts", "WCS"),
            ("CAD-344", "project-contracts", "download"),
            ("CAD-363", "selection-contracts", "points")):
            r = by_id["ALV-"+suffix]
            self.assertIn(fact, r["requires"])
            fixtures = " ".join(x["fixture"] for x in r["test-map"].values())
            self.assertIn(sample.lower(), fixtures.lower())
            self.assertEqual(set(r["test-map"]), {"positive", "negative", "unknown"})
        with (ROOT / "tests" / "reactor-render-fixtures.tsv").open() as stream:
            cases = list(csv.DictReader(stream, delimiter="\t"))
        self.assertEqual(len(cases), 45)
        self.assertEqual(len({r["case-id"] for r in cases}), len(cases))
        for r in cases:
            self.assertIn("ALV-"+r["rule-suffix"], by_id)
            self.assertEqual(r["status"], "scenario")
            self.assertEqual(r["expect"], {"positive": "finding", "negative": "no-finding", "unknown": "inconclusive"}[r["kind"]])
            self.assertTrue(r["source"].startswith("(") and r["context"])
        for suffix in {r["rule-suffix"] for r in cases}:
            self.assertEqual(Counter(r["kind"] for r in cases if r["rule-suffix"] == suffix),
                             {"positive": 1, "negative": 1, "unknown": 1})
        with (ROOT / "documentation" / "alv-spec-review-0.14.87.tsv").open() as stream:
            entries = list(csv.DictReader(stream, delimiter="\t"))
        for kind, count in (("command-entry", 786), ("system-variable-entry", 1165)):
            self.assertGreaterEqual(sum(r["kind"] == kind and r["semantic-status"] != "pending" for r in entries), count)
        unresolved = {r["id"].split("Entry: ")[-1].split("#")[0] for r in entries if r["semantic-status"] == "unresolved"}
        self.assertTrue({"POINTCLOUDEYEDOMELIGHTING", "VIEWMODE", "LIGHTINGUNITS", "VLR-SET-NOTIFICATION", "SPOTLIGHT"} <= unresolved)
        source_rows = {r["id"]: r for r in entries}
        with (ROOT / "rules" / "spec-reactor-event-contracts-0.14.87.tsv").open() as stream:
            event_rows = list(csv.DictReader(stream, delimiter="\t"))
        self.assertEqual(len(event_rows), 48)
        self.assertEqual(len({(r["family"], r["event"]) for r in event_rows}), len(event_rows))
        self.assertEqual(sum(r["event"] == "*" for r in event_rows), 19)
        for r in event_rows:
            self.assertEqual(r["source-sha256"], source_rows[r["source-id"]]["sha256"])
            self.assertIn(r["status"], {"partial", "measured", "documented", "unresolved", "model-only"})
            self.assertTrue(r["target-qualification"] and r["notes"])
            if r["event"] == "*":
                self.assertEqual(r["payload"], "unknown")
                self.assertEqual(r["status"], "partial")
        table = {(r["family"], r["event"]): r for r in event_rows}
        self.assertEqual(table[("document", ":vlr-beginDocumentClose")]["status"], "unresolved")
        self.assertEqual(table[("veto", ":vlr-commandWillStart")]["status"], "model-only")
        self.assertEqual(table[("acdb", ":vlr-objectModified")]["status"], "measured")
        self.assertEqual(table[("toolbar", ":vlr-toolbarBitmapSizeChanged")]["status"], "documented")

    def test_document_ui_review_and_source_fixtures(self):
        import csv
        from collections import Counter
        registry, rules = doc.load_registry(ROOT / "rules")
        by_id = {r["id"]: r for r in rules}
        for prefix, start, end in (("CAD", 369, 395), ("CMD", 263, 296)):
            for n in range(start, end + 1):
                r = by_id[f"ALV-{prefix}-{n}"]
                self.assertIn("target", r["requires"])
                self.assertIn("code-flow", r["requires"])
                self.assertEqual(set(r["test-map"]), {"positive", "negative", "unknown"})
        for suffix, fact, sample in (
            ("CAD-369", "file-contracts", "exclusive"),
            ("CAD-372", "sysvar-contracts", "VISRETAIN=1"),
            ("CAD-378", "availability", "restart"),
            ("CAD-380", "project-contracts", "dependency"),
            ("CAD-384", "file-contracts", "relative"),
            ("CAD-389", "def-use", "cwd"),
            ("CMD-263", "project-contracts", "manifest"),
            ("CMD-266", "lifetimes", "reopened"),
            ("CMD-268", "host-state", "UNDO"),
            ("CMD-273", "def-use", "transfer"),
            ("CMD-279", "file-contracts", "SHX"),
            ("CMD-282", "host-state", "period"),
            ("CMD-288", "taint", "destination"),
            ("CMD-295", "host-state", "closed")):
            r = by_id["ALV-"+suffix]
            self.assertIn(fact, r["requires"])
            self.assertIn(sample.lower(), " ".join(x["fixture"] for x in r["test-map"].values()).lower())
        with (ROOT / "tests" / "document-ui-fixtures.tsv").open() as stream:
            cases = list(csv.DictReader(stream, delimiter="\t"))
        self.assertEqual(len(cases), 45)
        self.assertEqual(len({r["case-id"] for r in cases}), len(cases))
        for r in cases:
            self.assertIn("ALV-"+r["rule-suffix"], by_id)
            self.assertEqual(r["status"], "scenario")
            self.assertEqual(r["expect"], {"positive": "finding", "negative": "no-finding", "unknown": "inconclusive"}[r["kind"]])
            self.assertTrue(r["source"].startswith("(") and r["context"])
        for suffix in {r["rule-suffix"] for r in cases}:
            self.assertEqual(Counter(r["kind"] for r in cases if r["rule-suffix"] == suffix),
                             {"positive": 1, "negative": 1, "unknown": 1})
        with (ROOT / "documentation" / "alv-spec-review-0.14.87.tsv").open() as stream:
            entries = list(csv.DictReader(stream, delimiter="\t"))
        for kind, count in (("command-entry", 844), ("system-variable-entry", 1222)):
            self.assertGreaterEqual(sum(r["kind"] == kind and r["semantic-status"] != "pending" for r in entries), count)
        unresolved = {r["id"].split("Entry: ")[-1].split("#")[0] for r in entries if r["semantic-status"] == "unresolved"}
        self.assertTrue({"RE_INIT", "DBCSTATE", "RUNASLEVEL", "SIGVALIDATE", "-SIGVALIDATE"} <= unresolved)

    def test_civil_terrain_cloud_review_and_source_fixtures(self):
        import csv
        from collections import Counter
        _, rules = doc.load_registry(ROOT / "rules")
        by_id = {r["id"]: r for r in rules}
        for prefix, start, end in (("CAD", 396, 421), ("CMD", 297, 410)):
            for n in range(start, end + 1):
                r = by_id[f"ALV-{prefix}-{n}"]
                self.assertIn("target", r["requires"])
                self.assertIn("code-flow", r["requires"])
                self.assertEqual(set(r["test-map"]), {"positive", "negative", "unknown"})
        for suffix, fact, sample in (
            ("CAD-398", "geometry-contracts", "crossing"),
            ("CAD-401", "project-contracts", "chord"),
            ("CAD-408", "abstract-values", "delimiter"),
            ("CAD-412", "geometry-contracts", "WCS"),
            ("CAD-416", "geometry-contracts", "squared"),
            ("CMD-297", "file-contracts", "format"),
            ("CMD-303", "geometry-contracts", "flatten"),
            ("CMD-310", "geometry-contracts", "equation"),
            ("CMD-321", "project-contracts", "interpolated"),
            ("CMD-327", "lifetimes", "original"),
            ("CMD-330", "geometry-contracts", "base"),
            ("CMD-335", "project-contracts", "elevation"),
            ("CMD-343", "abstract-values", "-90"),
            ("CMD-357", "file-contracts", "V21"),
            ("CMD-365", "command-traces", "rotation"),
            ("CMD-367", "host-state", "running"),
            ("CMD-373", "file-contracts", "coverage"),
            ("CMD-377", "object-contracts", "normal"),
            ("CMD-386", "project-contracts", "HSPC"),
            ("CMD-397", "host-state", "live section"),
            ("CMD-399", "sysvar-contracts", "3DOSMODE")):
            r = by_id["ALV-"+suffix]
            self.assertIn(fact, r["requires"])
            self.assertIn(sample.lower(), " ".join(x["fixture"] for x in r["test-map"].values()).lower())
        with (ROOT / "tests" / "civil-terrain-cloud-fixtures.tsv").open() as stream:
            cases = list(csv.DictReader(stream, delimiter="\t"))
        self.assertEqual(len(cases), 78)
        self.assertEqual(len({r["case-id"] for r in cases}), len(cases))
        for r in cases:
            self.assertIn("ALV-"+r["rule-suffix"], by_id)
            self.assertEqual(r["status"], "scenario")
            self.assertEqual(r["expect"], {"positive": "finding", "negative": "no-finding", "unknown": "inconclusive"}[r["kind"]])
            self.assertTrue(r["source"].startswith("(") and r["context"])
        for suffix in {r["rule-suffix"] for r in cases}:
            self.assertEqual(Counter(r["kind"] for r in cases if r["rule-suffix"] == suffix),
                             {"positive": 1, "negative": 1, "unknown": 1})
        with (ROOT / "documentation" / "alv-spec-review-0.14.87.tsv").open() as stream:
            entries = list(csv.DictReader(stream, delimiter="\t"))
        for kind, count in (("command-entry", 941), ("system-variable-entry", 1264)):
            self.assertGreaterEqual(sum(r["kind"] == kind and r["semantic-status"] != "pending" for r in entries), count)
        unresolved = {r["id"].split("Entry: ")[-1].split("#")[0] for r in entries if r["semantic-status"] == "unresolved"}
        self.assertTrue({"CVASSOCIATIVITY", "CVGRADEUNITPREC", "GEOCSMAPPRIORITY", "GEOMAPKEY", "POINTCLOUDEXPORT", "-POINTCLOUDATTACH", "POINTCLOUDPOINTSIZE_PLUS"} <= unresolved)

    def test_primitive_mesh_review_and_source_fixtures(self):
        import csv
        from collections import Counter
        _, rules = doc.load_registry(ROOT / "rules")
        by_id = {r["id"]: r for r in rules}
        for prefix, start, end in (("CAD", 422, 471), ("CMD", 411, 493)):
            for n in range(start, end + 1):
                r = by_id[f"ALV-{prefix}-{n}"]
                self.assertIn("target", r["requires"])
                self.assertIn("code-flow", r["requires"])
                self.assertEqual(set(r["test-map"]), {"positive", "negative", "unknown"})
        for suffix, fact, sample in (
            ("CAD-424", "geometry-contracts", "elevation"),
            ("CAD-430", "geometry-contracts", "degree"),
            ("CAD-436", "project-contracts", "comprehensive"),
            ("CAD-438", "sysvar-contracts", "override"),
            ("CAD-444", "abstract-values", "degrees"),
            ("CAD-461", "abstract-values", "1e20"),
            ("CMD-411", "geometry-contracts", "noncollinear"),
            ("CMD-417", "abstract-values", "interval"),
            ("CMD-419", "availability", "Lite"),
            ("CMD-428", "abstract-values", "absolute"),
            ("CMD-438", "host-state", "baseline"),
            ("CMD-442", "selection-contracts", "triangular"),
            ("CMD-448", "geometry-contracts", "contiguous"),
            ("CMD-450", "abstract-values", "sweep"),
            ("CMD-474", "object-contracts", "split"),
            ("CMD-478", "project-contracts", "history"),
            ("CMD-485", "geometry-contracts", "scale")):
            r = by_id["ALV-"+suffix]
            self.assertIn(fact, r["requires"])
            self.assertIn(sample.lower(), " ".join(x["fixture"] for x in r["test-map"].values()).lower())
        with (ROOT / "tests" / "primitive-mesh-fixtures.tsv").open() as stream:
            cases = list(csv.DictReader(stream, delimiter="\t"))
        self.assertEqual(len(cases), 72)
        self.assertEqual(len({r["case-id"] for r in cases}), len(cases))
        for r in cases:
            self.assertIn("ALV-"+r["rule-suffix"], by_id)
            self.assertEqual(r["status"], "scenario")
            self.assertEqual(r["expect"], {"positive": "finding", "negative": "no-finding", "unknown": "inconclusive"}[r["kind"]])
            self.assertTrue(r["source"].startswith("(") and r["context"])
        for suffix in {r["rule-suffix"] for r in cases}:
            self.assertEqual(Counter(r["kind"] for r in cases if r["rule-suffix"] == suffix),
                             {"positive": 1, "negative": 1, "unknown": 1})
        with (ROOT / "documentation" / "alv-spec-review-0.14.87.tsv").open() as stream:
            entries = list(csv.DictReader(stream, delimiter="\t"))
        for kind, count in (("command-entry", 1033), ("system-variable-entry", 1321)):
            self.assertGreaterEqual(sum(r["kind"] == kind and r["semantic-status"] != "pending" for r in entries), count)
        unresolved = {r["id"].split("Entry: ")[-1].split("#")[0] for r in entries if r["semantic-status"] == "unresolved"}
        self.assertTrue({"SPACHECKLEVEL", "SPAUSEFACETRES", "FITLINEFITARCMODE", "AI_BOX", "ELEV", "RULESURF"} <= unresolved)

    def test_plot_publication_review_and_source_fixtures(self):
        import csv
        from collections import Counter
        registry, rules = doc.load_registry(ROOT / "rules")
        by_id = {r["id"]: r for r in rules}
        for prefix, start, end in (("CAD", 472, 491), ("CMD", 494, 502)):
            for n in range(start, end + 1):
                r = by_id[f"ALV-{prefix}-{n}"]
                self.assertIn("target", r["requires"])
                self.assertIn("code-flow", r["requires"])
                self.assertIn("verified-target-contract", r["applicability"])
                if prefix == "CMD" and n <= 502:
                    self.assertEqual(r["status"], "verified")
                    self.assertEqual(r["implementation"], "available")
                else:
                    self.assertEqual(r["status"], "candidate")
                self.assertEqual(set(r["test-map"]), {"positive", "negative", "unknown"})
        for suffix, fact, sample in (
            ("CAD-473", "effects", "completion"),
            ("CAD-475", "object-contracts", "template-free"),
            ("CAD-478", "geometry-contracts", "printable-area"),
            ("CAD-485", "abstract-values", "megabytes"),
            ("CAD-489", "geometry-contracts", "zero scale factor"),
            ("CAD-490", "geometry-contracts", "pixels"),
            ("CMD-494", "object-contracts", "drawing"),
            ("CMD-497", "host-state", "FILEDIA"),
            ("CMD-500", "host-state", "printer"),
            ("CMD-501", "selection-contracts", "viewport")):
            r = by_id["ALV-"+suffix]
            self.assertIn(fact, r["requires"])
            self.assertIn(sample.lower(), " ".join(
                x["fixture"] for x in r["test-map"].values()).lower())
        for suffix in ("CAD-476", "CAD-488", "CMD-499"):
            self.assertIn("security", by_id["ALV-"+suffix]["profiles"])
        with (ROOT / "tests" / "plot-publication-fixtures.tsv").open() as stream:
            cases = list(csv.DictReader(stream, delimiter="\t"))
        self.assertEqual(len(cases), 30)
        self.assertEqual(len({r["case-id"] for r in cases}), len(cases))
        for r in cases:
            self.assertIn("ALV-"+r["rule-suffix"], by_id)
            self.assertEqual(r["status"], "scenario")
            self.assertEqual(r["expect"], {
                "positive": "finding", "negative": "no-finding",
                "unknown": "inconclusive"}[r["kind"]])
            self.assertTrue(r["source"].startswith("(") and r["context"])
        for suffix in {r["rule-suffix"] for r in cases}:
            self.assertEqual(Counter(r["kind"] for r in cases
                                     if r["rule-suffix"] == suffix),
                             {"positive": 1, "negative": 1, "unknown": 1})
        with (ROOT / "documentation" / "alv-spec-review-0.14.87.tsv").open() as stream:
            entries = list(csv.DictReader(stream, delimiter="\t"))
        for kind, count in (("command-entry", 1047), ("system-variable-entry", 1366)):
            self.assertGreaterEqual(sum(r["kind"] == kind and
                                        r["semantic-status"] != "pending" for r in entries), count)
        unresolved = {r["id"].split("Entry: ")[-1].split("#")[0] for r in entries
                      if r["semantic-status"] == "unresolved"}
        self.assertTrue({"BGCOREPUBLISH", "PLOTROTMODE", "SVGCOLORPOLICY",
                         "SVGDEFAULTIMAGEEXTENSION", "SVGGENERICFONTFAMILY",
                         "SVGIMAGEURL", "SVGPRECISION"} <= unresolved)

    def test_residual_cad_review_and_source_fixtures(self):
        import csv
        from collections import Counter
        _, rules = doc.load_registry(ROOT / "rules")
        known = {r["id"]: r for r in rules}
        with (ROOT / "documentation/alv-spec-review-0.14.87.tsv").open() as stream:
            ledger = {r["id"]: r for r in csv.DictReader(stream, delimiter="\t")}
        for kind, expected in (("system-variable-entry", 1840), ("command-entry", 1621)):
            rows = [r for r in ledger.values() if r["kind"] == kind]
            self.assertEqual(len(rows), expected)
            self.assertFalse(any(r["semantic-status"] == "pending" for r in rows))
            self.assertTrue(all(r["semantic-note"] and r["semantic-rule-suffixes"] for r in rows))
            # The existence of a decision is not evidence that the contract is resolved.
            self.assertTrue(any(r["semantic-status"] == "unresolved" for r in rows))
        with (ROOT / "rules/spec-review-decisions.tsv").open() as stream:
            decisions = list(csv.DictReader(stream, delimiter="\t"))
        residual = [r for r in decisions if ledger[r["id"]]["kind"] in
                    ("system-variable-entry", "command-entry")][-1048:]
        self.assertEqual(Counter(ledger[r["id"]]["kind"] for r in residual),
                         {"system-variable-entry": 474, "command-entry": 574})
        for r in residual:
            self.assertEqual(r["sha256"], ledger[r["id"]]["sha256"])
            self.assertIn("Source synopsis:", r["note"])
            if r["status"] == "unresolved":
                self.assertIn("Evidence needed:", r["note"])
        ids = {f"CAD-{n}" for n in range(492, 517)} | {f"CMD-{n}" for n in range(503, 539)}
        for suffix in ids:
            rule = known["ALV-" + suffix]
            if suffix.startswith("CMD-") and int(suffix[4:]) <= 526:
                self.assertEqual(rule["status"], "verified")
                self.assertEqual(rule["implementation"], "available")
            else:
                self.assertEqual(rule["status"], "candidate")
            self.assertIn("verified-target-contract", rule["applicability"])
            self.assertIn("target", rule["requires"])
            self.assertEqual(set(rule["test-map"]), {"positive", "negative", "unknown"})
        with (ROOT / "tests/residual-cad-fixtures.tsv").open() as stream:
            fixtures = list(csv.DictReader(stream, delimiter="\t"))
        self.assertEqual(len(fixtures), 3 * len(ids))
        self.assertEqual(len({r["case-id"] for r in fixtures}), len(fixtures))
        self.assertEqual({r["rule-suffix"] for r in fixtures}, ids)
        for suffix in ids:
            self.assertEqual(Counter(r["kind"] for r in fixtures if r["rule-suffix"] == suffix),
                             {"positive": 1, "negative": 1, "unknown": 1})
        for r in fixtures:
            self.assertEqual(r["status"], "scenario")
            self.assertEqual(r["expect"], {"positive": "finding", "negative": "no-finding",
                                           "unknown": "inconclusive"}[r["kind"]])
            self.assertTrue(r["source"].startswith("(") and r["context"])

    def test_complete_section_decisions_and_evidence_worklist(self):
        import csv
        from collections import Counter
        def read(path):
            with (ROOT / path).open(encoding="utf-8", newline="") as stream:
                return list(csv.DictReader(stream, delimiter="\t"))
        ledger = read("documentation/alv-spec-review-0.14.87.tsv")
        self.assertEqual(len(ledger), 4727)
        self.assertFalse(any(r["semantic-status"] == "pending" for r in ledger))
        self.assertTrue(all(r["semantic-note"] for r in ledger))
        unresolved = {r["id"]: r["sha256"] for r in ledger
                      if r["semantic-status"] == "unresolved"}
        backlog = read("rules/spec-evidence-backlog-0.14.87.tsv")
        self.assertEqual({r["id"]: r["sha256"] for r in backlog}, unresolved)
        self.assertTrue(all(r["verification"] == "unverified" for r in backlog))
        cases = read("tests/rule-fixture-worklist.tsv")
        _, rules = doc.load_registry(ROOT / "rules")
        self.assertEqual({r["id"] for r in cases},
                         {t["id"] for rule in rules for t in rule["test-map"].values()})
        self.assertTrue(all(r["execution"] == "scenario-only" for r in cases))

    def test_lisp_prior_art_crosswalk_and_dialect_scenarios(self):
        import csv
        from collections import Counter
        def read(path):
            with (ROOT / path).open(encoding="utf-8", newline="") as stream:
                return list(csv.DictReader(stream, delimiter="\t"))
        _, rules = doc.load_registry(ROOT / "rules")
        known = {r["id"][4:] for r in rules}
        rows = read("rules/lisp-prior-art-crosswalk.tsv")
        self.assertEqual(len(rows), len({(r["tool"], r["external-id"]) for r in rows}))
        self.assertEqual(Counter(r["tool"] for r in rows),
                         {"mallet": 48, "ocicl": 49, "sift": 111,
                          "lisp-critic": 112, "autolisp-lint": 19})
        self.assertEqual(Counter(r["disposition"] for r in rows),
                         {"reject": 165, "adapt": 81, "policy": 81, "mapped": 8, "defer": 4})
        for row in rows:
            with self.subTest(tool=row["tool"], rule=row["external-id"]):
                links = set(filter(None, row["alv-rule-suffixes"].split(",")))
                self.assertTrue(row["note"] and row["name"])
                self.assertLessEqual(links, known)
                if row["disposition"] == "reject":
                    self.assertFalse(links)
                elif row["disposition"] != "defer":
                    self.assertTrue(links)
        cases = read("tests/lisp-prior-art-fixtures.tsv")
        self.assertEqual(len(cases), 18)
        self.assertEqual(len(cases), len({r["id"] for r in cases}))
        for case in cases:
            self.assertTrue(case["source"] and case["context"])
            if case["rule-suffix"] == "rewrite-guard":
                self.assertEqual(case["expect"], "no-rewrite")
            else:
                self.assertIn(case["rule-suffix"], known)
                self.assertIn(case["expect"], {"finding", "no-finding", "inconclusive"})
        indexed = {r["id"]: r["expect"] for r in cases}
        for name in ("DYNAMIC-ARG", "DYNAMIC-WRITE", "NIL-LOCAL", "LAST-LIST",
                     "UNDO-CALLER", "UNDO-NO-POLICY"):
            self.assertEqual(indexed[name], "no-finding")
        for name in ("DYNAMIC-OPEN", "UNDO-UNKNOWN", "COMMAND-UNKNOWN"):
            self.assertEqual(indexed[name], "inconclusive")
        undo = next(r for r in rules if r["id"] == "ALV-RES-112")
        self.assertEqual(undo["profiles"], ["architecture"])
        self.assertIn("required-parameters-resolved", undo["applicability"])

    def test_phase1_evidence_refinements_preserve_open_obligations(self):
        import csv
        def read(path):
            with (ROOT / path).open(encoding="utf-8", newline="") as stream:
                return list(csv.DictReader(stream, delimiter="\t"))
        backlog = {row["id"]: row for row in read("rules/spec-evidence-backlog-0.14.87.tsv")}
        refinements = read("rules/spec-evidence-refinements-0.14.87.tsv")
        self.assertEqual(len(refinements), 6)
        self.assertEqual(len(refinements), len({row["id"] for row in refinements}))
        for row in refinements:
            source = backlog[row["id"]]
            self.assertEqual(row["sha256"], source["sha256"])
            self.assertEqual(row["rule-suffixes"], source["rule-suffixes"])
            self.assertEqual(row["disposition"], "partial-documentation")
            self.assertEqual(source["verification"], "unverified")
            self.assertTrue(all(url.startswith(("https://help.autodesk.com/",
                                                   "https://developer.bricsys.com/",
                                                   "https://help.bricsys.com/"))
                                for url in row["source"].split(";")))
            self.assertTrue(all(row[key] for key in ("target", "documented-facts",
                                                    "remaining-obligation", "probe-scenario")))

    def test_nil_value_semantics_require_explicit_binding_policy(self):
        registry, rules = doc.load_registry(ROOT / "rules")
        rule = next(r for r in rules if r["id"] == "ALV-BIND-001")
        self.assertEqual(rule["revision"], 2)
        self.assertEqual(rule["profiles"], ["architecture"])
        self.assertIn("policy-selected", rule["applicability"])
        self.assertIn("required-parameters-resolved", rule["applicability"])
        self.assertIn("project-contracts", rule["requires"])
        self.assertNotIn("architecture", registry["default-profiles"])
        self.assertIn("intentional absent/NIL", rule["test-map"]["negative"]["fixture"])
        nonnil = next(r for r in rules if r["id"] == "ALV-BIND-003")
        self.assertIn("non-NIL", nonnil["title"])
        projection = next(r for r in rules if r["id"] == "ALV-BIND-114")
        self.assertIn("BOUNDP", projection["title"])

    def test_inventory_identity_digest_and_duplicate_headings(self):
        source = "preamble\n* A\n** Function Entry: X\n*** Notes\none\n** Function Entry: X\ntwo\n"
        records = list(review.inventory(source))
        self.assertEqual(len(records), 4)
        self.assertEqual(len({r["id"] for r in records}), 4)
        changed = list(review.inventory(source.replace("one", "changed")))
        self.assertEqual(records[2]["id"], changed[2]["id"])
        self.assertNotEqual(records[2]["sha256"], changed[2]["sha256"])
        self.assertEqual(records[3]["sha256"], changed[3]["sha256"])


if __name__ == "__main__":
    unittest.main()
