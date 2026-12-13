#!/bin/sh
set -eu

repo_root=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
work=${TMPDIR:-/tmp}/run-emacs-msys2-test-$$
mkdir -p "$work"
trap 'rm -rf "$work"' EXIT HUP INT TERM

cat >"$work/uname" <<'EOF'
#!/bin/sh
printf '%s\n' MSYS_NT-10.0
EOF
cat >"$work/cygpath" <<'EOF'
#!/bin/sh
case "$2" in
  C:/msys64/tmp) printf '%s\n' /tmp ;;
  *) exit 1 ;;
esac
EOF
cat >"$work/emacs" <<'EOF'
#!/bin/sh
printf '%s|%s|%s\n' "$TMPDIR" "$TEMP" "$TMP"
EOF
chmod +x "$work/uname" "$work/cygpath" "$work/emacs"

actual=$(
  PATH="$work:$PATH" TMPDIR=C:/msys64/tmp TEMP=C:/msys64/tmp TMP=C:/msys64/tmp \
    sh "$repo_root/scripts/run-emacs.sh" "$work/emacs"
)
[ "$actual" = '/tmp|/tmp|/tmp' ] || {
  printf 'expected /tmp|/tmp|/tmp, got %s\n' "$actual" >&2
  exit 1
}

# --- native Windows Emacs (windows-native-emacs-release-environment) -------
# A fake native Emacs: answers the system-type probe with windows-nt, else
# prints its temp variables and then its arguments, one per line. The fake
# cygpath maps the Windows form W:/work/tmp <-> $work/tmp.
native=$work/native
mkdir -p "$native" "$work/tmp"
cat >"$native/emacs" <<'EOF'
#!/bin/sh
if [ "$1" = -Q ] && [ "$2" = --batch ]; then printf windows-nt; exit 0; fi
printf 'temp %s|%s|%s\n' "$TMPDIR" "$TEMP" "$TMP"
for a in "$@"; do printf 'arg %s\n' "$a"; done
EOF
cat >"$native/cygpath" <<EOF
#!/bin/sh
case "\$1" in
  -u) case "\$2" in W:/work/tmp) printf '%s\n' "$work/tmp" ;; *) exit 1 ;; esac ;;
  -m) case "\$2" in "$work/tmp") printf '%s\n' W:/work/tmp ;; *) printf '%s\n' "\$2" ;; esac ;;
esac
EOF
cat >"$native/uname" <<'EOF'
#!/bin/sh
printf '%s\n' MINGW64_NT-10.0
EOF
chmod +x "$native/emacs" "$native/cygpath" "$native/uname"

# A Windows-form temp variable naming a writable directory is kept, in Windows
# form, for all three; --script FILE becomes -l FILE after the UTF-8 --eval,
# and the script's own arguments follow it unchanged.
actual=$(
  PATH="$native:$PATH" TMPDIR=W:/work/tmp TEMP= TMP= \
    sh "$repo_root/scripts/run-emacs.sh" "$native/emacs" --batch --script s.el "a b" --eval
)
expected_head='temp W:/work/tmp|W:/work/tmp|W:/work/tmp
arg --batch
arg --eval'
case "$actual" in
  "$expected_head"*) ;;
  *) printf 'native: unexpected head:\n%s\n' "$actual" >&2; exit 1 ;;
esac
expected_tail='arg -l
arg s.el
arg a b
arg --eval'
[ "$(printf '%s\n' "$actual" | tail -n 4)" = "$expected_tail" ] || {
  printf 'native: unexpected tail:\n%s\n' "$actual" >&2; exit 1; }
printf '%s\n' "$actual" | grep -q '^arg (progn (set-language-environment "UTF-8")' || {
  printf 'native: no UTF-8 form:\n%s\n' "$actual" >&2; exit 1; }
[ "$(printf '%s\n' "$actual" | grep -c '^arg --batch$')" = 1 ] || {
  printf 'native: --batch not exactly once:\n%s\n' "$actual" >&2; exit 1; }

# No temp variable at all (an ssh session): a writable directory is chosen,
# never an empty value or a drive root.
actual=$(
  env -u TMPDIR -u TEMP -u TMP PATH="$native:$PATH" HOME="$work" \
    sh "$repo_root/scripts/run-emacs.sh" "$native/emacs" --batch --visit x.org | head -n 1
)
case "$actual" in
  'temp |'*|'temp C:/|'*|'temp /|'*) printf 'native: bad temp: %s\n' "$actual" >&2; exit 1 ;;
  'temp '*) ;;
  *) printf 'native: no temp line: %s\n' "$actual" >&2; exit 1 ;;
esac

printf '%s\n' 'run-emacs MSYS2 temporary-directory test passed'
