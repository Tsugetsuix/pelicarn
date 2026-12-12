"""Sky islands: crystals, floating rocks, cloud lumps, odd flowers."""
import math
import random

from pkit import C, leaf, lump, post, puff, ring, ring_of, slab, spike, disc

CRYS = ["#b8a6ff", "#8fe3ff", "#ffc6f2"]
ROCK = ["#8a7f9a", "#9d93ad", "#6f6585"]


def _crystal(x, y, r, h, col, tilt=(0, 0), yaw=0):
    """Hexagonal prism with a pointed tip, base at (x, y, -0.2)."""
    c = C(col, rough=0.15, emit=0.25)
    post(c, (x, y, -0.2), r, h * 0.72, r2=r * 0.95, verts=6, smooth=False, rot=(tilt[0], tilt[1], yaw))
    tx = x + math.sin(math.radians(tilt[1])) * h * 0.72
    ty = y - math.sin(math.radians(tilt[0])) * h * 0.72
    spike(c, (tx, ty, -0.2 + math.cos(math.radians(max(abs(tilt[0]), abs(tilt[1])))) * h * 0.72), r * 0.95, h * 0.28, verts=6,
          rot=(tilt[0], tilt[1], yaw))


def crystal_cluster_a():
    # The tall landmark (placeholder: 4.5 m + 3 m crystals).
    lump(C(ROCK[2], rough=0.95), (0, 0, 0), (1.4, 1.2, 0.5), sub=0, jitter=0.2, seed=1)
    _crystal(0, 0, 0.85, 5.6, CRYS[0])
    _crystal(1.0, 0.5, 0.55, 3.2, CRYS[1], tilt=(-10, 22), yaw=20)
    _crystal(-0.8, -0.4, 0.45, 2.4, CRYS[2], tilt=(15, -25), yaw=10)
    _crystal(-0.3, 0.9, 0.35, 1.6, CRYS[1], tilt=(-25, -8))


def crystal_cluster_b():
    lump(C(ROCK[1], rough=0.95), (0, 0, 0), (0.7, 0.6, 0.3), sub=0, jitter=0.2, seed=2)
    _crystal(0, 0, 0.35, 2.2, CRYS[2], tilt=(0, 8))
    _crystal(0.45, 0.2, 0.25, 1.4, CRYS[0], tilt=(-12, 25), yaw=15)
    _crystal(-0.35, -0.2, 0.22, 1.1, CRYS[1], tilt=(18, -20))


def floating_rock():
    # A small floating islet: origin at the bottom tip, grassy top ~3.5 m up. Place in mid-air.
    spike(C(ROCK[0], rough=0.95), (0, 0, 2.6), 1.9, 2.6, verts=8, rot=(180, 0, 0))
    lump(C(ROCK[1], rough=0.95), (0, 0, 2.7), (2.0, 1.8, 0.6), sub=1, jitter=0.15, seed=3)
    puff(C("#5f9f52"), (0, 0, 3.15), (2.0, 1.8, 0.35), seed=4, sub=1)
    puff(C("#7bbd5e"), (0.5, 0.3, 3.4), (0.8, 0.7, 0.35), seed=5, sub=1)
    c = C(CRYS[0], rough=0.15, emit=0.25)
    post(c, (-0.8, -0.4, 3.2), 0.22, 0.8, verts=6, smooth=False)
    spike(c, (-0.8, -0.4, 4.0), 0.22, 0.35, verts=6)
    for i, a, x, y in ring_of(3, 1.0, 0.7):
        spike(C(ROCK[2], rough=0.95), (x, y, 2.4), 0.6, 1.4, verts=6, rot=(180, 0, 0))


def cloud_lump_large():
    # Puffy cloud the sky islands use (placeholder oval 12 x 4.4 x 8). Origin at its flat-ish base.
    rnd = random.Random(6)
    white = [C("#ffffff", rough=1.0), C("#eef3ff", rough=1.0), C("#f8f4ff", rough=1.0)]
    puff(white[0], (0, 0, 1.6), (5.5, 3.6, 1.8), seed=1, jitter=0.05)
    for i, a, x, y in ring_of(7, 3.4, 0.2):
        s = rnd.uniform(1.4, 2.2)
        puff(white[1 + i % 2], (x * 1.3, y * 0.85, 1.6 + rnd.uniform(0.2, 1.0)), (s, s, s * 0.9), seed=10 + i, sub=1)
    puff(white[0], (0.6, 0.3, 3.0), (2.4, 2.0, 1.4), seed=20, sub=1)


def cloud_lump_small():
    white = [C("#ffffff", rough=1.0), C("#eef3ff", rough=1.0)]
    puff(white[0], (0, 0, 0.9), (2.7, 1.8, 0.9), seed=2, sub=1)
    puff(white[1], (1.2, 0.2, 1.4), (1.2, 1.1, 0.9), seed=3, sub=1)
    puff(white[0], (-1.1, -0.1, 1.3), (1.0, 0.9, 0.8), seed=4, sub=1)


def sky_flower():
    # A tall odd flower: curly stem, a glowing bulb inside a cup of petals.
    stem = C("#5fae7a")
    x = 0.0
    for i in range(5):
        post(stem, (math.sin(i * 0.9) * 0.12, 0, i * 0.32), 0.05, 0.36, verts=5, rot=(0, math.cos(i * 0.9) * 12, 0))
    top = 1.6
    for k, (yaw, s) in enumerate([(20, 1), (200, 0.9)]):
        leaf(C("#7bc98a"), (0.05, 0, 0.5 + k * 0.4), length=0.5 * s, width=0.14, yaw=yaw, droop=-20, segs=3, pitch=20)
    for i, a, px, py in ring_of(5, 0.12, 0.3):
        leaf(C("#c48ae8" if i % 2 else "#9fd0ff"), (px * 0.6, py * 0.6, top), length=0.42, width=0.16, yaw=math.degrees(a), droop=-50, segs=3, pitch=30)
    lump(C("#fff2a8", emit=1.2, rough=0.3), (0, 0, top + 0.12), (0.13, 0.13, 0.15), sub=1, jitter=0, smooth=True)


def sky_puffball():
    # Dandelion-like orb on a stem, ~1.3 m (pastel, glowing seeds).
    post(C("#7bc98a"), (0, 0, 0), 0.04, 1.0, verts=5)
    puff(C("#f2ecff", rough=0.9), (0, 0, 1.15), (0.3, 0.3, 0.3), seed=1, sub=1, jitter=0.05)
    for i in range(10):
        a = i * 2.4
        e = (i / 10) * 2 - 1
        r = math.sqrt(1 - e * e)
        x, y, z = math.cos(a) * r * 0.32, math.sin(a) * r * 0.32, 1.15 + e * 0.32
        lump(C("#ffe08a", emit=0.8), (x, y, z), (0.05, 0.05, 0.05), sub=0, jitter=0, smooth=True)
    leaf(C("#5fae7a"), (0, 0, 0.02), length=0.45, width=0.12, yaw=30, droop=10, segs=3, pitch=10)
    leaf(C("#7bc98a"), (0, 0, 0.02), length=0.4, width=0.12, yaw=170, droop=10, segs=3, pitch=10)


def sky_bells():
    # A cluster of curved stalks with hanging glowing bell flowers.
    rnd = random.Random(8)
    puff(C("#5f9f52"), (0, 0, 0), (0.35, 0.35, 0.15), seed=1, sub=0)
    for i in range(3):
        yaw = i * 120 + 15
        h = rnd.uniform(0.9, 1.3)
        a = math.radians(yaw)
        post(C("#6fbd7a"), (0, 0, 0), 0.03, h, rot=(0, 18, yaw), verts=4)
        tx, tz = math.sin(math.radians(18)) * h, math.cos(math.radians(18)) * h
        bx, by = math.cos(a) * tx, math.sin(a) * tx
        spike(C(["#ffc6f2", "#9fd0ff", "#b8a6ff"][i], rough=0.5, emit=0.3), (bx, by, tz - 0.28), 0.14, 0.3, r2=0.04, verts=7, smooth=True)
        lump(C("#fff2a8", emit=1.2), (bx, by, tz - 0.3), (0.04, 0.04, 0.04), sub=0, jitter=0, smooth=True)


PROPS = [
    ("crystal_cluster_a", crystal_cluster_a, "sky (edge landmark, replaces _crystal)", "cylinder r0.9 h5"),
    ("crystal_cluster_b", crystal_cluster_b, "sky", "cylinder r0.4 h2"),
    ("floating_rock", floating_rock, "sky (in mid-air)", "cylinder r1.9 h1 at the top, z 2.4-3.4 (walkable) or none"),
    ("cloud_lump_large", cloud_lump_large, "sky (under/around island)", "none"),
    ("cloud_lump_small", cloud_lump_small, "sky", "none"),
    ("sky_flower", sky_flower, "sky", "none"),
    ("sky_puffball", sky_puffball, "sky", "none"),
    ("sky_bells", sky_bells, "sky", "none"),
]
