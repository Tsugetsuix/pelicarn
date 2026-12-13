"""Aft deck rooms (milestone 5), each its own GLB. pelicarn_ship.gd
_build_extra_rooms() builds the CSG (collision) and instances these as visual
children when the files exist.

  aft_deck.glb  origin = ship origin. Wraps the AftDeck CSG: Floor top Godot y 8,
                x +-8, z 56..86; side rails x +-7.7..8.0 up to y 9.2; back rail
                z 85.7..86.0. Joins the main hull's stern at z 56.35.
  sick_bay.glb  origin = SickBay cabin base (ship (-4, 8, 78)).
  map_room.glb  origin = MapRoom cabin base (ship (4, 8, 78)).
Cabins: 7 x 4 x 7 box, base at origin, open towards the bow (Blender +Y),
back wall Blender y -3.5..-2.9, inner walls x +-3.2, ceiling 3.7.
Crew stand at Blender (+-1, -2, 0); the CSG table is at Blender (+-1.5, -1.5),
0.9 high; the sign (Label3D) is at Blender (0, 3.6, 3.4).
"""
import math

from mathutils import Vector

import kit
import ship
from deckprops import (G, barrel, bucket, collider, crate, garden_box, hay_bale, lantern, lantern_post, lifebuoy,
                       potted_plant, rope_coil, sack)
from dressing import chain_flag, flag_pole
from shipkit import (M, cube, cylinder_between, disc, loft, mesh_obj, obox, pivot, ring, solidify, sphere, spheres,
                     superellipsoid, sweep)

STERN = ship.STERN            # main hull transom (Blender y -56.35)
AEND = -86.35                 # aft hull transom
DECK = 8.0


# --- Aft hull -------------------------------------------------------------------

def aft_width(y):
    w = 8.32
    if y < AEND + 0.45:
        dy = (AEND + 0.45) - y
        w = 8.32 - 0.45 + math.sqrt(max(0.0, 0.45 ** 2 - dy * dy))
    return w


def aft_keel(y):
    d = STERN - y
    return 4.1 + 1.25 * (1 - math.exp(-d / 3.2))


def aft_point(y, j):
    th = math.pi * j / ship.HULL_N
    w = aft_width(y)
    d = ship.HULL_TOP - aft_keel(y)
    c, s = math.cos(th), math.sin(th)
    x = -math.copysign(abs(c) ** (2 / ship.HULL_K), c) * w
    z = ship.HULL_TOP - d * abs(s) ** (2 / ship.HULL_K)
    return Vector((x, y, z))


def side_x(y, z):
    """Hull side x (positive) at station y and height z."""
    w = aft_width(y)
    d = ship.HULL_TOP - aft_keel(y)
    hh = max(0.0, min(1.0, (ship.HULL_TOP - z) / d))
    s = hh ** (ship.HULL_K / 2)
    c = math.sqrt(max(0.0, 1 - s * s))
    return c ** (2 / ship.HULL_K) * w


def build_aft_hull(root):
    ys = [STERN + 0.001]
    y = STERN - 1.0
    while y > AEND + 1.0:
        ys.append(y)
        y -= 1.5
    ys += [AEND + 0.45, AEND + 0.25, AEND + 0.1, AEND]
    rings = [[aft_point(y, j) for j in range(ship.HULL_N + 1)] for y in ys]
    mats = [M("teal"), M("wood"), M("wood2"), M("copper")]

    def mf(i, j):
        if i < 0 or i >= len(ys):
            return 1
        h = (ship.hull_h(j) + ship.hull_h(j + 1)) / 2
        if h < 0.14:
            return 0
        if h > 0.72:
            return 3
        return 1 if j % 2 == 0 else 2

    # rings run from the main stern backwards; flip so normals face out
    loft("AftHull", rings, mats, mf, root, closed=False, cap_start=False, cap_end=True, flip=False)
    cube("AftHullTop", M("wooddark"), (-8.3, AEND + 0.05, 7.7), (8.3, STERN + 0.4, 7.9), root, bevel=0)
    # brass rub strip + rivets continuing the main hull's
    hj = 0.14
    for sx in (-1, 1):
        path, rivets = [], []
        for y in [STERN + 0.45] + ys[1:]:
            if y < AEND + 0.3:
                continue
            d = ship.HULL_TOP - aft_keel(y)
            z = ship.HULL_TOP - d * hj
            path.append(Vector((sx * (side_x(y, z) + 0.04), y, z)))
        sweep("RubStrip", M("brass"), path, 0.13, root, verts=6)
        y = STERN - 0.2
        while y > AEND + 0.6:
            d = ship.HULL_TOP - aft_keel(y)
            for dz in (0.32, -0.32):
                zz = ship.HULL_TOP - d * hj + dz
                rivets.append((sx * (side_x(y, zz) + 0.02), y, zz))
            y -= 1.0
        spheres("Rivets", M("brass"), rivets, 0.07, root)
        # warm portholes
        y = STERN - 3.0
        while y > AEND + 2:
            zz = 6.15
            x = side_x(y, zz)
            ring("PortRing", M("brass"), (sx * (x + 0.02), y, zz), 0.42, 0.1, "X", root, seg=14, mseg=5)
            disc("PortGlass", M("winglow"), (sx * x, y, zz), 0.38, 0.1, "X", root, verts=12)
            y -= 6.0
    # copper keel continuing aft and up to the rudder
    path = [Vector((0, y, aft_keel(y) - 0.08)) for y in ys if y > AEND + 1.5]
    sweep("Keel", M("copper"), path, 0.26, root, verts=6)


def build_stern(root):
    """Transom dressing: stern gallery windows, a pelican tail fan, a rudder,
    lanterns and the flag."""
    t = AEND
    k = aft_keel(t)
    # gallery: a shallow bay with four lit windows under a little roof
    cube("Gallery", M("tealdark"), (-5.4, t - 0.55, 6.0), (5.4, t + 0.05, 7.55), root, bevel=0.1)
    cube("GalleryRoof", M("brass"), (-5.6, t - 0.7, 7.5), (5.6, t + 0.05, 7.68), root, bevel=0.05)
    cube("GallerySill", M("wood"), (-5.55, t - 0.66, 5.88), (5.55, t + 0.05, 6.04), root, bevel=0.04)
    for x in (-3.9, -1.3, 1.3, 3.9):
        cube("GalleryWin", M("winglow"), (x - 0.85, t - 0.6, 6.2), (x + 0.85, t - 0.5, 7.35), root, bevel=0.06)
        cube("GalleryMullion", M("brass"), (x - 0.04, t - 0.64, 6.2), (x + 0.04, t - 0.55, 7.35), root, bevel=0.0)
        cube("GalleryTransom", M("brass"), (x - 0.85, t - 0.64, 6.74), (x + 0.85, t - 0.55, 6.8), root, bevel=0.0)
    for x in (-5.2, -2.6, 0.0, 2.6, 5.2):
        cube("GalleryPost", M("brass"), (x - 0.12, t - 0.7, 6.0), (x + 0.12, t - 0.45, 7.55), root, bevel=0.04)
    # brass band along the top of the transom
    cube("SternBand", M("brass"), (-8.0, t - 0.08, 7.68), (8.0, t + 0.06, 7.92), root, bevel=0.05)
    # pelican tail fan below the gallery
    for i in range(7):
        a = math.radians(-66 + i * 22)
        d = Vector((math.sin(a), -math.cos(a), 0.12)).normalized()
        L = 2.6 - 0.2 * abs(i - 3)
        base = Vector((math.sin(a) * 1.0, t + 0.2, 5.75))
        c = base + d * (L / 2)
        o = sphere("TailFeather", M("feather" if i % 2 == 0 else "feather2"), tuple(c), (0.45, L / 2, 0.13), root, segs=12, rings=6)
        o.rotation_mode = "QUATERNION"
        o.rotation_quaternion = Vector((0, 1, 0)).rotation_difference(d)
        tip = base + d * (L * 0.9)
        o2 = sphere("TailTip", M("teal"), tuple(tip), (0.32, 0.3, 0.1), root, segs=10, rings=5)
        o2.rotation_mode = "QUATERNION"
        o2.rotation_quaternion = Vector((0, 1, 0)).rotation_difference(d)
    sphere("TailRoot", M("feather2"), (0, t - 0.1, 5.75), (1.7, 0.7, 0.4), root, segs=14, rings=8)
    # rudder fin under the stern
    pts = [Vector((0, t + 3.2, k + 0.1)), Vector((0, t - 0.3, k - 2.8)), Vector((0, t - 1.6, k - 2.4)), Vector((0, t - 0.6, k + 0.2))]
    fin = mesh_obj("Rudder", pts, [(0, 1, 2, 3)], [M("teal")], None, root, smooth=False)
    solidify(fin, 0.18)
    sweep("RudderEdge", M("brass"), [pts[0], pts[1], pts[2], pts[3]], 0.09, root, verts=6)
    spheres("RudderBolts", M("copper"), [tuple(pts[0].lerp(pts[2], f) + Vector((sx * 0.1, 0, 0))) for f in (0.3, 0.55, 0.8) for sx in (-1, 1)], 0.08, root)


def build_aft_deck(root):
    n = 20
    for i in range(n):
        x0 = -8.0 + i * 0.8
        m = M(("wood", "wood3", "wood2")[i % 3])
        cube("Plank", m, (x0 + 0.03, AEND + 0.35, 7.84), (x0 + 0.77, STERN + 0.35, DECK), root, bevel=0.03, segs=1)
    cube("DeckUnder", M("wooddark"), (-8.0, AEND + 0.35, 7.7), (8.0, STERN + 0.35, 7.9), root, bevel=0)
    # plank butt joints every 6 m (thin dark lines, staggered)
    for i in range(n):
        x0 = -8.0 + i * 0.8
        y = STERN - 3.0 - (i % 3) * 2.0
        while y > AEND + 1:
            cube("PlankJoint", M("wooddark"), (x0 + 0.05, y - 0.03, DECK - 0.01), (x0 + 0.75, y + 0.03, DECK + 0.004), root, bevel=0)
            y -= 6.0
    # side bulwarks + brass rails (collision rails x +-7.7..8.0, y 8..9.2)
    for sx in (-1, 1):
        xi, xo = 7.7, 8.32
        lo_x, hi_x = (xi, xo) if sx > 0 else (-xo, -xi)
        cube("Bulwark", M("teal"), (lo_x, AEND + 0.3, 7.9), (hi_x, STERN + 0.3, 8.62), root, bevel=0.06)
        cube("BulwarkCap", M("wood"), (lo_x - 0.02, AEND + 0.3, 8.55), (hi_x + 0.02, STERN + 0.3, 8.7), root, bevel=0.05)
        tx0, tx1 = (7.68, 8.04) if sx > 0 else (-8.04, -7.68)
        cube("RailTop", M("brass"), (tx0, AEND + 0.25, 9.03), (tx1, STERN + 0.25, 9.22), root, bevel=0.07)
        y = STERN - 0.7
        while y > AEND + 0.3:
            cylinder_between("RailPost", M("brass"), (sx * 7.86, y, 8.65), (sx * 7.86, y, 9.05), 0.07, root, verts=6)
            y -= 1.6
        for y in (-62.0, -70.5, -79.0):
            lantern(root, (sx * 7.86, y, 9.22), 0.6, glow="glow")
        lifebuoy(root, (sx * 8.42, -66.0 if sx < 0 else -75.0, 8.2), "X")
    # back rail (z 85.7..86.0 -> Blender y -86.0..-85.7)
    cube("BulwarkBack", M("teal"), (-8.32, AEND, 7.9), (8.32, -85.7, 8.62), root, bevel=0.06)
    cube("BulwarkBackCap", M("wood"), (-8.34, AEND - 0.02, 8.55), (8.34, -85.68, 8.7), root, bevel=0.05)
    cube("RailBackTop", M("brass"), (-8.04, -86.04, 9.03), (8.04, -85.68, 9.22), root, bevel=0.07)
    x = -7.2
    while x < 7.3:
        cylinder_between("RailPost", M("brass"), (x, -85.86, 8.65), (x, -85.86, 9.05), 0.07, root, verts=6)
        x += 1.6
    # big corner lanterns on brass posts
    for sx in (-1, 1):
        b = Vector((sx * 7.86, -85.86, 9.22))
        cylinder_between("CornerPost", M("brass"), b, b + Vector((0, 0, 1.3)), 0.09, root, verts=8)
        disc("CornerPostCap", M("brass"), b + Vector((0, 0, 1.3)), 0.2, 0.06, "Z", root, verts=10)
        lantern(root, tuple(b + Vector((0, 0, 1.33))), 1.25)


def aft_clutter(root):
    # Godot (x, z) on the aft deck; enclosure C: x +-5, z 58..68; cabins z 74.5..81.5.
    # At the join, in front of the enclosure: barrels left, crates right.
    barrel(root, G(-7.0, 57.0))
    barrel(root, G(-6.1, 57.2), r=0.36, h=0.85, wood="wood")
    collider((-7.45, -57.6, 8.0), (-5.7, -56.5, 9.0))
    crate(root, G(6.9, 57.1), (0.9, 0.9, 0.8), rot=6)
    sack(root, G(6.0, 57.0), mat="hay")
    collider((6.4, -57.6, 8.0), (7.4, -56.6, 8.8))
    # hay for the patients between the enclosure and the cabins
    hay_bale(root, G(-6.85, 70.4), rot=90)
    hay_bale(root, G(-6.85, 71.65), rot=90)
    hay_bale(root, G(-6.85, 71.0, 8.6), rot=95)
    collider((-7.25, -72.25, 8.0), (-6.45, -69.8, 9.2))
    barrel(root, G(6.95, 70.6), r=0.45, h=1.1)
    bucket(root, G(6.85, 71.7))
    collider((6.5, -71.1, 8.0), (7.4, -70.1, 9.1))
    # behind the cabins: Ada's herb garden and Juno's telescope
    garden_box(root, G(-4.6, 84.3), length=4.2, width=0.8, along_y=False)
    collider((-6.7, -84.7, 8.0), (-2.5, -83.9, 8.6))
    potted_plant(root, G(-7.1, 84.9), 0.3, 0.45, kind=1)
    telescope(root, G(5.6, 84.4), yaw=-160)
    crate(root, G(2.3, 84.9), (0.8, 0.8, 0.7), rot=-8, wood="wood3")
    rope_coil(root, G(7.0, 83.0), r=0.36)
    collider((1.9, -85.3, 8.0), (2.7, -84.5, 8.7))
    # flag at the back of the stern
    return flag_pole(root, (0, AEND - 0.25, 7.6), 7.4, dict(name="AftFlag", height=1.6, seg=0.62, bands=("teal", "cream", "teal")))


def telescope(parent, base, yaw=0.0):
    b = Vector(base)
    top = b + Vector((0, 0, 1.25))
    for k in range(3):
        a = math.radians(yaw + 90 + k * 120)
        cylinder_between("TripodLeg", M("wooddark"), top, b + Vector((0.45 * math.cos(a), 0.45 * math.sin(a), 0)), 0.035, parent, verts=5)
    sphere("TripodHead", M("brass"), top, 0.08, parent, segs=8, rings=5)
    a = math.radians(yaw)
    d = Vector((math.cos(a), math.sin(a), 0.45)).normalized()
    cylinder_between("Scope", M("brass"), top - d * 0.5, top + d * 0.45, 0.07, parent, verts=10, r2=0.1)
    cylinder_between("ScopeEnd", M("brass"), top + d * 0.45, top + d * 0.75, 0.12, parent, verts=10)
    for f in (-0.2, 0.2):
        ring("ScopeBand", M("copper"), tuple(top + d * f), 0.09, 0.02, "Z", parent, seg=10, mseg=4)


def aft_deck():
    kit.LOOP = 192
    import bpy
    bpy.context.scene.frame_end = kit.LOOP
    root = pivot("AftDeck")
    build_aft_hull(root)
    build_stern(root)
    build_aft_deck(root)
    tracks = aft_clutter(root)
    a = kit.Anim("flag_loop")
    a.STEP = 2
    for p, kind, fn in tracks:
        a.rot(p, fn)
    kit.animate([a])


# --- Cabins ---------------------------------------------------------------------

def cabin_shell(r, wall, wall2, trim, roof_a, roof_b, board, frame):
    """Shell around the CSG cabin (Outer 7x4x7, Inner open to the bow)."""
    for sx in (-1, 1):
        lo, hi = (3.2, 3.52) if sx > 0 else (-3.52, -3.2)
        cube("Wall", wall, (lo, -3.52, 0), (hi, 3.5, 3.72), r, bevel=0.03)
    cube("Back", wall, (-3.52, -3.52, 0), (3.52, -2.9, 3.72), r, bevel=0.03)
    # wainscot inside and out
    for sx in (-1, 1):
        lo, hi = (3.17, 3.21) if sx > 0 else (-3.21, -3.17)
        cube("Wainscot", wall2, (lo, -2.9, 0.0), (hi, 3.3, 1.1), r, bevel=0.0)
        lo, hi = (3.51, 3.56) if sx > 0 else (-3.56, -3.51)
        cube("WainscotOut", wall2, (lo, -3.5, 0.0), (hi, 3.3, 1.1), r, bevel=0.0)
        cube("DadoOut", trim, (lo - 0.01 * sx, -3.5, 1.06), (hi + 0.01 * sx, 3.3, 1.16), r, bevel=0.01)
    cube("WainscotBack", wall2, (-3.2, -2.91, 0.0), (3.2, -2.87, 1.1), r, bevel=0.0)
    cube("WainscotBackOut", wall2, (-3.5, -3.56, 0.0), (3.5, -3.51, 1.1), r, bevel=0.0)
    for sx in (-1, 1):
        lo, hi = (3.18, 3.6) if sx > 0 else (-3.6, -3.18)
        cube("FrontPost", frame, (lo, 3.3, 0), (hi, 3.6, 4.0), r, bevel=0.05)
        cube("BackPost", frame, (lo, -3.6, 0), (hi, -3.3, 4.0), r, bevel=0.05)
    cube("Lintel", trim, (-3.6, 3.3, 3.7), (3.6, 3.62, 4.05), r, bevel=0.05)
    cube("SignBoard", board, (-2.1, 3.42, 3.0), (2.1, 3.5, 3.72), r, bevel=0.05)
    spheres("SignNails", M("brass"), [(x, 3.52, z) for x in (-1.95, 1.95) for z in (3.12, 3.6)], 0.04, r)
    cube("Floor", M("wood3"), (-3.2, -2.9, 0.0), (3.2, 3.5, 0.02), r, bevel=0)
    cube("Ceiling", M("wooddark"), (-3.2, -2.9, 3.66), (3.2, 3.5, 3.72), r, bevel=0)
    for y in (-2.0, 0.0, 2.0):
        cube("Beam", M("wood2"), (-3.2, y - 0.1, 3.5), (3.2, y + 0.1, 3.7), r, bevel=0.02)
    # barrel roof
    N = 12
    rings = []
    for y in (-3.85, 3.85):
        rings.append([Vector((math.cos(math.pi * k / N) * 3.95, y, 3.95 + math.sin(math.pi * k / N) * 1.25)) for k in range(N + 1)])
    o = loft("Roof", rings, [roof_a, roof_b], lambda i, j: (j // 2) % 2, r, closed=False)
    solidify(o, 0.16)
    for y in (-3.6, 3.6):
        pts = [Vector((math.cos(math.pi * k / N) * 3.6, y, 3.95 + math.sin(math.pi * k / N) * 1.05)) for k in range(N + 1)]
        solidify(mesh_obj("Gable", pts, [tuple(range(N + 1))], [wall], None, r, smooth=False), 0.12)
    cube("Eave", trim, (-3.75, -3.75, 3.72), (3.75, 3.75, 4.0), r, bevel=0.06)
    # round side windows, lit
    for sx in (-1, 1):
        ring("Win", M("brass"), (sx * 3.58, 0.0, 2.2), 0.55, 0.1, "X", r, seg=18, mseg=6)
        disc("WinGlass", M("winglow"), (sx * 3.53, 0.0, 2.2), 0.52, 0.08, "X", r, verts=16)
        # flower box under the window
        cube("WinBox", M("wood2"), (sx * 3.56 - 0.0 if sx > 0 else -3.86, -0.7, 1.3), (3.86 if sx > 0 else -3.56, 0.7, 1.55), r, bevel=0.03)
        for y in (-0.5, -0.15, 0.2, 0.5):
            sphere("WinBoxLeaf", M("leaf"), (sx * 3.72, y, 1.6), 0.16, r, segs=8, rings=5)
        spheres("WinBoxFlowers", M("flowerpink" if sx < 0 else "floweryellow"), [(sx * 3.75, y, 1.72) for y in (-0.35, 0.05, 0.4)], 0.07, r, segs=6, rings=4)
    # hanging lamp
    cylinder_between("LampChain", M("brass"), (0, 0.4, 3.1), (0, 0.4, 3.66), 0.02, r, verts=5)
    cylinder_between("LampCap", M("brass"), (0, 0.4, 3.0), (0, 0.4, 3.15), 0.22, r, verts=10, r2=0.07)
    sphere("LampGlobe", M("lampglow"), (0, 0.4, 2.85), 0.18, r, segs=10, rings=6)


def red_cross(parent, center, size, axis="Y", depth=0.06):
    c = Vector(center)
    w = size / 3
    if axis == "Y":
        obox("Cross", M("crossred"), tuple(c), (size / 2, depth, w / 2), parent=parent, bevel=0.015, segs=1)
        obox("Cross", M("crossred"), tuple(c), (w / 2, depth, size / 2), parent=parent, bevel=0.015, segs=1)
    elif axis == "X":
        obox("Cross", M("crossred"), tuple(c), (depth, size / 2, w / 2), parent=parent, bevel=0.015, segs=1)
        obox("Cross", M("crossred"), tuple(c), (depth, w / 2, size / 2), parent=parent, bevel=0.015, segs=1)
    else:
        obox("Cross", M("crossred"), tuple(c), (size / 2, w / 2, depth), parent=parent, bevel=0.015, segs=1)
        obox("Cross", M("crossred"), tuple(c), (w / 2, size / 2, depth), parent=parent, bevel=0.015, segs=1)


def sick_bay():
    r = pivot("SickBay")
    cabin_shell(r, M("whitewall"), M("mint"), M("mintdark"), M("whitewall"), M("mint"), M("whitewall"), M("mintdark"))
    # red crosses: on the gable above the sign, on both roof sides, on the back
    disc("CrossBadge", M("whitewall"), (0, 3.72, 4.55), 0.62, 0.1, "Y", r, verts=20)
    ring("CrossBadgeRim", M("brass"), (0, 3.76, 4.55), 0.62, 0.05, "Y", r, seg=20, mseg=5)
    red_cross(r, (0, 3.79, 4.55), 0.85, "Y", 0.03)
    for sx in (-1, 1):
        a = math.radians(55 if sx > 0 else 125)
        p = Vector((math.cos(a) * 4.13, 0, 3.95 + math.sin(a) * 1.4))
        o = obox("RoofPlate", M("whitewall"), tuple(p), (0.62, 0.62, 0.03), (0, sx * -35, 0), r, bevel=0.02)
        c1 = obox("Cross", M("crossred"), tuple(p + Vector((math.cos(a), 0, math.sin(a))) * 0.04), (0.42, 0.14, 0.03), (0, sx * -35, 0), r, bevel=0.01)
        c2 = obox("Cross", M("crossred"), tuple(p + Vector((math.cos(a), 0, math.sin(a))) * 0.04), (0.14, 0.42, 0.03), (0, sx * -35, 0), r, bevel=0.01)
    red_cross(r, (0, -3.58, 2.4), 1.0, "Y", 0.03)
    # treatment table over the CSG box (Blender x 0.9..2.1, y -2.5..-0.5, z 0..0.9)
    for x in (1.0, 2.0):
        for y in (-2.4, -0.6):
            cylinder_between("TableLeg", M("brass"), (x, y, 0), (x, y, 0.72), 0.04, r, verts=6)
    cube("TableTop", M("whitewall"), (0.9, -2.5, 0.68), (2.1, -0.5, 0.78), r, bevel=0.03)
    cube("TablePad", M("mint"), (0.95, -2.45, 0.78), (2.05, -0.55, 0.9), r, bevel=0.05)
    sphere("TablePillow", M("whitewall"), (1.5, -0.8, 0.95), (0.32, 0.18, 0.08), r, segs=10, rings=5)
    cube("TableShelf", M("whitewall"), (0.95, -2.45, 0.2), (2.05, -0.55, 0.25), r, bevel=0.01)
    for k, y in enumerate((-2.2, -1.9, -1.6)):
        disc("Bandage", M("whitewall"), (1.2 + 0.05 * k, y, 0.33), 0.08, 0.12, "X", r, verts=10)
    # cot along the left wall (clear of Ada at x -1, y -2)
    for x in (-3.1, -2.3):
        for y in (-0.6, 2.0):
            cylinder_between("CotLeg", M("wooddark"), (x, y, 0), (x, y, 0.42), 0.04, r, verts=6)
    cube("CotFrame", M("wood"), (-3.15, -0.7, 0.38), (-2.25, 2.1, 0.46), r, bevel=0.03)
    cube("CotMattress", M("whitewall"), (-3.1, -0.65, 0.46), (-2.3, 2.05, 0.6), r, bevel=0.05)
    cube("CotBlanket", M("mint"), (-3.12, -0.1, 0.56), (-2.28, 2.07, 0.64), r, bevel=0.05)
    cube("CotStripe", M("mintdark"), (-3.13, 0.5, 0.6), (-2.27, 0.62, 0.66), r, bevel=0.02)
    sphere("CotPillow", M("whitewall"), (-2.7, -0.4, 0.66), (0.32, 0.18, 0.09), r, segs=10, rings=5)
    collider_local = (Vector((-3.15, -0.7, 0)), Vector((-2.25, 2.1, 0.62)))
    # medicine shelves on the back wall (high, above Ada's head; left half)
    for z in (1.75, 2.45):
        cube("MedShelf", M("whitewall"), (-3.15, -2.88, z), (0.3, -2.55, z + 0.06), r, bevel=0.02)
        for sx in (-2.9, 0.1):
            cube("MedBracket", M("brass"), (sx - 0.03, -2.87, z - 0.18), (sx + 0.03, -2.6, z), r, bevel=0.0)
    bottles = [(-2.95, 1.81, "crossred"), (-2.7, 1.81, "mint"), (-2.45, 1.81, "sky"), (-2.15, 1.81, "floweryellow"),
               (-1.2, 1.81, "lilac"), (-0.9, 1.81, "crossred"), (-0.55, 1.81, "sky"), (-0.15, 1.81, "mint"),
               (-2.9, 2.51, "sky"), (-2.6, 2.51, "lilac"), (-1.5, 2.51, "floweryellow"), (-1.2, 2.51, "crossred"),
               (-0.4, 2.51, "mint"), (-0.1, 2.51, "sky")]
    for k, (x, z, col) in enumerate(bottles):
        h = 0.22 + 0.08 * (k % 3)
        cylinder_between("Bottle", M(col), (x, -2.72, z), (x, -2.72, z + h), 0.07, r, verts=8)
        cylinder_between("BottleNeck", M(col), (x, -2.72, z + h), (x, -2.72, z + h + 0.06), 0.035, r, verts=6)
        disc("Cork", M("wood"), (x, -2.72, z + h + 0.08), 0.04, 0.04, "Z", r, verts=6)
    for k, x in enumerate((-1.9, -1.7, -1.5)):
        disc("BandageRoll", M("whitewall"), (x, -2.72, 1.92), 0.09, 0.15, "X", r, verts=10)
    # first-aid box on the top shelf
    cube("AidBox", M("whitewall"), (-2.3, -2.86, 2.51), (-1.75, -2.56, 2.85), r, bevel=0.03)
    red_cross(r, (-2.02, -2.55, 2.68), 0.22, "Y", 0.012)
    # a wash basin stand by the right front, and a chart of animal outlines
    cylinder_between("BasinStand", M("brass"), (2.7, 1.8, 0), (2.7, 1.8, 0.85), 0.05, r, verts=6)
    disc("BasinFoot", M("brass"), (2.7, 1.8, 0.03), 0.22, 0.05, "Z", r, verts=10)
    cylinder_between("Basin", M("whitewall"), (2.7, 1.8, 0.82), (2.7, 1.8, 1.0), 0.18, r, verts=12, r2=0.3)
    disc("BasinWater", M("sky"), (2.7, 1.8, 0.97), 0.26, 0.02, "Z", r, verts=12)
    cube("Poster", M("paper"), (3.14, -1.8, 1.6), (3.18, -0.2, 2.7), r, bevel=0.0)
    sphere("PosterPuffin", M("lash"), (3.13, -1.3, 2.2), (0.02, 0.22, 0.3), r, segs=8, rings=5)
    sphere("PosterBeak", M("beakdark"), (3.13, -1.05, 2.25), (0.02, 0.12, 0.08), r, segs=6, rings=4)
    sphere("PosterHedgehog", M("wood2"), (3.13, -0.65, 1.95), (0.02, 0.32, 0.2), r, segs=8, rings=5)
    # outside: a lantern by the door and a bench with a blanket
    lantern(r, (-3.35, 3.75, 2.9), 0.7, glow="lampglow")
    cylinder_between("LanBracket", M("brass"), (-3.35, 3.55, 3.32), (-3.35, 3.75, 3.32), 0.03, r, verts=5)
    from deckprops import collider as col
    col(tuple(collider_local[0]), tuple(collider_local[1]))
    col((2.45, 1.55, 0.0), (2.95, 2.05, 1.0))
    import rooms
    rooms.sick_bay(r)


def globe(parent, base):
    b = Vector(base)
    disc("GlobeFoot", M("wooddark"), b + Vector((0, 0, 0.04)), 0.3, 0.08, "Z", parent, verts=12)
    cylinder_between("GlobeStem", M("wooddark"), b, b + Vector((0, 0, 0.75)), 0.06, parent, verts=8)
    c = b + Vector((0, 0, 1.15))
    sphere("Globe", M("sea"), tuple(c), 0.38, parent, segs=16, rings=10)
    for (dx, dy, dz, s) in ((0.2, 0.25, 0.12, 0.17), (-0.28, 0.1, -0.05, 0.16), (0.05, -0.3, 0.2, 0.13), (-0.1, -0.15, -0.28, 0.12)):
        p = c + Vector((dx, dy, dz)).normalized() * 0.33
        sphere("GlobeLand", M("land"), tuple(p), (s, s, s * 0.7), parent, segs=8, rings=5)
    o = ring("GlobeMeridian", M("brass"), tuple(c), 0.44, 0.03, "X", parent, seg=24, mseg=5)
    o.rotation_euler = (o.rotation_euler[0], o.rotation_euler[1] + math.radians(20), o.rotation_euler[2])
    cylinder_between("GlobeArm", M("brass"), b + Vector((0, 0, 0.72)), c + Vector((0, 0, -0.44)), 0.03, parent, verts=5)


def map_room():
    r = pivot("MapRoom")
    cabin_shell(r, M("navy"), M("navydark"), M("gold"), M("navy"), M("gold"), M("wood"), M("wooddark"))
    # compass-rose emblem on the gable
    disc("RoseBack", M("navydark"), (0, 3.72, 4.55), 0.62, 0.1, "Y", r, verts=20)
    ring("RoseRim", M("gold"), (0, 3.76, 4.55), 0.62, 0.05, "Y", r, seg=20, mseg=5)
    for k in range(8):
        a = math.pi / 2 * (k // 2) + (math.pi / 4 if k % 2 else 0)
        L = 0.55 if k % 2 == 0 else 0.32
        tip = Vector((math.cos(a) * L, 3.8, 4.55 + math.sin(a) * L))
        side = Vector((-math.sin(a), 0, math.cos(a))) * 0.09
        base = Vector((0, 3.8, 4.55))
        o = mesh_obj("RosePoint", [base + side, tip, base - side], [(0, 1, 2)], [M("gold" if k % 2 == 0 else "whitewall")], None, r, smooth=False)
        solidify(o, 0.04)
    # weather vane on the roof
    cylinder_between("VanePole", M("gold"), (0, 2.6, 5.15), (0, 2.6, 6.2), 0.04, r, verts=6)
    obox("VaneArrow", M("gold"), (0, 2.6, 6.0), (0.04, 0.45, 0.05), parent=r, bevel=0.01)
    obox("VaneTail", M("gold"), (0, 2.2, 6.0), (0.03, 0.12, 0.16), parent=r, bevel=0.01)
    for k in range(4):
        a = math.pi / 2 * k
        cylinder_between("VaneNESW", M("gold"), (0, 2.6, 5.7), (0.28 * math.cos(a), 2.6 + 0.28 * math.sin(a), 5.7), 0.02, r, verts=4)
    # chart table over the CSG box (Blender x -2.3..-0.7, y -2.1..-0.9, 0.9 high)
    for x in (-2.2, -0.8):
        for y in (-2.0, -1.0):
            cylinder_between("TableLeg", M("wooddark"), (x, y, 0), (x, y, 0.8), 0.05, r, verts=6)
    cube("TableTop", M("wood"), (-2.3, -2.1, 0.78), (-0.7, -0.9, 0.9), r, bevel=0.03)
    obox("TableMap", M("paper"), (-1.5, -1.5, 0.905), (0.62, 0.45, 0.01), (0, 0, 6), r, bevel=0.0)
    for (dx, dy, s) in ((-0.2, 0.1, 0.14), (0.2, -0.1, 0.1), (0.3, 0.2, 0.07), (-0.35, -0.2, 0.08)):
        sphere("MapIsland", M("land"), (-1.5 + dx, -1.5 + dy, 0.915), (s, s * 0.8, 0.008), r, segs=8, rings=4)
    sweep("MapRoute", M("crossred"), [(-1.7, -1.4, 0.922), (-1.45, -1.55, 0.922), (-1.25, -1.65, 0.922), (-1.18, -1.3, 0.922)], 0.012, r, verts=4)
    cylinder_between("Divider", M("brass"), (-1.2, -1.75, 0.92), (-1.05, -1.95, 1.08), 0.012, r, verts=4)
    cylinder_between("Divider", M("brass"), (-0.95, -1.8, 0.92), (-1.05, -1.95, 1.08), 0.012, r, verts=4)
    cylinder_between("Candle", M("cream"), (-2.1, -1.95, 0.9), (-2.1, -1.95, 1.08), 0.04, r, verts=6)
    sphere("Flame", M("lampglow"), (-2.1, -1.95, 1.13), (0.025, 0.025, 0.05), r, segs=6, rings=4)
    disc("CandleDish", M("brass"), (-2.1, -1.95, 0.91), 0.08, 0.02, "Z", r, verts=8)
    # charts pinned on the walls
    charts = [("X", 3.17, (-2.2, -0.4), (1.45, 2.65)), ("X", 3.17, (0.0, 1.6), (1.6, 2.9)),
              ("X", -3.17, (0.2, 1.8), (1.5, 2.8)), ("Y", -2.86, (0.6, 2.4), (1.45, 2.75))]
    for axis, c, (a0, a1), (z0, z1) in charts:
        if axis == "X":
            cube("Chart", M("paper"), (min(c, c - math.copysign(0.03, c)), a0, z0), (max(c, c - math.copysign(0.03, c)), a1, z1), r, bevel=0)
            mid = ((a0 + a1) / 2, (z0 + z1) / 2)
            xx = c - math.copysign(0.035, c)
            for (dy, dz, s, m) in ((-0.3, 0.1, 0.25, "land"), (0.25, -0.2, 0.18, "land"), (0.0, 0.0, 0.45, "sea")):
                sphere("ChartInk", M(m), (xx, mid[0] + dy, mid[1] + dz), (0.01, s, s * 0.7), r, segs=8, rings=4)
            spheres("Pins", M("crossred"), [(xx, a0 + 0.08, z1 - 0.08), (xx, a1 - 0.08, z1 - 0.08)], 0.03, r, segs=5, rings=3)
        else:
            cube("Chart", M("paper"), (a0, c, z0), (a1, c + 0.03, z1), r, bevel=0)
            mid = ((a0 + a1) / 2, (z0 + z1) / 2)
            for (dx, dz, s, m) in ((-0.3, 0.1, 0.22, "land"), (0.35, -0.15, 0.2, "land"), (0.0, 0.0, 0.5, "sea")):
                sphere("ChartInk", M(m), (mid[0] + dx, c + 0.035, mid[1] + dz), (s, 0.01, s * 0.7), r, segs=8, rings=4)
            spheres("Pins", M("crossred"), [(a0 + 0.08, c + 0.04, z1 - 0.08), (a1 - 0.08, c + 0.04, z1 - 0.08)], 0.03, r, segs=5, rings=3)
    # map rolls in a barrel by the back wall right, globe front right
    barrel(r, (2.65, -2.4, 0), r=0.32, h=0.7, wood="wood2", lid=False)
    for k, (dx, dy, col) in enumerate(((0.0, 0.0, "paper"), (0.12, 0.1, "cream"), (-0.12, 0.08, "paper"), (0.05, -0.13, "canvas"))):
        cylinder_between("MapRoll", M(col), (2.65 + dx, -2.4 + dy, 0.3), (2.65 + dx * 1.6, -2.4 + dy * 1.6, 1.15 - 0.05 * k), 0.06, r, verts=8)
        ring("MapRollTie", M("crossred"), (2.65 + dx * 1.3, -2.4 + dy * 1.3, 0.85 - 0.05 * k), 0.065, 0.012, "Z", r, seg=8, mseg=3)
    globe(r, (2.45, 1.7, 0))
    # telescope on a stand by the front left, looking out
    telescope(r, (-2.6, 2.55, 0), yaw=70)
    # a bookshelf high on the left wall with a ship in a bottle
    cube("Shelf", M("wooddark"), (-3.18, -1.6, 2.3), (-2.85, 0.4, 2.36), r, bevel=0.02)
    for k, y in enumerate([-1.5 + 0.17 * i for i in range(6)]):
        cube("Book", M(("book", "navydark", "crossred", "teal", "wood2", "gold")[k]), (-3.15, y, 2.36), (-2.9, y + 0.13, 2.36 + 0.3 + 0.06 * (k % 3)), r, bevel=0.01, segs=1)
    sphere("Bottle", M("glass"), (-3.0, 0.0, 2.52), (0.12, 0.3, 0.12), r, segs=10, rings=6)
    obox("BottleShip", M("wood2"), (-3.0, 0.0, 2.47), (0.04, 0.15, 0.03), parent=r, bevel=0.01)
    obox("BottleSail", M("whitewall"), (-3.0, 0.0, 2.56), (0.01, 0.07, 0.07), parent=r, bevel=0.0)
    lantern(r, (3.35, 3.75, 2.9), 0.7, glow="lampglow")
    cylinder_between("LanBracket", M("gold"), (3.35, 3.55, 3.32), (3.35, 3.75, 3.32), 0.03, r, verts=5)
    from deckprops import collider as col
    col((2.05, 1.3, 0.0), (2.85, 2.1, 1.55))
    col((2.3, -2.75, 0.0), (3.0, -2.05, 0.8))
    import rooms
    rooms.map_room(r)


PARTS = {
    "aft_deck": aft_deck,
    "sick_bay": sick_bay,
    "map_room": map_room,
}
