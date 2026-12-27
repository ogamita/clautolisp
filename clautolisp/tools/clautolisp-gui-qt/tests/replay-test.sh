#!/bin/sh
# Replay the scripts opendcl-*.sexp through the built clautolisp-gui-qt and
# compare what it answers with opendcl-*.expected.
#
# Usage: replay-test.sh [--accept] [PROGRAM]
#   --accept writes the .expected files instead: read the difference first.
#
# The offscreen platform of Qt is used: no display is needed. Without a built
# program there is nothing to test, and that is not a failure.

set -u
here=$(cd "$(dirname "$0")" && pwd)
accept=
if [ "${1:-}" = --accept ]; then accept=yes; shift; fi
program=${1:-$here/../build/clautolisp-gui-qt}

if [ ! -x "$program" ]; then
    echo "[skip] clautolisp-gui-qt is not built: its scripts are not replayed"
    exit 0
fi

program=$(cd "$(dirname "$program")" && pwd)/$(basename "$program")
cd "$here" || exit 1            # the scripts name files from here

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
status=0
for script in "$here"/opendcl-*.sexp; do
    name=$(basename "$script" .sexp)
    expected=$here/$name.expected
    QT_QPA_PLATFORM=offscreen "$program" --replay "$script" \
        > "$tmp/raw" 2> "$tmp/err"
    code=$?
    # a page is known by its full name
    sed "s|$here/|HERE/|g" "$tmp/raw" > "$tmp/out"
    if [ $code -ne 0 ]; then
        echo "FAIL $name: exit status $code"
        cat "$tmp/err"
        status=1
    elif [ -n "$accept" ]; then
        cp "$tmp/out" "$expected"
        echo "wrote $expected"
    elif diff -u "$expected" "$tmp/out"; then
        echo "ok $name"
    else
        echo "FAIL $name: not the expected messages"
        status=1
    fi
done
exit $status
