#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
#
# Usage: ./.github/scripts/sync/sync-upstream.sh [--push]
#
# Moves `sync` to where the project this repository is a fork of is now.
#
# `sync` is the upstream branch under another name: `upstream`, beside this script, names the
# repository and the branch. No commit of ours is ever on it, so it only moves forward, and what
# upstream did reaches us by merging `sync` into `develop`.
#
#   --push    move `sync` on the remote. Without it, this only says what it would do.
#
# It stops, and changes nothing, when upstream does not contain what `sync` has: either somebody
# put a commit on `sync`, or upstream rewrote its history. Both need a person to look, and a
# force push would hide which one it was.
#
# GitHub's own "Sync fork" button and `gh repo sync` find the upstream branch by its name, and
# upstream has no branch called `sync`. So this fetches the branch itself. No checkout and no
# working tree is touched.
set -euo pipefail

push=0
case "${1:-}" in
    "") ;;
    --push) push=1 ;;
    -h|--help) sed -n '4,22p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "usage: $0 [--push]" >&2; exit 2 ;;
esac

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=upstream
. "${SYNC_UPSTREAM_FILE:-$here/upstream}"
: "${upstream_url:?is not in the upstream file}" "${upstream_branch:?is not in the upstream file}"

git fetch -q --no-tags "$upstream_url" "+refs/heads/$upstream_branch:refs/remotes/upstream/$upstream_branch"
git fetch -q --no-tags origin "+refs/heads/sync:refs/remotes/origin/sync"
theirs="$(git rev-parse "refs/remotes/upstream/$upstream_branch")"
ours="$(git rev-parse refs/remotes/origin/sync)"

if [[ "$theirs" == "$ours" ]]; then
    echo "sync is already at $upstream_branch of $upstream_url ($(git rev-parse --short "$ours"))"
    exit 0
fi
if ! git merge-base --is-ancestor "$ours" "$theirs"; then
    echo "error: sync has commits that $upstream_branch of $upstream_url does not have:" >&2
    git --no-pager log --oneline -n 10 "$theirs..$ours" >&2
    echo "Either they were put on sync by mistake, or upstream rewrote its history. Nothing was changed." >&2
    exit 1
fi

echo "$(git rev-list --count "$ours..$theirs") new commits, $(git rev-parse --short "$ours") to $(git rev-parse --short "$theirs")"
if (( ! push )); then
    echo "This was a dry run. Run it again with --push to move sync."
    exit 0
fi
# Not forced: if sync moved meanwhile, the remote refuses.
if ! git push -q origin "$theirs:refs/heads/sync"; then
    workflows="$(git diff --name-only "$ours" "$theirs" -- .github/workflows)"
    if [[ -n "$workflows" ]]; then
        echo "These workflow files changed upstream. The token of a GitHub workflow may not push such a" >&2
        echo "change; run this script from a clone, with your own credentials:" >&2
        echo "$workflows" >&2
    fi
    exit 1
fi
echo "sync is now at $(git rev-parse --short "$theirs")"
