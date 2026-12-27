#!/bin/bash
# Import, then unit tests and every finished event played without a screen. Pass a word to run matching tests only.
cd "$(dirname "$0")/.." || exit 1
log=$(mktemp -d); trap 'rm -rf "$log"' EXIT
# Twice: a first import on a fresh copy can miss newly named classes.
[ -d .godot ] || godot --headless --import >/dev/null 2>&1
godot --headless --import >"$log/import" 2>&1
rc=0
[ -z "$(git ls-files audio/licensed)" ] || { echo "Licensed sounds must not be committed"; rc=1; }
if [ -n "$1" ]; then
  timeout 170 godot --headless --script res://tools/test.gd -- "$@" >"$log/tests" 2>&1 || rc=1
else
  # The tests and every event that exists, side by side.
  timeout 170 godot --headless --script res://tools/test.gd >"$log/tests" 2>&1 & jobs="$!"
  for pair in $(sed -n '/^const EVENTS/,/}/p' core/game.gd | grep -oE '"[a-z0-9_]+": "res://[^"]+' | sed 's/": "res:\/\//=/; s/"//'); do
    [ -f "${pair#*=}" ] || continue
    timeout 170 godot --headless --fixed-fps 120 -- --smoke --event="${pair%%=*}" >"$log/smoke_${pair%%=*}" 2>&1 & jobs="$jobs $!"
  done
  for j in $jobs; do wait "$j" || rc=1; done
fi
grep -hE 'SCRIPT ERROR|Parse Error|^ERROR' "$log"/* && rc=1
grep -hE '^FAIL|^TESTS|^  100 m|^SMOKE' "$log"/*
[ $rc -eq 0 ] && echo "CHECK OK" || { echo "CHECK FAILED"; exit 1; }
