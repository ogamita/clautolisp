#!/usr/bin/env python3
"""Generate the user manual's annex of OpenDCL functions.

The names come from autolisp-opendcl/documentation/opendcl-functions.sexp, which the test
THE-FUNCTIONS-OF-OPENDCL-AS-LISTED compares with the functions that are defined, and the
other names of a function from the two tables of autolisp-opendcl/source/runtime.lisp.

    generate-opendcl-annex.py [OUTPUT]
    generate-opendcl-annex.py --check [OUTPUT]
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
NAMES = ROOT / "autolisp-opendcl/documentation/opendcl-functions.sexp"
RUNTIME = ROOT / "autolisp-opendcl/source/runtime.lisp"
ANNEX = ROOT / "documentation/clautolisp-opendcl-functions.org"

INTRODUCTION = """\
# -*- mode:org; coding:utf-8 -*-
#+TITLE: Annex: functions and properties of OpenDCL
#+OPTIONS: toc:2

/Generated from =clautolisp/autolisp-opendcl/documentation/opendcl-functions.sexp=. Do not
edit this file: edit that one, and run =make -C clautolisp opendcl-annex=./

The names that OpenDCL 10.1.2.3 defines or documents, and what clautolisp does with them.
What the functions do, and where clautolisp differs, is in the section /OpenDCL projects/
of the user manual; their arguments are in the reference of OpenDCL. *Nothing here was
compared with OpenDCL running in a CAD.*

The functions exist once the command ~OPENDCL~ has run. Each has two spellings, as
~dcl-Form-Show~ and ~dcl_Form_Show~; only the first one is given here. As for all symbols,
upper and lower case are the same.
"""


def entries(text):
    """The lists of the file: (first keywords, names)."""
    text = re.sub(r";.*", "", text)
    for entry in re.findall(r"\(([^()]*)\)", text):
        yield " ".join(re.findall(r":[a-z-]+", entry)), re.findall(r'"([^"]*)"', entry)


def table(text, name):
    """The body of the DEFPARAMETER of this NAME."""
    start = text.index(f"(defparameter *{name}*")
    return text[start:text.index("\n\n", start)]


def item(name, others):
    others = sorted(others.get(name.lower(), []), key=str.lower)
    also = f", also {', '.join(f'~dcl-{other}~' for other in others)}" if others else ""
    return f"- ~dcl-{name}~{also}\n"


def render():
    lists = dict(entries(NAMES.read_text(encoding="utf-8")))
    runtime = RUNTIME.read_text(encoding="utf-8")
    aliases = re.findall(r'\("([^"]+)" \. "([^"]+)"\)', table(runtime, "opendcl-function-aliases"))
    old = {alias.lower() for alias, _ in aliases}
    others = {}
    for alias, name in aliases:
        # the spelling of the list of names, where there are both
        others.setdefault(name.lower(), []).append(alias)

    out = [INTRODUCTION]

    def functions(names):
        return [name for name in names if name.lower() not in old]

    classes = {}
    for name in functions(lists[":implemented"]):
        classes.setdefault(name.split("-")[0] if "-" in name else "", []).append(name)
    out.append("\n* Functions that are there\n")
    for kind in sorted(classes, key=lambda kind: (kind != "", kind.lower())):
        out.append(f"\n** {kind or 'General functions'}\n\n")
        out += [item(name, others) for name in classes[kind]]

    out.append("\n* Functions that always return ~nil~\n\nWhat they are about is not in "
               "clautolisp: options tabs, a window for the\ndrawing or the command line, "
               "the registration of ActiveX controls, the search for a new\nversion.\n\n")
    out += [item(name, others) for name in functions(lists[":returns-nil"])]

    out.append("\n* Functions that are not there\n\nThose of ActiveX controls and OLE "
               "pictures, which exist only on Windows:\n\n")
    out += [f"- ~dcl-{name}~\n" for name in lists[":not-defined :activex"]]
    out.append("\nThe functions of DCL under another name, which OpenDCL does not document. "
               "Use those of\nDCL, as ~start_dialog~:\n\n")
    out += [f"- ~dcl_{name}~\n" for name in lists[":not-defined :dcl"]]

    out.append("\n* Properties\n\nEach has a function that gives it and one that sets it: "
               "~dcl-Control-GetCaption~ and\n~dcl-Control-SetCaption~ for ~Caption~. "
               "~dcl-Control-GetProperty~ and\n~dcl-Control-SetProperty~ take the name as a "
               "string. Which controls have a property is in\nthe reference of OpenDCL; "
               "~dcl-Control-GetProperties~ gives those of a control.\n\n")
    former = {}
    for alias, name in re.findall(r'\("Control" "([^"]+)" \. "([^"]+)"\)',
                                  table(runtime, "property-function-aliases")):
        former.setdefault(name, []).append(alias)
    for name in lists[":properties"]:
        also = "".join(f", also ~{other}~" for other in former.get(name, []))
        out.append(f"- ~{name}~{also}\n")
    return "".join(out)


def main(arguments):
    check = arguments[:1] == ["--check"]
    path = Path((arguments[1:] if check else arguments)[0]) if len(arguments) > check else ANNEX
    text = render()
    if not check:
        path.write_text(text, encoding="utf-8", newline="\n")
        print(f"Wrote {path}")
    elif not path.exists() or path.read_text(encoding="utf-8") != text:
        sys.exit(f"ERROR: {path} is stale.\n       Run: make -C clautolisp opendcl-annex")
    else:
        print("the annex of OpenDCL functions is up to date")


if __name__ == "__main__":
    main(sys.argv[1:])
