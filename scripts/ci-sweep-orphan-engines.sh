#!/bin/sh
# End the clautolisp engines that an earlier CI job of this runner left behind
# (hosted-engine-orphans-after-killed-parent.issue).
#
# alfe's hosted tests launch clautolisp engines, each in a process group of its
# own, so the runner's kill of a cancelled job does not reach them. They end by
# themselves now (clautolisp --exit-with-parent); this sweep is the safety net
# for the ones that do not: branches older than that option.
#
# A process is ended only when ALL of these hold:
#   - it belongs to this user;
#   - its parent is process 1: whoever launched it is gone. The engines of a
#     job that is still running have a living parent, so they are left alone;
#   - its executable is .../clautolisp/tools/clautolisp/bin/clautolisp-* under
#     the runner's builds directory ($CI_BUILDS_DIR, or the argument).
#
# Usage: ci-sweep-orphan-engines.sh [BUILDS-DIRECTORY]
# It never fails a job: the exit status is always 0.

set -u

builds=${1:-${CI_BUILDS_DIR:-}}
if [ -z "$builds" ]; then
    echo "sweep-orphan-engines: no builds directory (CI_BUILDS_DIR), nothing done"
    exit 0
fi
builds=${builds%/}
echo "sweep-orphan-engines: looking for orphans of $builds"

ps -ww -U "$(id -u)" -o pid=,ppid=,command= 2>/dev/null |
while read -r pid ppid program arguments; do
    [ "$ppid" = 1 ] || continue
    case $program in
        "$builds"/*/clautolisp/tools/clautolisp/bin/clautolisp-*) ;;
        *) continue ;;
    esac
    echo "sweep-orphan-engines: ending $pid: $program $arguments"
    # An engine in its idle loop ends on TERM; KILL is for one that does not.
    kill -TERM "$pid" 2>/dev/null
    n=0
    while kill -0 "$pid" 2>/dev/null && [ "$n" -lt 5 ]; do sleep 1; n=$((n + 1)); done
    kill -KILL "$pid" 2>/dev/null
done
echo "sweep-orphan-engines: done"
exit 0
