#!/bin/sh
# Draws the window (render.js) and takes a picture of every view with headless Edge: mockup/render/<view>.png
cd "$(dirname "$0")/.." && node tools/render.js || exit 1
cd mockup/render
EDGE="/c/Program Files (x86)/Microsoft/Edge/Application/msedge.exe"
for s in idle council loot history settings; do
  timeout 40 "$EDGE" --headless --disable-gpu --hide-scrollbars --user-data-dir="${TEMP:-/tmp}/plc-edge" --window-size=1284,624 --screenshot="$(pwd -W)/$s.png" "file:///$(pwd -W)/$s.html" >/dev/null 2>&1
done
ls *.png
