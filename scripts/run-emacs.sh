#!/bin/sh
# Run the build's Emacs with a temporary directory and a coding system it can
# use, on MSYS2 / Cygwin as well as on POSIX hosts.
#
#   sh scripts/run-emacs.sh EMACS ARGS...
#
# On POSIX hosts this is just `exec EMACS ARGS...'. Under MSYS2 / Cygwin the
# resolved Emacs is either a POSIX one (/usr/bin/emacs) or a native Windows one
# (mingw64 / ucrt64 / an installer build), and they need opposite things
# (windows-native-emacs-release-environment.issue):
#
# - POSIX Emacs: MSYS2's Windows-form TMPDIR/TEMP/TMP (C:/...) are converted
#   to POSIX paths.
# - native Emacs: TMPDIR/TEMP/TMP are set, in Windows form, to a WRITABLE
#   directory (an ssh session defines none, and Emacs then falls back to the
#   drive root, where make-temp-file is denied); and the language environment
#   is set to UTF-8, since the Windows code page gives iso-latin-1-dos, which
#   cannot encode the spec pages and makes batch Emacs prompt for a coding
#   system on a closed stdin. The UTF-8 setting is an --eval right after
#   --batch; --script FILE is passed on as -l FILE, because --script is sorted
#   ahead of every other option and would leave that --eval in the script's
#   command-line-args-left. -l FILE runs in place, and FILE still sees exactly
#   the arguments that follow it.
#
# RUN_EMACS_FLAVOUR=native|posix overrides the detection (which asks the Emacs
# itself for its system-type).
set -eu

utf8_form='(progn (set-language-environment "UTF-8") (prefer-coding-system (quote utf-8-unix)) (setq-default buffer-file-coding-system (quote utf-8-unix)) (setq locale-coding-system (quote utf-8)))'

writable_dir() {
  [ -n "$1" ] && [ -d "$1" ] && [ -w "$1" ]
}

to_posix() {
  case "$1" in
    [A-Za-z]:/*|[A-Za-z]:\\*)
      if command -v cygpath >/dev/null 2>&1; then
        cygpath -u "$1"
      else
        printf '%s\n' /tmp
      fi
      ;;
    *) printf '%s\n' "$1" ;;
  esac
}

case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*) ;;
  *) exec "$@" ;;
esac

[ $# -ge 1 ] || { echo "usage: $0 EMACS ARGS..." >&2; exit 2; }

flavour=${RUN_EMACS_FLAVOUR-}
if [ -z "$flavour" ]; then
  case "$("$1" -Q --batch --eval '(princ system-type)' 2>/dev/null || true)" in
    *windows-nt*) flavour=native ;;
    *) flavour=posix ;;
  esac
fi

if [ "$flavour" != native ]; then
  for variable in TMPDIR TEMP TMP; do
    eval "value=\${$variable-}"
    case "$value" in
      [A-Za-z]:/*|[A-Za-z]:\\*)
        value=$(to_posix "$value")
        eval "$variable=\$value; export $variable"
        ;;
    esac
  done
  exec "$@"
fi

# --- native Windows Emacs ---------------------------------------------------
temp=""
for candidate in "${TMPDIR-}" "${TEMP-}" "${TMP-}" /tmp "${HOME-}/tmp"; do
  [ -n "$candidate" ] || continue
  posix=$(to_posix "$candidate")
  if writable_dir "$posix"; then temp=$posix; break; fi
done
if [ -z "$temp" ] && [ -n "${HOME-}" ] && mkdir -p "$HOME/tmp" 2>/dev/null \
   && writable_dir "$HOME/tmp"; then
  temp=$HOME/tmp
fi
[ -n "$temp" ] || { echo "$0: no writable temporary directory for Emacs" >&2; exit 1; }
if command -v cygpath >/dev/null 2>&1; then
  temp=$(cygpath -m "$temp")
fi
TMPDIR=$temp TEMP=$temp TMP=$temp
export TMPDIR TEMP TMP

emacs=$1
shift
# Rebuild the arguments: --batch first (added when absent, since --script
# implied it), then the UTF-8 --eval, then the caller's arguments with
# --script FILE as -l FILE. Appending to "$@" while consuming it rotates the
# list once, in order.
count=$#
if [ "${1-}" = --batch ] || [ "${1-}" = -batch ]; then
  shift
  count=$((count - 1))
fi
set -- "$@" --batch --eval "$utf8_form"
while [ "$count" -gt 0 ]; do
  argument=$1
  shift
  count=$((count - 1))
  case "$argument" in
    --batch|-batch) ;;
    --script|-script) set -- "$@" -l ;;
    *) set -- "$@" "$argument" ;;
  esac
done

exec "$emacs" "$@"
