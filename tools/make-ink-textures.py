#!/usr/bin/env python3
"""Draws the two tiling pen-and-wash textures of the 3D view (needs Pillow and numpy).

    python3 -I tools/make-ink-textures.py [out_dir]

ink-hatch.png (256): R = slanting pen hatching, G = the crossing hatch for deep shade,
                     B = loose scribbled loops (leaves, wool, fur).
ink-ground.png (512): R = grass ticks, G = dry earth (cracks, pebbles), B = watercolour mottling,
                      A = water ripples. White is ink, black is bare paper.
"""
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

SS = 4  # supersampling


class Sheet:
    """One tiling greyscale layer: every stroke is drawn on all wrapped copies."""

    def __init__(self, size):
        self.n = size * SS
        self.size = size
        self.img = Image.new("L", (self.n, self.n), 0)
        self.d = ImageDraw.Draw(self.img)

    def stroke(self, pts, width, ink=255, taper=True):
        """A pen stroke through pts (tile units 0..size), thick in the middle and thin at the ends."""
        m = len(pts)
        for ox in (-self.n, 0, self.n):
            for oy in (-self.n, 0, self.n):
                for i, (x, y) in enumerate(pts):
                    t = i / max(1, m - 1)
                    w = width * SS * 0.5 * ((0.35 + 0.65 * math.sin(math.pi * t)) if taper else 1.0)
                    cx, cy = x * SS + ox, y * SS + oy
                    if -w <= cx <= self.n + w and -w <= cy <= self.n + w:
                        self.d.ellipse((cx - w, cy - w, cx + w, cy + w), fill=ink)

    def done(self):
        return np.asarray(self.img.resize((self.size, self.size), Image.LANCZOS))


def line(rng, x, y, ang, length, wobble=0.6, bend=0.0):
    """Points of a slightly unsteady line."""
    n = max(4, int(length * SS / 1.5))
    ph = rng.random() * 6.28
    out = []
    for i in range(n):
        t = i / (n - 1)
        off = wobble * math.sin(ph + t * 5.0) + bend * math.sin(math.pi * t)
        out.append((x + math.cos(ang) * length * t - math.sin(ang) * off,
                    y + math.sin(ang) * length * t + math.cos(ang) * off))
    return out


def hatch(size, slope, rows, rng):
    """Rows of broken parallel strokes. slope +1 or -1 keeps the 45 degree lines tiling."""
    s = Sheet(size)
    gap = size / rows
    for r in range(rows):
        x = rng.random() * size
        run = 0.0
        while run < size * math.sqrt(2) * 0.96:
            ln = rng.uniform(38, 95)
            c = r * gap + rng.uniform(-0.8, 0.8)
            px = (x + run / math.sqrt(2)) % size
            py = (c + slope * (x + run / math.sqrt(2))) % size
            s.stroke(line(rng, px, py, slope * math.pi / 4, ln, 0.5), rng.uniform(1.9, 2.7))
            run += ln + rng.uniform(3, 12)
    return s.done()


def loops(size, rng):
    """Scribbled open loops, as a pen does leaves and fleece."""
    s = Sheet(size)
    placed = []
    for _ in range(4000):
        x, y = rng.random() * size, rng.random() * size
        if any(min(abs(x - a), size - abs(x - a)) ** 2 + min(abs(y - b), size - abs(y - b)) ** 2 < 19 ** 2 for a, b in placed):
            continue
        placed.append((x, y))
        r = rng.uniform(6.5, 11)
        a0 = rng.uniform(2.4, 4.4)
        sweep = rng.uniform(2.4, 3.9)
        k = 60
        s.stroke([(x + math.cos(a0 + sweep * i / k) * r, y + math.sin(a0 + sweep * i / k) * r * 0.75) for i in range(k)], rng.uniform(1.7, 2.6))
    return s.done()


def grass(size, rng):
    s = Sheet(size)
    for _ in range(46):
        x, y = rng.random() * size, rng.random() * size
        for k in range(rng.randint(2, 5)):
            a = -math.pi / 2 + (k - 1.5) * 0.28 + rng.uniform(-0.12, 0.12)
            ln = rng.uniform(9, 20)
            s.stroke(line(rng, x + (k - 1.5) * 3.5, y, a, ln, 0.2, rng.uniform(-2, 2)), rng.uniform(1.6, 2.4), rng.randint(150, 255))
    for _ in range(60):
        s.stroke(line(rng, rng.random() * size, rng.random() * size, rng.uniform(-0.2, 0.2), rng.uniform(5, 16), 0.4), 1.4, rng.randint(80, 160))
    return s.done()


def earth(size, rng):
    s = Sheet(size)
    for _ in range(34):  # pebbles: an open ring with a shaded underside
        x, y, r = rng.random() * size, rng.random() * size, rng.uniform(2.5, 7)
        k = 40
        s.stroke([(x + math.cos(5.6 * i / k - 0.4) * r, y + math.sin(5.6 * i / k - 0.4) * r * 0.6) for i in range(k)], 1.7, rng.randint(140, 235))
        s.stroke(line(rng, x - r, y + r * 0.9, 0.05, r * 2.4, 0.2), 1.5, 150)
    for _ in range(16):  # short dry cracks
        x, y, a = rng.random() * size, rng.random() * size, rng.uniform(-0.5, 0.5)
        for _k in range(rng.randint(2, 4)):
            ln = rng.uniform(10, 26)
            s.stroke(line(rng, x, y, a, ln, 0.8), 1.7, rng.randint(120, 210), taper=False)
            x, y, a = x + math.cos(a) * ln, y + math.sin(a) * ln, a + rng.uniform(-0.8, 0.8)
    for _ in range(150):  # stipple
        s.stroke([(rng.random() * size, rng.random() * size)], rng.uniform(3, 5), rng.randint(90, 200))
    return s.done()


def ripples(size, rng):
    s = Sheet(size)
    for _ in range(54):
        s.stroke(line(rng, rng.random() * size, rng.random() * size, 0.0, rng.uniform(28, 90), rng.uniform(1.2, 2.6)), rng.uniform(1.7, 2.6), rng.randint(130, 255))
    return s.done()


def mottle(size, seed):
    """Tiling cloudy noise with the harder edges of drying watercolour."""
    g = np.random.default_rng(seed)
    f = np.fft.fftfreq(size)[:, None] ** 2 + np.fft.fftfreq(size)[None, :] ** 2
    f[0, 0] = 1.0
    spec = np.fft.fft2(g.standard_normal((size, size))) / f ** 0.85
    spec[0, 0] = 0.0
    v = np.fft.ifft2(spec).real
    v = (v - v.min()) / (v.max() - v.min())
    edge = np.exp(-((v - 0.52) / 0.018) ** 2) * 0.16
    grain = g.standard_normal((size, size)) * 0.025
    return (np.clip(v * 0.9 + edge + grain, 0, 1) * 255).astype(np.uint8)


def main():
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "view3d"
    rng = random.Random(7)
    Image.fromarray(np.dstack([hatch(256, 1, 22, rng), hatch(256, -1, 22, rng), loops(256, rng)])).save(out / "ink-hatch.png")
    Image.fromarray(np.dstack([grass(512, rng), earth(512, rng), mottle(512, 3), ripples(512, rng)]), "RGBA").save(out / "ink-ground.png")


if __name__ == "__main__":
    main()
