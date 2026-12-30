#!/usr/bin/env python3
"""Draws the boxes of the menus as nine-patch pictures (needs Pillow).

    python3 -I tools/make-menu-textures.py [out_dir]

A plaque with a gold edge, a thin inner line that bends in at the corners, and a diamond in each corner:
box-normal (night blue), box-chosen (the picked mode), box-off (cannot be opened) and box-panel (see-through, behind
words in a stage and the pause menu). box-focus is the same in parchment with a glow, drawn over the box in focus.
The corners are 32 px (box-focus 56, with its glow); see theme/shepherd-theme.tres.
"""
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

SS = 4
SIZE = 128
GLOW = 24  # room around box-focus for its glow
GOLD = (222, 170, 78, 255)


def scaled(pts):
    return [(x * SS, y * SS) for x, y in pts]


def inner_line(a, b, r):
    """A square from a to b whose corners bend inwards with radius r."""
    out = []
    for cx, cy, start in ((a, a, 90), (b, a, 180), (b, b, 270), (a, b, 0)):
        for k in range(13):
            t = math.radians(start - 90 * k / 12)
            out.append((cx + r * math.cos(t), cy + r * math.sin(t)))
    return out


def plaque(top, low, edge, line, gem, room=0):
    full = SIZE + room * 2
    im = Image.new("RGBA", (full * SS, full * SS), edge[:3] + (0,))
    a, b = room + 2, room + SIZE - 2
    if room:
        d = ImageDraw.Draw(im)
        d.rounded_rectangle(scaled([(a, a), (b, b)]), 6 * SS, fill=(255, 196, 84, 255))
        im = im.filter(ImageFilter.GaussianBlur(room * 0.38 * SS))
    face = Image.new("RGBA", im.size)
    fd = ImageDraw.Draw(face)
    for y in range(full * SS):
        t = min(1.0, max(0.0, (y / SS - a) / (b - a)))
        fd.line([(0, y), (full * SS, y)], fill=tuple(round(p + (q - p) * t) for p, q in zip(top, low)))
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle(scaled([(a, a), (b, b)]), 5 * SS, fill=255)
    im.paste(face, (0, 0), mask)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle(scaled([(a, a), (b, b)]), 5 * SS, outline=edge, width=3 * SS)
    pts = scaled(inner_line(a + 8, b - 8, 12))
    d.line(pts + pts[:2], fill=line, width=round(1.5 * SS), joint="curve")
    for x in (a + 10, b - 10):
        for y in (a + 10, b - 10):
            d.polygon(scaled([(x - 4.5, y), (x, y - 4.5), (x + 4.5, y), (x, y + 4.5)]), fill=gem)
    return im.resize((full, full), Image.LANCZOS)


def main():
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "theme")
    pictures = {
        "box-normal": plaque((25, 28, 66, 255), (13, 14, 38, 255), GOLD, (150, 112, 58, 255), GOLD),
        "box-chosen": plaque((132, 44, 46, 255), (84, 22, 34, 255), (255, 214, 120, 255), (232, 180, 92, 255), (255, 224, 140, 255)),
        "box-off": plaque((27, 26, 46, 255), (18, 17, 32, 255), (124, 103, 72, 255), (82, 70, 58, 255), (124, 103, 72, 255)),
        "box-panel": plaque((17, 18, 46, 224), (9, 9, 28, 224), GOLD, (150, 112, 58, 255), GOLD),
        "box-focus": plaque((255, 243, 212, 255), (240, 208, 140, 255), (255, 214, 120, 255), (176, 122, 56, 255), (140, 62, 32, 255), GLOW),
    }
    for name, im in pictures.items():
        im.save(out / f"{name}.png", optimize=True)


main()
