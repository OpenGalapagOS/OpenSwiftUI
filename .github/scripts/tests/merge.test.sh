#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
#
# .github/scripts/sync/merge-upstream.sh: what upstream did comes into our branch, and no file
# under a licence that is barred comes with it.
set -euo pipefail
scripts="$(cd "$(dirname "${BASH_SOURCE[0]}")/../sync" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.invalid
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.invalid
export GIT_CONFIG_GLOBAL=/dev/null

fail() {
    echo "merge.test.sh: $*" >&2
    exit 1
}
gpl() { printf '/* SPDX-License-Identifier: GPL-3.0-or-later */\n%s\n' "$1"; }
upstream_does() {
    git -C "$work/upstream" add -A && git -C "$work/upstream" commit -qm "$1"
    git fetch -q origin
}
merge() { bash .github/scripts/sync/merge-upstream.sh; }
excluded() { grep -qx "$1" .github/scripts/sync/excluded.txt; }

git init -q -b sync "$work/upstream"
cd "$work/upstream"
seq 1 20 > free.m
gpl "first" > barred.m
gpl "header" > barred.h
gpl "will be free" > later.m
gpl "will be renamed, with enough lines to be seen as the same file" > old-name.m
echo "will be barred" > turns.m
printf '#import "barred.h"\n' > user.m
printf 'add_library(x free.m\n    barred.m user.m)\n' > CMakeLists.txt
echo "A tool under GPLv3 made this list" > mention.txt
mkdir shim && echo "by hand" > shim/sdk.h
printf 'module Shim {\n    umbrella "shim"\n}\n' > module.modulemap
git add . && git commit -qm "Upstream"

# develop as it is set up: upstream without the barred files, and our scripts
git clone -q "$work/upstream" "$work/clone"
cd "$work/clone"
git checkout -q -b develop
mkdir -p .github/scripts/sync
cp "$scripts"/*.sh .github/scripts/sync/
printf 'upstream_url=%s\nupstream_branch=sync\nbarred_by_hand=(shim/sdk.h)\nmentions_only=(mention.txt)\n' "$work/upstream" > .github/scripts/sync/upstream
bash .github/scripts/sync/barred.sh HEAD > .github/scripts/sync/excluded.txt
xargs git rm -q < .github/scripts/sync/excluded.txt
git add . && git commit -qm "Chore: Keep out what is barred"

o_fr5_the_barred_files_are_named() {
    [[ "$(paste -sd ' ' .github/scripts/sync/excluded.txt)" == "barred.h barred.m later.m old-name.m shim/sdk.h" ]] \
        || fail "barred: $(paste -sd ' ' .github/scripts/sync/excluded.txt)"
}

o_fr5_new_and_changed_barred_files_stay_out() {
    (cd "$work/upstream" && gpl "second" > barred.m && gpl "new" > new.m && sed -i 's/^20$/twenty/' free.m)
    upstream_does "More"
    merge | grep -q "  new.m" || fail "it did not say what is newly kept out"
    [[ ! -e barred.m && ! -e new.m ]] || fail "a barred file came in"
    grep -q twenty free.m || fail "a free change did not come in"
    git merge-base --is-ancestor origin/sync HEAD || fail "it is no merge"
    excluded new.m || fail "new.m is not listed"
}

o_fr5_what_still_names_them_is_listed() {
    printf 'CMakeLists.txt\tbarred.m\nmodule.modulemap\tshim\nuser.m\tbarred.h\n' | diff - <(grep -v '^#' .github/scripts/sync/missing.txt) \
        || fail "missing.txt is wrong"
}

o_fr5_our_own_file_of_that_name_stays() {
    echo "ours" > barred.m && git add . && git commit -qm "Feat: Write barred.m anew"
    (cd "$work/upstream" && gpl "third" > barred.m)
    upstream_does "Change it again"
    merge > /dev/null
    [[ "$(cat barred.m)" == ours ]] || fail "our file was replaced"
    if excluded barred.m; then fail "our file is listed as kept out"; fi
    if grep -q "barred\.m" .github/scripts/sync/missing.txt; then fail "a file that is here is listed as missing"; fi
}

o_fr5_a_file_whose_licence_changes() {
    (cd "$work/upstream" && gpl "now barred" > turns.m && echo "now free" > later.m)
    upstream_does "Change licences"
    merge > /dev/null
    [[ "$(cat turns.m)" == "will be barred" ]] || fail "the version under the old licence did not stay"
    [[ "$(cat later.m)" == "now free" ]] || fail "a file that is free now did not come back"
    if excluded later.m; then fail "a free file is still listed"; fi
}

o_fr5_a_renamed_barred_file_stays_out() {
    git -C "$work/upstream" mv old-name.m new-name.m
    upstream_does "Rename"
    merge > /dev/null
    [[ ! -e old-name.m && ! -e new-name.m ]] || fail "a renamed file came in"
    if excluded old-name.m; then fail "a file upstream no longer has is listed"; fi
    excluded new-name.m || fail "the new name is not listed"
}

o_fr5_a_real_conflict_is_left_to_a_person() {
    sed -i 's/^1$/ours/' free.m && git commit -qam "Feat: Ours"
    (cd "$work/upstream" && sed -i 's/^1$/theirs/' free.m && gpl "fourth" > barred.h)
    upstream_does "Conflict"
    if merge 2> "$work/said"; then fail "it went over a conflict"; fi
    [[ "$(grep -c '^  ' "$work/said")" == 1 ]] && grep -q "  free.m" "$work/said" || fail "it named: $(cat "$work/said")"
    if bash .github/scripts/sync/merge-upstream.sh --continue 2> /dev/null; then fail "it went on unsolved"; fi
    git checkout -q --ours free.m && git add free.m
    bash .github/scripts/sync/merge-upstream.sh --continue > /dev/null
    [[ ! -e barred.h && -z "$(git status --porcelain)" ]] || fail "it is not clean after going on"
    git merge-base --is-ancestor origin/sync HEAD || fail "it is no merge after going on"
}

o_fr5_nothing_new_makes_no_commit() {
    local before
    before="$(git rev-parse HEAD)"
    merge > /dev/null
    [[ "$(git rev-parse HEAD)" == "$before" ]] || fail "a commit was made of nothing"
}

o_fr5_the_barred_files_are_named
o_fr5_new_and_changed_barred_files_stay_out
o_fr5_what_still_names_them_is_listed
o_fr5_our_own_file_of_that_name_stays
o_fr5_a_file_whose_licence_changes
o_fr5_a_renamed_barred_file_stays_out
o_fr5_a_real_conflict_is_left_to_a_person
o_fr5_nothing_new_makes_no_commit
echo "merge.test.sh: ok"
