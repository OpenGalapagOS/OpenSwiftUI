#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
#
# Usage: ./.github/scripts/sync/merge-upstream.sh [--continue]
#
# Merges `sync` into the branch you are on, without the files that barred.sh names. Run it on a
# work branch made from `develop`. A plain `git merge` would bring in every such file that upstream
# has added since, and stop at every one that it has changed.
#
#   --continue    after a conflict was solved by hand: write the lists again and commit
#
# For a file of upstream's that is barred:
#
#   - if the branch has a file of that name, it stays as it is here. It is ours, or it is
#     upstream's from before the licence changed;
#   - if not, it stays out.
#
# A file that was barred and is no longer comes back by itself. excluded.txt lists what is kept
# out, and missing.txt where the code here still names it. Both are written by this script.
set -euo pipefail
export GIT_LITERAL_PATHSPECS=1 LC_ALL=C

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(git rev-parse --show-toplevel)"
lists=.github/scripts/sync
sync=refs/remotes/origin/sync
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cd "$root"

# The scripts are read from a copy, since the merge changes the files of the checkout.
cp "$here"/* "$work/"
paths() { git -c core.quotePath=false ls-tree -r --name-only "$1" | sort; }
listed() { git show "HEAD:$lists/excluded.txt" 2>/dev/null | grep -v '^#' | sort || true; }

write_lists() {
    paths "$merged" > "$work/upstream-has"
    git -c core.quotePath=false ls-files | sort -u > "$work/here"
    {
        echo "# Files of upstream's that are kept out of this branch, because of their licence. Written by"
        echo "# merge-upstream.sh; do not edit. The rule is in barred.sh."
        comm -23 "$work/barred" "$work/here"
    } > "$lists/excluded.txt"
    git add "$lists/excluded.txt"
    {
        echo "# Where this branch still names a file of excluded.txt. Written by merge-upstream.sh; do not edit."
        SYNC_EXCLUDED_FILE="$lists/excluded.txt" bash "$work/missing.sh"
    } > "$lists/missing.txt"
    git add "$lists/missing.txt"
}

# No content of a barred file may be here under any name.
check() {
    git ls-tree -r "$merged" | awk -F '\t' '{ split($1, a, " "); print $2 "\t" a[3] }' | sort -t "$(printf '\t')" -k1,1 \
        | join -t "$(printf '\t')" - "$work/barred" | cut -f 2 | sort -u > "$work/barred-content"
    git ls-files -s | awk '{ print $2 }' | sort -u | comm -12 - "$work/barred-content" > "$work/found"
    if [[ -s "$work/found" ]]; then
        echo "error: these files have the content of a barred file:" >&2
        git ls-files -s | grep -F -f "$work/found" | cut -f 2 >&2
        exit 1
    fi
}

finish() {
    write_lists
    check
    git commit -q -m "Chore: Merge upstream" -m "Upstream at $(git rev-parse --short "$merged"). Files kept out for their licence: $(grep -vc '^#' "$lists/excluded.txt" || true)."
    comm -13 <(git show "HEAD^:$lists/excluded.txt" 2>/dev/null | grep -v '^#' | sort || true) <(grep -v '^#' "$lists/excluded.txt" || true) > "$work/new"
    echo "merged upstream at $(git rev-parse --short "$merged")"
    if [[ -s "$work/new" ]]; then
        echo "newly kept out for their licence:"
        sed 's/^/  /' "$work/new"
    fi
}

if [[ "${1:-}" == --continue ]]; then
    merged="$(git rev-parse --verify -q MERGE_HEAD)" || { echo "error: no merge is under way" >&2; exit 1; }
    if [[ -n "$(git ls-files -u)" ]]; then
        echo "error: these are not solved yet:" >&2
        git diff --name-only --diff-filter=U >&2
        exit 1
    fi
    bash "$work/barred.sh" "$merged" > "$work/barred"
    finish
    exit 0
elif (( $# )); then
    echo "usage: $0 [--continue]" >&2
    exit 2
fi

[[ -z "$(git status --porcelain)" ]] || { echo "error: the working tree has uncommitted changes" >&2; exit 1; }
merged="$(git rev-parse --verify -q "$sync")" || { echo "error: there is no origin/sync; fetch it first" >&2; exit 1; }
if git merge-base --is-ancestor "$merged" HEAD; then
    echo "this branch already has upstream at $(git rev-parse --short "$merged")"
    exit 0
fi

bash "$work/barred.sh" "$merged" > "$work/barred"
paths HEAD > "$work/before"
paths "$merged" > "$work/theirs"
listed > "$work/listed"

git merge -q --no-commit --no-ff "$merged" > "$work/merge.log" 2>&1 || true
git rev-parse --verify -q MERGE_HEAD > /dev/null || { cat "$work/merge.log" >&2; exit 1; }

# ours stays
comm -12 "$work/barred" "$work/before" > "$work/keep"
[[ ! -s "$work/keep" ]] || git checkout -q HEAD --pathspec-from-file="$work/keep"
# barred and not here, or once barred and gone from upstream
{ comm -23 "$work/barred" "$work/before"; comm -23 <(comm -23 "$work/listed" "$work/theirs") "$work/before"; } | sort -u > "$work/drop"
if [[ -s "$work/drop" ]]; then
    git rm -r -q -f --ignore-unmatch --pathspec-from-file="$work/drop" > /dev/null
    tr '\n' '\0' < "$work/drop" | xargs -0 rm -f --
fi
# barred once, and now free
comm -23 <(comm -12 "$work/listed" "$work/theirs") "$work/barred" | comm -23 - "$work/before" > "$work/back"
[[ ! -s "$work/back" ]] || git checkout -q "$merged" --pathspec-from-file="$work/back"

if [[ -n "$(git ls-files -u)" ]]; then
    echo "These conflict. Solve them, \`git add\` them, and run this again with --continue:" >&2
    git diff --name-only --diff-filter=U | sed 's/^/  /' >&2
    exit 1
fi
finish
