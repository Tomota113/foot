#!/usr/bin/env python3
"""Génère les assets de base (vue 3/4) qui ne dépendent pas d'une nouvelle génération :
- assets/sprites/terrain.png (560x280, RGB opaque, repères exacts au pixel près)
- assets/sprites/ombre_ballon.png (8x4, RGBA noir 40 %)
- assets/sprites/ombre_joueur.png (16x6, RGBA noir 40 %)
- assets/sprites/ballon.png (32x8, RGBA, 4 frames 8x8 issues de assets/raw/ball_f0..f3.png)

Usage :
    python3 tools/generer_terrain_et_base.py
"""

from __future__ import annotations

from collections import deque
import math
from pathlib import Path
import random

from PIL import Image

RGB = tuple[int, int, int]
RGBA = tuple[int, int, int, int]

SPRITES_DIR = Path("assets/sprites")
RAW_DIR = Path("assets/raw")

# Couleurs chaudes du terrain (inspirées de docs/reference_visuelle_3-4.jpg)
HERBE_CLAIRE_A: RGB = (108, 166, 64)   # #6ca640
HERBE_CLAIRE_B: RGB = (101, 158, 59)   # #659e3b
HERBE_FONCEE_A: RGB = (93, 148, 53)    # #5d9435
HERBE_FONCEE_B: RGB = (87, 139, 49)    # #578b31
BLANC_LIGNE: RGB = (242, 242, 228)     # #f2f2e4

# Palette nette du ballon 8x8 (4 neutres)
BALLON_PALETTE: tuple[RGB, ...] = (
    (20, 24, 30),     # contour / pentagone noir
    (92, 102, 120),   # gris foncé
    (184, 192, 204),  # gris ombré
    (242, 242, 228),  # blanc chaud
)

OMBRE_ALPHA = 102  # ~40 % de 255


def _get_pixels(img: Image.Image) -> list:
    if hasattr(img, "get_flattened_data"):
        return list(img.get_flattened_data())
    return list(img.getdata())


def generer_terrain(sortie: Path) -> None:
    """Génère terrain.png (560x280, RGB opaque) au pixel près selon docs/direction_visuelle.md."""
    w, h = 560, 280
    rng = random.Random(42)
    pixels: list[RGB] = []

    # 10 bandes verticales de 56 px avec léger grain déterministe
    for y in range(h):
        for x in range(w):
            bande = x // 56
            grain = rng.random() < 0.14
            if bande % 2 == 0:
                pixels.append(HERBE_CLAIRE_B if grain else HERBE_CLAIRE_A)
            else:
                pixels.append(HERBE_FONCEE_B if grain else HERBE_FONCEE_A)

    def tracer(x: int, y: int) -> None:
        if 0 <= x < w and 0 <= y < h:
            pixels[y * w + x] = BLANC_LIGNE

    def disque(cx: float, cy: float, rayon: float) -> None:
        r2 = rayon * rayon
        x0 = max(0, int(math.floor(cx - rayon)))
        x1 = min(w - 1, int(math.ceil(cx + rayon)))
        y0 = max(0, int(math.floor(cy - rayon)))
        y1 = min(h - 1, int(math.ceil(cy + rayon)))
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r2:
                    tracer(x, y)

    def anneau(cx: float, cy: float, r_min: float, r_max: float, cond) -> None:
        r2_min = r_min * r_min
        r2_max = r_max * r_max
        x0 = max(0, int(math.floor(cx - r_max)))
        x1 = min(w - 1, int(math.ceil(cx + r_max)))
        y0 = max(0, int(math.floor(cy - r_max)))
        y1 = min(h - 1, int(math.ceil(cy + r_max)))
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if not cond(x, y):
                    continue
                d2 = (x - cx) ** 2 + (y - cy) ** 2
                if r2_min <= d2 < r2_max:
                    tracer(x, y)

    # Contour extérieur (2 px d'épaisseur)
    for x in range(w):
        tracer(x, 0)
        tracer(x, 1)
        tracer(x, h - 2)
        tracer(x, h - 1)
    for y in range(h):
        tracer(0, y)
        tracer(1, y)
        tracer(w - 2, y)
        tracer(w - 1, y)

    # Ligne médiane verticale (2 px)
    for y in range(h):
        tracer(279, y)
        tracer(280, y)

    # Rond central : centre (280, 140), rayon 42 px, trait 2 px + point central
    anneau(280.0, 140.0, 41.0, 43.0, lambda _x, _y: True)
    disque(280.0, 140.0, 2.5)

    # Surfaces en D : poteaux en y = 119 et y = 161, arcs rayon 84, segment à 84 px de la ligne de but
    # Côté gauche (ligne de but x = 0, segment en x = 83..84)
    anneau(0.0, 119.0, 83.0, 85.0, lambda x, y: x >= 0 and y <= 119)
    anneau(0.0, 161.0, 83.0, 85.0, lambda x, y: x >= 0 and y >= 161)
    for y in range(119, 162):
        tracer(83, y)
        tracer(84, y)

    # Côté droit (ligne de but x = 559, segment en x = 475..476)
    anneau(559.0, 119.0, 83.0, 85.0, lambda x, y: x <= 559 and y <= 119)
    anneau(559.0, 161.0, 83.0, 85.0, lambda x, y: x <= 559 and y >= 161)
    for y in range(119, 162):
        tracer(475, y)
        tracer(476, y)

    # Points de penalty à 84 px et 140 px des lignes de but
    for px in (84.0, 140.0, 475.0, 419.0):
        disque(px, 140.0, 2.5)

    # Petits quarts de cercle de corner (rayon 10 px, trait 2 px)
    anneau(0.0, 0.0, 9.0, 11.0, lambda x, y: x >= 0 and y >= 0)
    anneau(559.0, 0.0, 9.0, 11.0, lambda x, y: x <= 559 and y >= 0)
    anneau(0.0, 279.0, 9.0, 11.0, lambda x, y: x >= 0 and y <= 279)
    anneau(559.0, 279.0, 9.0, 11.0, lambda x, y: x <= 559 and y <= 279)

    img = Image.new("RGB", (w, h))
    img.putdata(pixels)
    sortie.parent.mkdir(parents=True, exist_ok=True)
    img.save(sortie, format="PNG")


def generer_ellipse_ombre(sortie: Path, w: int, h: int) -> None:
    """Génère une ombre elliptique noire à ~40 % d'opacité."""
    cx = (w - 1) / 2.0
    cy = (h - 1) / 2.0
    rx = w / 2.0 - 0.15
    ry = h / 2.0 - 0.15
    pixels: list[RGBA] = []
    for y in range(h):
        for x in range(w):
            val = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
            if val <= 1.0:
                pixels.append((0, 0, 0, OMBRE_ALPHA))
            else:
                pixels.append((0, 0, 0, 0))
    img = Image.new("RGBA", (w, h))
    img.putdata(pixels)
    sortie.parent.mkdir(parents=True, exist_ok=True)
    img.save(sortie, format="PNG")


def _detourer_fond_magenta(img: Image.Image, tolerance: float = 65.0) -> Image.Image:
    """Détoure le fond magenta par BFS depuis les bords avant le downscale NEAREST."""
    rgba = img.convert("RGBA")
    w, h = rgba.size
    pix = _get_pixels(rgba)
    bg = pix[0][:3]
    tol_sq = tolerance * tolerance
    visited = bytearray(w * h)
    q: deque[int] = deque()

    def push(idx: int) -> None:
        if not visited[idx]:
            r, g, b, _ = pix[idx]
            d2 = (r - bg[0]) ** 2 + (g - bg[1]) ** 2 + (b - bg[2]) ** 2
            if d2 <= tol_sq:
                visited[idx] = 1
                q.append(idx)

    for x in range(w):
        push(x)
        push((h - 1) * w + x)
    for y in range(1, h - 1):
        push(y * w)
        push(y * w + w - 1)

    while q:
        idx = q.popleft()
        pix[idx] = (0, 0, 0, 0)
        x = idx % w
        y = idx // w
        if x > 0:
            push(idx - 1)
        if x + 1 < w:
            push(idx + 1)
        if y > 0:
            push(idx - w)
        if y + 1 < h:
            push(idx + w)

    # Nettoyage frange magenta sur 1 pixel adjacent
    to_clear: list[int] = []
    for y in range(h):
        for x in range(w):
            idx = y * w + x
            r, g, b, a = pix[idx]
            if a == 0:
                continue
            if min(r, b) - g >= 25:
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < w and 0 <= ny < h and pix[ny * w + nx][3] == 0:
                            to_clear.append(idx)
                            break
                    else:
                        continue
                    break
    for idx in to_clear:
        pix[idx] = (0, 0, 0, 0)

    out = Image.new("RGBA", (w, h))
    out.putdata(pix)
    return out


def generer_ballon(sortie: Path) -> None:
    """Produit ballon.png (32x8, 4 frames 8x8 en ligne) depuis assets/raw/ball_f0..f3.png."""
    sheet = Image.new("RGBA", (32, 8), (0, 0, 0, 0))
    for i in range(4):
        raw_path = RAW_DIR / f"ball_f{i}.png"
        with Image.open(raw_path) as src:
            detoure = _detourer_fond_magenta(src)
        bbox = detoure.getbbox()
        if bbox is None:
            raise ValueError(f"Frame vide après détourage : {raw_path}")
        cropped = detoure.crop(bbox)
        frame = cropped.resize((8, 8), Image.Resampling.NEAREST)

        # Quantification sans tramage sur les 4 neutres + alpha strict 0/255
        data: list[RGBA] = []
        for y in range(8):
            for x in range(8):
                r, g, b, a = frame.getpixel((x, y))
                # Coins 8x8 toujours transparents pour garantir une boule nette
                if (x in (0, 7) and y in (0, 7)) or a < 128:
                    data.append((0, 0, 0, 0))
                else:
                    best = min(
                        BALLON_PALETTE,
                        key=lambda p: (r - p[0]) ** 2 + (g - p[1]) ** 2 + (b - p[2]) ** 2,
                    )
                    data.append((best[0], best[1], best[2], 255))
        quant = Image.new("RGBA", (8, 8))
        quant.putdata(data)
        sheet.paste(quant, (i * 8, 0))

    sortie.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(sortie, format="PNG")


def main() -> int:
    generer_terrain(SPRITES_DIR / "terrain.png")
    generer_ellipse_ombre(SPRITES_DIR / "ombre_ballon.png", 8, 4)
    generer_ellipse_ombre(SPRITES_DIR / "ombre_joueur.png", 16, 6)
    generer_ballon(SPRITES_DIR / "ballon.png")
    print("[OK] Générés : terrain.png (560x280), ombre_ballon.png (8x4), ombre_joueur.png (16x6), ballon.png (32x8)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
