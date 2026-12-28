#!/bin/sh
# Assert that the BUILT executable, run with --exit-with-parent PID, ends when
# the process PID, its parent, is gone -- even killed with SIGKILL, when the
# parent cleans nothing up, and even while an evaluation never returns.
#
# alfe's hosted tests launch such engines; a cancelled CI job killed the test
# process and left them polling for days (hosted-engine-orphans-after-killed-parent).
#
# Cases, run side by side:
#   killed   the parent is killed: the program ends within 10 s;
#   without  the same without the option: the program goes on (the control:
#            it shows that the case above tests something);
#   alive    the parent lives: the program goes on;
#   other    PID is not the parent: the program ends at once;
#   done     the parent lives and the actions end: the usual output and status 0;
#   usage    a PID that is not a number is a usage error (64).
#
# Usage: shipped-parent-exit-test.sh EXECUTABLE

set -u

if [ $# -ne 1 ] || [ ! -x "$1" ]; then
    echo "shipped-parent-exit-test: no executable at ${1:-<none>}" >&2
    echo "usage: $0 EXECUTABLE" >&2
    exit 2
fi
exe=$1

case $(uname -s) in
    MINGW*|MSYS*|CYGWIN*)
        echo "skip: --exit-with-parent has no effect on MS-Windows"; exit 0 ;;
esac

tmp=$(mktemp -d)
cleanup() {
    for f in "$tmp"/*.pid; do
        [ -s "$f" ] || continue
        kill -KILL "$(cat "$f")" 2>/dev/null
        wait "$(cat "$f")" 2>/dev/null
    done
    rm -rf "$tmp"
}
trap cleanup EXIT
loop='(progn (princ "start") (terpri) (setq i 0) (while t (setq i (1+ i))))'
status=0

ok()   { echo "ok   $*"; }
fail() { echo "FAIL $*" >&2; status=1; }

# start NAME OPTION...: a parent shell that runs the endless loop with the
# OPTIONs (@PPID@ stands for the shell's own pid) and then only waits. The
# pids go to NAME.parent.pid and NAME.engine.pid.
start() {
    name=$1; shift
    sh -c '
        dir=$1 name=$2 exe=$3 loop=$4; shift 4
        n=$#
        while [ "$n" -gt 0 ]; do
            a=$1; shift
            [ "$a" = "@PPID@" ] && a=$$
            set -- "$@" "$a"
            n=$((n - 1))
        done
        "$exe" --no-init "$@" -x "$loop" < /dev/null > "$dir/$name.out" 2>&1 &
        echo $! > "$dir/$name.engine.pid"
        exec sleep 120            # the same process: still the parent
    ' sh "$tmp" "$name" "$exe" "$loop" "$@" > /dev/null 2>&1 &
    echo $! > "$tmp/$name.parent.pid"
}

# Runs, and is not a zombie: the parent, by then sleep(1), reaps nothing.
# Without ps(1) (a minimal image), /proc tells a zombie, and there is no other.
engine_alive() {
    engine=$(cat "$tmp/$1.engine.pid")
    kill -0 "$engine" 2>/dev/null || return 1
    if command -v ps > /dev/null 2>&1; then
        case $(ps -o stat= -p "$engine" 2>/dev/null) in Z*) return 1 ;; esac
    elif grep -q '^State:[[:space:]]*Z' "/proc/$engine/status" 2>/dev/null; then
        return 1
    fi
    return 0
}

# Wait up to $2 seconds for the engine NAME to print "start" (it evaluates).
await_start() {
    n=0
    while [ "$n" -lt "$2" ]; do
        grep -q start "$tmp/$1.out" 2>/dev/null && return 0
        [ "$n" -gt 2 ] && ! engine_alive "$1" && break
        sleep 1; n=$((n + 1))
    done
    fail "$1: the program never started: $(cat "$tmp/$1.out" 2>/dev/null)"
    return 1
}

start killed  --exit-with-parent @PPID@
start without
start alive   --exit-with-parent @PPID@
start other   --exit-with-parent 999999

await_start killed 60
await_start without 60
await_start alive 60

for name in killed without; do
    parent=$(cat "$tmp/$name.parent.pid")
    kill -KILL "$parent" 2>/dev/null
    wait "$parent" 2>/dev/null      # reaped here: no "Killed" from the shell
done
n=0
while engine_alive killed && [ "$n" -lt 10 ]; do sleep 1; n=$((n + 1)); done

if engine_alive killed; then fail "killed: still running 10 s after its parent"
else ok "killed: ended with its parent"; fi
if engine_alive without; then ok "without: goes on without the option"
else fail "without: ended although the option was not given"; fi
if engine_alive alive; then ok "alive: goes on while its parent lives"
else fail "alive: ended although its parent lives: $(cat "$tmp/alive.out")"; fi
if engine_alive other; then fail "other: runs under a parent that is not PID"
else ok "other: ended, its parent is not PID"; fi

# Not in $(...): its subshell would be the parent.
"$exe" --no-init --exit-with-parent $$ -x '(princ "fini")' < /dev/null > "$tmp/out" 2>"$tmp/err"
rc=$?
out=$(cat "$tmp/out")
if [ "$rc" -eq 0 ] && [ "$out" = "fini" ]; then ok "done: usual output and status"
else fail "done: status $rc, output '$out', errors '$(cat "$tmp/err")'"; fi

"$exe" --no-init --exit-with-parent abc -x '(princ)' < /dev/null > "$tmp/out" 2>&1
rc=$?
if [ "$rc" -eq 64 ]; then ok "usage: status 64"
else fail "usage: status $rc, output $(cat "$tmp/out")"; fi

exit "$status"
