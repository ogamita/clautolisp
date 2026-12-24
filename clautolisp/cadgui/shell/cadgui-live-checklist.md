# cadgui live (on-screen) non-regression checklist

Part of **cadgui-gui-nonregression-harness**. The headless self-tests
(`run-cadgui-selftests.py`, golden in `cadgui-selftests.golden`) cover every
engine / draw / open-close / selection / option / quit **path** offscreen. What
they cannot check is **on-screen appearance** and **real interactive timing** --
a true cursor, compositor and repaint. Those are the rows below.

This list is **portable**: it is written for Linux, macOS and Windows, not for
one machine. Run it with a screen-capable agent (Claude Desktop computer-use /
Claude-in-Chrome is not applicable -- this is a native app) or a human. It
replaces the thalassa/macOS-only prose of the earlier `clautolisp/test/cadgui-mdi-debug.md`.

## Automated (Xvfb) coverage of the draw + preview path -- `run-cadgui-live-screenshot.sh`

The intended "future screenshot-capturing CI" named above now exists for Linux as
`run-cadgui-live-screenshot.sh`. On a machine with Xvfb + xdotool + ImageMagick it
brings up a headless X server, launches the real `--mdi` shell on it, draws a LINE
through the **on-screen UI** (the doc A "Line" toolbar button, then two canvas
clicks -- the real device->world->getpoint->commit path, with the `*cadgui-preview*`
ghost exercised live), captures a screenshot, and gates on BOTH the shell's own
draw log (`after-command: 1 entities` / `publish: 1 prims`) AND the pixels painted
on the canvas crop. It is the automated counterpart of **row G's draw+commit** and
a smoke test that the live compositor/repaint path works at all; exit 0 = the line
drew and painted. It drives via toolbar + canvas clicks (fixed `--mdi` layout
coordinates), NOT the keyboard, so it is independent of the command-line
keyboard-routing (A2, already implemented). A second gate (c) moves the cursor OVER
the drawn line and asserts the idle **entity hover highlight** fired (`hover: entity`
in the shell log + a hover screenshot) -- the automated counterpart of B3c's hover.

**Run it under a floating window manager (2026-12-24).** Under a *bare* Xvfb with
**no window manager**, only position-based canvas clicks land -- toolbar button
clicks and keyboard input do not (no window gets focus, toolbar activation is
racy). So drive the live app with a **floating** WM in the Xvfb session:

- **Window Maker** (`wmaker`) is the one tested here. It keeps each MDI top-level
  window (doc A, doc B, trace console) decorated and in place, and assigns
  keyboard focus, so a form typed after `xdotool windowactivate <docA>` reaches
  the command line and commits. This is how B3c's hover was verified live: type
  `(command "LINE" "-9,5" "6,-8" "")`, then sweep the cursor across the canvas --
  the shell log shows `after-command: 1 entities` -> `publish: 1 prims` ->
  `doc 0 hover: entity <h>`. See `run-cadgui-live-screenshot.sh`.
- **ratpoison** (tiling) also runs the shell but maximises one window per frame,
  so the console covers the doc windows; reach a doc with `ratpoison -c
  "select ..."`/split commands. Fine for a single-window check, awkward for the
  multi-window MDI (argues for an optional tabbed/docked layout).

(Historical: before clautolisp 2.5.253 the frozen-lib shell drew NOTHING -- a
runtime ASDF lookup of `clautolisp/drawing` threw in the registry-less frozen
image and the MDI driver never started; fixed, see
`issues/closed/deferred-cadgui-shell-rebuild-revalidation.issue`.)

The remaining rows -- the ghost rubber-band *following the cursor* mid-read
(G.3), grip glyph crispness (N), live vertex-drag (O) -- still want their own
scripted-click + screenshot assertions under the WM.

## Build and launch (per platform)

Build the shell, then launch the live multi-window app (no grab prefix => a real
display):

- **Linux**: `cd clautolisp/cadgui/shell && CADGUI_USE_LIB=1 bash build.sh`,
  then `./cadgui-shell --mdi` on an X11/Wayland session. (A real display is
  required; `QT_QPA_PLATFORM=offscreen` is for the headless suite only. Xvfb
  gives a true cursor/compositor if no physical display is available and is the
  intended path for a future screenshot-capturing CI.)
- **macOS**: build the same way; `./cadgui-shell --mdi` from Terminal on a
  logged-in desktop session.
- **Windows** (MSYS2/MinGW, Qt 6.12 on `pfenny`): build per `run-windows.sh`,
  then `cadgui-shell.exe --mdi` from a desktop session. Take the CAD slot lock
  first (`C:\msys64\tmp\creneau-cao.txt`) if sharing the machine.

Two document windows (doc A, doc B) and a trace console open. Watch the trace
console AND the canvas.

## Rows (G, N, O, X -- the live-only matrix rows)

For each: perform the action, record PASS/FAIL and a screenshot. "Expected" is
the same on all three platforms; note any platform difference in font/AA only.

### G -- getpoint crosshair + ghost preview
1. In doc A's command line type: `(command "LINE" (getpoint) (getpoint))` and Enter.
2. Move the cursor over doc A's canvas **without clicking**.
   - **Expected**: a dashed **crosshair** tracks the cursor and the prompt reads
     the command's own text (e.g. "Specify first point:" / after the first click
     "Specify next point:") -- not the generic fallback.
3. Click once, then move again.
   - **Expected**: a **ghost rubber-band** segment (B1 engine-park preview) grows
     from the first point to the cursor.
4. Click a second point.
   - **Expected**: the segment commits to a solid line; crosshair and ghost
     vanish when the command completes.

### N -- selection grips (B3a)
1. With a line and a circle drawn, click a line in empty command state (pick-first).
   - **Expected**: small **square** grips at the line's endpoints and midpoint;
     a **diamond**/square at the circle's centre and quadrant radius grips. The
     grips are crisp and correctly placed on the geometry.
2. Click empty space.
   - **Expected**: the grips clear (no stale grips -- see the pickbox/selection
     polish work, cadgui-entsel-pickbox-and-selection-polish MINOR 1).

### O -- polyline midpoint grips + drag (B3b)
1. Draw an open polyline of 3+ segments; select it.
   - **Expected**: **square** grips at each vertex and a **triangle** grip at
     each segment midpoint (plus the wrap edge's midpoint if the polyline is
     closed).
2. Drag a vertex grip.
   - **Expected**: the two incident segments follow the dragged vertex live; on
     release the polyline is updated. No flicker or stray geometry.

### X -- crash-1 interactive regression (plain drawing)
The headless `repeat` self-test proves the engine PATH; this confirms the real
**interactive click timing** that first exposed the crash.
1. Draw a line in doc A (two clicks).
2. Draw a line in doc B (two clicks).
3. Draw **a second line in doc B** (two more clicks).
   - **Expected**: all lines draw; the app does **not** die with "invalid or
     protected memory" or an endless "Jumping to the outermost toplevel prompt".
   - Background: the original crash was macOS-specific (ECL document-thread C
     stack: 512 KB pthread vs 8 MB RLIMIT_STACK), fixed in clautolisp 2.5.18.
     Re-run this row on macOS after any change to the document-thread launch or
     the ECL version.

## Trace-console follow (MINOR 2)
While a long command streams lines to the trace console, scroll up by hand, then
scroll back to the bottom.
- **Expected**: the console follows the tail while the view is at the bottom,
  stops following when you scroll up, and **resumes** following when you scroll
  back down (cadgui-entsel-pickbox-and-selection-polish MINOR 2).

## Reporting
Record, per platform: a PASS/FAIL per row, a screenshot of G/N/O, and the OS +
Qt version. A FAIL on any row, or a visible difference from the Expected text
(beyond font/anti-aliasing), is a regression to file as an issue linked to
cadgui-gui-nonregression-harness.
