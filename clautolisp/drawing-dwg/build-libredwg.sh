#!/bin/sh
# Build the vendored libredwg and the clautolisp CFFI shim (Phase 17e).
#
# Produces:
#   third-party/libredwg/build/libredwg.{dylib,so}   (the library)
#   drawing-dwg/source/clal_dwg.{dylib,so}            (the shim)
#
# The shim embeds an rpath to the libredwg build dir, so loading the
# shim from Lisp pulls in libredwg automatically. Requires a C compiler
# and cmake (generic build tooling); libredwg itself is the vendored
# submodule, not a package-manager dependency.
set -eu

here="$(cd "$(dirname "$0")" && pwd)"   # clautolisp/drawing-dwg
root="$(cd "$here/.." && pwd)"          # clautolisp
lr="$root/third-party/libredwg"
build="$lr/build"
runtime_manifest="$build/clautolisp-runtime-library"

# A compiler selected by an absolute CC (notably /mingw64/bin/gcc from a
# plain MSYS or Emacs shell) still launches cc1 and the linker as child
# processes.  Their MinGW runtime DLLs live beside the compiler and Windows
# resolves them through PATH.  Keep that directory visible throughout both
# the CMake build and the shim link.
host_uname="$(uname -s)"
if [ -z "${CC+x}" ]; then
  case "$host_uname" in
    MINGW*|MSYS*|CYGWIN*)
      if [ -x /mingw64/bin/gcc ]; then
        compiler=/mingw64/bin/gcc
      else
        echo "error: the native MSYS2 MINGW64 compiler is not installed" >&2
        echo "install it with: pacman -S --needed mingw-w64-x86_64-gcc" >&2
        exit 1
      fi ;;
    *) compiler=cc ;;
  esac
else
  compiler="$CC"
fi
compiler_path="$(command -v "$compiler" 2>/dev/null || true)"
if [ -z "$compiler_path" ]; then
  echo "error: C compiler '$compiler' was not found" >&2
  exit 1
fi

# NORMALISE TO THE POSIX FORM UNDER MSYS2, and do it HERE -- at the one
# point where a Windows-form path can enter -- rather than at each use.
#
# `command -v' returns what it was given. Called with a bare name it
# answers /mingw64/bin/gcc; called with CC=C:/msys64/ucrt64/bin/gcc, as
# the SCHMS+ CI does, it answers that Windows path verbatim, drive letter
# and all. Two separate things then go wrong, and only the second was
# reported (build-tool-paths-unquoted.issue):
#
#  1. the UCRT64/Clang rejection below is written as `/ucrt64/*', a POSIX
#     glob. It cannot match `C:/msys64/ucrt64/bin/gcc', so a Windows-form
#     path walks straight past the check that exists to stop exactly this
#     compiler -- the build then fails later, and about something else;
#  2. the drive letter's colon reaches cmake, which reported
#     CMAKE_C_COMPILER as `C'.
#
# On (2) the issue blamed cmake for treating `:' as a list separator in a
# -D argument. That is NOT reproducible: cmake 3.31 passes
# -DFOO=C:/msys64/ucrt64/bin/gcc through intact, typed or untyped. The
# splitting is more likely MSYS2's own argument conversion, which treats a
# value containing a colon as a path LIST. Either way the exposure is the
# drive letter, so removing it at the source settles both -- and unlike
# -DCMAKE_C_COMPILER:FILEPATH=, it also fixes (1), which no amount of
# cmake typing would.
#
# A POSIX path is what the rest of this script already assumes, and MSYS2
# converts it back for native cmake unambiguously, because with no colon
# there is no list to mistake it for.
case "$host_uname" in
  MINGW*|MSYS*|CYGWIN*)
    case "$compiler_path" in
      ?:[/\\]*)
        if command -v cygpath >/dev/null 2>&1; then
          compiler_posix="$(cygpath -u "$compiler_path")"
          echo "C compiler path normalised: $compiler_path -> $compiler_posix"
          compiler_path="$compiler_posix"
        else
          echo "warning: '$compiler_path' is a Windows-form path and cygpath is" >&2
          echo "         absent, so it cannot be normalised. The UCRT64 check" >&2
          echo "         below will not recognise it." >&2
        fi ;;
    esac ;;
esac
# ... AND GIVE IT THE .exe A NATIVE PROGRAM NEEDS TO SEE.
#
# MSYS2's POSIX layer opens `gcc' when only `gcc.exe' exists. So
# `command -v gcc' answers /mingw64/bin/gcc, `[ -x ]' on it is true, and
# `"$compiler_path" -dumpmachine' below runs perfectly well -- every check
# in this script passes.
#
# cmake is a NATIVE program and does no such fallback. It receives the
# argument converted to <msys-root>/mingw64/bin/gcc, tests EXISTS on it,
# finds nothing, and reports
#
#     The CMAKE_C_COMPILER: D:/a/_temp/msys64/mingw64/bin/gcc
#     is not a full path to an existing compiler tool.
#
# AFTER having printed "The C compiler identification is GNU 16.1.0" two
# lines earlier, which is what makes the message so hard to read: it did
# find the compiler, it just cannot name the file.
#
# Measured on GitHub's windows-2025 runner, 2026-08-23, on a COLD build
# directory. It goes unnoticed on the GitLab Windows runner because that
# one cleans with `-ffd' rather than `-ffdx', so a configured CMake cache
# survives between pipelines and cmake is never asked the question again.
#
# This is the same .exe trap that once shipped Windows release binaries
# without their extension (windows-release-binaries-lose-exe.issue): a
# name that MSYS2 resolves and Windows does not.
case "$host_uname" in
  MINGW*|MSYS*|CYGWIN*)
    case "$compiler_path" in
      *.exe) ;;
      *) if [ -e "$compiler_path.exe" ]; then
           echo "C compiler path completed: $compiler_path -> $compiler_path.exe"
           compiler_path="$compiler_path.exe"
         fi ;;
    esac ;;
esac

compiler_dir="$(cd "$(dirname "$compiler_path")" && pwd)"
PATH="$compiler_dir:$PATH"
export PATH

echo "C compiler: $compiler_path"
echo "compiler runtime directory: $compiler_dir"

compiler_target="$("$compiler_path" -dumpmachine 2>/dev/null || true)"
echo "compiler target: $compiler_target"
case "$host_uname" in
  MINGW*|MSYS*|CYGWIN*)
    case "$compiler_target" in
      *mingw32*) ;;
      *)
        echo "error: '$compiler_path' does not target native Windows ($compiler_target)" >&2
        echo "use /mingw64/bin/gcc, not /usr/bin/cc or /usr/bin/gcc" >&2
        exit 1 ;;
    esac
    case "$compiler_path" in
      /ucrt64/*|/clang64/*|/clangarm64/*)
        echo "error: use the MINGW64/MSVCRT compiler for the native Windows codec" >&2
        echo "UCRT64/Clang builds import private UCRT API sets unavailable to native SBCL/CCL" >&2
        exit 1 ;;
    esac ;;
esac

if [ ! -f "$lr/CMakeLists.txt" ]; then
  echo "error: libredwg submodule not checked out at $lr" >&2
  echo "run: git submodule update --init --recursive" >&2
  exit 1
fi

# libredwg's own submodule (jsmn).
git -C "$lr" submodule update --init

# GIVE LIBREDWG ITS OWN VERSION (libredwg-version-is-superproject-describe).
#
# LibreDWG's CMakeLists takes PACKAGE_VERSION from a `.version' file, else
# from `git describe', and BOTH are evaluated in cmake's WORKING DIRECTORY,
# not in the source directory. This script used to run cmake from wherever
# make ran it -- inside the CLAUTOLISP checkout -- so the library we shipped
# called itself "LibreDWG release-2.2.1-781-g9fae492b", and config.h, which
# every object includes, changed on every clautolisp commit: a full rebuild
# each time, and no build cache could ever hit.
#
# The version is now RECORDED, not discovered: third-party/libredwg.release
# names the stable release the submodule is pinned to and the commit that
# release tag names. It is written to the submodule's .version (gitignored
# upstream; no trailing newline -- file(READ) keeps one), and cmake runs from
# inside the submodule (below), so both of upstream's branches see LibreDWG.
# git describe is NOT used to produce it: CI fetches the submodule shallow,
# without tags, where describe answers a bare commit id -- the version would
# then depend on how the checkout was made.
#
# The cross-checks FAIL rather than warn. A wrong version string in a
# shipped library is the very bug this fixes; a build stop whose message
# names the one-line fix is cheaper than a mislabelled release. Each check
# runs only where its evidence exists: a source tarball has no .git in the
# submodule, and a shallow clone has no tags -- then the file is trusted.
release_file="$root/third-party/libredwg.release"
if [ ! -f "$release_file" ]; then
  echo "error: $release_file is missing; it names the LibreDWG release we build" >&2
  exit 1
fi
lr_version="$(sed -n 's/^version[ 	][ 	]*\([^ 	]*\).*$/\1/p' "$release_file" | head -n 1)"
lr_commit="$(sed -n 's/^commit[ 	][ 	]*\([^ 	]*\).*$/\1/p' "$release_file" | head -n 1)"
if [ -z "$lr_version" ] || [ -z "$lr_commit" ]; then
  echo "error: $release_file needs a 'version <tag>' and a 'commit <sha>' line" >&2
  exit 1
fi
if [ -e "$lr/.git" ]; then
  lr_head="$(git -C "$lr" rev-parse HEAD)"
  if [ "$lr_head" != "$lr_commit" ]; then
    echo "error: the libredwg submodule is at $lr_head," >&2
    echo "       but $release_file records LibreDWG $lr_version at $lr_commit." >&2
    echo "       Either 'git submodule update' (a stale checkout), or, when moving to a" >&2
    echo "       new stable release, update that file with the submodule (AGENTS.md," >&2
    echo "       \"CI -- following LibreDWG stable releases\")." >&2
    exit 1
  fi
  lr_tags="$(git -C "$lr" tag --points-at HEAD 2>/dev/null || true)"
  if [ -n "$lr_tags" ]; then
    if ! printf '%s\n' "$lr_tags" | grep -qxF "$lr_version"; then
      echo "error: $release_file records version $lr_version, but commit $lr_commit" >&2
      echo "       is tagged: $(printf '%s' "$lr_tags" | tr '\n' ' ')" >&2
      exit 1
    fi
    echo "LibreDWG $lr_version: submodule commit and tag agree with $release_file"
  else
    echo "LibreDWG $lr_version: submodule commit agrees with $release_file (no tags fetched to cross-check the name)"
  fi
else
  echo "LibreDWG $lr_version: no git metadata in the submodule; trusting $release_file"
fi
if [ "$(cat "$lr/.version" 2>/dev/null || true)" != "$lr_version" ]; then
  printf '%s' "$lr_version" > "$lr/.version"
fi

# GCC can print its version while cc1.exe still fails to start when a MinGW
# runtime DLL is absent from PATH.  Probe the actual compilation pipeline so
# the failure is actionable instead of appearing later as silent Error 1s.
mkdir -p "$build"
# A build directory configured in another location (the checkout was moved
# or copied) is refused by cmake; discard it whole first.
sh "$here/reset-stale-cmake-build.sh" "$build" "$lr"
if [ -f "$build/CMakeCache.txt" ]; then
  cached_compiler="$(sed -nE 's/^CMAKE_C_COMPILER[^=]*=(.*)$/\1/p' "$build/CMakeCache.txt" | head -n 1)"
  if [ -n "$cached_compiler" ] && [ "$cached_compiler" != "$compiler_path" ]; then
    echo "compiler changed ($cached_compiler -> $compiler_path); resetting generated CMake state"
    rm -f "$build/CMakeCache.txt"
    rm -rf "$build/CMakeFiles"
  fi
fi
compiler_probe="$build/clautolisp-compiler-probe.o"
if ! printf '%s\n' 'int clautolisp_compiler_probe(void) { return 0; }' |
     "$compiler_path" -x c -c -o "$compiler_probe" -; then
  rm -f "$compiler_probe"
  echo "error: compiler '$compiler_path' could not run its C compilation pipeline" >&2
  echo "ensure '$compiler_dir' is on PATH and reinstall the matching MSYS2 toolchain if necessary" >&2
  exit 1
fi
rm -f "$compiler_probe"

if [ "${CLAUTOLISP_COMPILER_PROBE_ONLY:-0}" = 1 ]; then
  exit 0
fi

# Configure + build the shared library.
#  - DISABLE_WERROR: this clang/SDK turns several libredwg warnings fatal.
#  - -w: silence libredwg's (very verbose) warnings. We don't act on a
#        vendored lib's warnings, and on CI the flood blows GitLab's 4 MB
#        job-log cap during the build — hiding any real downstream error.
#  - -Wno-unused-command-line-argument: clang rejects -fstack-clash-protection.
#  - -D_DARWIN_C_SOURCE: expose memmem() in <string.h> on macOS (no-op elsewhere).
#  - the compiler is echoed exactly as cmake receives it: this argument
#    has been mis-delivered twice, and a run that prints it diagnoses
#    itself instead of costing another round trip to a Windows machine.
# libredwg captures LIBREDWG_SO_VERSION via execute_process(perl …) WITHOUT
# OUTPUT_STRIP_TRAILING_WHITESPACE, so perl's trailing newline is substituted
# into the generated src/config.h ( #define LIBREDWG_SO_VERSION "0:14:0<NL>" ),
# which gcc rejects as "missing terminating character". It only bites where perl
# exists (GitHub's MSYS2 has it; the Linux CI image does not). Add the strip to
# the vendored CMakeLists (idempotent; portable sed — no -i, works on BSD too).
if [ -f "$lr/CMakeLists.txt" ]; then
  sed 's/OUTPUT_VARIABLE LIBREDWG_SO_VERSION)/OUTPUT_VARIABLE LIBREDWG_SO_VERSION OUTPUT_STRIP_TRAILING_WHITESPACE)/' \
      "$lr/CMakeLists.txt" > "$lr/CMakeLists.txt.tmp.$$" \
    && mv "$lr/CMakeLists.txt.tmp.$$" "$lr/CMakeLists.txt"
fi

# On Windows, bit_wcs2len is a macro for wcslen, which crashes on the null
# pointer that 0.15 makes of an empty string in an XRECORD or in extended data
# (src/in_dxf.c, add_xdata); the function used elsewhere gives 0. So no DWG
# could be written on Windows (2026-12-26, verify:packaged-dwg:windows).
# Upstream has mended add_xdata since; drop this with the next stable release.
if [ -f "$lr/src/bits.h" ]; then
  sed 's/define bit_wcs2len(wstr) wcslen (wstr)$/define bit_wcs2len(wstr) ((wstr) ? wcslen (wstr) : 0)/' \
      "$lr/src/bits.h" > "$lr/src/bits.h.tmp.$$"
  if cmp -s "$lr/src/bits.h" "$lr/src/bits.h.tmp.$$"; then
    rm -f "$lr/src/bits.h.tmp.$$"
  else
    mv "$lr/src/bits.h.tmp.$$" "$lr/src/bits.h"
  fi
fi

# Before the format 2007 an empty string with a 16-bit length (summary
# information, dependent files) is a length of 1 and a NUL, as AutoCAD writes
# it; bit_write_T16 writes a length of 0, and AutoCAD 2022 crashes on opening
# such a drawing of the format 2004 (2026-12-27), even one of its own files
# that LibreDWG has written again. The first "length == 0" after the start of
# the function is the one. Idempotent, as the line is then another. A release
# that says it in another way is reported, not refused.
if [ -f "$lr/src/bits.c" ]; then
  awk '/^bit_write_T16 / { inside = 1 }
       /^}/ { inside = 0 }
       inside && /^  else if \(length == 0\)$/ {
         print "  else if (length == 0 && dat->version < R_2007)"
         print "    {"
         print "      bit_write_RS (dat, 1);"
         print "      bit_write_RC (dat, 0);"
         print "    }"
         print "  else if (!length)"
         next }
       { print }' "$lr/src/bits.c" > "$lr/src/bits.c.tmp.$$"
  if cmp -s "$lr/src/bits.c" "$lr/src/bits.c.tmp.$$"; then
    rm -f "$lr/src/bits.c.tmp.$$"
  else
    mv "$lr/src/bits.c.tmp.$$" "$lr/src/bits.c"
  fi
  grep -q 'length == 0 && dat->version < R_2007' "$lr/src/bits.c" ||
    echo "warning: bit_write_T16 of LibreDWG has changed: does AutoCAD open a DWG of the format 2004 still?" >&2
fi

# The cells of tables in the formats up to 2007 (AutoCAD 2022, 2026-12-27):
# - the first handle of a text cell is that of its field, and LibreDWG keeps it
#   where the text style of the cell comes afterwards: it gets a place of its
#   own, the handle of the value, that such a cell does not use;
# - a cell with a field has no text of its own before 2007;
# - in the format 2007 the text is in the value only, as in the DXF file, and
#   LibreDWG reads and writes one string more, so that each text goes to
#   another cell;
# - a cell with a block says whether it has attributes (kept in the flags of
#   the value, that nothing else uses), and then how many, which LibreDWG
#   leaves out, and only then whether it has a look of its own, as a text cell;
# - whether the header is suppressed is there only when the table says so, as
#   everything else that it says for all the cells;
# - no handle comes with the background colour of the data cells: LibreDWG read
#   there the first text style.
if [ -f "$lr/src/dwg2.spec" ] && ! grep -q 'cell,value.data_handle, 5, 344' "$lr/src/dwg2.spec"; then
  sed -e 's/SUB_FIELD_HANDLE0 (cell,text_style, 3, 344);/SUB_FIELD_HANDLE0 (cell,value.data_handle, 5, 344);/' \
      -e 's/^\( *\)SUB_FIELD_T (cell,text_value, (dat->version < R_2007 ? 1 : 0));$/\1PRE (R_2007a) { if (!FIELD_VALUE (cell.value.data_handle) || !FIELD_VALUE (cell.value.data_handle)->absolute_ref) { SUB_FIELD_T (cell,text_value, 1); } }/' \
      -e '/SUB_FIELD_BD (cell,block_scale, 144);/{' -e 'n' -e 's/(cell,additional_data_flag, 0)/(cell,value.flags, 0)/' -e '}' \
      -e 's/if (FIELD_VALUE (cell\.additional_data_flag))$/if (FIELD_VALUE (cell.value.flags))/' \
      -e 's/REPEAT2 (cell\.num_attr_defs, cell\.attr_defs, Dwg_TABLE_AttrDef)/SUB_FIELD_BS (cell,num_attr_defs, 179); &/' \
      -e 's/(cell\.attr_defs\[rcount2\],index, 179)/(cell.attr_defs[rcount2],index, 0)/' \
      -e 's/if (FIELD_VALUE (cell\.additional_data_flag) == 1)$/if (FIELD_VALUE (cell.type) == 2) { SUB_FIELD_B (cell,additional_data_flag, 0); } &/' \
      -e 's/^\( *\)FIELD_B (header_suppressed, 281); .*$/\1if (table_flag \& 0x0002) FIELD_B (header_suppressed, 281);/' \
      -e '/^ *FIELD_HANDLE (title_row_style_override, ANYCODE, 7);$/d' \
      "$lr/src/dwg2.spec" > "$lr/src/dwg2.spec.tmp.$$" \
    && mv "$lr/src/dwg2.spec.tmp.$$" "$lr/src/dwg2.spec"
  [ "$(grep -c 'cell,value\.data_handle, 5, 344\|cell\.value\.data_handle)->absolute_ref\|cell,value\.flags, 0\|cell\.value\.flags))\|cell,num_attr_defs, 179\|rcount2\],index, 0)\|type) == 2) { SUB_FIELD_B (cell,additional\|0x0002) FIELD_B (header_suppressed' "$lr/src/dwg2.spec")" = 8 ] && ! grep -q '(title_row_style_override' "$lr/src/dwg2.spec" ||
    echo "warning: the cells of tables in LibreDWG have changed: are they right up to the format 2007 still?" >&2
fi

# LibreDWG leaves out the material that an entity has of its own when it writes
# a DWG file, unless it is built for debugging; AutoCAD reads it well.
if [ -f "$lr/src/common_entity_data.spec" ]; then
  awk '/Disabling MATERIAL handle/ { inside = 1; next }
       inside && /material_flags\) = 0;/ { inside = 0; next }
       { print }' "$lr/src/common_entity_data.spec" > "$lr/src/common_entity_data.spec.tmp.$$"
  if cmp -s "$lr/src/common_entity_data.spec" "$lr/src/common_entity_data.spec.tmp.$$"; then
    rm -f "$lr/src/common_entity_data.spec.tmp.$$"
  else
    mv "$lr/src/common_entity_data.spec.tmp.$$" "$lr/src/common_entity_data.spec"
  fi
fi

# The creases of a MESH read from DXF: LibreDWG took the last group 90, the
# number of overrides, which is 0, for a new list of creases, and each crease
# for an integer. AutoCAD 2022 refuses the whole drawing when a mesh has not a
# crease for each edge (ErrorStatus 53, 2026-12-29).
if [ -f "$lr/src/in_dxf.c" ]; then
  sed -e 's/^\( *\)else if (vector == 95)$/\1else if (vector == 95 \&\& o->num_crease)\
\1  { LOG_TRACE ("MESH: %u overrides [BL 90]\\n", pair->value.u); }\
\1else if (vector == 95 \&\& !o->num_crease)/' \
      -e 's/o->crease\[j\] = pair->value\.u;/o->crease[j] = pair->value.d;/' \
      -e 's/"MESH\.crease\[%d\] = %u \[BD %d\]\\n", j, pair->value\.u,/"MESH.crease[%d] = %f [BD %d]\\n", j, pair->value.d,/' \
      "$lr/src/in_dxf.c" > "$lr/src/in_dxf.c.tmp.$$"
  if cmp -s "$lr/src/in_dxf.c" "$lr/src/in_dxf.c.tmp.$$"; then
    rm -f "$lr/src/in_dxf.c.tmp.$$"
  else
    mv "$lr/src/in_dxf.c.tmp.$$" "$lr/src/in_dxf.c"
  fi
  [ "$(grep -c 'vector == 95 && o->num_crease)\|crease\[j\] = pair->value\.d;' "$lr/src/in_dxf.c")" = 2 ] ||
    echo "warning: the import of MESH in LibreDWG has changed: does AutoCAD open a DWG with one still?" >&2
fi

# A library of Windows exports only what is marked so; the shim needs these two.
if [ -f "$lr/src/encode.h" ]; then
  sed 's/^void \(downconvert_TABLESTYLE\) /EXPORT void \1 /; s/^void \(upconvert_TABLESTYLE\) /EXPORT void \1 /' \
    "$lr/src/encode.h" > "$lr/src/encode.h.tmp.$$"
  if cmp -s "$lr/src/encode.h" "$lr/src/encode.h.tmp.$$"; then
    rm -f "$lr/src/encode.h.tmp.$$"
  else
    mv "$lr/src/encode.h.tmp.$$" "$lr/src/encode.h"
  fi
fi

# The history of a pyramid is read and written completely, but its class is
# listed as unstable, and the reader passes over such objects.
if [ -f "$lr/src/classes.inc" ]; then
  sed 's/UNSTABLE_CLASS\( *(ACTION, ACSH_PYRAMID_CLASS)\)/STABLE_CLASS\1/' \
    "$lr/src/classes.inc" > "$lr/src/classes.inc.tmp.$$"
  if cmp -s "$lr/src/classes.inc" "$lr/src/classes.inc.tmp.$$"; then
    rm -f "$lr/src/classes.inc.tmp.$$"
  else
    mv "$lr/src/classes.inc.tmp.$$" "$lr/src/classes.inc"
  fi
fi

# The value handed to cmake. On MSYS2/MinGW pass the BASENAME, not the absolute
# POSIX path: MSYS2 converts a path-shaped argument to Windows form
# (/mingw64/bin/gcc -> C:/msys64/mingw64/bin/gcc) at the process boundary, and
# cmake >= 4 then rejects it as "not a full path to an existing compiler tool"
# (it lacks the .exe and cmake does not re-resolve a full path). The compiler's
# own directory is already at the FRONT of PATH (above), so the basename
# resolves to exactly this gcc — the pinning the absolute path intended, with no
# drive-letter colon to be mistaken for a list separator. Older self-hosted
# cmake tolerated the converted path; GitHub's cmake 4.x does not.
cmake_cc="$compiler_path"
case "$host_uname" in
  MINGW*|MSYS*|CYGWIN*) cmake_cc="$(basename "$compiler_path")" ;;
esac
echo "cmake -DCMAKE_C_COMPILER=[$cmake_cc]"
# From INSIDE the submodule: upstream resolves `.version' (and, without it,
# runs git describe) relative to cmake's working directory -- see above.
( cd "$lr" &&
  cmake -S . -B "$build" \
        -DCMAKE_C_COMPILER="$cmake_cc" \
        -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=ON -DDISABLE_WERROR=ON \
        -DCMAKE_C_FLAGS="-w -Wno-unused-command-line-argument -D_DARWIN_C_SOURCE" )
# 0.14 has it in config.h, 0.15 in a generated version.c.
if ! grep -qF "#define PACKAGE_VERSION \"$lr_version\"" "$build/src/config.h" &&
   ! grep -qF "\"LibreDWG $lr_version\"" "$build/src/version.c" 2>/dev/null; then
  echo "error: neither config.h nor version.c in $build/src carries the version \"$lr_version\":" >&2
  grep 'PACKAGE_VERSION' "$build/src/config.h" >&2 || true
  exit 1
fi
# Build parallelism is capped on Windows, and that is about MEMORY, not
# speed. libredwg's generated sources (in_dxf.c, decode.c, encode2.c) are
# enormous, and one cc1 on them can take well over a gigabyte; -j<ncores>
# on a laptop runs that many at once. On the release-1.8.41 tag it exhausted
# the Windows box -- four files failed within the same second with
# "cc1.exe: out of memory allocating ... bytes", which is what a parallel
# build looks like when it runs out, not a compiler bug.
#
# LIBREDWG_BUILD_JOBS overrides both defaults, for a machine with more (or
# less) headroom than assumed.
jobs=${LIBREDWG_BUILD_JOBS:-}
if [ -z "$jobs" ]; then
    case "$(uname -s)" in
        MINGW*|MSYS*|CYGWIN*) jobs=2 ;;
        *) jobs=$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4) ;;
    esac
fi
echo "building libredwg with -j$jobs"
cmake --build "$build" --target redwg -j"$jobs"

# Compile the shim, linked against libredwg. Two rpaths so the SAME
# binary works both in the dev tree (libredwg in $build) and when
# installed adjacent to libredwg (release layout lib/clautolisp/<os>/<arch>/):
#   - $build                : dev build dir (absolute)
#   - @loader_path / $ORIGIN: the shim's own directory (relocatable)
case "$(uname)" in
  Linux)               ext=so;    origin='$ORIGIN' ;;
  Darwin)              ext=dylib; origin='@loader_path' ;;
  MINGW*|MSYS*|CYGWIN*) ext=dll;  origin='' ;;   # Windows: no rpath; the
                                                 # loader resolves DLLs from
                                                 # the shim's own dir / PATH
  *)                   ext=so;    origin='$ORIGIN' ;;
esac

# Windows DLLs have no rpath; clal_dwg.dll's dependency libredwg.dll is
# resolved at load time (bindings.lisp pre-loads it from the same dir).
rpaths=""
[ -n "$origin" ] && rpaths="-Wl,-rpath,$build -Wl,-rpath,$origin"

# On MinGW the import library may be libredwg.dll.a under $build or
# $build/src; search both. -fPIC is a no-op (and harmless) on Windows.
"$compiler_path" -shared -fPIC -O2 -D_DARWIN_C_SOURCE \
   -o "$here/source/clal_dwg.$ext" "$here/source/clal_dwg.c" \
   -I"$build/src" -I"$build" -I"$lr/include" -I"$lr/src" \
   -L"$build" -L"$build/src" -lredwg $rpaths

case "$ext" in
  dll)
    if ! command -v objdump >/dev/null 2>&1; then
      echo "error: objdump is required to validate the Windows codec" >&2
      exit 1
    fi
    if objdump -p "$here/source/clal_dwg.dll" | grep -qi 'api-ms-win-crt-private'; then
      echo "error: clal_dwg.dll imports a private UCRT API set; rebuild with /mingw64/bin/gcc" >&2
      exit 1
    fi
    imported_runtime="$(objdump -p "$here/source/clal_dwg.dll" |
      sed -nE 's/.*DLL Name: ([^ ]*redwg\.dll).*/\1/p' | head -n 1)"
    runtime_library="$build/$imported_runtime" ;;
  dylib) runtime_library="$(find "$build" -type f -name 'libredwg*.dylib' -print | head -n 1)" ;;
  so) runtime_library="$(find "$build" -type f \( -name 'libredwg.so' -o -name 'libredwg.so.*' \) -print | head -n 1)" ;;
esac
if [ -z "${runtime_library:-}" ] || [ ! -f "$runtime_library" ]; then
  echo "error: could not locate the LibreDWG runtime imported by the shim" >&2
  exit 1
fi
# Elsewhere a library exports all that is not static, so that a function that
# the shim cannot have on Windows would be missed there only.
if [ "$ext" != dll ] && command -v nm >/dev/null 2>&1; then
  exported="$(cat "$lr"/include/*.h "$lr"/src/*.h "$lr"/src/*.c | tr '\n' ' ' |
    grep -oE 'EXPORT [^;{}(]*\(' | sed -nE 's/.*[^A-Za-z0-9_]([A-Za-z0-9_]+) *\($/\1/p' | sort -u)"
  for name in $(nm -u "$here/source/clal_dwg.$ext" | sed -nE 's/.*[^A-Za-z0-9_]_?((dwg|bit|dxf|dynapi|downconvert|upconvert)_[A-Za-z0-9_]+).*/\1/p' | sort -u); do
    if ! printf '%s\n' "$exported" | grep -qx "$name"; then
      echo "error: clal_dwg.c uses $name, which LibreDWG does not export on Windows" >&2
      exit 1
    fi
  done
fi

printf '%s\n' "$runtime_library" > "$runtime_manifest"

echo "built: $here/source/clal_dwg.$ext"
echo "LibreDWG runtime: $runtime_library"
