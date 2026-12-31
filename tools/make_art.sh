#!/usr/bin/env bash
# OpenGame page art in assets/opengame/: the 1920x1080 banner (also the gallery card) and four gallery shots
# of the OpenGame build, all taken in headless Chrome by tools/make_art.mjs. Uploads nothing.
set -euo pipefail
cd "$(dirname "$0")/.."
tools/opengame.sh
mkdir -p assets/opengame
node tools/make_art.mjs
