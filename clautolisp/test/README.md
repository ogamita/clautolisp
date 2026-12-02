# clautolisp/test/ -- manual & visual debug sessions

This directory holds **interactive / visual test-and-debug sessions** -- the kind
that need a human or a screen-aware agent (Claude Desktop with computer-use)
looking at real windows, not the automated FiveAM suites.

The automated unit tests live elsewhere and stay the source of truth for
behaviour:
- `make -C clautolisp test-sbcl` / `test-ccl` -- the CL suites.
- `clautolisp/cadgui/shell/run-cadgui-tests.sh` -- the cadgui CL suite on ECL.
- `clautolisp/cadgui/shell/run-cadgui-driveability.sh` -- the action-layer guard.

## Contents

- **`cadgui-mdi-debug.md`** -- a self-contained session prompt for Claude Desktop
  on thalassa: build and launch the cadgui live multi-window app, use the
  on-screen trace console to tie each visible result to the action that caused
  it, confirm drawing works, fix what is broken, report. Hand this file to
  Claude Desktop.
- **`build-and-run-mdi.sh`** -- one step: build the Qt6 shell and launch the live
  `--mdi` app (two document windows + the trace console).

## The trace console

The live `--mdi` app now opens a **"cadgui trace"** window that mirrors every
action, command, and message (clicks with their device+world coordinates, the
cooperative-driver events with the live awaiting-requests list, per-command
entity counts, and canvas publishes). It is the instrument these sessions read
to connect what is on screen to what the engine did. The same lines go to the
terminal, prefixed `[cadgui]`.
