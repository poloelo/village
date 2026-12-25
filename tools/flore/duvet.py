"""Dessine les touffes d'herbe duveteuses dans decor/flore/duvet/ : deux dessins côte à côte par herbe, en gros pixels.
Rouge : clarté. Vert : fleur ou épi. Bleu : laquelle des deux couleurs de fleur. Les couleurs viennent de la matière.
Lancer : python3 tools/flore/duvet.py, puis godot --headless --path . --import, puis duvet_maker.gd."""
import math
import random
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[2] / "decor/flore/duvet"
FINE = 6  # dessiné plus grand, puis réduit
TONES = 7  # niveaux de clarté gardés : des aplats, comme au pinceau

# largeur, hauteur (px), brins, demi-largeur d'un brin (px), courbure, bosse (0 : plat, 1 : boule), fleurs, genre de fleur
HERBS = [
    (68, 68, 150, 2.6, 0.30, 0.55, 0, ""),       # 0 sous-bois
    (68, 68, 140, 3.0, 0.42, 0.60, 0, ""),       # 1 sous-bois, large
    (76, 100, 190, 2.5, 0.26, 0.45, 9, "epi"),   # 2 prairie, épis
    (76, 96, 180, 2.7, 0.34, 0.50, 6, "epi"),    # 3 prairie sèche
    (68, 116, 120, 3.0, 0.16, 0.35, 4, "massette"),  # 4 marais
    (76, 58, 150, 2.8, 0.55, 0.65, 0, ""),       # 5 forêt profonde, retombante
    (60, 34, 130, 2.2, 0.30, 0.30, 3, "fleur"),  # 6 tapis fleuri
    (60, 24, 120, 2.6, 0.30, 0.30, 0, ""),       # 7 tapis de sous-bois
]


def blade(pen, x, base, tall, lean, half, tone):
    left, right = [], []
    for k in range(9):
        t = k / 8
        w = half * FINE * (1 - t) ** 0.6 * (0.75 + 0.5 * t)
        px, py = x + lean * t * t, base - tall * (t - 0.12 * abs(lean) / max(tall, 1) * t * t)
        left.append((px - w, py))
        right.append((px + w, py))
    pen.polygon(left + right[::-1], fill=(tone, 0, 0, 255))


def tuft(dice, wide, high, count, half, bend, dome, flowers, kind):
    image = Image.new("RGBA", (wide * FINE, high * FINE), (150, 0, 0, 0))
    pen = ImageDraw.Draw(image)
    w, h = wide * FINE, high * FINE
    top = 0.78 if flowers else 0.97
    # Une masse pleine d'abord : jamais de jour entre les brins du bas.
    body = [(w * 0.08, h)] + [(w * (0.08 + 0.84 * k / 20), h - h * top * 0.6 * (1 - dome * (k / 10 - 1) ** 2)) for k in range(21)] + [(w * 0.92, h)]
    pen.polygon(body, fill=(112, 0, 0, 255))
    stems = []
    for _ in range(flowers):
        x = dice.uniform(0.2, 0.8)
        stems.append((x, dice.uniform(0.82, 0.97), (x - 0.5) * bend * w * 0.8))
    for x, up, lean in stems if kind != "fleur" else []:
        pen.line([(x * w, h), (x * w + lean * 0.4, h * (1 - up * 0.6)), (x * w + lean, h * (1 - up))], fill=(170, 0, 0, 255), width=int(FINE * 1.3))
    rows = sorted((dice.random() for _ in range(count)), reverse=True)  # 1 : au fond et haut, 0 : devant et court
    for deep in rows:
        side = dice.uniform(-1, 1)
        x = w * (0.5 + side * 0.36)
        lean = (side * 0.75 + dice.uniform(-0.5, 0.5)) * bend * w * 0.42
        room = w * 0.5 - 3 * FINE - abs(x - w * 0.5)
        lean = max(-room, min(room, lean)) if side * lean > 0 else lean
        tall = h * top * (0.3 + 0.7 * deep) * (1 - dome * 0.7 * side * side) * dice.uniform(0.86, 1.0)
        tone = 200 - 62 * deep + dice.uniform(-14, 14)
        blade(pen, x, h, tall, lean, half * dice.uniform(0.85, 1.25), int(tone))
    for n, (x, up, lean) in enumerate(stems):
        hue = 255 if n % 3 == 2 else 0
        cx, cy = x * w + lean, h * (1 - up)
        if kind == "fleur":
            r = 1.7 * FINE
            pen.line([(cx, cy), (cx, h)], fill=(170, 0, 0, 255), width=int(FINE * 1.2))
            pen.rectangle([cx - r, cy, cx + r, cy + 2 * r], fill=(235, 255, hue, 255))
        else:
            long, r = (15 * FINE, 1.9 * FINE) if kind == "massette" else (13 * FINE, 1.9 * FINE)
            for k in range(6):
                y = cy + long * k / 6
                q = r if kind == "massette" else r * (0.55 + 0.6 * math.sin(math.pi * (k + 1) / 7)) * (1.15 if k % 2 else 0.8)
                pen.rectangle([cx - q - lean * 0.02 * k, y, cx + q - lean * 0.02 * k, y + long / 6], fill=(235 - 14 * k, 255, 0, 255))
    small = image.resize((wide, high), Image.BOX)
    out = Image.new("RGBA", small.size)
    for y in range(high):
        for x in range(wide):
            r, g, b, a = small.getpixel((x, y))
            r = round(r / 255 * TONES) * 255 // TONES
            out.putpixel((x, y), (r, 255 if g > 110 else 0, 255 if b > 110 else 0, 255 if a > 128 else 0))
    return out


NOTE = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=0
mipmaps/generate=true
mipmaps/preserve_alpha_test_coverage=true
mipmaps/alpha_test_threshold=0.5
process/fix_alpha_border=true
detect_3d/compress_to=0
"""

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for n, (wide, high, *rest) in enumerate(HERBS):
        dice = random.Random(300 + n)
        sheet = Image.new("RGBA", (wide * 2, high))
        for k in range(2):
            sheet.paste(tuft(dice, wide, high, *rest), (k * wide, 0))
        sheet.save(OUT / f"duvet_{n}.png", optimize=True)
        note = OUT / f"duvet_{n}.png.import"
        if not note.exists():
            note.write_text(NOTE)
    print("fait :", len(HERBS), "herbes")
