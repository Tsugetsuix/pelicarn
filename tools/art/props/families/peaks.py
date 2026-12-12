"""Peaks / alpine: snowy peak, snowy rocks, snowy pines, ice, snow mound, alpine flowers."""
import math
import random

from pkit import C, leaf, lump, post, puff, ring_of, slab, spike, disc

SLATE = ["#63778e", "#72869c", "#556a80"]
SNOW = ["#f4fbff", "#e3f0fa"]
ICE = ["#79c1d9", "#9ad6ea", "#5fa9c6"]


def peak_snowy():
    # The big edge landmark (placeholder: cone r9, ~15 m high with a snow cap).
    rnd = random.Random(1)
    spike(C(SLATE[0], rough=0.95), (0, 0, -0.5), 8.5, 15.5, verts=9, rot=(0, 0, 10))
    for i, a, x, y in ring_of(5, 6.0, 0.4):
        spike(C(SLATE[1 + i % 2], rough=0.95), (x, y, -0.3), 3.4, rnd.uniform(5, 8), verts=7, rot=(0, 0, i * 30))
    # Snow cap: a cone that sits over the top part, plus drips.
    spike(C(SNOW[0], rough=0.6), (0, 0, 7.6), 4.5, 7.5, verts=9, rot=(0, 0, 10))
    for i, a, x, y in ring_of(6, 4.0, 0.2):
        spike(C(SNOW[1], rough=0.6), (x * 1.05, y * 1.05, 6.2), 1.0, 2.2, verts=5, rot=(180, 0, 0))


def _snowy_rock(w, d, h, seed):
    lump(C(SLATE[seed % 3], rough=0.95), (0, 0, h * 0.42), (w / 2, d / 2, h * 0.58), sub=1, jitter=0.25, seed=seed, flat_bottom=-0.72, squash_top=0.3)
    lump(C(SNOW[0], rough=0.6), (w * 0.05, 0, h * 0.86), (w * 0.4, d * 0.38, h * 0.18), sub=1, jitter=0.15, seed=seed + 1, smooth=True)


def rock_snowy_a():
    _snowy_rock(2.4, 2.0, 1.6, 1)


def rock_snowy_b():
    _snowy_rock(4.2, 3.4, 2.8, 2)
    lump(C(SLATE[2], rough=0.95), (1.8, 1.0, 0.3), (0.8, 0.7, 0.6), sub=0, jitter=0.2, seed=5)


def _pine_snow(scale, seed):
    post(C("#644c39"), (0, 0, -0.3), 0.42 * scale, 4.0 * scale, r2=0.3 * scale, verts=7)
    for lvl in range(3):
        z = (3.0 + lvl * 1.6) * scale
        r = (2.3 - lvl * 0.35) * scale
        spike(C("#246553" if lvl % 2 == 0 else "#2f7a5e"), (0, 0, z - 1.0 * scale), r, 3.2 * scale, verts=8, rot=(0, 0, lvl * 22 + seed))
        # Snow sits on each layer as a lighter, smaller cone just above.
        base = z - 1.0 * scale
        H = 3.2 * scale
        # A snow collar on the visible skirt of each tier (the tier above hides the rest).
        lo = (0.6 if lvl < 2 else 1.4) * scale
        top_h = 1.6 * scale if lvl < 2 else H * 0.97
        r_lo, r_hi = r * (1 - lo / H) * 1.06, r * (1 - top_h / H) * 1.06
        post(C(SNOW[lvl % 2], rough=0.6), (0, 0, base + lo + 0.05), r_lo, top_h - lo, r2=r_hi, verts=8,
             smooth=False, rot=(0, 0, lvl * 22 + seed))


def pine_snow():
    _pine_snow(1.0, 0)


def pine_snow_small():
    _pine_snow(0.6, 11)


def ice_chunk():
    lump(C(ICE[0], rough=0.15), (0, 0, 0.7), (1.1, 0.9, 1.0), sub=0, jitter=0.25, seed=3, flat_bottom=-0.6)
    lump(C(ICE[1], rough=0.15), (0.8, 0.4, 0.4), (0.55, 0.5, 0.6), sub=0, jitter=0.25, seed=4, flat_bottom=-0.6)
    lump(C(SNOW[0], rough=0.6), (0, 0, 1.45), (0.7, 0.55, 0.15), sub=0, jitter=0.2, seed=5, smooth=True)


def ice_shard():
    # Glacier edge column (placeholder: r2.3 -> 1.6, ~4-6 m).
    post(C(ICE[0], rough=0.15), (0, 0, -0.4), 2.2, 5.0, r2=1.5, verts=5, smooth=False)
    spike(C(ICE[1], rough=0.15), (0.2, 0, 4.5), 1.5, 1.6, verts=5, rot=(6, 4, 0))
    spike(C(ICE[2], rough=0.15), (1.7, 0.6, -0.2), 0.9, 3.0, verts=5, rot=(0, 14, 0))
    spike(C(SNOW[0], rough=0.6), (0, 0, 4.45), 1.6, 0.6, verts=5, r2=1.1)


def snow_mound():
    puff(C(SNOW[0], rough=0.6), (0, 0, -0.1), (3.0, 2.0, 1.0), seed=6, jitter=0.06)
    puff(C(SNOW[1], rough=0.6), (1.4, 0.5, 0.1), (1.3, 1.0, 0.6), seed=7, sub=1)
    puff(C(SNOW[1], rough=0.6), (-1.5, -0.4, 0.0), (1.1, 0.9, 0.5), seed=8, sub=1)


def alpine_flowers():
    # Edelweiss-like white stars and yellow alpine poppies on a moss cushion.
    puff(C("#729654"), (0, 0, 0.0), (0.45, 0.4, 0.16), seed=2, sub=0, jitter=0.1)
    rnd = random.Random(3)
    for i in range(5):
        a = i * 1.26
        x, y = math.cos(a) * 0.22, math.sin(a) * 0.2
        h = rnd.uniform(0.14, 0.26)
        post(C("#5d7f45"), (x, y, 0.05), 0.012, h, verts=3, smooth=False)
        disc(C("#f6f3ec" if i % 2 else "#ffbf35", rough=0.6), (x, y, 0.05 + h), r=0.07, depth=0.02, verts=5 if i % 2 else 6)
        lump(C("#e8c84a" if i % 2 else "#e86a2a"), (x, y, 0.08 + h), (0.025, 0.025, 0.02), sub=0, jitter=0, smooth=True)


PROPS = [
    ("peak_snowy", peak_snowy, "peaks (edge landmark)", "cone/cylinder r7 h14 (or trimesh)"),
    ("rock_snowy_a", rock_snowy_a, "peaks", "box 2.2 x 1.5 x 1.8"),
    ("rock_snowy_b", rock_snowy_b, "peaks", "box 3.8 x 2.7 x 3.0"),
    ("pine_snow", pine_snow, "peaks (replaces _pine)", "cylinder r0.45 h4 (trunk only)"),
    ("pine_snow_small", pine_snow_small, "peaks", "cylinder r0.3 h2.5"),
    ("ice_chunk", ice_chunk, "peaks", "box 2.0 x 1.5 x 1.8"),
    ("ice_shard", ice_shard, "peaks (glacier edge)", "cylinder r1.9 h5"),
    ("snow_mound", snow_mound, "peaks (habitat snow drift)", "none or box 5 x 1 x 3.5"),
    ("alpine_flowers", alpine_flowers, "peaks", "none"),
]
