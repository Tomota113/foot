#!/usr/bin/env python3
"""Sépare les sprites joueurs/gardien en deux calques : body et kit (niveaux de gris clairs).

Usage :
    python3 tools/separer_maillot.py
"""

from __future__ import annotations

import colorsys
from pathlib import Path
import sys
from typing import Callable

from PIL import Image

RGBA = tuple[int, int, int, int]
RGB = tuple[int, int, int]

SPRITES_DIR = Path("assets/sprites")

TACHES: tuple[tuple[str, str, str, str, int], ...] = (
    ("player_red_idle.png", "player_body_idle.png", "player_kit_idle.png", "rouge", 2),
    ("player_red_run.png", "player_body_run.png", "player_kit_run.png", "rouge", 4),
    ("goalkeeper_idle.png", "goalkeeper_body_idle.png", "goalkeeper_kit_idle.png", "jaune", 2),
    ("goalkeeper_run.png", "goalkeeper_body_run.png", "goalkeeper_kit_run.png", "jaune", 4),
)


def lire_pixels(img: Image.Image) -> list[RGBA]:
    """Retourne la liste des pixels RGBA sans avertissement de dépréciation Pillow."""
    if hasattr(img, "get_flattened_data"):
        return list(img.get_flattened_data())
    return list(img.getdata())


def est_pixel_rouge(r: int, g: int, b: int) -> bool:
    """Vrai si la teinte correspond au maillot rouge (exclut peau, cheveux et contours)."""
    h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
    h_deg = h * 360.0
    return (h_deg <= 15.0 or h_deg >= 340.0) and s >= 0.45 and v >= 0.25


def est_pixel_jaune(r: int, g: int, b: int) -> bool:
    """Vrai si la teinte correspond à la tenue jaune du gardien (exclut gants blancs et peau)."""
    h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
    h_deg = h * 360.0
    return 33.0 <= h_deg <= 65.0 and s >= 0.40 and v >= 0.35


PREDICATS_TEINTE: dict[str, Callable[[int, int, int], bool]] = {
    "rouge": est_pixel_rouge,
    "jaune": est_pixel_jaune,
}


def en_gris_clair(r: int, g: int, b: int, a: int) -> RGBA:
    """Convertit un pixel coloré en gris clair selon sa composante dominante (HSV Value)."""
    niveau = max(r, g, b)
    return (niveau, niveau, niveau, a)


def multiplier_couleur(img: Image.Image, teinte: RGB) -> Image.Image:
    """Simule kit.modulate = teinte dans Godot (multiplication canal par canal)."""
    tr, tg, tb = teinte
    pixels_sortie: list[RGBA] = []
    for r, g, b, a in lire_pixels(img):
        if a == 0:
            pixels_sortie.append((0, 0, 0, 0))
        else:
            pixels_sortie.append((round(r * tr / 255), round(g * tg / 255), round(b * tb / 255), a))
    res = Image.new("RGBA", img.size)
    res.putdata(pixels_sortie)
    return res


def calculer_similarite(img_a: Image.Image, img_b: Image.Image) -> float:
    """Calcule la similarité RGB (0 à 100 %) sur les pixels opaques."""
    pix_a = lire_pixels(img_a)
    pix_b = lire_pixels(img_b)
    ecart_total = 0
    nb_opaques = 0
    for (ra, ga, ba, aa), (rb, gb, bb, ab) in zip(pix_a, pix_b):
        if aa > 0 or ab > 0:
            ecart_total += abs(ra - rb) + abs(ga - gb) + abs(ba - bb) + abs(aa - ab)
            nb_opaques += 1
    if nb_opaques == 0:
        return 100.0
    mae = ecart_total / (nb_opaques * 4 * 255.0)
    return (1.0 - mae) * 100.0


def separer_sprite(
    src_path: Path,
    body_path: Path,
    kit_path: Path,
    mode_teinte: str,
    nb_frames: int,
) -> tuple[bool, str]:
    """Sépare un sprite en calques body/kit et exécute les vérifications."""
    orig = Image.open(src_path).convert("RGBA")
    w, h = orig.size
    if (w, h) != (24 * nb_frames, 24):
        return False, f"{src_path.name} : taille inattendue {w}x{h}"

    predicat = PREDICATS_TEINTE[mode_teinte]
    pixels_orig = lire_pixels(orig)
    pixels_body: list[RGBA] = []
    pixels_kit: list[RGBA] = []

    nb_opaques = 0
    nb_kit = 0
    niveaux_kit: set[int] = set()

    for r, g, b, a in pixels_orig:
        if a == 0:
            pixels_body.append((0, 0, 0, 0))
            pixels_kit.append((0, 0, 0, 0))
            continue

        nb_opaques += 1
        if predicat(r, g, b):
            nb_kit += 1
            gris = en_gris_clair(r, g, b, a)
            niveaux_kit.add(gris[0])
            pixels_body.append((0, 0, 0, 0))
            pixels_kit.append(gris)
        else:
            pixels_body.append((r, g, b, a))
            pixels_kit.append((0, 0, 0, 0))

    body_img = Image.new("RGBA", orig.size)
    body_img.putdata(pixels_body)
    kit_img = Image.new("RGBA", orig.size)
    kit_img.putdata(pixels_kit)

    body_img.save(body_path)
    kit_img.save(kit_path)

    # Vérifications strictes
    erreurs: list[str] = []
    mask_orig = [px[3] > 0 for px in pixels_orig]
    mask_body = [px[3] > 0 for px in pixels_body]
    mask_kit = [px[3] > 0 for px in pixels_kit]

    chevauchements = sum(1 for mb, mk in zip(mask_body, mask_kit) if mb and mk)
    if chevauchements > 0:
        erreurs.append(f"chevauchement={chevauchements}")

    union_ok = all((mb or mk) == mo for mb, mk, mo in zip(mask_body, mask_kit, mask_orig))
    if not union_ok:
        erreurs.append("union != original")

    if nb_kit == 0:
        erreurs.append("aucun pixel kit")

    # Test de recoloration : multiplication de kit par rouge pur (255, 0, 0) puis superposition sur body
    kit_rouge = multiplier_couleur(kit_img, (255, 0, 0))
    recompose_rouge = Image.alpha_composite(body_img, kit_rouge)
    sim_rouge = calculer_similarite(orig, recompose_rouge)

    mask_recompose = [px[3] > 0 for px in lire_pixels(recompose_rouge)]
    if mask_recompose != mask_orig:
        erreurs.append("silhouette recomposée != original")

    # Pour le gardien, on vérifie aussi la ressemblance avec sa teinte jaune d'origine
    extra = ""
    if mode_teinte == "rouge" and sim_rouge < 90.0:
        erreurs.append(f"similarité rouge trop faible ({sim_rouge:.1f} %)")
    elif mode_teinte == "jaune":
        kit_jaune = multiplier_couleur(kit_img, (255, 224, 64))
        recompose_jaune = Image.alpha_composite(body_img, kit_jaune)
        sim_jaune = calculer_similarite(orig, recompose_jaune)
        extra = f", recoloration jaune={sim_jaune:.1f} %"
        if sim_jaune < 90.0:
            erreurs.append(f"similarité jaune trop faible ({sim_jaune:.1f} %)")

    pct_kit = (nb_kit / nb_opaques * 100.0) if nb_opaques else 0.0
    niveaux_str = f"[{min(niveaux_kit)}..{max(niveaux_kit)}]" if niveaux_kit else "[]"
    statut = "OK" if not erreurs else f"ÉCHEC ({', '.join(erreurs)})"
    resume = (
        f"[{statut}] {src_path.name} -> {body_path.name} + {kit_path.name} | "
        f"kit={nb_kit}/{nb_opaques} px ({pct_kit:.1f} %), gris={niveaux_str}, "
        f"recoloration rouge pur={sim_rouge:.1f} %{extra}"
    )
    return not erreurs, resume


def main() -> int:
    tout_ok = True
    for src_name, body_name, kit_name, mode_teinte, nb_frames in TACHES:
        ok, msg = separer_sprite(
            SPRITES_DIR / src_name,
            SPRITES_DIR / body_name,
            SPRITES_DIR / kit_name,
            mode_teinte,
            nb_frames,
        )
        print(msg)
        if not ok:
            tout_ok = False
    return 0 if tout_ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
