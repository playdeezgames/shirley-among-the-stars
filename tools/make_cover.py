#!/usr/bin/env python3
"""Crop the raw headless-Chrome captures into the itch screenshots and compose the cover.

Usage: tools/make_cover.py build/shots   (run by tools/make_shots.sh)

Screenshots: assets/screenshots/01-title.png to 05-am-i-shirley.png, the game's 720 by 576 canvas (3x).
Cover: assets/cover.png, 630 by 500: the plain deck scene with the title in m5x7 on a dark band.
"""
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SHOTS = {1: "01-title", 2: "02-dont-call-me-shirley", 3: "03-call-them", 4: "04-purge", 5: "05-am-i-shirley"}
CANVAS_W, CANVAS_H = 720, 576


def canvas(raw: Path) -> Image.Image:
    """The game canvas from a full-window capture: the first row that differs from the page background."""
    im = Image.open(raw).convert("RGB")
    bg = im.getpixel((2, 2))
    top = next(y for y in range(im.height) if any(im.getpixel((x, y)) != bg for x in range(0, im.width, 5)))
    return im.crop((0, top, CANVAS_W, top + CANVAS_H))


class Font:
    """m5x7: ASCII 32..126 in a 16 by 6 grid of 8 by 9 cells, white ink, 7 rows above the baseline."""

    def __init__(self, path: Path):
        self.sheet = Image.open(path).convert("RGBA")
        self.adv = []
        for i in range(95):
            cx, cy = (i % 16) * 8, (i // 16) * 9
            right = -1
            for x in range(8):
                for y in range(9):
                    if self.sheet.getpixel((cx + x, cy + y))[3] > 0:
                        right = max(right, x)
            self.adv.append(3 if right < 0 else right + 2)

    def width(self, text: str, scale: int) -> int:
        return sum(self.adv[self._i(c)] for c in text) * scale

    @staticmethod
    def _i(c: str) -> int:
        i = ord(c) - 32
        return i if 0 <= i < 95 else 0

    def draw(self, im: Image.Image, x: int, baseline: int, text: str, rgb, scale: int, shadow=True):
        top = baseline - 7 * scale
        for c in text:
            i = self._i(c)
            glyph = self.sheet.crop(((i % 16) * 8, (i // 16) * 9, (i % 16) * 8 + 8, (i // 16) * 9 + 9))
            glyph = glyph.resize((8 * scale, 9 * scale), Image.NEAREST)
            ink = Image.new("RGBA", glyph.size, rgb + (255,))
            if shadow:
                dark = Image.new("RGBA", glyph.size, (10, 8, 20, 255))
                im.paste(dark, (x + scale, top + scale), glyph)
            im.paste(ink, (x, top), glyph)
            x += self.adv[i] * scale


def main():
    raw = Path(sys.argv[1] if len(sys.argv) > 1 else ROOT / "build" / "shots")
    out = ROOT / "assets" / "screenshots"
    out.mkdir(parents=True, exist_ok=True)
    for n, name in SHOTS.items():
        canvas(raw / f"raw{n}.png").save(out / f"{name}.png")

    # Cover: the deck (top 168 logical rows, without the HUD) scaled to 630 wide, cropped to 500.
    deck = canvas(raw / "raw6.png").crop((0, 0, CANVAS_W, 168 * 3))
    scale = 630 / CANVAS_W
    deck = deck.resize((630, round(deck.height * scale)), Image.LANCZOS)  # 630 by 441
    cover = Image.new("RGB", (630, 500), (13, 11, 26))
    cover.paste(deck, (0, 0))
    band = Image.new("RGBA", (630, 150), (13, 11, 26, 225))
    cover.paste(band, (0, 350), band)
    font = Font(ROOT / "assets" / "font" / "m5x7.png")
    title, sub = "SHIRLEY", "among the stars"
    font.draw(cover, (630 - font.width(title, 9)) // 2, 434, title, (224, 123, 40), 9)
    font.draw(cover, (630 - font.width(sub, 4)) // 2, 480, sub, (217, 169, 43), 4)
    cover.save(ROOT / "assets" / "cover.png")


if __name__ == "__main__":
    main()
