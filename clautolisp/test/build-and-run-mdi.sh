#!/bin/bash
# clautolisp/test/build-and-run-mdi.sh
#
# One-step build + launch of the cadgui live multi-window app (the --mdi path)
# for a visual test/debug session. Run it from anywhere; it finds the repo by
# its own location. It builds the Qt6 shell with the platform compiler, then
# launches two document windows plus the trace console.
#
#   bash clautolisp/test/build-and-run-mdi.sh            # plain (ASDF load at
#                                                        # startup, ~96 s cold)
#   CADGUI_USE_LIB=1 bash clautolisp/test/build-and-run-mdi.sh
#                                                        # frozen engine, instant
#                                                        # start (needs the lib:
#                                                        # bash build-cadgui-lib.sh)
#
# The plain path clears the ECL fasl cache each run (this ECL cannot reuse a warm
# cache -- the planner overflows the C stack) and raises the stack; run.sh does
# the same. For repeated runs, prefer the frozen engine.
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
shell="$(cd "$here/../cadgui/shell" && pwd)"
echo "=== building cadgui-shell (CXX=${CXX:-c++}, CADGUI_USE_LIB=${CADGUI_USE_LIB:-0}) ==="
bash "$shell/build.sh"
echo "=== launching --mdi (two doc windows + trace console) ==="
echo "    doc A, doc B: a canvas + a command line each."
echo "    cadgui trace: every action/command/message."
exec bash "$shell/run.sh" --mdi
