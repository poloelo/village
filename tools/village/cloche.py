"""Fabrique le coup de cloche de l'église : rendu/sons/cloche.ogg. Demande numpy et ffmpeg.
Lancer : python3 tools/village/cloche.py"""
import subprocess
from pathlib import Path
import numpy as np

RATE = 32000
LONG = 7.0  # s
NOTE = 262.0  # Hz, la note qu'on entend
# hauteur (par rapport à la note), force, durée (s) : les partiels d'une vraie cloche, la tierce est mineure
PARTIALS = [(0.5, 0.55, 3.2), (1.0, 0.8, 2.0), (1.2, 0.55, 1.5), (1.5, 0.28, 1.1), (2.0, 0.6, 0.9), (2.52, 0.22, 0.55), (3.01, 0.25, 0.45), (4.1, 0.16, 0.28), (5.4, 0.1, 0.18), (6.8, 0.07, 0.1)]

t = np.arange(int(RATE * LONG)) / RATE
wave = np.zeros_like(t)
for ratio, power, fade in PARTIALS:
    for shift in (-0.45, 0.45):  # deux voix presque justes : la cloche ondule
        wave += power * np.sin(2 * np.pi * (NOTE * ratio + shift * ratio) * t) * np.exp(-t / fade)
rng = np.random.default_rng(4)
wave += rng.normal(0, 1, t.size) * np.exp(-t / 0.012) * 0.35  # le battant
wave *= np.minimum(t / 0.002, 1.0) * np.minimum((LONG - t) / 0.6, 1.0)
wave = (wave / np.abs(wave).max() * 0.8 * 32767).astype("<i2")
out = Path(__file__).resolve().parents[2] / "rendu/sons/cloche.ogg"
out.parent.mkdir(parents=True, exist_ok=True)
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "3", str(out)], input=wave.tobytes(), check=True)
print("fait :", out, out.stat().st_size, "octets")
