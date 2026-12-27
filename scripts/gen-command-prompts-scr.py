#!/usr/bin/env python3
"""gen-command-prompts-scr.py -- write one AutoCAD script per command that
captures each command-line prompt (windows-runner-sunset-probe-campaign B12).

Headless accoreconsole leaves no prompt behind a loaded-Lisp (command ...),
but a SCRIPT pauses at every prompt: each script line is fed to the current
prompt.  So after every token we put a transparent Lisp line (cp TOKEN) that
appends (COMMAND TOKEN LASTPROMPT CMDACTIVE CMDNAMES) to the result file.
LASTPROMPT then holds "<prompt> (cp ...)" -- the echo of the capture line --
which cp strips.  Every record is appended at once, so a command that wedges
loses only its own tail; each script runs in its own accoreconsole.

usage: gen-command-prompts-scr.py OUTDIR [NAME,...]
  writes OUTDIR/NN-NAME.scr (only the listed command names, if given); each
  expects okw-result-file to be set first.  On a localised seat every
  command name and option keyword must be the global, underscored form
  (_-LAYER, not -LAYER: that is the English local name, unknown in French).

Token syntax in TABLE: a plain string is one script line followed by a
capture; a token starting with "!" is fed without a capture after it (text
entry prompts would take the capture line as text); "" is an empty line
(Enter).  PRE lines run before the command, without capture.
"""
import os
import sys

PREAMBLE = r'''(defun cp (tok / p i f) (setq p (getvar "LASTPROMPT")) (if (setq i (vl-string-search " (cp " p)) (setq p (substr p 1 i))) (setq f (open okw-result-file "a")) (prin1 (list okw-cmd tok p (getvar "CMDACTIVE") (getvar "CMDNAMES")) f) (write-line "" f) (close f) (princ))
(entmake '((0 . "LINE") (10 0.0 0.0 0.0) (11 20.0 20.0 0.0)))
'''

LWPOLY = '(entmake \'((0 . "LWPOLYLINE") (100 . "AcDbEntity") (100 . "AcDbPolyline") (90 . 3) (70 . 0) (10 0.0 0.0) (10 10.0 0.0) (10 10.0 10.0)))'
SPLINE_PRE = ["_SPLINE", "0,0", "5,5", "10,0", "", "", ""]

# (NAME, TOKENS, PRE)
TABLE = [
    ("_LINE", ["0,0", "10,0", ""], []),
    ("_CIRCLE", ["5,5", "2"], []),
    ("_CIRCLE", ["_3P", "0,0", "1,0", "0,1"], []),
    ("_CIRCLE", ["_2P", "0,0", "2,0"], []),
    ("_ARC", ["0,0", "5,5", "10,0"], []),
    ("_ARC", ["_C", "0,0", "5,0", "0,5"], []),
    ("_ELLIPSE", ["0,0", "10,0", "3"], []),
    ("_ELLIPSE", ["_C", "0,0", "10,0", "3"], []),
    ("_POINT", ["1,1"], []),
    ("_DONUT", ["1", "2", "0,0", ""], []),
    ("_POLYGON", ["6", "0,0", "_I", "5"], []),
    ("_RECTANG", ["0,0", "5,5"], []),
    ("_PLINE", ["0,0", "10,0", "_A", "10,10", "_L", "0,10", ""], []),
    ("_SOLID", ["0,0", "1,0", "0,1", "1,1", ""], []),
    ("_TRACE", ["1", "0,0", "5,0", ""], []),
    ("_-TRACE", ["1", "0,0", "5,0", ""], []),
    ("_RAY", ["0,0", "1,1", ""], []),
    ("_XLINE", ["0,0", "1,1", ""], []),
    ("_SPLINE", ["0,0", "5,5", "10,0", ""], []),
    ("_MLINE", ["0,0", "5,0", ""], []),
    ("_TEXT", ["0,0", "2.5", "0", "!probe", ""], []),
    ("_TEXT", ["_J", "_MC", "0,0", "2.5", "0", "!probe", ""], []),
    ("_MTEXT", ["0,0", "10,10", "!probe", ""], []),
    ("_WIPEOUT", ["0,0", "1,0", "1,1", ""], []),
    ("_MOVE", ["_L", "", "0,0", "1,1"], []),
    ("_COPY", ["_L", "", "0,0", "1,1", ""], []),
    ("_ROTATE", ["_L", "", "0,0", "45"], []),
    ("_SCALE", ["_L", "", "0,0", "2"], []),
    ("_MIRROR", ["_L", "", "0,0", "0,1", "_N"], []),
    ("_STRETCH", ["_C", "-1,-1", "30,30", "", "0,0", "1,1"], []),
    ("_CHPROP", ["_L", "", "_C", "1", ""], []),
    ("_CHANGE", ["_L", "", "_P", "_C", "2", ""], []),
    ("_MATCHPROP", [""], []),
    ("_EXPLODE", ["_L", ""], [LWPOLY]),
    ("_XPLODE", [""], []),
    ("_ARRAYRECT", ["_L", "", ""], []),
    ("_ARRAYPOLAR", ["_L", "", "0,0", ""], []),
    ("_ARRAYPATH", [""], []),
    ("_-ARRAY", ["_L", "", "_R", "2", "2", "5", "5"], []),
    ("_ARRAY", ["_L", "", "_R", ""], []),
    ("_OFFSET", ["1", ""], []),
    ("_FILLET", ["_R", "0.5", ""], []),
    ("_CHAMFER", ["_D", "1", "1", ""], []),
    ("_TRIM", [""], []),
    ("_EXTEND", [""], []),
    ("_LENGTHEN", ["_DE", "1", ""], []),
    ("_JOIN", [""], []),
    ("_BREAK", ["(entlast)", "_F", "0,0", "1,1"], []),
    ("_PEDIT", ["_L", "_W", "0.1", ""], [LWPOLY]),
    ("_SPLINEDIT", ["_L", ""], SPLINE_PRE),
    ("_DIVIDE", ["(entlast)", "3"], []),
    ("_MEASURE", ["(entlast)", "2"], []),
    ("_CONVERTPOLY", ["_H", "(entlast)", ""], [LWPOLY]),
    ("_ALIGN", ["_L", "", "0,0", "1,0", ""], []),
    ("_SETBYLAYER", [""], []),
    ("_UNDO", ["_M"], []),
    ("_SHAPE", [""], []),
    ("_ADDSELECTED", [""], []),
    ("_-VPORTS", ["_SI"], []),
    ("_-LAYER", ["_M", "probelay", ""], []),
    ("_LAYER", [""], []),
    ("_-LINETYPE", ["_S", "BYLAYER", ""], []),
    ("_LINETYPE", [""], []),
    ("_-BLOCK", ["probeblk", "0,0", "_L", ""], []),
    ("_-INSERT", ["probeblk", "0,0", "1", "1", "0"], ["_-BLOCK", "probeblk", "0,0", "_L", ""]),
    ("_INSERT", ["probeblk", "0,0", "1", "1", "0"], ["_-BLOCK", "probeblk", "0,0", "_L", ""]),
]


def lisp_string(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def script(name, tokens, pre):
    lines = [PREAMBLE.rstrip("\n")]
    lines += pre
    lines.append("(setq okw-cmd %s)" % lisp_string(name))
    lines.append(name)
    lines.append("(cp %s)" % lisp_string(name))
    for tok in tokens:
        if tok.startswith("!"):
            lines.append(tok[1:])
            continue
        lines.append(tok)
        lines.append("(cp %s)" % lisp_string(tok if tok else "<Enter>"))
    lines.append('(cp "<end>")')
    return "\n".join(lines) + "\n"


def main():
    out = sys.argv[1]
    only = set(sys.argv[2].split(",")) if len(sys.argv) > 2 else None
    os.makedirs(out, exist_ok=True)
    for n, (name, tokens, pre) in enumerate(TABLE):
        if only is not None and name not in only:
            continue
        base = "%02d-%s.scr" % (n, name.strip("_").replace("-", "dash-").lower())
        with open(os.path.join(out, base), "w", newline="\r\n") as f:
            f.write(script(name, tokens, pre))
    print("scripts in %s: %d" % (out, len(os.listdir(out))))


if __name__ == "__main__":
    main()
