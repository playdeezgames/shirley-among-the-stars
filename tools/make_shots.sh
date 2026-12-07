#!/usr/bin/env bash
# Screenshots and cover for the itch.io page. Builds, copies build/web to build/shots with tools/shots.js
# injected, serves it, captures each scripted scene with headless Chrome at 3x (the 720 by 576 canvas),
# then crops them into assets/screenshots/ and composes assets/cover.png (630 by 500) with
# tools/make_cover.py. Needs google-chrome and Pillow.
set -euo pipefail
cd "$(dirname "$0")/.."
PORT=8972
tools/build.sh --size >/dev/null
rm -rf build/shots
mkdir -p build/shots assets/screenshots
cp -r build/web/. build/shots/
cp tools/shots.js build/shots/
sed -i 's#</body>#<script src="shots.js"></script>\n</body>#' build/shots/index.html
python3 -m http.server -d build/shots "$PORT" >/dev/null 2>&1 &
srv=$!
trap 'kill "$srv" 2>/dev/null' EXIT
timeout 10 bash -c "until curl -sf http://localhost:$PORT/ >/dev/null; do sleep 0.1; done"
for n in 1 2 3 4 5 6; do
	google-chrome --headless=new --no-sandbox --disable-gpu --hide-scrollbars --window-size=720,650 \
		--virtual-time-budget=6000 --screenshot="build/shots/raw$n.png" "http://localhost:$PORT/#$n" 2>/dev/null
done
python3 tools/make_cover.py build/shots
ls -la assets/cover.png assets/screenshots/
