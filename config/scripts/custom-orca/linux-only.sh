#!/bin/bash
# Custom fork: drop standalone macOS files; the full tree lives on origin's macos/v<version> branch.
# macOS modules that Linux code imports stay, because upstream guards them at runtime.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
git rm -rq --ignore-unmatch -- \
  native/computer-use-macos native/macos-menu-dead-key native/macos-shipit-scheduling \
  config/scripts/diagnostics/macos-launch 'config/scripts/desktop-distribution/macos/*.test.mjs' \
  '.github/workflows/*macos*' '.github/workflows/*-mac-*'
git ls-files 'src/**/*macos*.test.ts' 'src/**/*darwin*.test.ts' 'src/**/macos*/**/*.test.ts' |
  xargs -r git rm -q --
git diff --cached --shortstat --diff-filter=D
