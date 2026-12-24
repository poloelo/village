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
from PIL import Image, ImageDraw, ImageFilter

PHOTOS = ["LeafSet016", "LeafSet019", "Bark001", "Bark009", "Bark014", "Ground037", "Ground023"]
# Les sols, un par milieu : couleur moyenne visée (0 à 255), saturation gardée, contraste, et trois photos.
# Les trois variantes d'un sol ont la même couleur moyenne : elles se fondent sans couture.
SOILS = {
    "prairie": ((86, 88, 52), 0.6, 0.8, ["Grass004", "Ground037", "Grass003"]),
    "sous_bois": ((78, 68, 56), 0.6, 0.85, ["Ground023", "Ground042", "Ground038"]),
    "foret_profonde": ((58, 66, 48), 0.55, 0.85, ["Ground083", "Ground024", "Ground020"]),
    "berge": ((104, 98, 84), 0.5, 0.8, ["Ground049C", "Gravel022", "Rocks023"]),
    "marais": ((64, 60, 45), 0.55, 0.8, ["Ground050", "Ground051", "Ground029"]),
    "roche": ((108, 106, 98), 0.35, 0.95, ["Rock023", "Rock051", "Rock058"]),
}

# saturation gardée, teinte (rouge, vert, bleu), clarté moyenne visée (0 à 1), contraste
GRADES = {
    "rameau_chene": (0.55, (0.99, 1.0, 0.88), 0.33, 1.0),
    "branche_sapin": (0.42, (0.92, 1.0, 0.97), 0.25, 1.1),
    "herbe": (0.85, (0.98, 1.0, 0.94), 0.33, 0.9),
    "ecorce_chene": (0.8, (1.1, 1.0, 0.88), 0.31, 0.95),
    "ecorce_bouleau": (0.35, (1.02, 1.0, 0.96), 0.56, 0.9),
    "ecorce_sapin": (0.6, (1.03, 1.0, 0.95), 0.28, 1.15),
    "sol_mousse": (0.55, (1.0, 1.0, 0.9), 0.31, 0.85),
    "sol_feuilles": (0.65, (1.04, 1.0, 0.93), 0.29, 0.85),
}
BRUSH = {"rameau_chene": 4, "branche_sapin": 3, "ecorce_chene": 6, "ecorce_bouleau": 4, "ecorce_sapin": 5, "sol_mousse": 7, "sol_feuilles": 6}  # px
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
    def __init__(self, folder, names=None):
        self.folder = Path(folder)
        for name in names or PHOTOS + [n for soil in SOILS.values() for n in soil[3]]:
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
    left, top = int(x - piece.width / 2), int(y - piece.height / 2)
    box = (max(0, -left), max(0, -top), min(piece.width, canvas.width - left), min(piece.height, canvas.height - top))
    if box[2] > box[0] and box[3] > box[1]:
        canvas.alpha_composite(piece.crop(box), (left + box[0], top + box[1]))


def spray(photos):
    """Rameau de chêne, 1024 px pour 2 m, attaché au milieu du bas : une tige, des brindilles, de petites feuilles de 15 cm, du vide."""
    rng = random.Random(14)
    n = 2048
    leaves = photos.pieces("LeafSet016", 250, 100, 4)
    canvas = Image.new("RGBA", (n, n))
    stem = lambda t: (n / 2 + math.sin(t * 2.6) * 70, n - 10 - t * (n - 540))
    twigs = []  # points de chaque brindille
    for k in range(13):
        t = 0.2 + 0.8 * k / 12
        side = (-1, 1)[k % 2]
        x, y = stem(t)
        angle = side * rng.uniform(0.75, 1.1) * (1.15 - t * 0.75)
        long = (780 * (1 - (t - 0.42) ** 2 * 1.9)) * rng.uniform(0.8, 1.1)
        points = [(x, y)]
        for _ in range(8):
            angle += side * rng.uniform(-0.02, 0.09)
            x, y = x + math.sin(angle) * long / 8, y - math.cos(angle) * long / 8
            points.append((x, y, angle))
        twigs.append(points)
    twigs.append([stem(0.8)] + [(*stem(0.8 + 0.04 * k), 0.0) for k in range(1, 7)])
    for layer in range(2):  # le dessous sombre, puis le bois, puis le dessus éclairé
        if layer == 1:
            wood = ImageDraw.Draw(canvas)
            for k in range(60):
                wood.line([stem(k / 60), stem((k + 1) / 60)], fill=(84, 70, 54, 255), width=int(26 - k * 0.32))
            for points in twigs:
                for k in range(len(points) - 1):
                    wood.line([points[k][:2], points[k + 1][:2]], fill=(88, 74, 54, 255), width=max(4, 13 - k))
        for points in twigs:
            for k in range(1, len(points)):
                x, y, angle = points[k]
                for side in (-1, 1):
                    if rng.random() < (0.35, 0.12)[layer]:
                        continue
                    turn = angle + side * rng.uniform(0.35, 1.15)
                    size = rng.uniform(150, 215) * (0.75 + 0.25 * min(1, k / 3))
                    far = size * 0.5
                    light = (0.5, 1.0)[layer] * rng.uniform(0.82, 1.14) * (1.12 - 0.22 * y / n)
                    paste(canvas, rng.choice(leaves), x + math.sin(turn) * far, y - math.cos(turn) * far, size, turn, light)
            if layer == 1:
                x, y, angle = points[-1]
                paste(canvas, rng.choice(leaves), x + math.sin(angle) * 90, y - math.cos(angle) * 90, 200, angle, 1.12)
    return canvas.resize((1024, 1024), Image.LANCZOS)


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


def birch(photos):
    """Écorce de bouleau : une peau pâle, des traits noirs couchés, quelques grosses cicatrices."""
    rng = random.Random(8)
    n = 512
    skin = tile(photos.load("Bark009"), n).convert("RGB")
    ink = Image.new("L", (n * 3, n * 3))
    draw = ImageDraw.Draw(ink)
    for k in range(75):
        big = k < 9
        x, y = rng.uniform(0, n), rng.uniform(0, n)
        wide, tall = (rng.uniform(50, 110), rng.uniform(9, 20)) if big else (rng.uniform(14, 60), rng.uniform(2, 5))
        for dx in (0, n, 2 * n):  # répété tout autour : l'image se raccorde
            for dy in (0, n, 2 * n):
                draw.ellipse([x + dx - wide / 2, y + dy - tall / 2, x + dx + wide / 2, y + dy + tall / 2], fill=235 if big else 170)
    ink = ink.filter(ImageFilter.GaussianBlur(1.2)).crop((n, n, 2 * n, 2 * n))
    skin.paste((46, 42, 40), (0, 0), ink)
    return skin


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


CELL = 512  # px par touffe dans la planche des herbes


def blade(out, rng, foot, way, long, wide, drop, tint, stiff=1.7):
    """Un brin peint : ruban courbe, pli au milieu, un côté dans l'ombre, pointe un peu jaunie. Rend sa pointe et sa direction."""
    n = out.shape[0]
    steps, across = int(long * 1.5), max(4, int(wide * 1.6))
    t = np.linspace(0, 1, steps, dtype=np.float32)[:, None]
    s = np.linspace(-1, 1, across, dtype=np.float32)[None, :]
    angle = way + drop * t ** stiff
    x = foot + np.cumsum(np.sin(angle), 0) * long / steps
    y = n - 1 - np.cumsum(np.cos(angle), 0) * long / steps
    half = wide / 2 * np.minimum(1, 0.55 + t * 2.2) * np.minimum(1, (1 - t) * 1.9) ** 0.8
    px, py = (x + s * half * np.cos(angle)).astype(int), (y + s * half * np.sin(angle)).astype(int)
    fold = np.where(s < 0.05, 1.1, 0.86) + (np.abs(s - 0.05) < 0.1) * 0.1
    color = np.asarray(tint, np.float32) * ((0.46 + 0.6 * t ** 0.8) * fold)[..., None] + np.array((8, 6, -4), np.float32) * (t ** 3)[..., None]
    ok = (px >= 0) & (px < n) & (py >= 0) & (py < n)
    out[py[ok], px[ok], :3], out[py[ok], px[ok], 3] = color[ok], 255
    return float(x[-1, 0]), float(y[-1, 0]), float(angle[-1, 0])


def oval(out, x, y, long, wide, angle, tint):
    """Petite touche ovale : graine, pétale, feuille de trèfle. Claire d'un côté, sombre de l'autre."""
    r = int(max(long, wide)) + 1
    yy, xx = np.mgrid[-r:r + 1, -r:r + 1].astype(np.float32)
    a, b = xx * math.sin(angle) - yy * math.cos(angle), xx * math.cos(angle) + yy * math.sin(angle)
    inside = (a / long) ** 2 + (b / wide) ** 2 <= 1
    py, px = (yy + y).astype(int), (xx + x).astype(int)
    ok = inside & (px >= 0) & (px < out.shape[1]) & (py >= 0) & (py < out.shape[0])
    out[py[ok], px[ok], :3], out[py[ok], px[ok], 3] = (np.asarray(tint, np.float32) * np.where(b < 0, 1.08, 0.88)[..., None])[ok], 255


def plume(out, rng, x, y, angle, long, tint):
    """Panicule : des graines qui s'écartent d'une tige."""
    for k in range(26):
        up = k / 25
        side = (-1, 1)[k % 2]
        spread = (1 - up) * long * 0.15 * rng.uniform(0.4, 1.0)
        a = angle + side * (0.5 - up * 0.35)
        px, py = x + math.sin(angle) * long * up + math.cos(angle) * side * spread, y - math.cos(angle) * long * up + math.sin(angle) * side * spread
        oval(out, px, py, 11 - up * 4, 3.6, a, np.array(tint) * rng.uniform(0.8, 1.15))


def reed(out, rng, x, y, angle, long):
    """Épi brun de massette, au bout d'une tige raide."""
    for k in range(int(long)):
        t = k / long
        half = 9 * min(1, t * 8, (1 - t) * 8)
        for s in np.arange(-half, half):
            px, py = int(x + math.sin(angle) * k + math.cos(angle) * s), int(y - math.cos(angle) * k + math.sin(angle) * s)
            if 0 <= px < out.shape[1] and 0 <= py < out.shape[0]:
                out[py, px] = (*(np.array((92, 66, 46)) * (1.15 if s < 0 else 0.82)), 255)


# Une ligne par touffe : verts, brins par couche, longueur (part de la hauteur), largeur, écart du pied, ouverture, retombée, part de sec, extra
MEADOW = [(112, 112, 66), (100, 106, 64), (124, 118, 74), (94, 100, 62)]
FOREST = [(104, 112, 66), (92, 106, 68), (108, 110, 70), (84, 98, 70)]
DEEP = [(62, 82, 60), (54, 76, 62), (72, 88, 60), (50, 68, 56)]
MARSH = [(92, 96, 56), (82, 90, 58), (104, 100, 60), (76, 84, 58)]
STRAW = [(140, 126, 90), (126, 112, 80)]
TUFTS = [
    (FOREST, (24, 22, 18, 12), (0.55, 0.92), (11, 21), 150, 0.36, (0.35, 1.05), 0.10, ""),      # 0 forêt, en éventail
    (FOREST, (22, 20, 14, 8), (0.5, 0.86), (9, 16), 170, 0.26, (0.2, 0.8), 0.24, ""),           # 1 forêt, plus droite et plus sèche
    (MEADOW, (30, 26, 18, 10), (0.4, 0.72), (8, 14), 170, 0.22, (0.1, 0.7), 0.16, "plume"),     # 2 prairie haute, à panicules
    (STRAW, (26, 24, 16, 8), (0.5, 0.86), (7, 13), 150, 0.24, (0.15, 0.8), 0.5, "plume"),       # 3 folle avoine, sèche
    (MARSH, (17, 15, 12, 8), (0.6, 0.96), (15, 26), 130, 0.16, (0.0, 0.4), 0.14, "massette"),   # 4 marais, raide et large
    (DEEP, (30, 28, 24, 16), (0.4, 0.8), (8, 15), 150, 0.5, (0.7, 1.7), 0.05, ""),              # 5 forêt profonde, qui retombe
    (MEADOW, (60, 54, 44, 30), (0.12, 0.3), (7, 12), 0, 0.3, (0.2, 0.9), 0.12, "fleurs"),       # 6 tapis de prairie, fleurs discrètes
    (FOREST, (40, 40, 34, 24), (0.08, 0.2), (7, 12), 0, 0.4, (0.3, 1.1), 0.08, "trefles"),      # 7 tapis ras, trèfles
]


def herbs():
    """Planche de 4 x 2 touffes : une seule matière pour toutes les herbes de la carte."""
    sheet = Image.new("RGBA", (CELL * 4, CELL * 2))
    n = CELL * 2
    for index, (greens, counts, longs, wides, spread, open_, drops, dry, extra) in enumerate(TUFTS):
        rng = random.Random(100 + index)
        out = np.zeros((n, n, 4), np.float32)
        for layer in range(4):
            if layer < 2 and extra in ("plume", "massette"):  # les tiges à graines, derrière les brins
                for _ in range((6, 4)[layer] if extra == "plume" else (1, 1)[layer]):
                    foot = n / 2 + rng.gauss(0, spread * 0.6)
                    way = (foot - n / 2) / n + rng.gauss(0, 0.1)
                    tint = np.array(rng.choice(STRAW)) * rng.uniform(0.85, 1.05)
                    stem = rng.uniform(0.66, 0.8) * n
                    x, y, angle = blade(out, rng, foot, way, stem, 6 if extra == "plume" else 9, rng.uniform(-0.25, 0.25), tint if extra == "plume" else greens[1], 2.2)
                    if extra == "plume":
                        plume(out, rng, x, y, angle, rng.uniform(150, 210), tint * 1.05)
                    else:
                        reed(out, rng, x, y, angle, rng.uniform(100, 140))
            for _ in range(counts[layer]):
                if spread:
                    foot = n / 2 + max(-330, min(330, rng.gauss(0, spread)))
                    way = (foot - n / 2) / 330 * open_ + rng.gauss(0, open_)
                else:  # tapis : d'un bord à l'autre
                    foot, way = rng.uniform(30, n - 30), rng.gauss(0, open_)
                long = rng.uniform(*longs) * n * (1.0, 0.88, 0.7, 0.5)[layer]
                tint = np.array(rng.choice(STRAW if rng.random() < dry else greens)) * (0.66, 0.82, 0.95, 1.06)[layer] * rng.uniform(0.92, 1.08)
                blade(out, rng, foot, way, long, rng.uniform(*wides), rng.uniform(*drops) * (1 if way > 0 else -1), tint)
            if extra == "trefles":
                for _ in range(26):
                    x, y = rng.uniform(30, n - 30), n - rng.uniform(20, 150) * (1.1 - layer * 0.15)
                    turn, size = rng.uniform(-0.6, 0.6), rng.uniform(12, 17)
                    tint = np.array((82, 98, 62)) * (0.7, 0.85, 1.0, 1.12)[layer]
                    for k in (-1, 0, 1):
                        oval(out, x + math.sin(turn + k * 1.5) * size, y - math.cos(turn + k * 1.5) * size * 0.7, size, size * 0.72, turn + k * 1.5, tint * rng.uniform(0.94, 1.06))
            if extra == "fleurs" and layer > 1:
                for _ in range(1):
                    color, heart = rng.choice([((198, 194, 178), (168, 140, 70)), ((186, 160, 84), (140, 108, 56)), ((140, 122, 152), (96, 78, 104))])
                    x, y, _ = blade(out, rng, rng.uniform(60, n - 60), rng.gauss(0, 0.12), rng.uniform(170, 330), 5, rng.uniform(-0.3, 0.3), (92, 98, 62))
                    for k in range(7):  # vue de trois quarts
                        a = k * math.tau / 7
                        oval(out, x + math.sin(a) * 11, y - math.cos(a) * 7, 8, 5, a, np.array(color) * rng.uniform(0.92, 1.05))
                    oval(out, x, y, 5, 4, 0, heart)
        out[..., :3] *= 1.2
        cell = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA").resize((CELL, CELL), Image.LANCZOS)
        sheet.paste(bleed(cell), (index % 4 * CELL, index // 4 * CELL))
    return sheet


def soils(photos):
    """Tous les sols dans une image : une ligne par milieu, une colonne par variante. Godot en fait une pile de textures."""
    size = 1024
    sheet = Image.new("RGB", (size * 3, size * len(SOILS)))
    for row, (goal, keep, contrast, names) in enumerate(SOILS.values()):
        for column, name in enumerate(names):
            a = np.asarray(paint(tile(photos.load(name), size), 6, True), np.float32)
            a = a.mean(2, keepdims=True) + (a - a.mean(2, keepdims=True)) * keep
            mean = a.mean((0, 1))
            spread = min(1.0, 24.0 / a.mean(2).std())  # aucune variante ne doit être plus heurtée que les autres
            a = (a - mean) * contrast * spread * (np.mean(goal) / mean.mean()) ** 0.5 + np.array(goal, np.float32)
            sheet.paste(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)), (column * size, row * size))
    return sheet


SOILS_IMPORT = """[remap]

importer="2d_array_texture"
type="CompressedTexture2DArray"

[params]

compress/mode=2
compress/high_quality=true
mipmaps/generate=true
mipmaps/limit=-1
slices/horizontal=3
slices/vertical=%d
"""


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
        "rameau_chene": spray(photos), "branche_sapin": fir(photos), "herbe": grass(photos),
        "ecorce_bouleau": birch(photos), "ecorce_chene": tile(photos.load("Bark001"), 512), "ecorce_sapin": tile(photos.load("Bark014"), 512),
        "sol_mousse": tile(photos.load("Ground037"), 1024), "sol_feuilles": tile(photos.load("Ground023"), 1024),
    }
    for name, image in made.items():
        cut = image.mode == "RGBA"
        if name in BRUSH:
            if cut:
                alpha = soften(image.getchannel("A"), 1.0 if name == "branche_sapin" else 1.6)
                image = paint(bleed(image), BRUSH[name], False)
                image.putalpha(alpha)
            else:
                image = paint(image, BRUSH[name], True)
        image = grade(image, name)
        (bleed(image) if cut else image.convert("RGB")).save(out / f"{name}.png", optimize=True)
        note = out / f"{name}.png.import"
        if not note.exists():
            note.write_text(IMPORT % ("true" if cut else "false"))
    herbs().save(out / "herbes.png", optimize=True)
    soils(photos).save(out / "sols.webp", quality=90, method=6)
    for name, note in (("herbes.png", IMPORT % "true"), ("sols.webp", SOILS_IMPORT % len(SOILS))):
        if not (out / f"{name}.import").exists():
            (out / f"{name}.import").write_text(note)
    print("fait :", ", ".join(made), "herbes, sols")


if __name__ == "__main__":
    main()
