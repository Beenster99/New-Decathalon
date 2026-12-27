#!/bin/bash
# Copies the ElevenLabs sounds, which the game may contain but this public repository may not, into audio/licensed/.
# Run it after cloning and before a build. The game must still run, silently, where they are missing.
cd "$(dirname "$0")" || exit 1
from=/mnt/project-files/audio-licensed/
mkdir -p licensed
[ -d "$from" ] || { echo "No licensed sounds yet"; exit 0; }
cp -r "$from". licensed/ && echo "$(find licensed -name '*.ogg' | wc -l) licensed sounds in place"
