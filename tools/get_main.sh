#!/bin/bash
# Bring the newest main into this clone and rebase your work on it.
# Until the repository exists on GitHub, main travels as a bundle in the project's shared folder.
set -e
cd "$(dirname "$0")/.."
shared=${SHARED:-/mnt/project-files/source}/
if git remote get-url origin 2>/dev/null | grep -q github.com; then git fetch -q origin main:refs/remotes/origin/main
else git fetch -q "${shared}new-decathalon.bundle" +main:refs/remotes/origin/main; fi
git rebase -q origin/main && git log -1 --format='On main %h %s' origin/main
