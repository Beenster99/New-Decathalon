#!/bin/bash
# Lead only. tools/merge.sh <area> : merges area/<area>, runs every check, and publishes main if they pass.
# With no area it only publishes main.
set -e
cd "$(dirname "$0")/.."
shared=${SHARED:-/mnt/project-files/source}/
github=; git remote get-url origin 2>/dev/null | grep -q github.com && github=1
if [ -n "$1" ]; then
  was=$(git rev-parse HEAD)
  if [ -n "$github" ]; then git fetch -q origin "area/$1"; else git fetch -q "${shared}area-$1.bundle" "area/$1"; fi
  git merge -q --no-edit -m "Merge area/$1" FETCH_HEAD || { git merge --abort; echo "area/$1 conflicts with main"; exit 1; }
  tools/check.sh || { git reset -q --keep "$was"; echo "area/$1 was not merged"; exit 1; }
fi
if [ -n "$github" ]; then git push -q origin main; fi
# The bundle is also the copy that survives this machine.
t=$(mktemp); git bundle create -q "$t" main; cp "$t" "${shared}new-decathalon.bundle"; rm "$t"
echo "main is $(git rev-parse --short HEAD)"
