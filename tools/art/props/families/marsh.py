"""Marsh: reeds, cattails, lily pads, willow, tussock, boardwalk."""
import math
import random

from pkit import C, leaf, lump, post, puff, ring_of, slab, spike, disc

REED = ["#9aa84a", "#b3bd5c", "#7f9440"]
CAT = "#6b4a2e"


def _reed_blades(n, h, spread, seed, cols=REED, w=0.06):
    rnd = random.Random(seed)
    for i in range(n):
        a = rnd.uniform(0, 6.28)
        r = rnd.uniform(0, spread) ** 0.7
        tilt = rnd.uniform(3, 14)
        spike(C(cols[i % len(cols)]), (math.cos(a) * r, math.sin(a) * r, -0.05), w, h * rnd.uniform(0.7, 1.05), verts=3,
              rot=(tilt * math.sin(a), -tilt * math.cos(a), rnd.uniform(0, 120)))


def reeds_clump():
    _reed_blades(16, 2.4, 0.7, 1)


def cattails():
    rnd = random.Random(2)
    _reed_blades(8, 1.8, 0.5, 3, w=0.05)
    for i in range(7):
        a = i * 2.4
        r = 0.15 + 0.1 * i ** 0.6
        x, y = math.cos(a) * r, math.sin(a) * r
        h = rnd.uniform(1.9, 2.7)
        tilt = rnd.uniform(-6, 6)
        post(C(REED[2]), (x, y, -0.05), 0.025, h, verts=4, rot=(tilt, tilt * 0.5, 0), smooth=False)
        dx = math.sin(math.radians(tilt * 0.5)) * h
        dy = -math.sin(math.radians(tilt)) * h
        lump(C(CAT, rough=0.9), (x + dx * 0.88, y + dy * 0.88, h * 0.86), (0.08, 0.08, 0.24), sub=0, jitter=0, smooth=True)


def reed_bed():
    # The big clump the marsh placeholders use (9 stems over ~5 m).
    rnd = random.Random(4)
    for k in range(7):
        a = k * 2.4
        r = 0.4 + k * 0.28
        x, y = math.cos(a) * r, math.sin(a) * r
        for i in range(4):
            aa = rnd.uniform(0, 6.28)
            spike(C(REED[(i + k) % 3]), (x + math.cos(aa) * 0.2, y + math.sin(aa) * 0.2, -0.05), 0.07, rnd.uniform(1.8, 3.0), verts=3,
                  rot=(rnd.uniform(-10, 10), rnd.uniform(-10, 10), rnd.uniform(0, 120)))
        h = rnd.uniform(2.3, 3.0)
        post(C(REED[2]), (x, y, -0.05), 0.03, h, verts=4, smooth=False)
        lump(C(CAT, rough=0.9), (x, y, h - 0.25), (0.1, 0.1, 0.3), sub=0, jitter=0, smooth=True)


def _pad(x, y, r, col, yaw):
    o = disc(C(col, rough=0.5), (x, y, 0.0), r=r, depth=0.03, verts=10)
    o.rotation_euler = (0, 0, math.radians(yaw))
    # A notch: a darker wedge line.
    slab(C("#3f7a3a"), (x + math.cos(math.radians(yaw)) * r * 0.5, y + math.sin(math.radians(yaw)) * r * 0.5, 0.032),
         (r * 0.5, 0.015, 0.003), rot=(0, 0, yaw), bevel=0)


def lily_pads():
    cols = ["#5aa645", "#6db648", "#4f9a3e"]
    for i, (x, y, r) in enumerate([(0, 0, 0.45), (0.8, 0.3, 0.35), (-0.6, 0.55, 0.3), (0.3, -0.75, 0.38), (-0.75, -0.4, 0.25)]):
        _pad(x, y, r, cols[i % 3], i * 77)
    # Pink water lily.
    for i, a, x, y in ring_of(6, 0.1):
        o = lump(C("#f6a3c8", rough=0.5), (x, y, 0.1), (0.14, 0.06, 0.05), rot=(0, -35, math.degrees(a)), sub=0, jitter=0, smooth=True)
    for i, a, x, y in ring_of(5, 0.05, 0.5):
        lump(C("#fff0f6", rough=0.5), (x, y, 0.13), (0.09, 0.04, 0.04), rot=(0, -55, math.degrees(a)), sub=0, jitter=0, smooth=True)
    lump(C("#ffd23a"), (0, 0, 0.14), (0.04, 0.04, 0.03), sub=0, jitter=0, smooth=True)


def lily_pads_small():
    cols = ["#5aa645", "#6db648", "#4f9a3e"]
    for i, (x, y, r) in enumerate([(0, 0, 0.35), (0.55, 0.25, 0.25), (-0.4, 0.4, 0.22)]):
        _pad(x, y, r, cols[i % 3], i * 101)


def willow():
    bark = C("#6b5640")
    post(bark, (0, 0, -0.3), 0.6, 2.6, r2=0.45, verts=8)
    for sx, rot in ((-1, -28), (1, 24)):
        post(bark, (0, 0, 2.0), 0.35, 2.4, r2=0.2, verts=7, rot=(0, rot, sx * 20))
    greens = ["#8fb85a", "#a6c86a", "#7aa34c"]
    puff(C(greens[0]), (0, 0, 5.0), (3.2, 3.2, 1.6), seed=3)
    puff(C(greens[1]), (0.8, 0.6, 5.8), (1.8, 1.8, 1.0), seed=4, sub=1)
    puff(C(greens[2]), (-0.9, -0.5, 5.6), (1.7, 1.7, 1.0), seed=5, sub=1)
    rnd = random.Random(7)
    for i in range(40):
        a = i * 2.4
        r = rnd.uniform(2.3, 3.3)
        x, y = math.cos(a) * r, math.sin(a) * r
        top = 5.3 - 0.25 * r
        L = rnd.uniform(3.0, 4.2)
        spike(C(greens[i % 3]), (x, y, top), 0.22, L, verts=4, rot=(180, 0, rnd.uniform(0, 90)), smooth=False, scale=(1, 0.5, 1))


def marsh_tussock():
    lump(C("#5f7a3a"), (0, 0, 0), (0.6, 0.55, 0.35), sub=1, jitter=0.15, seed=2, smooth=True)
    _reed_blades(10, 0.9, 0.45, 5, cols=["#9aa84a", "#c2c06a", "#7f9440"], w=0.05)


def boardwalk():
    # 3 m long (along Y) x 1.2 m wide plank walk on stubby posts; deck top at z 0.35.
    wood = ["#a8835a", "#8d6c48", "#b8946a"]
    for i in range(8):
        slab(C(wood[i % 3]), (0, -1.31 + i * 0.375, 0.3), (0.62, 0.16, 0.05), rot=(0, 0, (i % 3 - 1) * 2), bevel=0.4)
    for sx in (-1, 1):
        slab(C("#6b5640"), (sx * 0.45, 0, 0.2), (0.07, 1.5, 0.07), bevel=0.3)
        for y in (-1.2, 1.2):
            post(C("#5e4a38"), (sx * 0.5, y, -0.8), 0.09, 1.1, verts=6)


PROPS = [
    ("reeds_clump", reeds_clump, "marsh", "none"),
    ("cattails", cattails, "marsh", "none"),
    ("reed_bed", reed_bed, "marsh (replaces _reeds(p, 9))", "none"),
    ("lily_pads", lily_pads, "marsh (on water surface)", "none"),
    ("lily_pads_small", lily_pads_small, "marsh (on water surface)", "none"),
    ("willow", willow, "marsh", "cylinder r0.6 h3 (trunk only)"),
    ("marsh_tussock", marsh_tussock, "marsh", "none"),
    ("boardwalk", boardwalk, "marsh", "walkable box 1.3 x 0.1 x 3.0 at z 0.3; tile along Z every 3 m"),
]
