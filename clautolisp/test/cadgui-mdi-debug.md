# cadgui live window -- visual test & debug session (Claude Desktop, thalassa)

**For: Claude Desktop running on thalassa (the Mac), with computer-use (screen
view + clicks/keystrokes).** You can *see* the windows; a terminal-only agent
cannot, which is why this session exists. Work on the `qt6-gui` branch of
`~/src/ogamita/clautolisp`.

Goal: confirm the cadgui live multi-window app draws correctly in response to
real commands and clicks, using the on-screen **trace console** to tie each
visible result to the action that caused it; fix what is broken; report.

---

## 1. What this is

`cadgui-shell --mdi` is the live multi-window CAD host: an embedded ECL running
the real clautolisp engine, with two document windows ("cadgui doc A", "cadgui
doc B"), each a drawing canvas plus a command line, and a shared **"cadgui
trace"** console window. Typing an AutoLISP command runs it in that document; a
`(getpoint)` inside it parks and is answered by a **left-click on that
document's canvas**. Two documents interleave through one cooperative scheduler.

**Ground truth (already verified headless):** the engine, getpoint park/resume,
`(command "LINE" ...)` drawing, and the canvas repaint ALL work offscreen -- a
headless run drew one line per document (`done=1; 2 prims`). So any failure you
see on screen is in the **GUI interaction layer** (coordinate mapping, repaint
trigger, or missing visual feedback), not the engine. The console will show you
which.

## 2. Build and launch

```sh
cd ~/src/ogamita/clautolisp
git checkout qt6-gui && git pull
bash clautolisp/test/build-and-run-mdi.sh
```

This builds with the platform compiler (`c++` = Apple clang, matching Homebrew
Qt6's libc++) and launches via `run.sh --mdi` (which clears the fasl cache and
raises the stack -- the plain path recompiles the tree at startup, ~96 s cold;
be patient on first launch). Three windows should appear: **doc A**, **doc B**,
and **cadgui trace**. (Qt uses the native Cocoa plugin -- no XQuartz needed.)

If you iterate a lot, build the frozen engine once for instant restarts:
`cd clautolisp/cadgui/shell && bash build-cadgui-lib.sh` then relaunch with
`CADGUI_USE_LIB=1 bash clautolisp/test/build-and-run-mdi.sh`. (This needs a
source-built ECL with `libcmp.a`; if the build complains it is missing, stay on
the plain path.)

## 3. Reading the trace console

Every action logs one line (also echoed to the terminal, prefixed `[cadgui]`):

```
setup: doc 0 step=PARK                 <- doc launched, waiting for a command
doc 0 command: (command "LINE" (getpoint) (getpoint))
doc 0 click: dev=(142.0,98.0) world=(2.13,4.07) viewReady=1 haveFit=0
driver: INPUT  requests=((DOCUMENT A TYPE INPUT))   <- input delivered
driver: PARK   requests=((DOCUMENT A TYPE INPUT))   <- a doc parked awaiting input
doc 0 after-command: 1 entities        <- the command finished; model grew
doc 0 publish: 1 prims                 <- the canvas snapshot was refreshed
driver: DONE   requests=NIL            <- a doc's thread finished
```

`requests=(...)` is the live list of documents currently awaiting a point -- the
authoritative "who is cadgui waiting on". `doc N click: ... world=(wx,wy)` is the
world coordinate a click mapped to: **this is the key diagnostic** -- the world
point should be near where you clicked within the view, small numbers, not
hundreds or negative-hundreds.

## 4. The test matrix -- do each, record pass/fail + a screenshot

| # | Action | Expected on screen | Expected in trace |
|---|--------|--------------------|-------------------|
| A | Launch | 3 windows: doc A, doc B, trace | `setup: doc 0 step=PARK`, `doc 1 step=PARK` |
| B | In doc A command line, type `(command "LINE" (getpoint) (getpoint))`, Enter | command line clears | `doc 0 command: ...`, then `driver: INPUT`, `driver: PARK requests=((DOCUMENT A ...))` |
| C | Click once in doc A's canvas | (see G re: feedback) | one `doc 0 click: ... world=(...)` |
| D | Click a second point in doc A | **a line segment appears between your two clicks** | `doc 0 after-command: 1 entities`, `doc 0 publish: 1 prims` |
| E | Check the world coords logged at C/D | n/a | `world=` values are near the clicked spot, small, sane (not ~hundreds, not negative-hundreds) |
| F | Repeat B-D in doc B | doc B gets its own line; **doc A unchanged** | `doc 1 ...`; doc 0 prims stays 1 |
| G | While doc A awaits a point (after B, before clicking) | Is there any crosshair / "specify point" prompt on the canvas? | `requests` lists doc A |
| H | Interleave: type the LINE command in A then in B; give A one point, then B one point, then A's second, then B's second | each window draws its OWN line, no cross-bleed | `requests` lists BOTH while both await; each `publish: 1 prims` |

## 5. Known hypotheses (what to confirm or fix)

1. **Coordinate mapping (fixed this cycle -- verify).** Clicks used to map through
   an un-fit view (world = raw device pixels), so the first line landed far
   off-screen and looked like nothing drew. `MdiCanvas::ensureViewInit()` now
   gives the canvas a default view (world box roughly [-10,10]) before any
   geometry, so clicks map to sane world coords. **Confirm (row E)** that
   `world=` is sane and that a line actually appears (row D). If it still does
   not, read the `world=` values and the `publish: N prims` line: prims>0 but no
   visible line => a view/repaint problem; prims stays 0 => the command did not
   complete (check that both clicks produced `doc N click` lines and that the
   second click's `driver: INPUT` was followed by `after-command`).

2. **No getpoint feedback on the canvas (likely still broken -- fix).** The MDI
   canvas shows no crosshair or prompt while a document awaits a point, so it
   "doesn't look like it's asking" even though it is (the `requests` line proves
   it is). The single-window `Canvas` has a crosshair gated on `g_awaiting`
   (search `g_awaiting` in `cadgui-shell.cpp`); the MDI canvas needs the
   equivalent, per-document.

   **Safe recipe (do NOT call Lisp from the Qt main thread -- the driver thread
   is already eval'ing; concurrent eval races):** add an ECL-callable
   `cadgui-gui-await` taking a document index and a boolean, register it like
   `CADGUI-GUI-LOG` in `run_mdi_live`, and have it set a per-document
   `std::atomic<bool>` + request that canvas's repaint. Call it from the Lisp
   driver loop (`MDI_LIVE_SETUP`): after each `drive-step`, for each index set
   the flag from whether that document's key is in
   `cadgui-workspace-pending-requests`. Then `MdiCanvas::paintEvent` draws a
   crosshair at `cursorDev` and a "specify point:" string when its flag is set.
   Keep the engine untouched; this is all shell-side.

3. **`_LINE` / bare `(getpoint)` at the command line.** `_LINE` is not AutoLISP
   (it is an AutoCAD command-line verb) -- typed into the command line it is an
   unbound symbol and does nothing (the loop swallows the error). That is
   expected, not a bug; the command line evaluates AutoLISP. A bare `(getpoint)`
   DOES wait for a click (watch `requests`), it just does not draw anything --
   also expected. Draw with `(command "LINE" (getpoint) (getpoint))` or
   `(command "CIRCLE" (getpoint) 5.0)`.

## 6. Fix loop

For any broken row: use the console + a screenshot to localize it, edit
`clautolisp/cadgui/shell/cadgui-shell.cpp` (shell/UI) -- avoid engine changes
unless the trace proves the engine is wrong -- then
`cd clautolisp/cadgui/shell && bash build.sh` and relaunch
`bash run.sh --mdi`. Re-verify the row. Prefer the frozen engine (section 2) so
rebuilds are seconds, not ~96 s.

## 7. Guardrails (match the repo conventions)

- Work on **`qt6-gui`**. **Never** push to master, force-push, or merge.
- A source change bumps the DEVELOP counter in **BOTH**
  `clautolisp/tools/clautolisp/source/version.lisp` and
  `autolisp-front-end/tools/alfe/source/version.lisp` to the SAME value, in the
  same commit (current baseline is below -- increment from whatever is live when
  you commit).
- **Commit messages are plain ASCII** (hyphens not dashes, straight quotes, no
  backticks) -- a CI check enforces it and the Windows runner breaks otherwise.
- End each commit message with:
  `Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>` and a
  `Claude-Session:` line with your session URL.
- Put the version in the commit subject, e.g.
  `clautolisp 2.5.X: cadgui MDI getpoint crosshair + prompt`.
- Push to `qt6-gui` when green.

## 8. Report back

Give pjb: the filled-in section-4 matrix (pass/fail per row) with a screenshot of
each document window after drawing and of the trace console; the `world=` values
you observed (row E); a list of fixes made with their commit SHAs; and any row
still failing with your best diagnosis from the trace. If everything passes,
say so plainly and attach the two-windows-with-lines screenshot.
