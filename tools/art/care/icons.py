"""Draw the care need-bubble icons (hand-drawn look) with Pillow.

    python3 -I tools/art/care/icons.py

Writes game/assets/ui/care_icons/<name>.png (128 x 128, transparent): a cream
speech bubble with a soft warm outline and a bold, outlined symbol. Names match
scripts/care/care_icons.gd: food, yuck, nook, cold, water, mess, heart,
sparkle, sleep, medic. Drawn at 4x and scaled down so edges stay soft.
"""
import math
import os
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "..", "game", "assets", "ui", "care_icons")
SIZE = 128
S = 4
W = SIZE * S

CREAM = (255, 247, 228, 255)
CREAM_SHADE = (240, 222, 190, 255)
EDGE = (92, 58, 34, 255)
INK = (70, 42, 26, 255)


def mask():
    return Image.new("L", (W, W), 0)


def wobbly(cx, cy, rx, ry, seed, n=72, amp=0.018):
    rnd = random.Random(seed)
    ph = [rnd.uniform(0, math.tau) for _ in range(3)]
    pts = []
    for i in range(n):
        a = math.tau * i / n
        k = 1 + amp * (math.sin(3 * a + ph[0]) + 0.6 * math.sin(5 * a + ph[1]) + 0.4 * math.sin(7 * a + ph[2]))
        pts.append((cx + math.cos(a) * rx * k, cy + math.sin(a) * ry * k))
    return pts


def dilate(m, px):
    px = int(px) | 1
    return m.filter(ImageFilter.MaxFilter(px))


def P(x, y):
    """Symbol space: -1..1 in the bubble's centre square -> pixels."""
    return (W * 0.5 + x * W * 0.27, W * 0.45 + y * W * 0.27)


def R(v):
    return v * W * 0.27


def poly(m, pts):
    ImageDraw.Draw(m).polygon([P(*p) for p in pts], fill=255)


def ell(m, x, y, rx, ry=None):
    ry = rx if ry is None else ry
    cx, cy = P(x, y)
    ImageDraw.Draw(m).ellipse([cx - R(rx), cy - R(ry), cx + R(rx), cy + R(ry)], fill=255)


def line(m, pts, w):
    d = ImageDraw.Draw(m)
    pp = [P(*p) for p in pts]
    d.line(pp, fill=255, width=int(R(w)), joint="curve")
    for p in (pp[0], pp[-1]):
        r = R(w) / 2
        d.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=255)


def heart_pts(x, y, s):
    pts = []
    for i in range(80):
        t = math.tau * i / 80
        hx = 16 * math.sin(t) ** 3
        hy = -(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))
        pts.append((x + hx / 17 * s, y + hy / 17 * s))
    return pts


def bowl(layers, y=0.15, tint=(196, 120, 58, 255)):
    b = mask()
    pts = [(-0.85, y)] + [(math.cos(a) * 0.85, y + math.sin(a) * 0.62) for a in [math.pi * i / 20 for i in range(0, 21)]][::-1]
    poly(b, [(-0.85, y)] + [(0.85 * math.cos(math.pi * i / 24), y + 0.62 * math.sin(math.pi * i / 24)) for i in range(25)])
    rim = mask()
    ell(rim, 0, y, 0.92, 0.13)
    foot = mask()
    ell(foot, 0, y + 0.66, 0.36, 0.09)
    layers += [(foot, (150, 86, 40, 255)), (b, tint), (rim, (232, 168, 58, 255))]
    shine = mask()
    line(shine, [(-0.55, y + 0.22), (-0.35, y + 0.42)], 0.09)
    layers.append((shine, (240, 190, 130, 255)))


def symbol(name):
    L = []
    if name == "food":
        bowl(L)
        # A little fish hovering above: "I'd like food".
        f = mask()
        ell(f, -0.05, -0.42, 0.42, 0.22)
        poly(f, [(0.3, -0.42), (0.62, -0.66), (0.62, -0.18)])
        L.append((f, (120, 170, 205, 255)))
        e = mask()
        ell(e, -0.3, -0.46, 0.06)
        L.append((e, INK))
    elif name == "yuck":
        bowl(L, tint=(140, 150, 70, 255))
        g = mask()
        for k, x in enumerate((-0.4, 0.05, 0.5)):
            line(g, [(x + 0.1 * math.sin(t * 3 + k), -0.05 - t * 0.75) for t in [i / 10 for i in range(11)]], 0.13)
        L.append((g, (120, 168, 52, 255)))
        xm = mask()
        line(xm, [(-0.45, -0.95), (0.45, -0.25)], 0.2)
        line(xm, [(0.45, -0.95), (-0.45, -0.25)], 0.2)
        L.append((xm, (214, 64, 52, 255)))
    elif name == "nook":
        walls = mask()
        poly(walls, [(-0.62, -0.05), (0.62, -0.05), (0.62, 0.8), (-0.62, 0.8)])
        L.append((walls, (214, 150, 86, 255)))
        roof = mask()
        poly(roof, [(-0.92, 0.05), (0, -0.85), (0.92, 0.05), (0.75, 0.15), (0, -0.6), (-0.75, 0.15)])
        poly(roof, [(-0.92, 0.05), (0, -0.85), (0.92, 0.05)])
        L.append((roof, (196, 72, 50, 255)))
        door = mask()
        ell(door, 0, 0.42, 0.26, 0.26)
        poly(door, [(-0.26, 0.42), (0.26, 0.42), (0.26, 0.8), (-0.26, 0.8)])
        L.append((door, (64, 38, 24, 255)))
        straw = mask()
        line(straw, [(-0.5, 0.78), (-0.2, 0.68)], 0.07)
        line(straw, [(0.2, 0.7), (0.5, 0.78)], 0.07)
        L.append((straw, (240, 200, 96, 255)))
    elif name == "cold":
        f = mask()
        for k in range(3):
            a = math.pi / 3 * k + math.pi / 2
            dx, dy = math.cos(a), math.sin(a)
            line(f, [(-dx * 0.82, -dy * 0.82), (dx * 0.82, dy * 0.82)], 0.17)
            for sgn in (-1, 1):
                bx, by = dx * 0.5 * sgn, dy * 0.5 * sgn
                for b in (-1, 1):
                    ba = a + (math.pi if sgn < 0 else 0) + b * 0.75
                    line(f, [(bx, by), (bx + math.cos(ba) * 0.28, by + math.sin(ba) * 0.28)], 0.12)
        ell(f, 0, 0, 0.2)
        L.append((f, (96, 170, 236, 255)))
        h = mask()
        ell(h, 0, 0, 0.09)
        L.append((h, (225, 244, 255, 255)))
    elif name == "water":
        d = mask()
        ell(d, 0, 0.22, 0.6)
        poly(d, [(-0.53, 0.0), (0, -0.88), (0.53, 0.0)])
        L.append((d, (52, 140, 224, 255)))
        h = mask()
        line(h, [(-0.3, 0.05), (-0.36, 0.3), (-0.22, 0.5)], 0.13)
        L.append((h, (200, 234, 255, 255)))
    elif name == "mess":
        p = mask()
        ell(p, 0, 0.6, 0.66, 0.2)
        ell(p, 0, 0.36, 0.46, 0.2)
        ell(p, 0.02, 0.14, 0.28, 0.16)
        L.append((p, (120, 82, 46, 255)))
        sh = mask()
        line(sh, [(-0.4, 0.55), (-0.15, 0.6)], 0.07)
        L.append((sh, (160, 116, 72, 255)))
        g = mask()
        for k, x in enumerate((-0.45, 0.0, 0.45)):
            line(g, [(x + 0.11 * math.sin(t * 7 + k * 2), -0.15 - t * 0.75) for t in [i / 12 for i in range(13)]], 0.11)
        L.append((g, (128, 176, 60, 255)))
    elif name == "heart":
        h = mask()
        poly(h, heart_pts(0, 0.02, 0.9))
        L.append((h, (236, 76, 100, 255)))
        s = mask()
        ell(s, -0.38, -0.32, 0.13, 0.09)
        L.append((s, (255, 190, 200, 255)))
    elif name == "sparkle":
        def star(m, x, y, r):
            # Four points joined by inward-curving sides (quadratic curves).
            pts = []
            tips = [(x + math.cos(t) * r, y + math.sin(t) * r) for t in [math.pi / 2 * i - math.pi / 2 for i in range(4)]]
            for i in range(4):
                p0, p2 = tips[i], tips[(i + 1) % 4]
                c = (x + (p0[0] + p2[0] - 2 * x) * 0.12, y + (p0[1] + p2[1] - 2 * y) * 0.12)
                for k in range(12):
                    u = k / 12
                    pts.append(((1 - u) ** 2 * p0[0] + 2 * u * (1 - u) * c[0] + u * u * p2[0],
                                (1 - u) ** 2 * p0[1] + 2 * u * (1 - u) * c[1] + u * u * p2[1]))
            poly(m, pts)
        s = mask()
        star(s, -0.08, 0.08, 0.85)
        star(s, 0.6, -0.55, 0.32)
        star(s, 0.62, 0.62, 0.22)
        L.append((s, (255, 196, 46, 255)))
        h = mask()
        ell(h, -0.08, 0.08, 0.12)
        L.append((h, (255, 244, 196, 255)))
    elif name == "sleep":
        z = mask()
        def zed(m, x, y, s, w):
            line(m, [(x - s, y - s), (x + s, y - s), (x - s, y + s), (x + s, y + s)], w)
        zed(z, -0.25, 0.3, 0.42, 0.2)
        zed(z, 0.5, -0.5, 0.22, 0.13)
        L.append((z, (98, 110, 206, 255)))
    elif name == "medic":
        c = mask()
        d = ImageDraw.Draw(c)
        for (x0, y0, x1, y1) in ((-0.27, -0.8, 0.27, 0.8), (-0.8, -0.27, 0.8, 0.27)):
            a, b = P(x0, y0), P(x1, y1)
            d.rounded_rectangle([a[0], a[1], b[0], b[1]], radius=R(0.1), fill=255)
        L.append((c, (218, 58, 64, 255)))
        h = mask()
        line(h, [(-0.12, -0.62), (-0.12, -0.35)], 0.09)
        L.append((h, (255, 170, 170, 255)))
    return L


def draw(name):
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    # Bubble: wobbly circle plus a little tail, bottom left.
    bub = mask()
    ImageDraw.Draw(bub).polygon(wobbly(W * 0.5, W * 0.45, W * 0.4, W * 0.37, hash(name) & 0xff), fill=255)
    ImageDraw.Draw(bub).polygon([(W * 0.3, W * 0.7), (W * 0.24, W * 0.95), (W * 0.48, W * 0.76)], fill=255)
    bub = bub.filter(ImageFilter.GaussianBlur(S * 0.6)).point(lambda v: 255 if v > 127 else 0)
    outline = dilate(bub, 6 * S)
    shadow = Image.new("RGBA", (W, W), (60, 34, 18, 0))
    shadow.putalpha(outline.filter(ImageFilter.GaussianBlur(4 * S)).point(lambda v: v * 0.35))
    img.alpha_composite(shadow, (0, 2 * S))
    img.paste(EDGE, (0, 0), outline)
    img.paste(CREAM, (0, 0), bub)
    # Soft shade along the bottom of the bubble.
    shade = mask()
    ImageDraw.Draw(shade).ellipse([W * 0.1, W * 0.5, W * 0.9, W * 1.1], fill=255)
    shade = ImageChops.multiply(shade, bub).filter(ImageFilter.GaussianBlur(10 * S))
    shade = ImageChops.multiply(shade, bub)
    img.paste(CREAM_SHADE, (0, 0), shade)
    hl = mask()
    ImageDraw.Draw(hl).arc([W * 0.17, W * 0.13, W * 0.83, W * 0.77], 200, 250, fill=255, width=int(3 * S))
    img.paste((255, 255, 255, 255), (0, 0), hl)
    # Symbol: one ink outline around all parts, then the coloured parts.
    layers = symbol(name)
    union = mask()
    for m, _c in layers:
        union = ImageChops.lighter(union, m)
    img.paste(INK, (0, 0), dilate(union, 4.5 * S))
    for m, c in layers:
        img.paste(c, (0, 0), m)
    return img.resize((SIZE, SIZE), Image.LANCZOS)


NAMES = ["food", "yuck", "nook", "cold", "water", "mess", "heart", "sparkle", "sleep", "medic"]

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    sheet = Image.new("RGBA", (SIZE * 5 + 60, SIZE * 2 + 30), (120, 170, 200, 255))
    for i, n in enumerate(NAMES):
        im = draw(n)
        im.save(os.path.join(OUT, n + ".png"))
        sheet.alpha_composite(im, (10 + (i % 5) * (SIZE + 10), 10 + (i // 5) * (SIZE + 10)))
        print("wrote", n)
    sheet.save("/tmp/r4c_icons_sheet.png")
