#!/usr/bin/env python3
"""Construit les spritesheets HD 64x64 style Blue Lock à partir des 3 planches brutes Nano Banana.

Pipeline :
1. Suppression du fond vert chroma-key (#00FF00) + nettoyage des franges vertes (alpha strict 0/255)
2. Découpage automatique des 4 poses par projection horizontale
3. Mise à l'échelle cohérente (Image.Resampling.NEAREST) dans des cases 64x64 (point d'appui (32, 58))
4. Séparation stricte en 3 calques sans chevauchement (corps / maillot gris / short gris)
5. Génération de 3 variantes de peau & coiffure (corps_1..3) à silhouette identique
6. Export dans assets/sprites/ :
   - joueur_hd_{corps_1..3,maillot,short}.png  (256x320 : 4x5 frames 64x64)
   - gardien_hd_{corps_1..3,maillot,short}.png (256x384 : 4x6 frames 64x64)

Usage :
    python3 tools/construire_sprites_hd.py
"""

from __future__ import annotations

from collections import deque
import colorsys
from pathlib import Path
import sys

from PIL import Image

RGB = tuple[int, int, int]
RGBA = tuple[int, int, int, int]

RAW_HD_DIR = Path("assets/raw/hd")
SPRITES_DIR = Path("assets/sprites")

FRAME_SIZE = 64
ANCHOR_X = 32
ANCHOR_Y = 58


def _get_pixels(img: Image.Image) -> list:
    if hasattr(img, "get_flattened_data"):
        return list(img.get_flattened_data())
    return list(img.getdata())


def _est_vert_fond(r: int, g: int, b: int) -> bool:
    return g >= 115 and g > r + 35 and g > b + 35


def detourer_vert(img: Image.Image) -> Image.Image:
    """Supprime le fond vert #00FF00 par BFS + chroma-key intérieur + défrangeage propre."""
    rgba = img.convert("RGBA")
    w, h = rgba.size
    pix: list[RGBA] = _get_pixels(rgba)
    visited = bytearray(w * h)
    q: deque[int] = deque()

    def try_push(idx: int) -> None:
        if not visited[idx]:
            r, g, b, _ = pix[idx]
            if _est_vert_fond(r, g, b):
                visited[idx] = 1
                q.append(idx)

    for x in range(w):
        try_push(x)
        try_push((h - 1) * w + x)
    for y in range(1, h - 1):
        try_push(y * w)
        try_push(y * w + (w - 1))

    while q:
        idx = q.popleft()
        pix[idx] = (0, 0, 0, 0)
        x = idx % w
        y = idx // w
        if x > 0:
            try_push(idx - 1)
        if x + 1 < w:
            try_push(idx + 1)
        if y > 0:
            try_push(idx - w)
        if y + 1 < h:
            try_push(idx + w)

    # Chroma-key intérieur (trous fermés entre bras/jambes)
    for idx, (r, g, b, a) in enumerate(pix):
        if a > 0 and g >= 120 and g > r + 42 and g > b + 42:
            pix[idx] = (0, 0, 0, 0)

    # Défrangeage vert sur 2 passes le long des bordures
    for _ in range(2):
        to_clear: list[int] = []
        to_despill: list[tuple[int, RGBA]] = []
        for y in range(h):
            row = y * w
            for x in range(w):
                idx = row + x
                r, g, b, a = pix[idx]
                if a == 0:
                    continue
                has_trans = False
                for dy in (-1, 0, 1):
                    ny = y + dy
                    if 0 <= ny < h:
                        nrow = ny * w
                        for dx in (-1, 0, 1):
                            if dx == 0 and dy == 0:
                                continue
                            nx = x + dx
                            if 0 <= nx < w and pix[nrow + nx][3] == 0:
                                has_trans = True
                                break
                    if has_trans:
                        break
                if not has_trans:
                    continue
                if g > max(r, b) + 14:
                    if g > 105 and max(r, b) < 95:
                        to_clear.append(idx)
                    else:
                        # Retire la composante verte parasite tout en gardant le contour sombre
                        ng = min(g, max(r, b))
                        to_despill.append((idx, (r, ng, b, 255)))
        for idx in to_clear:
            pix[idx] = (0, 0, 0, 0)
        for idx, rgba_px in to_despill:
            pix[idx] = rgba_px

    # Binarisation stricte alpha 0 / 255
    for idx, (r, g, b, a) in enumerate(pix):
        pix[idx] = (r, g, b, 255) if a >= 128 else (0, 0, 0, 0)

    out = Image.new("RGBA", (w, h))
    out.putdata(pix)
    return out


def decouper_4_poses(img: Image.Image) -> list[Image.Image]:
    """Isole 4 personnages horizontaux par projection des colonnes non vides."""
    w, h = img.size
    pix = _get_pixels(img)
    col_active = [False] * w
    for x in range(w):
        for y in range(h):
            if pix[y * w + x][3] > 0:
                col_active[x] = True
                break

    segments: list[tuple[int, int]] = []
    in_seg = False
    start = 0
    for x, active in enumerate(col_active):
        if active and not in_seg:
            in_seg = True
            start = x
        elif not active and in_seg:
            in_seg = False
            segments.append((start, x))
    if in_seg:
        segments.append((start, w))

    # Ignore les micro-poussières (< 6 px de large)
    segments = [(a, b) for (a, b) in segments if b - a >= 6]

    # Fusionne les petits écarts tant qu'il y a plus de 4 segments
    while len(segments) > 4:
        best_i = min(range(len(segments) - 1), key=lambda i: segments[i + 1][0] - segments[i][1])
        segments[best_i] = (segments[best_i][0], segments[best_i + 1][1])
        segments.pop(best_i + 1)

    if len(segments) != 4:
        # Repli en 4 tranches égales si la projection n'a pas isolé 4 blocs
        sw = w // 4
        segments = [(i * sw, (i + 1) * sw if i < 3 else w) for i in range(4)]

    poses: list[Image.Image] = []
    for x0, x1 in segments:
        bande = img.crop((x0, 0, x1, h))
        bbox = bande.getbbox()
        poses.append(bande.crop(bbox) if bbox is not None else bande)
    return poses


def cadrer_pose(
    pose: Image.Image,
    scale: float,
    anchor_y: int = ANCHOR_Y,
    shift_x: int = 0,
    shift_y: int = 0,
) -> Image.Image:
    """Redimensionne la pose en NEAREST et l'ancre en (ANCHOR_X, anchor_y) dans 64x64."""
    pw, ph = pose.size
    eff_scale = min(scale, 60.0 / max(1, pw), 60.0 / max(1, ph))
    nw = max(1, round(pw * eff_scale))
    nh = max(1, round(ph * eff_scale))
    resized = pose.resize((nw, nh), Image.Resampling.NEAREST)

    canvas = Image.new("RGBA", (FRAME_SIZE, FRAME_SIZE), (0, 0, 0, 0))
    ox = ANCHOR_X - nw // 2 + shift_x
    oy = anchor_y - nh + shift_y
    canvas.paste(resized, (ox, oy))

    # Supprime toutes les micro-composantes isolées (< 12 pixels 8-connexes)
    pix = _get_pixels(canvas)
    cleaned = list(pix)
    visited_cc = bytearray(FRAME_SIZE * FRAME_SIZE)
    for y in range(FRAME_SIZE):
        for x in range(FRAME_SIZE):
            start = y * FRAME_SIZE + x
            if pix[start][3] == 0 or visited_cc[start]:
                continue
            comp: list[int] = []
            q_cc: deque[int] = deque([start])
            visited_cc[start] = 1
            while q_cc:
                cur = q_cc.popleft()
                comp.append(cur)
                cx, cy = cur % FRAME_SIZE, cur // FRAME_SIZE
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        if dx == 0 and dy == 0:
                            continue
                        nx, ny = cx + dx, cy + dy
                        if 0 <= nx < FRAME_SIZE and 0 <= ny < FRAME_SIZE:
                            ni = ny * FRAME_SIZE + nx
                            if not visited_cc[ni] and pix[ni][3] > 0:
                                visited_cc[ni] = 1
                                q_cc.append(ni)
            if len(comp) < 12:
                for idx_c in comp:
                    cleaned[idx_c] = (0, 0, 0, 0)
    canvas.putdata(cleaned)
    return canvas


def variante_respiration(frame: Image.Image) -> Image.Image:
    """Légère respiration 1 px vers le bas sur la moitié supérieure (pieds ancrés)."""
    out = Image.new("RGBA", frame.size, (0, 0, 0, 0))
    pix_in = _get_pixels(frame)
    pix_out = [(0, 0, 0, 0)] * (FRAME_SIZE * FRAME_SIZE)
    for y in range(FRAME_SIZE):
        for x in range(FRAME_SIZE):
            px = pix_in[y * FRAME_SIZE + x]
            if px[3] == 0:
                continue
            ny = y + 1 if y < 44 else y
            if ny < FRAME_SIZE:
                pix_out[ny * FRAME_SIZE + x] = px
    out.putdata(pix_out)
    return out


def decaler_frame(frame: Image.Image, dx: int, dy: int) -> Image.Image:
    out = Image.new("RGBA", frame.size, (0, 0, 0, 0))
    out.paste(frame, (dx, dy))
    return out


def separer_frame_calques(frame: Image.Image) -> tuple[Image.Image, Image.Image, Image.Image]:
    """Sépare une frame 64x64 en (corps, maillot_gris, short_gris) sans aucun chevauchement."""
    pix = _get_pixels(frame)
    corps_px: list[RGBA] = []
    maillot_px: list[RGBA] = []
    short_px: list[RGBA] = []

    for r, g, b, a in pix:
        if a < 128:
            corps_px.append((0, 0, 0, 0))
            maillot_px.append((0, 0, 0, 0))
            short_px.append((0, 0, 0, 0))
            continue

        h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
        h_deg = h * 360.0

        # Maillot rouge pur (#FF0000 / #990000) -> gris clair lumineux [165..255]
        if (h_deg <= 14.0 or h_deg >= 338.0) and s >= 0.58 and v >= 0.22 and r >= g + 50 and r >= b + 50:
            gray = max(165, min(255, round(160 + 95 * v)))
            corps_px.append((0, 0, 0, 0))
            maillot_px.append((gray, gray, gray, 255))
            short_px.append((0, 0, 0, 0))
        # Short bleu pur (#0000FF / #000099) -> gris clair lumineux [165..255]
        elif 195.0 <= h_deg <= 262.0 and s >= 0.58 and v >= 0.20 and b >= r + 55 and b >= g + 45:
            gray = max(165, min(255, round(160 + 95 * v)))
            corps_px.append((0, 0, 0, 0))
            maillot_px.append((0, 0, 0, 0))
            short_px.append((gray, gray, gray, 255))
        else:
            corps_px.append((r, g, b, 255))
            maillot_px.append((0, 0, 0, 0))
            short_px.append((0, 0, 0, 0))

    c_img = Image.new("RGBA", frame.size)
    c_img.putdata(corps_px)
    m_img = Image.new("RGBA", frame.size)
    m_img.putdata(maillot_px)
    s_img = Image.new("RGBA", frame.size)
    s_img.putdata(short_px)
    return c_img, m_img, s_img


def appliquer_variante_corps(corps_base: Image.Image, variante: int) -> Image.Image:
    """Produit les variantes de peau & coiffure (variante 1 = origine, 2 = mate/châtain, 3 = foncée/noir)."""
    if variante == 1:
        return corps_base.copy()

    pix_in = _get_pixels(corps_base)
    pix_out: list[RGBA] = []
    for r, g, b, a in pix_in:
        if a == 0:
            pix_out.append((0, 0, 0, 0))
            continue
        h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
        h_deg = h * 360.0

        est_peau = 12.0 <= h_deg <= 38.0 and 0.20 <= s <= 0.68 and v >= 0.48 and r > g and g >= b
        est_cheveux_teintes = 185.0 <= h_deg <= 245.0 and 0.14 <= v <= 0.46 and s <= 0.55

        if variante == 2:
            if est_peau:
                nr = max(0, min(255, round(r * 0.84)))
                ng = max(0, min(255, round(g * 0.76)))
                nb = max(0, min(255, round(b * 0.68)))
                pix_out.append((nr, ng, nb, 255))
            elif est_cheveux_teintes:
                t = max(0.35, min(1.0, v / 0.35))
                pix_out.append((round(115 * t), round(72 * t), round(46 * t), 255))
            else:
                pix_out.append((r, g, b, 255))
        else:  # variante 3 : peau foncée chaude + cheveux noir profond
            if est_peau:
                nr = max(0, min(255, round(r * 0.56)))
                ng = max(0, min(255, round(g * 0.44)))
                nb = max(0, min(255, round(b * 0.36)))
                pix_out.append((nr, ng, nb, 255))
            elif est_cheveux_teintes:
                t = max(0.35, min(1.0, v / 0.35))
                pix_out.append((round(38 * t), round(34 * t), round(34 * t), 255))
            else:
                pix_out.append((r, g, b, 255))

    out = Image.new("RGBA", corps_base.size)
    out.putdata(pix_out)
    return out


def assembler_planche(frames_par_ligne: list[list[Image.Image]]) -> Image.Image:
    """Assemble des lignes de frames 64x64 sur une grille 4 colonnes."""
    rows = len(frames_par_ligne)
    cols = 4
    sheet = Image.new("RGBA", (cols * FRAME_SIZE, rows * FRAME_SIZE), (0, 0, 0, 0))
    for r, row_frames in enumerate(frames_par_ligne):
        for c, f in enumerate(row_frames[:cols]):
            sheet.paste(f, (c * FRAME_SIZE, r * FRAME_SIZE))
    return sheet


def traiter_personnage(
    nom_prefixe: str,
    lignes_frames: list[list[Image.Image]],
) -> None:
    """Sépare chaque frame en corps/maillot/short, génère 3 variantes et sauvegarde."""
    lignes_corps: list[list[Image.Image]] = []
    lignes_maillot: list[list[Image.Image]] = []
    lignes_short: list[list[Image.Image]] = []

    for row in lignes_frames:
        rc, rm, rs = [], [], []
        for f in row:
            c_img, m_img, s_img = separer_frame_calques(f)
            rc.append(c_img)
            rm.append(m_img)
            rs.append(s_img)
        lignes_corps.append(rc)
        lignes_maillot.append(rm)
        lignes_short.append(rs)

    corps_1 = assembler_planche(lignes_corps)
    maillot = assembler_planche(lignes_maillot)
    short = assembler_planche(lignes_short)

    SPRITES_DIR.mkdir(parents=True, exist_ok=True)
    for var in (1, 2, 3):
        appliquer_variante_corps(corps_1, var).save(SPRITES_DIR / f"{nom_prefixe}_corps_{var}.png", "PNG")
    maillot.save(SPRITES_DIR / f"{nom_prefixe}_maillot.png", "PNG")
    short.save(SPRITES_DIR / f"{nom_prefixe}_short.png", "PNG")


def main() -> int:
    run_raw_p = RAW_HD_DIR / "player_run_raw.png"
    act_raw_p = RAW_HD_DIR / "player_actions_raw.png"
    gk_raw_p = RAW_HD_DIR / "gk_raw.png"

    for p in (run_raw_p, act_raw_p, gk_raw_p):
        if not p.is_file():
            print(f"[ERREUR] Fichier brut manquant : {p}", file=sys.stderr)
            return 1

    run_poses = decouper_4_poses(detourer_vert(Image.open(run_raw_p)))
    act_poses = decouper_4_poses(detourer_vert(Image.open(act_raw_p)))
    gk_poses = decouper_4_poses(detourer_vert(Image.open(gk_raw_p)))

    # Échelle commune calculée sur les poses debout/course (~50 px de haut dans 64x64)
    h_ref = max(max(p.height for p in run_poses), act_poses[0].height)
    scale_player = 50.0 / max(1, h_ref)

    run_f = [cadrer_pose(p, scale_player) for p in run_poses]
    idle_0 = cadrer_pose(act_poses[0], scale_player)
    idle_1 = variante_respiration(idle_0)
    kick_0 = cadrer_pose(act_poses[1], scale_player)
    kick_1 = cadrer_pose(act_poses[2], scale_player)
    kick_2 = run_f[1]
    tackle_0 = cadrer_pose(act_poses[3], scale_player, anchor_y=ANCHOR_Y)
    tackle_1 = decaler_frame(tackle_0, 2, 0)
    dash_0 = decaler_frame(run_f[0], 2, 0)
    dash_1 = decaler_frame(run_f[2], 2, 0)

    lignes_joueur = [
        [idle_0, idle_1],                # 0: idle (2)
        run_f,                           # 1: run (4)
        [kick_0, kick_1, kick_2],        # 2: kick (3)
        [tackle_0, tackle_1],            # 3: tackle (2)
        [dash_0, dash_1],                # 4: dash (2)
    ]
    traiter_personnage("joueur_hd", lignes_joueur)

    # Gardien : même échelle sur ses poses debout/course
    h_gk_ref = max(gk_poses[0].height, gk_poses[1].height, gk_poses[2].height)
    scale_gk = 50.0 / max(1, h_gk_ref)

    gk_idle_0 = cadrer_pose(gk_poses[0], scale_gk)
    gk_idle_1 = variante_respiration(gk_idle_0)
    gk_run_0 = cadrer_pose(gk_poses[1], scale_gk)
    gk_run_1 = decaler_frame(gk_run_0, 0, -1)
    gk_run_2 = cadrer_pose(gk_poses[0], scale_gk, shift_y=-1)
    gk_run_3 = decaler_frame(gk_run_0, 1, 0)
    gk_kick_0 = gk_idle_0
    gk_kick_1 = cadrer_pose(gk_poses[2], scale_gk)
    gk_kick_2 = gk_run_0
    gk_dive_mid = cadrer_pose(gk_poses[3], scale_gk, anchor_y=52)
    gk_dive_low = decaler_frame(gk_dive_mid, 1, 3)

    lignes_gk = [
        [gk_idle_0, gk_idle_1],                   # 0: idle (2)
        [gk_run_0, gk_run_1, gk_run_2, gk_run_3], # 1: run (4)
        [gk_kick_0, gk_kick_1, gk_kick_2],        # 2: kick (3)
        [gk_dive_low, decaler_frame(gk_dive_low, 2, 0)],  # 3: tackle (2)
        [decaler_frame(gk_run_0, 2, 0), decaler_frame(gk_run_3, 2, 0)],  # 4: dash (2)
        [gk_run_0, gk_dive_mid, gk_dive_low],     # 5: dive (3)
    ]
    traiter_personnage("gardien_hd", lignes_gk)

    print("[OK] Spritesheets HD générées : joueur_hd_* (256x320) et gardien_hd_* (256x384)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
