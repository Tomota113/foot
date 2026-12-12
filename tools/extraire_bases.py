#!/usr/bin/env python3
"""Extrait des grilles de pixels propres depuis les références Nano Banana et affiche les cartes ASCII."""

from pathlib import Path
from PIL import Image

SEM_PALETTE = {
    ".": None,
    "#": (20, 22, 28),      # outline
    "h": (32, 34, 44),      # hair dark
    "H": (54, 56, 70),      # hair mid
    "s": (130, 76, 40),     # skin dark
    "S": (184, 118, 68),    # skin light
    "w": (248, 248, 240),   # white (eyes/socks/gloves)
    "g": (190, 198, 210),   # light gray (socks/gloves shade)
    "r": (165, 14, 18),     # red dark
    "R": (235, 28, 28),     # red light
    "b": (14, 30, 160),     # blue dark
    "B": (24, 52, 235),     # blue light
    "k": (42, 44, 54),      # boot dark
}


def est_fond_vert(r: int, g: int, b: int) -> bool:
    return g > 160 and (g - r) > 60 and (g - b) > 60


def extraire_poses(path: Path) -> list[Image.Image]:
    img = Image.open(path).convert("RGBA")
    w, h = img.size
    pix = img.load()
    non_green_cols = [
        x for x in range(w)
        if any(not est_fond_vert(*pix[x, y][:3]) for y in range(h))
    ]
    spans = []
    start = prev = non_green_cols[0]
    for x in non_green_cols[1:]:
        if x <= prev + 4:
            prev = x
        else:
            spans.append((start, prev))
            start = prev = x
    spans.append((start, prev))

    poses = []
    for x0, x1 in spans:
        ys = [
            y for y in range(h)
            if any(not est_fond_vert(*pix[x, y][:3]) for x in range(x0, x1 + 1))
        ]
        y0, y1 = min(ys), max(ys)
        crop = img.crop((x0, y0, x1 + 1, y1 + 1))
        cw, ch = crop.size
        cp = crop.load()
        for yy in range(ch):
            for xx in range(cw):
                if est_fond_vert(*cp[xx, yy][:3]):
                    cp[xx, yy] = (0, 0, 0, 0)
        poses.append(crop)
    return poses


def sample_ascii(crop: Image.Image, tw: int, th: int) -> list[str]:
    cw, ch = crop.size
    cp = crop.load()
    rows = []
    for ty in range(th):
        sy0 = int(ty * ch / th)
        sy1 = max(sy0 + 1, int((ty + 1) * ch / th))
        cy = (sy0 + sy1) // 2
        line = []
        for tx in range(tw):
            sx0 = int(tx * cw / tw)
            sx1 = max(sx0 + 1, int((tx + 1) * cw / tw))
            cx = (sx0 + sx1) // 2
            opaques = [cp[xx, yy][:3] for yy in range(sy0, sy1) for xx in range(sx0, sx1) if cp[xx, yy][3] > 0]
            total = (sy1 - sy0) * (sx1 - sx0)
            if len(opaques) * 2 < total:
                line.append(".")
                continue
            r, g, b, a = cp[cx, cy]
            if a == 0:
                r = sum(p[0] for p in opaques) // len(opaques)
                g = sum(p[1] for p in opaques) // len(opaques)
                b = sum(p[2] for p in opaques) // len(opaques)
            sym = min(
                ((k, v) for k, v in SEM_PALETTE.items() if v is not None),
                key=lambda kv: (r - kv[1][0]) ** 2 + (g - kv[1][1]) ** 2 + (b - kv[1][2]) ** 2,
            )[0]
            line.append(sym)
        rows.append("".join(line))
    return rows


def main() -> int:
    j = extraire_poses(Path("assets/raw/joueur_ref_3-4.png"))
    for i, (tw, th) in enumerate([(12, 21), (12, 21), (9, 21)]):
        print(f"\n--- JOUEUR pose {i} ({tw}x{th}) ---")
        for row in sample_ascii(j[i], tw, th):
            print(row)

    g = extraire_poses(Path("assets/raw/gardien_ref_3-4.png"))
    for i, (tw, th) in enumerate([(14, 21), (14, 21), (9, 21), (24, 18)]):
        print(f"\n--- GARDIEN pose {i} ({tw}x{th}) ---")
        for row in sample_ascii(g[i], tw, th):
            print(row)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
