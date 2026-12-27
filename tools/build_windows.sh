#!/bin/bash
# Lead only. Makes build/<Name>-v<version>-windows.zip holding <Name>-v<version>.exe and README.txt.
# The version comes from version.txt and the name from project.godot.
set -e
cd "$(dirname "$0")/.."
audio/fetch_licensed.sh
tools/check.sh
v=$(cat version.txt); title=$(sed -n 's/^config\/name="\(.*\)"/\1/p' project.godot); n=${title// /}
d=build/$n-v$v; rm -rf "$d" "$d-windows.zip"; mkdir -p "$d"
sed -i "s|^config/version=.*|config/version=\"$v\"|" project.godot
sed -i -E "s|(application/(file\|product)_version=).*|\1\"$v.0\"|; s|(application/(product_name\|file_description\|company_name)=).*|\1\"$title\"|" export_presets.cfg
log=$(mktemp -d); trap 'rm -rf "$log"' EXIT
cp project.godot "$log/project.godot"   # the editor rewrites it in its own style, so it is put back
# With a real renderer the export prepares every shader in advance, which shortens the first loading.
xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy --export-release Windows "$d/$n-v$v.exe" >"$log/export" 2>&1 || true
cp "$log/project.godot" project.godot
grep -q baking_shaders "$log/export" || { tail -20 "$log/export"; echo "Shaders were not prepared"; exit 1; }
test -s "$d/$n-v$v.exe"
# Play the packed game itself, from an empty folder.
exe=$(realpath "$d/$n-v$v.exe")
(cd "$log" && XDG_DATA_HOME=$log timeout 120 godot --headless --main-pack "$exe" --fixed-fps 120 -- --smoke >packed 2>&1) || true
grep SMOKE "$log/packed" || true
grep -q 'SMOKE OK' "$log/packed" && ! grep -q 'SCRIPT ERROR' "$log/packed" || { tail -20 "$log/packed"; echo "The packed game did not finish a race"; exit 1; }
{ echo "$title $v"; echo; cat README_PLAYERS.txt; } | sed 's/$/\r/' > "$d/README.txt"
(cd build && zip -qr9 "$n-v$v-windows.zip" "$n-v$v")
ls -la build/*.zip
