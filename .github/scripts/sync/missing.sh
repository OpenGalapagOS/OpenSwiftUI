#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
#
# Usage: ./.github/scripts/sync/missing.sh
#
# Prints where the files of the index still name a file that excluded.txt keeps out: a source in a
# CMakeLists.txt, a header in an #import or #include, and a folder of a module map that has no file
# left. Each line is the file that names it, a tab, and what it names. While there is one, that
# part does not build.
#
# A name counts only when no other file here answers to it, so what we wrote anew is not listed.
set -euo pipefail
# merge-upstream.sh takes paths as they are; here they are patterns
unset GIT_LITERAL_PATHSPECS

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
excluded="${SYNC_EXCLUDED_FILE:-$here/excluded.txt}"

{
    grep -v '^#' "$excluded" | sed 's/^/E\t/' || true
    git -c core.quotePath=false ls-files | sed 's/^/H\t/'
    git -c core.quotePath=false grep --cached -I -E '^[[:space:]]*#[[:space:]]*(import|include)[[:space:]]*["<]' -- \
        '*.h' '*.hpp' '*.m' '*.mm' '*.c' '*.cpp' '*.pch' '*.inc' \
        | sed -E 's/^([^:]*):[^"<]*["<]([^">]*)[">].*$/I\t\1\t\2/' || true
    git -c core.quotePath=false grep --cached -I -o -E '[A-Za-z0-9_+./-]+\.(m|mm|c|cpp|cc|S|h|xml)\b' -- 'CMakeLists.txt' '*/CMakeLists.txt' \
        | sed -E 's/^([^:]*):(.*)$/C\t\1\t\2/' || true
    git -c core.quotePath=false grep --cached -I -E '^[[:space:]]*umbrella[[:space:]]+"' -- '*.modulemap' \
        | sed -E 's/^([^:]*):[^"]*"([^"]*)".*$/U\t\1\t\2/' || true
} | LC_ALL=C awk -F '\t' '
    # a path answers to each of its own ends: a/b/c.h to c.h, b/c.h and a/b/c.h
    function ends(path, set,    rest) {
        rest = path; set[rest] = 1
        while (match(rest, /\//)) { rest = substr(rest, RSTART + 1); set[rest] = 1 }
    }
    function plain(name) { while (sub(/^\.\.?\//, "", name)) {} return name }
    function folders(path, set) { while (sub(/\/[^\/]*$/, "", path)) set[path] = 1 }
    $1 == "E" { ends($2, out); folders($2, outdir); next }
    $1 == "H" { ends($2, here); folders($2, heredir); next }
    $1 == "U" {
        folder = $2; sub(/[^\/]*$/, "", folder); folder = folder $3
        if (folder in outdir && !(folder in heredir)) print $2 "\t" $3
        next
    }
    {
        name = plain($3)
        if (name in out && !(name in here)) print $2 "\t" $3
    }
' | LC_ALL=C sort -u
