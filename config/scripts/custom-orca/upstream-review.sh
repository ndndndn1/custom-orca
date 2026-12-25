#!/bin/bash
# Custom fork: fetch a stable upstream release and show what it changes near this fork's patches.
#   upstream-review.sh [tag]      then: git rebase --onto <new-tag> <old-tag> custom/<new-tag>
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
current=$(git describe --tags --abbrev=0 --match 'v[0-9]*')
next=${1:-$(git ls-remote --tags --refs upstream 'v[0-9]*' | sed 's#.*/##' | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -1)}
echo "Current base: $current; upstream stable: $next"
[ "$current" != "$next" ] || { echo "Up to date."; exit 0; }
git fetch --quiet --depth 1 upstream "refs/tags/$next:refs/tags/$next"
mapfile -t ours < <(git diff --name-only --diff-filter=M "$current" HEAD)
echo "== Upstream changes to files this fork patches"
git diff --stat "$current" "$next" -- "${ours[@]}"
echo "== Upstream changes to hooks and server deployment"
git diff --stat "$current" "$next" -- src/main/claude/hooks src/main/agent-hooks/installation src/main/managed-server | tail -40
echo "== Whole release"
git diff --shortstat "$current" "$next"
