#!/usr/bin/env python3
"""Generates HellboyKeys launcher icons (iPhone-like keycap with Hellboy orange accent)."""
from PIL import Image, ImageDraw
import os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def make_icon(size):
    S = size * 8
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # charcoal rounded background
    r = int(S * 0.23)
    d.rounded_rectangle([0, 0, S - 1, S - 1], radius=r, fill=(17, 21, 24, 255))
    # subtle orange glow at bottom
    d.rounded_rectangle([0, int(S * 0.72), S, S - 1], radius=r, fill=(26, 22, 20, 255))
    # three rows of keys
    pad = int(S * 0.14)
    kw = int((S - 2 * pad) / 4.35)
    kh = int(S * 0.135)
    gx = int((S - 2 * pad - 4 * kw) / 3)
    y0 = int(S * 0.22)
    colors = [(245, 247, 248, 255), (245, 247, 248, 255), (255, 122, 24, 255)]
    for row in range(3):
        y = y0 + row * int(kh * 1.32)
        for c in range(4):
            if row == 2 and c < 2:
                # wide space bar style
                if c == 1:
                    continue
                x0 = pad
                w = 2 * kw + gx
            elif row == 2 and c == 2:
                continue
            else:
                x0 = pad + c * (kw + gx)
                w = kw
            d.rounded_rectangle([x0, y, x0 + w, y + kh], radius=int(kh * 0.28), fill=colors[row])
        if row == 2:
            # orange return key on the right
            x0 = pad + 3 * (kw + gx)
            d.rounded_rectangle([x0, y, pad + 4 * kw + 3 * gx, y + kh], radius=int(kh * 0.28), fill=(255, 122, 24, 255))
    # mic dot in the bottom strip
    cx, cy, rr = int(S * 0.84), int(S * 0.87), int(S * 0.045)
    d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=(255, 122, 24, 255))
    return im.resize((size, size), Image.LANCZOS)

if __name__ == "__main__":
    dens = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
    for name, size in dens.items():
        out = os.path.join(ROOT, "res", "mipmap-" + name, "ic_launcher.png")
        os.makedirs(os.path.dirname(out), exist_ok=True)
        make_icon(size).save(out)
        print("wrote", out, size)
