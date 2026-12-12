#!/usr/bin/env python3
"""Génère les spritesheets 3/4 des joueurs (24x24, 4x9) et gardiens (32x32, 4x10).

Produit dans assets/sprites/ :
- joueur_corps_1.png, joueur_corps_2.png, joueur_corps_3.png (96x216)
- joueur_maillot.png, joueur_short.png (96x216, niveaux de gris clairs)
- gardien_corps_1.png, gardien_corps_2.png, gardien_corps_3.png (128x320)
- gardien_maillot.png, gardien_short.png (128x320, niveaux de gris clairs)

Conventions (docs/direction_visuelle.md) :
- Point d'appui : (12, 22) pour joueur, (16, 29) pour gardien
- Aucun chevauchement entre corps / maillot / short ; union = silhouette identique pour corps_1..3
- Alpha strict {0, 255}, <= 32 couleurs opaques par fichier

Usage :
    python3 tools/generer_personnages.py
"""

from __future__ import annotations

from pathlib import Path
from PIL import Image

RGBA = tuple[int, int, int, int]

SPRITES_DIR = Path("assets/sprites")
TRANSPARENT: RGBA = (0, 0, 0, 0)

# Niveaux de gris clairs pour maillot et short (teintés via modulate dans Godot)
MAILLOT_TONS: dict[str, RGBA] = {
    "R": (255, 255, 255, 255),
    "r": (222, 222, 222, 255),
    "q": (186, 186, 186, 255),
}

SHORT_TONS: dict[str, RGBA] = {
    "B": (255, 255, 255, 255),
    "b": (222, 222, 222, 255),
    "p": (186, 186, 186, 255),
}

# 3 variantes de corps (peau + coiffure), silhouette rigoureusement identique
VARIANTES_CORPS: tuple[dict[str, RGBA], ...] = (
    {
        # Variante 1 : peau brun chaud moyen, cheveux noirs courts
        "#": (20, 22, 28, 255),
        "h": (28, 30, 40, 255),
        "H": (48, 52, 66, 255),
        "c": (48, 52, 66, 255),      # variation capillaire dans la masse
        "f": (196, 128, 76, 255),    # peau du front
        "b": (196, 128, 76, 255),    # menton (= peau sur variante 1)
        "S": (196, 128, 76, 255),
        "s": (162, 98, 54, 255),
        "d": (124, 70, 36, 255),
        "e": (244, 244, 236, 255),
        "E": (20, 22, 28, 255),
        "w": (244, 244, 232, 255),
        "g": (190, 198, 210, 255),
        "k": (40, 42, 52, 255),
        "K": (72, 76, 90, 255),
        "G": (246, 248, 242, 255),
        "W": (206, 214, 224, 255),
        "m": (148, 158, 174, 255),
    },
    {
        # Variante 2 : peau brun foncé, cheveux noirs texturés + fine barbiche
        "#": (18, 18, 24, 255),
        "h": (22, 22, 30, 255),
        "H": (44, 46, 58, 255),
        "c": (22, 22, 30, 255),
        "f": (126, 76, 44, 255),
        "b": (26, 26, 34, 255),      # fine barbiche
        "S": (126, 76, 44, 255),
        "s": (98, 56, 32, 255),
        "d": (70, 38, 20, 255),
        "e": (244, 244, 236, 255),
        "E": (18, 18, 24, 255),
        "w": (244, 244, 232, 255),
        "g": (190, 198, 210, 255),
        "k": (36, 38, 48, 255),
        "K": (66, 70, 84, 255),
        "G": (246, 248, 242, 255),
        "W": (206, 214, 224, 255),
        "m": (148, 158, 174, 255),
    },
    {
        # Variante 3 : peau dorée / claire, cheveux châtain foncé
        "#": (22, 20, 24, 255),
        "h": (62, 38, 24, 255),
        "H": (96, 62, 38, 255),
        "c": (96, 62, 38, 255),
        "f": (226, 172, 128, 255),
        "b": (226, 172, 128, 255),
        "S": (226, 172, 128, 255),
        "s": (194, 138, 94, 255),
        "d": (152, 100, 62, 255),
        "e": (246, 246, 240, 255),
        "E": (22, 20, 24, 255),
        "w": (244, 244, 232, 255),
        "g": (190, 198, 210, 255),
        "k": (42, 44, 54, 255),
        "K": (76, 80, 94, 255),
        "G": (246, 248, 242, 255),
        "W": (206, 214, 224, 255),
        "m": (148, 158, 174, 255),
    },
)


def _pad_frame(rows: list[str], w: int, h: int, anchor_x: int, anchor_y: int, sprite_cx: int) -> list[str]:
    """Place un bloc ASCII centré horizontalement sur sprite_cx et posé sur anchor_y."""
    sh = len(rows)
    top_y = anchor_y - sh + 1
    left_x = anchor_x - sprite_cx
    canvas = [["."] * w for _ in range(h)]
    for ry, line in enumerate(rows):
        y = top_y + ry
        if not (0 <= y < h):
            continue
        for rx, ch in enumerate(line):
            x = left_x + rx
            if 0 <= x < w and ch != ".":
                canvas[y][x] = ch
    return ["".join(r) for r in canvas]


def _snap_to_bottom(rows: list[str]) -> list[str]:
    """Aligne la ligne la plus basse non vide sur la dernière ligne du bloc (pieds posés sur anchor_y)."""
    w = len(rows[0])
    last_non_empty = -1
    for i, r in enumerate(rows):
        if any(ch != "." for ch in r):
            last_non_empty = i
    if last_non_empty == -1 or last_non_empty == len(rows) - 1:
        return list(rows)
    shift = len(rows) - 1 - last_non_empty
    return ["." * w] * shift + rows[: last_non_empty + 1]


# =============================================================================
# JOUEUR DE CHAMP (base 15x21, centre sprite_cx=7 -> x=12 dans 24x24, bas y=22)
# Remarque : les codes maillot sont R/r/q et short U/u/p (pour ne pas entrer en
# conflit avec "b" = barbiche ou "s" = peau dans la table VARIANTES_CORPS).
# =============================================================================

J_FACE_REPOS_0 = [
    ".....#####.....",
    "....#HcHcH#....",
    "...#Hhhhhhh#...",
    "...#hffSffh#...",
    "...#SfSsSfS#...",
    "...#SeEsSeS#...",
    "...#SSSSSSS#...",
    "....#SSbSS#....",
    ".....#ddd#.....",
    "..###rRRRrr###.",
    ".#RRRrrrrrRRR#.",
    ".#rRRRRRRRRRr#.",
    ".#s#rRRRRRr#s#.",
    ".#S#rRRRRRr#S#.",
    ".#d#uUUUUUu#d#.",
    "....#UUuUU#....",
    "....#Uu#uU#....",
    "....#ss#ss#....",
    "....#ww#ww#....",
    "...#kk#.#kk#...",
    "...###...###...",
]

J_FACE_REPOS_1 = [
    "...............",
    ".....#####.....",
    "....#HcHcH#....",
    "...#Hhhhhhh#...",
    "...#hffSffh#...",
    "...#SfSsSfS#...",
    "...#SeEsSeS#...",
    "...#SSSSSSS#...",
    "....#SSbSS#....",
    "..###ddddd###..",
    ".#RRRrrrrrRRR#.",
    ".#rRRRRRRRRRr#.",
    ".#s#rRRRRRr#s#.",
    ".#S#rRRRRRr#S#.",
    ".#d#uUUUUUu#d#.",
    "....#UUuUU#....",
    "....#Uu#uU#....",
    "....#ss#ss#....",
    "....#ww#ww#....",
    "...#kk#.#kk#...",
    "...###...###...",
]

J_DOS_REPOS_0 = [
    ".....#####.....",
    "....#HcHcH#....",
    "...#Hhhhhhh#...",
    "...#hhhhhhh#...",
    "...#hhhhhhh#...",
    "...#hhhhhhh#...",
    "...#shhhhh#....",
    "....#hhhhh#....",
    ".....#ddd#.....",
    "..###RRRRRR###.",
    ".#RRRRRRRRRRR#.",
    ".#rRRRRRRRRRr#.",
    ".#s#rRRRRRr#s#.",
    ".#S#rRRRRRr#S#.",
    ".#d#uUUUUUu#d#.",
    "....#UUuUU#....",
    "....#Uu#uU#....",
    "....#ss#ss#....",
    "....#ww#ww#....",
    "...#kk#.#kk#...",
    "...###...###...",
]

J_DOS_REPOS_1 = [
    "...............",
    ".....#####.....",
    "....#HcHcH#....",
    "...#Hhhhhhh#...",
    "...#hhhhhhh#...",
    "...#hhhhhhh#...",
    "...#shhhhh#....",
    "....#hhhhh#....",
    ".....#ddd#.....",
    "..###RRRRRR###.",
    ".#RRRRRRRRRRR#.",
    ".#rRRRRRRRRRr#.",
    ".#s#rRRRRRr#s#.",
    ".#S#rRRRRRr#S#.",
    ".#d#uUUUUUu#d#.",
    "....#UUuUU#....",
    "....#Uu#uU#....",
    "....#ss#ss#....",
    "....#ww#ww#....",
    "...#kk#.#kk#...",
    "...###...###...",
]

J_PROFIL_REPOS_0 = [
    ".....####......",
    "....#HcHc#.....",
    "...#Hhhhhh#....",
    "...#hhhfSS#....",
    "...#hhhSSES#...",
    "...#hshSSSS#...",
    "....#hsSSb#....",
    ".....#ddd#.....",
    "....#rRRR#.....",
    "...#RRRRRR#....",
    "...#RRrRRR#....",
    "...#sSrRRR#....",
    "...#SsrRRR#....",
    "...#dsuUUU#....",
    "....#UUUUu#....",
    "....#uUUuu#....",
    ".....#ss#......",
    ".....#ww#......",
    ".....#gg#......",
    ".....#kkK#.....",
    ".....####......",
]

J_PROFIL_REPOS_1 = [
    "...............",
    ".....####......",
    "....#HcHc#.....",
    "...#Hhhhhh#....",
    "...#hhhfSS#....",
    "...#hhhSSES#...",
    "...#hshSSSS#...",
    "....#hsSSb#....",
    "....#dddd#.....",
    "...#RRRRRR#....",
    "...#RRrRRR#....",
    "...#sSrRRR#....",
    "...#SsrRRR#....",
    "...#dsuUUU#....",
    "....#UUUUu#....",
    "....#uUUuu#....",
    ".....#ss#......",
    ".....#ww#......",
    ".....#gg#......",
    ".....#kkK#.....",
    ".....####......",
]

# Course FACE (4 frames : jambe G levée, posé, jambe D levée, posé)
J_FACE_COURSE_0 = _snap_to_bottom([
    ".....#####.....",
    "....#HcHcH#....",
    "...#Hhhhhhh#...",
    "...#hffSffh#...",
    "...#SfSsSfS#...",
    "...#SeEsSeS#...",
    "...#SSSSSSS#...",
    "....#SSbSS#....",
    "..###ddddd###..",
    ".#s#rRRRRRr###.",
    ".#S#RRRRRRR#s#.",
    ".#d#rRRRRRr#S#.",
    "....#rRRRRr#d#.",
    "....#uUUUU#....",
    "...#uU#uU#.....",
    "...#ss.#ww#....",
    "...#ww.#kk#....",
    "...#kk#.###....",
    "...###.........",
    "...............",
    "...............",
])

J_FACE_COURSE_1 = _snap_to_bottom([
    ".....#####.....",
    "....#HcHcH#....",
    "...#Hhhhhhh#...",
    "...#hffSffh#...",
    "...#SfSsSfS#...",
    "...#SeEsSeS#...",
    "...#SSSSSSS#...",
    "....#SSbSS#....",
    ".....#ddd#.....",
    "..###rRRRrr###.",
    ".#RRRrrrrrRRR#.",
    ".#s#RRRRRRR#s#.",
    ".#S#rRRRRRr#S#.",
    "....#uUUUUu#...",
    "....#UUuUU#....",
    "....#Uu#uU#....",
    "....#ss#ss#....",
    "....#ww#ww#....",
    "...#kk#.#kk#...",
    "...###...###...",
    "...............",
])

J_FACE_COURSE_2 = _snap_to_bottom([
    ".....#####.....",
    "....#HcHcH#....",
    "...#Hhhhhhh#...",
    "...#hffSffh#...",
    "...#SfSsSfS#...",
    "...#SeEsSeS#...",
    "...#SSSSSSS#...",
    "....#SSbSS#....",
    "..###ddddd###..",
    ".###rRRRRRr#s#.",
    ".#s#RRRRRRR#S#.",
    ".#S#rRRRRRr#d#.",
    ".#d#rRRRRRr....",
    "....#UUUUu#....",
    ".....#Uu#Uu#...",
    "....#ww#.ss#...",
    "....#kk#.ww#...",
    "....###.#kk#...",
    ".........###...",
    "...............",
    "...............",
])

J_FACE_COURSE_3 = list(J_FACE_COURSE_1)

# Course DOS (4 frames)
J_DOS_COURSE_0 = _snap_to_bottom([
    ".....#####.....",
    "....#HcHcH#....",
    "...#Hhhhhhh#...",
    "...#hhhhhhh#...",
    "...#hhhhhhh#...",
    "...#hhhhhhh#...",
    "...#shhhhh#....",
    "....#hhhhh#....",
    "..###ddddd###..",
    ".#s#RRRRRRR###.",
    ".#S#RRRRRRR#s#.",
    ".#d#rRRRRRr#S#.",
    "....#rRRRRr#d#.",
    "....#uUUUU#....",
    "...#uU#uU#.....",
    "...#ss.#ww#....",
    "...#ww.#kk#....",
    "...#kk#.###....",
    "...###.........",
    "...............",
    "...............",
])

J_DOS_COURSE_1 = _snap_to_bottom([
    ".....#####.....",
    "....#HcHcH#....",
    "...#Hhhhhhh#...",
    "...#hhhhhhh#...",
    "...#hhhhhhh#...",
    "...#hhhhhhh#...",
    "...#shhhhh#....",
    "....#hhhhh#....",
    ".....#ddd#.....",
    "..###RRRRRR###.",
    ".#RRRRRRRRRRR#.",
    ".#s#RRRRRRR#s#.",
    ".#S#rRRRRRr#S#.",
    "....#uUUUUu#...",
    "....#UUuUU#....",
    "....#Uu#uU#....",
    "....#ss#ss#....",
    "....#ww#ww#....",
    "...#kk#.#kk#...",
    "...###...###...",
    "...............",
])

J_DOS_COURSE_2 = _snap_to_bottom([
    ".....#####.....",
    "....#HcHcH#....",
    "...#Hhhhhhh#...",
    "...#hhhhhhh#...",
    "...#hhhhhhh#...",
    "...#hhhhhhh#...",
    "...#shhhhh#....",
    "....#hhhhh#....",
    "..###ddddd###..",
    ".###RRRRRRR#s#.",
    ".#s#RRRRRRR#S#.",
    ".#S#rRRRRRr#d#.",
    ".#d#rRRRRRr....",
    "....#UUUUu#....",
    ".....#Uu#Uu#...",
    "....#ww#.ss#...",
    "....#kk#.ww#...",
    "....###.#kk#...",
    ".........###...",
    "...............",
    "...............",
])

J_DOS_COURSE_3 = list(J_DOS_COURSE_1)

# Course PROFIL DROIT (4 frames ; frame 1 = grand écart utilisé aussi pour le tacle glissé)
J_PROFIL_COURSE_0 = _snap_to_bottom([
    ".....####......",
    "....#HcHc#.....",
    "...#Hhhhhh#....",
    "...#hhhfSS#....",
    "...#hhhSSES#...",
    "...#hshSSSS#...",
    "....#hsSSb#....",
    ".....#ddd#.....",
    "....#rRRR#.....",
    "...#RRRRRR#....",
    "..#s#RrRRR#s#..",
    "..#S#srRRR#S#..",
    "...##UUUUu##...",
    "....#UUuUU#....",
    "...#uU#.#Uu#...",
    "...#ss#.#ss#...",
    "..#ww#...#ww#..",
    "..#kk#...#kkK#.",
    "..###.....####.",
    "...............",
    "...............",
])

J_PROFIL_COURSE_1 = _snap_to_bottom([
    ".....####......",
    "....#HcHc#.....",
    "...#Hhhhhh#....",
    "...#hhhfSS#....",
    "...#hhhSSES#...",
    "...#hshSSSS#...",
    "....#hsSSb#....",
    ".....#ddd#.....",
    "....#rRRR#.....",
    "...#RRRRRR#....",
    ".#Ss#RrRRR#Ss#.",
    ".##.#rRRRR#.##.",
    "....#UUUUUu#...",
    "...#uU#..#Uu#..",
    "...#ss#..#ss#..",
    "..#ww#....#ww#.",
    "..#kk#....#kkK#",
    "..###......####",
    "...............",
    "...............",
    "...............",
])

J_PROFIL_COURSE_2 = _snap_to_bottom([
    ".....####......",
    "....#HcHc#.....",
    "...#Hhhhhh#....",
    "...#hhhfSS#....",
    "...#hhhSSES#...",
    "...#hshSSSS#...",
    "....#hsSSb#....",
    ".....#ddd#.....",
    "....#rRRR#.....",
    "...#RRRRRR#....",
    "...#rRsSRr#....",
    "...#rRsSrr#....",
    "...#dsUUUU#....",
    "....#UUUUu#....",
    "....#uUUuu#....",
    ".....#ss#s#....",
    ".....#ww#w#....",
    "....#kk#.#kk#..",
    "....###...###..",
    "...............",
    "...............",
])

J_PROFIL_COURSE_3 = _snap_to_bottom([
    ".....####......",
    "....#HcHc#.....",
    "...#Hhhhhh#....",
    "...#hhhfSS#....",
    "...#hhhSSES#...",
    "...#hshSSSS#...",
    "....#hsSSb#....",
    ".....#ddd#.....",
    "....#rRRR#.....",
    "...#RRRRRR#....",
    "..#SsRrRRR#Ss#.",
    "..##.rRRRR#.##.",
    "....#UUUUUu#...",
    "...#uU#..#Uu#..",
    "...#ss#..#ss#..",
    "..#ww#....#ww#.",
    "..#kkK....#kk#.",
    "..####.....###.",
    "...............",
    "...............",
    "...............",
])

# Frappe FACE (3 frames : armé, impact, suivi — hauteur constante ~20 px)
J_FACE_FRAPPE_0 = _snap_to_bottom([
    ".....#####.....",
    "....#HcHcH#....",
    "...#Hhhhhhh#...",
    "...#hffSffh#...",
    "...#SfSsSfS#...",
    "...#SeEsSeS#...",
    "...#SSSSSSS#...",
    "....#SSbSS#....",
    ".....#ddd#.....",
    "..###rRRRrr###.",
    ".#s#RRRRRRR#s#.",
    ".#S#rRRRRRr#S#.",
    ".#d#rRRRRRr#d#.",
    "....#uUUUUu#...",
    "....#UUuUU#....",
    "....#Uu#uU#....",
    "....#ss.#ww#...",
    "....#ww.#kk#...",
    "....#kk#.###...",
    "....###........",
    "...............",
])

J_FACE_FRAPPE_1 = _snap_to_bottom([
    ".....#####.....",
    "....#HcHcH#....",
    "...#Hhhhhhh#...",
    "...#hffSffh#...",
    "...#SfSsSfS#...",
    "...#SeEsSeS#...",
    "...#SSSSSSS#...",
    "....#SSbSS#....",
    ".....#ddd#.....",
    "..###rRRRrr###.",
    ".#S#RRRRRRR#s#.",
    ".#s#rRRRRRr#S#.",
    "....#rRRRRr#d#.",
    "....#uUUUUu#...",
    "....#UUuUU#....",
    "....#Uu#uUU#...",
    "....#ss.#ss#...",
    "....#ww.#ww#...",
    "...#kk#..#kk#..",
    "...###....###..",
    "...............",
])

J_FACE_FRAPPE_2 = list(J_FACE_REPOS_0)

# Frappe DOS (3 frames)
J_DOS_FRAPPE_0 = _snap_to_bottom([
    ".....#####.....",
    "....#HcHcH#....",
    "...#Hhhhhhh#...",
    "...#hhhhhhh#...",
    "...#hhhhhhh#...",
    "...#hhhhhhh#...",
    "...#shhhhh#....",
    "....#hhhhh#....",
    ".....#ddd#.....",
    "..###RRRRRR###.",
    ".#s#RRRRRRR#s#.",
    ".#S#RRRRRRR#S#.",
    ".#d#rRRRRRr#d#.",
    "....#uUUUUu#...",
    "....#UUuUU#....",
    "....#Uu#uU#....",
    "....#ss.#ww#...",
    "....#ww.#kk#...",
    "....#kk#.###...",
    "....###........",
    "...............",
])

J_DOS_FRAPPE_1 = _snap_to_bottom([
    ".....#####.....",
    "....#HcHcH#....",
    "...#Hhhhhhh#...",
    "...#hhhhhhh#...",
    "...#hhhhhhh#...",
    "...#hhhhhhh#...",
    "...#shhhhh#....",
    "....#hhhhh#....",
    ".....#ddd#.....",
    "..###RRRRRR###.",
    ".#S#RRRRRRR#s#.",
    ".#s#RRRRRRR#S#.",
    "....#rRRRRr#d#.",
    "....#uUUUUu#...",
    "....#UUuUU#....",
    "....#Uu#uUU#...",
    "....#ss.#ss#...",
    "....#ww.#ww#...",
    "...#kk#..#kk#..",
    "...###....###..",
    "...............",
])

J_DOS_FRAPPE_2 = list(J_DOS_REPOS_0)

# Frappe PROFIL DROIT (3 frames : jambe tirée en arrière, tir en avant, retour)
J_PROFIL_FRAPPE_0 = _snap_to_bottom([
    ".....####......",
    "....#HcHc#.....",
    "...#Hhhhhh#....",
    "...#hhhfSS#....",
    "...#hhhSSES#...",
    "...#hshSSSS#...",
    "....#hsSSb#....",
    ".....#ddd#.....",
    "....#rRRR#.....",
    "...#RRRRRR#....",
    "..#S#rRRRR#....",
    "..#s#rRRRR#....",
    "...#drRRRR#....",
    "....#UUUUu#....",
    "...#uU#uU#.....",
    "..#ss#.#ss#....",
    ".#ww#..#ww#....",
    ".#kk#..#kkK#...",
    ".###....####...",
    "...............",
    "...............",
])

J_PROFIL_FRAPPE_1 = _snap_to_bottom([
    ".....####......",
    "....#HcHc#.....",
    "...#Hhhhhh#....",
    "...#hhhfSS#....",
    "...#hhhSSES#...",
    "...#hshSSSS#...",
    "....#hsSSb#....",
    ".....#ddd#.....",
    "....#rRRR#.....",
    "...#RRRRRR#....",
    ".#s#rRRRRR#....",
    ".#S#rRRRRR#....",
    "...#drRRRR#....",
    "....#UUUUUu#...",
    "....#uU##uU#...",
    "....#ss#.#ss#..",
    "....#ww#..#ww#.",
    "....#kk#..#kkK#",
    "....###....####",
    "...............",
    "...............",
])

J_PROFIL_FRAPPE_2 = list(J_PROFIL_REPOS_0)


JOUEUR_LIGNES: list[list[list[str]]] = [
    [J_FACE_REPOS_0, J_FACE_REPOS_1],
    [J_DOS_REPOS_0, J_DOS_REPOS_1],
    [J_PROFIL_REPOS_0, J_PROFIL_REPOS_1],
    [J_FACE_COURSE_0, J_FACE_COURSE_1, J_FACE_COURSE_2, J_FACE_COURSE_3],
    [J_DOS_COURSE_0, J_DOS_COURSE_1, J_DOS_COURSE_2, J_DOS_COURSE_3],
    [J_PROFIL_COURSE_0, J_PROFIL_COURSE_1, J_PROFIL_COURSE_2, J_PROFIL_COURSE_3],
    [J_FACE_FRAPPE_0, J_FACE_FRAPPE_1, J_FACE_FRAPPE_2],
    [J_DOS_FRAPPE_0, J_DOS_FRAPPE_1, J_DOS_FRAPPE_2],
    [J_PROFIL_FRAPPE_0, J_PROFIL_FRAPPE_1, J_PROFIL_FRAPPE_2],
]


# =============================================================================
# GARDIEN (base 15x21 avec gants blancs G/W/m + plongeon 3 frames sur 32x32, appui (16, 29))
# =============================================================================

def _ajouter_gants(rows: list[str], mode: str) -> list[str]:
    """Dérive les poses du gardien avec gants rembourrés à partir des poses joueur."""
    out = [list(r) for r in rows]
    h = len(out)
    w = len(out[0])
    if mode in ("face", "dos"):
        for y in range(h):
            for x in range(w):
                if out[y][x] in ("S", "s", "d") and (x <= 3 or x >= w - 4) and y >= 9:
                    out[y][x] = "G" if out[y][x] == "S" else "W"
            if y in (13, 14) and out[y][1] == "#":
                out[y][0] = "#"
                out[y][1] = "G"
            if y in (13, 14) and out[y][w - 2] == "#":
                out[y][w - 1] = "#"
                out[y][w - 2] = "G"
    elif mode == "profil":
        for y in range(h):
            for x in range(w):
                if out[y][x] in ("S", "s", "d") and 9 <= y <= 14:
                    out[y][x] = "G" if out[y][x] == "S" else "W"
    return ["".join(r) for r in out]


# Plongeon vers la droite (28x19, 3 étapes distinctes : impulsion -> extension -> allongement maximal)
G_PLONGEON_0 = _snap_to_bottom([
    "............................",
    "..........#####.............",
    ".........#HcHcH#............",
    "........#Hhhhhhh#...........",
    "........#hhhffSS#...........",
    "........#hhhSSES#...........",
    ".........#hsSSbS#...........",
    "........#rRRRRr###..........",
    ".......#RRRRRRRrGG#.........",
    "......#uURRRRRr#WGW#........",
    ".....#UUuRRRRr..#GG#........",
    "....#k#Uu#rRR#...##.........",
    "...#wk#ss.#uU#..............",
    "..#kk#ww#...................",
    "..###kk#....................",
    "....###.....................",
    "............................",
    "............................",
    "............................",
])

G_PLONGEON_1 = _snap_to_bottom([
    "............................",
    "............................",
    "............................",
    "............#####...........",
    "...........#HcHcH#..........",
    "..........#Hhhhhhh#.........",
    "..........#hhhffSS#.........",
    "..........#hhhSSES#.........",
    "...........#hsSSbS#.........",
    "........#rRRRRRRr#s##.......",
    "......#RRRRRRRRRr#GGGW#.....",
    "....#uURRRRRRr#..#WGWW#.....",
    "..#kUUuRRRRr#.....####......",
    ".#wk#uU#uuu#................",
    "#kk#ss#.....................",
    "###ww#......................",
    "..#kk#......................",
    "..###.......................",
    "............................",
])

G_PLONGEON_2 = _snap_to_bottom([
    "............................",
    "............................",
    "............................",
    "............................",
    ".............#####..........",
    "............#HcHcH#.........",
    "...........#Hhhhhhh#........",
    "...........#hhhffSS#........",
    "...........#hhhSSES#........",
    "............#hsSSbS#........",
    ".......#rRRRRRRRRr##s##.....",
    ".....#RRRRRRRRRRRR#GGGGW#...",
    "..#uUURRRRRRrr#...#WGGGGW#..",
    ".#kUUuuRRRRr#......######...",
    "#wk#ss#uuu#.................",
    "#kk#ww#.....................",
    "###kk#......................",
    "..###.......................",
    "............................",
])

GARDIEN_LIGNES: list[list[list[str]]] = [
    [_ajouter_gants(f, "face") for f in JOUEUR_LIGNES[0]],
    [_ajouter_gants(f, "dos") for f in JOUEUR_LIGNES[1]],
    [_ajouter_gants(f, "profil") for f in JOUEUR_LIGNES[2]],
    [_ajouter_gants(f, "face") for f in JOUEUR_LIGNES[3]],
    [_ajouter_gants(f, "dos") for f in JOUEUR_LIGNES[4]],
    [_ajouter_gants(f, "profil") for f in JOUEUR_LIGNES[5]],
    [_ajouter_gants(f, "face") for f in JOUEUR_LIGNES[6]],
    [_ajouter_gants(f, "dos") for f in JOUEUR_LIGNES[7]],
    [_ajouter_gants(f, "profil") for f in JOUEUR_LIGNES[8]],
    [G_PLONGEON_0, G_PLONGEON_1, G_PLONGEON_2],
]

# Remappe les codes de short U/u -> B/b dans SHORT_TONS
SHORT_CODES: dict[str, RGBA] = {
    "U": SHORT_TONS["B"],
    "u": SHORT_TONS["b"],
    "p": SHORT_TONS["p"],
}


def _render_sheet(
    lignes: list[list[list[str]]],
    fw: int,
    fh: int,
    cols: int,
    rows: int,
    ax: int,
    ay: int,
    prefixe: str,
) -> None:
    """Assemble et sauvegarde les 5 PNGs (corps_1..3, maillot, short)."""
    sw, sh = cols * fw, rows * fh
    corps_imgs = [Image.new("RGBA", (sw, sh), TRANSPARENT) for _ in range(3)]
    maillot_img = Image.new("RGBA", (sw, sh), TRANSPARENT)
    short_img = Image.new("RGBA", (sw, sh), TRANSPARENT)

    for r_idx, frames in enumerate(lignes):
        for c_idx, frame in enumerate(frames):
            sprite_cx = len(frame[0]) // 2
            if prefixe == "gardien" and r_idx == 9:
                sprite_cx = 13
            padded = _pad_frame(frame, fw, fh, ax, ay, sprite_cx)

            ox, oy = c_idx * fw, r_idx * fh
            for py, line in enumerate(padded):
                for px, ch in enumerate(line):
                    if ch == ".":
                        continue
                    gx, gy = ox + px, oy + py
                    if ch in MAILLOT_TONS:
                        maillot_img.putpixel((gx, gy), MAILLOT_TONS[ch])
                    elif ch in SHORT_CODES:
                        short_img.putpixel((gx, gy), SHORT_CODES[ch])
                    else:
                        for v_idx, pal in enumerate(VARIANTES_CORPS):
                            corps_imgs[v_idx].putpixel((gx, gy), pal[ch])

    SPRITES_DIR.mkdir(parents=True, exist_ok=True)
    for v_idx, img in enumerate(corps_imgs, start=1):
        img.save(SPRITES_DIR / f"{prefixe}_corps_{v_idx}.png", format="PNG")
    maillot_img.save(SPRITES_DIR / f"{prefixe}_maillot.png", format="PNG")
    short_img.save(SPRITES_DIR / f"{prefixe}_short.png", format="PNG")


def main() -> int:
    _render_sheet(JOUEUR_LIGNES, 24, 24, 4, 9, 12, 22, "joueur")
    _render_sheet(GARDIEN_LIGNES, 32, 32, 4, 10, 16, 29, "gardien")
    print("[OK] Générés : joueur_* (96x216) et gardien_* (128x320)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
