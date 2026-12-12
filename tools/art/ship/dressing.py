"""Round 2 detail on the main Pelicarn: deck clutter, laundry line, bunting,
flags, rope ladders, envelope net, extra head detail. Called from ship.build().

Every function returns the pivots it wants animated as (pivot, kind, fn)
tuples; ship.build() adds them to the cruise loop. Loop length is 192
frames, so use whole-number multiples of t in sin/cos.
"""
import math

from mathutils import Vector

from deckprops import (G, barrel, bucket, collider, collider_around, crate, garden_box, hay_bale, lifebuoy, mop,
                       potted_plant, rope_coil, sack)
from shipkit import M, cube, cylinder_between, disc, loft, mesh_obj, obox, pivot, ring, solidify, sphere, spheres, sweep


# --- Flags -----------------------------------------------------------------------

def chain_flag(parent, hoist, height=1.4, seg=0.55, n=5, bands=("crossred", "cream", "teal"), swallow=True,
               amp=10.0, speed=3, name="Flag"):
    """A flag hanging from a vertical pole at hoist (its top inner corner),
    streaming towards -Y (aft). Built as a chain of hinged segments so a
    rotation per segment makes it ripple. Returns animation tracks."""
    tracks = []
    prev = parent
    loc = Vector(hoist)
    pivs = []
    for i in range(n):
        p = pivot("%s%d" % (name, i), tuple(loc), prev)
        pivs.append(p)
        bh = height / len(bands)
        last = i == n - 1
        for b, m in enumerate(bands):
            z1 = -b * bh
            z0 = z1 - bh
            if last and swallow:
                # swallowtail: the band nearest the middle is cut in
                mid = -height / 2
                d0 = abs((z0 + z1) / 2 - mid) / (height / 2)
                L = seg * (0.35 + 0.65 * d0)
                verts = [(0, -0.02, z1), (0, -L, z1), (0, -L, z0), (0, -0.02, z0)]
            else:
                verts = [(0, 0.0, z1), (0, -seg - 0.02, z1), (0, -seg - 0.02, z0), (0, 0.0, z0)]
            o = mesh_obj("FlagBand", verts, [(0, 1, 2, 3)], [M(m)], None, p, smooth=False)
            solidify(o, 0.05)
        if i == 0:
            disc("FlagEmblem", M("gold"), (0, -seg * 0.8, -height / 2), 0.32, 0.08, "X", p, verts=12)
        prev = p
        loc = Vector((0, -seg, 0))
        ph = i * 0.9
        a = amp * (0.6 + 0.25 * i)
        tracks.append((p, "rot", lambda t, a=a, ph=ph, sp=speed: (0, 2.0 * math.sin(sp * t - ph), a * math.sin(sp * t - ph))))
    return tracks


def flag_pole(parent, base, h, flag_kw=None):
    b = Vector(base)
    cylinder_between("FlagPole", M("wooddark"), b, b + Vector((0, 0, h)), 0.07, parent, verts=8, r2=0.05)
    sphere("FlagKnob", M("gold"), b + Vector((0, 0, h + 0.08)), 0.12, parent, segs=10)
    disc("FlagFoot", M("brass"), b + Vector((0, 0, 0.1)), 0.14, 0.2, "Z", parent, verts=8)
    return chain_flag(parent, b + Vector((0, -0.06, h - 0.1)), **(flag_kw or {}))


# --- Bunting -------------------------------------------------------------------

COLS = ("crossred", "cream", "teal", "floweryellow")


def bunting(parent, a, b, n, sag=0.8, size=0.45, name="Pennant"):
    """A sagging string from a to b with n little pennants hanging on it, each
    on its own pivot (gentle sway). Returns tracks."""
    a, b = Vector(a), Vector(b)
    pts = []
    N = 14
    for i in range(N + 1):
        t = i / N
        pts.append(a.lerp(b, t) - Vector((0, 0, sag * 4 * t * (1 - t))))
    sweep("BuntingString", M("rope"), pts, 0.025, parent, verts=4)
    # fairy lights between the pennants (glow at night)
    beads = []
    for k in range(n + 1):
        t = k / n
        beads.append(tuple(a.lerp(b, t) - Vector((0, 0, sag * 4 * t * (1 - t) + 0.05))))
    spheres("FairyLights", M("lampglow"), beads, 0.075, parent)
    tracks = []
    d = (b - a).normalized()
    side = d.cross(Vector((0, 0, 1)))
    if side.length < 1e-3:
        side = Vector((1, 0, 0))
    side.normalize()
    for k in range(n):
        t = (k + 0.5) / n
        p = a.lerp(b, t) - Vector((0, 0, sag * 4 * t * (1 - t)))
        pv = pivot("%s%d" % (name, k), tuple(p), parent)
        w = size * 0.5
        verts = [tuple(d * -w), tuple(d * w), (0, 0, -size * 1.1)]
        o = mesh_obj("PennantCloth", verts, [(0, 1, 2)], [M(COLS[k % len(COLS)])], None, pv, smooth=False)
        solidify(o, 0.03)
        ph = k * 0.7
        tracks.append((pv, "rot", lambda t, ph=ph, sx=side: tuple(v * 9.0 * math.sin(2 * t + ph) for v in sx)))
    return tracks


# --- Laundry -------------------------------------------------------------------

def laundry_line(parent, a, b):
    a, b = Vector(a), Vector(b)
    sag = 0.35
    pts = [a.lerp(b, i / 10) - Vector((0, 0, sag * 4 * (i / 10) * (1 - i / 10))) for i in range(11)]
    sweep("LaundryLine", M("rope"), pts, 0.022, parent, verts=4)
    d = (b - a).normalized()
    yaw = math.degrees(math.atan2(d.y, d.x))
    items = [(0.14, "shirt", "sky"), (0.3, "towel", "crossred"), (0.45, "sock", "floweryellow"), (0.52, "sock", "teal"),
             (0.66, "shirt", "flowerpink"), (0.84, "towel", "mint")]
    tracks = []
    for k, (t, kind, col) in enumerate(items):
        p = a.lerp(b, t) - Vector((0, 0, sag * 4 * t * (1 - t)))
        pv = pivot("Laundry%d" % k, tuple(p), parent, rot=(0, 0, yaw))
        # local: X along the line, Y across, Z up (hanging down)
        if kind == "shirt":
            obox("Shirt", M(col), (0, 0, -0.38), (0.26, 0.03, 0.34), parent=pv, bevel=0.03)
            for sx in (-1, 1):
                obox("Sleeve", M(col), (sx * 0.34, 0, -0.16), (0.12, 0.03, 0.12), (0, sx * 20, 0), pv, bevel=0.03)
            obox("Collar", M("cream"), (0, 0.0, -0.06), (0.1, 0.035, 0.04), parent=pv, bevel=0.02)
        elif kind == "towel":
            obox("Towel", M(col), (0, 0, -0.42), (0.3, 0.025, 0.42), parent=pv, bevel=0.02)
            for z in (-0.7, -0.62):
                obox("TowelStripe", M("cream"), (0, 0, z), (0.31, 0.03, 0.025), parent=pv, bevel=0.0)
        else:
            obox("Sock", M(col), (0, 0, -0.22), (0.07, 0.03, 0.2), parent=pv, bevel=0.03)
            obox("SockFoot", M(col), (0.08, 0, -0.39), (0.12, 0.03, 0.07), parent=pv, bevel=0.03)
            obox("SockToe", M("cream"), (0.17, 0, -0.39), (0.04, 0.032, 0.07), parent=pv, bevel=0.02)
        for sx in (-0.18, 0.18) if kind != "sock" else (0.0,):
            obox("Peg", M("wood3"), (sx, 0, 0.0), (0.02, 0.03, 0.07), parent=pv, bevel=0)
        ph = k * 1.1
        tracks.append((pv, "rot", lambda t, ph=ph: (7.0 * math.sin(2 * t + ph) + 4.0 * math.sin(4 * t + ph * 2), 0, 0)))
    return tracks


# --- Rope ladders ----------------------------------------------------------------

def hanging_ladder(parent, top, length, axis="Y", width=0.6, step=0.38):
    """Rope ladder hanging straight down from top; rungs along axis X or Y."""
    t = Vector(top)
    s = Vector((1, 0, 0)) if axis == "X" else Vector((0, 1, 0))
    for sx in (-1, 1):
        a = t + s * (sx * width / 2)
        sweep("LadderRope", M("rope"), [a, a + Vector((0, 0, -length / 2)) + Vector((0.03, 0, 0)), a + Vector((0, 0, -length))], 0.03, parent, verts=4)
    z = 0.3
    while z < length - 0.1:
        c = t + Vector((0, 0, -z))
        cylinder_between("Rung", M("wood"), c - s * (width / 2 + 0.04), c + s * (width / 2 + 0.04), 0.035, parent, verts=5)
        z += step


def slanted_ladder(parent, bottom, top, width=0.6, step=0.38):
    b, t = Vector(bottom), Vector(top)
    s = Vector((1, 0, 0))
    for sx in (-1, 1):
        sweep("LadderRope", M("rope"), [b + s * (sx * width / 2), t + s * (sx * width / 2 * 0.8)], 0.03, parent, verts=4)
    L = (t - b).length
    k = 0.35
    while k < L - 0.2:
        f = k / L
        c = b.lerp(t, f)
        w = width / 2 * (1 - 0.2 * f) + 0.04
        cylinder_between("Rung", M("wood"), c - s * w, c + s * w, 0.035, parent, verts=5)
        k += step


# --- Deck clutter on the main deck -------------------------------------------------

def deck_clutter(root):
    """Clusters along the rails, out of the walkways (see the layout in
    pelicarn_ship.tscn). Colliders keep the chunky ones solid."""
    # By the head-room back door: potted plants either side.
    for sx in (-1, 1):
        p = G(sx * 6.9, -7.1)
        potted_plant(root, p, 0.34, 0.5, kind=0 if sx < 0 else 1)
        collider_around(p, 0.36, 0.36, 0.9)
        p2 = G(sx * 6.2, -7.3)
        potted_plant(root, p2, 0.22, 0.32, kind=2)
    # Right rail fore: barrels and a crate.
    barrel(root, G(6.95, 7.2))
    barrel(root, G(6.95, 8.2), r=0.4, h=0.95, wood="wood")
    crate(root, G(6.85, 9.4), (0.8, 0.8, 0.7), rot=8)
    crate(root, G(6.9, 8.6, 9.0), (0.6, 0.6, 0.5), rot=-12, wood="wood3")
    collider((6.4, -9.85, 8.0), (7.45, -6.75, 9.0))
    # Left rail fore: rope coil, bucket and a mop.
    rope_coil(root, G(-6.8, 9.0))
    bucket(root, G(-7.15, 10.3))
    mop(root, G(-7.45, 10.9), lean=(0.2, 0.1))
    collider((-7.4, -10.6, 8.0), (-6.9, -10.0, 8.4))
    # Right rail between the enclosures: the garden box.
    gb = G(6.75, 22.5)
    garden_box(root, gb, length=4.0, width=0.85)
    collider((6.3, -24.5, 8.0), (7.2, -20.5, 8.6))
    # Left rail behind enclosure A: crate stack, sacks.
    crate(root, G(-6.85, 37.0), (0.95, 0.95, 0.85), rot=4)
    crate(root, G(-6.85, 38.1), (0.9, 0.9, 0.8), rot=-6, wood="wood2")
    crate(root, G(-6.85, 37.5, 8.85), (0.75, 0.75, 0.65), rot=15, wood="wood3")
    sack(root, G(-6.9, 39.3), mat="canvas")
    sack(root, G(-6.3, 39.0), mat="hay")
    collider((-7.4, -39.7, 8.0), (-6.3, -36.5, 9.5))
    # Right rail behind enclosure A: hay for the animals, a water barrel.
    hay_bale(root, G(6.85, 36.6), rot=90)
    hay_bale(root, G(6.85, 37.85), rot=90)
    hay_bale(root, G(6.85, 37.2, 8.6), rot=84)
    barrel(root, G(6.95, 39.4), r=0.45, h=1.1, wood="wood")
    collider((6.45, -39.9, 8.0), (7.45, -36.0, 9.0))
    # Behind the cabins, near the stern corners.
    barrel(root, G(-6.95, 54.6))
    barrel(root, G(-6.0, 55.0), r=0.36, h=0.85)
    rope_coil(root, G(-4.6, 55.0), r=0.36)
    collider((-7.4, -55.4, 8.0), (-5.6, -54.1, 9.0))
    crate(root, G(6.8, 54.7), (0.9, 0.9, 0.8), rot=-5)
    crate(root, G(5.85, 55.0), (0.7, 0.7, 0.6), rot=10, wood="wood3")
    bucket(root, G(4.9, 55.2), mat="copper", water=False)
    collider((5.4, -55.4, 8.0), (7.3, -54.2, 8.8))


def head_detail(root):
    """Eyelashes, cheek tufts, nostrils; brows and blush live in ship.py."""
    for sx in (-1, 1):
        ex = sx * 6.75
        c = Vector((ex + sx * 0.3, 16.6, 13.1))
        for k, ang in enumerate((96, 118, 140)):
            a = math.radians(ang)
            # ring point (in the YZ plane); lashes curl outwards and back
            radial = Vector((0, math.cos(a), math.sin(a)))
            b = c + radial * 1.98
            ln = 0.55 + 0.1 * k
            mid = b + radial * (ln * 0.55) + Vector((sx * 0.2, 0, 0))
            tip = b + radial * ln + Vector((sx * 0.3, -0.35, -0.12))
            sweep("Lash", M("lash"), [b, mid, tip], lambda i: (0.1, 0.07, 0.02)[i], root, verts=5)
        # cheek tufts swept back
        for k, (dy, dz, ln) in enumerate(((0.0, 0.0, 1.3), (-0.6, 0.55, 1.1), (-0.5, -0.55, 0.95))):
            base = Vector((sx * 6.65, 11.2 + dy, 9.4 + dz))
            tip = base + Vector((sx * 0.55, -ln, 0.15 + 0.1 * k))
            cylinder_between("Tuft", M("feather2"), base, tip, 0.34 - 0.04 * k, root, verts=8, r2=0.02)
    # nostrils on top of the upper beak, near its root
    ang = math.radians(17)
    p0 = Vector((0, 19.3, 15.65))
    d = Vector((0, math.cos(ang), math.sin(ang)))
    up = Vector((0, -math.sin(ang), math.cos(ang)))
    for sx in (-1, 1):
        c = p0 + d * 3.6 + Vector((sx * 1.25, 0, 0)) + up * 0.86
        o = sphere("Nostril", M("beakdark"), tuple(c), (0.16, 0.75, 0.12), root, segs=10, rings=6)
        o.rotation_euler = (ang, 0, sx * math.radians(6))
        o2 = sphere("NostrilHole", M("lash"), tuple(c + up * 0.07), (0.07, 0.5, 0.06), root, segs=8, rings=4)
        o2.rotation_euler = (ang, 0, sx * math.radians(6))


def envelope_net(ep):
    """Diamond rope net over the top of the gas envelope, a belt rope along each
    side, and darker stitched seams. Parented to the Envelope pivot so it
    breathes with it."""
    import ship
    C = ship.ENV_C

    def P(u, a, g=0.06):
        return ship.env_point(u, a, g) - C

    us = [0.07 + 0.86 * i / 28 for i in range(29)]
    lo, hi = math.radians(-8), math.radians(188)
    n = 10
    twist = math.radians(150)
    for dirn in (-1, 1):
        for k in range(n + 6):
            a0 = lo + (k - 3) * (hi - lo) / n
            seg = []
            for u in us:
                a = a0 + dirn * twist * (u - 0.07)
                if lo <= a <= hi:
                    seg.append(P(u, a))
                else:
                    if len(seg) > 2:
                        sweep("Net", M("rope"), seg, 0.05, ep, verts=4)
                    seg = []
            if len(seg) > 2:
                sweep("Net", M("rope"), seg, 0.05, ep, verts=4)
    for a in (lo, hi):
        sweep("NetBelt", M("rope"), [P(u, a, 0.08) for u in us], 0.09, ep, verts=5)
        spheres("NetToggles", M("brass"), [tuple(P(u, a, 0.1)) for u in us[1::3]], 0.13, ep, segs=6, rings=4)


def envelope_pennant(ep):
    """A little mast on top of the envelope with a long streaming pennant."""
    import ship
    top = ship.env_point(0.3, math.pi / 2, 0.0) - ship.ENV_C
    cylinder_between("TopMast", M("brass"), top + Vector((0, 0, -0.2)), top + Vector((0, 0, 2.6)), 0.08, ep, verts=8)
    sphere("TopMastKnob", M("gold"), top + Vector((0, 0, 2.7)), 0.15, ep, segs=10)
    disc("TopMastFoot", M("brass"), top + Vector((0, 0, 0.05)), 0.35, 0.12, "Z", ep, verts=10)
    return chain_flag(ep, top + Vector((0, -0.08, 2.5)), height=0.9, seg=0.75, n=6, bands=("crossred", "cream"),
                      swallow=True, amp=12.0, speed=4, name="TopPennant")


def head_room_cosy(root):
    """A round rag rug and two hanging plant baskets in the head room."""
    for k, (r, m) in enumerate(((2.3, "teal"), (1.85, "cream"), (1.4, "crossred"), (0.95, "cream"), (0.5, "teal"))):
        disc("Rug", M(m), (0, 13.2, 8.006 + 0.003 * k), r, 0.012, "Z", root, verts=24)
    for sx in (-1, 1):
        top = Vector((sx * 4.3, 18.6, 14.44))
        c = top + Vector((0, 0, -1.45))
        for k in range(3):
            a = 2 * math.pi * k / 3
            cylinder_between("PlantCord", M("rope"), top, c + Vector((0.28 * math.cos(a), 0.28 * math.sin(a), 0.2)), 0.012, root, verts=4)
        sphere("PlantBasket", M("wood2"), tuple(c), (0.34, 0.34, 0.22), root, segs=10, rings=6)
        for k in range(5):
            a = 2 * math.pi * k / 5 + 0.3
            sphere("PlantTrail", M("leaf" if k % 2 else "leafdark"), tuple(c + Vector((0.3 * math.cos(a), 0.3 * math.sin(a), 0.05 - 0.25 * (k % 2)))),
                   (0.16, 0.16, 0.3), root, segs=8, rings=5)
        sphere("PlantTop", M("leaf"), tuple(c + Vector((0, 0, 0.2))), 0.26, root, segs=8, rings=5)
