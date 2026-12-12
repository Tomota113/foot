#!/usr/bin/env python3
"""Teste le redimensionnement nearest/centre des références joueur et gardien."""

from pathlib import Path
from PIL import Image

PALETTE = {
    "outline": (20, 22, 28),
    "hair_dark": (30, 32, 42),
    "hair_mid": (48, 50, 64),
    "skin_light": (196, 128, 76),
    "skin_mid": (166, 102, 56),
    "skin_dark": (124, 72, 38),
    "shirt_light": (245, 36, 36),
    "shirt_mid": (212, 16, 16),
    "shirt_dark": (158, 12, 16),
    "short_light": (32, 64, 245),
    "short_mid": (16, 38, 200),
    "short_dark": (12, 24, 140),
    "sock_light": (242, 242, 232),
    "sock_dark": (186, 194, 204),
    "boot_light": (64, 68, 80),
    "boot_dark": (38, 40, 48),
}


def est_fond_vert(r: int, g: int, b: int) -> bool:
    return g > 165 and (g - r) > 65 and (g - b) > 65


def extraire_poses(path: Path) -> list[Image.Image]:
    img = Image.open(path).convert("RGBA")
    w, h = img.size
    pix = img.load()
    non_green_cols = []
    for x in range(w):
        if any(not est_fond_vert(*pix[x, y][:3]) for y in range(h)):
            non_green_cols.append(x)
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
        # Rendre transparent le fond vert + halo vert
        cw, ch = crop.size
        cp = crop.load()
        for yy in range(ch):
            for xx in range(cw):
                r, g, b, a = cp[xx, yy]
                if est_fond_vert(r, g, b):
                    cp[xx, yy] = (0, 0, 0, 0)
        poses.append(crop)
    return poses


def quantizer_pixel(r: int, g: int, b: int) -> tuple[int, int, int]:
    return min(
        PALETTE.values(),
        key=lambda p: (r - p[0]) ** 2 + (g - p[1]) ** 2 + (b - p[2]) ** 2,
    )


def downscale_pose(crop: Image.Image, target_h: int) -> Image.Image:
    cw, ch = crop.size
    target_w = max(1, round(cw * target_h / ch))
    out = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
    cp = crop.load()
    op = out.load()

    for ty in range(target_h):
        sy0 = int(ty * ch / target_h)
        sy1 = max(sy0 + 1, int((ty + 1) * ch / target_h))
        cy = (sy0 + sy1) // 2
        for tx in range(target_w):
            sx0 = int(tx * cw / target_w)
            sx1 = max(sx0 + 1, int((tx + 1) * cw / target_w))
            cx = (sx0 + sx1) // 2
            # Vérifier la proportion de pixels opaques dans le bloc
            opaques = []
            for yy in range(sy0, sy1):
                for xx in range(sx0, sx1):
                    r, g, b, a = cp[xx, yy]
                    if a > 0:
                        opaques.append((r, g, b))
            total = (sy1 - sy0) * (sx1 - sx0)
            if len(opaques) * 2 < total:
                continue
            # Prendre le pixel central s'il est opaque, sinon la médiane/moyenne
            cr, cg, cb, ca = cp[cx, cy]
            if ca > 0:
                qr, qg, qb = quantizer_pixel(cr, cg, cb)
            else:
                ar = sum(p[0] for p in opaques) // len(opaques)
                ag = sum(p[1] for p in opaques) // len(opaques)
                ab = sum(p[2] for p in opaques) // len(opaques)
                qr, qg, qb = quantizer_pixel(ar, ag, ab)
            op[tx, ty] = (qr, qg, qb, 255)
    return out


def main() -> int:
    j_poses = extraire_poses(Path("assets/raw/joueur_ref_3-4.png"))
    g_poses = extraire_poses(Path("assets/raw/gardien_ref_3-4.png"))

    sheet = Image.new("RGBA", (260, 80), (93, 148, 53, 255))
    x = 4
    for p in j_poses:
        d = downscale_pose(p, 21)
        print("Joueur pose:", p.size, "->", d.size)
        sheet.paste(d, (x, 24 - d.height), d)
        x += 28

    x = 4
    for idx, p in enumerate(g_poses):
        th = 21 if idx < 3 else 17
        d = downscale_pose(p, th)
        print("Gardien pose:", p.size, "->", d.size)
        sheet.paste(d, (x, 64 - d.height), d)
        x += 36

    Path("assets/apercu").mkdir(parents=True, exist_ok=True)
    zoom = sheet.resize((sheet.width * 4, sheet.height * 4), Image.Resampling.NEAREST)
    zoom.save("assets/apercu/test_downscale.png")
    print("Saved assets/apercu/test_downscale.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
