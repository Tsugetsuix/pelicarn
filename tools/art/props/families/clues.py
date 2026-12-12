"""Clue markers: small, readable ground details that point at a habitat.
Low and flat on purpose so they can sit under a ClueSpot sparkle."""
import math
import random

from pkit import C, leaf, lump, post, puff, ring_of, slab, spike, disc

MUD = "#5b4433"


def _feather(x, y, yaw, length, vane, tip):
    post(C("#f3ead6"), (x, y, 0.03), 0.012, length, rot=(0, 90, yaw), verts=4, smooth=False)
    a = math.radians(yaw)
    leaf(C(vane), (x + math.cos(a) * length * 0.12, y + math.sin(a) * length * 0.12, 0.03), length=length * 0.88,
         width=length * 0.16, yaw=yaw, droop=-4, segs=4, thick=0.01)
    leaf(C(tip), (x + math.cos(a) * length * 0.72, y + math.sin(a) * length * 0.72, 0.045), length=length * 0.26,
         width=length * 0.1, yaw=yaw, droop=0, segs=2, thick=0.01)


def clue_feather():
    _feather(-0.4, 0, 10, 0.9, "#f6f3ec", "#26242b")
    _feather(0.0, 0.3, -35, 0.6, "#8fa3b8", "#26242b")
    _feather(0.2, -0.25, 70, 0.45, "#e8b04a", "#ff7a1f")


def _paw(x, y, yaw, s=1.0):
    a = math.radians(yaw)
    def rot(px, py):
        return x + px * math.cos(a) - py * math.sin(a), y + px * math.sin(a) + py * math.cos(a)
    disc(C(MUD), (*rot(0, 0), 0.0), r=0.07 * s, depth=0.03, verts=8, scale=(1.1, 1, 1))
    for i, tx in enumerate((-0.07, -0.025, 0.025, 0.07)):
        disc(C(MUD), (*rot(tx * s, (0.09 - abs(tx) * 0.4) * s), 0.0), r=0.028 * s, depth=0.03, verts=6)


def clue_footprints_paw():
    for i in range(6):
        side = 1 if i % 2 else -1
        _paw(side * 0.1, -0.75 + i * 0.3, -90 + 90 + side * 8)


def _bird_foot(x, y, yaw):
    for d in (-35, 0, 35):
        slab(C(MUD), (x, y, 0.01), (0.012, 0.09, 0.012), rot=(0, 0, yaw + d), bevel=0)
    slab(C(MUD), (x, y - 0.05, 0.01), (0.012, 0.05, 0.012), rot=(0, 0, yaw), bevel=0)


def clue_footprints_bird():
    for i in range(7):
        side = 1 if i % 2 else -1
        _bird_foot(side * 0.08, -0.9 + i * 0.28, side * 6)


def clue_nest():
    twig = ["#9a6a3c", "#7a5634", "#c08a52"]
    rnd = random.Random(5)
    post(C("#6b4a2e"), (0, 0, 0), 0.32, 0.08, verts=10)
    for i in range(14):
        a = i * 360 / 14 + rnd.uniform(-8, 8)
        r = math.radians(a)
        post(C(twig[i % 3]), (math.cos(r) * 0.38, math.sin(r) * 0.38, 0.06 + (i % 3) * 0.05), 0.025, 0.55,
             rot=(rnd.uniform(-15, 15), 90, a + 90), verts=4, smooth=False)
    for i, (x, y) in enumerate([(-0.07, 0.0), (0.08, 0.05), (0.0, -0.09)]):
        lump(C(["#c7e3ea", "#f3ead6", "#c7e3ea"][i], rough=0.4), (x, y, 0.13), (0.075, 0.075, 0.095), rot=(20, 0, i * 60), sub=1, jitter=0, smooth=True)


def clue_burrow():
    lump(C("#8a6a48"), (0, -0.1, 0.0), (0.9, 0.75, 0.38), sub=1, jitter=0.15, seed=3, smooth=True, flat_bottom=-0.2)
    lump(C("#a07c55"), (0.5, -0.4, 0.05), (0.35, 0.3, 0.15), sub=0, jitter=0.2, seed=4)
    lump(C("#a07c55"), (-0.55, -0.3, 0.03), (0.28, 0.25, 0.12), sub=0, jitter=0.2, seed=5)
    # Dark hole facing +Y (front).
    lump(C("#22180f", rough=1.0), (0, 0.48, 0.18), (0.3, 0.18, 0.22), sub=1, jitter=0, smooth=True)
    for i in range(3):
        spike(C("#6db648"), (-0.6 + i * 0.5, -0.5 + (i % 2) * 0.2, 0.15), 0.05, 0.3, verts=3, rot=(10, -10 + i * 10, 0))


def clue_leaf_pile():
    tones = ["#d9822b", "#b85a2a", "#e6b24a", "#8a5a2e"]
    puff(C(tones[0]), (0, 0, 0.0), (1.0, 0.9, 0.45), seed=7, sub=1, jitter=0.12)
    puff(C(tones[1]), (0.4, 0.25, 0.05), (0.55, 0.5, 0.33), seed=8, sub=1)
    puff(C(tones[2]), (-0.45, -0.2, 0.03), (0.5, 0.45, 0.3), seed=9, sub=1)
    rnd = random.Random(1)
    for i in range(9):
        a = rnd.uniform(0, 6.28)
        r = rnd.uniform(0.8, 1.25)
        leaf(C(tones[i % 4]), (math.cos(a) * r, math.sin(a) * r, 0.02), length=0.22, width=0.08, yaw=rnd.uniform(0, 360), droop=0, segs=2, thick=0.015)


def _shell(x, y, yaw, s, col):
    # Little scallop: a fan of ridges.
    for k in range(5):
        lump(C(col if k % 2 else "#ffd9c4", rough=0.5), (x, y, 0.0), (0.05 * s, 0.13 * s, 0.05 * s), rot=(0, 0, yaw - 40 + k * 20),
             sub=0, jitter=0, smooth=True)


def clue_shell_trail():
    cols = ["#ef6f5a", "#f2a23a", "#c060b8"]
    for i in range(6):
        t = i / 5
        _shell(math.sin(t * 3.0) * 0.35, -1.0 + t * 2.0, i * 47, 1.6 + (i % 2) * 0.4, cols[i % 3])


def clue_fish_scraps():
    bone = C("#f3ead6", rough=0.6)
    for (x, y, yaw) in [(0, 0, 0), (0.35, 0.3, 50)]:
        a = math.radians(yaw)
        post(bone, (x - math.cos(a) * 0.22, y - math.sin(a) * 0.22, 0.03), 0.012, 0.44, rot=(0, 90, yaw), verts=4, smooth=False)
        for k in range(5):
            px, py = x + math.cos(a) * (-0.12 + k * 0.06), y + math.sin(a) * (-0.12 + k * 0.06)
            slab(bone, (px, py, 0.03), (0.008, 0.07, 0.008), rot=(0, 0, yaw + 10), bevel=0)
        spike(C("#9fb2bd"), (x - math.cos(a) * 0.24, y - math.sin(a) * 0.24, 0.03), 0.07, 0.1, verts=3, rot=(0, -90, yaw), scale=(1, 1, 1))
        lump(C("#9fb2bd"), (x + math.cos(a) * 0.24, y + math.sin(a) * 0.24, 0.04), (0.06, 0.045, 0.04), rot=(0, 0, yaw), sub=0, jitter=0)


PROPS = [
    ("clue_feather", clue_feather, "clue (cliffs/harbour/any bird)", "none"),
    ("clue_footprints_paw", clue_footprints_paw, "clue (mammals)", "none (flat decal-like, 3 cm)"),
    ("clue_footprints_bird", clue_footprints_bird, "clue (birds)", "none (flat decal-like, 3 cm)"),
    ("clue_nest", clue_nest, "clue (birds)", "none"),
    ("clue_burrow", clue_burrow, "clue (burrowers)", "none"),
    ("clue_leaf_pile", clue_leaf_pile, "clue (woodland)", "none"),
    ("clue_shell_trail", clue_shell_trail, "clue (reef/shore)", "none"),
    ("clue_fish_scraps", clue_fish_scraps, "clue (seabirds/otters)", "none"),
]
