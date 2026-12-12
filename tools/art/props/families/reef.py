"""Reef / tropical: palms, corals, shells, starfish, beach rocks, driftwood."""
import math
import random

from pkit import C, leaf, lump, post, puff, ring, ring_of, slab, spike, disc

TRUNK = ["#a76537", "#c08050"]
FROND = ["#3b9657", "#73b84c", "#4fa85a"]


def _palm(height, lean, seed, fronds=8):
    """Curved trunk of short segments leaning along +X, crown of drooping fronds."""
    rnd = random.Random(seed)
    segs = 7
    x = z = 0.0
    r = 0.42
    for i in range(segs):
        t = i / segs
        ang = lean * (t ** 1.4)
        L = height / segs + 0.08
        post(C(TRUNK[i % 2], rough=0.9), (x, 0, z - 0.04), r, L, r2=r * 0.92, rot=(0, ang, 0), verts=7)
        x += math.sin(math.radians(ang)) * (L - 0.08)
        z += math.cos(math.radians(ang)) * (L - 0.08)
        r *= 0.93
    for i in range(fronds):
        yaw = i * 360 / fronds + rnd.uniform(-10, 10)
        leaf(C(FROND[i % 3], rough=0.7), (x, 0, z), length=rnd.uniform(2.9, 3.5), width=0.85, yaw=yaw,
             droop=rnd.uniform(45, 60), pitch=rnd.uniform(15, 30), segs=5, curl=-0.3, thick=0.06)
    for i in range(4):
        leaf(C(FROND[(i + 1) % 3], rough=0.7), (x, 0, z), length=1.6, width=0.5, yaw=i * 90 + 45,
             droop=25, pitch=55, segs=3, curl=-0.3, thick=0.05)
    for i, a, cx, cy in ring_of(3, 0.28, 0.4):
        lump(C("#6b4a2e", rough=0.6), (x + cx, cy, z - 0.25), (0.2, 0.2, 0.22), sub=0, jitter=0, smooth=True)


def palm_a():
    _palm(7.6, 18, 1, fronds=9)


def palm_b():
    _palm(6.0, 34, 2, fronds=7)


def coral_branch():
    pink = ["#f0a3c8", "#e886b6"]
    rnd = random.Random(3)
    lump(C(pink[1]), (0, 0, 0), (0.5, 0.5, 0.3), sub=0, jitter=0.1, smooth=True)
    for i in range(9):
        a = rnd.uniform(0, 360)
        tilt = rnd.uniform(10, 40)
        L = rnd.uniform(0.8, 1.6)
        post(C(pink[i % 2], rough=0.7), (0, 0, 0.1), 0.1, L, r2=0.06, rot=(tilt, 0, a), verts=6)
    for i in range(6):
        a = i * 60 + 20
        post(C(pink[(i + 1) % 2], rough=0.7), (math.cos(math.radians(a)) * 0.3, math.sin(math.radians(a)) * 0.3, 0.5), 0.07, 0.6, r2=0.04,
             rot=(rnd.uniform(20, 50), 0, a + 90), verts=5)


def coral_brain():
    lump(C("#f2c14e", rough=0.8), (0, 0, 0.0), (1.2, 1.1, 0.85), sub=2, jitter=0.06, seed=1, smooth=True, flat_bottom=-0.1)
    for k in range(4):
        r = 0.35 + k * 0.22
        ring(C("#d99a2e"), (0, 0, 0.84 * math.sqrt(max(0.0, 1 - (r / 1.15) ** 2)) - 0.02),
             major=r, minor=0.05, seg=14, mseg=4, scale=(1.0, 0.92, 1))


def coral_fan():
    purple = ["#a66bd6", "#c48ae8"]
    post(C(purple[0]), (0, 0, 0), 0.08, 0.3, verts=5)
    for k, s in enumerate((1.0, 0.75)):
        lump(C(purple[k], rough=0.7), (0, 0.02 * k, 0.9), (0.85 * s, 0.05, 0.75 * s), sub=1, jitter=0.12, seed=k, smooth=False, flat_bottom=-0.7)
    for i in range(5):
        a = -60 + i * 30
        post(C("#8a52bd"), (0, -0.03, 0.25), 0.02, 1.1, rot=(0, a, 0), verts=3, smooth=False)


def coral_tubes():
    cols = ["#ee7354", "#f29a4a", "#ffb35c"]
    rnd = random.Random(5)
    for i in range(7):
        a = i * 2.4
        r = 0.12 + 0.18 * (i ** 0.5)
        h = rnd.uniform(0.5, 1.2)
        x, y = math.cos(a) * r, math.sin(a) * r
        post(C(cols[i % 3], rough=0.7), (x, y, -0.05), 0.15, h, r2=0.17, verts=8, rot=(rnd.uniform(-8, 8), rnd.uniform(-8, 8), 0))
        disc(C("#7a2e2a"), (x, y, h - 0.04), r=0.11, depth=0.05, verts=8)


def shell_conch():
    # A big decorative conch (0.7 m): spiral of shrinking lumps + pink lip.
    for i in range(6):
        t = i / 5
        r = 0.32 * (1 - t * 0.75)
        lump(C("#f6d9b8" if i % 2 else "#eac39a", rough=0.5), (-0.1 + t * 0.45, 0, 0.22 + t * 0.12), (r * 1.1, r, r), sub=1, jitter=0, smooth=True,
             rot=(0, 0, i * 25))
        spike(C("#f6d9b8"), (-0.1 + t * 0.45, 0, 0.22 + t * 0.12 + r * 0.8), r * 0.25, r * 0.5, verts=4)
    lump(C("#f4a6b4", rough=0.4), (-0.28, 0.1, 0.18), (0.22, 0.12, 0.2), sub=1, jitter=0, smooth=True)


def shell_scallop():
    cols = ["#f6a36a", "#ffd2b0"]
    for k in range(7):
        lump(C(cols[k % 2], rough=0.5), (0, 0, 0.0), (0.08, 0.3, 0.1), rot=(0, 0, -54 + k * 18), sub=0, jitter=0, smooth=True, flat_bottom=-0.2)
    slab(C(cols[0]), (0, -0.02, 0.02), (0.1, 0.06, 0.04), bevel=0.4)


def starfish():
    for i, a, x, y in ring_of(5, 0.13):
        lump(C("#ef6a4a", rough=0.6), (x, y, 0.02), (0.15, 0.06, 0.04), rot=(0, 0, math.degrees(a)), sub=0, jitter=0, smooth=True)
    lump(C("#f28a5a", rough=0.6), (0, 0, 0.03), (0.08, 0.08, 0.05), sub=0, jitter=0, smooth=True)


def beach_rock():
    lump(C("#985337", rough=0.95), (0, 0, 0.6), (1.6, 1.3, 1.0), sub=1, jitter=0.25, seed=8, flat_bottom=-0.6, squash_top=0.3)
    lump(C("#b06a45", rough=0.95), (0.9, 0.6, 0.25), (0.6, 0.55, 0.45), sub=0, jitter=0.2, seed=9)
    puff(C("#456c39"), (-0.2, 0.1, 1.22), (0.9, 0.7, 0.25), seed=2, sub=1)
    for i, a, x, y in ring_of(5, 1.15, 0.3):
        lump(C("#efe4cf"), (x, y * 0.85, 0.55), (0.08, 0.08, 0.05), sub=0, jitter=0, smooth=True)


def driftwood():
    grey = C("#c9b9a2", rough=0.95)
    post(grey, (-1.4, 0, 0.22), 0.22, 2.8, r2=0.14, rot=(0, 90, 6), verts=7)
    post(grey, (0.3, 0.05, 0.3), 0.1, 0.9, r2=0.04, rot=(0, 60, 40), verts=5)
    post(C("#b3a38c", rough=0.95), (-0.6, 0, 0.3), 0.09, 0.7, r2=0.04, rot=(0, -50, -30), verts=5)
    lump(C("#a8957c", rough=0.95), (-1.45, 0, 0.25), (0.3, 0.32, 0.3), sub=0, jitter=0.2, seed=3)


PROPS = [
    ("palm_a", palm_a, "reef/shell cay", "cylinder r0.4 h7 (trunk only)"),
    ("palm_b", palm_b, "reef", "cylinder r0.4 h5 (trunk leans; or none)"),
    ("coral_branch", coral_branch, "reef (shallows/shore)", "none"),
    ("coral_brain", coral_brain, "reef", "cylinder r1.1 h0.9"),
    ("coral_fan", coral_fan, "reef", "none"),
    ("coral_tubes", coral_tubes, "reef", "none"),
    ("shell_conch", shell_conch, "reef", "none"),
    ("shell_scallop", shell_scallop, "reef", "none"),
    ("starfish", starfish, "reef", "none"),
    ("beach_rock", beach_rock, "reef/shell cay", "box 3.0 x 1.6 x 2.4"),
    ("driftwood", driftwood, "reef/cliffs/harbour", "none (or box 3 x 0.4 x 0.5)"),
]
