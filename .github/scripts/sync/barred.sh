#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
#
# Usage: ./.github/scripts/sync/barred.sh COMMIT
#
# Prints the files of a commit that may not be in `develop` or `main`:
#
#   - every text file that names the GPL. It is read from the file itself, since the licence of a
#     repository does not say what each of its files is under. The LGPL is not meant;
#   - the files that `upstream` lists in barred_by_hand, whose licence a pattern does not find.
#
# A file that only mentions the GPL and is not under it goes into mentions_only of `upstream`,
# after somebody has read it.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
barred_by_hand=() mentions_only=()
# shellcheck source=upstream
. "${SYNC_UPSTREAM_FILE:-$here/upstream}"
commit="$(git rev-parse --verify "${1:?usage: $0 COMMIT}^{commit}")"

{
    # exit status 1 only says that nothing was found
    git -c core.quotePath=false grep -l -I -E '(^|[^L])A?GPL[- v]?[23]|GNU (Affero )?General Public Licen' "$commit" -- \
        | sed "s/^$commit://" || [[ "${PIPESTATUS[0]}" == 1 ]]
    for path in "${barred_by_hand[@]}"; do
        git cat-file -e "$commit:$path" 2>/dev/null && echo "$path"
    done
    true
} | LC_ALL=C sort -u | LC_ALL=C comm -23 - <(printf '%s\n' "${mentions_only[@]}" | LC_ALL=C sort -u)
