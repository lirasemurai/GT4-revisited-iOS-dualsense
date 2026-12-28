#!/usr/bin/env bash
# Merge the known upstream without resetting/rebasing or overwriting local work.
set -euo pipefail

push=false
case "${1:-}" in
  "") ;;
  --push) push=true ;;
  *) echo "Usage: bash scripts/sync-ios-dualsense.sh [--push]" >&2; exit 2 ;;
esac
test "$#" -le 1
cd "$(git rev-parse --show-toplevel)"
branch="$(git symbolic-ref --short HEAD)"
if [[ "$branch" != ios-dualsense ]]; then
  echo "Switch to the ios-dualsense branch before syncing." >&2; exit 1
fi
if [[ -n "$(git status --porcelain)" ]]; then
  echo "Commit or stash local changes before syncing." >&2; exit 1
fi

before="$(git rev-parse HEAD)"
git fetch --no-tags origin refs/heads/ios-dualsense
remote_tip="$(git rev-parse FETCH_HEAD)"
if [[ "$before" != "$remote_tip" ]]; then
  echo "Local and remote ios-dualsense differ; reconcile without force pushing first." >&2
  exit 1
fi
git fetch --no-tags https://github.com/impzr/GT4-revisited-iOS.git refs/heads/master
upstream="$(git rev-parse FETCH_HEAD)"

backup="backup/ios-dualsense-${before:0:12}"
if git show-ref --verify --quiet "refs/heads/$backup"; then
  test "$(git rev-parse "refs/heads/$backup")" = "$before"
else
  git branch "$backup" "$before"
fi

if ! git merge-base --is-ancestor "$upstream" HEAD; then
  if ! git merge --no-ff --no-edit "$upstream"; then
    echo "Upstream merge needs attention. Resolve these files or run git merge --abort; no remote branch changed." >&2
    git diff --name-only --diff-filter=U >&2
    exit 1
  fi
fi
git merge-base --is-ancestor "$before" HEAD
git merge-base --is-ancestor "$upstream" HEAD
python3 scripts/verify-ios-dualsense.py

if $push && [[ "$(git rev-parse HEAD)" != "$before" ]]; then
  # The backup and fast-forward update succeed together or neither does.
  # No --force: a concurrent branch edit rejects the push.
  git push --atomic origin "$before:refs/heads/$backup" "HEAD:refs/heads/ios-dualsense"
fi
echo "Upstream $upstream; integration $(git rev-parse HEAD); backup $backup"
