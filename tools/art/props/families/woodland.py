"""Woodland extras: big oak, birch, green pine, fern, straw beehive."""
import math
import random

from pkit import C, leaf, lump, post, puff, ring_of, slab, spike, disc
from families.generic import _trunk, _canopy, BARK, BARK_D


def tree_oak_big():
    # Broad old oak: thick trunk, two big limbs, wide flat-ish crown.
    _trunk(4.2, 0.85, 4)
    for sx in (-1, 1):
        post(C(BARK), (sx * 0.3, 0, 3.4), 0.38, 2.4, r2=0.25, verts=7, rot=(0, sx * 38, 0))
    _canopy(6.6, 9.5, 4.6, 4, tones=(2, 0, 1), n=6)
    puff(C("#3d8135"), (2.8, 0.6, 5.6), (2.4, 2.4, 1.8), seed=44, sub=1)
    puff(C("#4f9a3e"), (-2.7, -0.5, 5.8), (2.3, 2.3, 1.7), seed=45, sub=1)


def tree_birch():
    white = C("#eeeae0")
    post(white, (0, 0, -0.3), 0.32, 7.0, r2=0.2, verts=8)
    rnd = random.Random(9)
    for i in range(14):
        z = 0.4 + i * 0.42
        a = rnd.uniform(0, 6.28)
        r = 0.32 - (z + 0.3) / 7.0 * 0.12
        lump(C("#3b3633"), (math.cos(a) * r, math.sin(a) * r, z), (0.05, 0.16, 0.035), rot=(0, 0, math.degrees(a)), sub=0, jitter=0, smooth=True)
    post(white, (0, 0, 3.6), 0.12, 1.8, r2=0.06, rot=(0, 40, 0), verts=6)
    tones = ["#a6d65a", "#8cc955", "#c2df6a"]
    for i, (x, y, z, s) in enumerate([(0, 0, 6.4, 1.6), (0.9, 0.5, 5.3, 1.2), (-0.8, -0.4, 5.6, 1.2), (0.2, -0.2, 7.7, 1.1), (-0.2, 0.9, 6.6, 1.0)]):
        puff(C(tones[i % 3]), (x, y, z), (s, s, s * 1.2), seed=60 + i, sub=1)


def tree_pine():
    # Green conifer the size of the alpine placeholder pine (no snow).
    post(C("#644c39"), (0, 0, -0.3), 0.42, 4.2, r2=0.3, verts=7)
    greens = ["#2f7a5e", "#246553", "#3a8f69"]
    for lvl in range(4):
        z = 2.4 + lvl * 1.55
        r = 2.4 - lvl * 0.48
        spike(C(greens[lvl % 3]), (0, 0, z), r, 2.9 - lvl * 0.2, verts=8, smooth=False, rot=(0, 0, lvl * 20))


def fern():
    rnd = random.Random(2)
    for i in range(7):
        yaw = i * 360 / 7 + rnd.uniform(-10, 10)
        leaf(C("#4f9a3e" if i % 2 else "#6db648"), (0, 0, 0.12), length=rnd.uniform(0.85, 1.1), width=0.17, yaw=yaw, droop=38, segs=5, curl=0.3, pitch=rnd.uniform(52, 66))
    lump(C("#3d8135"), (0, 0, 0.05), (0.18, 0.18, 0.12), sub=0, jitter=0.1, smooth=True)


def beehive():
    # Straw skep on a little stand, like the Bramble Isle hives (0.9 x 1.0 x 0.9).
    straw = ["#e3b04b", "#c9922f"]
    post(C("#7a5634"), (0, 0, 0), 0.42, 0.25, verts=8)
    for i in range(5):
        r = 0.45 - i * 0.07
        post(C(straw[i % 2]), (0, 0, 0.25 + i * 0.14), r + 0.02, 0.15, r2=r - 0.04, verts=12)
    lump(C(straw[1]), (0, 0, 0.95), (0.16, 0.16, 0.1), sub=0, jitter=0, smooth=True)
    disc(C("#3a2a1a"), (0, 0.41, 0.3), r=0.08, depth=0.04, verts=8, rot=(-90, 0, 0))


PROPS = [
    ("tree_oak_big", tree_oak_big, "woodland", "cylinder r0.9 h4 (trunk only)"),
    ("tree_birch", tree_birch, "woodland/marsh", "cylinder r0.3 h4"),
    ("tree_pine", tree_pine, "woodland/cliffs", "cylinder r0.45 h4"),
    ("fern", fern, "woodland", "none"),
    ("beehive", beehive, "woodland", "box 0.9 x 1.0 x 0.9"),
]
