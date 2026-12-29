#!/usr/bin/env bash
# Syncs Holovkat/superfluid with upstream basecompute/superfluid without
# ever pushing to upstream or touching base Superfluid files.
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$repo_root"

if ! git remote get-url upstream >/dev/null 2>&1; then
  git remote add upstream https://github.com/basecompute/superfluid.git
fi
git remote set-url --push upstream DISABLED

echo "Fetching upstream (basecompute/superfluid)..."
git fetch upstream main

echo "Rebasing local menubar commits onto upstream/main..."
git rebase upstream/main

echo "Synced cleanly with upstream/main. Run 'git push origin main --force-with-lease' to update your fork."
