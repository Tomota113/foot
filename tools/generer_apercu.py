#!/usr/bin/env python3
"""Assemble l'aperçu 1280x720 (assets/apercu/apercu_3-4.png) à partir des assets finaux 3/4.

Réunit (en résolution d'art 640x360 agrandie x2 en nearest neighbor) :
- stade_fond.png (640x360)
- terrain.png (560x280 posé en (40, 60))
- but_gauche.png et but_droit.png alignés sur les poteaux
- 10 joueurs (équipe 1 #C8102E/#FFFFFF, équipe 2 #0047AB/#FFD700, gardiens distincts)
- ballon.png + ombre_ballon.png + ombre_joueur.png + tri par profondeur Y

Usage :
    python3 tools/generer_apercu.py
"""

from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageDraw

SPRITES_DIR = Path("assets/sprites")
OUT_PATH = Path("assets/apercu/apercu_3-4.png")

RGB = tuple[int, int, int]


def teinter(img: Image.Image, rgb: RGB) -> Image.Image:
    """Simule modulate = rgb sur un calque en niveaux de gris."""
    out = img.copy()
    pix = out.load()
    tr, tg, tb = rgb
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = pix[x, y]
            if a > 0:
                pix[x, y] = (round(r * tr / 255), round(g * tg / 255), round(b * tb / 255), a)
    return out


def extraire_frame(
    prefixe: str,
    corps_idx: int,
    maillot_rgb: RGB,
    short_rgb: RGB,
    ligne: int,
    colonne: int,
    flip_x: bool = False,
) -> Image.Image:
    """Extrait une case (ligne, colonne) assemblée (corps + maillot + short)."""
    fw = fh = 32 if prefixe == "gardien" else 24
    box = (colonne * fw, ligne * fh, (colonne + 1) * fw, (ligne + 1) * fh)
    corps = Image.open(SPRITES_DIR / f"{prefixe}_corps_{corps_idx}.png").convert("RGBA").crop(box)
    maillot = teinter(Image.open(SPRITES_DIR / f"{prefixe}_maillot.png").convert("RGBA").crop(box), maillot_rgb)
    short = teinter(Image.open(SPRITES_DIR / f"{prefixe}_short.png").convert("RGBA").crop(box), short_rgb)
    frame = Image.alpha_composite(corps, maillot)
    frame = Image.alpha_composite(frame, short)
    if flip_x:
        frame = frame.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    return frame


def main() -> int:
    toile = Image.open(SPRITES_DIR / "stade_fond.png").convert("RGBA")
    terrain = Image.open(SPRITES_DIR / "terrain.png").convert("RGBA")
    but_g = Image.open(SPRITES_DIR / "but_gauche.png").convert("RGBA")
    but_d = Image.open(SPRITES_DIR / "but_droit.png").convert("RGBA")
    ombre_j = Image.open(SPRITES_DIR / "ombre_joueur.png").convert("RGBA")
    ombre_b = Image.open(SPRITES_DIR / "ombre_ballon.png").convert("RGBA")
    ballon_sheet = Image.open(SPRITES_DIR / "ballon.png").convert("RGBA")
    ballon = ballon_sheet.crop((8, 0, 16, 8))

    # Pose le terrain (x=40..600, y=60..340)
    toile.paste(terrain, (40, 60), terrain)

    # Pose les buts selon leurs repères : pied du poteau bas en (17, 68) et (2, 68)
    # Poteau bas gauche sur terrain = (40, 60 + 161) = (40, 221)
    toile.paste(but_g, (40 - 17, 221 - 68), but_g)
    toile.paste(but_d, (599 - 2, 221 - 68), but_d)

    # Équipes selon docs/direction_visuelle.md
    eq1_m: RGB = (0xC8, 0x10, 0x2E)  # #C8102E
    eq1_s: RGB = (0xFF, 0xFF, 0xFF)  # #FFFFFF
    eq2_m: RGB = (0x00, 0x47, 0xAB)  # #0047AB
    eq2_s: RGB = (0xFF, 0xD7, 0x00)  # #FFD700
    gb1_m: RGB = (0xF2, 0xC2, 0x30)  # jaune gardien 1
    gb1_s: RGB = (0x1B, 0x26, 0x3B)
    gb2_m: RGB = (0xFF, 0x6B, 0x00)  # orange gardien 2
    gb2_s: RGB = (0x1A, 0x1A, 0x1A)

    # Liste des entités (y_tri, type, ...)
    # Pour joueur : (y, "j", x, y, prefixe, corps, m, s, ligne, col, flip, controle)
    entites = [
        # Équipe 1 (attaque vers la droite)
        (202, "j", 64, 202, "gardien", 1, gb1_m, gb1_s, 2, 0, False, False),
        (182, "j", 168, 182, "joueur", 2, eq1_m, eq1_s, 5, 1, False, False),
        (134, "j", 274, 134, "joueur", 3, eq1_m, eq1_s, 5, 0, False, False),
        (264, "j", 248, 264, "joueur", 1, eq1_m, eq1_s, 3, 2, False, False),
        (212, "j", 388, 212, "joueur", 2, eq1_m, eq1_s, 8, 1, False, True),  # porteur en frappe

        # Équipe 2 (défend à droite)
        (198, "j", 574, 198, "gardien", 2, gb2_m, gb2_s, 9, 1, True, False),  # plongeon vers la gauche
        (162, "j", 436, 162, "joueur", 1, eq2_m, eq2_s, 5, 2, True, False),
        (246, "j", 412, 246, "joueur", 3, eq2_m, eq2_s, 4, 1, False, False),
        (192, "j", 322, 192, "joueur", 1, eq2_m, eq2_s, 5, 1, True, False),
        (288, "j", 358, 288, "joueur", 2, eq2_m, eq2_s, 2, 0, True, False),

        # Ballon en jeu devant le frappeur
        (214, "b", 404, 214),
    ]

    # Ombres d'abord (sous tous les pieds)
    for item in entites:
        if item[1] == "j":
            _, _, px, py, *_ = item
            toile.paste(ombre_j, (px - 8, py - 3), ombre_j)
        else:
            _, _, bx, by = item
            toile.paste(ombre_b, (bx - 4, by - 2), ombre_b)

    # Tri par profondeur Y croissant
    entites.sort(key=lambda e: e[0])

    draw = ImageDraw.Draw(toile)
    for item in entites:
        if item[1] == "j":
            _, _, px, py, prefixe, corps_i, m_rgb, s_rgb, ligne, col, flip, controle = item
            if controle:
                # Petit triangle blanc sous le joueur contrôlé
                tri = [(px, py + 4), (px - 3, py + 8), (px + 3, py + 8)]
                draw.polygon(tri, fill=(255, 255, 255, 255), outline=(20, 22, 28, 255))
            frame = extraire_frame(prefixe, corps_i, m_rgb, s_rgb, ligne, col, flip)
            ax, ay = (16, 29) if prefixe == "gardien" else (12, 22)
            # En flip horizontal : pour 24x24, 24-12-1=11 ou 12 ; pour 32x32, 32-16=16
            toile.paste(frame, (px - ax, py - ay), frame)
        else:
            _, _, bx, by = item
            toile.paste(ballon, (bx - 4, by - 7), ballon)

    # Agrandissement x2 en nearest neighbor vers 1280x720 RGB opaque
    apercu = toile.convert("RGB").resize((1280, 720), Image.Resampling.NEAREST)
    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    apercu.save(OUT_PATH, format="PNG")
    print(f"[OK] Généré : {OUT_PATH} (1280x720)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
