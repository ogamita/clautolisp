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
| G | While doc A awaits a point (after B, before clicking) | a dashed **crosshair + "specify point:"** shows on the canvas; it **disappears** once the line is done (back at the command prompt) | `requests` lists doc A |
| H | Interleave: type the LINE command in A then in B; give A one point, then B one point, then A's second, then B's second | each window draws its OWN line, no cross-bleed | `requests` lists BOTH while both await; each `publish: 1 prims` |
| I | Press **Cmd+N** (Ctrl+N on non-mac) in any window | a **new document window** (doc C) opens | `open doc 2 requested`, then a `driver: PARK` for doc C |
| J | Draw a line in doc C, then press **Cmd+W** (Ctrl+W) in it | doc C **closes** (window gone); doc A/B untouched | `close doc 2 requested`, `closed doc 2` |
| K | After drawing a line (row D): does the **view stay put**? | the line stays exactly where you clicked -- **no zoom/rescale** when it appears | `haveFit=0` stays 0 in `doc N click` lines |

## 5. Known behaviour (all confirmed headless -- verify on screen)

1. **Coordinate mapping + no auto-zoom (fixed -- verify rows D/E/K).** Clicks map
   through a fixed default view (world box roughly [-10,10], set by
   `ensureViewInit()`); the view does **not** auto-fit to geometry any more (that
   old refit zoomed in the instant a line appeared, so it no longer sat where you
   clicked). **Confirm (row K)** the view stays put and the line lands where
   clicked, and (row E) that `world=` is sane. If a line still does not show:
   prims>0 but nothing visible => the geometry is outside the default view (pan
   with middle-drag / zoom with the wheel); prims stays 0 => the command did not
   complete (check both clicks logged `doc N click` and the 2nd `driver: INPUT`
   was followed by `after-command`).

2. **getpoint crosshair (fixed -- verify row G).** While a command is asking for a
   point, a dashed crosshair + "specify point:" follows the cursor; it clears when
   the command finishes. It is gated on an in-command flag so it does NOT linger
   at the top-level command prompt (the earlier bug). If it lingers or never
   shows, that gate (`g_docInCommand`, set on command submit, cleared by the
   after-command publish) is the thing to check.

3. **Open/close/switch (new -- verify rows I/J).** Cmd+N (Ctrl+N) opens a new
   document window; Cmd+W (Ctrl+W) closes the focused one. Switch/focus is just OS
   window focus (each window drives its own document). Open/close run on the
   driver thread at an idle safe point (`cadgui-workspace-idle-p`); if a window
   does not open/close, check for `open doc N requested` / `closed doc N` in the
   trace.

4. **`_LINE` / bare `(getpoint)` at the command line.** `_LINE` / `_NEW` are not
   AutoLISP (they are AutoCAD command-line verbs) -- typed into the command line
   they are unbound symbols and do nothing. That is expected; the command line
   evaluates AutoLISP. A bare `(getpoint)` DOES wait for a click, it just does not
   draw. Draw with `(command "LINE" (getpoint) (getpoint))`. NOTE a known parity
   gap: real LINE keeps asking for points until an empty/ESC (a connected run);
   one segment is `(command "LINE" (getpoint) (getpoint) nil)`. The current engine
   LINE stops after two points -- tracked in cadgui-3-2d-parity, not a shell bug.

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
