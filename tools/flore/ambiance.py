#!/usr/bin/env python3
"""Textures de végétation façon Valve : de vraies photos libres (CC0) repeintes en grandes touches, puis éteintes vers le gris-vert.

Usage : python3 tools/flore/ambiance.py [--photos sources/flore] [--out decor/flore/ambiance]
Réglages : GRADES (couleurs) et BRUSH (grosseur du pinceau), juste en dessous. Photos citées dans docs/vegetation/SOURCES.md.
"""
import argparse
import io
import math
import random
import urllib.request
import zipfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

PHOTOS = ["LeafSet016", "LeafSet019", "Bark001", "Bark014", "Ground037", "Ground023"]

# saturation gardée, teinte (rouge, vert, bleu), clarté moyenne visée (0 à 1), contraste
GRADES = {
    "feuilles_chene": (0.62, (0.99, 1.0, 0.88), 0.33, 1.0),
    "branche_sapin": (0.42, (0.92, 1.0, 0.97), 0.25, 1.1),
    "herbe": (0.85, (0.98, 1.0, 0.94), 0.33, 0.9),
    "ecorce_chene": (0.8, (1.1, 1.0, 0.88), 0.31, 0.95),
    "ecorce_sapin": (0.6, (1.03, 1.0, 0.95), 0.28, 1.15),
    "sol_mousse": (0.55, (1.0, 1.0, 0.9), 0.31, 0.85),
    "sol_feuilles": (0.65, (1.04, 1.0, 0.93), 0.29, 0.85),
}
BRUSH = {"feuilles_chene": 5, "branche_sapin": 3, "ecorce_chene": 6, "ecorce_sapin": 5, "sol_mousse": 7, "sol_feuilles": 6}  # px
IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=2
compress/high_quality=true
mipmaps/generate=true
mipmaps/limit=-1
mipmaps/preserve_alpha_test_coverage=%s
process/fix_alpha_border=true
detect_3d/compress_to=0
"""


def grade(image, name):
    """Désature, teinte et ramène à la clarté voulue : c'est ce qui accorde toutes les photos entre elles."""
    keep, tint, target, contrast = GRADES[name]
    a = np.asarray(image.convert("RGBA"), np.float32) / 255
    rgb, solid = a[..., :3], a[..., 3] > 0.5
    grey = (rgb @ np.array([0.3, 0.59, 0.11], np.float32))[..., None]
    rgb = (grey + (rgb - grey) * keep) * np.array(tint, np.float32)
    mean = rgb[solid].mean()
    rgb = np.clip((rgb - mean) * contrast * target / mean + target, 0, 1)
    return Image.fromarray((np.dstack([rgb, a[..., 3]]) * 255).astype(np.uint8), "RGBA")


def paint(image, radius, wrap):
    """Coup de pinceau (filtre de Kuwahara) : chaque point prend la couleur du coin voisin le plus uni.
    Le grain de la photo disparaît, les formes et les bords restent : on dirait une peinture."""
    a = np.asarray(image.convert("RGB"), np.float32) / 255
    mode = "wrap" if wrap else "edge"
    for r in (radius, max(2, radius // 2)):
        b = np.pad(a, ((r * 2, r * 2), (r * 2, r * 2), (0, 0)), mode=mode)
        light = b @ np.array([0.3, 0.59, 0.11], np.float32)
        full = np.dstack([b, light, light * light]).astype(np.float64)
        total = np.pad(full.cumsum(0).cumsum(1), ((1, 0), (1, 0), (0, 0)))
        n = r + 1
        box = (total[n:, n:] - total[:-n, n:] - total[n:, :-n] + total[:-n, :-n]) / (n * n)
        h, w = a.shape[:2]
        parts = [box[r * 2 + dy:r * 2 + dy + h, r * 2 + dx:r * 2 + dx + w] for dy in (-r, 0) for dx in (-r, 0)]
        # moyenne des quatre coins, le plus uni compte de loin le plus : pas de marches d'escalier
        weight = np.stack([1.0 / (1e-5 + np.maximum(p[..., 4] - p[..., 3] ** 2, 0)) ** 3 for p in parts])
        weight /= weight.sum(0)
        a = sum(p[..., :3] * k[..., None] for p, k in zip(parts, weight)).astype(np.float32)
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


def soften(alpha, radius):
    """Arrondit une découpe : moins de dentelle, des formes plus franches."""
    return alpha.filter(ImageFilter.GaussianBlur(radius)).point(lambda v: max(0, min(255, int((v - 96) * 4))))


def bleed(image):
    """Étale la couleur sous le vide, pour ne pas voir de liseré de loin."""
    small, base = image, image
    layers = []
    while min(small.size) > 1:
        layers.append(small)
        pre = np.asarray(small, np.float32)
        pre = np.dstack([pre[..., :3] * pre[..., 3:] / 255, pre[..., 3]])
        w, h = max(1, small.width // 2), max(1, small.height // 2)
        cut = pre[:h * 2, :w * 2].reshape(h, 2, w, 2, 4).mean((1, 3))
        rgb = cut[..., :3] * 255 / np.maximum(cut[..., 3:], 1)
        alpha = np.where(cut[..., 3:] > 0, 255, 0)
        small = Image.fromarray(np.clip(np.dstack([rgb, alpha]), 0, 255).astype(np.uint8), "RGBA")
    out = small.convert("RGB")
    for layer in reversed(layers):
        out = out.resize(layer.size, Image.BILINEAR)
        out.paste(layer.convert("RGB"), (0, 0), layer.getchannel("A"))
    out.putalpha(base.getchannel("A"))
    return out


class Photos:
    def __init__(self, folder):
        self.folder = Path(folder)
        for name in PHOTOS:
            if not (self.folder / name).is_dir():
                print("téléchargement :", name)
                ask = urllib.request.Request(f"https://ambientcg.com/get?file={name}_1K-JPG.zip", headers={"User-Agent": "Mozilla/5.0"})
                with urllib.request.urlopen(ask, timeout=90) as answer:
                    zipfile.ZipFile(io.BytesIO(answer.read())).extractall(self.folder / name)

    def load(self, name, part="Color"):
        return Image.open(self.folder / name / f"{name}_1K-JPG_{part}.jpg")

    def pieces(self, name, tall, wide, gap=1):
        """Chaque plante de la planche, détourée."""
        color = np.asarray(self.load(name).convert("RGB"))
        mask = np.asarray(self.load(name, "Opacity").convert("L"))
        found = []
        for a, b in runs((mask > 90).sum(1) >= gap, tall):
            for c, d in runs((mask[a:b] > 90).sum(0) >= gap, wide):
                found.append(Image.fromarray(np.dstack([color[a:b, c:d], mask[a:b, c:d]]), "RGBA"))
        return found


def runs(line, least):
    edge = np.flatnonzero(np.diff(np.concatenate(([0], line.astype(np.int8), [0]))))
    return [(a, b) for a, b in zip(edge[::2], edge[1::2]) if b - a >= least]


def lit(image, amount):
    """Éclaircit ou assombrit un morceau."""
    a = np.asarray(image, np.float32)
    return Image.fromarray(np.dstack([np.clip(a[..., :3] * amount, 0, 255), a[..., 3]]).astype(np.uint8), "RGBA")


def paste(canvas, piece, x, y, size, angle, light, foot=False):
    """Pose un morceau de hauteur `size`, tourné ; `foot` : (x, y) est son pied au lieu de son milieu."""
    w = max(1, int(size * piece.width / piece.height))
    piece = lit(piece.resize((w, int(size)), Image.LANCZOS), light)
    if foot:  # on double vers le bas : la rotation se fait autour du pied
        tall = Image.new("RGBA", (w, int(size) * 2))
        tall.paste(piece, (0, 0))
        piece = tall
    piece = piece.rotate(-math.degrees(angle), Image.BICUBIC, expand=True)
    layer = Image.new("RGBA", canvas.size)
    layer.paste(piece, (int(x - piece.width / 2), int(y - piece.height / 2)))
    canvas.alpha_composite(layer)


def oak(photos):
    """Rameau de chêne, 512 px pour 2 m : des feuilles le long de brindilles, avec du vide entre elles."""
    rng = random.Random(8)
    leaves = photos.pieces("LeafSet016", 250, 100, 4)
    canvas = Image.new("RGBA", (1024, 1024))
    twigs = []
    for k in range(15):
        turn, far = k * 2.4 + rng.uniform(-0.3, 0.3), 390 * math.sqrt((k + 0.7) / 15) * rng.uniform(0.85, 1.08)
        twigs.append((512 + math.cos(turn) * far, 512 + math.sin(turn) * far * 0.92, turn))
    for layer in range(3):
        for x, y, turn in twigs:
            for n in range((6, 5, 4)[layer]):
                px, py = x + rng.gauss(0, 62), y + rng.gauss(0, 58)
                angle = turn + math.pi / 2 + rng.uniform(-1.1, 1.1)
                light = (0.45, 0.75, 1.05)[layer] * rng.uniform(0.85, 1.12) * (1.18 - 0.4 * py / 1024)
                paste(canvas, rng.choice(leaves), px, py, rng.uniform(128, 176), angle, light)
    return canvas.resize((512, 512), Image.LANCZOS)


def fir(photos):
    """Branche de sapin, 512 px, attachée au milieu du bas : un axe et des rameaux qui raccourcissent."""
    rng = random.Random(3)
    sprigs = [p.rotate(90, expand=True) for p in photos.pieces("LeafSet019", 90, 300, 4)]  # la pointe en haut
    canvas = Image.new("RGBA", (1024, 1024))
    axis = np.zeros((1024, 1024, 4), np.uint8)
    for y in range(110, 1024):
        half = 2 + 7 * (y - 110) / 914
        axis[y, int(512 - half):int(512 + half)] = (74, 60, 46, 255)
    for layer in range(2):
        for k in range(8):
            up = k / 7
            y = 960 - up * 760
            long = (400 * (1 - up) ** 0.8 + 130) * (min(1.0, 0.65 + up * 3.0)) * rng.uniform(0.75, 1.2)
            for side in (-1, 1):
                paste(canvas, rng.choice(sprigs), 512, y + rng.uniform(-14, 14), long, side * (1.0 - up * 0.4 + rng.uniform(-0.12, 0.12)), (0.6, 1.0)[layer] * rng.uniform(0.85, 1.12), True)
        if layer == 0:
            canvas.alpha_composite(Image.fromarray(axis, "RGBA"))
    paste(canvas, sprigs[0], 512, 260, 240, 0.0, 1.05, True)
    return canvas.resize((512, 512), Image.LANCZOS)


def grass(_photos):
    """Deux touffes, 512 px pour 1,2 m : larges brins qui partent d'un même pied et retombent en éventail, peints en dégradé."""
    rng = random.Random(21)
    n = 1024
    greens = [np.array(c, np.float32) for c in ((104, 112, 66), (92, 106, 68), (120, 122, 74), (84, 98, 70))]
    dry = [np.array(c, np.float32) for c in ((138, 128, 92), (124, 114, 82))]
    out = np.zeros((n, n * 2, 4), np.float32)
    for part in range(2):
        for layer in range(4):
            for _ in range((26, 24, 20, 14)[layer]):
                foot = 512 + max(-330, min(330, rng.gauss(0, 150)))
                way = (foot - 512) / 330 * 0.5 + rng.gauss(0, 0.36)
                long = rng.uniform(560, 940) * (1.0, 0.86, 0.68, 0.46)[layer] * (1 - min(0.35, abs(way) * 0.18))
                wide = rng.uniform(11, 21)
                drop = rng.uniform(0.35, 1.05) * (1 if way > 0 else -1)
                tint = rng.choice(dry if rng.random() < (0.1, 0.24)[part] else greens) * (0.62, 0.8, 0.95, 1.08)[layer] * rng.uniform(0.92, 1.08)
                steps, across = int(long * 1.5), int(wide * 1.6)
                t = np.linspace(0, 1, steps, dtype=np.float32)[:, None]
                s = np.linspace(-1, 1, across, dtype=np.float32)[None, :]
                angle = way * 0.55 + drop * 1.25 * t ** 1.7
                x = foot + np.cumsum(np.sin(angle), 0) * long / steps
                y = n - 1 - np.cumsum(np.cos(angle), 0) * long / steps
                half = wide / 2 * np.minimum(1, 0.55 + t * 2.2) * np.minimum(1, (1 - t) * 1.9) ** 0.8
                px = (x + s * half * np.cos(angle)).astype(int)
                py = (y + s * half * np.sin(angle)).astype(int)
                fold = np.where(s < 0.05, 1.1, 0.86) + (np.abs(s - 0.05) < 0.1) * 0.1  # un pli au milieu, un côté dans l'ombre
                light = (0.46 + 0.6 * t ** 0.8) * fold
                color = tint * light[..., None] + np.array((8, 6, -4), np.float32) * (t ** 3)[..., None]  # pointes un peu jaunies
                ok = (px >= 0) & (px < n) & (py >= 0) & (py < n)
                out[py[ok], px[ok] + part * n, :3] = color[ok]
                out[py[ok], px[ok] + part * n, 3] = 255
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA").resize((n, n // 2), Image.LANCZOS)


def tile(image, size):
    """Carré raccordé : fondu du haut avec le bas quand la photo n'est pas carrée."""
    if image.width != image.height:
        n, whole = image.width, np.asarray(image.convert("RGB"), np.float32)
        fade = np.linspace(0, 1, 60, dtype=np.float32)[:, None, None]
        part = whole[:n].copy()
        part[:60] = part[:60] * fade + whole[n:n + 60] * (1 - fade)
        image = Image.fromarray(part.astype(np.uint8))
    return image.resize((size, size), Image.LANCZOS)


def main():
    ask = argparse.ArgumentParser()
    ask.add_argument("--photos", default="sources/flore")
    ask.add_argument("--out", default="decor/flore/ambiance")
    args = ask.parse_args()
    photos, out = Photos(args.photos), Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    made = {
        "feuilles_chene": oak(photos), "branche_sapin": fir(photos), "herbe": grass(photos),
        "ecorce_chene": tile(photos.load("Bark001"), 512), "ecorce_sapin": tile(photos.load("Bark014"), 512),
        "sol_mousse": tile(photos.load("Ground037"), 1024), "sol_feuilles": tile(photos.load("Ground023"), 1024),
    }
    for name, image in made.items():
        cut = image.mode == "RGBA"
        if name in BRUSH:
            if cut:
                alpha = soften(image.getchannel("A"), 1.0 if name == "branche_sapin" else 2.2)
                image = paint(bleed(image), BRUSH[name], False)
                image.putalpha(alpha)
            else:
                image = paint(image, BRUSH[name], True)
        image = grade(image, name)
        (bleed(image) if cut else image.convert("RGB")).save(out / f"{name}.png", optimize=True)
        note = out / f"{name}.png.import"
        if not note.exists():
            note.write_text(IMPORT % ("true" if cut else "false"))
    print("fait :", ", ".join(made))


if __name__ == "__main__":
    main()
