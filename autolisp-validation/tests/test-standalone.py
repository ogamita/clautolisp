"""Exercise a relocated executable or the launcher in an installed prefix."""
import errno
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import xml.etree.ElementTree as ET


def check_interrupt(program, root, env, debug):
    # Opening the writer succeeds only once the CLI is reading the policy.
    fifo = root / ("debug.sexp" if debug else "pending.sexp")
    options = ["--debug"] if debug else []
    os.mkfifo(fifo)
    with subprocess.Popen([program, *options, "--config", fifo.name, "input.lsp"],
                          cwd=root, env=env, stdin=subprocess.DEVNULL,
                          stdout=subprocess.PIPE, stderr=subprocess.PIPE) as child:
        try:
            deadline = time.monotonic() + 15
            while True:
                try:
                    writer = os.open(fifo, os.O_WRONLY | os.O_NONBLOCK)
                    break
                except OSError as exc:
                    if exc.errno != errno.ENXIO or child.poll() is not None or time.monotonic() >= deadline:
                        raise
                    time.sleep(0.01)
            with os.fdopen(writer, "wb"):
                child.send_signal(signal.SIGINT)
                out, err = child.communicate(timeout=10)
            assert (child.returncode, out) == (130, b""), (child.returncode, out[:200], err[:200])
            if debug:
                assert b"alva: interrupted" in err and b"Backtrace:" in err, err[:200]
                assert b"ALV-RUN" in err.upper() or b"MAIN" in err.upper(), err[:500]
            else:
                assert not err, err[:200]
        finally:
            if child.poll() is None:
                child.kill()


def test_program(source, *, installed=False):
    with tempfile.TemporaryDirectory(prefix="alva test ") as directory:
        root = Path(directory)
        env = dict(os.environ, HOME=directory)
        if installed:
            program = source.absolute()
            if program.is_symlink():
                program = program.with_name("alva-" + env["ALV_LISP"])
            # A per-program selection must override the shared setting.
            env["CLAUTOLISP_LISP"] = "unavailable"
        else:
            program = shutil.copy2(source, root / source.name)
            env["PATH"] = directory
        if os.name == "posix":
            for debug in (False, True):
                check_interrupt(program, root, env, debug)
        preview = ["--profile", "syntax-preview"]

        def check(args, status, diagnostic="", output=""):
            result = subprocess.run(
                [program, *args], cwd=root, env=env, capture_output=True,
                encoding="utf-8", timeout=30, stdin=subprocess.DEVNULL,
            )
            if (result.returncode != status or diagnostic not in result.stderr
                    or output not in result.stdout or (not output and result.stdout)):
                raise AssertionError(f"{args}: expected {status}, got {result!r}")

            return result

        (root / "start.lsp").write_text("(setq f (load path)) (f 1)", encoding="utf-8")
        (root / "one.lsp").write_text("(lambda (x) x)", encoding="utf-8")
        (root / "two.lsp").write_text("(lambda (x) 2)", encoding="utf-8")
        check(["start.lsp"], 2, "ALV-PROJ-006")
        check(["--load-file", "one.lsp", "start.lsp"], 0)
        check(["--load-file", "one.lsp", "--load-file", "two.lsp", "start.lsp"], 2)
        (root / "start.lsp").write_text('(setq f (load (strcat "one" ".lsp"))) (f 1)', encoding="utf-8")
        check(["start.lsp"], 0)
        template = root / "modèle.sexp"
        check(["--generate-config", template.name], 0)
        content = template.read_text(encoding="utf-8")
        assert ":max-depth 4" in content and "ALV-MET-003" in content
        check(["--generate-config"], 0, output=content)
        check(["--debug", "--generate-config"], 0, output=content)
        check(["--generate-config", "-"], 0, output=content)
        check(["--generate-config", "--output", "another.sexp"], 0)
        assert (root / "another.sexp").read_bytes() == template.read_bytes()
        check(["--generate-config", "--advanced"], 2)
        check(["--generate-config", "one", "two"], 2)
        depth = root / "depth.lsp"
        depth.write_text("(defun demo (x) (1+ (1+ (1+ (1+ (1+ x)))))) (demo 0)")
        for extra in ([], ["--config", template.name]):
            check(["--advanced", *extra, "--format", "json", "--output", "depth.json", depth.name], 0)
            report_data = json.loads((root / "depth.json").read_text())
            if not extra:
                default_data = report_data
            assert report_data == default_data
            assert any(f["id"] == "ALV-MET-003" for f in report_data["findings"])
        template.write_text(content.replace(":max-depth 4", ":max-depth 5"), encoding="utf-8")
        for args in ([template.name], ["--output", template.name]):
            result = check(["--generate-config", *args], 2)
            assert result.stderr == f"alva: error: File already exists: {template.name}\n", result.stderr
        assert ":max-depth 5" in template.read_text(encoding="utf-8")
        check(["--advanced", "--config", template.name, "--format", "json",
               "--output", "depth.json", depth.name], 0)
        assert not any(f["id"] == "ALV-MET-003" for f in json.loads(
            (root / "depth.json").read_text())["findings"])

        (root / "entrée test.lsp").write_bytes(b"(setq x 1)\r\n")
        (root / "-bad.lsp").write_bytes(b"(if t 1 2 3)")
        (root / "invalid.lsp").write_bytes(b";\xff")
        (root / "provider.lsp").write_bytes(b"(defun helper (arg / tmp) arg)")
        (root / "caller.lsp").write_bytes(b"(defun run () (helper)) (run)")
        calls = ["--profile", "calls-preview"]
        check([*calls, "provider.lsp", "caller.lsp"], 1,
              "caller.lsp:1:15: error: HELPER expects 1 argument, got 0 [ALV-CALL-002]")
        check([*calls, "caller.lsp", "provider.lsp"], 0, "calls-preview")
        check([*preview, "provider.lsp", "caller.lsp"], 0, "syntax-preview")
        check(["provider.lsp", "caller.lsp"], 1, "ALV-CALL-002")
        (root / "branches.lsp").write_bytes(
            b"(defun h () (cond (x (helper)) (t (helper 1))))\n"
            b"(defun g (x) (if flag (h) (helper 2))) (g 1)")
        check([*calls, "provider.lsp", "branches.lsp"], 1,
              "branches.lsp:1:22: error: HELPER expects 1 argument, got 0 [ALV-CALL-002]")
        check([*preview, "provider.lsp", "branches.lsp"], 0, "syntax-preview")
        (root / "loops.lsp").write_bytes(
            b"(defun h () (if x (helper)))\n"
            b"(foreach x '(nil 1) (repeat 2 (while x (h) (setq x nil))))")
        check([*calls, "provider.lsp", "loops.lsp"], 1,
              "loops.lsp:1:19: error: HELPER expects 1 argument, got 0 [ALV-CALL-002]")
        check([*preview, "provider.lsp", "loops.lsp"], 0, "syntax-preview")
        for codec, bom in [("utf-16be", b"\xfe\xff"), ("utf-16le", b"\xff\xfe")]:
            (root / "wide.lsp").write_bytes(bom + "(car)".encode(codec))
            check([*calls, "wide.lsp"], 1, "ALV-CALL-002")
            check([*preview, "--encoding", "utf-8", "wide.lsp"], 1, "ALV-READ-101")
            check([*preview, "--encoding", codec, "wide.lsp"], 0, "syntax-preview")
        (root / "wide.lsp").write_bytes(b"\xfe\xff\x00")
        check([*preview, "wide.lsp"], 2, "ALV-READ-001")
        (root / "legacy.lsp").write_bytes(b";\xe9\r\n(cond 7)")
        check([*preview, "--encoding", "cp1252", "legacy.lsp"], 1, "legacy.lsp:2:7:")
        policy = root / "policy.sexp"
        policy.write_text('(alv-policy :schema 1 :profiles ("calls-preview") '
                          ':rules (("ALV-CALL-002" :level :warning)))', encoding="utf-8")
        check(["--config", policy.name, "provider.lsp", "caller.lsp"], 0, "warning: HELPER")
        policy.write_text('#.(error "unsafe")', encoding="utf-8")
        check(["--config", policy.name, "caller.lsp"], 2, "Unsupported data token")
        check(["--config", policy.name, "--junit", "bad.xml", "caller.lsp"], 2)
        assert ET.parse(root / "bad.xml").getroot().get("errors") == "1"
        (root / "a&b.lsp").write_bytes(b"(car) (car)")
        report = root / "report.json"
        xml = root / "report.xml"
        check([*calls, "--format", "json", "--output", report.name,
               "--junit", xml.name, "a&b.lsp"], 1)
        data = json.loads(report.read_text(encoding="utf-8"))
        assert data["exit"] == 1 and len(data["findings"]) == 2
        assert data["findings"][0]["byteStart"] == 0
        assert data["findings"][1]["byteEnd"] == 11
        assert data["findings"][1]["revision"] == 2
        fp = json.dumps(data["findings"][0]["fingerprint"])
        policy.write_text(f'(alv-policy :schema 1 :baseline ({fp}) :waivers (("W" {fp} "reviewed")))')
        (root / "child.sexp").write_text('(alv-policy :schema 1 :extends "policy.sexp")')
        check([*calls, "--config", "child.sexp", "--format", "sarif", "--output", "a.sarif", "a&b.lsp"], 1)
        run = json.loads((root / "a.sarif").read_text())["runs"][0]
        assert run["tool"]["driver"]["name"] == "alva"
        results = run["results"]
        assert results[0]["baselineState"] == "unchanged" and results[0]["suppressions"]
        assert results[1]["baselineState"] == "new" and "suppressions" not in results[1]
        assert results[0]["locations"][0]["physicalLocation"]["artifactLocation"]["uri"] == "a%26b.lsp"
        suite = ET.parse(xml).getroot()
        assert suite.find("testsuite").get("name") == "alva"
        assert suite.get("failures") == "1"
        assert suite.find(".//failure").text.count("a&b.lsp") == 2
        check([*calls, "--format", "sexp", "--output", "report.sexp", "a&b.lsp"], 1)
        assert "ALV-CALL-002" in (root / "report.sexp").read_text()
        check([*calls, "--output", "a&b.lsp", "a&b.lsp"], 2, "conflict")
        assert (root / "a&b.lsp").read_bytes() == b"(car) (car)"
        check([*calls, "--format", "junit", "--output", xml.name, "missing.lsp"], 2)
        assert ET.parse(xml).getroot().find(".//error") is not None
        (root / "ex.sexp").write_text('(alv-exceptions :schema 1 :entries '
            '((:id "R" :rules ("ALV-CALL-002") :match (:file "a&b.lsp" :line 1 :column 1) '
            ':reason "reviewed")))')
        check(["--exceptions", "ex.sexp", "--format", "json", "--output", report.name, "a&b.lsp"], 1)
        audited = json.loads(report.read_text())
        assert audited["waivedCount"] == audited["activeCount"] == audited["audit"][0]["matches"] == 1
        (root / "inline.lsp").write_text("(car) ; alv-disable-line ALV-CALL-002 -- reviewed")
        check(["inline.lsp"], 2, "Unauthorized")
        policy.write_text('(alv-policy :schema 1 :inline-rules ("ALV-CALL-002"))')
        check(["--config", policy.name, "inline.lsp"], 0, "waived")
        migration = (root / "migration.sexp")
        base = '''(alv-policy :schema 1 :targets ("clautolisp")
          :migration (:host "cador" :version "2.6.218" :platform "macos"
            :assume ("idle" "same-document" "unmodified-apis" "writable" "success"
                     "no-reactors" "no-undo-observers" "no-command-observers"
                     "no-oops" "no-selection-observers" "unlocked")
            :live-points ("E")))'''
        migration.write_text(base)
        cad = root / "cad.lsp"
        cad.write_text('(setq cmd "_.ORTHO")\n(command cmd)\n(command "_ON")\nnil')
        opts = ["--config", migration.name, "--profile", "refactoring"]
        check([*opts, cad.name], 0, 'note: ORTHO-EXPLICIT: consider (setvar "ORTHOMODE" 1)')
        check([*opts, "--format", "json", "--output", report.name, "--junit", xml.name, cad.name], 0)
        data = json.loads(report.read_text())
        assert data["activeCount"] == 1 and "ALV-CMD-015" in data["rules"]
        finding, = data["findings"]
        suggestion, = finding["suggestions"]
        assert finding["column"] == 10 and suggestion["line"] == 2 and suggestion["endLine"] == 3
        assert suggestion["apis"] == ["setvar"] and suggestion["unmet"] == []
        suite = ET.parse(xml).getroot()
        cases = suite.findall(".//testcase[@name='ALV-CMD-015']")
        assert len(cases) == 1 and suggestion["expression"] in cases[0].find("system-out").text
        check([*opts, "--format", "sarif", "--output", "cmd.sarif", cad.name], 0)
        result, = json.loads((root / "cmd.sarif").read_text())["runs"][0]["results"]
        assert result["properties"]["suggestions"] == [suggestion]
        migration.write_text(base[:-1] + ' :rules (("ALV-CMD-015" :level :error)))')
        check([*opts, cad.name], 1, "error: ORTHO")
        migration.write_text(base[:-1] + ' :inline-rules ("ALV-CMD-015"))')
        cad.write_text('(command "_.ERASE" e "") ; alv-disable-line ALV-CMD-015 -- reviewed\nnil')
        check([*opts, cad.name], 0, "waived")
        cad.write_text('(vl-cmdf "_.GRID" "_OFF") nil')
        check(["--profile", "architecture", "--config", migration.name, cad.name], 0, "GRID-EXPLICIT")
        check([*opts, "--dialect", "bricscad-v26", cad.name], 2, "Unverified CAD target")
        check(["--config", migration.name, "--format", "json", "--output", report.name, cad.name], 2)
        assert "ALV-CMD-015" not in json.loads(report.read_text())["rules"]
        brics = base.replace('"clautolisp"', '"bricscad-v26"').replace(
            '"cador"', '"bricscad"').replace('"2.6.218"', '"26.2.7"')
        migration.write_text(brics)
        archive = Path(__file__).with_name("bricscad-migration.txt").read_text().splitlines()
        assert '26.2.07' in archive[0]
        modes = {"ORTHO": "ORTHOMODE", "LIMITS": "LIMCHECK", "SNAP": "SNAPMODE", "GRID": "GRIDMODE"}
        for command, var in modes.items():
            for bit, opt in enumerate(("_OFF", "_ON")):
                drivers = ["COMMAND", "COMMAND-S", "VL-CMDF"]
                if command == "ORTHO":
                    drivers.append("SPLIT")
                prefix = f'OBSERVE ("_.{command}" {bit} '
                rows = [r[len(prefix):] for r in archive if r.startswith(prefix)]
                direct = [r.split(" ", 1)[1] for r in rows if r.startswith("SETVAR ")]
                assert direct and len(rows) == len(direct) * (1 + len(drivers))
                assert all(f") ({bit} 4 " in row for row in direct)
                if command == "LIMITS":
                    assert all(row.count("(0.0 0.0) (420.0 297.0)") == 2 for row in direct)
                for driver in drivers:
                    assert [r.split(" ", 1)[1] for r in rows if r.startswith(driver + " ")] == direct
                    source_text = (f'(command "_.{command}") (command "{opt}") nil'
                                   if driver == "SPLIT" else f'({driver} "_.{command}" "{opt}") nil')
                    cad.write_text(source_text)
                    check([*opts, "--format", "json", "--output", report.name, cad.name], 0)
                    hit, = json.loads(report.read_text())["findings"]
                    advice, = hit["suggestions"]
                    assert advice["target"] == "bricscad-v26/bricscad/26.2.7/macos"
                    assert advice["expression"] == f'(setvar "{var}" {bit})'
                    assert "tests/bricscad-migration.txt" in advice["evidence"]
            if command != "ORTHO":
                cad.write_text(f'(command "_.{command}") (command "_ON") nil')
                check([*opts, "--format", "json", "--output", report.name, cad.name], 2)
                assert not json.loads(report.read_text())["findings"]
            cad.write_text(f'(command "_.{command}" 5) nil')
            check([*opts, "--format", "json", "--output", report.name, cad.name], 2)
            assert not json.loads(report.read_text())["findings"]
        cad.write_text('(command "_.ORTHO" "_ON") nil')
        for invalid in [brics.replace("macos", "windows"), brics.replace("26.2.7", "26.2.6"),
                        brics.replace("bricscad-v26", "clautolisp"), brics.replace("idle", "busy")]:
            migration.write_text(invalid)
            check([*opts, "--format", "json", "--output", report.name, cad.name], 2)
            assert not json.loads(report.read_text())["findings"]
        erase_rows = Path(__file__).with_name("bricscad-erase.txt").read_text().splitlines()
        assert '26.2.07' in erase_rows[0] and erase_rows[-1] == 'OBSERVE ("ENTDEL" 0 1)'
        assert len(erase_rows) == 10
        erase_policy = brics.replace('"unlocked"', '"unlocked" "no-preselection"')
        migration.write_text(erase_policy)
        for driver in ("COMMAND", "COMMAND-S", "VL-CMDF", "ENTDEL"):
            api = driver == "ENTDEL"
            for picked in (0, 1):
                before = f"(0 1 1 {picked} 4)"
                after = f"(0 0 1 {picked if api else 0} 4)"
                oops = "(1 0 1 0 4)" if api else "(0 1 1 1 4)"
                assert f'OBSERVE ("_.ERASE" {driver} {before} {after} {oops})' in erase_rows
            if not api:
                cad.write_text(f'({driver} "_.ERASE" e "") nil')
                check([*opts, "--format", "json", "--output", report.name, cad.name], 0)
                hit, = json.loads(report.read_text())["findings"]
                advice, = hit["suggestions"]
                assert advice["expression"] == "(entdel E)"
                assert "no-preselection" in advice["assumptions"]
                assert "tests/bricscad-erase.txt" in advice["evidence"]
        erase = '(command "_.ERASE" e "") '
        for source_text in [erase + '(command "_.OOPS")', erase + '(ssget "_P")',
                            '(setq x "._oops") ' + erase + '(command x)',
                            '(entdel e) ' + erase + 'nil', '(setq e nil) ' + erase + 'nil',
                            '(command "_.ERASE" e other "") nil', '(command "_.ERASE" e) nil']:
            cad.write_text(source_text)
            check([*opts, "--format", "json", "--output", report.name, cad.name], 2)
            assert not json.loads(report.read_text())["findings"]
        cad.write_text(erase + "nil")
        for missing in ("no-preselection", "no-oops", "unlocked", "no-selection-observers", "E"):
            migration.write_text(erase_policy.replace(f'"{missing}"', ''))
            check([*opts, "--format", "json", "--output", report.name, cad.name], 2)
            assert not json.loads(report.read_text())["findings"]
        windows_builds = []
        windows_builds.append(("bricscad-v25", "25.2.05"))
        windows_builds.append(("bricscad-v27", "27.1.05"))
        windows_builds.append(("bricscad-v27", "27.1.07"))
        windows_builds.append(("autocad-2022", "S.203.0.0"))
        for dialect, version in windows_builds:
            fixture = f"{dialect}-{version}-windows.txt"
            observed = Path(__file__).with_name(fixture).read_text().splitlines()
            assert version in observed[0] and observed[0] == observed[len(archive)]
            exclude_ortho = version in ("27.1.05", "27.1.07")
            core = dialect == "autocad-2022"
            host = "accoreconsole" if core else "bricscad"
            if core:
                # The profile starts with AUTOSNAP 55. Setting 127 does
                # not itself switch ORTHO off in Core Console.
                assert observed[1:16] == archive[1:16]
                assert observed[16:21] == [s.replace("(0 4 127", "(1 4 127", 1)
                                            for s in archive[16:21]]
                assert observed[21:len(archive)] == [s.replace(" 4 127 ", " 4 55 ")
                                                     for s in archive[21:]]
            elif exclude_ortho:
                assert observed[1] != archive[1] and observed[5] == archive[5]
                assert observed[21:len(archive)] == archive[21:]
            else:
                assert observed[1:len(archive)] == archive[1:]
            assert observed[len(archive)+1:] == erase_rows[1:]
            windows = erase_policy.replace("bricscad-v26", dialect).replace(
                "26.2.7", version).replace("macos", "windows")
            windows = windows.replace('"bricscad"', f'"{host}"')
            migration.write_text(windows)
            commands = ['(command "_.ORTHO") (command "_ON")']
            expected = ['(setvar "ORTHOMODE" 1)']
            if exclude_ortho:
                for invocation in [commands[0], '(command "_.ORTHO" "_OFF")']:
                    cad.write_text(invocation + " nil")
                    check([*opts, "--format", "json", "--output", report.name, cad.name], 2)
                    assert not json.loads(report.read_text())["findings"]
                commands, expected = [], []
            for driver in ("command", "command-s", "vl-cmdf"):
                for command, var in modes.items():
                    if exclude_ortho and command == "ORTHO":
                        continue
                    for bit, opt in enumerate(("_OFF", "_ON")):
                        commands.append(f'({driver} "_.{command}" "{opt}")')
                        expected.append(f'(setvar "{var}" {bit})')
            cad.write_text("\n".join(commands + [erase, "nil"]))
            check([*opts, "--format", "json", "--output", report.name, cad.name], 0)
            suggestions = [hit["suggestions"][0] for hit in json.loads(report.read_text())["findings"]]
            assert [s["expression"] for s in suggestions] == expected + ["(entdel E)"]
            assert all(s["target"] == f"{dialect}/{host}/{version}/windows"
                       and f"tests/{fixture}" in s["evidence"] for s in suggestions)
            for wrong in (windows.replace(version, "27.0.07"), windows.replace("windows", "macos"),
                          windows.replace(dialect, "bricscad-v26")):
                migration.write_text(wrong)
                check([*opts, "--format", "json", "--output", report.name, cad.name], 2)
                assert not json.loads(report.read_text())["findings"]
        portable = ["--profile", "portability"]
        cad.write_text('(command "LIGNE")')
        check([*portable, cad.name], 0, 'cad.lsp:1:10: warning: Use international command name "_LINE"')
        check([*portable, "--format", "json", "--output", report.name, cad.name], 0)
        data = json.loads(report.read_text())
        assert "ALV-CMD-001" in data["rules"] and "ALV-CMD-015" not in data["rules"]
        hit, = data["findings"]
        assert hit["id"] == "ALV-CMD-001" and hit["column"] == 10
        assert hit["suggestions"][0]["expression"] == '"_LINE"'
        check(["--profile", "refactoring", cad.name], 2, "ALV-CMD-001")

        # One analysis for the union. Identical calls on different lines survive.
        cad.write_text('(command "LIGNE")\n(command "LIGNE")\n(command cmd)\n')
        def combined(args, status=0):
            check([*args, "--format", "json", "--output", report.name,
                   "--junit", xml.name, cad.name], status)
            result = json.loads(report.read_text())
            assert result["exit"] == status
            assert len(result["rules"]) == len(set(result["rules"]))
            assert result["rawCount"] == len(result["findings"])
            assert result["activeCount"] + result["waivedCount"] == result["rawCount"]
            assert ET.parse(xml).find(".//property[@name='profile']").get("value") == result["profile"]
            return result

        group = combined(["--profile", "portability, assurance,security,portability"])
        assert group["profile"] == "portability,assurance,security"
        assert [(f["id"], f["line"]) for f in group["findings"]] == [
            ("ALV-CMD-001", 1), ("ALV-CMD-001", 2), ("ALV-CMD-013", 3)]
        assert "ALV-CMD-169" in group["rules"] and "ALV-CMD-015" not in group["rules"]
        all_profiles = combined(["--profile", "all"], 2)
        assert all_profiles["profile"] == "all" and "ALV-CMD-015" in all_profiles["rules"]
        assert all_profiles["findings"] == group["findings"]
        explicit = combined(["--profile", "correctness,assurance,security,portability,refactoring,"
                             "architecture,syntax-preview,calls-preview"], 2)
        assert explicit == dict(all_profiles, profile=explicit["profile"])
        check(["--profile", "syntax-preview,refactoring", cad.name], 2, "coverage incomplete")
        check(["--profile", "syntax-preview,calls-preview", "provider.lsp", "caller.lsp"],
              1, "ALV-CALL-002")
        check(["--advanced", "--profile", "syntax-preview,calls-preview", cad.name],
              2, "requires correctness")
        for bad in ("", "all,security", "security,unknown", "security,", ",security", "security,,assurance"):
            check(["--profile", bad, cad.name], 2, "Unsupported profile")
        policy.write_text('(alv-policy :schema 1 :profiles ("portability" "assurance" "security"))')
        assert combined(["--config", policy.name]) == group
        policy.write_text('(alv-policy :schema 1 :profiles ("all"))')
        assert combined(["--config", policy.name], 2) == all_profiles
        assert combined(["--config", policy.name, "--profile", "all",
                         "--profile", group["profile"]]) == group
        policy.write_text('(alv-policy :schema 1 :profiles ("all" "security"))')
        check(["--config", policy.name, cad.name], 2, "Expected a list of profile names")
        cad.write_text('(command "_LINE" p q "")')
        check([*portable, cad.name], 0, "portability")
        cad.write_text('(command "LIGNE") ; alv-disable-line ALV-CMD-001 -- local install')
        migration.write_text('(alv-policy :schema 1 :inline-rules ("ALV-CMD-001"))')
        check([*portable, "--config", migration.name, cad.name], 0, "waived")
        cad.write_text('(command "ZOOM" "ET")')
        check([*portable, "--dialect", "autocad-2022", "--format", "json",
               "--output", report.name, "--junit", xml.name, cad.name], 0)
        data = json.loads(report.read_text())
        name, option = data["findings"]
        assert name["id"] == "ALV-CMD-001" and option["id"] == "ALV-CMD-002"
        assert option["column"] == 17 and option["suggestions"][0]["expression"] == '"_EXTENTS"'
        assert (option["byteStart"], option["byteEnd"]) == (16, 20)
        assert cad.read_bytes()[option["byteStart"]:option["byteEnd"]] == b'"ET"'
        assert "measured" in option["suggestions"][0]["evidence"]
        assert "_EXTENTS" in ET.parse(xml).find(".//testcase[@name='ALV-CMD-002']/system-out").text
        migration.write_text('(alv-policy :schema 1 :rules (("ALV-CMD-001" :level :off)'
                             ' ("ALV-CMD-002" :level :error)))')
        check([*portable, "--config", migration.name, "--format", "sarif",
               "--output", report.name, cad.name], 1)
        result, = json.loads(report.read_text())["runs"][0]["results"]
        assert result["ruleId"] == "ALV-CMD-002" and result["level"] == "error"
        migration.write_text('(alv-policy :schema 1 :option-locale "de_DE")')
        cad.write_text('(command "_ZOOM" "Fenster")')
        check([*portable, "--config", migration.name, cad.name], 0, 'option "_WINDOW"')
        migration.write_text('(alv-policy :schema 1 :option-locale "xx")')
        check([*portable, "--config", migration.name, cad.name], 2, "Unknown option locale")
        migration.write_text('(alv-policy :schema 1 :inline-rules ("ALV-CMD-002"))')
        cad.write_text('(command "_ZOOM" "Tout") ; alv-disable-line ALV-CMD-002 -- reviewed')
        check([*portable, "--config", migration.name, cad.name], 0, "waived")
        # Replay keyword pairs from the repository, without running a CAD.
        probe_root = Path(__file__).resolve().parents[2] / "probe-results" / "optkw" / "fr_FR"
        for dialect, fixture, command, answers, word, expected in (
                ("bricscad-v27", "bricscad-v27-windows-paired", "_ZOOM", "", "Previous", "_PREVIOUS"),
                ("bricscad-v27", "bricscad-v27-windows-deeper-paired", "_CIRCLE",
                 '"0,0"', "Diameter", "_DIAMETER"),
                ("autocad-2022", "autocad-2022-console-paired", "_LINE",
                 '"0,0" "1,0" "1,1"', "Close", "_CLOSE"),
                ("autocad-2022", "autocad-2022-console-values-paired", "_-COLOR", "", "RED", "_RED"),
                ("bricscad-v25", "bricscad-v25-windows-values-paired", "_-COLOR", "", "BLUE", "_BLUE")):
            pairs = (probe_root / (fixture + ".sexp")).read_text(encoding="utf-8")
            section = pairs.split(f' ("{command}"\n', 1)[1].split('\n ("_', 1)[0]
            local = section.split(f'("{word}" . "', 1)[1].split('"', 1)[0]
            cad.write_text(f'(command "{command}" {answers} "{local}")', encoding="utf-8")
            check([*portable, "--dialect", dialect, "--encoding", "utf-8", "--format", "json",
                   "--output", report.name, cad.name], 0)
            hit, = json.loads(report.read_text())["findings"]
            assert hit["id"] == "ALV-CMD-002" and hit["suggestions"][0]["expression"] == f'"{expected}"'
            assert cad.read_bytes()[hit["byteStart"]:hit["byteEnd"]] == f'"{local}"'.encode()
        cad.write_text('(command "_.ZOOM")\n(command "ET")')
        check([*portable, "--dialect", "autocad-2022", cad.name], 0, 'cad.lsp:2:10: warning: Use international option "_EXTENTS"')
        # Replay the complete paired V27 first-prompt capture. '?' help,
        # numeric viewport counts and +/- have no language-specific key.
        prompts = (probe_root / "bricscad-v27-windows-paired.sexp").read_text(encoding="utf-8")
        examples, expected_lines = [], []
        for row in prompts.splitlines():
            if row.startswith(' ("_'):
                command = row.split('"')[1]
            elif row.startswith('  ("'):
                english, local = row.split('"')[1:4:2]
                examples.append(f'(command-s "{command}" "{local}")')
                if ("?" not in english and not english.startswith("create ")
                        and not english.endswith(("(+)", "(-)"))):
                    expected_lines.append(len(examples))
        assert len(examples) == 281 and len(expected_lines) == 253
        cad.write_text("\n".join(examples), encoding="utf-8")
        # Exercise process shutdown after a large report. Rosetta could
        # abort a translated CCL process even after all findings were written.
        repetitions = 3 if sys.platform == "darwin" and program.name == "alva-ccl" else 1
        for _ in range(repetitions):
            check([*portable, "--dialect", "bricscad-v27", "--encoding", "utf-8",
                   "--format", "json", "--output", report.name, cad.name], 0)
            hits = json.loads(report.read_text())["findings"]
            assert [f["line"] for f in hits if f["id"] == "ALV-CMD-002"] == expected_lines
            assert all(f["suggestions"][0]["expression"].startswith('"_') for f in hits)
        contract = (':command-identity-contract (:name "office" :locale "fr_FR"'
                    ' :commands (("LINE" :native :redefined) ("ZOOM" :redefined :redefined)'
                    ' ("DONUT" :native :unknown) ("CIRCLE" :redefined :native)))')
        migration.write_text(f'(alv-policy :schema 1 {contract})')
        identity = [*portable, "--config", migration.name]
        cad.write_text('(command "LIGNE" p q "")\n(command-s "._ZOOM" "_E")\n'
                       '(vl-cmdf "_CIRCLE" p 1)\n(command "_ZOOM" "Tout")')
        check([*identity, "--format", "json", "--output", report.name, "--junit", xml.name, cad.name], 0)
        data = json.loads(report.read_text())
        assert "ALV-CMD-003" in data["rules"]
        first, second, third = data["findings"]
        assert all(f["id"] == "ALV-CMD-003" for f in data["findings"])
        assert (first["line"], first["column"]) == (1, 10)
        assert first["suggestions"][0]["expression"] == '"_.LINE"'
        assert second["suggestions"][0]["expression"] == '"_ZOOM"'
        assert not third.get("suggestions")
        assert "_.LINE" in ET.parse(xml).find(".//testcase[@name='ALV-CMD-003']/system-out").text
        cad.write_text('(command "_DONUT")')
        check([*identity, cad.name], 2, "unknown dispatch")
        cad.write_text('(command "_.DONUT")')
        check([*identity, cad.name], 0)
        cad.write_text('(command "_LINE")')
        check([*portable, "--format", "json", "--output", report.name, cad.name], 0)
        assert "ALV-CMD-003" not in json.loads(report.read_text())["rules"]
        for level, status in [("off", 0), ("error", 1)]:
            migration.write_text(f'(alv-policy :schema 1 {contract} :rules (("ALV-CMD-003" :level :{level})))')
            check([*identity, "--format", "sarif", "--output", report.name, cad.name], status)
            results = json.loads(report.read_text())["runs"][0]["results"]
            assert [r["ruleId"] for r in results] == (["ALV-CMD-003"] if status else [])

        migration.write_text(f'(alv-policy :schema 1 {contract})')
        (root / "disable.lsp").write_text('(command "_.UNDEFINE" "_DONUT")')
        cad.write_text('(command "_DONUT" 1 2 p "")\n(command "_.REDEFINE" "_DONUT")\n'
                       '(command "_DONUT" 1 2 p "")')
        check([*identity, "--dialect", "bricscad-v26", "--format", "json",
               "--output", report.name, "disable.lsp", cad.name], 0)
        disabled, = json.loads(report.read_text())["findings"]
        assert disabled["line"] == 1 and "disabled" in disabled["message"]
        assert disabled["suggestions"][0]["expression"] == '"_.DONUT"'

        cad.write_text('(command "_.BIMPYTHON")')
        migration.write_text('(alv-policy :schema 1 :command-facts (:script-origin "untrusted" '
                             ':selected-script "jobs/check.py" :script-identity "build-17" :approved-scripts ()))')
        for security_profile in ("security", "assurance", "correctness"):
            check(["--profile", security_profile, "--advanced", "--dialect", "bricscad-v25",
                   "--config", migration.name, "--format", "json", "--output", report.name, cad.name], 0)
            data = json.loads(report.read_text())
            expected = security_profile != "correctness"
            assert ("ALV-CMD-169" in data["rules"]) == expected
            assert ("ALV-CMD-169" in {f["id"] for f in data["findings"]}) == expected
        check(["--profile", "security", "--dialect", "bricscad-v25", "--config", migration.name,
               cad.name], 0, "ALV-CMD-169")
        migration.write_text('(alv-policy :schema 1 :profiles ("security") :targets ("bricscad-v25") '
                             ':command-facts (:script-origin "untrusted" :selected-script "jobs/check.py" '
                             ':script-identity "build-17" :approved-scripts ()) '
                             ':rules (("ALV-CMD-169" :level :off)))')
        check(["--config", migration.name, "--format", "json", "--output", report.name, cad.name], 0)
        data = json.loads(report.read_text())
        assert data["profile"] == "security" and "ALV-CMD-169" not in data["rules"]
        assert not any(f["id"] == "ALV-CMD-169" for f in data["findings"])

        cad.write_text('(command cmd)')
        check(["--profile", "assurance", "--format", "json", "--output", report.name, cad.name], 0)
        data = json.loads(report.read_text())
        assert data["exit"] == 0 and "ALV-CMD-013" in data["rules"] and data["findings"][0]["id"] == "ALV-CMD-013"
        (root / "math.lsp").write_text("(setq n (- 2 2)) (/ 1 n)")
        check(["--advanced", "math.lsp"], 1, "ALV-TYPE-003")
        check(["--advanced", *preview, "math.lsp"], 2, "requires correctness")
        (root / "app.alpm").write_text("(alpm-define-system 1 '(name \"app\" serial t files (\"provider\" \"caller\")))")
        policy.write_text('(alv-policy :schema 1 :forbidden-edges (("caller.lsp" "provider.lsp")))')
        check(["--infer-dependencies", "--config", policy.name, "--format", "json",
               "--output", report.name, "app.alpm"], 1)
        project = json.loads(report.read_text())
        assert len(project["metrics"]) == 2 and project["dependencies"][0]["via"] == "HELPER"
        assert "ALV-PROJ-005" in {f["id"] for f in project["findings"]}
        policy.write_text('(alv-policy :schema 1 :checks (("PROJECT-X" :error (:call "setq") "no")))')
        check(["--config", policy.name, "math.lsp"], 2, "require --advanced")
        policy.write_text('(alv-policy :schema 1 :checks (("PROJECT-X" :error (:call "/") "review")))')
        check(["--advanced", "--config", policy.name, "math.lsp"], 1, "PROJECT-X")
        check(["--version"], 0, output="alva 2.6.")
        check(["--help"], 0, output="Usage: alva")
        check([], 2, "No input files")
        check(["--unknown"], 2, "Unknown option")
        check(["entrée test.lsp"], 0, "phase 2 correctness, 27 selected rules")
        check(["--", "-bad.lsp"], 1, "ALV-SYN-003")
        (root / "protected.lsp").write_bytes(b"AutoCAD PROTECTED LISP")
        check(["protected.lsp"], 2, "ALV-READ-005")
        check(["--format", "json", "--output", report.name, "--junit", xml.name,
               "caller.lsp", "provider.lsp"], 2, "required correctness coverage")
        data = json.loads(report.read_text())
        assert data["scope"] == "phase-2" and data["gaps"] and "ALV-CALL-002" in data["rules"]
        assert ET.parse(xml).getroot().get("errors") == "1"
        policy.write_text('(alv-policy :schema 1 :rules (("ALV-SYN-003" :level :off)))')
        check(["--config", policy.name, "--", "-bad.lsp"], 2, "coverage")
        policy.write_text('(alv-policy :schema 1 :rules (("ALV-CALL-002" :level :off)))')
        check(["--config", policy.name, "a&b.lsp"], 0)
        check([*preview, "entrée test.lsp"], 0, "syntax-preview")
        check([*preview, "entrée test.lsp", "--", "-bad.lsp"], 1, "ALV-SYN-003")
        result = check([*preview, "--debug", "--format", "json", "--", "-bad.lsp"], 1,
                       output='"ALV-SYN-003"')
        assert json.loads(result.stdout)["exit"] == 1 and "Backtrace:" not in result.stderr
        (root / "--debug").write_text("(setq x 1)")
        check([*preview, "--", "--debug"], 0)
        check([*preview, "missing.lsp"], 2, "ALV-INPUT")
        check(["--profile", "all", "--format", "json", "--output", report.name,
               "missing.lsp", "missing.lsp"], 2)
        repeated = json.loads(report.read_text())
        assert len(repeated["sources"]) == 2
        assert repeated["rawCount"] == repeated["activeCount"] == len(repeated["findings"]) == 1
        assert repeated["findings"][0]["id"] == "ALV-INPUT"
        check([*preview, "invalid.lsp"], 2, "byte offset 1 [ALV-READ-001]")
        check([*preview, "--encoding", "cp1252", "invalid.lsp"], 0, "syntax-preview")
        if installed and os.name == "posix" and not source.is_symlink():
            env["ALV_LISP"] = "unavailable"
            check(["--help"], 127, "no binary")
        print(f"{source}: CLI checks passed")


if __name__ == "__main__":
    if sys.argv[1:2] == ["--installed"]:
        test_program(Path(sys.argv[2]), installed=True)
    else:
        for argument in sys.argv[1:]:
            test_program(Path(argument))
