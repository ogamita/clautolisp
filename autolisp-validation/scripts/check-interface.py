"""Check the ALV command surface in the executable and all three documents."""
from pathlib import Path
import re
import subprocess
import sys

root = Path(__file__).resolve().parents[1]
binary = Path(sys.argv[1]).resolve()


def options(text):
    return set(re.findall(r"(?<![\w-])--[a-z][a-z-]+", text))


cli = (root / "source/cli.lisp").read_text(encoding="utf-8")
parsed = set(re.findall(r'"(--[a-z-]+)"', cli))
help_text = subprocess.check_output([binary, "--help"], text=True)
version = subprocess.check_output([binary, "--version"], text=True).strip()
stamp = (root / "tools/alv/source/version.lisp").read_text(encoding="utf-8")
if version != "alva " + re.search(r'\*version\* "([0-9.]+)"', stamp)[1]:
    raise SystemExit("Executable version does not match source")
tracks = {"--help": help_text}
for name in ("alv-user-manual.org", "alv-specifications.org", "alva.1.man"):
    text = (root / "documentation" / name).read_text(encoding="utf-8")
    tracks[name] = text.replace(r"\-", "-").split("* Scope and terminology")[0]
for name, text in tracks.items():
    missing = parsed - options(text)
    if missing:
        raise SystemExit(f"{name} missing {sorted(missing)}")
    if name == "--help" and options(text) != parsed:
        raise SystemExit(f"Undispatched options in usage: {sorted(options(text) - parsed)}")
    for word in ("correctness", "syntax-preview", "calls-preview", "unix", "json",
                 "sexp", "junit", "sarif"):
        if word not in text.lower():
            raise SystemExit(f"{name} missing {word}")
print(f"{version}: {len(parsed)} options checked across four tracks")
