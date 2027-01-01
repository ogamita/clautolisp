#!/bin/bash
# Build the cadgui embedded-ECL Qt6 shell.
# Needs: a C++ compiler, Qt6 (pkg-config Qt6Widgets), libecl-dev (ecl-config).
#
# The compiler defaults to `c++` -- the PLATFORM C++ compiler: Apple clang
# (libc++) on macOS, g++ (libstdc++) on Linux. This matters: Homebrew's Qt6 on
# macOS is built with clang/libc++, so building with GNU g++ (Homebrew gcc,
# libstdc++) fails to link -- QString::toStdString() returns a std::string, and
# libstdc++'s std::__cxx11::basic_string is a different symbol from libc++'s
# std::__1::basic_string. Override with CXX=... if you need a specific compiler;
# just keep it ABI-consistent with your Qt6 (and your ECL).
#
# Two modes:
#   bash build.sh                 -- runtime ASDF load of clautolisp/cadgui
#                                    (cold ~96 s per run; see NOTES-ecl.md).
#   CADGUI_USE_LIB=1 bash build.sh -- link the monolithic static library
#                                    (build-cadgui-lib.sh first) and initialize
#                                    the engine from C: no runtime ASDF, instant
#                                    start. The FAST iteration path.
set -eu
CXX="${CXX:-c++}"
here="$(cd "$(dirname "$0")" && pwd)"
# The shell binary carries the platform's executable extension, so the self-test
# runner's default_shell (cadgui-shell.exe on Windows, cadgui-shell elsewhere)
# finds it without the caller naming the extension.
case "$(uname -s 2>/dev/null || echo unknown)" in
  MINGW*|MSYS*|CYGWIN*) shell_out="$here/cadgui-shell.exe" ;;
  *)                    shell_out="$here/cadgui-shell" ;;
esac
lib="$here/clautolisp--cadgui--all-systems.a"
extra_cflags=""
extra_objs=""
extra_libs=""
if [ "${CADGUI_USE_LIB:-0}" = "1" ]; then
  if [ ! -f "$lib" ] || [ ! -f "$here/cadgui-lib-init.h" ]; then
    echo "build.sh: CADGUI_USE_LIB=1 but the library/header is missing."
    echo "          run: bash build-cadgui-lib.sh"
    exit 2
  fi
  extra_cflags="-DCADGUI_USE_LIB"
  extra_objs="$lib"
  extra_libs="-lffi"          # cffi's foreign support, pulled in by the library
  echo "build.sh: linking frozen engine $(basename "$lib")"
fi
if [ "${CADGUI_TRACE:-0}" = "1" ]; then
  extra_cflags="$extra_cflags -DCADGUI_TRACE"
  echo "build.sh: tracing enabled (-DCADGUI_TRACE)"
fi
"$CXX" -std=c++17 -fPIC $extra_cflags "$here/cadgui-shell.cpp" $extra_objs -o "$shell_out" \
    $(pkg-config --cflags Qt6Widgets) \
    $(ecl-config --cflags) \
    $(pkg-config --libs Qt6Widgets) \
    $(ecl-config --libs) \
    $extra_libs
echo "built: $shell_out"
