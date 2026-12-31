#!/usr/bin/env python3
"""Run the cadgui shell's headless self-tests and gate on recorded golden results.

cadgui-gui-nonregression-harness: ONE portable, CI-integrable entry point that
runs every headless (offscreen) cadgui self-test on the Linux, macOS or Windows
build of the app and returns a single aggregate exit code (0 = all tests matched
their golden EXPECTED outcome, non-zero otherwise).

Each test is one subprocess of the shell, driven through the universal env-var +
--mdi path so it works on every build:

    CADGUI_MDI_<NAME>=1  QT_QPA_PLATFORM=offscreen  cadgui-shell --mdi <grab-prefix>

A binary built since clautolisp 2.5.158 also accepts the clean alias
`cadgui-shell --selftest <name>`; pass --use-selftest-flag to drive it that way.
The shell prints a line ending in "=> PASS" / "=> FAIL" and exits 0 / non-zero;
both are used to decide the outcome.

The test list and the expected outcome come from cadgui-selftests.golden (next
to this script by default): a test that FAILs, or one listed in the golden file
that did not run (or an unknown name), is a regression. On-screen APPEARANCE and
full interactive-timing rows cannot be checked offscreen; they live in
cadgui-live-checklist.md.

Usage:
    run-cadgui-selftests.py [--all | NAME ...] [options]

Options:
    --shell PATH        the cadgui-shell binary (default: $CADGUI_SHELL, else the
                        cadgui-shell[.exe] next to this script)
    --golden PATH       the golden file (default: cadgui-selftests.golden here)
    --root PATH         CADGUI_CLAUTOLISP_DIR for the shell (default: the
                        clautolisp dir two levels up from this script)
    --timeout SECONDS   per-test timeout (default: 120)
    --use-selftest-flag drive via `--selftest NAME` instead of the env var
    --list              list the golden tests and exit
    --out DIR           directory for the shell's grab PNGs (default: a temp dir)
    --junit PATH        also write a JUnit XML report (one testcase per self-test;
                        a mismatch is a <failure>). For CI artifacts:reports:junit.
    -v, --verbose       print each shell invocation's captured output on FAIL

Exit code: 0 iff every run test matched its golden expected outcome AND every
golden test ran.
"""
import argparse
import os
import subprocess
import sys
import tempfile
import time
import xml.etree.ElementTree as ET

HERE = os.path.dirname(os.path.abspath(__file__))


def write_junit(path, results, total_time):
    """Write a minimal JUnit testsuite XML from RESULTS.

    RESULTS is [(name, ok, expected, actual, code, detail, elapsed)]. A test
    whose ACTUAL did not match its golden EXPECTED becomes a <failure>; the
    detail (and the expected/actual tokens) are the failure message, so the
    GitLab test report names exactly what diverged.
    """
    failures = sum(0 if r[1] else 1 for r in results)
    suite = ET.Element("testsuite", {
        "name": "cadgui-selftests",
        "tests": str(len(results)),
        "failures": str(failures),
        "errors": "0",
        "time": "%.3f" % total_time,
    })
    for name, ok, expected, actual, code, detail, elapsed in results:
        case = ET.SubElement(suite, "testcase", {
            "classname": "cadgui.selftests",
            "name": name,
            "time": "%.3f" % elapsed,
        })
        if not ok:
            fail = ET.SubElement(case, "failure", {
                "message": "expected=%s actual=%s exit=%s" % (expected, actual, code),
                "type": "golden-mismatch",
            })
            fail.text = detail or ""
    tree = ET.ElementTree(suite)
    # xml_declaration + utf-8 so GitLab's JUnit parser is happy.
    tree.write(path, encoding="utf-8", xml_declaration=True)


def load_golden(path):
    """Return [(name, expected, row, description)] from the golden file."""
    tests = []
    with open(path, encoding="utf-8") as fh:
        for line in fh:
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            parts = line.split(None, 3)
            if len(parts) < 2:
                continue
            name, expected = parts[0], parts[1].upper()
            row = parts[2] if len(parts) > 2 else "-"
            desc = parts[3] if len(parts) > 3 else ""
            tests.append((name, expected, row, desc))
    return tests


def default_shell():
    env = os.environ.get("CADGUI_SHELL")
    if env:
        return env
    exe = "cadgui-shell.exe" if os.name == "nt" else "cadgui-shell"
    return os.path.join(HERE, exe)


def run_one(shell, name, root, out_dir, timeout, use_flag, verbose):
    """Run one self-test; return (actual 'PASS'/'FAIL', exit_code, detail)."""
    env = dict(os.environ)
    env["QT_QPA_PLATFORM"] = "offscreen"
    env["CADGUI_CLAUTOLISP_DIR"] = root
    prefix = os.path.join(out_dir, "grab-" + name)
    if use_flag:
        cmd = [shell, "--selftest", name]
    else:
        env["CADGUI_MDI_" + name.upper()] = "1"
        cmd = [shell, "--mdi", prefix]
    try:
        proc = subprocess.run(cmd, env=env, cwd=root, timeout=timeout,
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        output = proc.stdout.decode("utf-8", "replace")
        code = proc.returncode
    except subprocess.TimeoutExpired:
        return ("FAIL", None, "timed out after %ss" % timeout)
    except OSError as exc:
        return ("FAIL", None, "could not run shell: %s" % exc)
    # The decisive line is the last one ending in "=> PASS" / "=> FAIL".
    verdict = None
    detail = ""
    for ln in output.splitlines():
        s = ln.strip()
        if s.endswith("=> PASS"):
            verdict, detail = "PASS", s
        elif s.endswith("=> FAIL"):
            verdict, detail = "FAIL", s
    if verbose and (verdict != "PASS" or code != 0):
        sys.stderr.write(output + "\n")
    # A test PASSes only when BOTH the line says PASS and the exit code is 0.
    actual = "PASS" if (verdict == "PASS" and code == 0) else "FAIL"
    if not detail:
        detail = "no '=> PASS/FAIL' line (exit=%s)" % code
    return (actual, code, detail)


def main(argv):
    ap = argparse.ArgumentParser(add_help=True, description="cadgui headless self-test runner")
    ap.add_argument("names", nargs="*", help="test names to run (default: all in the golden file)")
    ap.add_argument("--all", action="store_true", help="run every golden test (the default)")
    ap.add_argument("--shell", default=default_shell())
    ap.add_argument("--golden", default=os.path.join(HERE, "cadgui-selftests.golden"))
    ap.add_argument("--root", default=os.path.abspath(os.path.join(HERE, "..", "..")))
    ap.add_argument("--timeout", type=float, default=120.0)
    ap.add_argument("--use-selftest-flag", action="store_true")
    ap.add_argument("--list", action="store_true")
    ap.add_argument("--out", default=None)
    ap.add_argument("--junit", default=None,
                    help="write a JUnit XML report to this path")
    ap.add_argument("-v", "--verbose", action="store_true")
    args = ap.parse_args(argv)

    golden = load_golden(args.golden)
    golden_by_name = {t[0]: t for t in golden}

    if args.list:
        for name, expected, row, desc in golden:
            print("%-12s %-4s [row %s] %s" % (name, expected, row, desc))
        return 0

    if args.names:
        unknown = [n for n in args.names if n not in golden_by_name]
        if unknown:
            sys.stderr.write("unknown test name(s): %s\n" % ", ".join(unknown))
            return 2
        selected = [golden_by_name[n] for n in args.names]
    else:
        selected = golden

    if not os.path.exists(args.shell):
        sys.stderr.write("cadgui-shell not found: %s\n"
                         "  build it (clautolisp/cadgui/shell/build.sh) or pass --shell PATH\n"
                         % args.shell)
        return 3

    out_ctx = (tempfile.TemporaryDirectory() if args.out is None else None)
    out_dir = args.out if args.out else out_ctx.name
    if args.out:
        os.makedirs(out_dir, exist_ok=True)

    failures = 0
    results = []
    suite_start = time.perf_counter()
    try:
        for name, expected, _row, _desc in selected:
            t0 = time.perf_counter()
            actual, code, detail = run_one(args.shell, name, args.root, out_dir,
                                           args.timeout, args.use_selftest_flag, args.verbose)
            elapsed = time.perf_counter() - t0
            ok = (actual == expected)
            if not ok:
                failures += 1
            results.append((name, ok, expected, actual, code, detail, elapsed))
            status = "PASS" if ok else "FAIL"
            # Machine-readable, one line per test.
            print("SELFTEST %-12s %s (expected=%s actual=%s exit=%s) %s"
                  % (name, status, expected, actual, code, detail))
            sys.stdout.flush()
    finally:
        if out_ctx is not None:
            out_ctx.cleanup()

    total = len(selected)
    print("SELFTEST-SUMMARY %d/%d matched golden; %d regression(s)"
          % (total - failures, total, failures))
    if args.junit:
        write_junit(args.junit, results, time.perf_counter() - suite_start)
        print("SELFTEST-JUNIT %s" % args.junit)
    return 0 if failures == 0 else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
