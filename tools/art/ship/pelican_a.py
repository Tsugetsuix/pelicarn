"""Concept A pelican front (chosen by Romke 2026-12-13, see tools/art/concept/):
a feathered chest around the head room, a neck rising out of it, the head
held high with round brass-rimmed eye windows, and the long beak with its
leather pouch slung out over the gangway.

Everything here is visual only. The head room stays exactly where its
collision is (x +-5.5, Godot y 8..14.5, z -20..-8; Blender y 7.9..20.2) and
nothing reaches below the gangway's headroom.
"""
import math

from mathutils import Quaternion, Vector

from shipkit import (M, boolean, cutter_box, cylinder_between, disc, loft, pivot, ring, sphere, spheres,
                     superellipsoid, sweep)

CHEST_C = Vector((0, 14.0, 11.6))
CHEST_H = (7.0, 7.6, 5.4)
HEAD_C = Vector((0, 20.6, 24.4))
HEAD_R = (3.7, 5.1, 3.5)
BEAK_P0 = Vector((0, 24.2, 24.7))
BEAK_ANG = math.radians(-11.0)
BEAK_L = 20.0
BEAK_W = 2.45
BEAK_T = 0.72
ROOM_CUT = ((-5.53, 6, 7.0), (5.53, 22, 14.53))


def _tube_rings(centers, rx, rn, k=28):
    """Rings around a path in the YZ plane; X stays the side axis."""
    rings = []
    n = len(centers)
    for i, c in enumerate(centers):
        a = Vector(centers[max(0, i - 1)])
        b = Vector(centers[min(n - 1, i + 1)])
        t = (b - a).normalized()
        side = Vector((1, 0, 0))
        nrm = t.cross(side).normalized()
        if nrm.z < 0:
            nrm = -nrm
        r = []
        for j in range(k):
            q = 2 * math.pi * j / k
            r.append(Vector(c) + side * math.cos(q) * rx[i] + nrm * math.sin(q) * rn[i])
        rings.append(r)
    return rings


def _orient(o, d):
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = Vector((0, 1, 0)).rotation_difference(Vector(d).normalized())


# --- Chest (the head room's outside) -------------------------------------------------

def build_chest(root):
    shell = superellipsoid("Chest", M("feather"), CHEST_C, CHEST_H, e=0.5, segs=40, rings=24, parent=root)
    boolean(shell, cutter_box((-9, 7.9, 4), (9, 20.2, 20)), "INTERSECT")
    boolean(shell, cutter_box(*ROOM_CUT), "DIFFERENCE")
    shell.data.materials.append(M("feather2"))
    for p in shell.data.polygons:
        p.use_smooth = True
        if abs(p.normal.y) > 0.95:
            p.material_index = 1
    # Brass frames around the front doorway (to the gangway) and the back door.
    for y0, y1 in ((20.15, 20.32), (7.75, 7.92)):
        from shipkit import cube
        cube("FrameTop", M("brass"), (-5.95, y0, 14.5), (5.95, y1, 14.95), root, bevel=0.06)
        cube("FrameL", M("brass"), (-5.95, y0, 7.9), (-5.5, y1, 14.95), root, bevel=0.06)
        cube("FrameR", M("brass"), (5.5, y0, 7.9), (5.95, y1, 14.95), root, bevel=0.06)
        spheres("FrameRivets", M("copper"), [(sx * 5.72, (y0 + y1) / 2 + (0.1 if y0 > 10 else -0.1), z)
                                             for sx in (-1, 1) for z in (8.6, 10.0, 11.4, 12.8, 14.2)], 0.09, root)
    # Clock above the back doorway (seen from the deck).
    disc("ClockRim", M("brass"), (0, 7.82, 15.55), 0.62, 0.16, "Y", root, verts=20)
    disc("ClockFace", M("cream"), (0, 7.72, 15.55), 0.5, 0.06, "Y", root, verts=20)
    cylinder_between("ClockHour", M("iron"), (0, 7.67, 15.55), (0.22, 7.67, 15.75), 0.035, root, verts=4)
    cylinder_between("ClockMin", M("iron"), (0, 7.66, 15.55), (-0.05, 7.66, 15.98), 0.025, root, verts=4)
    # Round windows of the head room on the chest sides (matching the inside rings).
    for sx in (-1, 1):
        ring("ChestPortRim", M("brass"), (sx * 7.0, 16.5, 13.0), 0.95, 0.2, "X", root, seg=24, mseg=6)
        disc("ChestPortGlass", M("winglow"), (sx * 6.92, 16.5, 13.0), 0.82, 0.14, "X", root, verts=20)
        spheres("ChestPortBolts", M("copper"),
                [(sx * 7.12, 16.5 + 0.95 * math.cos(a), 13.0 + 0.95 * math.sin(a)) for a in [k * math.pi / 3 for k in range(6)]],
                0.1, root)
        # soft breast feathers layered down the sides
        for k, (dy, dz) in enumerate(((-2.0, 9.2), (1.0, 8.8), (4.0, 9.4), (-0.5, 10.6), (2.6, 10.9))):
            o = sphere("BreastFeather", M("feather2" if k % 2 else "feather"), (sx * 6.95, 14.0 + dy, dz),
                       (0.25, 1.3, 0.55), root, segs=12, rings=6)
            o.rotation_euler = (math.radians(-18), 0, 0)


# --- Neck and head --------------------------------------------------------------------

def neck_path(n=14):
    """Quadratic curve from just above the head room ceiling up and forward into the head."""
    p0, p1, p2 = Vector((0, 14.6, 14.7)), Vector((0, 14.4, 22.8)), Vector((0, 20.4, 24.5))
    out = []
    for i in range(n):
        t = i / (n - 1)
        c = p0 * (1 - t) ** 2 + p1 * 2 * t * (1 - t) + p2 * t * t
        w = 4.7 - 1.8 * t ** 0.7
        out.append((c, w, w * 0.94))
    return out


NECK = neck_path()


def build_neck_and_head(root):
    rings = _tube_rings([c for c, _, _ in NECK], [w for _, w, _ in NECK], [d for _, _, d in NECK])
    neck = loft("Neck", rings, [M("feather")], None, root, closed=True, cap_start=True, cap_end=True, flip=True)
    for p in neck.data.polygons:
        p.use_smooth = True
    # brass collar where the neck leaves the chest
    # Rounded shoulders where the neck leaves the chest (cut clear of the head room).
    sh = sphere("Shoulders", M("feather"), (0, 13.8, 15.4), (6.4, 6.1, 3.3), root, segs=32, rings=16)
    boolean(sh, cutter_box(*ROOM_CUT), "DIFFERENCE")
    boolean(sh, cutter_box((-9, 7.85, 4), (9, 20.2, 24)), "INTERSECT")
    for p in sh.data.polygons:
        p.use_smooth = True
    # brass collar on the neck, just above the shoulders
    i = 5
    band = _tube_rings([NECK[i][0], NECK[i + 1][0]], [NECK[i][1] * 1.05, NECK[i + 1][1] * 1.05],
                       [NECK[i][2] * 1.05, NECK[i + 1][2] * 1.05])
    loft("NeckCollar", band, [M("brass")], None, root, closed=True, flip=True)

    sphere("Head", M("feather"), tuple(HEAD_C), HEAD_R, root, segs=32, rings=20)
    # A swept-back crest tuft (pale gold, friendly).
    for k, (dy, dz, ln, w) in enumerate(((-1.4, 3.15, 1.8, 0.5), (-2.6, 2.85, 2.2, 0.42), (-3.6, 2.3, 1.9, 0.36),
                                         (-0.3, 3.35, 1.4, 0.4))):
        c = HEAD_C + Vector((0, dy, dz))
        o = sphere("Crest", M("crest"), tuple(c), (w, ln, 0.32), root, segs=12, rings=6)
        o.rotation_euler = (math.radians(18 + 8 * k), 0, 0)
    for sx in (-1, 1):
        o = sphere("CrestSide", M("crest"), tuple(HEAD_C + Vector((sx * 0.9, -3.2, 2.2))), (0.3, 1.6, 0.28), root, segs=10, rings=5)
        o.rotation_euler = (math.radians(24), 0, sx * math.radians(-12))
        # cheek feathers swept back towards the neck
        for k, (dy, dz) in enumerate(((-1.2, -1.2), (-2.6, -0.6), (-2.0, -2.0))):
            o = sphere("Cheek", M("feather2"), tuple(HEAD_C + Vector((sx * 3.0, dy, dz))), (0.28, 1.4, 0.5), root, segs=10, rings=5)
            o.rotation_euler = (math.radians(-10), 0, sx * math.radians(-14))
    build_eyes(root)


def build_eyes(root):
    """Eyes are round brass-rimmed windows: dark glass with a warm lamp glint."""
    for sx in (-1, 1):
        p = Vector((sx * 3.0, 22.3, 25.5))
        # put it on the head surface
        q = Vector(((p.x - HEAD_C.x) / HEAD_R[0], (p.y - HEAD_C.y) / HEAD_R[1], (p.z - HEAD_C.z) / HEAD_R[2]))
        p = HEAD_C + Vector((q.x * HEAD_R[0], q.y * HEAD_R[1], q.z * HEAD_R[2])) / q.length
        ep = pivot("Eye" + ("L" if sx < 0 else "R"), tuple(p), root, rot=(0, 0, sx * 22.0))
        ring("EyeRim", M("brass"), (sx * 0.12, 0, 0), 1.08, 0.22, "X", ep, seg=28, mseg=8)
        disc("EyeGlass", M("black"), (0, 0, 0), 1.0, 0.24, "X", ep, verts=24)
        sphere("EyeLamp", M("winglow"), (sx * 0.14, 0.32, 0.34), (0.06, 0.34, 0.34), ep, segs=12, rings=6)
        sphere("EyeGlint", M("white"), (sx * 0.15, -0.38, 0.52), (0.04, 0.13, 0.13), ep, segs=8, rings=4)
        cylinder_between("EyeBar", M("brass"), (sx * 0.16, 0, 0.98), (sx * 0.16, 0, -0.98), 0.055, ep, verts=6)
        spheres("EyeBolts", M("copper"), [(sx * 0.22, 1.08 * math.cos(a), 1.08 * math.sin(a))
                                          for a in [k * math.pi / 4 + 0.39 for k in range(8)]], 0.08, ep)
        # a calm brass brow plate
        b = sphere("Brow", M("brass"), (sx * 0.05, -0.15, 1.42), (0.3, 1.55, 0.24), ep, segs=12, rings=6)
        b.rotation_euler = (math.radians(-8), 0, 0)


# --- Beak and pouch ---------------------------------------------------------------------

def beak_frame():
    d = Vector((0, math.cos(BEAK_ANG), math.sin(BEAK_ANG)))
    up = Vector((0, -math.sin(BEAK_ANG), math.cos(BEAK_ANG)))
    return d, up


def beak_center(s):
    d, up = beak_frame()
    c = BEAK_P0 + d * (BEAK_L * s)
    if s > 0.84:
        q = (s - 0.84) / 0.16
        c = c + up * (-1.3 * q * q)
    return c


def beak_width(s):
    w = BEAK_W * (1 - 0.45 * s ** 1.2)
    if s > 0.86:
        q = (s - 0.86) / 0.14
        w *= max(0.14, 1 - q * q * 0.85)
    return w


def build_beak(root):
    d, up = beak_frame()
    N, K = 24, 14
    rings, ss = [], []
    for i in range(N + 1):
        s = i / N
        ss.append(s)
        w = beak_width(s)
        th = BEAK_T * (1 - 0.4 * s)
        c = beak_center(s)
        r = []
        for k in range(K):
            a = 2 * math.pi * k / K
            ca, sa = math.cos(a), math.sin(a)
            x = math.copysign(abs(ca) ** 0.6, ca) * w
            z = math.copysign(abs(sa) ** 0.8, sa) * th
            if sa > 0:
                z += 0.35 * th * (1 - abs(ca))
            r.append(Vector((x, 0, 0)) + c + up * z)
        rings.append(r)
    mats = [M("beakA"), M("beakA2"), M("beaktipA")]

    def mf(i, j):
        if i >= N or ss[i] > 0.86:
            return 2
        a = 2 * math.pi * (j + 0.5) / K
        if math.sin(a) < -0.25:
            return 1
        if abs(math.cos(a)) < 0.25 and math.sin(a) > 0:
            return 1
        return 0

    beak = loft("Beak", rings, mats, mf, root, closed=True, cap_start=True, cap_end=False)
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(beak.data)
    bm.verts.ensure_lookup_table()
    last = [bm.verts[N * K + k] for k in range(K)]
    tv = bm.verts.new(BEAK_P0 + d * (BEAK_L * 1.02) + up * (-1.65))
    for k in range(K):
        f = bm.faces.new((last[k], last[(k + 1) % K], tv))
        f.material_index = 2
        f.smooth = True
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    bm.to_mesh(beak.data)
    bm.free()
    # brass ridge along the top (culmen) and a band near the root
    path = [beak_center(s) + up * (BEAK_T * (1 - 0.4 * s) * 1.33) for s in [0.04 + 0.06 * k for k in range(14)]]
    sweep("BeakRidge", M("brass"), path, 0.11, root, verts=6)
    band = []
    for s in (0.07, 0.1):
        c = beak_center(s)
        w = beak_width(s) + 0.1
        th = BEAK_T * (1 - 0.4 * s) + 0.1
        band.append([Vector((math.copysign(abs(math.cos(a)) ** 0.6, math.cos(a)) * w, 0, 0)) + c
                     + up * (math.copysign(abs(math.sin(a)) ** 0.8, math.sin(a)) * th
                             + (0.35 * th * (1 - abs(math.cos(a))) if math.sin(a) > 0 else 0))
                     for a in [2 * math.pi * k / K for k in range(K)]])
    loft("BeakBand", band, [M("brass")], None, root, closed=True)
    for sx in (-1, 1):
        c = beak_center(0.2) + Vector((sx * 0.85, 0, 0)) + up * 0.75
        o = sphere("Nostril", M("beakA2"), tuple(c), (0.13, 0.65, 0.1), root, segs=10, rings=5)
        o.rotation_euler = (BEAK_ANG, 0, sx * math.radians(5))
        # hinge bolts where the jaws meet the head
        disc("HingeBolt", M("brass"), (sx * 2.25, 24.6, 23.9), 0.42, 0.22, "X", root, verts=14)
        disc("HingeCap", M("copper"), (sx * 2.36, 24.6, 23.9), 0.2, 0.12, "X", root, verts=10)


def pouch_depth(s):
    return 4.6 * math.sin(math.pi * min(1.0, s * 0.95 + 0.05)) ** 0.8 * (1.0 - 0.35 * s) + 0.3


def build_pouch(root):
    d, up = beak_frame()
    K = 22
    ss = [-0.06 + 0.04 * i for i in range(25)]  # .. 0.9
    rings = []
    for s in ss:
        sc = max(0.0, s)
        c = beak_center(sc) - up * (BEAK_T * 0.6) + d * (s - sc) * BEAK_L
        w = beak_width(sc) * 0.92
        dep = pouch_depth(sc) if s >= 0 else 1.8
        r = []
        for k in range(K):
            a = math.pi * k / (K - 1)  # 0..pi along the bottom half
            r.append(c + Vector((math.cos(a) * w, 0, 0)) + Vector((0, 0, -math.sin(a) * dep)))
        rings.append(r)
    pouch = loft("Pouch", rings, [M("pouchA")], None, root, closed=True, cap_start=True, cap_end=True)
    for p in pouch.data.polygons:
        p.use_smooth = True
    # lower jaw rims along the pouch's top edges
    for sx in (-1, 1):
        path = [beak_center(s) - up * (BEAK_T * 0.55) + Vector((sx * beak_width(s) * 0.93, 0, 0))
                for s in [0.02 + 0.06 * k for k in range(16)]]
        sweep("LowerJaw", M("beakA"), path, 0.24, root, verts=8)
    # stitched leather seams across the pouch
    for s in (0.22, 0.42, 0.62):
        c = beak_center(s) - up * (BEAK_T * 0.6)
        w = beak_width(s) * 0.92 + 0.05
        dep = pouch_depth(s) + 0.05
        pts = [c + Vector((math.cos(a) * w, 0, -math.sin(a) * dep)) for a in [math.pi * k / 10 for k in range(11)]]
        sweep("PouchSeam", M("leather"), pts, 0.09, root, verts=6)
    # a small brass cargo hatch on the pouch side (the pouch is the forward hold)
    for sx in (-1, 1):
        c = beak_center(0.36) - up * 2.4 + Vector((sx * (beak_width(0.36) * 0.8), 0, 0))
        ring("PouchHatchRim", M("brass"), tuple(c), 0.7, 0.12, "X", root, seg=18, mseg=5)
        disc("PouchHatch", M("leather"), tuple(c), 0.62, 0.1, "X", root, verts=16)


def build(root):
    build_chest(root)
    build_neck_and_head(root)
    build_beak(root)
    build_pouch(root)


# --- Chest doors and the gangway slot (gangway slides into the bow in flight) ---------

DOOR_Y = 20.34  # outer face of the closed doors (Blender y = -Godot z)


def build_doors(root):
    """Two door leaves on pivots at the doorway sides (Godot x -+5.5, z -20.34);
    gangway.gd swings them open (DoorL +100 deg, DoorR -100 deg about up) when docked."""
    from shipkit import cube
    for sx, nm in ((-1, "DoorL"), (1, "DoorR")):
        dp = pivot(nm, (sx * 5.5, DOOR_Y, 8.0), root)
        # local: the leaf runs from the hinge (x 0) towards the middle (x -sx*5.46)
        x0, x1 = sorted((0.0, -sx * 5.46))
        cube("DoorLeaf", M("hullwood"), (x0, -0.3, 0.0), (x1, 0.0, 6.45), dp, bevel=0.06)
        for k in range(1, 5):
            xx = x0 + (x1 - x0) * k / 5
            cube("DoorSeam", M("hullwood2"), (xx - 0.04, 0.0, 0.0), (xx + 0.04, 0.03, 6.45), dp, bevel=0)
            cube("DoorSeamIn", M("hullwood2"), (xx - 0.04, -0.33, 0.0), (xx + 0.04, -0.3, 6.45), dp, bevel=0)
        for z in (1.0, 5.4):
            cube("DoorStrap", M("brass"), (x0 + 0.1, 0.0, z - 0.12), (x1 - 0.1, 0.06, z + 0.12), dp, bevel=0.03)
        cx = (x0 + x1) / 2
        ring("DoorPortRim", M("brass"), (cx, 0.05, 3.6), 0.75, 0.14, "Y", dp, seg=20, mseg=5)
        disc("DoorPort", M("glass"), (cx, -0.15, 3.6), 0.66, 0.36, "Y", dp, verts=18)
        ring("DoorPortRimIn", M("brass"), (cx, -0.35, 3.6), 0.75, 0.14, "Y", dp, seg=20, mseg=5)
        disc("DoorHandle", M("brass"), (-sx * 5.0, 0.08, 2.8), 0.18, 0.12, "Y", dp, verts=10)
        disc("DoorHandleIn", M("brass"), (-sx * 5.0, -0.38, 2.8), 0.18, 0.12, "Y", dp, verts=10)
        for z in (0.8, 5.6):
            cylinder_between("Hinge", M("copper"), (0, 0.05, z - 0.3), (0, 0.05, z + 0.3), 0.12, dp, verts=8)
    # The slot in the bow the gangway slides into (under the doors).
    cube("SlotRim", M("brass"), (-2.95, 20.2, 6.25), (2.95, 20.9, 7.75), root, bevel=0.08)
    cube("SlotDark", M("black"), (-2.6, 20.6, 6.5), (2.6, 21.0, 7.5), root, bevel=0.02)
