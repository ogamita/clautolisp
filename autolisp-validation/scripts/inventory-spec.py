#!/usr/bin/env python3
"""Inventory every section of AutoLISP Spec as a resumable review queue.

Output JSON Lines on stdout; no semantic inference is performed. Stable
identity is heading path plus occurrence; SHA-256 tracks changed text.
Review status is maintained separately against identity and digest.
"""
import argparse
import collections
import hashlib
import json
from pathlib import Path
import re
import sys


def inventory(text):
    headings = list(re.finditer(r"(?m)^(\*+) ([^\n]+)$", text))
    stack, occurrences = [], collections.Counter()
    if not headings or headings[0].start() > 0:
        body = text[:headings[0].start()] if headings else text
        yield {"id": "preamble#1", "heading": "Preamble",
               "sha256": hashlib.sha256(body.encode("utf-8")).hexdigest(),
               "line": 1, "kind": "preamble"}
    # Keep top-level and entry sections independently reviewable; direct prose
    # belongs to its nearest heading. Nested subheadings are included in
    # the enclosing entry digest, not a second set of overlapping review items.
    selected = [m for m in headings if len(m.group(1)) <= 2]
    last_offset, line_number = 0, 1
    for i, match in enumerate(selected):
        line_number += text.count("\n", last_offset, match.start())
        last_offset = match.start()
        depth = len(match.group(1))
        title = match.group(2).strip()
        stack = stack[:depth - 1]
        stack.append(title)
        identity = " / ".join(stack)
        occurrences[identity] += 1
        end = selected[i+1].start() if i + 1 < len(selected) else len(text)
        block = text[match.start():end]
        kind = (title.split(":", 1)[0].lower().replace(" ", "-")
                if ":" in title else "section")
        yield {"id": identity + "#" + str(occurrences[identity]),
               "heading": title, "sha256": hashlib.sha256(block.encode("utf-8")).hexdigest(),
               "line": line_number, "kind": kind}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("spec", type=Path)
    parser.add_argument("--summary", action="store_true")
    args = parser.parse_args()
    text = args.spec.read_text(encoding="utf-8")
    records = list(inventory(text))
    if args.summary:
        print(json.dumps({"total": len(records), "kinds": dict(sorted(
            collections.Counter(x["kind"] for x in records).items()))}, indent=2))
    else:
        for record in records:
            print(json.dumps(record, ensure_ascii=False, sort_keys=True))
    return 0


if __name__ == "__main__":
    sys.exit(main())
