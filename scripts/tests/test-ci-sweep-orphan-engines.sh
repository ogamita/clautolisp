#!/bin/sh
# scripts/ci-sweep-orphan-engines.sh ends an orphaned engine of the runner's
# builds directory, and nothing else: not an engine whose parent lives, not an
# orphan from another directory, not another program of the builds directory.
# The "engines" are copies of sleep(1).

set -u
command -v ps > /dev/null 2>&1 || { echo "skip: no ps(1) here"; exit 0; }
here=$(cd "$(dirname "$0")" && pwd)
sweep=$here/../ci-sweep-orphan-engines.sh
tmp=$(mktemp -d)
pids=
trap 'for p in $pids; do kill -KILL "$p" 2>/dev/null; done; rm -rf "$tmp"' EXIT
status=0

bin=clautolisp/tools/clautolisp/bin
for d in "builds/r/0/g/$bin" "elsewhere/$bin"; do mkdir -p "$tmp/$d"; done
engine=$tmp/builds/r/0/g/$bin/clautolisp-sbcl
stranger=$tmp/elsewhere/$bin/clautolisp-sbcl
other=$tmp/builds/r/0/g/$bin/another-tool
sleeper=$(command -v sleep)
for f in "$engine" "$stranger" "$other"; do cp "$sleeper" "$f"; chmod +x "$f"; done

# orphan PROGRAM: run it from a shell that exits at once; print its pid.
orphan() { sh -c '"$1" 60 > /dev/null 2>&1 & echo $!' sh "$1"; }

orphan_pid=$(orphan "$engine");     pids="$pids $orphan_pid"
stranger_pid=$(orphan "$stranger"); pids="$pids $stranger_pid"
other_pid=$(orphan "$other");       pids="$pids $other_pid"
"$engine" 60 & owned_pid=$!;        pids="$pids $owned_pid"
sleep 1

for p in $orphan_pid $stranger_pid $other_pid $owned_pid; do
    # A sleep that is part of a multicall program does not run under another name.
    kill -0 "$p" 2>/dev/null || { echo "skip: a copy of $sleeper does not run here"; exit 0; }
done
if [ "$(ps -o ppid= -p "$orphan_pid" | tr -d ' ')" != 1 ]; then
    echo "skip: orphans are not given to process 1 here"; exit 0
fi

env -u CI_BUILDS_DIR "$sweep" > "$tmp/none" || { echo "FAIL status without a directory"; status=1; }
kill -0 "$orphan_pid" 2>/dev/null || { echo "FAIL swept without a builds directory"; status=1; }

"$sweep" "$tmp/builds" || { echo "FAIL status"; status=1; }

if kill -0 "$orphan_pid" 2>/dev/null; then echo "FAIL the orphan is still there"; status=1
else echo "ok   the orphan is ended"; fi
for case in "stranger $stranger_pid" "other-program $other_pid" "owned $owned_pid"; do
    set -- $case
    if kill -0 "$2" 2>/dev/null; then echo "ok   $1 is left alone"
    else echo "FAIL $1 was ended"; status=1; fi
done
exit "$status"
