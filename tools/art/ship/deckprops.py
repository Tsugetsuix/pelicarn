"""Small deck clutter shared by the main ship and the aft deck: barrels, crates,
rope coils, buckets, potted plants, a garden box, hay bales, lifebuoys and
lantern posts. All positions are Blender coordinates of the base centre.

collider(lo, hi) adds an invisible box named "...-convcolonly": Godot turns it
into a StaticBody3D with a convex shape on import, so the chunky clutter can't
be walked through. Use it only for things that stand on the deck away from
walkways.
"""
import math

from mathutils import Vector

from shipkit import M, pivot, cube, cylinder_between, disc, loft, mesh_obj, obox, ring, sphere, spheres, sweep

_COL = [0]


def G(gx, gz, gy=8.0):
    """Godot ship (x, z) on the deck -> Blender point."""
    return Vector((gx, -gz, gy))


def collider(lo, hi):
    """Invisible collision box (Blender coords). Top level, unique name."""
    import bpy
    _COL[0] += 1
    holder = bpy.data.objects.get("Colliders")
    if holder is None:
        holder = pivot("Colliders")
    o = cube("Col%03d-convcolonly" % _COL[0], M("iron"), lo, hi, holder, bevel=0)
    return o


def collider_around(c, half_x, half_y, h):
    c = Vector(c)
    return collider((c.x - half_x, c.y - half_y, c.z), (c.x + half_x, c.y + half_y, c.z + h))


def barrel(parent, base, r=0.42, h=1.0, wood="wood2", lid=True):
    b = Vector(base)
    rings = []
    K = 12
    for i in range(7):
        t = i / 6
        z = b.z + h * t
        rr = r * (0.86 + 0.14 * math.sin(math.pi * t))
        rings.append([Vector((b.x + rr * math.cos(2 * math.pi * k / K), b.y + rr * math.sin(2 * math.pi * k / K), z)) for k in range(K)])
    loft("Barrel", rings, [M(wood), M("wood3")], lambda i, j: 1 if j % 3 == 0 else 0, parent, closed=True,
         cap_start=True, cap_end=True)
    for t in (0.14, 0.86):
        ring("Hoop", M("iron"), (b.x, b.y, b.z + h * t), r * (0.86 + 0.14 * math.sin(math.pi * t)) + 0.01, 0.035, "Z",
             parent, seg=14, mseg=4)
    ring("HoopMid", M("brass"), (b.x, b.y, b.z + h * 0.5), r + 0.012, 0.03, "Z", parent, seg=14, mseg=4)
    if lid:
        disc("Lid", M("wooddark"), (b.x, b.y, b.z + h - 0.02), r * 0.84, 0.04, "Z", parent, verts=12)


def crate(parent, base, size=(0.9, 0.9, 0.8), rot=0.0, wood="wood"):
    b = Vector(base)
    hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
    o = obox("Crate", M(wood), (b.x, b.y, b.z + hz), (hx, hy, hz), (0, 0, rot), parent, bevel=0.05)
    # dark slats across the faces (thin boxes slightly proud of the faces)
    a = math.radians(rot)
    ca, sa = math.cos(a), math.sin(a)

    def P(x, y, z):
        return (b.x + x * ca - y * sa, b.y + x * sa + y * ca, b.z + z)

    for sz in (0.18, size[2] - 0.18):
        for sy in (-1, 1):
            obox("Slat", M("wooddark"), P(0, sy * (hy + 0.012), sz), (hx - 0.02, 0.02, 0.06), (0, 0, rot), parent, bevel=0)
        for sx in (-1, 1):
            obox("Slat", M("wooddark"), P(sx * (hx + 0.012), 0, sz), (0.02, hy - 0.02, 0.06), (0, 0, rot), parent, bevel=0)
    obox("Diag", M("wooddark"), P(0, -(hy + 0.014), hz), (0.02, 0.02, math.hypot(hx, hz) * 0.85),
         (0, math.degrees(math.atan2(size[0], size[2])), rot), parent, bevel=0.0)
    return o


def rope_coil(parent, base, r=0.42, turns=3):
    b = Vector(base)
    for k in range(turns):
        ring("Coil", M("rope"), (b.x, b.y, b.z + 0.06 + k * 0.085), r - k * 0.07, 0.055, "Z", parent, seg=16, mseg=5)
    # loose end trailing over the deck
    sweep("RopeEnd", M("rope"), [b + Vector((r * 0.7, 0, 0.3)), b + Vector((r + 0.15, -0.1, 0.15)),
                                 b + Vector((r + 0.4, -0.35, 0.05)), b + Vector((r + 0.6, -0.6, 0.05))], 0.05, parent, verts=5)


def bucket(parent, base, r=0.24, h=0.36, mat="teal", water=True):
    b = Vector(base)
    cylinder_between("Bucket", M(mat), b, b + Vector((0, 0, h)), r * 0.82, parent, verts=10, r2=r)
    ring("BucketRim", M("iron"), (b.x, b.y, b.z + h), r, 0.025, "Z", parent, seg=12, mseg=4)
    if water:
        disc("BucketWater", M("sea"), (b.x, b.y, b.z + h - 0.06), r * 0.9, 0.02, "Z", parent, verts=10)
    sweep("Handle", M("iron"), [b + Vector((-r, 0, h)), b + Vector((-r * 0.6, 0, h + 0.22)), b + Vector((r * 0.6, 0, h + 0.22)),
                                b + Vector((r, 0, h))], 0.015, parent, verts=4)


def plant(parent, top, kind=0, scale=1.0):
    """Leafy tuft or flowers on top of soil at 'top'."""
    t = Vector(top)
    s = scale
    if kind == 0:  # round leafy bush
        for (dx, dy, dz, rr, m) in ((0, 0, 0.18, 0.26, "leaf"), (0.15, 0.08, 0.12, 0.18, "leafdark"), (-0.14, -0.06, 0.13, 0.19, "leaf"),
                                     (0.02, -0.14, 0.3, 0.16, "leafdark")):
            sphere("Leaf", M(m), t + Vector((dx, dy, dz)) * s, rr * s, parent, segs=8, rings=6)
    elif kind == 1:  # flowers
        sphere("Leaf", M("leafdark"), t + Vector((0, 0, 0.1)) * s, (0.24 * s, 0.24 * s, 0.14 * s), parent, segs=8, rings=5)
        pts = [t + Vector((0.12 * math.cos(a), 0.12 * math.sin(a), 0.22)) * s for a in (0.3, 2.3, 4.2)] + [t + Vector((0, 0, 0.3)) * s]
        spheres("Flowers", M("flowerpink"), [tuple(p) for p in pts], 0.07 * s, parent, segs=6, rings=4)
        spheres("FlowerHearts", M("floweryellow"), [tuple(p + Vector((0, 0, 0.05 * s))) for p in pts], 0.03 * s, parent, segs=5, rings=3)
    else:  # tall fern
        for a in range(5):
            ang = 2 * math.pi * a / 5
            d = Vector((math.cos(ang), math.sin(ang), 0))
            cylinder_between("Frond", M("leaf" if a % 2 else "leafdark"), t, t + (d * 0.3 + Vector((0, 0, 0.55))) * s,
                             0.07 * s, parent, verts=5, r2=0.01)


def potted_plant(parent, base, r=0.28, h=0.42, kind=0):
    b = Vector(base)
    cylinder_between("Pot", M("terracotta"), b, b + Vector((0, 0, h)), r * 0.75, parent, verts=10, r2=r)
    ring("PotRim", M("terracotta"), (b.x, b.y, b.z + h), r + 0.02, 0.045, "Z", parent, seg=12, mseg=4)
    disc("Soil", M("soil"), (b.x, b.y, b.z + h - 0.04), r * 0.92, 0.03, "Z", parent, verts=10)
    plant(parent, b + Vector((0, 0, h - 0.05)), kind, scale=r / 0.28)


def garden_box(parent, base, length=3.0, width=0.9, along_y=True):
    """Raised planter with veg rows, base centre at base, long along Blender Y."""
    b = Vector(base)
    hl, hw, h = length / 2, width / 2, 0.55
    lo = (b.x - hw, b.y - hl, b.z) if along_y else (b.x - hl, b.y - hw, b.z)
    hi = (b.x + hw, b.y + hl, b.z + h) if along_y else (b.x + hl, b.y + hw, b.z + h)
    cube("Planter", M("wood2"), lo, hi, parent, bevel=0.05)
    for k in range(4):
        z = b.z + 0.08 + k * 0.13
        cube("PlanterBoard", M("wood3" if k % 2 else "wood"), (lo[0] - 0.015, lo[1] - 0.015, z), (hi[0] + 0.015, hi[1] + 0.015, z + 0.1), parent, bevel=0.015, segs=1)
    cube("Soil", M("soil"), (lo[0] + 0.06, lo[1] + 0.06, b.z + h - 0.06), (hi[0] - 0.06, hi[1] - 0.06, b.z + h + 0.02), parent, bevel=0)
    n = int(length / 0.45)
    for i in range(n):
        f = -hl + 0.3 + i * (length - 0.6) / max(1, n - 1)
        p = b + (Vector((0, f, h)) if along_y else Vector((f, 0, h)))
        if i % 3 == 0:
            plant(parent, p, 0, 0.7)
            spheres("Tomatoes", M("tomato"), [tuple(p + Vector((0.12, 0.05, 0.22))), tuple(p + Vector((-0.1, -0.08, 0.16)))], 0.06, parent, segs=6, rings=4)
        elif i % 3 == 1:
            plant(parent, p, 1, 0.7)
        else:
            plant(parent, p, 2, 0.6)
    # little brass watering can
    wc = Vector((hi[0] + 0.25, b.y + (hl - 0.3 if along_y else 0), b.z)) if along_y else Vector((b.x + hl - 0.3, hi[1] + 0.25, b.z))
    cylinder_between("Can", M("brass"), wc, wc + Vector((0, 0, 0.28)), 0.13, parent, verts=10)
    cylinder_between("Spout", M("brass"), wc + Vector((0, 0.08, 0.12)), wc + Vector((0, 0.32, 0.3)), 0.025, parent, verts=5)


def hay_bale(parent, base, rot=0.0):
    b = Vector(base)
    obox("Hay", M("hay"), (b.x, b.y, b.z + 0.3), (0.55, 0.35, 0.3), (0, 0, rot), parent, bevel=0.08)
    a = math.radians(rot)
    for t in (-0.25, 0.25):
        c = (b.x + t * math.cos(a), b.y + t * math.sin(a), b.z + 0.3)
        obox("HayBand", M("rope"), c, (0.03, 0.37, 0.32), (0, 0, rot), parent, bevel=0.0)


def lifebuoy(parent, center, axis="Y"):
    c = Vector(center)
    seg = 20
    verts, faces = [], []
    R, rr = 0.42, 0.11
    obj = ring("Buoy", M("whitewall"), c, R, rr, axis, parent, seg=20, mseg=6)
    # red quarters: four short sleeves
    for k in range(4):
        a = 2 * math.pi * k / 4 + 0.4
        if axis == "Y":
            p = c + Vector((R * math.cos(a), 0, R * math.sin(a)))
        else:
            p = c + Vector((0, R * math.cos(a), R * math.sin(a)))
        sphere("BuoyBand", M("crossred"), p, (0.14, 0.14, 0.14), parent, segs=6, rings=4)
    return obj


def lantern(parent, base, s=1.0, glow="lampglow"):
    bx, by, bz = base
    cylinder_between("LanBase", M("brass"), (bx, by, bz), (bx, by, bz + 0.08 * s), 0.16 * s, parent, verts=8)
    sphere("LanGlass", M(glow), (bx, by, bz + 0.25 * s), (0.14 * s, 0.14 * s, 0.17 * s), parent, segs=8)
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        cylinder_between("LanBar", M("brass"), (bx + 0.15 * s * math.cos(a), by + 0.15 * s * math.sin(a), bz + 0.08 * s),
                         (bx + 0.15 * s * math.cos(a), by + 0.15 * s * math.sin(a), bz + 0.42 * s), 0.018 * s, parent, verts=4)
    cylinder_between("LanCap", M("brass"), (bx, by, bz + 0.4 * s), (bx, by, bz + 0.52 * s), 0.18 * s, parent, verts=8, r2=0.04 * s)


def lantern_post(parent, base, h=2.4):
    b = Vector(base)
    cylinder_between("LPost", M("wooddark"), b, b + Vector((0, 0, h)), 0.08, parent, verts=8)
    disc("LPostFoot", M("brass"), b + Vector((0, 0, 0.04)), 0.18, 0.08, "Z", parent, verts=10)
    arm_end = b + Vector((0, 0, h)) + Vector((0.45, 0, 0))
    sweep("LArm", M("brass"), [b + Vector((0, 0, h - 0.15)), b + Vector((0.1, 0, h + 0.05)), arm_end + Vector((0, 0, 0.02))], 0.03, parent, verts=5)
    lantern(parent, tuple(arm_end + Vector((0, 0, -0.62))), 1.0)


def sack(parent, base, rot=0.0, mat="canvas"):
    b = Vector(base)
    sphere("Sack", M(mat), (b.x, b.y, b.z + 0.28), (0.3, 0.25, 0.3), parent, segs=10, rings=6)
    sphere("SackTop", M(mat), (b.x, b.y, b.z + 0.58), (0.11, 0.1, 0.1), parent, segs=8, rings=4)
    ring("SackTie", M("rope"), (b.x, b.y, b.z + 0.52), 0.1, 0.025, "Z", parent, seg=8, mseg=4)


def mop(parent, base, lean=(0.25, 0.0)):
    b = Vector(base)
    top = b + Vector((lean[0], lean[1], 1.5))
    cylinder_between("MopStick", M("wood3"), b + Vector((0, 0, 0.2)), top, 0.03, parent, verts=5)
    sphere("MopHead", M("cream"), b + Vector((0, 0, 0.12)), (0.2, 0.2, 0.14), parent, segs=8, rings=5)
