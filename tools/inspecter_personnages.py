#!/usr/bin/env python3
"""Crée une planche d'inspection zoomée x4 des joueurs et gardiens recomposés."""

from pathlib import Path
from PIL import Image, ImageDraw

SPRITES_DIR = Path("assets/sprites")


def teinter(img: Image.Image, rgb: tuple[int, int, int]) -> Image.Image:
    out = img.copy()
    pix = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = pix[x, y]
            if a > 0:
                pix[x, y] = (round(r * rgb[0] / 255), round(g * rgb[1] / 255), round(b * rgb[2] / 255), a)
    return out


def composer(prefixe: str, corps_idx: int, maillot_rgb: tuple[int, int, int], short_rgb: tuple[int, int, int]) -> Image.Image:
    corps = Image.open(SPRITES_DIR / f"{prefixe}_corps_{corps_idx}.png").convert("RGBA")
    maillot = teinter(Image.open(SPRITES_DIR / f"{prefixe}_maillot.png").convert("RGBA"), maillot_rgb)
    short = teinter(Image.open(SPRITES_DIR / f"{prefixe}_short.png").convert("RGBA"), short_rgb)
    out = Image.alpha_composite(corps, maillot)
    out = Image.alpha_composite(out, short)
    return out


def main() -> int:
    j1 = composer("joueur", 1, (200, 16, 46), (255, 255, 255))
    j2 = composer("joueur", 2, (0, 71, 171), (255, 215, 0))
    j3 = composer("joueur", 3, (0, 122, 61), (245, 245, 245))
    g1 = composer("gardien", 1, (242, 194, 48), (27, 38, 59))
    g2 = composer("gardien", 2, (255, 107, 0), (26, 26, 26))

    # Planche : joueur 1, 2, 3 cote a cote, puis gardien 1, 2
    canvas = Image.new("RGBA", (96 * 3 + 128 * 2 + 40, 340), (93, 148, 53, 255))
    canvas.paste(j1, (4, 4), j1)
    canvas.paste(j2, (104, 4), j2)
    canvas.paste(j3, (204, 4), j3)
    canvas.paste(g1, (308, 4), g1)
    canvas.paste(g2, (440, 4), g2)

    zoom = canvas.resize((canvas.width * 3, canvas.height * 3), Image.Resampling.NEAREST)
    zoom.save("/tmp/inspect_personnages.png")
    print("Saved /tmp/inspect_personnages.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
