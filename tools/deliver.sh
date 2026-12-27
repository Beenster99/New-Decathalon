#!/bin/bash
# tools/deliver.sh <area> : after committing, hand your work to the lead as branch area/<area>. Then message the lead.
set -e
cd "$(dirname "$0")/.."
[ -n "$1" ] || { echo "Which area?"; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "Commit first"; exit 1; }
tools/get_main.sh
tools/check.sh
shared=${SHARED:-/mnt/project-files/source}/
if git remote get-url origin 2>/dev/null | grep -q github.com; then git push -q --force-with-lease origin "HEAD:refs/heads/area/$1"
else
  git branch -f "area/$1" HEAD
  t=$(mktemp); git bundle create -q "$t" "area/$1"; cp "$t" "${shared}area-$1.bundle"; rm "$t"
fi
echo "Delivered area/$1 $(git rev-parse --short HEAD)"
