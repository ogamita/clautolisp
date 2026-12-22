#!/bin/sh
# Exercise the Makefile's pack-release-artefact BOTH ways on this host.
#
# The Windows branch (zip) would otherwise only ever run on Windows, i.e.
# it would ship having never been executed. This drives it here by forcing
# REL_OS, using a staged tree of our own, so a typo in that branch fails on
# any developer machine instead of on the release runner.
#
#   sh scripts/tests/test-pack-release-artefact.sh
set -e

root=$(cd "$(dirname "$0")/../.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT INT TERM

stage="$work/stage"
mkdir -p "$stage/bin"
echo payload > "$stage/bin/clautolisp"

status=0

# The Windows branch: a .zip whose entries are the tree's CONTENTS, with no
# wrapper directory -- the artefact must unpack straight into $PREFIX.
make -C "$root" release-libraries-pack-only \
     PACK_STAGE="$stage" PACK_KIND=libraries PACK_VER=0.0.0 \
     PACK_OS=windows PACK_ARCH=x86-64 DIST="$work/dist" > "$work/win.log" 2>&1 || {
    echo "FAIL: packing the Windows artefact errored:"; cat "$work/win.log"; exit 1; }

if [ -f "$work/dist/clautolisp-0.0.0-libraries-windows-x86-64.zip" ]; then
    if unzip -Z1 "$work/dist/clautolisp-0.0.0-libraries-windows-x86-64.zip" \
         | grep -q '^bin/clautolisp$\|^\./bin/clautolisp$'; then
        echo "ok  windows branch writes a .zip of the tree's contents"
    else
        echo "FAIL: the .zip does not contain bin/clautolisp at the root"
        unzip -Z1 "$work/dist/clautolisp-0.0.0-libraries-windows-x86-64.zip"
        status=1
    fi
else
    echo "FAIL: no .zip produced for os=windows"; status=1
fi

# Every other target: the .tar.bz2 pair, unchanged.
make -C "$root" release-libraries-pack-only \
     PACK_STAGE="$stage" PACK_KIND=binaries PACK_VER=0.0.0 \
     PACK_OS=linux PACK_ARCH=x86-64 DIST="$work/dist" > "$work/nix.log" 2>&1 || {
    echo "FAIL: packing the unix artefact errored:"; cat "$work/nix.log"; exit 1; }

if [ -f "$work/dist/clautolisp-0.0.0-binaries-linux-x86-64.tar.bz2" ]; then
    if tar -tjf "$work/dist/clautolisp-0.0.0-binaries-linux-x86-64.tar.bz2" \
         | grep -q '^\./bin/clautolisp$'; then
        echo "ok  unix branch writes a .tar.bz2 of the tree's contents"
    else
        echo "FAIL: the tarball does not contain ./bin/clautolisp"
        status=1
    fi
else
    echo "FAIL: no .tar.bz2 produced for os=linux"; status=1
fi

# Each artefact lists its own files: what it unpacks to, neither more nor less.
same_list () {                  # TREE KIND-OS-ARCH
    if ( cd "$1" && find . -type f | sed 's|^\./||' | LC_ALL=C sort ) \
         | diff - "$1/share/doc/clautolisp/files-$2.txt"; then
        echo "ok  the list of $2 is that of its files"
    else
        echo "FAIL: the list of $2 differs from its files"; status=1
    fi
}
mkdir "$work/win" "$work/nix"
unzip -q "$work/dist/clautolisp-0.0.0-libraries-windows-x86-64.zip" -d "$work/win"
same_list "$work/win" libraries-windows-x86-64
tar -C "$work/nix" -xjf "$work/dist/clautolisp-0.0.0-binaries-linux-x86-64.tar.bz2"
same_list "$work/nix" binaries-linux-x86-64

# What it is for: an installer that extracts over an older release knows from the
# two lists which files are no longer in it, and leaves those of others alone.
older="$work/older"
mkdir -p "$older/bin"
echo old > "$older/bin/clautolisp"
echo old > "$older/bin/old.dll"
make -C "$root" release-libraries-pack-only \
     PACK_STAGE="$older" PACK_KIND=libraries PACK_VER=0.0.0 \
     PACK_OS=windows PACK_ARCH=x86-64 DIST="$work/dist-old" > "$work/old.log" 2>&1 || {
    echo "FAIL: packing the older artefact errored:"; cat "$work/old.log"; exit 1; }
prefix="$work/prefix"
list="$prefix/share/doc/clautolisp/files-libraries-windows-x86-64.txt"
mkdir -p "$prefix/bin"
echo mine > "$prefix/bin/mine.dll"
unzip -q "$work/dist-old/clautolisp-0.0.0-libraries-windows-x86-64.zip" -d "$prefix"
cp "$list" "$work/before"
unzip -qo "$work/dist/clautolisp-0.0.0-libraries-windows-x86-64.zip" -d "$prefix"
LC_ALL=C comm -23 "$work/before" "$list" > "$work/gone"
if [ "$(cat "$work/gone")" = bin/old.dll ]; then
    echo "ok  the two lists tell the file that is no longer in the release"
else
    echo "FAIL: the lists give these obsolete files:"; cat "$work/gone"; status=1
fi

exit $status
