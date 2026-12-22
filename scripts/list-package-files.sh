#!/bin/sh
# List the files of a staged tree, one per line, relative to it and sorted, with
# / between the names. The files ._* that macOS adds are not packed: they are not
# listed.
#
#   sh scripts/list-package-files.sh STAGED-TREE
set -e
cd "$1"
find . \( -type f -o -type l \) ! -name '._*' | sed 's|^\./||' | LC_ALL=C sort
