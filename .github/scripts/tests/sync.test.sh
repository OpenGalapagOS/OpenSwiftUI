#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
#
# .github/scripts/sync/sync-upstream.sh: sync follows upstream, only forward, and never carries a
# commit of ours.
set -euo pipefail
script="$(cd "$(dirname "${BASH_SOURCE[0]}")/../sync" && pwd)/sync-upstream.sh"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.invalid
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.invalid
export GIT_CONFIG_GLOBAL=/dev/null SYNC_UPSTREAM_FILE="$work/upstream-file"

fail() {
    echo "sync.test.sh: $*" >&2
    exit 1
}
upstream_commit() { git -C "$work/upstream" commit -q --allow-empty -m "$1"; }
at() { git -C "$1" rev-parse "$2"; }

# An upstream whose branch is `main`, and a fork of it: that branch is `sync`, and our own work is
# on `develop`.
git init -q -b main "$work/upstream"
upstream_commit one
git clone -q --bare "$work/upstream" "$work/fork"
git -C "$work/fork" branch -m main sync
git clone -q -b sync "$work/fork" "$work/clone"
printf 'upstream_url=%s\nupstream_branch=main\n' "$work/upstream" > "$SYNC_UPSTREAM_FILE"
cd "$work/clone"
git checkout -q -b develop
echo ours > ours.txt && git add ours.txt && git commit -qm "Feat: Ours"
git push -q origin develop

o_fr5_a_dry_run_changes_nothing() {
    upstream_commit two
    bash "$script" > /dev/null
    [[ "$(at "$work/fork" sync)" != "$(at "$work/upstream" main)" ]] || fail "a dry run moved sync"
}

o_fr5_sync_moves_to_upstream() {
    bash "$script" --push > /dev/null
    [[ "$(at "$work/fork" sync)" == "$(at "$work/upstream" main)" ]] || fail "sync is not at upstream"
    [[ "$(git branch --show-current)" == develop && -z "$(git status --porcelain)" ]] || fail "the checkout changed"
}

o_fr5_nothing_new_is_no_error() {
    bash "$script" --push | grep -q "already at" || fail "it did not say that there is nothing new"
}

o_fr5_a_merge_gives_develop_both() {
    git merge -q --no-edit origin/sync
    git merge-base --is-ancestor "$(at "$work/upstream" main)" develop || fail "develop lacks upstream"
    [[ -f ours.txt ]] || fail "develop lost our file"
}

o_fr5_a_commit_of_ours_on_sync_is_refused() {
    local good
    good="$(at "$work/fork" sync)"
    git push -q origin develop:sync
    upstream_commit three
    if bash "$script" --push > /dev/null 2>&1; then fail "it ran over a commit of ours on sync"; fi
    [[ "$(at "$work/fork" sync)" == "$(git rev-parse develop)" ]] || fail "it moved sync"
    git -C "$work/fork" update-ref refs/heads/sync "$good"
}

o_fr5_a_rewritten_upstream_is_refused() {
    local before
    before="$(at "$work/fork" sync)"
    git -C "$work/upstream" checkout -q --orphan new && upstream_commit other
    git -C "$work/upstream" branch -qM new main
    if bash "$script" --push > /dev/null 2>&1; then fail "it followed a rewritten history"; fi
    [[ "$(at "$work/fork" sync)" == "$before" ]] || fail "it moved sync"
}

o_fr5_a_dry_run_changes_nothing
o_fr5_sync_moves_to_upstream
o_fr5_nothing_new_is_no_error
o_fr5_a_merge_gives_develop_both
o_fr5_a_commit_of_ours_on_sync_is_refused
o_fr5_a_rewritten_upstream_is_refused
echo "sync.test.sh: ok"
