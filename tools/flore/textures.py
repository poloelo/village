#!/usr/bin/env python3
"""Textures de la végétation, en deux styles, sur les mêmes formes et la même palette.

  photo : vraies photos libres (CC0) découpées, réduites, ramenées à la palette
  peint : tout est dessiné par ce script

Usage : python3 tools/flore/textures.py [--photos DOSSIER] [--out decor/flore/essais]
Les photos manquantes sont téléchargées dans DOSSIER (sources/flore par défaut, hors du dépôt). Voir docs/vegetation/SOURCES.md.
Il faut Pillow et numpy : pip install pillow numpy
"""
import argparse
import io
import math
import random
import urllib.request
import zipfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

BIG = 8  # on travaille 8 fois plus grand, puis on réduit
PHOTOS = ["LeafSet016", "Foliage001", "Foliage002", "Bark001"]

# --- Palettes : du plus sombre au plus clair. Les ombres changent de teinte, elles ne sont pas juste plus noires.
PALETTES = {
    "prairie": dict(vert="2f4a1c 456b1f 638c25 86a92c a9c234 cbd84a e9eb7a", sec="8a6a2a c49a3c ecd27a",
                    bois="2b1d1c 46302a 664636 8a6345 ad8558 cda877"),
    "foret_claire": dict(vert="16382a 1f5230 2f7034 47903a 67ae42 90c850 c2e07a", sec="6e5a26 a5882f d8bd5c",
                         bois="251a20 3e2a2b 5c4035 7d5b43 9f7a56 c19c72"),
    "foret_profonde": dict(vert="1d1738 1b2c4a 17454f 1c5f55 2d7d5c 4c9c68 85c088", sec="4a3a4c 78605a ab8f70",
                           bois="17122a 2a2038 413247 5c4a55 7b6766 9d8a7e"),
    "alpage": dict(vert="35563a 4e7a48 6f9a56 93b768 b5cf7d d3e399 eef4c0", sec="96804e c9b06e efdfa4",
                   bois="33292c 51423f 736055 96826f b7a48b d5c6a8"),
    "marais": dict(vert="1f2a1e 333f22 4d5628 6b702f 8b8a3a aca64e cfc878", sec="5a4526 8a6c34 bf9d56",
                   bois="1f1a1c 352c28 4f4236 6d5d48 8c7a5e ac9a78"),
}
FLOWERS = {"jaune": "a8741a f2c12e fff0a0", "blanc": "8c93b8 e4e8f2 ffffff", "violet": "4a2a86 8450cc c49cf0", "rose": "9a2c64 e05a96 ffb4d0"}
FLOWERS_IN = {"prairie": ["jaune", "blanc", "violet", "rose"], "foret_claire": ["blanc", "violet"], "foret_profonde": ["violet"],
              "alpage": ["blanc", "jaune", "rose"], "marais": ["jaune"]}


def ramp(text):
    return np.array([[int(c[k:k + 2], 16) for k in (0, 2, 4)] for c in text.split()], np.float32)


# --- Toile : une valeur (0 sombre, 1 clair), une matière (0 vert, 1 sec, 2 bois, 3 et plus fleurs), un masque

class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w * BIG, h * BIG
        self.value = np.zeros((self.h, self.w), np.float32)
        self.kind = np.zeros((self.h, self.w), np.uint8)
        self.alpha = np.zeros((self.h, self.w), bool)

    def put(self, x, y, mask, value, kind=0):
        """Colle un morceau dont le coin est en (x, y)."""
        h, w = mask.shape
        x0, y0, x1, y1 = max(x, 0), max(y, 0), min(x + w, self.w), min(y + h, self.h)
        if x1 <= x0 or y1 <= y0:
            return
        part = np.s_[y0 - y:y1 - y, x0 - x:x1 - x]
        here = np.s_[y0:y1, x0:x1]
        m = mask[part]
        self.value[here][m] = np.broadcast_to(value, mask.shape)[part][m]
        self.kind[here][m] = kind
        self.alpha[here] |= m

    def shade(self, x, y, mask, amount):
        """Ombre portée sur ce qui est déjà peint."""
        h, w = mask.shape
        x0, y0, x1, y1 = max(x, 0), max(y, 0), min(x + w, self.w), min(y + h, self.h)
        if x1 > x0 and y1 > y0:
            self.value[y0:y1, x0:x1][mask[y0 - y:y1 - y, x0 - x:x1 - x]] *= amount


def reduce(canvas, biome, grain=0.0):
    """Réduit à la taille finale, puis ramène chaque pixel à une couleur de la palette."""
    h, w = canvas.h // BIG, canvas.w // BIG
    cut = lambda a: a.reshape(h, BIG, w, BIG).transpose(0, 2, 1, 3).reshape(h, w, BIG * BIG)
    alpha = cut(canvas.alpha.astype(np.float32))
    full = alpha.mean(2)
    value = (cut(canvas.value) * alpha).sum(2) / np.maximum(alpha.sum(2), 1e-6)
    kinds = cut(canvas.kind.astype(np.float32))
    pal = PALETTES[biome]
    ramps = [ramp(pal["vert"]), ramp(pal["sec"]), ramp(pal["bois"])] + [ramp(FLOWERS[f]) for f in FLOWERS_IN[biome]]
    votes = np.stack([((kinds == k) * alpha).sum(2) for k in range(7)], 2)
    kind = votes.argmax(2) % len(ramps)
    kind = np.where(votes.argmax(2) >= len(ramps), 3, kind)
    if grain:
        bayer = np.array([[0, 2], [3, 1]], np.float32) / 4 - 0.375
        value = value + np.tile(bayer, (h // 2 + 1, w // 2 + 1))[:h, :w] * grain
    out = np.zeros((h, w, 4), np.uint8)
    for k, colors in enumerate(ramps):
        step = np.clip((value * len(colors)).astype(int), 0, len(colors) - 1)
        out[..., :3] = np.where((kind == k)[..., None], colors[step], out[..., :3])
    out[..., 3] = (full >= 0.42) * 255
    return Image.fromarray(bleed(out))


def bleed(out):
    """Étale la couleur sous les pixels vides : sinon un liseré noir apparaît de loin."""
    rgb, solid = out[..., :3].astype(np.float32), out[..., 3] > 0
    if not solid.any():
        return out
    for _ in range(24):
        total, count = np.zeros_like(rgb), np.zeros(solid.shape, np.float32)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            near = np.roll(solid, (dy, dx), (0, 1))
            total += np.roll(rgb, (dy, dx), (0, 1)) * near[..., None]
            count += near
        new = ~solid & (count > 0)
        rgb[new] = total[new] / count[new][:, None]
        solid = solid | new
    rgb[~solid] = rgb[solid].mean(0)
    out[..., :3] = rgb
    return out


# --- Photos

class Photos:
    def __init__(self, folder):
        self.folder = Path(folder)
        for name in PHOTOS:
            if not (self.folder / name).is_dir():
                print("téléchargement :", name)
                ask = urllib.request.Request(f"https://ambientcg.com/get?file={name}_1K-JPG.zip", headers={"User-Agent": "Mozilla/5.0"})
                with urllib.request.urlopen(ask, timeout=90) as answer:
                    zipfile.ZipFile(io.BytesIO(answer.read())).extractall(self.folder / name)
        self.leaves = self.pieces("LeafSet016", 250)
        self.blades = [p for p in self.pieces("Foliage001", 500) if p[0].shape[1] < 90]
        self.heads = self.pieces("Foliage002", 500)
        self.bark = self.load("Bark001", "Color").convert("L")

    def load(self, name, part):
        return Image.open(self.folder / name / f"{name}_1K-JPG_{part}.jpg")

    def pieces(self, name, tall):
        """Découpe chaque feuille de la planche : (lumière 0 à 1, masque, brun ou non)."""
        color = np.asarray(self.load(name, "Color").convert("RGB"), np.float32) / 255
        mask = np.asarray(self.load(name, "Opacity").convert("L")) > 128
        found = []
        for a, b in runs(mask.sum(1) > 3, tall):
            for c, d in runs(mask[a:b].sum(0) > 0, 14):
                m = mask[a:b, c:d]
                rows = np.where(m.any(1))[0]
                m, rgb = m[rows[0]:rows[-1] + 1], color[a:b, c:d][rows[0]:rows[-1] + 1]
                light = rgb @ np.array([0.3, 0.59, 0.11], np.float32)
                low, high = np.percentile(light[m], (4, 96))
                found.append((np.clip((light - low) / (high - low), 0, 1), m, rgb[..., 0] > rgb[..., 1] * 1.02))
        return found


def runs(line, least):
    """Débuts et fins des suites de vrais assez longues."""
    edge = np.flatnonzero(np.diff(np.concatenate(([0], line.astype(np.int8), [0]))))
    return [(a, b) for a, b in zip(edge[::2], edge[1::2]) if b - a >= least]


# --- Feuilles de chêne

def oak_shape():
    """Contour d'une feuille de chêne, pointe en haut, dans un carré de -1 à 1."""
    right = [(0.05, 1.0), (0.07, 0.72), (0.3, 0.62), (0.36, 0.42), (0.2, 0.3), (0.52, 0.2), (0.6, -0.04), (0.33, -0.12),
             (0.6, -0.3), (0.56, -0.56), (0.3, -0.58), (0.3, -0.84), (0.0, -1.0)]
    return right + [(-x, y) for x, y in reversed(right)]


def leaf_painted(size, angle, light):
    """Feuille peinte : une moitié au soleil, une à l'ombre, nervure sombre, bord clair."""
    n = int(size * 1.5)
    c, s = math.cos(angle), math.sin(angle)
    at = lambda p: (n / 2 + (p[0] * c - p[1] * s) * size / 2, n / 2 + (p[0] * s + p[1] * c) * size / 2)
    shape = Image.new("L", (n, n))
    ImageDraw.Draw(shape).polygon([at(p) for p in oak_shape()], fill=255)
    mask = np.asarray(shape) > 0
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32) - n / 2
    across = (xx * c + yy * s) / (size / 2)      # -1 à 1 en travers
    along = (-xx * s + yy * c) / (size / 2)      # -1 à la pointe, 1 à la tige
    sunny = 1.0 if (c - s * 0.6) > 0 else -1.0   # la moitié tournée vers le haut à gauche
    value = light + np.where(across * sunny < 0, 0.1, -0.09) - along * 0.1
    move = max(1, int(size * 0.07))
    rim = mask & ~np.roll(mask, (move, move), (0, 1))
    value = value + rim * 0.2
    value = np.where(np.abs(across) < 0.07, light - 0.2, value)
    return mask, value


def leaf_photo(photos, pick, size, angle, light):
    """Feuille photographiée, tournée et mise à la même taille ; elle garde ses nervures et ses taches."""
    value, mask, _ = photos.leaves[pick % len(photos.leaves)]
    w = max(2, int(size * mask.shape[1] / mask.shape[0]))
    turn = lambda a: np.asarray(Image.fromarray(a).resize((w, int(size)), Image.BOX).rotate(-math.degrees(angle), Image.BILINEAR, expand=True))
    return turn((mask * 255).astype(np.uint8)) > 127, light + (turn((value * 255).astype(np.uint8)) / 255.0 - 0.5) * 0.5


def branch(photos, seed):
    """Bouquet de chêne, 128 px pour 2 m : des feuilles du fond, sombres, vers celles du dessus, au soleil."""
    rng = random.Random(seed)
    canvas = Canvas(128, 128)
    middle = canvas.w / 2
    lobes = [(0.0, 0.0, 0.5)] # un cœur, et six touffes en couronne
    for k in range(6):
        turn, far = k * math.tau / 6 + rng.uniform(-0.3, 0.3), rng.uniform(0.4, 0.56)
        lobes.append((math.cos(turn) * far, math.sin(turn) * far * 0.9, rng.uniform(0.28, 0.4)))
    for layer in range(5):
        for k in range((44, 35, 28, 19, 12)[layer]):
            lx, ly, lr = lobes[(k + layer) % len(lobes)]
            turn, far = rng.uniform(0, math.tau), math.sqrt(rng.random()) * (1.12 - layer * 0.13)
            x, y = lx + math.cos(turn) * lr * far, ly + math.sin(turn) * lr * far - layer * 0.03
            size = rng.uniform(17, 23) * BIG
            angle = math.atan2(x, -y) * 0.75 + rng.uniform(-0.75, 0.75)
            light = 0.13 + layer * 0.135 - y * 0.2 - x * 0.07 + rng.uniform(-0.05, 0.05)
            pick = rng.randrange(99)
            mask, value = leaf_photo(photos, pick, size, angle, light) if photos else leaf_painted(size, angle, light)
            h, w = mask.shape
            px, py = int(middle + x * middle * 0.98 - w / 2), int(middle + y * middle * 0.98 - h / 2)
            canvas.shade(px + BIG, py + BIG * 2, mask, 0.62)
            canvas.put(px, py, mask, value)
    return canvas


# --- Hautes herbes

def blade(canvas, photos, pick, root, tip, bend, wide, light):
    """Brin courbe, de la racine à la pointe, peint ou habillé d'un vrai brin."""
    steps, across = int(abs(tip[1] - root[1]) * 1.6), max(6, int(wide * 1.6))
    t = np.linspace(0, 1, steps, dtype=np.float32)[:, None]
    s = np.linspace(-1, 1, across, dtype=np.float32)[None, :]
    x = root[0] + (tip[0] - root[0]) * t ** 2 + bend * np.sin(t * math.pi)
    y = root[1] + (tip[1] - root[1]) * (t - 0.12 * t ** 3 * abs(tip[0] - root[0]) / 100)
    kind = np.zeros((steps, across), np.uint8)
    value = np.maximum(light - 0.36 + t * 0.58, 0.16)  # le pied garde la couleur du sol
    if photos:
        strip, mask, brown = photos.blades[pick % len(photos.blades)]
        h, w = mask.shape
        row = ((1 - t[:, 0]) * (h - 1)).astype(int)
        left, count = mask.argmax(1)[row], mask.sum(1)[row]
        half = wide / 2 * np.clip(count / np.percentile(mask.sum(1), 90), 0.15, 1.2)[:, None]
        column = np.clip(left[:, None] + (s * 0.42 + 0.5) * count[:, None], 0, w - 1).astype(int)
        value = value + (strip[row[:, None], column] - 0.5) * 0.55
        kind = brown[row[:, None], column].astype(np.uint8)
    else:
        half = wide / 2 * np.minimum(1.0, (1 - t) * 2.6) * (0.75 + 0.25 * np.minimum(1, t * 5))
        value = value + np.where(s < -0.1, 0.12, -0.07) + (s < -0.62) * 0.12
        value = np.broadcast_to(value, (steps, across))
        kind[:] = (t > 0.86) & (pick % 4 == 0)
    px, py = (x + s * half).astype(int), np.broadcast_to(y, (steps, across)).astype(int)
    ok = (px >= 0) & (px < canvas.w) & (py >= 0) & (py < canvas.h)
    canvas.value[py[ok], px[ok]] = value[ok]
    canvas.kind[py[ok], px[ok]] = kind[ok]
    canvas.alpha[py[ok], px[ok]] = True


def head(canvas, photos, pick, at, size, lean):
    """Épi au bout d'une tige."""
    if photos:
        value, mask, _ = photos.heads[pick % len(photos.heads)]
        cut = int(mask.shape[0] * 0.55)
        w = int(size * mask.shape[1] / cut * 1.5)
        turn = lambda a: np.asarray(Image.fromarray(a[:cut]).resize((w, int(size)), Image.BOX).rotate(-math.degrees(lean), expand=True))
        m = turn((mask * 255).astype(np.uint8)) > 60
        canvas.put(int(at[0] - m.shape[1] / 2), int(at[1] - m.shape[0] * 0.8), m, 0.25 + turn((value * 255).astype(np.uint8)) / 255 * 0.7, 1)
        return
    for k in range(11):  # des grains en quinconce, de plus en plus petits
        up, side = k / 10, (-1, 1)[k % 2]
        r = BIG * (0.95 - up * 0.35)
        x = at[0] + math.sin(lean) * size * up + side * BIG * 1.15 * (1 - up)
        y = at[1] - math.cos(lean) * size * up
        for m in range(3):
            dot(canvas, x + side * m * BIG * 0.25, y - m * BIG * 0.7, r, (0.4, 0.75, 0.95)[m] - (side > 0) * 0.2, 1)


def dot(canvas, x, y, r, value, kind):
    n = int(r * 2) + 1
    yy, xx = np.mgrid[0:n, 0:n] - r
    canvas.put(int(x - r), int(y - r), xx * xx + yy * yy <= r * r, value, kind)


def flower(canvas, x, y, size, kind):
    """Cinq pétales et un cœur. Quelques pixels : pareil dans les deux styles."""
    for k in range(5):
        a = k * math.tau / 5 - 1.57
        dot(canvas, x + math.cos(a) * size * 0.62, y + math.sin(a) * size * 0.55, size * 0.52, 0.95 if k in (0, 4, 3) else 0.5, kind)
    dot(canvas, x, y, size * 0.4, 0.1 if kind != 4 else 0.6, kind if kind != 4 else 3)


def grass(photos, seed):
    """Deux touffes côte à côte, 64 x 96 px chacune pour 1 x 1,5 m : l'une nue, l'autre avec épis et fleurs."""
    rng = random.Random(seed)
    canvas = Canvas(128, 96)
    for part in range(2):
        one = Canvas(64, 96)
        floor = one.h - 1
        for layer in range(3):
            for k in range((15, 13, 10)[layer]):
                x = rng.gauss(32, 9) * BIG
                x = min(max(x, 8 * BIG), 56 * BIG)
                tall = rng.uniform(0.62, 0.95) * (1.0, 0.82, 0.58)[layer] * one.h
                lean = (x / BIG - 32) * rng.uniform(0.3, 0.95) * BIG + rng.uniform(-7, 7) * BIG
                tip = (min(max(x + lean, 2 * BIG), 62 * BIG), floor - tall)
                blade(one, photos, rng.randrange(99), (x, floor), tip, rng.uniform(-3, 3) * BIG, rng.uniform(2.7, 4.2) * BIG, 0.42 + layer * 0.13 + rng.uniform(-0.07, 0.07))
                if part == 1 and layer == 0 and k % 4 == 0:
                    head(one, photos, k, (tip[0], tip[1] + 6 * BIG), 15 * BIG, lean / BIG * 0.02)
        if part == 1:
            for k in range(5):
                flower(one, rng.uniform(12, 52) * BIG, rng.uniform(16, 50) * BIG, rng.uniform(3.0, 4.0) * BIG, 3 + k % 4)
        here = np.s_[:, part * one.w:(part + 1) * one.w]
        canvas.value[here], canvas.kind[here], canvas.alpha[here] = one.value, one.kind, one.alpha
    return canvas


# --- Écorce de chêne, 128 px pour 2 m, raccordée sur les quatre bords

def bark(photos, seed):
    canvas = Canvas(128, 128)
    canvas.kind[:] = 2
    canvas.alpha[:] = True
    if photos:
        bark_image = photos.bark  # 1 m de vraie écorce, déjà raccordée sur ses bords
        if bark_image.width < bark_image.height:  # on n'en garde qu'un carré : fondu pour raccorder le haut et le bas
            whole, n, fade = np.asarray(bark_image, np.float32), bark_image.width, np.linspace(0, 1, 60, dtype=np.float32)[:, None]
            part = whole[:n].copy()
            part[:60] = part[:60] * fade + whole[n:n + 60] * (1 - fade)
            bark_image = Image.fromarray(part.astype(np.uint8))
        image = np.asarray(bark_image.resize((canvas.w, canvas.h), Image.LANCZOS), np.float32)
        low, high = np.percentile(image, (3, 97))
        canvas.value = np.clip((image - low) / (high - low), 0, 1) * 0.85 + 0.05
        # une photo réduite devient grise et plate : on creuse les fentes
        soft = np.asarray(bark_image.resize((16, 16), Image.BOX).resize((canvas.w, canvas.h), Image.BICUBIC), np.float32)
        canvas.value = np.clip(canvas.value + (image - soft) / 255 * 0.9, 0, 1)
        return canvas
    # Peinte : des plaques allongées séparées par des fentes, chacune claire à gauche et sombre à droite.
    rng = random.Random(seed)
    n = canvas.w
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32) / n
    wave = lambda a, b, shift: np.sin(math.tau * (a * xx + b * yy) + shift)  # ondes entières : elles se raccordent
    px = xx + 0.009 * wave(1, 2, 1.0) + 0.006 * wave(2, 6, 4.0) + 0.004 * wave(5, 13, 2.0)
    py = yy + 0.03 * wave(3, 1, 0.5) + 0.016 * wave(7, 2, 3.0)
    near, second = np.full((n, n), 9.0, np.float32), np.full((n, n), 9.0, np.float32)
    side, tone = np.zeros((n, n), np.float32), np.zeros((n, n), np.float32)
    columns, rows = 8, 3
    for c in range(columns):
        for r in range(rows):
            x = (c + 0.5 + rng.uniform(-0.2, 0.2)) / columns
            y = (r + (c % 2) * 0.5 + rng.uniform(-0.3, 0.3)) / rows
            dx = (px - x + 0.5) % 1 - 0.5
            dy = (py - y + 0.5) % 1 - 0.5
            far = np.abs(dx * columns) ** 1.2 + (np.abs(dy) * rows * 0.78) ** 2.6  # plaques longues, bouts carrés
            first = far < near
            second = np.where(first, near, np.minimum(second, far))
            side, tone = np.where(first, dx * columns, side), np.where(first, rng.uniform(-0.09, 0.09), tone)
            near = np.where(first, far, near)
    edge = second - near  # 0 dans la fente
    value = 0.52 + tone
    value += np.where((edge < 0.42) & (side < -0.05), 0.2, 0) - np.where((edge < 0.4) & (side > 0.05), 0.17, 0)
    value += np.where((edge < 0.24) & (side < -0.15), 0.14, 0)
    grain = np.sin(math.tau * 19 * px + 2.5 * wave(1, 1, 0) + 3 * tone * 20) * wave(3, 2, tone * 30)
    value -= np.where((grain > 0.62) & (edge > 0.3), 0.15, 0)
    canvas.value = np.where(edge < 0.1, 0.05, np.where(edge < 0.17, value - 0.16, value)).astype(np.float32)
    return canvas


IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=0
mipmaps/generate=true
mipmaps/limit=-1
process/fix_alpha_border=true
mipmaps/preserve_alpha_test_coverage=true
detect_3d/compress_to=0
"""  # sans perte, avec des images réduites pour le lointain où le feuillage ne maigrit pas


def main():
    ask = argparse.ArgumentParser()
    ask.add_argument("--photos", default="sources/flore")
    ask.add_argument("--out", default="decor/flore/essais")
    args = ask.parse_args()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    for style, photos in (("photo", Photos(args.photos)), ("peint", None)):
        for name, canvas in (("feuilles", branch(photos, 4)), ("herbe", grass(photos, 11)), ("ecorce", bark(photos, 3))):
            for biome in PALETTES:
                path = out / f"{name}_{style}_{biome}.png"
                reduce(canvas, biome, 0.07 if photos else 0.0).save(path, optimize=True)
                if not Path(f"{path}.import").exists():
                    Path(f"{path}.import").write_text(IMPORT)
        print(style, "fait")


if __name__ == "__main__":
    main()
