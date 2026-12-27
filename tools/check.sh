#!/bin/bash
# Import, unit tests, then one race without a screen. Pass a word to run matching tests only.
cd "$(dirname "$0")/.." || exit 1
log=$(mktemp -d); trap 'rm -rf "$log"' EXIT
# Twice: a first import on a fresh copy can miss newly named classes.
[ -d .godot ] || godot --headless --import >/dev/null 2>&1
godot --headless --import >"$log/import" 2>&1
rc=0
[ -z "$(git ls-files audio/licensed)" ] || { echo "Licensed sounds must not be committed"; rc=1; }
timeout 170 godot --headless --script res://tools/test.gd -- "$@" >"$log/tests" 2>&1 || rc=1
[ -n "$1" ] || timeout 120 godot --headless --fixed-fps 120 -- --smoke >"$log/smoke" 2>&1 || rc=1
grep -hE 'SCRIPT ERROR|Parse Error|^ERROR' "$log"/* && rc=1
grep -hE '^FAIL|^TESTS|^  100 m|^SMOKE' "$log"/*
[ $rc -eq 0 ] && echo "CHECK OK" || { echo "CHECK FAILED"; exit 1; }
