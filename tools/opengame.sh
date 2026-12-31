#!/usr/bin/env bash
# Builds the shipping wasm into build/opengame/ for OpenGame (opengame.json's build.command and output).
# Same as the Pages build, minus the part of web/index.html marked pages:start to pages:end: the footer
# (the user's rule, December 11, 2026: OpenGame's sandboxed frame blocks links; the credits and the AI
# statement are on the title's About screen). The starfield carries on past the canvas, so the game fills
# a landscape window. Does not commit, push or deploy.
set -euo pipefail
cd "$(dirname "$0")/.."
tools/build.sh --size >/dev/null
rm -rf build/opengame
mkdir -p build/opengame
cp -r build/web/. build/opengame/
python3 -I - build/opengame/index.html <<'PY'
import re, sys
p = sys.argv[1]
s = open(p).read()
STARS = """  // OpenGame only: the game's stars fill the rest of the window.
  const space = () => {
    const c = document.createElement("canvas"), g = c.getContext("2d");
    c.width = innerWidth; c.height = innerHeight;
    g.fillStyle = "#0d0b1a"; g.fillRect(0, 0, c.width, c.height);
    let h = 7;
    const next = () => (h = (h * 48271) % 2147483647);
    for (let i = 0; i < 220; i++) {
      g.fillStyle = next() % 3 ? "#6a6480" : "#c8c0e0";
      g.fillRect(next() % c.width, next() % c.height, zoom, zoom);
    }
    document.body.style.background = `url(${c.toDataURL()})`;
  };
  addEventListener("resize", space);
  space();
"""
for what, pattern, new in (
    ("footer", r"<!-- pages:start.*?pages:end -->\n", ""),
    ("footer height", r"const FOOTER = 56;.*?\n", "const FOOTER = 0;\n"),
    ("stars", r"  fit\(\);\n", lambda m: m.group(0) + STARS),
):
    s, n = re.subn(pattern, new, s, flags=re.S)
    if n != 1:
        sys.exit(f"opengame.sh: {what}: {n} found in index.html, not 1")
for left in ("<footer", "http"):
    if left in s:
        sys.exit(f"opengame.sh: '{left}' is still in the OpenGame page")
open(p, "w").write(s)
PY
echo "build/opengame/ ready: $(du -sh build/opengame | cut -f1)"
