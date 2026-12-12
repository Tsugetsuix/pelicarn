"""Sea-bird cliffs: rock columns, sea stacks, grassy-topped cliff block,
nesting rock, tide pool, sea thrift."""
import math
import random

from pkit import C, leaf, lump, post, puff, ring_of, slab, spike, disc

STONE = ["#6f7378", "#80858a", "#5f6368"]
GUANO = "#f4f4ee"
GRASS = ["#6b9a45", "#7fb04f", "#56843a"]


def _strata(r0, r1, h, seed, layers=4, tones=STONE, verts=7):
    """Stacked, slightly offset frustums: a chunky layered rock pillar."""
    rnd = random.Random(seed)
    z = -0.4
    lh = (h + 0.4) / layers
    for i in range(layers):
        t0, t1 = i / layers, (i + 1) / layers
        ra = r0 + (r1 - r0) * t0
        rb = r0 + (r1 - r0) * t1
        off = (rnd.uniform(-0.12, 0.12) * ra, rnd.uniform(-0.12, 0.12) * ra)
        post(C(tones[i % len(tones)], rough=0.95), (off[0], off[1], z), ra * rnd.uniform(1.0, 1.08), lh + 0.05,
             r2=rb * rnd.uniform(0.92, 1.0), verts=verts, smooth=False, rot=(0, 0, rnd.uniform(0, 50)))
        z += lh
    return z


def _guano_cap(r, z, seed):
    post(C(GUANO, rough=0.7), (0, 0, z - 0.1), r * 1.04, 0.55, r2=r * 0.8, verts=7, smooth=False, rot=(0, 0, seed * 13))
    rnd = random.Random(seed)
    for i in range(4):
        a = rnd.uniform(0, 6.28)
        slab(C(GUANO, rough=0.7), (math.cos(a) * r * 0.98, math.sin(a) * r * 0.98, z - 0.9 - rnd.uniform(0, 1.0)),
             (0.12, 0.05, rnd.uniform(0.5, 0.9)), rot=(0, 0, math.degrees(a) + 90), bevel=0.4)


def _ledges(r0, r1, h, seed, n=3):
    rnd = random.Random(seed)
    for i in range(n):
        t = 0.3 + 0.5 * i / max(1, n - 1)
        r = r0 + (r1 - r0) * t
        a = rnd.uniform(0, 6.28)
        x, y, z = math.cos(a) * r * 0.95, math.sin(a) * r * 0.95, h * t
        slab(C(STONE[1], rough=0.95), (x, y, z), (0.9, 0.5, 0.18), rot=(0, 0, math.degrees(a) + 90), bevel=0.3)
        slab(C(GUANO, rough=0.7), (x * 1.01, y * 1.01, z + 0.18), (0.75, 0.38, 0.05), rot=(0, 0, math.degrees(a) + 90), bevel=0.4)


def cliff_column():
    top = _strata(3.6, 2.5, 9.0, 1)
    _ledges(3.6, 2.5, 9.0, 1)
    _guano_cap(2.5, top, 1)
    for i, a, x, y in ring_of(4, 3.4, 0.6):
        lump(C(STONE[i % 3], rough=0.95), (x, y, 0.2), (1.1, 1.0, 0.9), sub=0, jitter=0.2, seed=i)


def cliff_column_tall():
    top = _strata(4.2, 2.6, 14.0, 2, layers=5)
    _ledges(4.2, 2.6, 14.0, 2, n=4)
    _guano_cap(2.6, top, 2)
    puff(C(GRASS[0]), (0.4, 0.3, top + 0.35), (1.6, 1.4, 0.4), seed=3, sub=1)


def sea_stack():
    top = _strata(2.4, 1.3, 11.0, 3, layers=5, tones=["#7d7a74", "#8e8a83", "#6b6862"])
    _ledges(2.4, 1.3, 11.0, 3, n=3)
    _guano_cap(1.3, top, 3)
    for i, a, x, y in ring_of(3, 2.2, 1.0):
        lump(C(STONE[i % 3], rough=0.95), (x, y, 0.0), (1.2, 1.0, 1.0), sub=0, jitter=0.2, seed=10 + i)


def cliff_block_grassy():
    # Flat-topped cliff chunk with a grassy cap that overhangs a little (12 m wide, 8 m tall).
    top = _strata(6.0, 5.4, 7.6, 4, layers=3, verts=10)
    post(C(GRASS[0]), (0, 0, top - 0.2), 5.9, 0.6, r2=5.7, verts=10, smooth=False)
    for i, a, x, y in ring_of(10, 5.8, 0.2):
        lump(C(GRASS[i % 3]), (x, y, top + 0.05), (0.8, 0.8, 0.45), sub=0, jitter=0.15, seed=i, smooth=True)
    for i, a, x, y in ring_of(3, 2.0, 0.5):
        lump(C(GRASS[(i + 1) % 3]), (x, y, top + 0.3), (1.2, 1.2, 0.4), sub=1, jitter=0.15, seed=20 + i, smooth=True)


def nesting_rock():
    # The habitat rock (r 1.5, 3 m) with guano and a grassy tuft for burrowing birds.
    top = _strata(1.6, 1.0, 2.8, 5, layers=2, verts=6)
    post(C(GUANO, rough=0.7), (0, 0, top - 0.08), 1.03, 0.25, r2=0.8, verts=6, smooth=False, rot=(0, 0, 20))
    puff(C(GRASS[1]), (0.3, 0.2, top + 0.15), (0.6, 0.5, 0.25), seed=2, sub=0)


def tide_pool():
    disc(C("#3f8fb0", rough=0.15), (0, 0, 0.02), r=2.4, depth=0.06, verts=12, scale=(1.15, 0.95, 1))
    rnd = random.Random(4)
    for i, a, x, y in ring_of(11, 2.55, 0.0):
        s = rnd.uniform(0.45, 0.8)
        lump(C(STONE[i % 3], rough=0.95), (x * 1.12, y * 0.95, 0.05), (s, s * 0.9, s * 0.6), sub=0, jitter=0.2, seed=i)
    lump(C("#e86b55"), (0.6, -0.4, 0.06), (0.14, 0.14, 0.05), sub=0, jitter=0, smooth=True)  # anemone
    lump(C("#f2c14e"), (-0.9, 0.5, 0.06), (0.12, 0.12, 0.05), sub=0, jitter=0, smooth=True)


def sea_thrift():
    # Pink pompom flowers on a grassy cushion, typical of sea-bird cliffs.
    puff(C(GRASS[2]), (0, 0, 0.0), (0.45, 0.45, 0.2), seed=6, sub=0, jitter=0.1)
    rnd = random.Random(6)
    for i in range(6):
        a = i * 1.05
        r = 0.15 + 0.12 * (i % 2)
        h = rnd.uniform(0.25, 0.4)
        x, y = math.cos(a) * r, math.sin(a) * r
        post(C(GRASS[0]), (x, y, 0.1), 0.012, h, verts=3, smooth=False)
        lump(C("#f29bc4" if i % 2 else "#e877ac", rough=0.6), (x, y, 0.1 + h), (0.07, 0.07, 0.06), sub=0, jitter=0.1, smooth=True)


PROPS = [
    ("cliff_column", cliff_column, "cliffs", "cylinder r3.2 h9 (or trimesh)"),
    ("cliff_column_tall", cliff_column_tall, "cliffs", "cylinder r3.6 h14"),
    ("sea_stack", sea_stack, "cliffs (in shallow sea)", "cylinder r2.0 h11"),
    ("cliff_block_grassy", cliff_block_grassy, "cliffs/test island", "cylinder r6 h8 (walkable top: trimesh)"),
    ("nesting_rock", nesting_rock, "cliffs", "cylinder r1.4 h3"),
    ("tide_pool", tide_pool, "cliffs/reef", "none (rim rocks are knee-high)"),
    ("sea_thrift", sea_thrift, "cliffs", "none"),
]
