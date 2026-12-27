#!/bin/bash
# tools/shot.sh out.png [seconds] [extra game args]. Forward+ on software Vulkan: slow but true to the real look.
# SIZE=640x360 tools/shot.sh ... is quicker for a rough look.
# Needs once: apt-get update && apt-get install -y mesa-vulkan-drivers
cd "$(dirname "$0")/.." || exit 1
out=$(realpath -m "$1"); after=${2:-3}; shift 2
rm -f "$out"
setsid xvfb-run -a -s "-screen 0 1280x720x24" godot --windowed --resolution ${SIZE:-1280x720} --audio-driver Dummy --fixed-fps 60 -- --shot="$out" --after="$after" "$@" &
job=$!
# The software Vulkan driver sometimes hangs while closing, so stop waiting two seconds after the picture is saved.
for i in $(seq 1 ${LIMIT:-90}); do
  sleep 1; kill -0 $job 2>/dev/null || break
  [ -s "$out" ] && { sleep 2; kill -9 -- -$job 2>/dev/null; break; }
done
kill -9 -- -$job 2>/dev/null; wait $job 2>/dev/null
[ -s "$out" ] && echo "Saved $out" || { echo "No picture"; exit 1; }
