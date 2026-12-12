#!/usr/bin/env python3
"""Copie la référence stade générée dans assets/raw/ et mesure ses zones."""

from pathlib import Path
from PIL import Image

SRC = Path(
    "/home/ibrahim-tomota/.gemini/antigravity-cli/brain/"
    "41b76798-00d5-4ba2-b7c4-47f1b30d6357/stadium_bg_16bit_sunset_v2_1797051140592.jpg"
)
DST = Path("assets/raw/stade_fond_raw.png")


def main() -> int:
    img = Image.open(SRC).convert("RGB")
    DST.parent.mkdir(parents=True, exist_ok=True)
    img.save(DST, format="PNG")
    w, h = img.size
    pix = img.load()
    # Détecte le rectangle vert du terrain au milieu (colonne x = w//2, ligne y = h//2)
    cx, cy = w // 2, h // 2
    def is_green(x: int, y: int) -> bool:
        r, g, b = pix[x, y]
        return g > r + 25 and g > b + 25 and 60 <= r <= 125

    y_top = cy
    while y_top > 0 and is_green(cx, y_top - 1):
        y_top -= 1
    y_bot = cy
    while y_bot < h - 1 and is_green(cx, y_bot + 1):
        y_bot += 1
    x_left = cx
    while x_left > 0 and is_green(x_left - 1, cy):
        x_left -= 1
    x_right = cx
    while x_right < w - 1 and is_green(x_right + 1, cy):
        x_right += 1

    print(f"Raw size: {w}x{h}")
    print(f"Green pitch box: x={x_left}..{x_right}, y={y_top}..{y_bot}")
    print(f"In 640x360 scale (w/640={w/640:.2f}):")
    print(f"  x={x_left*640/w:.1f}..{x_right*640/w:.1f}, y={y_top*360/h:.1f}..{y_bot*360/h:.1f}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
