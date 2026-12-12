#!/usr/bin/env python3
"""Pipeline de traitement des sprites pixel art (Python 3.14 + Pillow).

Sous-commandes :
  - sprite : traite un sprite unique (détourage, recadrage, redimensionnement NEAREST, palette)
  - sheet  : traite une planche d'animation horizontale avec échelle commune
  - batch  : exécute la recette standard assets/raw/ -> assets/sprites/
  - verify : vérifie les dimensions, la transparence et la limite de 32 couleurs
"""

from __future__ import annotations

import argparse
from collections import Counter, deque
from pathlib import Path
import sys
from typing import Iterable

from PIL import Image

RGB = tuple[int, int, int]
RGBA = tuple[int, int, int, int]

# Palette maîtresse partagée exacte (32 couleurs)
MASTER_PALETTE_HEX: tuple[str, ...] = (
    # Neutres / contours / lignes / ballon / gants (6)
    "#14181e",
    "#2c3340",
    "#5c6678",
    "#9aa5b8",
    "#d4dae3",
    "#f0f0e8",
    # Pelouse / fond (6)
    "#1b2a1b",
    "#1f4024",
    "#285c2b",
    "#378037",
    "#3f8f3f",
    "#5ca84f",
    # Équipe Rouge (4)
    "#6e141a",
    "#b8252a",
    "#e03c3c",
    "#ff756b",
    # Équipe Bleue (4)
    "#142b66",
    "#1f4ea8",
    "#3378e6",
    "#70b0ff",
    # Gardien Jaune/Or + sarcelle (5)
    "#8c5a12",
    "#d49a1e",
    "#f5ce3e",
    "#fff08a",
    "#22997a",
    # Carnations / cheveux / crampons (7)
    "#3b2214",
    "#4a2e1b",
    "#5c3620",
    "#825030",
    "#ad734b",
    "#d49b72",
    "#f0c49e",
)


def parse_hex_color(value: str) -> RGB:
    """Convertit une couleur hex (#RRGGBB ou RRGGBB) ou R,G,B en tuple RGB."""
    s = value.strip()
    if "," in s:
        parts = [int(p.strip()) for p in s.split(",")]
        if len(parts) != 3 or any(not (0 <= c <= 255) for c in parts):
            raise ValueError(f"Couleur RGB invalide : {value}")
        return (parts[0], parts[1], parts[2])
    if s.startswith("#"):
        s = s[1:]
    if len(s) != 6:
        raise ValueError(f"Couleur hex invalide : {value}")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16))


MASTER_PALETTE: tuple[RGB, ...] = tuple(parse_hex_color(h) for h in MASTER_PALETTE_HEX)

# Spécifications de la recette standard (width, height, frames, transparent)
EXPECTED_SPRITES: dict[str, tuple[int, int, int, bool]] = {
    "player_red_idle.png": (48, 24, 2, True),
    "player_red_run.png": (96, 24, 4, True),
    "player_blue_idle.png": (48, 24, 2, True),
    "player_blue_run.png": (96, 24, 4, True),
    "goalkeeper_idle.png": (48, 24, 2, True),
    "goalkeeper_run.png": (96, 24, 4, True),
    "ball.png": (48, 12, 4, True),
    "pitch.png": (560, 280, 1, False),
    "goal_left.png": (16, 48, 1, True),
    "goal_right.png": (16, 48, 1, True),
}


def parse_size(size_str: str) -> tuple[int, int]:
    """Analyse une taille au format WxH."""
    parts = size_str.lower().strip().split("x")
    if len(parts) != 2:
        raise argparse.ArgumentTypeError(f"Format WxH attendu, reçu : {size_str}")
    try:
        w, h = int(parts[0]), int(parts[1])
    except ValueError as exc:
        raise argparse.ArgumentTypeError(f"Dimensions non entières : {size_str}") from exc
    if w <= 0 or h <= 0:
        raise argparse.ArgumentTypeError(f"Dimensions positives attendues : {size_str}")
    return (w, h)


def color_dist_sq(c1: RGB, c2: RGB) -> int:
    """Distance euclidienne au carré entre deux couleurs RGB."""
    dr = c1[0] - c2[0]
    dg = c1[1] - c2[1]
    db = c1[2] - c2[2]
    return dr * dr + dg * dg + db * db


def _get_pixels(img: Image.Image) -> list:
    """Lit les pixels aplatis sans déclencher l'avertissement de dépréciation Pillow 12+."""
    if hasattr(img, "get_flattened_data"):
        return list(img.get_flattened_data())
    return list(img.getdata())


def detect_corner_bg_color(pixels: list[RGBA], width: int, height: int) -> RGB:
    """Détecte la couleur de fond à partir des quatre coins de l'image."""
    corners: list[RGB] = [
        pixels[0][:3],
        pixels[width - 1][:3],
        pixels[(height - 1) * width][:3],
        pixels[(height - 1) * width + (width - 1)][:3],
    ]
    # Regroupe les coins très proches pour trouver la couleur majoritaire
    counts = Counter(corners)
    most_common_color, count = counts.most_common(1)[0]
    if count >= 2:
        return most_common_color
    # Sinon choisit le coin minimisant la somme des distances aux autres coins
    return min(corners, key=lambda c: sum(color_dist_sq(c, o) for o in corners))


def _is_magenta_fringe(rgb: RGB, bg_is_magenta: bool) -> bool:
    """Détecte les pixels de frange chroma magenta sans toucher les couleurs du jeu."""
    r, g, b = rgb
    chroma_excess = min(r, b) - g
    if bg_is_magenta:
        return chroma_excess >= 25
    return chroma_excess >= 45 and abs(r - b) <= 80


def remove_background(
    img: Image.Image,
    keep_bg: bool = False,
    bg_color: RGB | None = None,
    bg_tolerance: float = 50.0,
    chroma_key: bool = False,
) -> Image.Image:
    """Supprime le fond par flood-fill BFS depuis les bords, nettoie les franges et binarise l'alpha."""
    rgba = img.convert("RGBA")
    width, height = rgba.size
    pixels: list[RGBA] = _get_pixels(rgba)

    if keep_bg:
        cleaned = [(r, g, b, 255) for (r, g, b, _) in pixels]
        out = Image.new("RGBA", (width, height))
        out.putdata(cleaned)
        return out

    # Conserve un détourage existant si l'image contient déjà de la transparence
    already_cutout = any(a < 128 for (_, _, _, a) in pixels)

    detected_bg = bg_color
    if (not already_cutout or chroma_key) and detected_bg is None:
        detected_bg = detect_corner_bg_color(pixels, width, height)

    bg_is_magenta = False
    if detected_bg is not None:
        bg_is_magenta = (min(detected_bg[0], detected_bg[2]) - detected_bg[1]) > 40

    tol_sq = bg_tolerance * bg_tolerance

    if not already_cutout:
        visited = bytearray(width * height)
        queue: deque[int] = deque()

        def try_enqueue(idx: int) -> None:
            if not visited[idx]:
                r, g, b, a = pixels[idx]
                if a < 128 or color_dist_sq((r, g, b), detected_bg) <= tol_sq:
                    visited[idx] = 1
                    queue.append(idx)

        for x in range(width):
            try_enqueue(x)
            try_enqueue((height - 1) * width + x)
        for y in range(1, height - 1):
            try_enqueue(y * width)
            try_enqueue(y * width + (width - 1))

        while queue:
            idx = queue.popleft()
            pixels[idx] = (0, 0, 0, 0)
            x = idx % width
            y = idx // width
            if x > 0:
                try_enqueue(idx - 1)
            if x + 1 < width:
                try_enqueue(idx + 1)
            if y > 0:
                try_enqueue(idx - width)
            if y + 1 < height:
                try_enqueue(idx + width)

    if chroma_key and detected_bg is not None:
        for idx, (r, g, b, a) in enumerate(pixels):
            if a < 128:
                continue
            rgb = (r, g, b)
            if color_dist_sq(rgb, detected_bg) <= tol_sq or _is_magenta_fringe(rgb, bg_is_magenta):
                pixels[idx] = (0, 0, 0, 0)

    # Binarisation nette de l'alpha avant le nettoyage des franges
    for idx, (r, g, b, a) in enumerate(pixels):
        if a >= 128:
            pixels[idx] = (r, g, b, 255)
        else:
            pixels[idx] = (0, 0, 0, 0)

    # Nettoyage en 2 passes des pixels de frange adjacents aux pixels transparents
    fringe_tol_sq = (bg_tolerance * 1.4) ** 2

    for _ in range(2):
        to_clear: list[int] = []
        for y in range(height):
            row_off = y * width
            for x in range(width):
                idx = row_off + x
                r, g, b, a = pixels[idx]
                if a == 0:
                    continue
                # Vérifie si un voisin 8-connexe est transparent
                has_trans_neighbor = False
                for dy in (-1, 0, 1):
                    ny = y + dy
                    if ny < 0 or ny >= height:
                        continue
                    nrow = ny * width
                    for dx in (-1, 0, 1):
                        if dx == 0 and dy == 0:
                            continue
                        nx = x + dx
                        if 0 <= nx < width and pixels[nrow + nx][3] == 0:
                            has_trans_neighbor = True
                            break
                    if has_trans_neighbor:
                        break

                if not has_trans_neighbor:
                    continue

                rgb = (r, g, b)
                if _is_magenta_fringe(rgb, bg_is_magenta):
                    to_clear.append(idx)
                elif (
                    not already_cutout
                    and detected_bg is not None
                    and bg_is_magenta
                    and color_dist_sq(rgb, detected_bg) <= fringe_tol_sq
                ):
                    to_clear.append(idx)

        if not to_clear:
            break
        for idx in to_clear:
            pixels[idx] = (0, 0, 0, 0)

    out = Image.new("RGBA", (width, height))
    out.putdata(pixels)
    return out


def extract_auto_palette(images: Iterable[Image.Image], num_colors: int) -> tuple[RGB, ...]:
    """Calcule une palette automatique de 16..32 couleurs à partir des pixels opaques."""
    if not (16 <= num_colors <= 32):
        raise ValueError(f"--colors doit être compris entre 16 et 32, reçu : {num_colors}")

    opaque_rgb: list[RGB] = []
    for img in images:
        for r, g, b, a in _get_pixels(img.convert("RGBA")):
            if a >= 128:
                opaque_rgb.append((r, g, b))

    if not opaque_rgb:
        return (MASTER_PALETTE[0],)

    unique_rgb = list(dict.fromkeys(opaque_rgb))
    if len(unique_rgb) <= num_colors:
        return tuple(unique_rgb)

    strip = Image.new("RGB", (len(opaque_rgb), 1))
    strip.putdata(opaque_rgb)
    quantized = strip.quantize(
        colors=num_colors,
        method=Image.Quantize.MEDIANCUT,
        dither=Image.Dither.NONE,
    )
    raw_palette = quantized.getpalette() or []
    used_indices = sorted(set(_get_pixels(quantized)))
    palette: list[RGB] = []
    for idx in used_indices:
        base = idx * 3
        if base + 2 < len(raw_palette):
            palette.append((raw_palette[base], raw_palette[base + 1], raw_palette[base + 2]))
    return tuple(palette) if palette else (MASTER_PALETTE[0],)


def quantize_to_palette(img: Image.Image, palette: tuple[RGB, ...], keep_bg: bool = False) -> Image.Image:
    """Quantifie chaque pixel opaque sur la couleur la plus proche en distance euclidienne RGB (sans tramage)."""
    rgba = img.convert("RGBA")
    pixels: list[RGBA] = _get_pixels(rgba)
    cache: dict[RGB, RGB] = {}

    def nearest_color(rgb: RGB) -> RGB:
        cached = cache.get(rgb)
        if cached is not None:
            return cached
        best = min(palette, key=lambda p: color_dist_sq(rgb, p))
        cache[rgb] = best
        return best

    if keep_bg:
        out_rgb = Image.new("RGB", rgba.size)
        out_rgb.putdata([nearest_color((r, g, b)) for (r, g, b, _) in pixels])
        return out_rgb

    out_rgba_data: list[RGBA] = []
    for r, g, b, a in pixels:
        if a >= 128:
            nr, ng, nb = nearest_color((r, g, b))
            out_rgba_data.append((nr, ng, nb, 255))
        else:
            out_rgba_data.append((0, 0, 0, 0))
    out_rgba = Image.new("RGBA", rgba.size)
    out_rgba.putdata(out_rgba_data)
    return out_rgba


def binarize_alpha_inplace(img: Image.Image) -> Image.Image:
    """Garantit une binarisation stricte alpha 0 / 255 sur une image RGBA."""
    rgba = img.convert("RGBA")
    data = [
        (r, g, b, 255) if a >= 128 else (0, 0, 0, 0)
        for (r, g, b, a) in _get_pixels(rgba)
    ]
    out = Image.new("RGBA", rgba.size)
    out.putdata(data)
    return out


def process_single_sprite(
    input_path: Path,
    output_path: Path,
    size: tuple[int, int],
    keep_bg: bool = False,
    bg_color: RGB | None = None,
    bg_tolerance: float = 50.0,
    padding: int = 0,
    no_crop: bool = False,
    chroma_key: bool = False,
    stretch: bool = False,
    palette_mode: str = "master",
    num_colors: int = 32,
) -> Image.Image:
    """Traite un sprite unique et l'enregistre en PNG."""
    target_w, target_h = size
    with Image.open(input_path) as src:
        cleaned = remove_background(
            src,
            keep_bg=keep_bg,
            bg_color=bg_color,
            bg_tolerance=bg_tolerance,
            chroma_key=chroma_key,
        )

    if no_crop:
        cropped = cleaned
    else:
        bbox = cleaned.getbbox()
        cropped = cleaned.crop(bbox) if bbox is not None else cleaned

    avail_w = max(1, target_w - 2 * padding)
    avail_h = max(1, target_h - 2 * padding)

    if (no_crop or stretch) and padding == 0:
        resized = cropped.resize((target_w, target_h), Image.Resampling.NEAREST)
        canvas = resized
    else:
        src_w, src_h = cropped.size
        if stretch:
            new_w, new_h = avail_w, avail_h
        else:
            scale = min(avail_w / max(1, src_w), avail_h / max(1, src_h))
            new_w = max(1, min(avail_w, round(src_w * scale)))
            new_h = max(1, min(avail_h, round(src_h * scale)))
        resized = cropped.resize((new_w, new_h), Image.Resampling.NEAREST)

        bg_fill: RGBA = (0, 0, 0, 255) if keep_bg else (0, 0, 0, 0)
        canvas = Image.new("RGBA", (target_w, target_h), bg_fill)
        offset_x = (target_w - new_w) // 2
        offset_y = (target_h - new_h) // 2
        canvas.paste(resized, (offset_x, offset_y))

    if not keep_bg:
        canvas = binarize_alpha_inplace(canvas)

    palette = MASTER_PALETTE if palette_mode == "master" else extract_auto_palette([canvas], num_colors)
    final_img = quantize_to_palette(canvas, palette, keep_bg=keep_bg)

    output_path.parent.mkdir(parents=True, exist_ok=True)
    final_img.save(output_path, format="PNG")
    return final_img


def process_sheet(
    input_paths: list[Path] | None,
    strip_input: Path | None,
    split_count: int | None,
    output_path: Path,
    frame_size: tuple[int, int],
    bg_color: RGB | None = None,
    bg_tolerance: float = 50.0,
    padding: int = 0,
    chroma_key: bool = False,
    palette_mode: str = "master",
    num_colors: int = 32,
) -> Image.Image:
    """Traite une planche horizontale avec échelle commune calculée sur la plus grande bounding box."""
    raw_frames: list[Image.Image] = []
    if input_paths:
        for p in input_paths:
            with Image.open(p) as im:
                raw_frames.append(im.convert("RGBA"))
    elif strip_input is not None and split_count is not None and split_count > 0:
        with Image.open(strip_input) as strip:
            rgba_strip = strip.convert("RGBA")
            sw, sh = rgba_strip.size
            if sw < split_count:
                raise ValueError(f"Largeur insuffisante ({sw}) pour découper en {split_count} frames")
            slice_w = sw // split_count
            for i in range(split_count):
                x0 = i * slice_w
                x1 = (i + 1) * slice_w if i + 1 < split_count else sw
                raw_frames.append(rgba_strip.crop((x0, 0, x1, sh)))
    else:
        raise ValueError("Spécifiez --inputs ... ou --input <strip> --split N")

    cleaned_frames: list[Image.Image] = [
        remove_background(
            frame,
            keep_bg=False,
            bg_color=bg_color,
            bg_tolerance=bg_tolerance,
            chroma_key=chroma_key,
        )
        for frame in raw_frames
    ]

    bboxes = [frame.getbbox() for frame in cleaned_frames]
    non_empty_sizes = [(b[2] - b[0], b[3] - b[1]) for b in bboxes if b is not None]
    if not non_empty_sizes:
        raise ValueError("Toutes les frames sont entièrement transparentes après détourage")

    max_bw = max(w for w, _ in non_empty_sizes)
    max_bh = max(h for _, h in non_empty_sizes)

    frame_w, frame_h = frame_size
    avail_w = max(1, frame_w - 2 * padding)
    avail_h = max(1, frame_h - 2 * padding)
    common_scale = min(avail_w / max_bw, avail_h / max_bh)

    sheet_w = frame_w * len(cleaned_frames)
    sheet = Image.new("RGBA", (sheet_w, frame_h), (0, 0, 0, 0))

    for idx, (frame, bbox) in enumerate(zip(cleaned_frames, bboxes)):
        if bbox is None:
            continue
        bw = bbox[2] - bbox[0]
        bh = bbox[3] - bbox[1]
        cropped = frame.crop(bbox)
        new_w = max(1, min(avail_w, round(bw * common_scale)))
        new_h = max(1, min(avail_h, round(bh * common_scale)))
        resized = cropped.resize((new_w, new_h), Image.Resampling.NEAREST)
        resized = binarize_alpha_inplace(resized)

        offset_x = idx * frame_w + (frame_w - new_w) // 2
        offset_y = (frame_h - new_h) // 2
        sheet.paste(resized, (offset_x, offset_y))

    palette = MASTER_PALETTE if palette_mode == "master" else extract_auto_palette([sheet], num_colors)
    final_sheet = quantize_to_palette(sheet, palette, keep_bg=False)

    output_path.parent.mkdir(parents=True, exist_ok=True)
    final_sheet.save(output_path, format="PNG")
    return final_sheet


def run_batch(
    raw_dir: Path,
    sprites_dir: Path,
    bg_color: RGB | None = None,
    bg_tolerance: float | None = None,
    padding: int | None = None,
    palette_mode: str = "master",
    num_colors: int = 32,
) -> None:
    """Exécute la recette complète assets/raw/ -> assets/sprites/."""
    # (output, inputs, frame_size, default_bg_tolerance, default_padding)
    sheet_recipes: list[tuple[str, list[str], tuple[int, int], float, int]] = [
        ("player_red_idle.png", ["player_red_idle_f0.png", "player_red_idle_f1.png"], (24, 24), 65.0, 2),
        (
            "player_red_run.png",
            ["player_red_run_f0.png", "player_red_run_f1.png", "player_red_run_f2.png", "player_red_run_f3.png"],
            (24, 24),
            65.0,
            0,
        ),
        ("player_blue_idle.png", ["player_blue_idle_f0.png", "player_blue_idle_f1.png"], (24, 24), 65.0, 2),
        (
            "player_blue_run.png",
            ["player_blue_run_f0.png", "player_blue_run_f1.png", "player_blue_run_f2.png", "player_blue_run_f3.png"],
            (24, 24),
            65.0,
            0,
        ),
        ("goalkeeper_idle.png", ["goalkeeper_idle_f0.png", "goalkeeper_idle_f1.png"], (24, 24), 65.0, 2),
        (
            "goalkeeper_run.png",
            ["goalkeeper_run_f0.png", "goalkeeper_run_f1.png", "goalkeeper_run_f2.png", "goalkeeper_run_f3.png"],
            (24, 24),
            65.0,
            0,
        ),
        ("ball.png", ["ball_f0.png", "ball_f1.png", "ball_f2.png", "ball_f3.png"], (12, 12), 50.0, 0),
    ]

    for out_name, in_names, fsize, def_tol, def_pad in sheet_recipes:
        in_paths = [raw_dir / n for n in in_names]
        process_sheet(
            input_paths=in_paths,
            strip_input=None,
            split_count=None,
            output_path=sprites_dir / out_name,
            frame_size=fsize,
            bg_color=bg_color,
            bg_tolerance=bg_tolerance if bg_tolerance is not None else def_tol,
            padding=padding if padding is not None else def_pad,
            palette_mode=palette_mode,
            num_colors=num_colors,
        )
        print(f"[batch] {out_name} généré ({fsize[0] * len(in_names)}x{fsize[1]})")

    # (output, input, size, keep_bg, no_crop, chroma_key, stretch, default_bg_tolerance, default_padding)
    sprite_recipes: list[tuple[str, str, tuple[int, int], bool, bool, bool, bool, float, int]] = [
        ("pitch.png", "pitch.png", (560, 280), True, True, False, False, 50.0, 0),
        ("goal_left.png", "goal_left.png", (16, 48), False, False, True, True, 50.0, 0),
        ("goal_right.png", "goal_right.png", (16, 48), False, False, True, True, 50.0, 0),
    ]

    for out_name, in_name, size, keep_bg, no_crop, chroma_key, stretch, def_tol, def_pad in sprite_recipes:
        process_single_sprite(
            input_path=raw_dir / in_name,
            output_path=sprites_dir / out_name,
            size=size,
            keep_bg=keep_bg,
            bg_color=bg_color,
            bg_tolerance=bg_tolerance if bg_tolerance is not None else def_tol,
            padding=padding if padding is not None else def_pad,
            no_crop=no_crop,
            chroma_key=chroma_key,
            stretch=stretch,
            palette_mode=palette_mode,
            num_colors=num_colors,
        )
        print(f"[batch] {out_name} généré ({size[0]}x{size[1]})")


def verify_sprites(sprites_dir: Path) -> int:
    """Vérifie tous les sprites attendus dans sprites_dir. Retourne 0 si OK, 1 sinon."""
    errors: list[str] = []
    global_colors: set[RGB] = set()

    for filename, (exp_w, exp_h, exp_frames, exp_transparent) in EXPECTED_SPRITES.items():
        path = sprites_dir / filename
        if not path.is_file():
            errors.append(f"{filename} : fichier manquant ({path})")
            continue

        try:
            with Image.open(path) as img:
                img.load()
                w, h = img.size
                if (w, h) != (exp_w, exp_h):
                    errors.append(f"{filename} : dimensions {w}x{h} != attendu {exp_w}x{exp_h}")

                if exp_transparent:
                    if img.mode != "RGBA":
                        errors.append(f"{filename} : mode {img.mode} != RGBA")
                        rgba = img.convert("RGBA")
                    else:
                        rgba = img
                    data = _get_pixels(rgba)
                    alphas = {a for (_, _, _, a) in data}
                    if 0 not in alphas or 255 not in alphas:
                        errors.append(f"{filename} : transparence réelle RGBA manquante (alphas={sorted(alphas)})")
                    semi = [a for a in alphas if a not in (0, 255)]
                    if semi:
                        errors.append(f"{filename} : pixels semi-transparents détectés (alphas={sorted(semi)})")

                    opaque_colors = {(r, g, b) for (r, g, b, a) in data if a > 0}
                    if exp_frames > 1:
                        fw = exp_w // exp_frames
                        for fi in range(exp_frames):
                            frame_crop = rgba.crop((fi * fw, 0, (fi + 1) * fw, exp_h))
                            if frame_crop.getbbox() is None:
                                errors.append(f"{filename} : frame {fi} vide")
                else:
                    if img.mode == "RGBA":
                        data_rgba = _get_pixels(img)
                        if any(a < 255 for (_, _, _, a) in data_rgba):
                            errors.append(f"{filename} : doit être opaque sans pixels transparents")
                        opaque_colors = {(r, g, b) for (r, g, b, _) in data_rgba}
                    else:
                        rgb_img = img.convert("RGB")
                        opaque_colors = set(_get_pixels(rgb_img))

                if len(opaque_colors) > 32:
                    errors.append(f"{filename} : {len(opaque_colors)} couleurs > limite de 32")
                if not opaque_colors:
                    errors.append(f"{filename} : aucune couleur opaque détectée")

                global_colors.update(opaque_colors)
                print(f"[OK] {filename}: {w}x{h}, {len(opaque_colors)} couleurs, mode={img.mode}")
        except Exception as exc:
            errors.append(f"{filename} : erreur de lecture ({exc})")

    if len(global_colors) > 32:
        errors.append(f"Union globale : {len(global_colors)} couleurs distinctes > limite de 32")
    else:
        print(f"[OK] Union globale des couleurs : {len(global_colors)} / 32")

    if errors:
        print("\n[ÉCHEC VÉRIFICATION]", file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    print("\n[SUCCÈS] Tous les sprites respectent les spécifications.")
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="Outil de traitement des sprites pixel art (Pillow).")
    sub = parser.add_subparsers(dest="command", required=True)

    def add_palette_args(p: argparse.ArgumentParser) -> None:
        p.add_argument("--palette", choices=["master", "auto"], default="master", help="Mode de palette (défaut: master)")
        p.add_argument("--colors", type=int, default=32, help="Nombre de couleurs pour --palette auto (16..32)")

    def add_bg_args(p: argparse.ArgumentParser) -> None:
        p.add_argument("--bg-color", type=parse_hex_color, default=None, help="Couleur de fond explicite (#RRGGBB)")
        p.add_argument("--bg-tolerance", type=float, default=50.0, help="Tolérance de distance RGB pour le fond (défaut: 50)")
        p.add_argument("--padding", type=int, default=0, help="Marge intérieure en pixels (défaut: 0)")

    # sprite
    p_sprite = sub.add_parser("sprite", help="Traite un sprite unique")
    p_sprite.add_argument("--input", type=Path, required=True, help="Image source")
    p_sprite.add_argument("--output", type=Path, required=True, help="Image PNG de sortie")
    p_sprite.add_argument("--size", type=parse_size, required=True, help="Dimensions cibles WxH")
    p_sprite.add_argument("--keep-bg", action="store_true", help="Conserve le fond (texture opaque)")
    p_sprite.add_argument("--no-crop", action="store_true", help="Ne recadre pas sur la bounding box")
    p_sprite.add_argument("--chroma-key", action="store_true", help="Rend aussi transparents les pixels intérieurs proches du fond")
    p_sprite.add_argument("--stretch", action="store_true", help="Redimensionne directement à la zone cible sans préserver le ratio")
    add_bg_args(p_sprite)
    add_palette_args(p_sprite)

    # sheet
    p_sheet = sub.add_parser("sheet", help="Traite une spritesheet horizontale")
    p_sheet.add_argument("--inputs", type=Path, nargs="+", default=None, help="Liste des frames sources")
    p_sheet.add_argument("--input", type=Path, default=None, help="Planche source à découper avec --split")
    p_sheet.add_argument("--split", type=int, default=None, help="Nombre de frames à découper horizontalement")
    p_sheet.add_argument("--output", type=Path, required=True, help="Spritesheet PNG de sortie")
    p_sheet.add_argument("--frame-size", type=parse_size, required=True, help="Dimensions d'une frame WxH")
    p_sheet.add_argument("--chroma-key", action="store_true", help="Rend aussi transparents les pixels intérieurs proches du fond")
    add_bg_args(p_sheet)
    add_palette_args(p_sheet)

    # batch
    p_batch = sub.add_parser("batch", help="Traite la recette complète assets/raw/ -> assets/sprites/")
    p_batch.add_argument("--raw-dir", type=Path, default=Path("assets/raw"), help="Dossier source raw")
    p_batch.add_argument("--sprites-dir", type=Path, default=Path("assets/sprites"), help="Dossier de sortie sprites")
    p_batch.add_argument("--bg-color", type=parse_hex_color, default=None, help="Couleur de fond explicite (#RRGGBB)")
    p_batch.add_argument("--bg-tolerance", type=float, default=None, help="Surcharge tolérance RGB (défaut: 65 joueurs, 50 reste)")
    p_batch.add_argument("--padding", type=int, default=None, help="Surcharge marge intérieure (défaut: 2 idle, 0 reste)")
    add_palette_args(p_batch)

    # verify
    p_verify = sub.add_parser("verify", help="Vérifie tous les sprites dans assets/sprites/")
    p_verify.add_argument("--sprites-dir", type=Path, default=Path("assets/sprites"), help="Dossier des sprites finaux")

    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)

    if getattr(args, "palette", "master") == "auto":
        if not (16 <= args.colors <= 32):
            parser.error("--colors doit être compris entre 16 et 32 avec --palette auto")

    if args.command == "sprite":
        process_single_sprite(
            input_path=args.input,
            output_path=args.output,
            size=args.size,
            keep_bg=args.keep_bg,
            bg_color=args.bg_color,
            bg_tolerance=args.bg_tolerance,
            padding=args.padding,
            no_crop=args.no_crop,
            chroma_key=args.chroma_key,
            stretch=args.stretch,
            palette_mode=args.palette,
            num_colors=args.colors,
        )
        return 0

    if args.command == "sheet":
        if args.inputs and args.input:
            parser.error("Utilisez soit --inputs, soit --input avec --split, pas les deux")
        if not args.inputs and (args.input is None or args.split is None):
            parser.error("Spécifiez --inputs f0 f1 ... ou --input strip.png --split N")
        process_sheet(
            input_paths=args.inputs,
            strip_input=args.input,
            split_count=args.split,
            output_path=args.output,
            frame_size=args.frame_size,
            bg_color=args.bg_color,
            bg_tolerance=args.bg_tolerance,
            padding=args.padding,
            chroma_key=args.chroma_key,
            palette_mode=args.palette,
            num_colors=args.colors,
        )
        return 0

    if args.command == "batch":
        run_batch(
            raw_dir=args.raw_dir,
            sprites_dir=args.sprites_dir,
            bg_color=args.bg_color,
            bg_tolerance=args.bg_tolerance,
            padding=args.padding,
            palette_mode=args.palette,
            num_colors=args.colors,
        )
        return 0

    if args.command == "verify":
        return verify_sprites(args.sprites_dir)

    parser.error(f"Commande inconnue : {args.command}")
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
