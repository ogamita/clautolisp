#!/bin/bash
# run-windows.sh -- launch the cadgui shell on Windows (MSYS2 UCRT MinGW).
#
# The native-Windows UCRT ECL, run from a bare MSYS2 shell, has no usable notion
# of the XDG base directories (they come through empty), so ASDF and Quicklisp
# build *relative* pathnames and die with
#     Invalid pathname #P"config/": Expected an absolute pathname
# Worse, Quicklisp's own setup.lisp computes NIL pathname components on this ECL
# (:DIRECTORY (NIL "systems/")). So this wrapper does two things the Linux run.sh
# never needs:
#   1. pins XDG_CACHE_HOME / XDG_CONFIG_HOME / XDG_DATA_HOME to absolute,
#      Windows-native (C:/...) directories under $HOME;
#   2. bypasses Quicklisp's setup.lisp entirely -- it points CL_SOURCE_REGISTRY
#      straight at the Quicklisp *software tree*, so the bundled ASDF 3.1.8.8
#      resolves babel / cffi / trivial-gray-streams itself (no setup.lisp load).
# It also puts the UCRT MinGW and ECL bin dirs on PATH (Qt6 + ecl.dll) and gives
# ECL a writable TMP (ssh sessions inherit TEMP=C:\WINDOWS, which is read-only).
#
# Like run.sh, it clears the ecl-* fasl cache each run: this ECL cannot reuse a
# warm cache (asdf:load-system overflows the C stack in the planner), so every
# cold cl_boot + load-system pays the full compile.
#
# Overridable env: ECL_PREFIX, MINGW_PREFIX, QL_HOME, TMPDIR, QT_QPA_PLATFORM.
#
# Usage:
#   ./run-windows.sh                      # --demo -> cadgui-scene.png (offscreen)
#   ./run-windows.sh --demo out.png       # offscreen PNG render
#   ./run-windows.sh --render out.png     # offscreen PNG render
#   ./run-windows.sh --mdi                # live multi-window app on the desktop
set -u

here="$(cd "$(dirname "$0")" && pwd)"
root_posix="$(cd "$here/../.." && pwd)"          # .../clautolisp (holds clautolisp.asd)

command -v cygpath >/dev/null 2>&1 || {
    echo "run-windows.sh: cygpath not found -- run this under MSYS2 bash." >&2
    exit 2
}
win() { cygpath -m "$1"; }                        # POSIX path -> C:/... (native, fwd slashes)

# --- toolchain on PATH: UCRT MinGW (Qt6 + libstdc++ DLLs) and the ECL prefix --
ECL_PREFIX="${ECL_PREFIX:-/opt/local}"            # UCRT ECL (ecl.dll); override if elsewhere
MINGW_PREFIX="${MINGW_PREFIX:-/ucrt64}"           # Qt6Core/Qt6Widgets + libstdc++-6.dll
export PATH="$MINGW_PREFIX/bin:$ECL_PREFIX/bin:$PATH"

# --- XDG base dirs: absolute, Windows-native, created if missing ---------------
xdg_cache_posix="$HOME/.cache"
xdg_config_posix="$HOME/.config"
xdg_data_posix="$HOME/.local/share"
mkdir -p "$xdg_cache_posix" "$xdg_config_posix" "$xdg_data_posix"
export XDG_CACHE_HOME="$(win "$xdg_cache_posix")"
export XDG_CONFIG_HOME="$(win "$xdg_config_posix")"
export XDG_DATA_HOME="$(win "$xdg_data_posix")"

# --- dependency resolution without Quicklisp's setup.lisp ----------------------
QL_HOME="${QL_HOME:-$HOME/quicklisp}"
ql_tree_posix="$QL_HOME/dists/quicklisp/software"
if [ ! -d "$ql_tree_posix" ]; then
    echo "run-windows.sh: Quicklisp software tree not found at" >&2
    echo "  $ql_tree_posix" >&2
    echo "  Install Quicklisp, or set QL_HOME=/path/to/quicklisp." >&2
    exit 2
fi
ql_tree_win="$(win "$ql_tree_posix")"
export CL_SOURCE_REGISTRY="(:source-registry (:tree \"$ql_tree_win/\") :ignore-inherited-configuration)"

# --- a writable temp (ssh inherits TEMP=C:\WINDOWS, read-only) -----------------
tmp_posix="${TMPDIR:-/tmp}"
mkdir -p "$tmp_posix"
export TMP="$(win "$tmp_posix")"
export TEMP="$TMP"

# --- the engine root (Windows-native path for ECL) -----------------------------
export CADGUI_CLAUTOLISP_DIR="$(win "$root_posix")"

# --- cold load: clear the fasl cache each run (see header) ---------------------
rm -rf "$xdg_cache_posix/common-lisp/ecl-"* 2>/dev/null || true

exe="$here/cadgui-shell.exe"
[ -x "$exe" ] || exe="$here/cadgui-shell"

mode="${1:---demo}"
if [ "$mode" = "--mdi" ]; then
    exec "$exe" --mdi                             # live windows: native Qt platform
else
    export QT_QPA_PLATFORM="${QT_QPA_PLATFORM:-offscreen}"   # headless-safe PNG render
    exec "$exe" "$mode" "${2:-$(win "$here/cadgui-scene.png")}"
fi
