#!/usr/bin/env python3
"""Produit assets/sprites/stade_fond.png (640x360, RGB opaque, <= 32 couleurs)
à partir de assets/raw/stade_fond_raw.png selon docs/direction_visuelle.md :
- Haut (y 0..60) : ciel coucher de soleil, palmiers, château d'eau, tribunes et banderoles fictives
- Côtés (x 0..40 et 600..640, y 60..340) : piste en terre/sable
- Bas (y 340..360) : panneaux neutres et muret en briques
- Zone terrain (x 40..600, y 60..340) : vert uni #5d9435 (93, 148, 53)

Usage :
    python3 tools/generer_stade_fond.py
"""

from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageDraw

RAW_PATH = Path("assets/raw/stade_fond_raw.png")
OUT_PATH = Path("assets/sprites/stade_fond.png")

VERT_TERRAIN = (93, 148, 53)  # #5d9435 (HERBE_FONCEE_A de terrain.png)


def main() -> int:
    src = Image.open(RAW_PATH).convert("RGB")
    sw, sh = src.size  # 1344 x 756

    toile = Image.new("RGB", (640, 360), VERT_TERRAIN)

    # 1. Bande haute (640x60) : on assemble 3 tranches à échelle proche de 1:2.1
    #    pour éviter d'écraser les spectateurs :
    #    - ciel + palmiers + château d'eau (src y=0..68 -> 18 px)
    #    - tribunes supérieures + drapeaux + foule (src y=68..154 -> 26 px)
    #    - muret bas de tribune + banderoles + piste haute (src y=178..266 -> 16 px)
    ciel = src.crop((0, 0, sw, 68)).resize((640, 18), Image.Resampling.NEAREST)
    foule = src.crop((0, 68, sw, 154)).resize((640, 26), Image.Resampling.NEAREST)
    banderoles = src.crop((0, 178, sw, 266)).resize((640, 16), Image.Resampling.NEAREST)

    toile.paste(ciel, (0, 0))
    toile.paste(foule, (0, 18))
    toile.paste(banderoles, (0, 44))

    # 2. Pistes latérales gauche (x=0..40, y=60..340) et droite (x=600..640, y=60..340)
    gauche = src.crop((0, 266, 74, 660)).resize((40, 280), Image.Resampling.NEAREST)
    droite = src.crop((1268, 266, sw, 660)).resize((40, 280), Image.Resampling.NEAREST)
    toile.paste(gauche, (0, 60))
    toile.paste(droite, (600, 60))

    # 3. Bande basse (640x20, y=340..360) : panneaux + muret en briques
    bas = src.crop((0, 668, sw, 746)).resize((640, 20), Image.Resampling.NEAREST)
    toile.paste(bas, (0, 340))

    # 4. Quantification propre à 31 couleurs (sans tramage) puis rectangle vert uni exact
    quant = toile.quantize(colors=31, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    final = quant.convert("RGB")
    draw = ImageDraw.Draw(final)
    draw.rectangle([40, 60, 599, 339], fill=VERT_TERRAIN)

    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    final.save(OUT_PATH, format="PNG")
    pixels = list(final.get_flattened_data()) if hasattr(final, "get_flattened_data") else list(final.getdata())
    couleurs = len(set(pixels))
    print(f"[OK] Généré : {OUT_PATH} (640x360, {couleurs} couleurs)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
