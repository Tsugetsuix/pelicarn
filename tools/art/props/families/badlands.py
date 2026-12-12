"""Badlands / desert: mesas, hoodoo, arch, cacti, dry shrub, tumbleweed, bones."""
import math
import random

from pkit import C, leaf, lump, post, puff, ring, ring_of, slab, spike, disc

RED = ["#a43e2a", "#b9502f", "#93361f"]
BAND = "#e18e56"
CAP = "#c5643b"
SAND = "#e0b178"


def _mesa(w, h, seed):
    """w = base radius. Banded, slightly faceted, like the placeholder _mesa."""
    rnd = random.Random(seed)
    n = 4
    z = -0.4
    for i in range(n):
        t0, t1 = i / n, (i + 1) / n
        r0 = w * (1 - 0.2 * t0)
        r1 = w * (1 - 0.2 * t1)
        L = (h * 0.85 + 0.4) / n
        post(C(RED[i % 3] if i % 2 == 0 else BAND, rough=0.95), (rnd.uniform(-0.1, 0.1) * w * 0.1, 0, z), r0, L + 0.03, r2=r1,
             verts=9, smooth=False, rot=(0, 0, rnd.uniform(0, 40)))
        z += L
    post(C(CAP, rough=0.95), (0, 0, z - 0.05), w * 0.92, h - z + 0.05, r2=w * 0.88, verts=9, smooth=False, rot=(0, 0, 13))
    for i, a, x, y in ring_of(5, w * 1.02, seed):
        lump(C(RED[i % 3], rough=0.95), (x, y, 0.1), (w * 0.22, w * 0.2, w * 0.2), sub=0, jitter=0.2, seed=seed + i)


def mesa_large():
    _mesa(4.6, 8.5, 1)


def mesa_small():
    _mesa(2.7, 4.8, 2)


def hoodoo():
    rnd = random.Random(3)
    z = 0.0
    for i, (r, h) in enumerate([(1.3, 1.6), (0.9, 1.4), (1.05, 1.3), (0.7, 1.3), (0.85, 1.0)]):
        lump(C([RED[0], BAND, RED[1], BAND, RED[2]][i], rough=0.95), (rnd.uniform(-0.1, 0.1), 0, z + h * 0.45), (r, r * 0.95, h * 0.6),
             sub=1, jitter=0.12, seed=i)
        z += h * 0.85
    lump(C(CAP, rough=0.95), (0.1, 0, z + 0.25), (1.3, 1.1, 0.4), sub=1, jitter=0.15, seed=9, flat_bottom=-0.5)


def rock_arch():
    # A natural arch about 9 m wide, 6.5 m tall; walk through along Y.
    for sx in (-1, 1):
        post(C(RED[0], rough=0.95), (sx * 3.4, 0, -0.3), 1.6, 4.6, r2=1.25, verts=8, smooth=False)
        lump(C(BAND, rough=0.95), (sx * 3.4, 0, 1.6), (1.6, 1.5, 0.5), sub=0, jitter=0.1, seed=sx + 3)
    n = 7
    for i in range(n):
        t = i / (n - 1)
        a = math.pi * t
        x = -3.2 * math.cos(a)
        z = 4.4 + 1.6 * math.sin(a)
        lump(C([CAP, RED[1]][i % 2], rough=0.95), (x, 0, z), (1.3, 1.25, 1.05), sub=1, jitter=0.12, seed=10 + i,
             rot=(0, math.degrees(math.cos(a)) * 0.5, 0))


def cactus_tall():
    # Saguaro: 5 m tall with two arms and red flowers (matches the _cactus placeholder).
    g = ["#387553", "#428360", "#4f9670"]
    post(C(g[0], rough=0.7), (0, 0, -0.3), 0.55, 5.0, r2=0.48, verts=10)
    lump(C(g[0], rough=0.7), (0, 0, 4.7), (0.48, 0.48, 0.42), sub=1, jitter=0, smooth=True)
    for sx, hz in ((1, 2.4), (-1, 3.1)):
        post(C(g[1], rough=0.7), (0, 0, hz), 0.34, 1.1 if sx > 0 else 0.9, rot=(0, 90 * sx, 0), verts=8)
        x = sx * (1.1 if sx > 0 else 0.9)
        lump(C(g[1], rough=0.7), (x, 0, hz), (0.36, 0.36, 0.36), sub=1, jitter=0, smooth=True)
        post(C(g[1], rough=0.7), (x, 0, hz), 0.34, 1.6, verts=8)
        lump(C(g[1], rough=0.7), (x, 0, hz + 1.6), (0.34, 0.34, 0.3), sub=1, jitter=0, smooth=True)
        lump(C("#ec3653", rough=0.5), (x, 0, hz + 1.9), (0.22, 0.22, 0.14), sub=0, jitter=0.1, smooth=True)
    # Rib lines.
    for i, a, x, y in ring_of(5, 0.5, 0.3):
        post(C(g[2]), (x, y, 0.0), 0.04, 4.5, r2=0.03, verts=3, smooth=False)
    lump(C("#ec3653", rough=0.5), (0, 0, 5.05), (0.24, 0.24, 0.15), sub=0, jitter=0.1, smooth=True)


def cactus_round():
    lump(C("#428360", rough=0.7), (0, 0, 0.35), (0.5, 0.5, 0.48), sub=2, jitter=0.02, smooth=True, flat_bottom=-0.7)
    for i, a, x, y in ring_of(8, 0.43):
        lump(C("#2f6646", rough=0.7), (x, y, 0.38), (0.07, 0.07, 0.42), rot=(-math.sin(a) * 12, math.cos(a) * 12, math.degrees(a)), sub=0, jitter=0, smooth=True)
    for i, a, x, y in ring_of(5, 0.12):
        lump(C("#ffb35c" if i % 2 else "#ec3653", rough=0.5), (x, y, 0.82), (0.08, 0.08, 0.06), sub=0, jitter=0, smooth=True)


def cactus_pads():
    # Prickly pear: stacked flat pads with pink fruit.
    g = ["#5a9a5a", "#6fae64"]
    pads = [((0, 0, 0.45), (0.38, 0.12, 0.5), 0), ((0.35, 0, 1.15), (0.3, 0.1, 0.38), -25), ((-0.3, 0.05, 1.1), (0.28, 0.1, 0.36), 30),
            ((0.05, 0.05, 1.55), (0.24, 0.09, 0.3), 5), ((0.55, 0.3, 0.4), (0.3, 0.1, 0.4), 60)]
    for i, (loc, size, roll) in enumerate(pads):
        lump(C(g[i % 2], rough=0.7), loc, size, rot=(0, roll, i * 35), sub=1, jitter=0.03, smooth=True)
    for loc in [(0.55, 0, 1.5), (-0.5, 0.05, 1.42), (0.1, 0.05, 1.86)]:
        lump(C("#d63d7a", rough=0.5), loc, (0.07, 0.07, 0.09), sub=0, jitter=0, smooth=True)


def dry_shrub():
    rnd = random.Random(4)
    cols = ["#9a8a5a", "#b3a066", "#7d6e48"]
    for i in range(14):
        a = rnd.uniform(0, 360)
        tilt = rnd.uniform(25, 60)
        post(C(cols[i % 3]), (0, 0, 0), 0.025, rnd.uniform(0.6, 1.0), r2=0.01, rot=(tilt, 0, a), verts=3, smooth=False)
    for i in range(5):
        a = rnd.uniform(0, 6.28)
        lump(C("#a3a06a"), (math.cos(a) * 0.4, math.sin(a) * 0.4, 0.55), (0.18, 0.18, 0.12), sub=0, jitter=0.2, seed=i)


def tumbleweed():
    rnd = random.Random(5)
    for i in range(9):
        ring(C(["#c9a76a", "#a88a52", "#d8bc84"][i % 3]), (0, 0, 0.5), major=0.48, minor=0.02,
             rot=(rnd.uniform(0, 180), rnd.uniform(0, 180), rnd.uniform(0, 180)), seg=10, mseg=3)


def bones():
    bone = C("#efe6d2", rough=0.6)
    # A friendly cartoon cow skull and a couple of bones in the sand.
    lump(bone, (0, 0, 0.2), (0.28, 0.35, 0.2), sub=1, jitter=0.05, smooth=True)
    lump(bone, (0, 0.32, 0.14), (0.17, 0.2, 0.13), sub=1, jitter=0.0, smooth=True)
    for sx in (-1, 1):
        lump(C("#3a2a20"), (sx * 0.12, 0.15, 0.3), (0.07, 0.06, 0.07), sub=0, jitter=0, smooth=True)
        post(bone, (sx * 0.22, -0.1, 0.28), 0.06, 0.45, r2=0.02, rot=(0, sx * 70, 0), verts=6)
    for (x, y, yaw) in [(0.7, -0.2, 20), (-0.6, 0.3, -50)]:
        post(bone, (x, y, 0.05), 0.04, 0.6, rot=(0, 90, yaw), verts=5)
        for e in (0, 0.6):
            a = math.radians(yaw)
            lump(bone, (x + math.cos(a) * e, y + math.sin(a) * e, 0.05), (0.07, 0.07, 0.06), sub=0, jitter=0, smooth=True)


PROPS = [
    ("mesa_large", mesa_large, "badlands (edge landmark)", "cylinder r4.4 h8.5 (or trimesh)"),
    ("mesa_small", mesa_small, "badlands", "cylinder r2.6 h4.8"),
    ("hoodoo", hoodoo, "badlands", "cylinder r1.1 h6"),
    ("rock_arch", rock_arch, "badlands", "2 cylinders r1.4 h4.5 at x=+-3.4 + box 9 x 2.4 x 2 at y 5.2"),
    ("cactus_tall", cactus_tall, "badlands (replaces _cactus)", "cylinder r0.55 h5"),
    ("cactus_round", cactus_round, "badlands", "cylinder r0.5 h0.8"),
    ("cactus_pads", cactus_pads, "badlands", "cylinder r0.5 h1.6"),
    ("dry_shrub", dry_shrub, "badlands", "none"),
    ("tumbleweed", tumbleweed, "badlands", "none"),
    ("bones", bones, "badlands (clue-ish dressing)", "none"),
]
