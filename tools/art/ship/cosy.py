"""Round 3: cosy, lived-in interiors for the Pelicarn's rooms (head room / archive,
workshop, galley, sick bay, map room). Walls lined with shelves of jars, labelled
boxes, books, dried herbs, potted plants, framed creature sketches, keepsakes,
maps and little brass instruments, in warm lamp light.

Everything is decor: no colliders except a few chunky pieces that stand against
walls (cabinets, counters, tall shelves), well away from crew stand spots,
stations and walkways.

Lights: light(...) adds an empty named "RoomLight<n>_r<range*10>_e<energy*10>".
The room GLBs use res://assets/ship/room_glb.gd as their import root script,
which turns those empties into small warm OmniLight3Ds (no shadows).

Coordinates are Blender (X right, Y towards the bow, Z up), local to each
room's GLB origin. Low-poly on purpose: lots of small things, few triangles each.
"""
import math
import random

from mathutils import Vector

import kit
from deckprops import collider, lantern
from shipkit import M, cube, cylinder_between, disc, obox, ring, sphere, spheres, sweep

_LIGHTS = [0]

JARS = ("jaramber", "jargreen", "jarblue", "jarrose", "jarclear", "jaramber", "jargreen")
BOOKS = ("book", "teal", "red", "wood2", "tealdark", "navy", "mintdark", "plum", "book", "floweryellow")
BOXES = ("teal", "red", "wood3", "cream", "tealdark", "plum", "mintdark")


def light(parent, pos, rng=4.0, energy=1.0):
    """Marker for a warm OmniLight3D (made by room_glb.gd on import)."""
    _LIGHTS[0] += 1
    name = "RoomLight%d_r%d_e%d" % (_LIGHTS[0], round(rng * 10), round(energy * 10))
    return kit.pivot(name, tuple(pos), parent)


# --- Wall frames -----------------------------------------------------------------

class Wall:
    """A wall to hang things on. u runs along the wall, v points out of it into
    the room, z is height (absolute, in the parent's space).
      Wall("X", -3.2)  wall at x = -3.2 facing +X (u = y)
      Wall("X", 3.2)   wall at x = 3.2 facing -X (u = y)
      Wall("Y", -2.9)  wall at y = -2.9 facing +Y (u = x)"""

    def __init__(self, axis, at, facing=None):
        self.axis = axis
        self.at = at
        self.n = facing if facing is not None else (1 if at < 0 else -1)

    def p(self, u, v, z):
        if self.axis == "X":
            return Vector((self.at + self.n * v, u, z))
        return Vector((u, self.at + self.n * v, z))

    def box(self, name, mat, lo, hi, parent, bevel=0.0, segs=1):
        a, b = self.p(*lo), self.p(*hi)
        return cube(name, M(mat), (min(a.x, b.x), min(a.y, b.y), min(a.z, b.z)),
                    (max(a.x, b.x), max(a.y, b.y), max(a.z, b.z)), parent, bevel=bevel, segs=segs)

    def collide(self, lo, hi):
        a, b = self.p(*lo), self.p(*hi)
        collider((min(a.x, b.x), min(a.y, b.y), min(a.z, b.z)), (max(a.x, b.x), max(a.y, b.y), max(a.z, b.z)))

    @property
    def out(self):
        return Vector((self.n, 0, 0)) if self.axis == "X" else Vector((0, self.n, 0))

    @property
    def flat_axis(self):
        return "X" if self.axis == "X" else "Y"


# --- Small things on shelves -----------------------------------------------------------

def jar(w, u, v, z, r, h, glass, parent, rng, lid=None):
    c = w.p(u, v, z)
    cylinder_between("Jar", M(glass), c, c + Vector((0, 0, h)), r, parent, verts=6)
    lid = lid or rng.choice(("cork", "brass", "cork", "red", "teal"))
    cylinder_between("JarLid", M(lid), c + Vector((0, 0, h)), c + Vector((0, 0, h + 0.045)), r * 0.82, parent, verts=6)
    # paper label on the front
    lc = w.p(u, v + r * 0.98, z + h * 0.45)
    lw = min(r * 0.75, 0.07)
    if w.axis == "X":
        cube("Label", M("paper"), (lc.x - 0.006, lc.y - lw, lc.z - h * 0.16), (lc.x + 0.006, lc.y + lw, lc.z + h * 0.16), parent, bevel=0)
    else:
        cube("Label", M("paper"), (lc.x - lw, lc.y - 0.006, lc.z - h * 0.16), (lc.x + lw, lc.y + 0.006, lc.z + h * 0.16), parent, bevel=0)


def bottle(w, u, v, z, r, h, glass, parent):
    c = w.p(u, v, z)
    cylinder_between("Bottle", M(glass), c, c + Vector((0, 0, h)), r, parent, verts=6)
    cylinder_between("BottleNeck", M("cork"), c + Vector((0, 0, h)), c + Vector((0, 0, h + 0.09)), r * 0.45, parent, verts=4, r2=r * 0.35)


def books(w, u, v, z, n, parent, rng, depth=0.2, hmin=0.18, hmax=0.32, cols=BOOKS):
    """A run of n upright books starting at u; returns the width used."""
    x = u
    for k in range(n):
        t = rng.uniform(0.045, 0.085)
        h = rng.uniform(hmin, hmax)
        col = rng.choice(cols)
        w.box("Book", col, (x, v - depth / 2, z), (x + t, v + depth / 2, z + h), parent)
        if rng.random() < 0.15:   # a gold band on the spine
            w.box("BookBand", "gold", (x - 0.002, v + depth / 2, z + h * 0.7), (x + t + 0.002, v + depth / 2 + 0.006, z + h * 0.76), parent)
        x += t + 0.006
    return x - u


def book_stack(w, u, v, z, n, parent, rng):
    """Books lying flat; returns the height."""
    zz = z
    for k in range(n):
        th = rng.uniform(0.04, 0.07)
        hw = rng.uniform(0.1, 0.14)
        w.box("BookFlat", rng.choice(BOOKS), (u - hw + rng.uniform(-0.02, 0.02), v - 0.09, zz), (u + hw, v + 0.09, zz + th), parent)
        zz += th
    return zz - z


def label_box(w, u, v, z, bw, bh, bd, mat, parent):
    w.box("Box", mat, (u - bw / 2, v - bd / 2, z), (u + bw / 2, v + bd / 2, z + bh), parent)
    w.box("BoxLabel", "paper", (u - bw * 0.28, v + bd / 2, z + bh * 0.3), (u + bw * 0.28, v + bd / 2 + 0.008, z + bh * 0.72), parent)


def tiny_plant(w, u, v, z, parent, rng, trailing=False):
    c = w.p(u, v, z)
    cylinder_between("Pot", M("terracotta"), c, c + Vector((0, 0, 0.12)), 0.065, parent, verts=6, r2=0.085)
    col = rng.choice(("leaf", "leafdark"))
    if trailing:
        sphere("Leaf", M(col), c + Vector((0, 0, 0.16)), (0.1, 0.1, 0.07), parent, segs=6, rings=4)
        out = w.out
        for k in range(3):
            p = c + out * (0.1 + 0.02 * k) + Vector((0, 0, 0.08 - 0.13 * k))
            sphere("Trail", M("leaf" if k % 2 else "leafdark"), p, (0.06, 0.06, 0.08), parent, segs=5, rings=3)
    else:
        sphere("Leaf", M(col), c + Vector((0, 0, 0.2)), (0.1, 0.1, 0.12), parent, segs=6, rings=4)
        if rng.random() < 0.5:
            spheres("Bloom", M(rng.choice(("flowerpink", "floweryellow", "lilac"))), [tuple(c + Vector((0.03, 0.02, 0.31)))], 0.04, parent, segs=5, rings=3)


def scrolls(w, u, v, z, parent, rng, n=3):
    a = w.p(0, 0, 0)
    for k in range(n):
        c = w.p(u + 0.0, v - 0.06 + 0.07 * k, z + 0.04 + (0.06 if k == 1 else 0))
        d = Vector((0, 0.13, 0)) if w.axis == "X" else Vector((0.13, 0, 0))
        cylinder_between("Scroll", M(rng.choice(("paper", "cream", "canvas"))), c - d, c + d, 0.038, parent, verts=6)
    return 0.3


def curio(w, u, v, z, kind, parent, rng):
    """Keepsakes: shell, egg nest, hourglass, little brass sextant, skull-free!"""
    c = w.p(u, v, z)
    if kind == "shell":
        sphere("Shell", M("blush"), c + Vector((0, 0, 0.05)), (0.08, 0.08, 0.05), parent, segs=6, rings=3)
    elif kind == "nest":
        cylinder_between("Nest", M("hay"), c, c + Vector((0, 0, 0.06)), 0.07, parent, verts=6, r2=0.11)
        spheres("Eggs", M("sky"), [tuple(c + Vector((0.02, 0.0, 0.05))), tuple(c + Vector((-0.03, 0.02, 0.05)))], 0.035, parent, segs=5, rings=3)
    elif kind == "hourglass":
        disc("HgBase", M("wooddark"), c + Vector((0, 0, 0.01)), 0.06, 0.02, "Z", parent, verts=6)
        disc("HgTop", M("wooddark"), c + Vector((0, 0, 0.21)), 0.06, 0.02, "Z", parent, verts=6)
        cylinder_between("HgGlass", M("jarclear"), c + Vector((0, 0, 0.02)), c + Vector((0, 0, 0.11)), 0.045, parent, verts=6, r2=0.01)
        cylinder_between("HgGlass", M("jarclear"), c + Vector((0, 0, 0.11)), c + Vector((0, 0, 0.2)), 0.01, parent, verts=6, r2=0.045)
        cylinder_between("HgSand", M("hay"), c + Vector((0, 0, 0.02)), c + Vector((0, 0, 0.05)), 0.04, parent, verts=6, r2=0.03)
    elif kind == "sextant":
        ring("SextArc", M("brass"), c + Vector((0, 0, 0.12)), 0.1, 0.012, w.flat_axis, parent, seg=8, mseg=3)
        cylinder_between("SextArm", M("brass"), c + Vector((0, 0, 0.0)), c + Vector((0, 0, 0.22)), 0.012, parent, verts=4)
        disc("SextFoot", M("wooddark"), c + Vector((0, 0, 0.01)), 0.07, 0.02, "Z", parent, verts=6)
    elif kind == "compass":
        disc("Compass", M("brass"), c + Vector((0, 0, 0.02)), 0.08, 0.04, "Z", parent, verts=8)
        disc("CompassFace", M("cream"), c + Vector((0, 0, 0.041)), 0.065, 0.004, "Z", parent, verts=8)
        obox("Needle", M("crossred"), c + Vector((0, 0, 0.046)), (0.008, 0.05, 0.004), parent=parent, bevel=0)
    elif kind == "feather":
        cylinder_between("FeatherJar", M("jarclear"), c, c + Vector((0, 0, 0.12)), 0.05, parent, verts=6)
        for k, col in enumerate(("crossred", "teal", "floweryellow")):
            tip = c + Vector((0.05 * (k - 1), 0.03 * (k - 1), 0.34 - 0.03 * k))
            cylinder_between("Quill", M(col), c + Vector((0, 0, 0.05)), tip, 0.008, parent, verts=4, r2=0.03)
    elif kind == "teapot":
        sphere("Teapot", M("teal"), c + Vector((0, 0, 0.08)), (0.09, 0.09, 0.08), parent, segs=7, rings=4)
        cylinder_between("TeaSpout", M("teal"), c + Vector((0.07, 0, 0.08)), c + Vector((0.14, 0, 0.14)), 0.015, parent, verts=4)
        spheres("TeaKnob", M("brass"), [tuple(c + Vector((0, 0, 0.17)))], 0.02, parent, segs=5, rings=3)
    return 0.22


def fill_shelf(w, u0, u1, v, z, max_h, parent, rng, kinds=("books", "box", "jars", "bottles", "curio", "books", "box", "plant")):
    """Stock one shelf from u0 to u1 with a random mix (seeded, so builds repeat).
    Little gaps between groups keep it readable (and the triangle count down)."""
    f = max(1.0, min(1.6, max_h / 0.42))   # tall shelves get taller things
    u = u0 + rng.uniform(0.01, 0.05)
    while u < u1 - 0.12:
        u += rng.choice((0.0, 0.03, 0.06, 0.1))
        k = rng.choice(kinds)
        room = u1 - u
        if k == "jars":
            n = rng.randint(1, 2)
            for i in range(n):
                r = rng.uniform(0.055, 0.085) * (1 + (f - 1) * 0.6)
                if u + 2 * r > u1:
                    break
                h = min(max_h - 0.07, rng.uniform(0.12, 0.24) * f)
                jar(w, u + r, v, z, r, h, rng.choice(JARS), parent, rng)
                u += 2 * r + 0.02
        elif k == "bottles":
            for i in range(rng.randint(1, 3)):
                if u + 0.12 > u1:
                    break
                bottle(w, u + 0.045, v, z, 0.04 * (1 + (f - 1) * 0.5), min(max_h - 0.12, rng.uniform(0.12, 0.2) * f), rng.choice(JARS), parent)
                u += 0.1
        elif k == "books":
            n = min(rng.randint(3, 6), int(room / 0.08))
            if n < 2:
                u += 0.05
                continue
            u += books(w, u, v, z, n, parent, rng, hmin=min(0.18 * f, max_h - 0.1), hmax=min(0.32 * f, max_h - 0.02)) + 0.02
        elif k == "box":
            bw = min(rng.uniform(0.2, 0.38), room - 0.02)
            if bw < 0.15:
                break
            bh = min(max_h - 0.04, rng.uniform(0.11, 0.2) * f)
            label_box(w, u + bw / 2, v, z, bw, bh, 0.22, rng.choice(BOXES), parent)
            if bh * 2.1 < max_h and rng.random() < 0.6:   # a second box on top
                label_box(w, u + bw / 2 + rng.uniform(-0.02, 0.02), v, z + bh, bw * 0.85, bh * 0.9, 0.2, rng.choice(BOXES), parent)
            u += bw + 0.03
        elif k == "plant":
            tiny_plant(w, u + 0.09, v, z, parent, rng, trailing=rng.random() < 0.5)
            u += 0.2
        else:
            ck = rng.choice(("shell", "nest", "hourglass", "sextant", "compass", "feather", "shell", "compass"))
            if ck == "feather" and max_h < 0.36:
                ck = "shell"
            curio(w, u + 0.1, v, z, ck, parent, rng)
            u += 0.22


def shelf_unit(w, u0, u1, z0, z1, levels, parent, rng, depth=0.42, wood="wooddark", back=None, kinds=None,
               cap=True, collide=True):
    """A shelf case standing against the wall from u0..u1, floor z0 to top z1,
    with shelf boards at the given heights (relative to z0), filled."""
    w.box("CaseSide", wood, (u0, 0, z0), (u0 + 0.06, depth, z1), parent)
    w.box("CaseSide", wood, (u1 - 0.06, 0, z0), (u1, depth, z1), parent)
    if back:
        w.box("CaseBack", back, (u0 + 0.06, 0, z0), (u1 - 0.06, 0.03, z1), parent)
    if cap:
        w.box("CaseTop", wood, (u0 - 0.04, 0, z1 - 0.06), (u1 + 0.04, depth + 0.04, z1), parent)
        w.box("CaseKick", wood, (u0, depth - 0.06, z0), (u1, depth, z0 + 0.1), parent)
    tops = list(levels) + [z1 - z0 - 0.06]
    for i, lv in enumerate(levels):
        w.box("CaseShelf", wood if i else wood, (u0 + 0.06, 0.03, z0 + lv - 0.035), (u1 - 0.06, depth, z0 + lv), parent)
        w.box("CaseLip", "brass", (u0 + 0.06, depth - 0.012, z0 + lv - 0.035), (u1 - 0.06, depth + 0.006, z0 + lv - 0.012), parent)
        gap = tops[i + 1] - lv - 0.04
        fill_shelf(w, u0 + 0.06, u1 - 0.06, depth * 0.52, z0 + lv, gap, parent, rng, kinds or ("books", "box", "jars", "bottles", "curio", "books", "box", "plant"))
    if collide:
        w.collide((u0, 0, z0), (u1, depth, z1))


def wall_shelf(w, u0, u1, z, parent, rng, depth=0.26, max_h=0.36, wood="wooddark", kinds=None, brackets=True):
    """A single shelf board on brackets, filled."""
    w.box("Shelf", wood, (u0, 0, z - 0.04), (u1, depth, z), parent)
    if brackets:
        for u in (u0 + 0.12, u1 - 0.12):
            w.box("Bracket", "brass", (u - 0.02, 0, z - 0.2), (u + 0.02, depth * 0.85, z - 0.04), parent)
    fill_shelf(w, u0, u1, depth * 0.5, z, max_h, parent, rng, kinds or ("books", "box", "jars", "bottles", "curio", "books", "box", "plant"))


def drawers(w, u0, u1, z0, z1, rows, cols, parent, depth=0.5, wood="wood2", front="wood3", top="wooddark", collide=True):
    """An apothecary chest: a grid of little labelled drawers."""
    w.box("Chest", wood, (u0, 0, z0), (u1, depth, z1), parent, bevel=0.02)
    w.box("ChestTop", top, (u0 - 0.03, 0, z1), (u1 + 0.03, depth + 0.03, z1 + 0.05), parent, bevel=0.01)
    du = (u1 - u0 - 0.08) / cols
    dz = (z1 - z0 - 0.12) / rows
    for i in range(cols):
        for j in range(rows):
            a = u0 + 0.04 + i * du
            b = z0 + 0.08 + j * dz
            w.box("Drawer", front, (a + 0.015, depth, b + 0.015), (a + du - 0.015, depth + 0.02, b + dz - 0.015), parent)
            w.box("DrawerLabel", "paper", (a + du * 0.3, depth + 0.02, b + dz * 0.55), (a + du * 0.7, depth + 0.027, b + dz * 0.8), parent)
            w.box("DrawerKnob", "brass", (a + du / 2 - 0.018, depth + 0.02, b + dz * 0.25), (a + du / 2 + 0.018, depth + 0.045, b + dz * 0.42), parent)
    if collide:
        w.collide((u0, 0, z0), (u1, depth, z1 + 0.05))


# --- Wall pictures --------------------------------------------------------------

def frame(w, u, z, fw, fh, parent, kind="puffin", border="gold", paper="paper"):
    """A framed creature sketch hung on the wall (u, z = centre)."""
    t = 0.05
    w.box("Frame", border, (u - fw / 2, 0, z - fh / 2), (u + fw / 2, 0.03, z + fh / 2), parent)
    w.box("FramePaper", paper, (u - fw / 2 + t, 0.03, z - fh / 2 + t), (u + fw / 2 - t, 0.036, z + fh / 2 - t), parent)
    ink = "lash"
    s = min(fw, fh) * 0.5

    def blob(du, dz, a, b, mat=ink):
        c = w.p(u + du * s, 0.04, z + dz * s)
        half = (0.006, a * s, b * s) if w.axis == "X" else (a * s, 0.006, b * s)
        sphere("Sketch", M(mat), tuple(c), half, parent, segs=6, rings=3)

    if kind == "puffin":
        blob(0, -0.1, 0.32, 0.45)
        blob(0.05, 0.42, 0.22, 0.2)
        blob(0.32, 0.38, 0.14, 0.08, "beakdark")
    elif kind == "hedgehog":
        blob(0, -0.15, 0.6, 0.35, "wood2")
        blob(0.55, -0.22, 0.16, 0.12, "palate")
        blob(-0.05, 0.02, 0.5, 0.2, "wooddark")
    elif kind == "bird":
        blob(0, 0, 0.18, 0.12)
        blob(-0.32, 0.18, 0.38, 0.08)
        blob(0.32, 0.18, 0.38, 0.08)
    elif kind == "fish":
        blob(0, 0, 0.45, 0.2, "sky")
        blob(-0.5, 0, 0.12, 0.2, "sky")
    elif kind == "leaf":
        blob(0, 0, 0.18, 0.5, "leafdark")
        blob(0, -0.55, 0.03, 0.2, "wooddark")
    elif kind == "map":
        blob(-0.2, 0.1, 0.35, 0.25, "land")
        blob(0.35, -0.2, 0.2, 0.15, "land")
    elif kind == "ship":
        blob(0, -0.15, 0.55, 0.18, "wood2")
        blob(0, 0.25, 0.5, 0.22, "cream")
        blob(0.62, 0.05, 0.1, 0.06, "beak")
    elif kind == "blueprint":
        blob(0, 0.05, 0.6, 0.25, "sky")
        blob(0, -0.35, 0.5, 0.03, "sky")


def herb_line(parent, a, b, n, rng, drop=0.35):
    """A cord under the ceiling with bundles of drying herbs hanging off it."""
    a, b = Vector(a), Vector(b)
    sweep("HerbCord", M("rope"), [a, a.lerp(b, 0.5) - Vector((0, 0, 0.06)), b], 0.012, parent, verts=4)
    for k in range(n):
        t = (k + 0.5) / n
        top = a.lerp(b, t) - Vector((0, 0, 0.06 * 4 * t * (1 - t)))
        col = rng.choice(("herb", "herbdry", "lavender", "herb", "leafdark"))
        L = drop * rng.uniform(0.7, 1.05)
        # a bunch tied at the top: stalks, then two soft leafy blobs hanging down
        cylinder_between("HerbStalk", M("herbdry"), top, top - Vector((0, 0, 0.12)), 0.014, parent, verts=3)
        sphere("Herb", M(col), top - Vector((0, 0, 0.1 + L * 0.42)), (0.07, 0.07, L * 0.42), parent, segs=5, rings=3)
        col2 = rng.choice(("herb", "herbdry", "lavender", "leafdark", "leaf"))
        sphere("Herb", M(col2), top - Vector((0.03, 0.02, 0.16 + L * 0.3)), (0.055, 0.055, L * 0.32), parent, segs=5, rings=3)


def hanging_lantern(parent, top, drop, rng_light=4.0, energy=1.0, s=0.9):
    """A lantern on a chain from the ceiling point 'top', with its light."""
    t = Vector(top)
    base = t - Vector((0, 0, drop))
    cylinder_between("LanChain", M("brass"), base + Vector((0, 0, 0.5 * s)), t, 0.015, parent, verts=4)
    lantern(parent, tuple(base), s, glow="lampglow")
    light(parent, base + Vector((0, 0, 0.25 * s)), rng_light, energy)


def rug(parent, c, hx, hy, cols=("crossred", "cream", "teal"), z=None, stripes=5):
    """A flat woven rug: border, field and stripes."""
    c = Vector(c)
    z0 = c.z
    cube("Rug", M(cols[0]), (c.x - hx, c.y - hy, z0), (c.x + hx, c.y + hy, z0 + 0.012), parent, bevel=0)
    cube("RugField", M(cols[1]), (c.x - hx + 0.12, c.y - hy + 0.12, z0), (c.x + hx - 0.12, c.y + hy - 0.12, z0 + 0.016), parent, bevel=0)
    long_y = hy >= hx
    for k in range(stripes):
        f = -1 + 2 * (k + 0.5) / stripes
        if long_y:
            y = c.y + f * (hy - 0.3)
            cube("RugStripe", M(cols[2 + (k % (len(cols) - 2))]), (c.x - hx + 0.2, y - 0.06, z0), (c.x + hx - 0.2, y + 0.06, z0 + 0.02), parent, bevel=0)
        else:
            x = c.x + f * (hx - 0.3)
            cube("RugStripe", M(cols[2 + (k % (len(cols) - 2))]), (x - 0.06, c.y - hy + 0.2, z0), (x + 0.06, c.y + hy - 0.2, z0 + 0.02), parent, bevel=0)
    # tassels at the short ends
    ts = []
    if long_y:
        for sy in (-1, 1):
            x = c.x - hx + 0.1
            while x < c.x + hx - 0.05:
                ts.append((x, c.y + sy * (hy + 0.04), z0 + 0.006))
                x += 0.18
    else:
        for sx in (-1, 1):
            y = c.y - hy + 0.1
            while y < c.y + hy - 0.05:
                ts.append((c.x + sx * (hx + 0.04), y, z0 + 0.006))
                y += 0.18


def potted_floor_plant(parent, base, h=0.5, r=0.22, kind="fern"):
    b = Vector(base)
    cylinder_between("BigPot", M("terracotta"), b, b + Vector((0, 0, h * 0.5)), r * 0.75, parent, verts=9, r2=r)
    ring("BigPotRim", M("terracotta"), b + Vector((0, 0, h * 0.5)), r, 0.035, "Z", parent, seg=10, mseg=3)
    top = b + Vector((0, 0, h * 0.48))
    if kind == "fern":
        for a in range(7):
            ang = 2 * math.pi * a / 7
            d = Vector((math.cos(ang), math.sin(ang), 0))
            sweep("Frond", M("leaf" if a % 2 else "leafdark"), [top, top + d * 0.25 + Vector((0, 0, 0.35)), top + d * 0.5 + Vector((0, 0, 0.2))],
                  lambda i: (0.06, 0.07, 0.02)[i], parent, verts=4)
    else:  # tall leafy
        cylinder_between("Stem", M("wooddark"), top, top + Vector((0, 0, h * 1.2)), 0.025, parent, verts=4)
        for k, (dx, dy, dz, rr) in enumerate(((0.1, 0, 0.6, 0.2), (-0.12, 0.05, 0.85, 0.22), (0.05, -0.1, 1.1, 0.2), (0, 0.08, 1.3, 0.16))):
            sphere("Foliage", M("leaf" if k % 2 else "leafdark"), top + Vector((dx, dy, dz * h)), rr, parent, segs=7, rings=5)


def stool(parent, base, h=0.5, top_mat="red"):
    b = Vector(base)
    for k in range(3):
        a = 2 * math.pi * k / 3
        cylinder_between("StoolLeg", M("wooddark"), b + Vector((0.16 * math.cos(a), 0.16 * math.sin(a), 0)), b + Vector((0.1 * math.cos(a), 0.1 * math.sin(a), h)), 0.025, parent, verts=4)
    disc("StoolTop", M("wood"), b + Vector((0, 0, h)), 0.2, 0.05, "Z", parent, verts=10)
    disc("StoolCushion", M(top_mat), b + Vector((0, 0, h + 0.04)), 0.17, 0.04, "Z", parent, verts=10)


def basket(parent, base, r=0.25, h=0.22, fill="cream", things=None):
    b = Vector(base)
    cylinder_between("Basket", M("hay"), b, b + Vector((0, 0, h)), r * 0.85, parent, verts=10, r2=r)
    ring("BasketRim", M("wood2"), b + Vector((0, 0, h)), r, 0.025, "Z", parent, seg=10, mseg=3)
    if things:
        spheres("BasketFill", M(fill), [tuple(b + Vector((dx, dy, h + 0.02))) for dx, dy in things], 0.08, parent, segs=6, rings=4)
    else:
        sphere("BasketFill", M(fill), b + Vector((0, 0, h - 0.02)), (r * 0.85, r * 0.85, 0.08), parent, segs=8, rings=4)


def rng_for(name):
    return random.Random(name)
