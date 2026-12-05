# cadgui live window -- visual test & debug session (Claude Desktop, thalassa)

**For: Claude Desktop running on thalassa (the Mac), with computer-use (screen
view + clicks/keystrokes).** You can *see* the windows; a terminal-only agent
cannot, which is why this session exists. Work on the `qt6-gui` branch of
`~/src/ogamita/clautolisp`.

Goal: confirm the cadgui live multi-window app draws correctly in response to
real commands and clicks, using the on-screen **trace console** to tie each
visible result to the action that caused it; fix what is broken; report.

---

## 0. START HERE -- reproducible crashes in 2.5.16 (the real task)

2.5.16 was tested live on thalassa and **crashes reproducibly during normal
use**. These are the priority; the section-4 verify matrix is secondary. All of
this was diagnosed from the terminal + crash dump by a headless agent that
cannot see the screen -- you can, so you can actually reproduce and fix them.
The headless harness (`CADGUI_MDI_OPENCLOSE`, `CADGUI_MDI_REPEAT` and the plain
`--mdi` draw) does
**NOT** reproduce crash 1: it uses synthetic click timing, so the race below
never opens. You must reproduce with **real interactive clicks**.

### Crash 1 -- SIGSEGV during plain drawing (REGRESSION, highest priority)

- **Repro (both live runs hit it):** draw a line in doc A, draw a line in doc B,
  then issue a *second* `(command "LINE" (getpoint) (getpoint))` in doc B. It
  dies with `Detected access to an invalid or protected memory address`, then an
  endless loop of `Jumping to the outermost toplevel prompt`.
- **Crash dump:** SIGSEGV on a **document thread** evaluating compiled cador code
  (`thread_entry_point` -> bordeaux-threads -> `ecl_interpret` ->
  `sigsegv_handler`), not on the Qt main thread.
- **RESOLVED 2026-12-06 -- NOT a memory race: a C stack overflow on the
  document thread, caused by an ECL bug on macOS.** ECL creates threads with
  default pthread attributes (512 KB of stack on macOS) but places each thread's
  overflow limit from `RLIMIT_STACK` (8 MB). Deep but ordinary evaluation on a
  document thread therefore ran off the real stack instead of signalling
  `EXT:STACK-OVERFLOW`. Standalone proof: in plain `ecl`, native recursion that
  signals a clean `STACK-OVERFLOW` on the main thread at depth 200000 kills the
  process at depth ~20000 in a thread. Linux is unaffected (glibc's default
  thread stack equals `RLIMIT_STACK`). Fixed by an ECL patch (threads get the
  stack their environment assumes); details, the check, and the build note in
  `clautolisp/cadgui/shell/NOTES-ecl.md`, section "ECL thread C stacks on macOS".
  The crash was not deterministic at "the second command": a live session with
  real clicks (5 commands over both windows) did not hit it -- usage near the
  512 KB edge varies.
- **A real but separate race remains, much narrower:** `cadgui-workspace-drive-step`
  diffs every document's entity count (`%cadgui-note-entity-changes`) on EVERY
  event, including an `:input` that arrives while a just-resumed document is
  still mutating its drawing. It needs a click within milliseconds of a command
  finishing, so it cannot explain crash 1. Narrow fix: diff only on `:park` /
  `:done` events. The serialize-the-driver and revert-open/close directions
  proposed earlier are NOT needed for crash 1.

### Crash 2 -- `(command "_QUIT" "_N")` aborts in cl_shutdown

- **Repro:** type `(command "_QUIT" "_N")` in a doc command line.
- **Crash dump:** `SIGABRT` in `cl_shutdown` -> `ecl_library_close_all` ->
  `dlclose` -> `set_guard_page` -> `ecl_internal_error` -> abort
  (`Unable to mprotect environment. [22: Invalid argument]`).
- **Diagnosis:** cador's `QUIT` command tore the **embedded ECL engine down from
  inside a document (worker) thread** while other threads were live -- fatal in
  this embedded multi-thread host. `_QUIT` should route a graceful request to
  the shell (close windows, and if really exiting call `ext:quit` / app quit on
  the **Qt main thread**), never shut the engine from a worker. This is an
  engine/command-behaviour issue, separate from crash 1.
- **Correction (2026-12-06, from the macOS crash report):** the abort is on the
  **main thread during process exit**, not on a worker: `main` returns ->
  `exit()` -> ECL's atexit `cl_shutdown` -> `dlclose`, and an ECL interrupt
  signal lands mid-`dlclose` (`process_interrupt_handler` -> `set_guard_page`
  -> `ecl_internal_error` -> abort). So QUIT made the app's event loop return
  while document threads were still live. Likely fix: route QUIT to the shell
  and end with `_exit()` after the windows close, as the C-c handler
  (`cadgui_sigint_handler`) already does, so ECL's teardown never runs with
  threads parked.
- **Fixed in 2.5.18 (poseidon session):** every runner-thread mode now ends
  through `cadgui_exit_no_teardown(rc)` (flush stdio, `_exit`), so ECL's atexit
  `cl_shutdown` never runs with document threads alive. Re-checked on thalassa
  with the patched ECL: the headless plain `--mdi`, `CADGUI_MDI_OPENCLOSE` and
  `CADGUI_MDI_REPEAT` runs all PASS and exit 0 (plain and openclose exited 134
  before). A live `(command "_QUIT" "_N")` ends `run_mdi_live` through the same
  path, but has not been re-tried interactively yet.

### Also reported (lower priority)

- **Crosshair shows in BOTH windows** as soon as the first command is issued in
  the first window. The crosshair is gated on `g_docAwait[idx] && g_docInCommand[idx]`
  (both per-index atomics in `cadgui-shell.cpp`); `g_docInCommand` is set on
  command submit and cleared by the after-command publish. Check that the gate is
  read per-window in `MdiCanvas::paintEvent` and that doc B's `g_docInCommand`
  is not being set when only doc A has a command running.
- **`_NEW` typed at the command line does nothing** -- expected (`_new` is an
  unbound symbol; the command line evaluates AutoLISP, not AutoCAD verbs). A real
  new-window trigger wants a **menu / menu-bar item**, not only a QShortcut, on
  macOS (pjb asked for this). Ctrl/Cmd+N is wired via `QShortcut` but needs the
  menu to be discoverable.

---

## 1. What this is

`cadgui-shell --mdi` is the live multi-window CAD host: an embedded ECL running
the real clautolisp engine, with two document windows ("cadgui doc A", "cadgui
doc B"), each a drawing canvas plus a command line, and a shared **"cadgui
trace"** console window. Typing an AutoLISP command runs it in that document; a
`(getpoint)` inside it parks and is answered by a **left-click on that
document's canvas**. Two documents interleave through one cooperative scheduler.
Since 2.5.17 a click on a document that is NOT asking for a point (idle at its
prompt) is ignored, and the trace says `doc N click: ... -- ignored (no point
requested)`; before, the click text ran as a command line.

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
   trace. **CAUTION:** these are the very additions implicated in crash 1 (see
   section 0) -- they pass headless but appear to have destabilised the live
   drawing path. Treat section 0 as the task; this row is just how to exercise
   the feature once the race is fixed (or reverted).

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
