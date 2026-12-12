#!/usr/bin/env python3
"""Inspecte la grille de pixels d'art native de joueur_ref_3-4.png et gardien_ref_3-4.png."""

from pathlib import Path
from PIL import Image


def inspecter(path: Path) -> None:
    img = Image.open(path).convert("RGB")
    w, h = img.size
    pix = img.load()
    print(f"\n=== {path} ({w}x{h}) ===")

    # Trouver les bornes y globales des poses debout (Pose 0)
    # Mesurer les transitions verticales sur une colonne au centre de Pose 0
    non_green_cols = [
        x for x in range(w)
        if any(not (pix[x, y][1] > 180 and pix[x, y][0] < 90 and pix[x, y][2] < 90) for y in range(h))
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

    for i, (x0, x1) in enumerate(spans):
        ys = [
            y for y in range(h)
            if any(not (pix[x, y][1] > 180 and pix[x, y][0] < 90 and pix[x, y][2] < 90) for x in range(x0, x1 + 1))
        ]
        y0, y1 = min(ys), max(ys)
        cx = (x0 + x1) // 2
        # Calculer les longueurs de segments verticaux quasi-constants
        vruns = []
        last = pix[cx, y0]
        rlen = 1
        for y in range(y0 + 1, y1 + 1):
            c = pix[cx, y]
            if sum(abs(a - b) for a, b in zip(c, last)) < 35:
                rlen += 1
            else:
                vruns.append(rlen)
                last = c
                rlen = 1
        vruns.append(rlen)
        print(f"Pose {i}: x={x0}..{x1} ({x1-x0+1}px), y={y0}..{y1} ({y1-y0+1}px)")
        print(f"  vruns at x={cx}: {vruns}")


def main() -> int:
    inspecter(Path("assets/raw/joueur_ref_3-4.png"))
    inspecter(Path("assets/raw/gardien_ref_3-4.png"))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
