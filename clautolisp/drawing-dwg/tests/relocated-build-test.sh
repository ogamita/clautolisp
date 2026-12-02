#!/bin/sh
# A libredwg build directory configured in another checkout location (the
# tree was moved or copied) must be discarded, not handed back to cmake,
# which refuses it: "The current CMakeCache.txt directory ... is different
# than the directory ... where CMakeCache.txt was created".
set -eu

helper="$(cd "$(dirname "$0")/.." && pwd)/reset-stale-cmake-build.sh"
temp="${TMPDIR:-/tmp}/clautolisp-relocated-build-$$"
trap 'rm -rf "$temp"' EXIT HUP INT TERM
mkdir -p "$temp/new/src" "$temp/new/src/build/CMakeFiles"
src="$(cd "$temp/new/src" && pwd)"
build="$src/build"

write_cache () {  # $1 = source dir, $2 = build dir recorded in the cache
  {
    echo "# For build in directory: $2"
    echo "CMAKE_CACHEFILE_DIR:INTERNAL=$2"
    echo "CMAKE_HOME_DIRECTORY:INTERNAL=$1"
  } > "$build/CMakeCache.txt"
  mkdir -p "$build/CMakeFiles"
  : > "$build/CMakeFiles/marker"
}

# 1. Configured here: kept.
write_cache "$src" "$build"
sh "$helper" "$build" "$src"
[ -f "$build/CMakeCache.txt" ] || { echo "FAIL: a cache for this location was discarded" >&2; exit 1; }
[ -f "$build/CMakeFiles/marker" ] || { echo "FAIL: CMakeFiles of this location was discarded" >&2; exit 1; }

# 2. Configured in the old location of a moved tree: discarded whole.
write_cache "$temp/old/src" "$temp/old/src/build"
sh "$helper" "$build" "$src" > "$temp/output"
[ ! -e "$build/CMakeCache.txt" ] || { echo "FAIL: a relocated cache was kept" >&2; exit 1; }
[ ! -e "$build/CMakeFiles/marker" ] || { echo "FAIL: a relocated CMakeFiles was kept" >&2; exit 1; }
[ -d "$build" ] || { echo "FAIL: the build directory was not recreated" >&2; exit 1; }
grep -q "was configured in $temp/old/src/build" "$temp/output"

# 3. Old location still exists (the tree was copied): still discarded.
mkdir -p "$temp/old/src/build"
write_cache "$temp/old/src" "$temp/old/src/build"
sh "$helper" "$build" "$src" > /dev/null
[ ! -e "$build/CMakeCache.txt" ] || { echo "FAIL: a cache of a copied tree was kept" >&2; exit 1; }

# 4. Same directory reached through a symlink: kept.
ln -s "$src" "$temp/link"
write_cache "$temp/link" "$temp/link/build"
sh "$helper" "$build" "$src"
[ -f "$build/CMakeCache.txt" ] || { echo "FAIL: a cache naming this directory via a symlink was discarded" >&2; exit 1; }

# 5. No cache at all: nothing to do.
rm -rf "$build"; mkdir -p "$build"
sh "$helper" "$build" "$src"

echo "PASS: a build directory configured elsewhere is reset"
