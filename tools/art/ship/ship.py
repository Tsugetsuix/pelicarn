"""The Pelicarn itself (concept A look, 2026-12-13): hull, deck, rails, the pelican
front (pelican_a.py: chest, neck, head, beak, pouch), gangway, mast,
gas envelope, wing sails and propellers. One GLB with a looping "cruise"
animation (propellers spin, envelope breathes, sails sway).

Every walkable surface sits on the CSG collision in pelicarn_ship.tscn:
  deck top Godot y 8 (x +-8, z -8..56), rails x +-7.7..8.0 up to y 9.2,
  head room floor y 8 / walls x +-5.5 / ceiling 14.5 (z -20..-8),
  beak ramp (BeakRamp transform, 5 x 0.5 x 21.6, sides +-2.45..2.75).
Nothing is built behind the deck (Godot z > 56.4): that space is kept free for
rooms added at runtime (aft.py builds their art as separate GLBs).

Top-level nodes of the GLB (paths from the Model instance):
  Pelicarn         everything else (animated parts are child pivots)
  RailBackVisual   the back rail + stern flag + lifebuoys; hide it when the aft
                   deck is built (Model/RailBackVisual)
  Colliders        "-convcolonly" boxes -> StaticBody3D around deck clutter
  AnimationPlayer  "cruise" loop (autoplayed from pelicarn_ship.tscn)
Round 2 detail (clutter, bunting, laundry, flags, ladders, net) is in dressing.py
and deckprops.py.
"""
import math

from mathutils import Quaternion, Vector

import kit
import dressing
import pelican_a
from shipkit import (B, M, boolean, cube, cutter_box, cylinder_between, disc, loft, mesh_obj, obox, pivot,
                     ring, solidify, sphere, spheres, superellipsoid, sweep)

DECK = 8.0          # deck top (Blender z)
STERN = -56.35      # hull transom (Blender y)
BOW_TIP = 21.6      # front of the chest under the head


# --- Hull ----------------------------------------------------------------------

def hull_width(y):
    if y <= 8.0:
        w = 8.32
        if y < STERN + 0.45:
            dy = (STERN + 0.45) - y
            w = 8.32 - 0.45 + math.sqrt(max(0.0, 0.45 ** 2 - dy * dy))
        return w
    t = min(1.0, (y - 8.0) / (BOW_TIP - 8.0))
    s = min(1.0, t / 0.35)
    s = s * s * (3 - 2 * s)
    return (8.32 - 1.9 * s) * math.sqrt(max(0.0, 1 - t ** 4)) + 0.04


def hull_keel(y):
    k = 0.5
    if y < -38:
        k += 3.6 * ((-38 - y) / 18.35) ** 2
    if y > 2:
        k += 4.4 * ((y - 2) / (BOW_TIP - 2)) ** 2
    return k


HULL_TOP = 7.96
HULL_K = 3.0
HULL_N = 30  # profile points


def hull_point(y, j):
    """Point j (0..HULL_N) on the U profile at station y; j=0 is the left top."""
    th = math.pi * j / HULL_N
    w = hull_width(y)
    d = HULL_TOP - hull_keel(y)
    c, s = math.cos(th), math.sin(th)
    x = -math.copysign(abs(c) ** (2 / HULL_K), c) * w
    z = HULL_TOP - d * abs(s) ** (2 / HULL_K)
    return Vector((x, y, z))


def hull_h(j):
    """Relative depth (0 top .. 1 keel) of profile point j."""
    return abs(math.sin(math.pi * j / HULL_N)) ** (2 / HULL_K)


def stations():
    ys = [STERN, STERN + 0.1, STERN + 0.25, STERN + 0.45]
    y = STERN + 1.0
    while y < 8:
        ys.append(y)
        y += 1.5
    y = 8.0
    while y < BOW_TIP - 0.3:
        ys.append(y)
        y += 0.8 if y < 17 else 0.45
    ys += [BOW_TIP - 0.15, BOW_TIP]
    return ys


PAINT_H = 0.42  # relative depth of the paint line: feathers above, wood below (concept A)
HULL_MATS = ("feather", "hullwood", "hullwood2", "copper", "feather", "feather2")


def hull_band(h, j):
    """Material index (into HULL_MATS) for relative depth h on profile point j."""
    if h < PAINT_H:
        return 4 if (j // 3) % 2 == 0 else 5
    if h > 0.8:
        return 3
    return 1 if j % 2 == 0 else 2


def build_hull(root):
    mats = [M(n) for n in HULL_MATS]
    ys = stations()
    rings = []
    for y in ys:
        r = [hull_point(y, j) for j in range(HULL_N + 1)]
        rings.append(r)

    def mf(i, j):
        if i < 0 or i >= len(ys):
            return 1  # transom cap
        h = (hull_h(j) + hull_h(j + 1)) / 2
        ymid = (ys[i] + ys[min(i + 1, len(ys) - 1)]) / 2
        if ymid > 9.0:  # the pelican's chest under the head: feathers
            if h < 0.55:
                return 4 if (j // 2) % 2 == 0 else 5
            return 3 if h > 0.86 else 4
        return hull_band(h, j)

    hull = loft("Hull", rings, mats, mf, root, closed=False, cap_start=True, cap_end=False, flip=True)
    # Top cover under the deck so nothing shows through gaps.
    cube("HullTop", M("wooddark"), (-8.3, STERN + 0.05, 7.7), (8.3, 8.6, 7.9), root, bevel=0)

    # Brass rub strip and rivets at the paint line, along each side.
    hj = PAINT_H
    for sx in (-1, 1):
        path, rivets = [], []
        for y in ys:
            if y > 12 or y < STERN + 0.3:
                continue
            w = hull_width(y)
            d = HULL_TOP - hull_keel(y)
            z = HULL_TOP - d * hj
            # x where relative depth is hj: |s|^(2/k)=hj
            s = hj ** (HULL_K / 2)
            c = math.sqrt(1 - s * s)
            x = c ** (2 / HULL_K) * w
            path.append(Vector((sx * (x + 0.04), y, z)))
        cyl = sweep("RubStrip", M("brass"), path, 0.13, root, verts=6)
        y = STERN + 0.8
        while y < 11:
            w = hull_width(y)
            d = HULL_TOP - hull_keel(y)
            for dz in (0.42, -0.42):
                zz = HULL_TOP - d * hj + dz
                hh = (HULL_TOP - zz) / d
                s = max(0.0, min(1.0, hh)) ** (HULL_K / 2)
                c = math.sqrt(max(0.0, 1 - s * s))
                x = c ** (2 / HULL_K) * w
                rivets.append((sx * (x + 0.02), y, zz))
            y += 1.0
        spheres("Rivets", M("brass"), rivets, 0.07, root)

    # Portholes along the sides.
    y = 4.0
    while y > -54:
        for sx in (-1, 1):
            zz = 5.85
            w = hull_width(y)
            d = HULL_TOP - hull_keel(y)
            hh = (HULL_TOP - zz) / d
            s = hh ** (HULL_K / 2)
            c = math.sqrt(1 - s * s)
            x = c ** (2 / HULL_K) * w
            ring("PortRing", M("brass"), (sx * (x + 0.02), y, zz), 0.5, 0.12, "X", root, seg=16, mseg=6)
            disc("PortGlass", M("winglow"), (sx * x, y, zz), 0.46, 0.12, "X", root, verts=14)
        y -= 6.0

    # Transom trim: brass frame and two lanterns' worth of windows.
    for x in (-4.5, 0.0, 4.5):
        cube("SternWin", M("winglow"), (x - 0.8, STERN - 0.08, 5.0), (x + 0.8, STERN + 0.1, 6.6), root, bevel=0.1)
        cube("SternWinFrame", M("brass"), (x - 1.0, STERN - 0.04, 4.8), (x + 1.0, STERN + 0.1, 6.8), root, bevel=0.08)
    cube("SternBand", M("brass"), (-8.0, STERN - 0.06, 7.2), (8.0, STERN + 0.1, 7.5), root, bevel=0.05)
    # Keel fin, copper, along the bottom.
    path = [Vector((0, y, hull_keel(y) - 0.1)) for y in [v for v in ys if -50 < v < 16]]
    sweep("Keel", M("copper"), path, 0.28, root, verts=6)


# --- Deck, bulwarks, rails -------------------------------------------------------

def build_deck(root):
    # Planks run fore-aft, 0.8 m wide, top exactly at the collision deck top (y 8).
    n = 20
    for i in range(n):
        x0 = -8.0 + i * 0.8
        m = M(("wood", "wood3", "wood2")[i % 3])
        cube("Plank", m, (x0 + 0.03, STERN + 0.35, 7.84), (x0 + 0.77, 8.0 + 0.0, DECK), root, bevel=0.03, segs=1)
    # Seam strips between planks (dark), slightly lower.
    cube("DeckUnder", M("wooddark"), (-8.0, STERN + 0.35, 7.7), (8.0, 8.0, 7.9), root, bevel=0)
    # Brass edge trim at the bow end of the deck (where the head starts).
    for sx in (-1, 1):
        lo, hi = (6.0, 8.0) if sx > 0 else (-8.0, -6.0)
        cube("BowTrim", M("brass"), (lo, 7.9, 7.86), (hi, 8.15, 8.02), root, bevel=0.03)
    # Flush brass hatch gratings in the open deck spaces.
    for y in (-22.5, -38.8):
        cube("Hatch", M("brass"), (-1.2, y - 0.9, 7.95), (1.2, y + 0.9, 8.03), root, bevel=0.03)
        for k in range(5):
            xx = -0.9 + k * 0.45
            cube("HatchBar", M("wooddark"), (xx - 0.1, y - 0.7, 8.0), (xx + 0.1, y + 0.7, 8.035), root, bevel=0)

    # Bulwarks + brass rails: collision rails are x +-7.7..8.0, y 8..9.2 (Godot).
    def side_rail(sx):
        xi, xo = 7.7, 8.32
        lo_x, hi_x = (xi, xo) if sx > 0 else (-xo, -xi)
        cube("Bulwark", M("feather2"), (lo_x, STERN + 0.3, 7.9), (hi_x, 8.0, 8.62), root, bevel=0.06)
        cube("BulwarkCap", M("wood"), (lo_x - 0.02, STERN + 0.3, 8.55), (hi_x + 0.02, 8.0, 8.7), root, bevel=0.05)
        tx0, tx1 = (7.68, 8.04) if sx > 0 else (-8.04, -7.68)
        cube("RailTop", M("brass"), (tx0, STERN + 0.25, 9.03), (tx1, 8.0, 9.22), root, bevel=0.07)
        y = 7.7
        posts = []
        while y > STERN + 0.3:
            posts.append(y)
            y -= 1.6
        for y in posts:
            cylinder_between("RailPost", M("brass"), (sx * 7.86, y, 8.65), (sx * 7.86, y, 9.05), 0.07, root, verts=6)
        return posts

    side_rail(-1)
    side_rail(1)
    for sx in (-1, 1):
        dressing.lifebuoy(root, (sx * 8.42, -28.0 if sx < 0 else -30.5, 8.2), "X")
    # Back rail (Godot z 55.7..56.0 -> Blender y -56..-55.7). Its own top-level
    # node "RailBackVisual" so the game can hide it when the aft deck is built.
    rb = pivot("RailBackVisual")
    cube("BulwarkBack", M("feather2"), (-8.32, STERN, 7.9), (8.32, -55.7, 8.62), rb, bevel=0.06)
    cube("BulwarkBackCap", M("wood"), (-8.34, STERN - 0.02, 8.55), (8.34, -55.68, 8.7), rb, bevel=0.05)
    cube("RailBackTop", M("brass"), (-8.04, -56.04, 9.03), (8.04, -55.68, 9.22), rb, bevel=0.07)
    x = -7.2
    while x < 7.3:
        cylinder_between("RailPost", M("brass"), (x, -55.86, 8.65), (x, -55.86, 9.05), 0.07, rb, verts=6)
        x += 1.6
    for x in (-3.6, 3.6):
        dressing.lifebuoy(rb, (x, STERN - 0.2, 8.15), "Y")
    return rb
    # Brass lanterns sitting on the rail tops (above the collision, safe).
    for sx in (-1, 1):
        for y in (6.5, -8.0, -24.0, -40.0, -54.5):
            lantern(root, (sx * 7.86, y, 9.22), 0.6)


def lantern(parent, base, s=1.0):
    bx, by, bz = base
    cylinder_between("LanBase", M("brass"), (bx, by, bz), (bx, by, bz + 0.08 * s), 0.16 * s, parent, verts=8)
    sphere("LanGlass", M("glow"), (bx, by, bz + 0.25 * s), (0.14 * s, 0.14 * s, 0.17 * s), parent, segs=8)
    cylinder_between("LanCap", M("brass"), (bx, by, bz + 0.4 * s), (bx, by, bz + 0.52 * s), 0.17 * s, parent, verts=8, r2=0.04 * s)


# --- Pelican head ------------------------------------------------------------------



def build_head(root):
    """Concept A front: chest around the head room, neck, high head, beak, pouch."""
    pelican_a.build(root)
    build_head_interior(root)


def build_head_interior(root):
    # Floor planks (top at 8.0), y 7.95..20.2
    for i in range(14):
        x0 = -5.5 + i * (11.0 / 14)
        cube("HeadPlank", M(("wood", "wood3")[i % 2]), (x0 + 0.02, 7.92, 7.85), (x0 + 11.0 / 14 - 0.02, 20.2, 8.0), root, bevel=0.02, segs=1)
    for sx in (-1, 1):
        xin = sx * 5.47
        lo, hi = (min(xin, sx * 5.53), max(xin, sx * 5.53))
        # wainscot (teal) + upper boards (honey)
        cube("Wainscot", M("tealdark"), (lo, 7.92, 8.0), (hi, 20.2, 9.3), root, bevel=0)
        cube("WallUpper", M("wood3"), (lo, 7.92, 9.3), (hi, 20.2, 14.5), root, bevel=0)
        cube("DadoRail", M("brass"), (min(sx * 5.4, sx * 5.5), 7.92, 9.25), (max(sx * 5.4, sx * 5.5), 20.2, 9.42), root, bevel=0.03)
        # ribs
        for y in (8.25, 11.5, 14.0, 17.0, 19.9):
            cube("Rib", M("wooddark"), (min(sx * 5.3, sx * 5.5), y - 0.14, 8.0), (max(sx * 5.3, sx * 5.5), y + 0.14, 14.5), root, bevel=0.04)
        # round window at the eye
        ring("WinRing", M("brass"), (sx * 5.45, 16.5, 13.0), 0.75, 0.12, "X", root, seg=20, mseg=6)
        disc("WinGlass", M("glass"), (sx * 5.47, 16.5, 13.0), 0.72, 0.04, "X", root, verts=18)
        # shelves, books, sketches and the rest of the furnishing: rooms.head_room (head_room.glb)
    # Ceiling boards and beams (ceiling at 14.5).
    cube("Ceiling", M("wood"), (-5.53, 7.92, 14.44), (5.53, 20.2, 14.53), root, bevel=0)
    for y in (8.25, 11.5, 14.0, 17.0, 19.9):
        cube("Beam", M("wooddark"), (-5.5, y - 0.14, 14.22), (5.5, y + 0.14, 14.5), root, bevel=0.04)
    cube("Ridge", M("wooddark"), (-0.15, 7.92, 14.25), (0.15, 20.2, 14.5), root, bevel=0.03)
    # Hanging lamp (Godot lamp at y 13.5, z -14 -> Blender (0, 14, 13.5)).
    cylinder_between("LampChain", M("brass"), (0, 14, 13.8), (0, 14, 14.45), 0.03, root, verts=6)
    cylinder_between("LampCap", M("brass"), (0, 14, 13.68), (0, 14, 13.9), 0.32, root, verts=12, r2=0.1)
    sphere("LampGlobe", M("glow"), (0, 14, 13.45), 0.3, root, segs=12)
    cylinder_between("LampBase", M("brass"), (0, 14, 13.1), (0, 14, 13.22), 0.18, root, verts=12)


# --- Gangway (the ramp out of the chest door) ---------------------------------------

def build_ramp(root):
    """A wooden gangway out of the chest door, under the beak and pouch."""
    # BeakRamp: Godot origin (0, 4.51, -29.9), rotated -18 deg about x.
    rp = pivot("RampFrame", tuple(B(0, 4.51, -29.9)), root, rot=(-18.0, 0, 0))
    # local Blender coords: X +-2.5, Y +-10.8 (+Y = bow, low end), Z +-0.25 (top at +0.25)
    y = -10.75
    k = 0
    while y < 10.7:
        y1 = min(10.75, y + 0.5)
        cube("RampBoard", M(("wood", "wood3", "wood2")[k % 3]), (-2.45, y + 0.025, 0.12), (2.45, y1 - 0.025, 0.25), rp, bevel=0.03, segs=1)
        if k % 2 == 0:
            cube("Cleat", M("brass"), (-1.9, y + 0.2, 0.25), (1.9, y + 0.3, 0.29), rp, bevel=0.015, segs=1)
        y = y1
        k += 1
    cube("RampBed", M("wooddark"), (-2.46, -10.8, 0.0), (2.46, 10.8, 0.13), rp, bevel=0)
    # Under-frame: two stringers and cross beams.
    for sx in (-1, 1):
        cube("Stringer", M("hullwood2"), (sx * 1.6 - 0.25, -10.8, -0.55), (sx * 1.6 + 0.25, 10.6, 0.02), rp, bevel=0.06)
    for yy in (-8.0, -3.0, 2.0, 7.0):
        cube("CrossBeam", M("wooddark"), (-2.3, yy - 0.2, -0.45), (2.3, yy + 0.2, 0.0), rp, bevel=0.05)
    # Sides (collision sides x +-2.45..2.75 up to local z 0.9): planked, capped in brass.
    for sx in (-1, 1):
        lo, hi = (2.45, 2.85) if sx > 0 else (-2.85, -2.45)
        cube("RampSide", M("feather2"), (lo, -10.8, -0.2), (hi, 10.9, 0.86), rp, bevel=0.08, segs=2)
        cube("RampSideCap", M("brass"), (lo - 0.02 * sx, -10.8, 0.82), (hi + 0.02 * sx, 10.9, 0.95), rp, bevel=0.04)
        # rope hand rail on brass posts
        posts = [(-10.2 + 2.6 * i) for i in range(8)]
        for py in posts:
            cylinder_between("RailPost", M("brass"), (sx * 2.65, py, 0.9), (sx * 2.65, py, 2.0), 0.06, rp, verts=6)
            sphere("RailKnob", M("brass"), (sx * 2.65, py, 2.02), 0.1, rp, segs=8)
        pts = []
        for i in range(len(posts) - 1):
            for f in (0.0, 0.5):
                yy = posts[i] + 2.6 * f
                pts.append(Vector((sx * 2.65, yy, 1.92 - (0.18 if f else 0.0))))
        pts.append(Vector((sx * 2.65, posts[-1], 1.92)))
        sweep("HandRope", M("rope"), pts, 0.05, rp, verts=5)
        # brass hinge at the chest end
        disc("RampHinge", M("brass"), (sx * 2.95, -10.3, 0.35), 0.65, 0.3, "X", rp)
        disc("RampHingeCap", M("copper"), (sx * 3.12, -10.3, 0.35), 0.32, 0.2, "X", rp)
    # Brass toe plate and two little lamps at the low end.
    cube("ToePlate", M("brass"), (-2.5, 10.5, -0.1), (2.5, 10.85, 0.27), rp, bevel=0.05)
    for sx in (-1, 1):
        lantern(rp, (sx * 2.65, 10.4, 0.95), 0.55)


# --- Mast, envelope, rigging --------------------------------------------------------

ENV_C = Vector((0, -10.0, 30.0))
ENV_NOSE = 15.3
ENV_TAIL = -35.3
ENV_RX, ENV_RZ = 10.8, 6.6


def env_f(u):
    """Envelope radius factor along u (0 nose .. 1 tail)."""
    if u < 0.33:
        q = (0.33 - u) / 0.33
        return math.sqrt(max(0.0, 1 - q * q))
    q = (u - 0.33) / 0.67
    return max(0.0, 1 - 0.93 * q ** 2.1)


def env_point(u, a, grow=0.0):
    y = ENV_NOSE - u * (ENV_NOSE - ENV_TAIL)
    f = env_f(u)
    return Vector((math.cos(a) * (ENV_RX * f + grow), y, ENV_C.z + math.sin(a) * (ENV_RZ * f + grow)))


def build_envelope(root):
    ep = pivot("Envelope", tuple(ENV_C), root)
    K = 48
    us = [0.0, 0.004, 0.015, 0.035, 0.06, 0.09, 0.13, 0.18, 0.24, 0.31]
    u = 0.38
    while u < 0.985:
        us.append(u)
        u += 0.06
    us += [0.985, 1.0]
    rings = []
    for u in us:
        rings.append([env_point(u, 2 * math.pi * k / K) - ENV_C for k in range(K)])
    rings[0] = [Vector((0, rings[0][0].y, 0))] * K  # pinch the nose point
    mats = [M("envcanvas2"), M("envcanvas")]
    env = loft("EnvelopeSkin", rings, mats, lambda i, j: ((j // 2) % 2) if i < len(us) else 1, ep, closed=True, cap_end=True)
    # remove doubles at the nose
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(env.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.001)
    bm.to_mesh(env.data)
    bm.free()
    # Leather straps around it (concept A), plus a brass load line along each side.
    for u in (0.14, 0.3, 0.46, 0.62, 0.78):
        f = env_f(u)
        y = ENV_NOSE - u * (ENV_NOSE - ENV_TAIL)
        ring("EnvStrap", M("leather"), (0, y - ENV_C.y, 0), 1.0, 0.2, "Y", ep, seg=36, mseg=6,
             scale=(ENV_RX * f + 0.05, ENV_RZ * f + 0.05, 1))
    for sx in (-1, 1):
        a = math.radians(-24) if sx > 0 else math.radians(180 + 24)
        path = [env_point(u, a, 0.06) - ENV_C for u in [0.06 + 0.05 * k for k in range(17)]]
        sweep("LoadLine", M("brass"), path, 0.14, ep, verts=6)
    # Brass nose cap.
    sphere("NoseCap", M("brass"), (0, ENV_NOSE - ENV_C.y - 0.35, 0), (1.5, 0.6, 1.2), ep, segs=16)
    cylinder_between("NoseSpike", M("brass"), (0, ENV_NOSE - ENV_C.y + 0.1, 0), (0, ENV_NOSE - ENV_C.y + 1.4, 0), 0.25, ep, verts=8, r2=0.03)
    # Patches (cosy repairs).
    for (u, a, w, h, m) in ((0.3, 1.2, 1.4, 1.1, "cream"), (0.55, 2.2, 1.2, 1.5, "teal"), (0.5, 0.35, 1.0, 1.0, "canvas"),
                            (0.62, 2.95, 1.1, 0.9, "teal")):
        p = env_point(u, a, 0.05) - ENV_C
        n = Vector((math.cos(a) / ENV_RX, 0, math.sin(a) / ENV_RZ)).normalized()
        o = obox("Patch", M(m), p, (w, 0.06, h), parent=ep, bevel=0.03)
        o.rotation_mode = "QUATERNION"
        o.rotation_quaternion = Vector((0, 1, 0)).rotation_difference(n)
        o.rotation_mode = "XYZ"
        rot = o.rotation_euler.copy()
        o.rotation_euler = rot
    # Tail feathers (concept A): a big feather above and below, three splayed each side,
    # cream with dark tips.
    for ang, count, L, W in ((90, 1, 9.0, 1.5), (270, 1, 6.5, 1.2), (0, 3, 7.5, 0.75), (180, 3, 7.5, 0.75)):
        a = math.radians(ang)
        vertical = ang in (90, 270)
        for k in range(count):
            spread = (k - (count - 1) / 2) * 0.32
            base = env_point(0.8, a, -0.5) - ENV_C
            out = Vector((math.cos(a), 0, math.sin(a)))
            if vertical:
                d = (Vector((0, -1, 0)) + out * 0.2).normalized()
                scale = (0.16, L / 2, W)
            else:
                d = (Vector((0, -1, 0)) + out * (0.16 + spread * 0.6)
                     + Vector((0, 0, spread * 0.45))).normalized()
                scale = (W, L / 2, 0.14)
                base = base + Vector((0, 0, spread * 1.4))
            c = base + d * (L / 2)
            o = sphere("TailFeather", M("feather" if k % 2 == 0 else "feather2"), tuple(c), scale, ep, segs=16, rings=8)
            o.rotation_mode = "QUATERNION"
            o.rotation_quaternion = Vector((0, 1, 0)).rotation_difference(d)
            tip_scale = (scale[0] * 1.1, L * 0.2, scale[2] * 0.62) if vertical else (scale[0] * 0.62, L * 0.2, scale[2] * 1.1)
            t = sphere("TailTip", M("featherdark"), tuple(base + d * (L * 0.79)), tip_scale, ep, segs=14, rings=7)
            t.rotation_mode = "QUATERNION"
            t.rotation_quaternion = o.rotation_quaternion.copy()
            cylinder_between("Quill", M("brass"), base + d * 0.2, base + d * (L * 0.7), 0.07, ep, verts=5)
    # Tail propeller.
    tail = Vector((0, ENV_TAIL - ENV_C.y, 0))
    cylinder_between("TailShaft", M("brass"), tail + Vector((0, 0.5, 0)), tail + Vector((0, -0.9, 0)), 0.3, ep, verts=10)
    tp = pivot("PropTail", tuple(tail + Vector((0, -0.95, 0))), ep)
    propeller(tp, 2.2)
    # Two little side propellers on brackets.
    side = []
    for sx in (-1, 1):
        y = 0.0 - ENV_C.y
        base = Vector((sx * (ENV_RX - 0.3), y, -1.0))
        tipp = Vector((sx * (ENV_RX + 1.6), y, -1.6))
        cylinder_between("PodArm", M("brass"), base, tipp, 0.14, ep, verts=8)
        cylinder_between("Pod", M("copper"), tipp + Vector((0, 1.2, 0)), tipp + Vector((0, -1.0, 0)), 0.55, ep, verts=12)
        sphere("PodNose", M("brass"), tipp + Vector((0, 1.2, 0)), (0.55, 0.5, 0.55), ep, segs=12)
        pp = pivot("PropSide" + ("L" if sx < 0 else "R"), tuple(tipp + Vector((0, -1.05, 0))), ep)
        propeller(pp, 1.3)
        side.append(pp)
    return ep, tp, side


def propeller(p, radius, blades=3):
    sphere("Hub", M("brass"), (0, -0.1, 0), (radius * 0.14, radius * 0.2, radius * 0.14), p, segs=10)
    for b in range(blades):
        a = 2 * math.pi * b / blades
        c = Vector((math.cos(a), 0, math.sin(a)))
        o = sphere("Blade", M("wood"), tuple(c * radius * 0.55), (radius * 0.5, 0.06 * radius, radius * 0.16), p, segs=10)
        o.rotation_mode = "QUATERNION"
        o.rotation_quaternion = Quaternion((0, 1, 0), -a) @ Quaternion((1, 0, 0), math.radians(25))
        sphere("BladeTip", M("brass"), tuple(c * radius * 0.98), (radius * 0.06, 0.07 * radius, radius * 0.1), p, segs=8)


def build_mast_and_rigging(root):
    mx, my = 0.0, -4.0
    cylinder_between("Mast", M("wood"), (mx, my, 7.9), (mx, my, 24.4), 0.4, root, verts=12, r2=0.33)
    for z in (8.3, 12.0, 16.0, 20.0, 24.0):
        disc("MastBand", M("brass"), (mx, my, z), 0.45, 0.2, "Z", root, verts=12)
    cylinder_between("MastCollar", M("brass"), (mx, my, 23.6), (mx, my, 24.6), 0.55, root, verts=12, r2=0.9)
    # yard (spar) across the mast with a furled sail
    cylinder_between("Yard", M("wooddark"), (-5.0, my + 0.4, 17.8), (5.0, my + 0.4, 17.8), 0.16, root, verts=8)
    cylinder_between("FurledSail", M("canvas"), (-4.6, my + 0.4, 17.5), (4.6, my + 0.4, 17.5), 0.32, root, verts=10)
    for x in (-3.0, -1.0, 1.0, 3.0):
        ring("Furl", M("rope"), (x, my + 0.4, 17.5), 0.34, 0.05, "X", root, seg=12, mseg=4)

    # Ropes from the bulwark tops up to the envelope's belly.
    ropes = []
    for y in (5.0, -8.0, -21.0, -32.0):
        u = (ENV_NOSE - y) / (ENV_NOSE - ENV_TAIL)
        for sx in (-1, 1):
            top = env_point(u, math.radians(-90 + sx * 50), -0.15)
            ropes.append(((sx * 8.0, y, 9.22), tuple(top)))
            top2 = env_point(u, math.radians(-90 + sx * 25), -0.15)
            ropes.append(((sx * 7.9, y + 1.2, 9.22), tuple(top2)))
    for a, b in ropes:
        cylinder_between("Rope", M("rope"), a, b, 0.045, root, verts=5)
    # Brass fittings where the ropes meet the rail.
    spheres("RopeEyes", M("brass"), [r[0] for r in ropes], 0.12, root)
    # A long brass keel girder under the envelope.
    path = []
    for u in [0.12 + i * 0.05 for i in range(14)]:
        path.append(env_point(u, math.radians(-90), -0.05))
    sweep("EnvKeel", M("brass"), path, 0.18, root, verts=6)
    # Stay from head crest to the envelope nose.


# --- Wing sails ------------------------------------------------------------------

def build_wings(root):
    wings = []
    for sx, nm in ((-1, "WingL"), (1, "WingR")):
        # Root against the hull side, Godot SailL/R centre (+-13, 12, 16), tilt 23 deg.
        wp = pivot(nm, (sx * 8.35, -16.0, 10.0), root, rot=(0, -sx * 23.0, 0))
        # local: X outward = sx, Y along ship, Z up
        root_pt = Vector((0, 2.5, 0))
        tips = [(10.2, 6.0), (10.6, 2.8), (10.2, -0.4), (9.2, -3.4), (7.6, -6.0), (5.4, -7.8), (2.2, -8.6), (0.3, -8.0)]
        pts = [Vector((sx * x, y, 0)) for x, y in tips]
        # canvas panels between neighbouring ribs, scalloped edge
        # concept A: cream canvas inside, dark feather tips outside
        for i in range(len(pts) - 1):
            a, b = pts[i], pts[i + 1]
            if sx > 0:
                a, b = b, a
            mid = (a + b) / 2
            scal = root_pt + (mid - root_pt) * 0.88
            f = 0.76
            ra, rb = root_pt.lerp(a, f), root_pt.lerp(b, f)
            rs = root_pt.lerp(scal, f)
            verts = [root_pt, a, scal, b, ra, rs, rb]
            faces = [(0, 4, 5, 6), (4, 1, 2, 3, 6, 5)]
            inner = M("envcanvas") if i % 2 == 0 else M("feather2")
            o = mesh_obj("Panel", verts, faces, [inner, M("featherdark")], [0, 1], wp, smooth=False)
            solidify(o, 0.07)
        for i, p in enumerate(pts):
            cylinder_between("Rib", M("brass"), root_pt, p, 0.1 if i else 0.16, wp, verts=6, r2=0.06)
            sphere("RibTip", M("brass"), tuple(p), 0.16, wp, segs=8)
        # leading edge spar
        cylinder_between("Spar", M("brass"), root_pt + Vector((0, 1.0, 0)), pts[0], 0.15, wp, verts=8)
        # root hinge plate + pipe to the hull
        sphere("WingHub", M("brass"), tuple(root_pt), 0.55, wp, segs=12)
        wings.append(wp)
        # fixed bracket on the hull (outside the pivot)
        cylinder_between("WingBracket", M("copper"), (sx * 8.0, -13.5, 9.2), (sx * 8.35, -13.5, 9.95), 0.22, root, verts=8)
    return wings


# --- Engine pods on the hull --------------------------------------------------------

def build_engines(root):
    props = []
    for sx in (-1, 1):
        c = Vector((sx * 10.3, -46.0, 4.8))
        cylinder_between("Engine", M("copper"), c + Vector((0, 1.9, 0)), c + Vector((0, -1.6, 0)), 0.8, root, verts=14)
        sphere("EngineNose", M("brass"), c + Vector((0, 1.9, 0)), (0.8, 0.9, 0.8), root, segs=14)
        ring("EngineBand", M("brass"), c + Vector((0, 0.6, 0)), 0.82, 0.1, "Y", root, seg=16, mseg=6)
        ring("EngineBand", M("brass"), c + Vector((0, -0.8, 0)), 0.82, 0.1, "Y", root, seg=16, mseg=6)
        cylinder_between("Exhaust", M("iron"), c + Vector((sx * 0.3, 0.4, 0.6)), c + Vector((sx * 0.5, 0.0, 1.7)), 0.2, root, verts=8)
        for dy in (1.0, -1.0):
            cylinder_between("Strut", M("brass"), c + Vector((-sx * 0.6, dy, 0.2)), Vector((sx * 8.0, -46.0 + dy, 6.2)), 0.16, root, verts=8)
        pp = pivot("PropEngine" + ("L" if sx < 0 else "R"), tuple(c + Vector((0, -1.75, 0))), root)
        propeller(pp, 1.85)
        props.append(pp)
        # steam pipe running up the hull to the deck edge
        pipe = [c + Vector((-sx * 0.5, -1.2, 0.5)), Vector((sx * 8.25, -47.6, 5.6)), Vector((sx * 8.45, -47.6, 7.2)),
                Vector((sx * 8.45, -40.0, 7.2))]
        sweep("SteamPipe", M("copper"), pipe, 0.12, root, verts=6)
    return props


# --- Round 2 dressing ------------------------------------------------------------

def rope_point(y, sx, f, inner=False):
    """Point at fraction f along the rigging rope from the rail at y (see
    build_mast_and_rigging)."""
    u = (ENV_NOSE - y) / (ENV_NOSE - ENV_TAIL)
    if inner:
        a = Vector((sx * 7.9, y + 1.2, 9.22))
        b = env_point(u, math.radians(-90 + sx * 25), -0.15)
    else:
        a = Vector((sx * 8.0, y, 9.22))
        b = env_point(u, math.radians(-90 + sx * 50), -0.15)
    return a.lerp(b, f)


def build_dressing(root, env, rail_back):
    tracks = []
    dressing.deck_clutter(root)
    dressing.envelope_net(env)
    tracks += dressing.envelope_pennant(env)
    # bunting from the mast: to the head, and out to the rigging fore and aft
    mast_top = Vector((0, -4.0, 19.6))
    tracks += dressing.bunting(root, mast_top + Vector((0, 0.38, 0)), (0, 7.6, 16.35), 10, sag=0.7, name="BuntF")
    for sx in (-1, 1):
        nm = "L" if sx < 0 else "R"
        tracks += dressing.bunting(root, mast_top + Vector((sx * 0.36, -0.2, -0.4)), rope_point(-32.0, sx, 0.42), 16,
                                   sag=1.0, name="BuntA" + nm)
        tracks += dressing.bunting(root, mast_top + Vector((sx * 0.36, 0.2, -0.9)), rope_point(5.0, sx, 0.5, True), 9,
                                   sag=0.6, name="BuntB" + nm)
    # laundry line from the mast to a pole on the left rail, high over the hammock
    pole = Vector((-7.86, 3.0, 9.22))
    cylinder_between("LinePole", M("wooddark"), pole, pole + Vector((0, 0, 3.5)), 0.07, root, verts=6)
    sphere("LinePoleKnob", M("brass"), pole + Vector((0, 0, 3.55)), 0.1, root, segs=8)
    tracks += dressing.laundry_line(root, (-0.38, -3.7, 13.4), pole + Vector((0, 0, 3.4)))
    # rope ladders: up the mast to the crow's nest, and over the sides
    dressing.slanted_ladder(root, (0, -2.75, 8.0), (0, -3.5, 21.2), width=0.62)
    dressing.hanging_ladder(root, (-8.6, -23.0, 9.05), 4.6)
    dressing.hanging_ladder(root, (8.6, -35.0, 9.05), 4.6)
    # flag at the stern (hidden with the back rail when the aft deck is built)
    tracks += dressing.flag_pole(rail_back, (0, STERN - 0.3, 7.4), 7.0, dict(name="SternFlag", bands=("teal", "cream", "teal")))
    return tracks


# --- Build ---------------------------------------------------------------------------

def build():
    kit.LOOP = 192  # 8 s loop
    import bpy
    bpy.context.scene.frame_end = kit.LOOP
    root = pivot("Pelicarn")
    build_hull(root)
    rail_back = build_deck(root)
    build_head(root)
    build_ramp(root)
    pelican_a.build_doors(root)
    build_mast_and_rigging(root)
    env, tail_prop, side_props = build_envelope(root)
    wings = build_wings(root)
    engine_props = build_engines(root)
    extra = build_dressing(root, env, rail_back)

    a = kit.Anim("cruise_loop")
    a.STEP = 2
    turns = 8
    for p in engine_props + [tail_prop] + side_props:
        a.rot(p, lambda t, s=1: (0, t / (2 * math.pi) * 360 * turns * s, 0))
    a.scl(env, lambda t: (1 + 0.012 * math.sin(t), 1 + 0.006 * math.sin(t), 1 + 0.02 * math.sin(t)))
    for i, w in enumerate(wings):
        sx = -1 if i == 0 else 1
        a.rot(w, lambda t, sx=sx: (1.5 * math.sin(2 * t + 0.6), -sx * 3.5 * math.sin(2 * t), 0))
    for p, kind, fn in extra:
        a.rot(p, fn)
    kit.animate([a])
