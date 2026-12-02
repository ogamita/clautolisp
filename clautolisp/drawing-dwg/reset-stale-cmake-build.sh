#!/bin/sh
# reset-stale-cmake-build.sh BUILD-DIR SOURCE-DIR
#
# Discard a CMake build directory that was configured for ANOTHER location.
#
# cmake records the absolute build and source directories in CMakeCache.txt
# (CMAKE_CACHEFILE_DIR, CMAKE_HOME_DIRECTORY) and refuses to reuse a cache
# whose recorded directories are not the current ones:
#
#   CMake Error: The current CMakeCache.txt directory .../build/CMakeCache.txt
#   is different than the directory .../build where CMakeCache.txt was created.
#
# That is what happens after the checkout is moved or copied (the build
# directory lives inside the libredwg submodule, so it travels with it).
# Everything in the directory is tainted by the old paths -- the generated
# Makefiles and the dependency files name the old sources -- so the whole
# directory goes, not just the cache: a moved tree costs one full rebuild.
#
# The comparison is by directory identity (test -ef), not by string, so a
# cache that names this very directory through a symlink is kept, and a
# recorded directory that no longer exists counts as elsewhere.
set -eu

if [ "$#" -ne 2 ]; then
  echo "usage: $0 BUILD-DIR SOURCE-DIR" >&2
  exit 2
fi
build=$1
source=$2
cache="$build/CMakeCache.txt"

[ -f "$cache" ] || exit 0

cached_entry () {
  sed -n "s/^$1:[A-Z]*=//p" "$cache" | head -n 1
}
cached_build="$(cached_entry CMAKE_CACHEFILE_DIR)"
cached_source="$(cached_entry CMAKE_HOME_DIRECTORY)"

stale=
if [ -n "$cached_build" ] && ! [ "$cached_build" -ef "$build" ]; then
  stale="$cached_build"
elif [ -n "$cached_source" ] && ! [ "$cached_source" -ef "$source" ]; then
  stale="$cached_build (sources $cached_source)"
fi

if [ -n "$stale" ]; then
  echo "$build was configured in $stale, not here (the tree was moved or copied);"
  echo "  discarding it and configuring afresh"
  rm -rf "$build"
  mkdir -p "$build"
fi
