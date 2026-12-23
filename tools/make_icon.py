"""Draws LootRoute's icon (a parchment map with a dotted route to a treasure chest) as a 64x64 TGA for the game.

Run: python3 tools/make_icon.py  ->  LootRoute/Media/Icon.tga (+ tools/icon_preview.png to look at)
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

S = 512  # drawn big, scaled down for smooth edges
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
random.seed(7)

img = Image.new("RGBA", (S, S), (0, 0, 0, 255))
d = ImageDraw.Draw(img)

# Parchment: warm vertical gradient, darker toward the edges.
for y in range(S):
    t = y / S
    d.line([(0, y), (S, y)], fill=(int(214 - 40 * t), int(178 - 42 * t), int(112 - 36 * t), 255))
vignette = Image.new("L", (S, S), 0)
ImageDraw.Draw(vignette).ellipse([-S * 0.25, -S * 0.25, S * 1.25, S * 1.25], fill=255)
vignette = vignette.filter(ImageFilter.GaussianBlur(S * 0.12))
dark = Image.new("RGBA", (S, S), (70, 40, 15, 255))
img = Image.composite(img, dark, vignette)
d = ImageDraw.Draw(img)

# Paper speckles and a few faint terrain lines.
for _ in range(900):
    x, y = random.randrange(S), random.randrange(S)
    c = random.randrange(110, 160)
    d.point((x, y), fill=(c, int(c * 0.78), int(c * 0.5), 255))
for k in range(3):
    pts = [(x, S * (0.2 + 0.25 * k) + 18 * math.sin(x / 45 + k)) for x in range(0, S, 8)]
    d.line(pts, fill=(150, 112, 62, 255), width=4)

# The route: a dotted red path from bottom-left to the chest, with a start ring.
path = []
for i in range(101):
    t = i / 100
    x = S * (0.16 + 0.56 * t) + S * 0.10 * math.sin(t * math.pi * 2.2)
    y = S * (0.86 - 0.58 * t) + S * 0.05 * math.sin(t * math.pi * 3.1)
    path.append((x, y))
# Dots at even distances along the path, stopping short of the chest.
lengths = [0.0]
for (ax, ay), (bx, by) in zip(path, path[1:]):
    lengths.append(lengths[-1] + math.hypot(bx - ax, by - ay))
stops, step, i = [], S * 0.075, 0
dist = step
while dist < lengths[-1] * 0.86:
    while lengths[i + 1] < dist:
        i += 1
    stops.append(path[i])
    dist += step
for x, y in stops:
    r = S * 0.026
    d.ellipse([x - r, y - r, x + r, y + r], fill=(150, 20, 15, 255), outline=(80, 8, 5, 255), width=4)
x0, y0 = path[0]
d.ellipse([x0 - 30, y0 - 30, x0 + 30, y0 + 30], outline=(150, 20, 15, 255), width=12)

# Treasure chest at the end of the route (top right).
cx, cy, w, h = S * 0.68, S * 0.30, S * 0.40, S * 0.30
left, top, right, bottom = cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2
lid_bottom = top + h * 0.42
shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(shadow).rounded_rectangle([left + 10, top + 16, right + 14, bottom + 18], 24, fill=(30, 15, 5, 170))
img = Image.alpha_composite(img, shadow.filter(ImageFilter.GaussianBlur(10)))
d = ImageDraw.Draw(img)
d.rounded_rectangle([left, lid_bottom, right, bottom], 10, fill=(120, 62, 25, 255), outline=(45, 22, 8, 255), width=8)
d.pieslice([left, top - h * 0.1, right, lid_bottom + h * 0.45], 180, 360, fill=(140, 74, 30, 255),
           outline=(45, 22, 8, 255), width=8)
gold, gold_dark = (240, 196, 60, 255), (150, 100, 20, 255)
for bx in (left + w * 0.16, right - w * 0.16):  # gold bands
    d.rectangle([bx - 12, top + h * 0.02, bx + 12, bottom - 4], fill=gold, outline=gold_dark, width=3)
d.rectangle([left + 4, lid_bottom - 9, right - 4, lid_bottom + 9], fill=gold, outline=gold_dark, width=3)
d.rounded_rectangle([cx - 22, lid_bottom - 20, cx + 22, lid_bottom + 30], 6, fill=gold, outline=gold_dark, width=4)
d.ellipse([cx - 7, lid_bottom - 2, cx + 7, lid_bottom + 12], fill=(60, 35, 5, 255))
# A glint.
gx, gy = right - w * 0.14, top + h * 0.04
for a in range(4):
    ang = a * math.pi / 2
    d.polygon([(gx, gy), (gx + 34 * math.cos(ang + 0.25), gy + 34 * math.sin(ang + 0.25)),
               (gx + 52 * math.cos(ang), gy + 52 * math.sin(ang)),
               (gx + 34 * math.cos(ang - 0.25), gy + 34 * math.sin(ang - 0.25))], fill=(255, 250, 210, 255))

icon = img.resize((64, 64), Image.LANCZOS)
# Uncompressed, bottom-left origin: the plainest TGA, which the game reads on every client.
icon.save(os.path.join(root, "LootRoute", "Media", "Icon.tga"), compression=None, orientation=-1)
img.resize((256, 256), Image.LANCZOS).save(os.path.join(root, "tools", "icon_preview.png"))
print("wrote LootRoute/Media/Icon.tga")
