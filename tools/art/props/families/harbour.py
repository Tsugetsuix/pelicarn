"""Harbour town: houses, lighthouse, jetty, crates, barrels, lamp posts, nets,
boat, bollard, lobster pot, stone water basin."""
import math

import bpy
import bmesh
from mathutils import Matrix

from pkit import C, leaf, lump, post, puff, ring_of, slab, spike, disc, ring

WOOD = "#c08a52"
WOOD_D = "#8a5a32"
WOOD_L = "#dcae72"
BRASS = "#d9a441"
STONE = ["#a9a39a", "#bdb7ad", "#8f8a82"]


def _prism(material, w, d, h, z, overhang=0.35):
    """Gabled roof: ridge along X. w/d are half extents of the wall box."""
    bm = bmesh.new()
    W, D = w + overhang, d + overhang
    v = [bm.verts.new(p) for p in [(-W, -D, z), (W, -D, z), (W, 0, z + h), (-W, 0, z + h),
                                   (-W, D, z), (W, D, z)]]
    bm.faces.new((v[0], v[1], v[2], v[3]))
    bm.faces.new((v[3], v[2], v[5], v[4]))
    bm.faces.new((v[0], v[3], v[4]))
    bm.faces.new((v[1], v[5], v[2]))
    bm.faces.new((v[0], v[4], v[5], v[1]))
    me = bpy.data.meshes.new("roof")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("roof", me)
    bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(material)
    return o


def _gable_wall(material, w, d, h, z):
    for sx in (-1, 1):
        bm = bmesh.new()
        p = [bm.verts.new(q) for q in [(sx * w, -d, z), (sx * w, d, z), (sx * w, 0, z + h)]]
        bm.faces.new(p if sx > 0 else list(reversed(p)))
        me = bpy.data.meshes.new("gable")
        bm.to_mesh(me)
        bm.free()
        o = bpy.data.objects.new("gable", me)
        bpy.context.scene.collection.objects.link(o)
        o.data.materials.append(material)


def _window(x, y, z, face_y=True, frame="#f6f1e4"):
    if face_y:
        slab(C(frame), (x, y, z), (0.48, 0.06, 0.58), bevel=0.3)
        slab(C("#6fa8c8", rough=0.2), (x, y + (0.04 if y > 0 else -0.04), z), (0.36, 0.05, 0.46), bevel=0.2)
        slab(C(frame), (x, y + (0.07 if y > 0 else -0.07), z), (0.4, 0.03, 0.04), bevel=0)
    else:
        slab(C(frame), (x, y, z), (0.06, 0.48, 0.58), bevel=0.3)
        slab(C("#6fa8c8", rough=0.2), (x + (0.04 if x > 0 else -0.04), y, z), (0.05, 0.36, 0.46), bevel=0.2)


def _house(wall, trim, roof, door, tall=1):
    w = d = 2.6
    hw = 2.9 + 2.2 * tall
    slab(C(STONE[2], rough=0.95), (0, 0, 0.1), (w + 0.15, d + 0.15, 0.4), bevel=0.2)  # plinth (sinks 0.3)
    slab(C(wall), (0, 0, hw / 2 + 0.3), (w, d, hw / 2), bevel=0.05)
    for sx in (-1, 1):
        for sy in (-1, 1):
            slab(C(trim), (sx * w, sy * d, hw / 2 + 0.3), (0.14, 0.14, hw / 2), bevel=0.3)
    _gable_wall(C(wall), w, d, 2.6, hw + 0.3)
    _prism(C(roof, rough=0.7), w, d, 2.8, hw + 0.2)
    slab(C(roof, rough=0.7), (0, 0, hw + 0.2 + 2.8), (w + 0.4, 0.14, 0.1), bevel=0.4)  # ridge
    slab(C("#9a5a44"), (1.4, 0.9, hw + 2.2), (0.35, 0.35, 1.0), bevel=0.2)  # chimney
    slab(C("#5a4a44"), (1.4, 0.9, hw + 3.25), (0.42, 0.42, 0.1), bevel=0.3)
    # Door at the front (+Y), round-topped.
    slab(C(door), (0.0, d + 0.03, 1.35), (0.55, 0.06, 1.0), bevel=0.2)
    post(C(door), (0, d + 0.03, 2.35), 0.55, 0.12, verts=10, rot=(90, 0, 0), smooth=False, scale=(1, 0.75, 1))
    lump(C(BRASS, rough=0.3, metal=0.6), (0.35, d + 0.12, 1.4), (0.06, 0.06, 0.06), sub=0, jitter=0, smooth=True)
    slab(C(STONE[1]), (0, d + 0.45, 0.25), (0.8, 0.4, 0.12), bevel=0.3)  # step
    _window(-1.6, d + 0.02, 1.8)
    _window(1.6, d + 0.02, 1.8)
    for k in range(tall):
        z = 4.3 + k * 2.2
        _window(-1.2, d + 0.02, z)
        _window(1.2, d + 0.02, z)
        _window(-1.2, -d - 0.02, z)
        _window(1.2, -d - 0.02, z)
    _window(w + 0.02, 0, 1.8, face_y=False)
    _window(-w - 0.02, 0, 1.8, face_y=False)
    # Window boxes with flowers.
    for x in (-1.6, 1.6):
        slab(C(trim), (x, d + 0.28, 1.12), (0.5, 0.18, 0.12), bevel=0.3)
        for k in range(3):
            lump(C(["#e8402a", "#ffd23a", "#f27ab0"][k]), (x - 0.3 + k * 0.3, d + 0.3, 1.32), (0.13, 0.13, 0.11), sub=0, jitter=0.1, smooth=True)


def house_a():
    _house("#f0dcb0", "#7a5634", "#b5473a", "#2f6f73")


def house_b():
    _house("#c9dde6", "#f6f1e4", "#5a4a6a", "#c0433a")


def house_c():
    _house("#f3c9b0", "#f6f1e4", "#2f6f73", "#5a4a6a", tall=0)


def lighthouse():
    red, white = C("#d0453a"), C("#f6f1e4")
    slab(C(STONE[2], rough=0.95), (0, 0, 0.1), (2.6, 2.6, 0.5), bevel=0.25)
    n = 5
    for i in range(n):
        r0 = 2.1 - i * 0.18
        post(red if i % 2 == 0 else white, (0, 0, 0.6 + i * 2.2), r0, 2.2, r2=r0 - 0.18, verts=14)
    top = 0.6 + n * 2.2
    post(C("#3b4a52"), (0, 0, top), 1.6, 0.3, verts=14)
    ring(C(BRASS, rough=0.3, metal=0.7), (0, 0, top + 1.0), major=1.45, minor=0.05, seg=14, mseg=4)
    for i, a, x, y in ring_of(8, 1.45):
        post(C(BRASS, rough=0.3, metal=0.7), (x, y, top + 0.3), 0.04, 0.75, verts=4)
    post(C("#ffe9a0", emit=2.0), (0, 0, top + 0.3), 0.85, 1.2, verts=10)
    for i, a, x, y in ring_of(6, 1.0):
        post(C(BRASS, rough=0.3, metal=0.7), (x, y, top + 0.3), 0.06, 1.2, verts=4)
    spike(red, (0, 0, top + 1.5), 1.3, 1.1, verts=14, smooth=True)
    lump(C(BRASS, rough=0.3, metal=0.7), (0, 0, top + 2.65), (0.18, 0.18, 0.18), sub=1, jitter=0, smooth=True)
    slab(C("#2f6f73"), (0, 2.05, 1.5), (0.5, 0.2, 0.9), bevel=0.3)  # door
    for i in range(3):
        _window(0, 1.85 - i * 0.2 + 0.0, 4.0 + i * 3.0)


def jetty_section():
    # 4 m long (along Y) x 2.4 m wide; deck top at z = 0.2, pilings reach 3 m below the origin.
    for i in range(10):
        slab(C([WOOD, WOOD_L, WOOD][i % 3]), (0, -1.8 + i * 0.4, 0.12), (1.2, 0.18, 0.08), rot=(0, 0, (i % 3 - 1) * 1.5), bevel=0.4)
    for sx in (-1, 1):
        slab(C(WOOD_D), (sx * 1.0, 0, -0.08), (0.1, 2.0, 0.12), bevel=0.3)
        for y in (-1.7, 1.7):
            post(C("#764427"), (sx * 1.15, y, -3.0), 0.18, 3.6, verts=8)
            disc(C("#a06a3c"), (sx * 1.15, y, 0.6), r=0.16, depth=0.02, verts=8)
    ring(C("#cfc3a5"), (1.15, 1.7, 0.35), major=0.2, minor=0.04, seg=10, mseg=4)


def crate():
    from families.generic import _crate
    _crate((0, 0, 0.45))


def barrel():
    body = C("#b07a45")
    post(body, (0, 0, 0), 0.36, 0.5, r2=0.42, verts=12)
    post(body, (0, 0, 0.5), 0.42, 0.5, r2=0.36, verts=12)
    for z in (0.12, 0.5, 0.88):
        ring(C("#4a4a52", metal=0.5, rough=0.5), (0, 0, z), major=0.38 + (0.04 if z == 0.5 else 0), minor=0.025, seg=12, mseg=4)
    disc(C("#c8935a"), (0, 0, 0.98), r=0.34, depth=0.03, verts=12)


def _moved(fn, matrix):
    before = set(bpy.data.objects)
    fn()
    for o in set(bpy.data.objects) - before:
        o.matrix_world = matrix @ o.matrix_world


def barrel_group():
    # Three barrels: two standing, one lying in front.
    _moved(barrel, Matrix.Translation((0, 0, 0)))
    _moved(barrel, Matrix.Translation((0.85, 0.2, 0)))
    _moved(barrel, Matrix.Translation((0.35, 0.95, 0.42)) @ Matrix.Rotation(math.radians(90), 4, "Y") @ Matrix.Translation((0, 0, -0.5)))


def lamp_post():
    iron = C("#2f3a40", metal=0.4, rough=0.5)
    brass = C(BRASS, rough=0.3, metal=0.7)
    post(iron, (0, 0, 0), 0.2, 0.3, r2=0.14, verts=8)
    post(iron, (0, 0, 0.3), 0.07, 2.7, verts=8)
    ring(brass, (0, 0, 1.0), major=0.09, minor=0.03, seg=8, mseg=4)
    post(brass, (0, 0, 3.0), 0.2, 0.08, verts=6, smooth=False)
    post(C("#ffe39a", emit=2.0), (0, 0, 3.08), 0.16, 0.45, r2=0.2, verts=6, smooth=False)
    for i, a, x, y in ring_of(6, 0.19):
        post(brass, (x, y, 3.08), 0.018, 0.45, verts=3)
    spike(iron, (0, 0, 3.52), 0.28, 0.3, verts=6)
    lump(brass, (0, 0, 3.85), (0.06, 0.06, 0.06), sub=0, jitter=0, smooth=True)


def fishing_net():
    # Drying rack: two posts, a rail, a draped net with floats.
    for x in (-1.3, 1.3):
        post(C(WOOD_D), (x, 0, -0.2), 0.08, 2.2, verts=6)
    post(C(WOOD), (-1.45, 0, 1.95), 0.06, 2.9, rot=(0, 90, 0), verts=6)
    import bmesh as bm_
    import random
    rnd = random.Random(3)
    bm = bm_.new()
    cols, rows = 13, 8
    grid = []
    for r in range(rows):
        t = r / (rows - 1)
        row = []
        for c in range(cols):
            u = c / (cols - 1)
            x = -1.2 + 2.4 * u
            # Hangs like a curtain: the middle sags lower and gathers towards the posts.
            x *= 1 - 0.25 * t
            z = 1.9 - t * (1.2 + 0.45 * math.sin(math.pi * u)) + rnd.uniform(-0.04, 0.04)
            y = 0.06 + 0.12 * math.sin(u * 9 + r) * t
            row.append(bm.verts.new((x, y, z)))
        grid.append(row)
    for r in range(rows - 1):
        for c in range(cols - 1):
            bm.faces.new((grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c]))
    bottom = [v.co.copy() for v in grid[rows - 1]]
    me = bpy.data.meshes.new("net")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("net", me)
    bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(C("#8a7a5a"))
    m = o.modifiers.new("w", "WIREFRAME")
    m.thickness = 0.022
    for c in range(1, cols, 3):
        p = bottom[c]
        lump(C("#e8572e"), (p.x, p.y + 0.02, p.z - 0.04), (0.08, 0.08, 0.08), sub=0, jitter=0, smooth=True)
    lump(C("#8a7a5a"), (0.9, 0.5, 0.0), (0.45, 0.35, 0.18), sub=1, jitter=0.2, seed=2, smooth=True)  # net heap


def rowboat():
    # ~3.4 m rowing boat sitting on the ground (bow towards +Y).
    hull = C("#2f6f73")
    trim = C("#f6f1e4")
    lump(hull, (0, 0, 0.35), (0.75, 1.7, 0.45), sub=2, jitter=0, smooth=True, flat_bottom=-0.75)
    # Hollow the top: an inner wood floor slightly lower than the rim.
    lump(C(WOOD_L), (0, 0, 0.62), (0.63, 1.55, 0.12), sub=1, jitter=0, smooth=True)
    ring(trim, (0, 0, 0.72), major=1.0, minor=0.05, scale=(0.73, 1.68, 1), seg=20, mseg=4)
    for y in (-0.5, 0.45):
        slab(C(WOOD), (0, y, 0.72), (0.66, 0.13, 0.04), bevel=0.3)
    for sx in (-1, 1):
        post(C(WOOD_D), (sx * 0.3, -1.0, 0.8), 0.035, 1.6, rot=(-90, 0, sx * 4), verts=5)
        slab(C(WOOD_D), (sx * 0.3 - sx * 0.08, 0.75, 0.8), (0.09, 0.3, 0.025), bevel=0.3)


def mooring_post():
    iron = C("#3b4448", metal=0.4, rough=0.5)
    post(iron, (0, 0, 0), 0.24, 0.55, r2=0.18, verts=10)
    lump(iron, (0, 0, 0.6), (0.3, 0.3, 0.14), sub=1, jitter=0, smooth=True)
    ring(C("#cfc3a5"), (0, 0, 0.35), major=0.23, minor=0.05, seg=12, mseg=4)


def lobster_pot():
    post(C(WOOD_D), (0, 0, 0), 0.45, 0.06, verts=4, smooth=False, scale=(1.3, 1, 1), rot=(0, 0, 45))
    for i in range(4):
        a = math.radians(i * 45)
        ring(C(WOOD), (0, -0.4 + i * 0.27, 0.06), major=0.4, minor=0.025, rot=(90, 0, 0), scale=(1, 1, 1.0), seg=10, mseg=3)
    lump(C("#6b8f8a"), (0, 0, 0.1), (0.38, 0.5, 0.3), sub=1, jitter=0, smooth=True, flat_bottom=-0.2)
    lump(C("#e8572e"), (0.5, 0.2, 0.1), (0.1, 0.1, 0.1), sub=0, jitter=0, smooth=True)


def water_basin():
    # The stone water basin the harbour habitats use (r 1.6, 0.8 high).
    for i, a, x, y in ring_of(10, 1.4, 0.0):
        slab(C(STONE[i % 3], rough=0.95), (x, y, 0.4), (0.3, 0.5, 0.42), rot=(0, 0, math.degrees(a)), bevel=0.25)
    disc(C("#6fc2e0", rough=0.1), (0, 0, 0.0), r=1.3, depth=0.68, verts=12)
    disc(C(STONE[0]), (0, 0, -0.05), r=1.6, depth=0.12, verts=12)


PROPS = [
    ("house_a", house_a, "harbour", "box 5.4 x 5.4 x 8 (walls only)"),
    ("house_b", house_b, "harbour", "box 5.4 x 5.4 x 8"),
    ("house_c", house_c, "harbour", "box 5.4 x 5.4 x 5.5 (one storey)"),
    ("lighthouse", lighthouse, "harbour/cliffs", "cylinder r2.1 h11"),
    ("jetty_section", jetty_section, "harbour", "walkable box 2.4 x 0.2 x 4.0 at deck (top z 0.2); tile along Z every 4 m"),
    ("crate", crate, "harbour/gather", "box 0.9 x 0.9 x 0.9 (same as _crate)"),
    ("barrel", barrel, "harbour", "cylinder r0.42 h1.0"),
    ("barrel_group", barrel_group, "harbour", "box 1.8 x 1.0 x 1.9"),
    ("lamp_post", lamp_post, "harbour", "cylinder r0.15 h3.9"),
    ("fishing_net", fishing_net, "harbour", "box 2.8 x 2.2 x 0.4"),
    ("rowboat", rowboat, "harbour/reef/marsh", "box 1.5 x 0.8 x 3.4"),
    ("mooring_post", mooring_post, "harbour", "cylinder r0.25 h0.7"),
    ("lobster_pot", lobster_pot, "harbour", "none (or box 0.8 x 0.5 x 1.0)"),
    ("water_basin", water_basin, "harbour", "cylinder r1.6 h0.8"),
]
