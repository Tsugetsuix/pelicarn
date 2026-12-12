"""Generic scenery used on most islands: trees, bushes, grass, flowers, mushrooms,
rocks, logs, stumps, fences, signs, bridge, campfire, tent, supply piles."""
import math
import random

from pkit import C, leaf, lump, post, puff, ring_of, slab, spike, disc

BARK = "#7a5634"
BARK_D = "#5e3f26"
LEAF = ["#4f9a3e", "#6db648", "#3d8135", "#8cc955"]
WOOD = "#c08a52"
WOOD_D = "#9a6a3c"
WOOD_L = "#dcae72"
ROCK = ["#7d868e", "#979fa6", "#646c75"]
ROCK_WARM = ["#8d8478", "#a69d8f", "#746b60"]


def _trunk(h, r, seed=0, lean=0.0):
    post(C(BARK), (0, 0, -0.3), r * 1.15, h * 0.45 + 0.3, r2=r * 0.85, verts=8)
    post(C(BARK), (0, 0, h * 0.42), r * 0.85, h * 0.6, r2=r * 0.6, verts=8, rot=(lean, 0, 0))
    # Root flares.
    for i, a, x, y in ring_of(4, r * 0.9, seed * 0.7):
        lump(C(BARK_D), (x, y, 0.05), (r * 0.55, r * 0.55, r * 0.45), rot=(0, 0, math.degrees(a)), sub=1, jitter=0.1, seed=seed + i)


def _canopy(cz, w, h, seed, tones=(0, 1, 2), n=5):
    """A main crown plus smaller light/dark lobes around it."""
    rnd = random.Random(seed)
    puff(C(LEAF[tones[0]]), (0, 0, cz), (w * 0.5, w * 0.5, h * 0.5), seed=seed)
    for i, a, x, y in ring_of(n, w * 0.36, rnd.uniform(0, 6)):
        s = w * rnd.uniform(0.24, 0.32)
        tone = LEAF[tones[1]] if i % 2 == 0 else LEAF[tones[2]]
        puff(C(tone), (x, y, cz + h * rnd.uniform(-0.05, 0.25)), (s, s, s * 0.85), seed=seed + 10 + i, sub=1, jitter=0.06)
    puff(C(LEAF[tones[1]]), (w * 0.08, -w * 0.06, cz + h * 0.36), (w * 0.3, w * 0.3, h * 0.26), seed=seed + 30, sub=1)


def tree_round_a():
    _trunk(4.6, 0.58, 1)
    _canopy(6.0, 7.0, 4.8, 1)


def tree_round_b():
    # Taller, oval crown in two stacked masses (like the Bramble Isle trees).
    _trunk(5.0, 0.5, 2)
    _canopy(5.6, 5.4, 3.8, 2, tones=(2, 1, 3), n=4)
    puff(C(LEAF[0]), (0.3, 0.2, 7.6), (1.9, 1.9, 1.5), seed=40)


def tree_round_c():
    # Small young tree.
    _trunk(2.6, 0.32, 3)
    _canopy(3.4, 3.4, 2.8, 3, tones=(3, 0, 1), n=4)


def bush_a():
    puff(C(LEAF[2]), (0, 0, 0.55), (1.3, 1.3, 0.85), seed=5)
    puff(C(LEAF[0]), (0.55, 0.3, 0.75), (0.75, 0.75, 0.6), seed=6, sub=1)
    puff(C(LEAF[1]), (-0.5, -0.35, 0.7), (0.7, 0.7, 0.55), seed=7, sub=1)


def bush_b():
    for i, a, x, y in ring_of(3, 0.55, 0.4):
        puff(C(LEAF[[0, 2, 3][i]]), (x, y, 0.5), (0.8, 0.8, 0.65), seed=20 + i, sub=1)
    puff(C(LEAF[1]), (0, 0, 0.95), (0.7, 0.7, 0.55), seed=24, sub=1)


def bush_berry():
    puff(C("#3b7a3a"), (0, 0, 0.6), (1.1, 1.1, 0.8), seed=8)
    puff(C("#579a45"), (0.4, -0.3, 0.9), (0.6, 0.6, 0.45), seed=9, sub=1)
    rnd = random.Random(3)
    for i in range(12):
        a = rnd.uniform(0, 6.28)
        e = rnd.uniform(0.0, 1.0)
        x, y = math.cos(a) * 1.05 * math.cos(e * 0.9), math.sin(a) * 1.05 * math.cos(e * 0.9)
        lump(C("#d8364a" if i % 3 else "#7a3fb0", rough=0.4), (x, y, 0.55 + e * 0.65), (0.1, 0.1, 0.1), sub=0, jitter=0.0, smooth=True)


def _blades(color_list, n, h, spread, seed, w=0.07):
    rnd = random.Random(seed)
    for i in range(n):
        a = rnd.uniform(0, 6.28)
        r = rnd.uniform(0, spread)
        tilt = rnd.uniform(8, 28)
        spike(C(color_list[i % len(color_list)]), (math.cos(a) * r, math.sin(a) * r, -0.02), w, h * rnd.uniform(0.7, 1.1), verts=3,
              rot=(tilt * math.sin(a + 1.5), tilt * math.cos(a + 1.5), rnd.uniform(0, 90)))


def grass_tuft_a():
    _blades(["#6db648", "#8cc955", "#4f9a3e"], 9, 0.55, 0.15, 1)


def grass_tuft_b():
    _blades(["#9ac24e", "#b8d264", "#7aa83f"], 12, 0.8, 0.22, 2, w=0.06)


def _flower(x, y, h, petal, center, n=5, s=0.07):
    post(C("#4f9a3e"), (x, y, 0), 0.015, h, verts=3, smooth=False)
    disc(C(petal, rough=0.6), (x, y, h - 0.01), r=s * 1.4, depth=0.03, verts=n * 2 if n < 5 else 6)
    lump(C(center, rough=0.5), (x, y, h + 0.02), (s * 0.55, s * 0.55, s * 0.4), sub=0, jitter=0, smooth=True)


def _clump(petals, seed, n=5):
    rnd = random.Random(seed)
    lump(C("#5aa645"), (0, 0, 0.0), (0.28, 0.28, 0.12), sub=0, jitter=0.1, seed=seed, smooth=True)
    for i in range(n):
        a = i * 2.4 + seed
        r = 0.08 + 0.08 * (i % 3)
        _flower(math.cos(a) * r, math.sin(a) * r, rnd.uniform(0.22, 0.38), petals[i % len(petals)], "#ffd23a", s=0.06)


def flowers_a():
    _clump(["#ffffff", "#fff2a8"], 1)


def flowers_b():
    _clump(["#f27ab0", "#b780e8", "#ff9b6a"], 2)


def _mushroom(x, y, h, r, cap, dots=True, seed=0):
    post(C("#f3ead6"), (x, y, 0), r * 0.32, h, r2=r * 0.26, verts=6)
    lump(C(cap, rough=0.5), (x, y, h), (r, r, r * 0.6), sub=1, jitter=0.03, smooth=True, flat_bottom=0.0, seed=seed)
    if dots:
        for i, a, px, py in ring_of(4, r * 0.55, seed):
            lump(C("#fff8ea"), (x + px, y + py, h + r * 0.42), (r * 0.16, r * 0.16, r * 0.08), sub=0, jitter=0, smooth=True)
        lump(C("#fff8ea"), (x, y, h + r * 0.6), (r * 0.18, r * 0.18, r * 0.08), sub=0, jitter=0, smooth=True)


def mushroom_red():
    _mushroom(0, 0, 0.35, 0.28, "#e0413a")


def mushroom_cluster():
    _mushroom(0, 0, 0.26, 0.17, "#c88a4c", dots=False, seed=1)
    _mushroom(0.2, 0.1, 0.18, 0.12, "#d99c5c", dots=False, seed=2)
    _mushroom(-0.12, 0.18, 0.14, 0.09, "#b5743e", dots=False, seed=3)


def _rock(size, seed, tones=ROCK, extra=1):
    w, d, h = size
    lump(C(tones[0], rough=0.9), (0, 0, h * 0.42), (w * 0.5, d * 0.5, h * 0.58), sub=1, jitter=0.28, seed=seed, flat_bottom=-0.72, squash_top=0.35)
    rnd = random.Random(seed)
    for i in range(extra):
        a = rnd.uniform(0, 6.28)
        s = rnd.uniform(0.3, 0.42)
        lump(C(tones[1 + i % 2], rough=0.9), (math.cos(a) * w * 0.38, math.sin(a) * d * 0.38, h * 0.2),
             (w * s, d * s, h * s * 1.1), sub=1, jitter=0.2, seed=seed + 7 + i, flat_bottom=-0.6)


def rock_small_a():
    _rock((0.7, 0.6, 0.45), 11, extra=0)


def rock_small_b():
    _rock((0.8, 0.5, 0.5), 12, ROCK_WARM, extra=1)


def rock_medium_a():
    _rock((2.4, 2.0, 1.6), 13, extra=1)


def rock_medium_b():
    _rock((2.0, 2.2, 1.3), 14, ROCK_WARM, extra=2)


def rock_large_a():
    _rock((4.0, 3.2, 2.4), 15, extra=2)
    lump(C("#6db648"), (0.2, 0.1, 2.25), (1.0, 0.8, 0.2), sub=1, jitter=0.2, seed=3, smooth=True)  # mossy top


def rock_large_b():
    _rock((3.6, 3.6, 3.0), 16, ROCK_WARM, extra=2)


def log():
    post(C(BARK), (-2.0, 0, 0.45), 0.45, 4.0, rot=(0, 90, 0), verts=10)
    for x in (-2.02, 2.02):
        disc(C("#e2b47a"), (x, 0, 0.45), r=0.38, depth=0.02, verts=10, rot=(0, 90, 0))
        disc(C("#c8935a"), (x + (0.01 if x > 0 else -0.01), 0, 0.45), r=0.2, depth=0.02, verts=10, rot=(0, 90, 0))
    lump(C("#6db648"), (0.5, 0, 0.85), (1.1, 0.35, 0.1), sub=1, jitter=0.25, seed=4, smooth=True)
    lump(C("#4f9a3e"), (-1.0, 0.1, 0.83), (0.5, 0.3, 0.09), sub=1, jitter=0.25, seed=5, smooth=True)
    _mushroom(1.3, 0.42, 0.12, 0.09, "#e0413a", seed=6)


def stump():
    post(C(BARK), (0, 0, -0.1), 0.6, 0.85, r2=0.5, verts=10)
    disc(C("#e2b47a"), (0, 0, 0.74), r=0.47, depth=0.04, verts=10)
    disc(C("#c8935a"), (0, 0, 0.76), r=0.26, depth=0.02, verts=10)
    for i, a, x, y in ring_of(4, 0.5, 0.3):
        lump(C(BARK_D), (x, y, 0.05), (0.32, 0.32, 0.22), rot=(0, 0, math.degrees(a)), sub=1, jitter=0.1, seed=i)


def fence_section():
    for x in (-1.0, 1.0):
        post(C(WOOD_D), (x, 0, -0.2), 0.08, 1.3, verts=6)
        spike(C(WOOD_D), (x, 0, 1.1), 0.08, 0.12, verts=6)
    for z in (0.45, 0.85):
        slab(C(WOOD), (0, 0.0, z), (1.08, 0.04, 0.08), rot=(0, 2 if z > 0.5 else -2, 0), bevel=0.4)


def fence_post():
    post(C(WOOD_D), (0, 0, -0.2), 0.09, 1.35, verts=6)
    spike(C(WOOD_D), (0, 0, 1.15), 0.09, 0.14, verts=6)


def signpost():
    post(C(WOOD_D), (0, 0, -0.2), 0.08, 2.1, verts=6)
    slab(C(WOOD_L), (0.35, 0.0, 1.6), (0.55, 0.05, 0.16), rot=(0, -4, 0), bevel=0.4)
    spike(C(WOOD_L), (0.9, 0.0, 1.6), 0.16, 0.18, verts=3, rot=(0, 90, 0), scale=(1, 0.3, 1))
    slab(C(WOOD), (-0.3, 0.0, 1.2), (0.5, 0.05, 0.14), rot=(0, 5, 0), bevel=0.4)
    spike(C(WOOD), (-0.82, 0.0, 1.2), 0.14, 0.16, verts=3, rot=(0, -90, 0), scale=(1, 0.3, 1))


def bridge_small():
    # A short arched plank footbridge spanning ~4 m along Y.
    n = 9
    for i in range(n):
        t = (i / (n - 1)) * 2 - 1
        y = t * 2.0
        z = 0.15 + 0.55 * (1 - t * t)
        slab(C(WOOD if i % 2 else WOOD_L), (0, y, z), (0.75, 0.2, 0.05), rot=(math.degrees(math.atan(-1.1 * t * 0.5)) * 1.0, 0, 0), bevel=0.4)
    for x in (-0.78, 0.78):
        for y in (-1.8, 0, 1.8):
            post(C(WOOD_D), (x, y, -0.2), 0.06, 1.1 + 0.55 * (1 - (y / 2) ** 2), verts=6)
        for k in range(4):
            y0, y1 = -1.8 + k * 0.9, -1.8 + (k + 1) * 0.9
            z0, z1 = 0.95 + 0.55 * (1 - (y0 / 2) ** 2), 0.95 + 0.55 * (1 - (y1 / 2) ** 2)
            slab(C(WOOD), (x, (y0 + y1) / 2, (z0 + z1) / 2), (0.04, 0.47, 0.04), rot=(math.degrees(math.atan2(z1 - z0, y1 - y0)), 0, 0), bevel=0.3)


def campfire():
    for i, a, x, y in ring_of(8, 0.55):
        lump(C(ROCK[i % 3], rough=0.9), (x, y, 0.08), (0.17, 0.15, 0.13), sub=0, jitter=0.2, seed=i)
    # Leaning logs as a little teepee.
    for i in range(4):
        a = i * math.pi / 2 + 0.4
        o = post(C(BARK if i % 2 else WOOD_D), (math.cos(a) * 0.32, math.sin(a) * 0.32, 0.03), 0.06, 0.6, verts=6)
        o.rotation_euler = (math.sin(a) * 0.65, -math.cos(a) * 0.65, 0)
    lump(C("#ff9a2e", emit=1.5), (0, 0, 0.18), (0.24, 0.24, 0.3), sub=1, jitter=0.15, seed=2, smooth=True)
    spike(C("#ffd23a", emit=2.0), (0, 0, 0.15), 0.17, 0.55, verts=5, smooth=True)
    spike(C("#ff6a2a", emit=1.5), (0.1, 0.05, 0.12), 0.1, 0.35, verts=5, smooth=True)


def tent():
    # A-frame canvas tent, door facing +Y.
    import bpy
    import bmesh
    bm = bmesh.new()
    w, d, h = 1.3, 1.5, 1.7
    v = [bm.verts.new(p) for p in [(-w, -d, 0), (w, -d, 0), (0, -d, h), (-w, d, 0), (w, d, 0), (0, d, h)]]
    bm.faces.new((v[0], v[3], v[5], v[2]))
    bm.faces.new((v[1], v[2], v[5], v[4]))
    bm.faces.new((v[0], v[2], v[1]))
    me = bpy.data.meshes.new("tent_canvas")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("tent_canvas", me)
    bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(C("#efe2c4"))
    m = o.modifiers.new("s", "SOLIDIFY")
    m.thickness = 0.05
    # Front flaps (open door) in a warm stripe colour.
    import bmesh as bm2
    for sx in (-1, 1):
        b = bm2.new()
        p = [b.verts.new(q) for q in [(0, d, h), (sx * w, d, 0), (sx * w * 0.35, d + 0.25, 0)]]
        b.faces.new(p)
        me2 = bpy.data.meshes.new("flap")
        b.to_mesh(me2)
        b.free()
        f = bpy.data.objects.new("flap", me2)
        bpy.context.scene.collection.objects.link(f)
        f.data.materials.append(C("#c8553d"))
        mm = f.modifiers.new("s", "SOLIDIFY")
        mm.thickness = 0.04
    lump(C("#4a3a30"), (0, d - 0.05, 0.5), (0.5, 0.02, 0.55), sub=1, jitter=0, smooth=True)  # dark doorway
    for y in (-d - 0.05, d + 0.05):
        post(C(WOOD_D), (0, y, 0), 0.04, h + 0.25, verts=5)
    for sx in (-1, 1):
        for y in (-d, d):
            spike(C(WOOD_D), (sx * (w + 0.35), y * 1.1, 0), 0.03, 0.25, verts=4)


def supply_planks():
    for k in range(4):
        z = 0.08 + k * 0.13
        for j in range(3 - (k % 2)):
            slab(C([WOOD, WOOD_L, WOOD_D][(j + k) % 3]), ((j - 1 + 0.5 * (k % 2)) * 0.3, 0, z), (0.14, 0.9, 0.05), rot=(0, 0, (k % 2) * 4 - 2), bevel=0.4)
    for y in (-0.6, 0.6):
        slab(C("#a8875a"), (0, y, 0.3), (0.52, 0.025, 0.3), bevel=0.3)  # rope band


def _crate(loc, s=0.45, rot=0):
    slab(C(WOOD), loc, (s, s, s), rot=(0, 0, rot), bevel=0.12)
    x, y, z = loc
    slab(C(WOOD_D), (x, y, z), (s * 1.03, s * 1.03, s * 0.12), rot=(0, 0, rot), bevel=0.3)
    slab(C(WOOD_D), (x, y, z + s * 0.75), (s * 1.03, s * 1.03, s * 0.1), rot=(0, 0, rot), bevel=0.3)
    slab(C(WOOD_D), (x, y, z - s * 0.75), (s * 1.03, s * 1.03, s * 0.1), rot=(0, 0, rot), bevel=0.3)


def supply_crates():
    _crate((0, 0, 0.45))
    _crate((0.95, 0.1, 0.35), 0.35, 12)
    _crate((0.2, 0.05, 1.22), 0.32, -8)
    slab(C("#d9c89a"), (-0.9, 0.2, 0.3), (0.3, 0.35, 0.3), bevel=0.5)  # sack
    lump(C("#cdb98a"), (-0.9, 0.2, 0.62), (0.22, 0.25, 0.12), sub=1, jitter=0, smooth=True)


PROPS = [
    ("tree_round_a", tree_round_a, "generic/woodland", "cylinder r0.5 h5 (trunk only)"),
    ("tree_round_b", tree_round_b, "generic/woodland", "cylinder r0.45 h5 (trunk only)"),
    ("tree_round_c", tree_round_c, "generic/woodland", "cylinder r0.3 h3 (trunk only)"),
    ("bush_a", bush_a, "generic", "none (walk-through) or sphere r1.1"),
    ("bush_b", bush_b, "generic", "none"),
    ("bush_berry", bush_berry, "generic/woodland", "none"),
    ("grass_tuft_a", grass_tuft_a, "generic", "none"),
    ("grass_tuft_b", grass_tuft_b, "generic", "none"),
    ("flowers_a", flowers_a, "generic", "none"),
    ("flowers_b", flowers_b, "generic", "none"),
    ("mushroom_red", mushroom_red, "generic/woodland", "none"),
    ("mushroom_cluster", mushroom_cluster, "generic/woodland", "none"),
    ("rock_small_a", rock_small_a, "generic", "none"),
    ("rock_small_b", rock_small_b, "generic", "none"),
    ("rock_medium_a", rock_medium_a, "generic", "box 2.2 x 1.5 x 1.8"),
    ("rock_medium_b", rock_medium_b, "generic", "box 2.0 x 1.3 x 2.0"),
    ("rock_large_a", rock_large_a, "generic", "box 3.6 x 2.3 x 3.0"),
    ("rock_large_b", rock_large_b, "generic", "cylinder r1.7 h2.8"),
    ("log", log, "generic/woodland", "box 4.0 x 0.9 x 0.9 (or capsule r0.45 along X)"),
    ("stump", stump, "generic/woodland", "cylinder r0.55 h0.8"),
    ("fence_section", fence_section, "generic", "box 2.2 x 1.1 x 0.2"),
    ("fence_post", fence_post, "generic", "cylinder r0.1 h1.2"),
    ("signpost", signpost, "generic", "cylinder r0.1 h2"),
    ("bridge_small", bridge_small, "generic", "walkable: trimesh, or 3 boxes along the arch"),
    ("campfire", campfire, "generic", "cylinder r0.6 h0.3"),
    ("tent", tent, "generic", "box 2.6 x 1.7 x 3.0"),
    ("supply_planks", supply_planks, "gather", "box 0.9 x 0.6 x 1.8"),
    ("supply_crates", supply_crates, "gather/harbour", "box 2.4 x 1.2 x 1.0"),
]
