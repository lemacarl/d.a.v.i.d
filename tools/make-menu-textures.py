#!/usr/bin/env python3
"""Draws the parchment boxes of the menus as nine-patch pictures (needs Pillow).

    python3 -I tools/make-menu-textures.py [out_dir]

box-normal, box-chosen (the picked mode), box-off (cannot be opened), box-panel (behind the pause menu) and
box-focus (the gold frame drawn over the box that has focus). The corners are 32 px; see theme/shepherd-theme.tres.
"""
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

SS = 4
SIZE = 128
GLOW = 16  # room around box-focus for its glow


def edge(inset, wobble, seed, size=SIZE):
    """The outline of a sheet with cut-in corners, drawn by an unsteady hand."""
    rng = random.Random(seed)
    phase = [rng.uniform(0, math.tau) for _ in range(4)]
    a, b, cut = inset, size - inset, 9
    corners = [(a + cut, a), (b - cut, a), (b, a + cut), (b, b - cut), (b - cut, b), (a + cut, b), (a, b - cut), (a, a + cut)]
    out = []
    for i, (x0, y0) in enumerate(corners):
        x1, y1 = corners[(i + 1) % 8]
        for k in range(24):
            t = k / 24
            w = wobble * math.sin(math.pi * t) * math.sin(t * 9 + phase[i % 4])
            nx, ny = (0, 1) if y0 == y1 else ((1, 0) if x0 == x1 else (0, 0))
            out.append(((x0 + (x1 - x0) * t + nx * w) * SS, (y0 + (y1 - y0) * t + ny * w) * SS))
    return out


def line(d, pts, color, width):
    d.line(pts + pts[:2], fill=color, width=round(width * SS), joint="curve")


def box(fill, ink, inner, seed):
    im = Image.new("RGBA", (SIZE * SS, SIZE * SS), ink[:3] + (0,))
    d = ImageDraw.Draw(im)
    pts = edge(4, 1.6, seed)
    d.polygon(pts, fill=fill)
    line(d, pts, ink, 3.2)
    line(d, edge(11, 1.0, seed + 1), inner, 1.4)
    return im.resize((SIZE, SIZE), Image.LANCZOS)


def focus():
    full = SIZE + GLOW * 2
    gold = (255, 206, 74)
    im = Image.new("RGBA", (full * SS, full * SS), gold + (0,))
    pts = edge(GLOW + 4, 1.6, 3, full)
    line(ImageDraw.Draw(im), pts, gold + (255,), 11)
    im = im.filter(ImageFilter.GaussianBlur(5 * SS))
    d = ImageDraw.Draw(im)
    line(d, pts, (70, 38, 16, 255), 10)
    line(d, pts, gold + (255,), 6.5)
    return im.resize((full, full), Image.LANCZOS)


def main():
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "theme")
    ink = (58, 34, 20, 255)
    pictures = {
        "box-normal": box((236, 217, 178, 255), ink, (150, 108, 62, 255), 1),
        "box-chosen": box((96, 32, 38, 255), ink, (232, 188, 96, 255), 1),
        "box-off": box((172, 152, 128, 255), ink, (138, 112, 86, 255), 1),
        "box-panel": box((34, 27, 50, 235), (18, 13, 24, 255), (206, 162, 82, 255), 1),
        "box-focus": focus(),
    }
    for name, im in pictures.items():
        im.save(out / f"{name}.png", optimize=True)


main()
