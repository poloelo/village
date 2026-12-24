#!/usr/bin/env python3
"""Matières des bâtiments : photos libres (CC0) repeintes comme la végétation, plus leur relief adouci.

Usage : python3 tools/village/matieres.py [--photos sources/flore] [--out decor/batiments/matieres]
La couleur vient des sommets (cottage_maker.gd) : ici on ne garde que le dessin. Photos citées dans docs/vegetation/SOURCES.md.
"""
import argparse
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "flore"))
from ambiance import IMPORT, Photos, paint  # noqa: E402

# photo, pinceau (px), saturation gardée, contraste, quart de tour (le fil du bois et le chaume courent de haut en bas)
MATTERS = {
    "enduit": ("Plaster007", 6, 0.6, 0.9, False),
    "bois": ("Wood049", 4, 0.5, 1.15, True),
    "pierre": ("Bricks075A", 6, 0.45, 0.9, False),
    "chaume": ("ThatchedRoof001A", 3, 0.5, 1.15, False),
    "tuile": ("RoofingTiles003", 5, 0.5, 1.0, False),
    "toile": ("Fabric030", 3, 0.3, 0.8, False),
}


def square(image, size=1024):
    """Ces photos se raccordent déjà. Une photo plus large que haute est répétée au lieu d'être étirée."""
    image = image.convert("RGB")
    sheet = Image.new("RGB", (image.width, image.width))
    for y in range(0, image.width, image.height):
        sheet.paste(image, (0, y))
    return sheet.resize((size, size), Image.LANCZOS)


def main():
    ask = argparse.ArgumentParser()
    ask.add_argument("--photos", default="sources/flore")
    ask.add_argument("--out", default="decor/batiments/matieres")
    args = ask.parse_args()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    photos = Photos(args.photos, [row[0] for row in MATTERS.values()])
    for name, (photo, brush, keep, contrast, turn) in MATTERS.items():
        color = paint(square(photos.load(photo)), brush, True)
        relief = square(photos.load(photo, "NormalGL")).filter(ImageFilter.GaussianBlur(1.6))
        a = np.asarray(color, np.float32)
        grey = a.mean(2, keepdims=True)
        a = grey + (a - grey) * keep
        a = (a - a.mean((0, 1))) * contrast + 138
        color = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
        if turn:
            color = color.transpose(Image.ROTATE_90)
            n = np.asarray(relief)
            n = np.rot90(np.dstack([255 - n[..., 1], n[..., 0], n[..., 2]]))
            relief = Image.fromarray(n.astype(np.uint8))
        color.save(out / f"{name}.png", optimize=True)
        relief.save(out / f"{name}_relief.png", optimize=True)
        for title, text in ((name, IMPORT % "false"), (f"{name}_relief", (IMPORT % "false") + "compress/normal_map=1\n")):
            note = out / f"{title}.png.import"
            if not note.exists():
                note.write_text(text)
    print("fait :", ", ".join(MATTERS))


if __name__ == "__main__":
    main()
