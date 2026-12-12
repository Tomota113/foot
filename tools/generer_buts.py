#!/usr/bin/env python3
"""Génère les buts en vue 3/4 pixel art (16-bit, transparence stricte 0/255) :
- assets/sprites/but_gauche.png (20x72)
- assets/sprites/but_droit.png  (20x72)

Dimensions respectant docs/direction_visuelle.md (échelle 14 px/m) :
- Écart entre les pieds des deux poteaux : 42 px (3 m)
- Profondeur du filet : 14 px (1 m)
- Hauteur apparente en vue 3/4 : 24 px (~2 m légèrement raccourcis)

Pieds des poteaux :
- but_gauche.png : poteau haut (17, 26), poteau bas (17, 68)
- but_droit.png  : poteau haut (2, 26),  poteau bas (2, 68)

Usage :
    python3 tools/generer_buts.py
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image

RGBA = tuple[int, int, int, int]

SPRITES_DIR = Path("assets/sprites")

TRANSPARENT: RGBA = (0, 0, 0, 0)
CONTOUR: RGBA = (20, 24, 30, 255)          # #14181e
BLANC_VIF: RGBA = (242, 242, 228, 255)     # #f2f2e4 (même blanc chaud que terrain.png)
GRIS_CLAIR: RGBA = (202, 208, 216, 255)    # #cad0d8
GRIS_MOYEN: RGBA = (146, 156, 170, 255)    # #929caa
FILET_CLAIR: RGBA = (232, 234, 226, 255)   # #e8eae2
FILET_OMBRE: RGBA = (164, 174, 186, 255)   # #a4aeb8


def _dessiner_ligne(
    toile: list[RGBA],
    w: int,
    h: int,
    x0: int,
    y0: int,
    x1: int,
    y1: int,
    couleur: RGBA,
) -> None:
    """Trace un segment de Bresenham opaque sur la toile."""
    dx = abs(x1 - x0)
    dy = -abs(y1 - y0)
    sx = 1 if x0 < x1 else -1
    sy = 1 if y0 < y1 else -1
    err = dx + dy
    x, y = x0, y0
    while True:
        if 0 <= x < w and 0 <= y < h:
            toile[y * w + x] = couleur
        if x == x1 and y == y1:
            break
        e2 = 2 * err
        if e2 >= dy:
            err += dy
            x += sx
        if e2 <= dx:
            err += dx
            y += sy


def _poser(toile: list[RGBA], w: int, h: int, x: int, y: int, couleur: RGBA) -> None:
    if 0 <= x < w and 0 <= y < h:
        toile[y * w + x] = couleur


def _generer_but(cote: str) -> Image.Image:
    """Construit le sprite 20x72 du but gauche ou droit en vue 3/4."""
    w, h = 20, 72
    toile: list[RGBA] = [TRANSPARENT] * (w * h)

    dir_fond = -1 if cote == "gauche" else 1
    x_poteau = 17 if cote == "gauche" else 2
    x_toit = x_poteau + dir_fond * 6
    x_fond = x_poteau + dir_fond * 14

    y_haut_pied = 26
    y_bas_pied = 68  # 26 + 42 = 68 (3 m exact)
    hauteur = 24
    y_haut_barre = y_haut_pied - hauteur  # 2
    y_bas_barre = y_bas_pied - hauteur    # 44

    # 1. Filet latéral inférieur (panneau du bas, derrière le poteau bas)
    x_min_s = min(x_poteau, x_fond)
    x_max_s = max(x_poteau, x_fond)
    for x in range(x_min_s, x_max_s + 1):
        dist = abs(x - x_poteau)
        y_roof_bot = y_bas_barre if dist <= 6 else round(y_bas_barre + ((dist - 6) / 8.0) * (y_bas_pied - y_bas_barre))
        for y in range(y_roof_bot, y_bas_pied + 1):
            if dist % 2 == 0 or (y - y_bas_barre) % 3 == 0:
                _poser(toile, w, h, x, y, FILET_OMBRE)

    # 2. Filet latéral supérieur (visible en vue 3/4 : trapèze du haut)
    for x in range(x_min_s, x_max_s + 1):
        dist = abs(x - x_poteau)
        y_roof_top = y_haut_barre if dist <= 6 else round(y_haut_barre + ((dist - 6) / 8.0) * (y_haut_pied - y_haut_barre))
        for y in range(y_roof_top, y_haut_pied + 1):
            if dist % 2 == 0 or (y - y_haut_barre) % 3 == 0:
                _poser(toile, w, h, x, y, FILET_OMBRE)

    # 3. Filet du toit (entre x_poteau et x_toit, sur toute la hauteur de la barre)
    x_min_t = min(x_poteau, x_toit)
    x_max_t = max(x_poteau, x_toit)
    for y in range(y_haut_barre, y_bas_barre + 1):
        for x in range(x_min_t, x_max_t + 1):
            if (x - x_poteau) % 2 == 0 or (y - y_haut_barre) % 3 == 0:
                _poser(toile, w, h, x, y, FILET_CLAIR)

    # 4. Panneau incliné arrière (de x_toit..x_fond, reliant y_barre à y_pied)
    x_min_b = min(x_toit, x_fond)
    x_max_b = max(x_toit, x_fond)
    span_b = max(1, x_max_b - x_min_b)
    for x in range(x_min_b, x_max_b + 1):
        t = abs(x - x_toit) / span_b
        y_top = round(y_haut_barre + t * (y_haut_pied - y_haut_barre))
        y_bot = round(y_bas_barre + t * (y_bas_pied - y_bas_barre))
        for y in range(y_top, y_bot + 1):
            if (x - x_toit) % 2 == 0 or (y - y_top) % 3 == 0:
                _poser(toile, w, h, x, y, FILET_CLAIR if t < 0.35 else FILET_OMBRE)

    # 5. Armature arrière du filet (contour subtil et arceaux)
    cadre_arriere = [
        (x_poteau, y_haut_barre, x_toit, y_haut_barre),
        (x_toit, y_haut_barre, x_fond, y_haut_pied),
        (x_poteau, y_haut_pied, x_fond, y_haut_pied),
        (x_poteau, y_bas_barre, x_toit, y_bas_barre),
        (x_toit, y_bas_barre, x_fond, y_bas_pied),
        (x_poteau, y_bas_pied, x_fond, y_bas_pied),
        (x_toit, y_haut_barre, x_toit, y_bas_barre),
        (x_fond, y_haut_pied, x_fond, y_bas_pied),
    ]
    for x0, y0, x1, y1 in cadre_arriere:
        _dessiner_ligne(toile, w, h, x0, y0, x1, y1, GRIS_MOYEN)
    # Barres de toit supérieures un peu plus claires
    _dessiner_ligne(toile, w, h, x_poteau, y_haut_barre, x_toit, y_haut_barre, GRIS_CLAIR)
    _dessiner_ligne(toile, w, h, x_poteau, y_bas_barre, x_toit, y_bas_barre, GRIS_CLAIR)

    # 6. Poteaux avant et barre transversale (épaisseur 3 px + contour 1 px)
    for y in range(y_haut_barre - 1, y_bas_pied + 2):
        for dx in (-2, -1, 0, 1, 2):
            _poser(toile, w, h, x_poteau + dx, y, CONTOUR)

    # Poteau bas (y_bas_barre..y_bas_pied) légèrement ombré sous la transversale
    for y in range(y_bas_barre + 1, y_bas_pied + 1):
        _poser(toile, w, h, x_poteau - 1, y, BLANC_VIF)
        _poser(toile, w, h, x_poteau, y, GRIS_CLAIR)
        _poser(toile, w, h, x_poteau + 1, y, GRIS_MOYEN)

    # Barre transversale (y_haut_barre..y_bas_barre) vive et nette
    for y in range(y_haut_barre, y_bas_barre + 1):
        _poser(toile, w, h, x_poteau - 1, y, BLANC_VIF)
        _poser(toile, w, h, x_poteau, y, BLANC_VIF)
        _poser(toile, w, h, x_poteau + 1, y, GRIS_CLAIR)

    # Jonctions haut/bas de la transversale (1 px de raccord pour bien distinguer barre/poteau)
    _poser(toile, w, h, x_poteau + 1, y_haut_barre, GRIS_MOYEN)
    _poser(toile, w, h, x_poteau, y_bas_barre + 1, GRIS_MOYEN)
    _poser(toile, w, h, x_poteau - 1, y_bas_barre + 1, GRIS_CLAIR)

    img = Image.new("RGBA", (w, h))
    img.putdata(toile)
    return img


def main() -> int:
    SPRITES_DIR.mkdir(parents=True, exist_ok=True)
    _generer_but("gauche").save(SPRITES_DIR / "but_gauche.png", format="PNG")
    _generer_but("droit").save(SPRITES_DIR / "but_droit.png", format="PNG")
    print("[OK] Générés : but_gauche.png (20x72), but_droit.png (20x72)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
