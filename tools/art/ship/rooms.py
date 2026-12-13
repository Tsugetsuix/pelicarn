"""Round 3 room dressing (helpers in cosy.py). One function per room:

  head_room(root)   head_room.glb: origin = ship origin (instanced in
                    pelicarn_ship.tscn as HeadRoomDecor). Head room inside walls
                    x +-5.47, floor z 8, beams z 14.22, back door y 7.92, beak
                    mouth y 20.2; ribs at y 8.25/11.5/14/17/19.9; round windows
                    at y 16.5, z 13. Keep clear: archive desk (x 4.1..5.1,
                    y 14.8..17.2), Archivist (3, 16), crew job spot (-4.5, 18),
                    the walkway x -2.5..2.5.
  workshop(r)       added to the workshop cabin (props.cabin): workbench x
                    -2.45..-1.55, y -1.4..0.4; Nell stands at (1, -2).
  galley(r)         added to the galley cabin: stove x 1.4..2.6, y -2.6..-1.4;
                    Bo at (-1, -2).
  sick_bay(r)       added to aft.sick_bay: Ada (-1, -2), table x 0.9..2.1,
                    y -2.5..-0.5, cot x -3.15..-2.25, basin (2.7, 1.8).
  map_room(r)       added to aft.map_room: Juno (1, -2), chart table x
                    -2.3..-0.7, y -2.1..-0.9, globe (2.45, 1.7), telescope
                    (-2.6, 2.55), map barrel (2.65, -2.4).
Cabins: inner walls x +-3.2, back wall y -2.9, open to the bow (y 3.3+),
ceiling 3.66, beams at y -2/0/2 (z 3.5..3.7), round windows at y 0, z 2.2.
"""
import math

from mathutils import Vector

import kit
from cosy import (Wall, basket, book_stack, books, curio, drawers, fill_shelf, frame, hanging_lantern, herb_line, jar,
                  label_box, light, potted_floor_plant, rng_for, rug, scrolls, shelf_unit, stool, tiny_plant, wall_shelf)
from deckprops import barrel, collider, crate, sack
from shipkit import M, cube, cylinder_between, disc, obox, ring, sphere, spheres, sweep


# --- Head room: the archive and home ------------------------------------------------

def armchair(parent, c, facing=-1):
    """A fat leather armchair; c = seat centre on the floor, facing +-X."""
    c = Vector(c)
    f = facing
    cube("ChairSeat", M("leather"), (c.x - 0.45, c.y - 0.5, c.z + 0.18), (c.x + 0.45, c.y + 0.5, c.z + 0.5), parent, bevel=0.1, segs=2)
    cube("ChairCushion", M("plum"), (c.x - 0.38, c.y - 0.38, c.z + 0.5), (c.x + 0.4, c.y + 0.38, c.z + 0.62), parent, bevel=0.05, segs=1)
    bx = c.x - f * 0.38
    cube("ChairBack", M("leather"), (bx - 0.14, c.y - 0.5, c.z + 0.18), (bx + 0.14, c.y + 0.5, c.z + 1.25), parent, bevel=0.1, segs=2)
    for sy in (-1, 1):
        cube("ChairArm", M("leather"), (c.x - 0.45, c.y + sy * 0.5 - 0.13, c.z + 0.18), (c.x + 0.42, c.y + sy * 0.5 + 0.13, c.z + 0.82), parent, bevel=0.09, segs=2)
    for sx in (-1, 1):
        for sy in (-1, 1):
            cylinder_between("ChairFoot", M("wooddark"), (c.x + sx * 0.36, c.y + sy * 0.48, c.z), (c.x + sx * 0.36, c.y + sy * 0.48, c.z + 0.2), 0.05, parent, verts=6, r2=0.035)
    # a knitted blanket over the arm and a cushion
    obox("ChairBlanket", M("teal"), (c.x + f * 0.05, c.y + 0.55, c.z + 0.7), (0.32, 0.15, 0.05), (0, 0, 0), parent, bevel=0.03)
    obox("ChairBlanketStripe", M("cream"), (c.x + f * 0.05, c.y + 0.55, c.z + 0.74), (0.33, 0.04, 0.03), (0, 0, 0), parent, bevel=0.0)
    obox("ChairPillow", M("floweryellow"), (c.x - f * 0.2, c.y - 0.2, c.z + 0.82), (0.08, 0.2, 0.17), (0, f * -15, 20), parent, bevel=0.06)


def side_table(parent, base, rng):
    b = Vector(base)
    cylinder_between("TableStem", M("wooddark"), b, b + Vector((0, 0, 0.62)), 0.05, parent, verts=6)
    disc("TableFoot", M("wooddark"), b + Vector((0, 0, 0.03)), 0.2, 0.06, "Z", parent, verts=8)
    disc("TableTop", M("wood"), b + Vector((0, 0, 0.64)), 0.3, 0.04, "Z", parent, verts=12)
    curio(Wall("X", b.x - 0.3, 1), 0.0 + b.y - 0.06, 0.25, b.z + 0.66, "teapot", parent, rng)
    cylinder_between("Cup", M("cream"), b + Vector((0.12, 0.13, 0.66)), b + Vector((0.12, 0.13, 0.74)), 0.04, parent, verts=6)
    book_stack(Wall("X", b.x - 0.3, 1), b.y + 0.12, 0.22, b.z + 0.66, 2, parent, rng)


def reading_lamp(parent, base):
    b = Vector(base)
    disc("LampFoot", M("brass"), b + Vector((0, 0, 0.03)), 0.16, 0.06, "Z", parent, verts=8)
    cylinder_between("LampPole", M("brass"), b, b + Vector((0, 0, 1.45)), 0.025, parent, verts=5)
    cylinder_between("LampShade", M("floweryellow"), b + Vector((0, 0, 1.38)), b + Vector((0, 0, 1.68)), 0.26, parent, verts=10, r2=0.14)
    sphere("LampBulb", M("lampglow"), b + Vector((0, 0, 1.42)), 0.08, parent, segs=6, rings=4)
    light(parent, b + Vector((0, 0, 1.3)), 3.0, 0.7)


def library_ladder(parent, foot, top, width=0.5):
    f, t = Vector(foot), Vector(top)
    s = Vector((0, 1, 0)) * (width / 2)
    for sx in (-1, 1):
        cylinder_between("LadderRail", M("wood"), f + s * sx, t + s * sx, 0.03, parent, verts=5)
    L = (t - f).length
    k = 0.3
    while k < L - 0.1:
        c = f.lerp(t, k / L)
        cylinder_between("LadderRung", M("brass"), c - s * 1.05, c + s * 1.05, 0.018, parent, verts=4)
        k += 0.35


def head_room():
    r = kit.pivot("HeadRoomDecor")
    L = Wall("X", -5.47)
    R = Wall("X", 5.47)
    g = rng_for("head")
    # Bays between the ribs (y): 8.42..11.33, 11.67..13.83, 14.17..16.83, 17.17..19.73
    # Left 1 and right 1 (by the back door): tall apothecary shelves, filled.
    shelf_unit(L, 8.45, 11.3, 8.0, 12.0, [0.1, 0.85, 1.6, 2.35, 3.1], r, g, depth=0.45, back="wood2")
    shelf_unit(R, 8.45, 11.3, 8.0, 12.0, [0.1, 0.85, 1.6, 2.35, 3.1], r, g, depth=0.45, back="wood2")
    library_ladder(r, (-4.55, 10.4, 8.0), (-4.98, 10.0, 11.9))
    # big jars and a basket on top of the tall shelves
    for W, u in ((L, 9.0), (R, 10.6)):
        jar(W, u, 0.25, 12.0, 0.15, 0.32, "jargreen", r, g, lid="cork")
        jar(W, u + 0.5, 0.25, 12.0, 0.12, 0.26, "jaramber", r, g, lid="brass")
        tiny_plant(W, u + 1.15, 0.25, 12.0, r, g, trailing=True)
        label_box(W, u + 1.7, 0.24, 12.0, 0.4, 0.26, 0.34, "teal" if W is L else "red", r)
    # Left 2: an apothecary chest of little labelled drawers, sketches above.
    drawers(L, 11.75, 13.75, 8.0, 9.15, 3, 5, r, depth=0.48)
    for k, u in enumerate((12.0, 12.6, 13.25)):
        jar(L, u, 0.24, 9.2, 0.08, 0.18 + 0.04 * (k % 2), ("jarblue", "jarrose", "jaramber")[k], r, g)
    curio(L, 13.6, 0.24, 9.2, "nest", r, g)
    frame(L, 12.2, 10.45, 0.62, 0.78, r, "puffin")
    frame(L, 13.25, 10.6, 0.7, 0.55, r, "hedgehog", border="wood")
    wall_shelf(L, 11.75, 13.75, 11.45, r, g, depth=0.28, max_h=0.4)
    # Left 3: a narrower tall shelf, window bay left free.
    shelf_unit(L, 14.25, 15.6, 8.0, 11.4, [0.1, 0.95, 1.8, 2.65], r, g, depth=0.42, back="wood2")
    frame(L, 16.2, 10.2, 0.6, 0.6, r, "leaf")
    # Left 4 (over the crew job spot): only high up.
    frame(L, 17.75, 10.55, 0.6, 0.75, r, "bird", border="wood")
    frame(L, 18.65, 10.45, 0.72, 0.56, r, "fish")
    frame(L, 19.4, 10.65, 0.45, 0.55, r, "puffin", border="wood")
    wall_shelf(L, 17.3, 19.7, 11.45, r, g, depth=0.3, max_h=0.42)
    potted_floor_plant(r, (-4.95, 19.6, 8.0), 0.6, 0.24, "fern")
    # Right 2: the armchair corner.
    armchair(r, (4.75, 12.75, 8.0), facing=-1)
    collider((4.25, 12.1, 8.0), (5.3, 13.4, 9.0))
    side_table(r, (4.85, 11.85, 8.0), g)
    reading_lamp(r, (4.95, 13.6, 8.0))
    frame(R, 12.35, 10.6, 0.8, 0.6, r, "ship")
    frame(R, 13.35, 10.5, 0.5, 0.65, r, "hedgehog", border="wood")
    # Right 3: over the archive desk, pigeonholes of scrolls and books.
    wall_shelf(R, 14.25, 16.8, 10.15, r, g, depth=0.3, max_h=0.5, kinds=("books", "jars", "curio", "books"))
    wall_shelf(R, 14.25, 16.8, 10.85, r, g, depth=0.3, max_h=0.5, kinds=("books", "box", "plant"))
    scrolls(R, 14.55, 0.18, 11.6 - 0.04, r, g)
    light(r, (4.75, 15.1, 9.35), 3.0, 0.9)        # the desk lamp (archive_desk.glb)
    # Right 4: tall shelf by the beak, with a globe on top.
    shelf_unit(R, 17.25, 19.7, 8.0, 12.0, [0.1, 0.85, 1.6, 2.35, 3.1], r, g, depth=0.45, back="wood2")
    c = Vector((5.05, 18.2, 12.0))
    disc("GlobeFoot", M("wooddark"), c + Vector((0, 0, 0.03)), 0.18, 0.06, "Z", r, verts=8)
    cylinder_between("GlobeStem", M("brass"), c, c + Vector((0, 0, 0.25)), 0.03, r, verts=5)
    sphere("Globe", M("sea"), c + Vector((0, 0, 0.5)), 0.25, r, segs=12, rings=8)
    spheres("GlobeLand", M("land"), [tuple(c + Vector((0.1, 0.12, 0.6))), tuple(c + Vector((-0.15, 0.05, 0.45))), tuple(c + Vector((0.05, -0.17, 0.55)))], 0.1, r, segs=6, rings=4)
    ring("GlobeRing", M("brass"), c + Vector((0, 0, 0.5)), 0.3, 0.015, "X", r, seg=14, mseg=3)
    curio(R, 19.2, 0.25, 12.0, "sextant", r, g)
    # Ceiling: drying herbs along both walls, two lanterns, the rug.
    for sx in (-1, 1):
        herb_line(r, (sx * 4.35, 8.6, 14.18), (sx * 4.35, 13.8, 14.18), 8, g, drop=0.42)
        herb_line(r, (sx * 4.35, 14.2, 14.18), (sx * 4.35, 19.6, 14.18), 8, g, drop=0.42)
        hanging_lantern(r, (sx * 3.0, 12.75 if sx < 0 else 18.5, 14.22), 1.05, 6.0, 1.7, s=1.0)
    rug(r, (0, 14.0, 8.0), 2.3, 4.4, cols=("tealdark", "book", "floweryellow", "cream", "floweryellow"), stripes=7)
    rug(r, (0, 8.9, 8.02), 1.1, 0.45, cols=("crossred", "teal", "cream"), stripes=3)


# --- Workshop ------------------------------------------------------------------------

def workshop(r):
    g = rng_for("workshop")
    L, R, B = Wall("X", -3.2), Wall("X", 3.2), Wall("Y", -2.9)
    # Parts shelving in the right back corner (beside Nell).
    shelf_unit(B, 1.95, 3.18, 0.0, 3.2, [0.08, 0.7, 1.3, 1.9, 2.5], r, g, depth=0.42, wood="wood2", back="wooddark",
               kinds=("box", "box", "jars", "bottles", "curio"))
    frame(B, -2.0, 3.0, 0.7, 0.48, r, "blueprint", border="wood", paper="blueprint")
    frame(B, -0.9, 3.0, 0.7, 0.48, r, "ship", border="brass")
    frame(B, 0.4, 3.0, 0.6, 0.48, r, "blueprint", border="wood", paper="blueprint")
    # Right wall: a big blueprint of the Pelicarn, a tool chest under it.
    frame(R, -1.5, 2.1, 1.3, 0.85, r, "blueprint", border="wooddark", paper="blueprint")
    drawers(R, -2.3, -0.85, 0.0, 0.8, 2, 3, r, depth=0.5, wood="red", front="red", top="iron")
    curio(R, -1.95, 0.25, 0.85, "compass", r, g)
    cylinder_between("OilCan", M("copper"), R.p(-1.25, 0.25, 0.85), R.p(-1.25, 0.25, 1.05), 0.07, r, verts=7)
    cylinder_between("OilSpout", M("brass"), R.p(-1.25, 0.25, 1.05), R.p(-1.25, 0.45, 1.2), 0.012, r, verts=4)
    for z in (1.4, 2.0, 2.6):
        wall_shelf(R, 0.75, 2.9, z, r, g, depth=0.26, max_h=0.5, kinds=("jars", "box", "bottles", "jars"))
    crate(r, (2.75, 2.55, 0.0), (0.62, 0.62, 0.55), rot=8, wood="wood3")
    barrel(r, (2.8, 1.65, 0.0), r=0.3, h=0.7, wood="wood2")
    collider((2.4, 1.3, 0.0), (3.2, 2.9, 0.75))
    # Left wall: a tall shelf of oils, spares and boxes by the door; rods in a barrel.
    shelf_unit(L, 0.95, 3.1, 0.0, 3.2, [0.08, 0.7, 1.3, 1.9, 2.5], r, g, depth=0.45, wood="wood2", back="wooddark",
               kinds=("jars", "box", "bottles", "plant", "curio", "box"))
    wall_shelf(L, -2.6, -0.7, 2.98, r, g, depth=0.26, max_h=0.42, kinds=("jars", "box", "books"))
    barrel(r, (-2.85, -2.45, 0.0), r=0.26, h=0.65, wood="wood", lid=False)
    for k in range(5):
        a = 2 * math.pi * k / 5
        cylinder_between("Rod", M(("iron", "copper", "brass")[k % 3]), (-2.85 + 0.1 * math.cos(a), -2.45 + 0.1 * math.sin(a), 0.2),
                         (-2.85 + 0.2 * math.cos(a), -2.45 + 0.2 * math.sin(a), 1.35 + 0.1 * (k % 2)), 0.02, r, verts=4)
    # a spare propeller blade leaning in the back left corner, a gear mobile
    obox("SpareBlade", M("teal"), (-2.95, -1.75, 0.85), (0.06, 0.16, 0.85), (8, 0, 0), r, bevel=0.04)
    disc("SpareHub", M("brass"), (-2.92, -1.75, 0.12), 0.12, 0.12, "X", r, verts=8)
    for k, (x, y, z, rr) in enumerate(((0.6, 0.7, 3.0, 0.22), (1.0, 0.7, 2.8, 0.15), (0.25, 0.7, 2.75, 0.12))):
        cylinder_between("MobileCord", M("rope"), (x, y, 3.5), (x, y, z + 0.02), 0.008, r, verts=3)
        disc("MobileGear", M(("brass", "copper", "brass")[k]), (x, y, z - rr), rr, 0.04, "Y", r, verts=8)
    # floor: a work mat, gear bits, a stool
    rug(r, (0.4, 1.0, 0.02), 0.95, 1.3, cols=("wooddark", "tealdark", "wood3", "copper"), stripes=4)
    stool(r, (-1.05, 1.2, 0.0), 0.55, "teal")
    hanging_lantern(r, (-1.9, -0.5, 3.5), 0.75, 5.0, 1.8, s=0.85)
    hanging_lantern(r, (1.4, 1.9, 3.5), 0.7, 4.5, 1.2, s=0.8)


# --- Galley --------------------------------------------------------------------------

def plate_rack(w, u0, u1, z, parent, rng):
    w.box("RackShelf", "wooddark", (u0, 0, z - 0.04), (u1, 0.2, z), parent)
    w.box("RackRail", "wooddark", (u0, 0.16, z + 0.12), (u1, 0.19, z + 0.15), parent)
    u = u0 + 0.14
    k = 0
    while u < u1 - 0.12:
        c = w.p(u, 0.06 + 0.035 * (k % 2), z + 0.13)
        disc("Plate", M(("cream", "teal", "cream", "crossred")[k % 4]), c, 0.13, 0.025, "X" if w.axis == "X" else "Y", parent, verts=10)
        u += 0.2
        k += 1


def galley(r):
    g = rng_for("galley")
    L, R, B = Wall("X", -3.2), Wall("X", 3.2), Wall("Y", -2.9)
    # back wall: two more shelves of jars and crocks around the old one
    wall_shelf(B, -2.8, 0.6, 1.85, r, g, depth=0.26, max_h=0.45, kinds=("jars", "jars", "box", "bottles"))
    wall_shelf(B, -2.8, 0.6, 3.05, r, g, depth=0.26, max_h=0.42, kinds=("jars", "box", "plant"), brackets=False)
    # flour sacks and a keg in the back left corner
    sack(r, (-2.75, -2.45, 0.0), mat="canvas")
    sack(r, (-2.55, -1.85, 0.0), mat="cream")
    barrel(r, (-2.25, -2.5, 0.0), r=0.26, h=0.6, wood="wood")
    # left wall: a dresser with plates, mugs and jars
    drawers(L, 0.75, 3.0, 0.0, 0.9, 2, 4, r, depth=0.55, wood="teal", front="tealdark", top="wood")
    for k, u in enumerate((1.0, 1.5, 2.1, 2.65)):
        if k == 2:
            basket(r, L.p(u, 0.3, 0.95), 0.2, 0.15, "tomato", things=[(0.05, 0.05), (-0.06, 0.0), (0.0, -0.07)])
        else:
            jar(L, u, 0.3, 0.95, 0.09, 0.22, ("jaramber", "jarrose", "jargreen", "jarblue")[k], r, g)
    L.box("DresserBack", "teal", (0.75, 0, 0.95), (3.0, 0.04, 2.6), r)
    plate_rack(L, 0.8, 2.95, 1.5, r, g)
    plate_rack(L, 0.8, 2.95, 2.05, r, g)
    L.box("DresserCrown", "wood", (0.7, 0, 2.6), (3.05, 0.25, 2.7), r)
    for u in (1.0, 1.4, 1.8, 2.2, 2.6):
        c = L.p(u, 0.17, 1.15)
        cylinder_between("Mug", M(g.choice(("cream", "crossred", "teal", "floweryellow"))), c, c + Vector((0, 0, 0.12)), 0.05, r, verts=6)
    # right wall: prep counter by the door, spice rack and herbs by the stove
    R.box("Counter", "wood2", (0.8, 0, 0.0), (3.0, 0.62, 0.88), r, bevel=0.02)
    R.box("CounterTop", "wood3", (0.75, 0, 0.88), (3.05, 0.66, 0.95), r, bevel=0.01)
    for u in (1.35, 2.45):
        R.box("CounterDoor", "wood", (u - 0.5, 0.62, 0.1), (u + 0.5, 0.64, 0.78), r)
        R.box("CounterKnob", "brass", (u - 0.04, 0.64, 0.62), (u + 0.04, 0.67, 0.7), r)
    R.collide((0.8, 0, 0.0), (3.0, 0.66, 0.95))
    R.box("Board", "wood3", (1.0, 0.15, 0.95), (1.6, 0.5, 0.98), r)
    sphere("Bread", M("bread"), R.p(1.3, 0.32, 1.04), (0.16, 0.1, 0.08), r, segs=8, rings=4)
    basket(r, R.p(2.0, 0.33, 0.95), 0.2, 0.14, "carrot", things=[(0.04, 0.03), (-0.05, 0.02), (0.0, -0.06)])
    jar(R, 2.55, 0.3, 0.95, 0.1, 0.26, "jaramber", r, g)
    for z in (1.6, 2.25):
        wall_shelf(R, 0.8, 3.0, z, r, g, depth=0.26, max_h=0.5, kinds=("jars", "jars", "plant", "box", "bottles"))
    wall_shelf(R, -1.35, -0.62, 1.75, r, g, depth=0.2, max_h=0.3, kinds=("bottles", "jars"), brackets=False)
    herb_line(r, (-2.2, 0.95, 3.45), (2.2, 0.95, 3.45), 9, g, drop=0.4)
    for k, x in enumerate((-1.2, 1.3)):
        # strings of garlic/onions
        top = Vector((x, -1.0, 3.48))
        cylinder_between("OnionString", M("herbdry"), top, top - Vector((0, 0, 0.7)), 0.015, r, verts=3)
        spheres("Onions", M("cream" if k else "bread"), [tuple(top - Vector((0.04 * (j % 2), 0, 0.15 + 0.12 * j))) for j in range(5)], 0.07, r, segs=6, rings=4)
    stool(r, (1.95, 1.7, 0.0), 0.6, "crossred")
    rug(r, (0.0, 0.9, 0.02), 1.0, 1.35, cols=("crossred", "floweryellow", "crossred", "teal"), stripes=5)
    hanging_lantern(r, (0.2, -0.3, 3.5), 0.75, 5.0, 1.7, s=0.85)
    light(r, (2.0, -1.2, 0.55), 3.0, 1.2)    # the stove's fire glow


# --- Sick bay ------------------------------------------------------------------------

def sick_bay(r):
    g = rng_for("sickbay")
    L, R, B = Wall("X", -3.2), Wall("X", 3.2), Wall("Y", -2.9)
    # back wall right half (above the treatment table): remedies and bandages
    for z in (1.75, 2.45):
        wall_shelf(B, 0.45, 3.15, z, r, g, depth=0.3, max_h=0.55, wood="whitewall", kinds=("jars", "jars", "bottles", "box", "plant"))
    frame(B, 1.75, 3.15, 0.75, 0.42, r, "puffin", border="mintdark")
    # left wall over the cot: creature sketches and a shelf of herb jars
    frame(L, 1.05, 1.45, 0.55, 0.65, r, "bird", border="mintdark")
    frame(L, 1.8, 1.5, 0.6, 0.5, r, "hedgehog", border="mintdark")
    wall_shelf(L, 0.8, 2.4, 2.35, r, g, depth=0.26, max_h=0.5, wood="whitewall", kinds=("jars", "plant", "jars", "curio"))
    wall_shelf(L, -2.3, -0.7, 2.6, r, g, depth=0.26, max_h=0.45, wood="whitewall", kinds=("jars", "bottles", "box"))
    # a basket of soft blankets for small patients, back left
    basket(r, (-2.75, -2.45, 0.0), 0.3, 0.25, "mint")
    sphere("BlanketFold", M("flowerpink"), (-2.7, -2.4, 0.3), (0.22, 0.18, 0.06), r, segs=8, rings=4)
    # right wall: a glass-fronted remedy cabinet by the door, a potted aloe
    drawers(R, 0.75, 1.4, 0.0, 1.0, 3, 1, r, depth=0.45, wood="whitewall", front="mint", top="mintdark", collide=False)
    collider((2.7, 0.7, 0.0), (3.2, 1.45, 1.05))
    jar(R, 0.95, 0.22, 1.05, 0.08, 0.2, "jargreen", r, g)
    jar(R, 1.2, 0.22, 1.05, 0.07, 0.16, "jarrose", r, g)
    potted_floor_plant(r, (2.85, 2.85, 0.0), 0.45, 0.18, "tall")
    herb_line(r, (3.0, 0.6, 3.45), (3.0, 2.8, 3.45), 4, g, drop=0.4)
    herb_line(r, (-3.0, -2.6, 3.45), (-3.0, -0.9, 3.45), 3, g, drop=0.4)
    # little brass scales and a mortar on the treatment table's shelf end
    cylinder_between("Mortar", M("whitewall"), (2.0, -2.35, 0.9), (2.0, -2.35, 1.0), 0.07, r, verts=7, r2=0.09)
    cylinder_between("Pestle", M("wood"), (2.0, -2.35, 0.95), (1.93, -2.25, 1.12), 0.015, r, verts=4)
    rug(r, (0.0, 1.1, 0.02), 0.9, 1.2, cols=("mintdark", "mint", "whitewall", "flowerpink"), stripes=4)
    light(r, (0, 0.4, 2.7), 5.5, 1.6)        # the ceiling lamp (cabin_shell)
    hanging_lantern(r, (-1.9, -1.0, 3.5), 0.7, 4.0, 1.0, s=0.75)


# --- Map room ------------------------------------------------------------------------

def airship_model(parent, c, s=0.5):
    """A little Pelicarn model hanging from the ceiling."""
    c = Vector(c)
    sphere("ModelEnvelope", M("cream"), c + Vector((0, 0, 0.25 * s)), (0.28 * s, 0.75 * s, 0.25 * s), parent, segs=10, rings=6)
    obox("ModelHull", M("teal"), c + Vector((0, 0, -0.12 * s)), (0.14 * s, 0.45 * s, 0.07 * s), parent=parent, bevel=0.03)
    sphere("ModelHead", M("feather"), c + Vector((0, 0.5 * s, -0.05 * s)), 0.12 * s, parent, segs=8, rings=5)
    cylinder_between("ModelBeak", M("beak"), c + Vector((0, 0.58 * s, -0.06 * s)), c + Vector((0, 0.95 * s, -0.1 * s)), 0.05 * s, parent, verts=5, r2=0.01)
    for sx in (-1, 1):
        obox("ModelWing", M("crossred"), c + Vector((sx * 0.3 * s, 0, 0)), (0.16 * s, 0.12 * s, 0.01), (0, sx * 15, 0), parent, bevel=0)
    cylinder_between("ModelCord", M("rope"), c + Vector((0, 0, 0.5 * s)), c + Vector((0, 0, 1.0)), 0.006, parent, verts=3)


def map_room(r):
    g = rng_for("maproom")
    L, R, B = Wall("X", -3.2), Wall("X", 3.2), Wall("Y", -2.9)
    # back wall left: a tall bookcase of logs, atlases and instruments
    shelf_unit(B, -3.15, -0.2, 0.0, 3.3, [0.08, 0.85, 1.65, 2.45], r, g, depth=0.36, wood="wooddark", back="navydark",
               kinds=("books", "box", "curio", "books", "box", "jars"))
    # left wall: a flat-file map chest under the pinned chart
    drawers(L, 0.4, 1.95, 0.0, 0.8, 3, 2, r, depth=0.55, wood="wood2", front="wood", top="wooddark")
    scrolls(L, 0.85, 0.3, 0.84, r, g)
    curio(L, 1.55, 0.3, 0.84, "compass", r, g)
    curio(L, 1.8, 0.3, 0.84, "hourglass", r, g)
    # right wall: pinned charts already; add a small shelf with instruments
    wall_shelf(R, 1.75, 3.0, 2.2, r, g, depth=0.26, max_h=0.5, kinds=("curio", "books", "jars"))
    frame(R, 2.4, 3.1, 0.7, 0.42, r, "map", border="gold")
    frame(B, 1.5, 3.1, 0.7, 0.4, r, "map", border="gold")
    # hanging model airship and lanterns
    airship_model(r, (0.6, 0.9, 2.65), 0.6)
    rug(r, (0.2, 1.0, 0.02), 1.05, 1.3, cols=("gold", "navydark", "gold", "crossred"), stripes=4)
    stool(r, (-1.5, -0.35, 0.0), 0.6, "navy")
    light(r, (0, 0.4, 2.7), 5.5, 1.6)        # the ceiling lamp (cabin_shell)
    light(r, (-2.1, -1.95, 1.2), 2.2, 0.7)   # the candle on the chart table
    hanging_lantern(r, (1.9, -1.6, 3.5), 0.7, 4.0, 1.0, s=0.75)
