#!/usr/bin/env python3
"""Vérifie tous les assets de la vue 3/4 selon docs/direction_visuelle.md.

Contrôle pour chaque fichier attendu :
- présence et taille exacte
- structure de grille (cases utilisées non vides, cases inutilisées transparentes)
- canal alpha strict (0 ou 255 seulement, sauf ombres ~40 % d'opacité)
- absence de chevauchement entre calques (corps / maillot / short)
- identité des grilles entre variantes de corps et calques associés
- niveaux de gris clairs pour maillot et short
- nombre de couleurs opaques <= 32
- repères géométriques du terrain et zone verte unie du fond stade

Usage :
    python3 tools/verifier_assets.py
"""

from __future__ import annotations

from pathlib import Path
import sys

from PIL import Image

RGB = tuple[int, int, int]
RGBA = tuple[int, int, int, int]

SPRITES_DIR = Path("assets/sprites")
APERCU_PATH = Path("assets/apercu/apercu_3-4.png")

GRILLE_JOUEUR: dict[int, int] = {
    0: 2, 1: 2, 2: 2,
    3: 4, 4: 4, 5: 4,
    6: 3, 7: 3, 8: 3,
}

GRILLE_GARDIEN: dict[int, int] = {
    **GRILLE_JOUEUR,
    9: 3,
}


def lire_pixels(img: Image.Image) -> list:
    if hasattr(img, "get_flattened_data"):
        return list(img.get_flattened_data())
    return list(img.getdata())


def verifier_alpha_binaire_et_couleurs(
    img: Image.Image, nom: str, erreurs: list[str]
) -> set[RGB]:
    """Vérifie alpha strict {0, 255} et <= 32 couleurs opaques."""
    if img.mode != "RGBA":
        erreurs.append(f"{nom} : mode {img.mode} != RGBA")
        rgba = img.convert("RGBA")
    else:
        rgba = img

    pixels = lire_pixels(rgba)
    alphas = {a for (_, _, _, a) in pixels}
    invalides = sorted(a for a in alphas if a not in (0, 255))
    if invalides:
        erreurs.append(f"{nom} : valeurs alpha interdites {invalides} (seuls 0 et 255 permis)")
    if 255 not in alphas:
        erreurs.append(f"{nom} : image entièrement transparente")
    if 0 not in alphas:
        erreurs.append(f"{nom} : aucun pixel transparent")

    couleurs = {(r, g, b) for (r, g, b, a) in pixels if a == 255}
    if len(couleurs) > 32:
        erreurs.append(f"{nom} : {len(couleurs)} couleurs > 32")
    return couleurs


def verifier_grille_frames(
    img: Image.Image,
    nom: str,
    fw: int,
    fh: int,
    cols: int,
    rows: int,
    frames_par_ligne: dict[int, int],
    erreurs: list[str],
) -> set[tuple[int, int]]:
    """Vérifie la grille régulière et retourne l'ensemble des cases non vides."""
    cases_actives: set[tuple[int, int]] = set()
    rgba = img.convert("RGBA")
    for r in range(rows):
        attendu = frames_par_ligne.get(r, 0)
        for c in range(cols):
            cell = rgba.crop((c * fw, r * fh, (c + 1) * fw, (r + 1) * fh))
            non_vide = cell.getbbox() is not None
            if c < attendu:
                if not non_vide:
                    erreurs.append(f"{nom} : case attendue ({r}, {c}) vide")
                else:
                    cases_actives.add((r, c))
            else:
                if non_vide:
                    erreurs.append(f"{nom} : case inutilisée ({r}, {c}) devrait être transparente")
    return cases_actives


def verifier_gris_clair(img: Image.Image, nom: str, erreurs: list[str]) -> None:
    """Vérifie que les pixels opaques d'un calque maillot/short sont en niveaux de gris (R == G == B)."""
    for r, g, b, a in lire_pixels(img.convert("RGBA")):
        if a > 0 and not (r == g == b):
            erreurs.append(f"{nom} : pixel non gris détecté ({r}, {g}, {b})")
            return


def verifier_groupe_calques(
    prefixe: str,
    w: int,
    h: int,
    fw: int,
    fh: int,
    cols: int,
    rows: int,
    frames_par_ligne: dict[int, int],
    point_appui: tuple[int, int],
) -> tuple[str, list[str]]:
    """Vérifie un groupe de 5 fichiers ({corps_1..3, maillot, short})."""
    noms = [
        f"{prefixe}_corps_1.png",
        f"{prefixe}_corps_2.png",
        f"{prefixe}_corps_3.png",
        f"{prefixe}_maillot.png",
        f"{prefixe}_short.png",
    ]
    manquants = [n for n in noms if not (SPRITES_DIR / n).is_file()]
    if manquants:
        return "MANQUANT", [f"manquant(s) : {', '.join(manquants)}"]

    erreurs: list[str] = []
    images: dict[str, Image.Image] = {}
    cases_par_fichier: dict[str, set[tuple[int, int]]] = {}
    couleurs_resume: list[str] = []

    for nom in noms:
        img = Image.open(SPRITES_DIR / nom)
        img.load()
        images[nom] = img
        if img.size != (w, h):
            erreurs.append(f"{nom} : taille {img.size[0]}x{img.size[1]} != {w}x{h}")
            continue
        couleurs = verifier_alpha_binaire_et_couleurs(img, nom, erreurs)
        couleurs_resume.append(f"{nom}={len(couleurs)}c")
        cases_par_fichier[nom] = verifier_grille_frames(
            img, nom, fw, fh, cols, rows, frames_par_ligne, erreurs
        )
        if nom.endswith("_maillot.png") or nom.endswith("_short.png"):
            verifier_gris_clair(img, nom, erreurs)

    if len(cases_par_fichier) == len(noms):
        ref_cases = cases_par_fichier[noms[0]]
        for nom in noms[1:]:
            if cases_par_fichier[nom] != ref_cases:
                erreurs.append(f"{prefixe} : grille différente entre {noms[0]} et {nom}")

    # Vérifie absence de chevauchement entre chaque corps_i, maillot et short + identité silhouette
    if all(img.size == (w, h) for img in images.values()):
        pix_maillot = lire_pixels(images[f"{prefixe}_maillot.png"].convert("RGBA"))
        pix_short = lire_pixels(images[f"{prefixe}_short.png"].convert("RGBA"))
        m_maillot = [px[3] > 0 for px in pix_maillot]
        m_short = [px[3] > 0 for px in pix_short]

        chev_ms = sum(1 for a, b in zip(m_maillot, m_short) if a and b)
        if chev_ms:
            erreurs.append(f"{prefixe} : chevauchement maillot/short ({chev_ms} px)")

        silhouettes: list[list[bool]] = []
        for idx in (1, 2, 3):
            cname = f"{prefixe}_corps_{idx}.png"
            pix_c = lire_pixels(images[cname].convert("RGBA"))
            m_c = [px[3] > 0 for px in pix_c]
            chev_cm = sum(1 for a, b in zip(m_c, m_maillot) if a and b)
            chev_cs = sum(1 for a, b in zip(m_c, m_short) if a and b)
            if chev_cm:
                erreurs.append(f"{prefixe} : chevauchement corps_{idx}/maillot ({chev_cm} px)")
            if chev_cs:
                erreurs.append(f"{prefixe} : chevauchement corps_{idx}/short ({chev_cs} px)")
            silhouettes.append([c or m or s for c, m, s in zip(m_c, m_maillot, m_short)])

        for idx in (2, 3):
            if silhouettes[idx - 1] != silhouettes[0]:
                erreurs.append(f"{prefixe} : silhouette totale corps_{idx} != corps_1")

        # Vérifie que le point d'appui est cohérent (pieds proches du pixel d'appui dans chaque frame)
        ax, ay = point_appui
        corps1 = images[f"{prefixe}_corps_1.png"].convert("RGBA")
        for r, cnt in frames_par_ligne.items():
            for c in range(cnt):
                cell = corps1.crop((c * fw, r * fh, (c + 1) * fw, (r + 1) * fh))
                bbox = cell.getbbox()
                if bbox is not None and not (bbox[1] <= ay <= bbox[3] + 1 and bbox[0] <= ax <= bbox[2]):
                    erreurs.append(
                        f"{prefixe}_corps_1 ({r},{c}) : bbox {bbox} décalée du point d'appui ({ax},{ay})"
                    )

    if erreurs:
        return "ÉCHEC", erreurs
    return "OK", [f"{w}x{h} ({', '.join(couleurs_resume)})"]


def verifier_ballon() -> tuple[str, list[str]]:
    path = SPRITES_DIR / "ballon.png"
    if not path.is_file():
        return "MANQUANT", ["manquant"]
    erreurs: list[str] = []
    img = Image.open(path)
    img.load()
    if img.size != (32, 8):
        erreurs.append(f"taille {img.size[0]}x{img.size[1]} != 32x8")
        return "ÉCHEC", erreurs
    couleurs = verifier_alpha_binaire_et_couleurs(img, "ballon.png", erreurs)
    rgba = img.convert("RGBA")
    frames = [rgba.crop((i * 8, 0, (i + 1) * 8, 8)) for i in range(4)]
    for i, f in enumerate(frames):
        if f.getbbox() is None:
            erreurs.append(f"frame {i} vide")
    uniques = {tuple(lire_pixels(f)) for f in frames}
    if len(uniques) < 2:
        erreurs.append("les 4 frames du ballon sont identiques")
    if erreurs:
        return "ÉCHEC", erreurs
    return "OK", [f"32x8 (4 frames 8x8, {len(couleurs)} couleurs)"]


def verifier_ombre(nom: str, w: int, h: int) -> tuple[str, list[str]]:
    path = SPRITES_DIR / nom
    if not path.is_file():
        return "MANQUANT", ["manquant"]
    erreurs: list[str] = []
    img = Image.open(path)
    img.load()
    if img.size != (w, h):
        erreurs.append(f"taille {img.size[0]}x{img.size[1]} != {w}x{h}")
    if img.mode != "RGBA":
        erreurs.append(f"mode {img.mode} != RGBA")
    pixels = lire_pixels(img.convert("RGBA"))
    non_trans = [(r, g, b, a) for (r, g, b, a) in pixels if a > 0]
    if not non_trans:
        erreurs.append("ombre vide")
    else:
        couleurs_rgba = set(non_trans)
        if len(couleurs_rgba) != 1:
            erreurs.append(f"plusieurs couleurs/alphas dans l'ombre : {sorted(couleurs_rgba)}")
        r, g, b, a = next(iter(couleurs_rgba))
        if (r, g, b) != (0, 0, 0):
            erreurs.append(f"couleur non noire {(r, g, b)}")
        if not (90 <= a <= 115):
            erreurs.append(f"alpha {a} hors plage ~40 % (90..115)")
    if erreurs:
        return "ÉCHEC", erreurs
    a = next(iter({a for (_, _, _, a) in pixels if a > 0}))
    return "OK", [f"{w}x{h} (RGBA noir alpha={a}/255)"]


def verifier_terrain() -> tuple[str, list[str]]:
    path = SPRITES_DIR / "terrain.png"
    if not path.is_file():
        return "MANQUANT", ["manquant"]
    erreurs: list[str] = []
    img = Image.open(path)
    img.load()
    if img.size != (560, 280):
        erreurs.append(f"taille {img.size[0]}x{img.size[1]} != 560x280")
        return "ÉCHEC", erreurs
    if img.mode == "RGBA":
        pixels_rgba = lire_pixels(img)
        if any(a < 255 for (_, _, _, a) in pixels_rgba):
            erreurs.append("pixels transparents détectés dans terrain.png")
        couleurs = {(r, g, b) for (r, g, b, _) in pixels_rgba}
    else:
        rgb = img.convert("RGB")
        couleurs = set(lire_pixels(rgb))
    if len(couleurs) > 32:
        erreurs.append(f"{len(couleurs)} couleurs > 32")

    rgb = img.convert("RGB")

    def est_clair(x: int, y: int) -> bool:
        r, g, b = rgb.getpixel((x, y))
        return r >= 220 and g >= 220 and b >= 200

    # Repères géométriques de docs/direction_visuelle.md
    if not est_clair(280, 140):
        erreurs.append("point central (280, 140) non blanc")
    if not est_clair(280, 98) or not est_clair(322, 140):
        erreurs.append("rond central rayon 42 absent")
    if not est_clair(84, 140) or not est_clair(140, 140):
        erreurs.append("points penalty gauche (84, 140) / (140, 140) absents")
    if not est_clair(475, 140) or not est_clair(419, 140):
        erreurs.append("points penalty droite (475, 140) / (419, 140) absents")
    if not est_clair(83, 140) or not est_clair(475, 140):
        erreurs.append("segments droits des surfaces à 84 px absents")

    if erreurs:
        return "ÉCHEC", erreurs
    return "OK", [f"560x280 opaque ({len(couleurs)} couleurs, repères validés)"]


def verifier_but(nom: str) -> tuple[str, list[str]]:
    path = SPRITES_DIR / nom
    if not path.is_file():
        return "MANQUANT", ["manquant"]
    erreurs: list[str] = []
    img = Image.open(path)
    img.load()
    couleurs = verifier_alpha_binaire_et_couleurs(img, nom, erreurs)
    w, h = img.size
    if h < 42:
        erreurs.append(f"hauteur {h} < 42 px (largeur but 3 m = 42 px)")
    if erreurs:
        return "ÉCHEC", erreurs
    return "OK", [f"{w}x{h} ({len(couleurs)} couleurs)"]


def verifier_stade_fond() -> tuple[str, list[str]]:
    path = SPRITES_DIR / "stade_fond.png"
    if not path.is_file():
        return "MANQUANT", ["manquant"]
    erreurs: list[str] = []
    img = Image.open(path)
    img.load()
    if img.size != (640, 360):
        erreurs.append(f"taille {img.size[0]}x{img.size[1]} != 640x360")
        return "ÉCHEC", erreurs
    if img.mode == "RGBA" and any(a < 255 for (_, _, _, a) in lire_pixels(img)):
        erreurs.append("pixels transparents détectés dans stade_fond.png")
    rgb = img.convert("RGB")
    couleurs = set(lire_pixels(rgb))
    if len(couleurs) > 32:
        erreurs.append(f"{len(couleurs)} couleurs > 32")
    zone_terrain = rgb.crop((40, 60, 600, 340))
    couleurs_zone = set(lire_pixels(zone_terrain))
    if len(couleurs_zone) != 1:
        erreurs.append(f"zone terrain x 40..600 y 60..340 non unie ({len(couleurs_zone)} couleurs)")
    else:
        zr, zg, zb = next(iter(couleurs_zone))
        if not (zg > zr and zg > zb):
            erreurs.append(f"zone terrain non verte {(zr, zg, zb)}")
    if erreurs:
        return "ÉCHEC", erreurs
    return "OK", [f"640x360 opaque ({len(couleurs)} couleurs)"]


def verifier_apercu() -> tuple[str, list[str]]:
    if not APERCU_PATH.is_file():
        return "MANQUANT", ["manquant"]
    img = Image.open(APERCU_PATH)
    img.load()
    if img.size != (1280, 720):
        return "ÉCHEC", [f"taille {img.size[0]}x{img.size[1]} != 1280x720"]
    if img.mode == "RGBA" and any(a < 255 for (_, _, _, a) in lire_pixels(img)):
        return "ÉCHEC", ["pixels transparents détectés dans apercu_3-4.png"]
    return "OK", ["1280x720 opaque"]


def main() -> int:
    controles: list[tuple[str, tuple[str, list[str]]]] = [
        ("joueurs (5 fichiers)", verifier_groupe_calques("joueur", 96, 216, 24, 24, 4, 9, GRILLE_JOUEUR, (12, 22))),
        ("gardiens (5 fichiers)", verifier_groupe_calques("gardien", 128, 320, 32, 32, 4, 10, GRILLE_GARDIEN, (16, 29))),
        ("ballon.png", verifier_ballon()),
        ("ombre_ballon.png", verifier_ombre("ombre_ballon.png", 8, 4)),
        ("ombre_joueur.png", verifier_ombre("ombre_joueur.png", 16, 6)),
        ("terrain.png", verifier_terrain()),
        ("but_gauche.png", verifier_but("but_gauche.png")),
        ("but_droit.png", verifier_but("but_droit.png")),
        ("stade_fond.png", verifier_stade_fond()),
        ("apercu_3-4.png", verifier_apercu()),
    ]

    nb_ok = 0
    nb_manquants = 0
    nb_echecs = 0

    for label, (statut, details) in controles:
        if statut == "OK":
            nb_ok += 1
        elif statut == "MANQUANT":
            nb_manquants += 1
        else:
            nb_echecs += 1
        print(f"[{statut}] {label} : {' | '.join(details)}")

    print(f"\nBilan : {nb_ok} OK, {nb_manquants} manquant(s), {nb_echecs} échec(s).")
    return 0 if (nb_manquants == 0 and nb_echecs == 0) else 1


if __name__ == "__main__":
    raise SystemExit(main())
