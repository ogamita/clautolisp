#!/bin/bash
# run-cadgui-live-screenshot.sh -- the first LIVE (on-screen) cadgui check.
#
# cadgui-gui-nonregression-harness names an Xvfb screenshot-capturing path as the
# intended future CI for the live-only rows of cadgui-live-checklist.md (G/N/O/X):
# the rows the OFFSCREEN self-tests (run-cadgui-selftests.py) cannot cover, because
# they need a true cursor, compositor and repaint. This script realises that path
# on Linux: it brings up Xvfb, launches the real --mdi shell on it, DRAWS geometry
# through the on-screen UI (the "Line" toolbar button + two canvas clicks -- the
# device->world->getpoint->commit path, with the *cadgui-preview* ghost exercised
# live), captures a screenshot, and gates on BOTH the shell's own draw log AND the
# pixels actually painted on the canvas. It replaces "ask a human to look" with an
# automated check plus an inspectable artifact.
#
# It drives via TOOLBAR + CANVAS clicks (fixed framebuffer coordinates of the
# deterministic --mdi layout), NOT the keyboard -- so it does not depend on the
# command-line keyboard routing (cadgui-interactive-ux-pass1 A2, still open).
#
# Usage: run-cadgui-live-screenshot.sh [--shell PATH] [--out DIR] [--keep]
# Exit 0 = the line drew on screen (log + pixels agree); non-zero otherwise.
# Requires: Xvfb, xdotool, ImageMagick (import/convert). Skips (exit 0) with a
# note when any is absent, like the offscreen harness skips an unbuilt binary.

set -u
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"              # .../clautolisp (holds clautolisp.asd)
shell_bin="$here/cadgui-shell"
out="$here"
keep=0
while [ $# -gt 0 ]; do
  case "$1" in
    --shell) shell_bin="$2"; shift 2 ;;
    --out)   out="$2"; shift 2 ;;
    --keep)  keep=1; shift ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
done

for tool in Xvfb xdotool import convert; do
  command -v "$tool" >/dev/null 2>&1 || { echo "[skip] $tool absent -- live screenshot check needs Xvfb + xdotool + ImageMagick"; exit 0; }
done
[ -x "$shell_bin" ] || { echo "[skip] $shell_bin not built (build.sh first)"; exit 0; }

mkdir -p "$out"
shot="$out/cadgui-live-line.png"
log="$out/cadgui-live-shell.log"
disp=":99"
# A free display number (avoid clobbering a parallel run).
for n in 99 98 97 96 101 102; do
  [ -e "/tmp/.X${n}-lock" ] || { disp=":$n"; break; }
done

cleanup() {
  [ -n "${shell_pid:-}" ] && { kill "$shell_pid" 2>/dev/null; sleep 1; kill -9 "$shell_pid" 2>/dev/null; }
  [ -n "${xvfb_pid:-}" ] && kill "$xvfb_pid" 2>/dev/null
}
trap cleanup EXIT

rm -rf "$HOME/.cache/common-lisp/ecl-"* 2>/dev/null || true
Xvfb "$disp" -screen 0 1600x1000x24 >"$out/cadgui-live-xvfb.log" 2>&1 &
xvfb_pid=$!
sleep 2
export DISPLAY="$disp"
export CADGUI_CLAUTOLISP_DIR="$root"
{ ulimit -s 262144 2>/dev/null || ulimit -s 131072 2>/dev/null || true; }
cd "$root" || exit 3
"$shell_bin" --mdi >"$log" 2>&1 &
shell_pid=$!

# Wait for the window (a frozen-library binary comes up in well under a minute;
# a source-loading one pays the ECL cold compile, so allow generously).
win=""
for i in $(seq 1 100); do
  sleep 3
  win="$(xdotool search --name cadgui 2>/dev/null | head -1)"
  [ -n "$win" ] && break
  kill -0 "$shell_pid" 2>/dev/null || { echo "FAIL: shell exited before a window appeared"; tail -20 "$log"; exit 1; }
done
[ -n "$win" ] || { echo "FAIL: no cadgui window after $((i*3))s"; tail -20 "$log"; exit 1; }
sleep 4

# Draw one LINE in doc A through the on-screen UI. Coordinates are the fixed
# --mdi layout: doc A's "Line" toolbar button, then two points on doc A's canvas.
# (If the shell window layout changes, update these three clicks.)
xdotool mousemove 133 98  click 1 ; sleep 1    # doc A toolbar: Line
xdotool mousemove 110 200 click 1 ; sleep 1    # first point on the canvas
xdotool mousemove 300 360 click 1 ; sleep 1    # second point -> the segment commits
xdotool key Escape ; sleep 1

import -window root "$shot" 2>"$out/cadgui-live-import.log" \
  || { xwd -root -silent | convert xwd:- "$shot"; }

# Gate (a): the shell's own log says the interactive draw committed one entity.
if ! grep -q "after-command: 1 entities" "$log" || ! grep -q "publish: 1 prims" "$log"; then
  echo "FAIL: the toolbar+canvas draw did not commit a line (see $log)"
  grep -E "click:|after-command|publish|preview|error|ERROR" "$log" | tail -20
  exit 1
fi

# Gate (b): the canvas actually painted the line -- the doc A canvas region is not
# all background. Threshold the crop and measure the painted fraction.
frac="$(convert "$shot" -crop 300x300+40+115 +repage -threshold 35% -format '%[fx:mean]' info: 2>/dev/null)"
painted="$(awk -v f="${frac:-0}" 'BEGIN{print (f>0.0005)?1:0}')"
if [ "$painted" != "1" ]; then
  echo "FAIL: the line did not paint on the canvas (painted fraction ${frac})"
  exit 1
fi

# Gate (c): idle HOVER highlight (cadgui-interactive-ux-pass1 B3c). Move the
# cursor OVER the drawn line's midpoint (no click) and confirm the shell's idle
# hover hit-test fired -- it logs "hover: entity <handle>" when the cursor is
# over a display primitive. A second screenshot captures the cyan hover overdraw.
# The midpoint of the two canvas clicks above is about (205,280).
hovshot="$out/cadgui-live-hover.png"
xdotool mousemove 205 280 ; sleep 1
xdotool mousemove 206 281 ; sleep 1            # nudge so a move event fires on the line
import -window root "$hovshot" 2>/dev/null || { xwd -root -silent | convert xwd:- "$hovshot"; }
if ! grep -q "hover: entity" "$log"; then
  echo "FAIL: idle hover over the line did not fire the entity hover hit-test (see $log)"
  grep -E "hover:|click:" "$log" | tail -10
  exit 1
fi

echo "PASS: cadgui live -- Line drawn through the on-screen UI, committed and painted;"
echo "      idle hover over it fired the entity hover highlight (B3c)."
echo "      shell log: $log"
echo "      screenshots: $shot (painted fraction ${frac}); $hovshot (hover)"
[ "$keep" = 1 ] || true
exit 0
