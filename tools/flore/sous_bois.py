#!/usr/bin/env python3
"""Planches du sous-bois : fougère, ronce, lierre, fleurs de talus. Dessinées ici, sans photo, puis peintes comme le reste.

Usage : python3 tools/flore/sous_bois.py [--out decor/flore/sous_bois]
"""
import argparse
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ambiance import IMPORT, bleed, paint  # noqa: E402

BIG = 2  # dessin en double, puis réduit


def shade(color, k):
    return tuple(int(max(0, min(255, c * k))) for c in color) + (255,)


def turn(points, at, angle, size=1.0):
    c, s = math.cos(angle), math.sin(angle)
    return [(at[0] + (x * c - y * s) * size, at[1] + (x * s + y * c) * size) for x, y in points]


def blade(length, wide, teeth=0, tip=1.0):
    """Feuille couchée sur +x, de la tige à la pointe."""
    left = []
    count = 14
    for k in range(count + 1):
        t = k / count
        w = wide * math.sin(math.pi * t ** (0.75 * tip)) ** 0.8 if 0 < t < 1 else 0
        if teeth and k % 2:
            w *= 1 + teeth
        left.append((t * length, -w))
    return left + [(x, -y) for x, y in reversed(left)]


def leaf(draw, at, angle, length, wide, color, teeth=0, vein=True):
    draw.polygon(turn(blade(length, wide, teeth), at, angle), fill=shade(color, 1.0))
    draw.polygon(turn([p for p in blade(length, wide, teeth) if p[1] >= 0], at, angle), fill=shade(color, 0.82))
    if vein:
        end = turn([(length * 0.92, 0)], at, angle)[0]
        draw.line([at, end], fill=shade(color, 1.3), width=max(1, int(wide * 0.09)))
        for k in range(1, 5):
            for side in (-1, 1):
                a, b = turn([(length * k * 0.18, 0), (length * (k * 0.18 + 0.14), side * wide * 0.7)], at, angle)
                draw.line([a, b], fill=shade(color, 1.14), width=max(1, int(wide * 0.05)))


def fern(dice):
    w, h = 512 * BIG, 1024 * BIG
    image = Image.new("RGBA", (w, h))
    draw = ImageDraw.Draw(image)
    foot, count = h * 0.985, 23
    for k in range(count):
        t = 0.16 + 0.84 * k / count
        long = w * 0.47 * min(1.0, (t - 0.08) / 0.2) ** 0.7 * (1 - t) ** 0.62 * 1.12
        y = foot - t * (h * 0.965)
        for side in (-1, 1):
            way = -math.pi / 2 + side * (1.2 - 0.35 * t) + dice.uniform(-0.04, 0.04)
            color = [c * dice.uniform(0.88, 1.12) for c in (92, 112, 58)]
            reach = min(long, w * 0.47)
            bits = max(4, int(reach / (17 * BIG)))
            for n in range(bits):
                s = (n + 0.5) / bits
                at = (w / 2 + math.cos(way) * reach * s, y + math.sin(way) * reach * s + s * s * reach * 0.1)
                size = min(reach * 0.2, 34 * BIG) * (1 - s) ** 0.7 + 5 * BIG
                for half in (-1, 1):
                    leaf(draw, at, way + half * 1.05, size, size * 0.3, [c * (0.8 + 0.3 * s + (0.08 if half < 0 else 0)) for c in color], vein=False)
            end = (w / 2 + math.cos(way) * reach, y + math.sin(way) * reach + reach * 0.1)
            draw.line([(w / 2, y), end], fill=shade((110, 118, 66), 1), width=2 * BIG)
    draw.line([(w / 2, h), (w / 2, h * 0.03)], fill=shade((104, 92, 56), 1), width=5 * BIG)
    return image.resize((w // BIG, h // BIG), Image.LANCZOS)


def bramble(dice):
    s = 512 * BIG
    image = Image.new("RGBA", (s, s))
    draw = ImageDraw.Draw(image)
    stem = [(s * 0.5 + math.sin(k * 0.5) * s * 0.03, s * (1 - k / 10)) for k in range(11)]
    draw.line(stem, fill=shade((104, 66, 54), 1), width=7 * BIG)
    for k in range(9, 0, -1):
        at = stem[k]
        side = 1 if k % 2 else -1
        way = -math.pi / 2 + side * dice.uniform(0.7, 1.15) * (0.4 if k == 9 else 1)
        end = (at[0] + math.cos(way) * s * 0.14, at[1] + math.sin(way) * s * 0.1)
        draw.line([at, end], fill=shade((104, 74, 54), 1), width=4 * BIG)
        color = [c * dice.uniform(0.85, 1.15) for c in dice.choice([(80, 98, 54), (72, 92, 52), (88, 98, 50), (112, 82, 50)])]
        for lean in (-1.0, 1.0, 0.0):
            leaf(draw, end, way + lean, s * (0.14 if lean else 0.18), s * 0.05, [c * (0.9 if lean else 1.05) for c in color], 0.16)
    for _ in range(4):
        x, y = dice.uniform(s * 0.25, s * 0.75), dice.uniform(s * 0.15, s * 0.7)
        color = dice.choice([(46, 36, 48), (120, 44, 42), (52, 38, 52)])
        for n in range(9):
            a, r = n * 2.4, (n ** 0.5) * 5 * BIG
            c = (x + math.cos(a) * r, y + math.sin(a) * r)
            q = 5.5 * BIG
            draw.ellipse([c[0] - q, c[1] - q, c[0] + q, c[1] + q], fill=shade(color, 0.85 + 0.05 * n))
            draw.ellipse([c[0] - q * 0.5, c[1] - q * 0.7, c[0], c[1] - q * 0.2], fill=shade(color, 1.9))
    return image.resize((512, 512), Image.LANCZOS)


def ivy(dice):
    s = 512 * BIG
    image = Image.new("RGBA", (s, s))
    draw = ImageDraw.Draw(image)
    vines = []
    for k in range(5):
        x, y, way, line = s * (0.18 + k * 0.16), s * 1.0, -math.pi / 2, []
        while y > s * dice.uniform(0.02, 0.16) and len(line) < 40:
            line.append((x, y))
            way += dice.uniform(-0.4, 0.4) + (-math.pi / 2 - way) * 0.3
            x, y = min(max(x + math.cos(way) * s * 0.045, s * 0.08), s * 0.92), y + math.sin(way) * s * 0.045
        draw.line(line, fill=shade((86, 70, 52), 1), width=5 * BIG)
        vines += [(p, dice.random()) for p in line]
    dice.shuffle(vines)
    shape = [(0, 0), (-0.18, -0.34), (0.16, -0.3), (0.2, -0.62), (0.5, -0.32), (1.0, 0), (0.5, 0.32), (0.2, 0.62), (0.16, 0.3), (-0.18, 0.34)]
    for (x, y), luck in vines * 2:
        size = s * dice.uniform(0.05, 0.085)
        at = (min(max(x + dice.uniform(-0.06, 0.06) * s, size), s - size), min(max(y + dice.uniform(-0.04, 0.04) * s, size), s - size))
        way = math.pi / 2 + dice.uniform(-1.1, 1.1)
        color = [c * (0.72 + 0.5 * luck) * dice.uniform(0.92, 1.08) for c in (70, 92, 56)]
        draw.polygon(turn(shape, at, way, size * 1.12), fill=shade(color, 0.6))
        draw.polygon(turn(shape, at, way, size), fill=shade(color, 1.0))
        for tip in ((0.85, 0), (0.2, -0.5), (0.2, 0.5)):
            draw.line([at, turn([tip], at, way, size)[0]], fill=shade(color, 1.35), width=2 * BIG)
    return image.resize((512, 512), Image.LANCZOS)


def flowers(dice):
    """Quatre plantes côte à côte : digitale, marguerites, lavande, coquelicots."""
    w, h = 256 * BIG, 512 * BIG
    sheet = Image.new("RGBA", (w * 4, h))
    for cell in range(4):
        image = Image.new("RGBA", (w, h))
        draw = ImageDraw.Draw(image)
        for _ in range(16): # les feuilles du pied
            way = -math.pi / 2 + dice.uniform(-1.0, 1.0)
            color = [c * dice.uniform(0.8, 1.15) for c in ((86, 102, 58), (82, 100, 56), (104, 112, 88), (92, 104, 62))[cell]]
            thin = (0.16, 0.1, 0.05, 0.1)[cell]
            long = h * dice.uniform(0.18, 0.34)
            leaf(draw, (w * dice.uniform(0.42, 0.58), h * 0.99), way, min(long, w * 0.44 / max(0.25, abs(math.cos(way)))), long * thin, color)
        for k in range((3, 8, 13, 7)[cell]):
            x = w * dice.uniform(0.3, 0.7)
            top = (min(max(x + w * dice.uniform(-0.2, 0.2), w * 0.14), w * 0.86), h * dice.uniform(0.08, 0.3 if cell != 1 else 0.42))
            foot = (w * 0.5 + (x - w * 0.5) * 0.4, h)
            bend = lambda t: (foot[0] + (top[0] - foot[0]) * t ** 1.6, foot[1] + (top[1] - foot[1]) * t)
            draw.line([bend(t / 10) for t in range(11)], fill=shade((92, 104, 62), dice.uniform(0.85, 1.1)), width=3 * BIG)
            if cell == 0:
                for n in range(15):
                    t = n / 14
                    c = bend(1 - t * 0.55)
                    q = w * (0.022 + 0.042 * t)
                    side = -1 if n % 2 else 1
                    color = [v * dice.uniform(0.88, 1.1) for v in (146, 92, 122)]
                    draw.polygon(turn([(0, -q * 0.5), (q * 1.9, -q), (q * 2.1, 0), (q * 1.9, q), (0, q * 0.5)], c, math.pi / 2 - side * 1.0), fill=shade(color, 1))
                    tip = turn([(q * 1.8, 0)], c, math.pi / 2 - side * 1.0)[0]
                    draw.ellipse([tip[0] - q * 0.5, tip[1] - q * 0.4, tip[0] + q * 0.5, tip[1] + q * 0.4], fill=shade(color, 1.4))
            elif cell == 1:
                r = w * dice.uniform(0.07, 0.095)
                flat = dice.uniform(0.6, 1.0)
                for n in range(13):
                    a = n * math.tau / 13
                    p = [(px, py) for px, py in turn(blade(r, r * 0.2), (0, 0), a)]
                    draw.polygon([(top[0] + px, top[1] + py * flat) for px, py in p], fill=shade((206, 200, 182), dice.uniform(0.88, 1.08)))
                draw.ellipse([top[0] - r * 0.33, top[1] - r * 0.33 * flat, top[0] + r * 0.33, top[1] + r * 0.33 * flat], fill=shade((190, 150, 66), 1))
            elif cell == 2:
                for n in range(13):
                    c = bend(1 - n * 0.026)
                    q = w * (0.014 + 0.013 * math.sin(math.pi * (n + 1) / 15))
                    for side in (-1, 1):
                        draw.ellipse([c[0] + side * q * 0.8 - q, c[1] - q * 1.2, c[0] + side * q * 0.8 + q, c[1] + q], fill=shade((116, 104, 142), dice.uniform(0.8, 1.2)))
            else:
                r = w * dice.uniform(0.08, 0.115)
                for n, k2 in ((0, 0.8), (1, 0.92), (2, 1.08)):
                    dx = (n - 1) * r * 0.5
                    draw.ellipse([top[0] + dx - r * 0.72, top[1] - r * 0.7, top[0] + dx + r * 0.72, top[1] + r * 0.6], fill=shade((138, 70, 55), k2 * dice.uniform(0.95, 1.05)))
                draw.ellipse([top[0] - r * 0.24, top[1] - r * 0.2, top[0] + r * 0.24, top[1] + r * 0.24], fill=shade((48, 40, 42), 1))
        sheet.paste(image, (cell * w, 0))
    return sheet.resize((1024, 512), Image.LANCZOS)


def main():
    ask = argparse.ArgumentParser()
    ask.add_argument("--out", default="decor/flore/sous_bois")
    out = Path(ask.parse_args().out)
    out.mkdir(parents=True, exist_ok=True)
    for name, make, brush in (("fougere", fern, 2), ("ronce", bramble, 3), ("lierre", ivy, 3), ("fleurs", flowers, 2)):
        image = bleed(make(random.Random(name)))
        painted = paint(image, brush, False).convert("RGBA")
        painted.putalpha(image.getchannel("A"))
        bleed(painted).save(out / f"{name}.png", optimize=True)
        note = out / f"{name}.png.import"
        if not note.exists():
            note.write_text(IMPORT % "true")
    print("fait")


if __name__ == "__main__":
    main()
