#!/bin/bash
# Build the cadgui frozen shell and run the headless offscreen self-test suite.
#
# The single CI entry point for the cadgui GUI non-regression gate
# (deferred-cadgui-selftest-ci / deferred-cadgui-gui-nonregression-harness
# acceptance criterion 4): it chains the three steps a human runs by hand --
#
#   1. build-cadgui-lib.sh        -- the ONE cold ECL compile of the frozen
#                                    monolithic library (clears the ecl-* cache;
#                                    this ECL cannot reuse a warm cache).
#   2. CADGUI_USE_LIB=1 build.sh  -- link the frozen shell (C++, no ECL).
#   3. run-cadgui-selftests.py --all, offscreen -- every golden self-test.
#
# Exit 0 iff every test matched its golden expected outcome (the runner's own
# aggregate gate). The shell's grab PNGs are written under $CADGUI_SELFTEST_OUT
# (default <here>/selftest-grabs) so a CI lane can upload them as artifacts.
#
# Needs: ECL + libecl-dev (ecl-config), Qt6 (pkg-config Qt6Widgets), a C++
# compiler, libffi-dev, pkg-config, python3. Override the ECL with ECL=<path>.
# Exit 0 = pass; 2 = a build step failed; the runner's own code otherwise.
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"             # .../clautolisp (holds clautolisp.asd)
export CADGUI_CLAUTOLISP_DIR="$root"
out="${CADGUI_SELFTEST_OUT:-$here/selftest-grabs}"
junit="${CADGUI_SELFTEST_JUNIT:-$out/cadgui-selftests.junit.xml}"
mkdir -p "$out"

echo "=== cadgui-selftest-suite: build the frozen library (cold ECL) ==="
bash "$here/build-cadgui-lib.sh" || { echo "cadgui-selftest-suite: frozen-lib build failed" >&2; exit 2; }

echo "=== cadgui-selftest-suite: link the frozen shell ==="
CADGUI_USE_LIB=1 bash "$here/build.sh" || { echo "cadgui-selftest-suite: shell link failed" >&2; exit 2; }

echo "=== cadgui-selftest-suite: run the offscreen self-tests ==="
# No --shell: the runner's default_shell resolves the binary next to it with the
# platform's executable extension (cadgui-shell.exe on Windows, cadgui-shell
# elsewhere), matching what build.sh wrote.
QT_QPA_PLATFORM=offscreen python3 "$here/run-cadgui-selftests.py" \
    --golden "$here/cadgui-selftests.golden" \
    --use-selftest-flag --all --out "$out" --junit "$junit"
