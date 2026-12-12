#!/usr/bin/env python3
"""Analyse les images de référence joueur et gardien et les copie dans assets/raw/."""

from pathlib import Path
from PIL import Image

JOUEUR_SRC = Path(
    "/home/ibrahim-tomota/.gemini/antigravity-cli/brain/"
    "41b76798-00d5-4ba2-b7c4-47f1b30d6357/joueur_ref_3_4_1797051050910.jpg"
)
GARDIEN_SRC = Path(
    "/home/ibrahim-tomota/.gemini/antigravity-cli/brain/"
    "41b76798-00d5-4ba2-b7c4-47f1b30d6357/goalkeeper_ref_3_4_1797051093667.jpg"
)


def analyser(src: Path, dst: Path) -> None:
    img = Image.open(src).convert("RGB")
    dst.parent.mkdir(parents=True, exist_ok=True)
    img.save(dst, format="PNG")
    w, h = img.size
    print(f"=== {dst} ({w}x{h}) ===")
    pix = img.load()

    non_green_cols = []
    for x in range(w):
        for y in range(h):
            r, g, b = pix[x, y]
            if not (g > 180 and r < 90 and b < 90):
                non_green_cols.append(x)
                break

    spans = []
    if non_green_cols:
        start = prev = non_green_cols[0]
        for x in non_green_cols[1:]:
            if x <= prev + 4:
                prev = x
            else:
                spans.append((start, prev))
                start = prev = x
        spans.append((start, prev))

    for idx, (x0, x1) in enumerate(spans):
        ys = []
        for y in range(h):
            for x in range(x0, x1 + 1):
                r, g, b = pix[x, y]
                if not (g > 180 and r < 90 and b < 90):
                    ys.append(y)
                    break
        y0, y1 = min(ys), max(ys)
        print(f"  Pose {idx}: x={x0}..{x1} (w={x1-x0+1}), y={y0}..{y1} (h={y1-y0+1})")


def main() -> int:
    analyser(JOUEUR_SRC, Path("assets/raw/joueur_ref_3-4.png"))
    analyser(GARDIEN_SRC, Path("assets/raw/gardien_ref_3-4.png"))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
