"""Small ship props, each its own GLB with its origin at the node it sits under
in pelicarn_ship.tscn (Blender: X right, Y towards the bow, Z up):

  helm.glb          under Helm        (floor at z 0; wheel centre local (0, 0.2, 1.3))
  hammock.glb       under Hammock     (floor at z 0, canvas around z 0.7, long along Y)
  archive_desk.glb  under ArchiveDesk (origin = desk centre: desk spans z -0.5..0.5)
  workbench.glb     under Workbench   (floor at z 0, 0.9 x 1.8 bench)
  stove.glb         under Galley/Stove (origin = stove centre, 1.2 m cube)
  crows_nest.glb    under CrowsNest   (origin = basket centre, mast passes through)
  fog_lantern.glb   under FogLantern  (origin = glass centre, hangs from the beak)
  workshop.glb      under Workshop    (cabin, floor z 0, open towards the bow)
  galley.glb        under Galley      (cabin, floor z 0, open towards the bow)
"""
import math

import bpy
from mathutils import Vector

import kit
from shipkit import (M, cube, cylinder_between, disc, loft, mesh_obj, obox, pivot, ring, solidify, sphere, spheres,
                     sweep)


def helm():
    r = pivot("Helm")
    # pedestal
    cylinder_between("Post", M("wooddark"), (0, 0, 0), (0, 0, 1.15), 0.16, r, verts=10, r2=0.13)
    cylinder_between("Foot", M("brass"), (0, 0, 0), (0, 0, 0.14), 0.34, r, verts=12, r2=0.28)
    sphere("Knob", M("brass"), (0, 0, 1.18), 0.16, r, segs=10)
    disc("Band", M("brass"), (0, 0, 0.6), 0.18, 0.08, "Z", r, verts=10)
    # compass binnacle on a little arm in front
    cylinder_between("Arm", M("brass"), (0, 0, 0.95), (0, 0.38, 0.95), 0.05, r, verts=6)
    disc("Compass", M("brass"), (0, 0.42, 1.0), 0.16, 0.1, "Z", r, verts=12)
    sphere("CompassGlass", M("glass"), (0, 0.42, 1.05), (0.13, 0.13, 0.05), r, segs=10)
    # the wheel (Godot wheel centre (0,1.3,-0.2) -> Blender (0, 0.2, 1.3)), axis along Y
    c = Vector((0, 0.2, 1.3))
    cylinder_between("Axle", M("brass"), (0, -0.02, 1.3), (0, 0.32, 1.3), 0.07, r, verts=8)
    ring("Rim", M("wood"), c, 0.52, 0.06, "Y", r, seg=24, mseg=6)
    ring("RimBrass", M("brass"), c + Vector((0, 0.03, 0)), 0.52, 0.025, "Y", r, seg=24, mseg=5)
    sphere("Hub", M("brass"), c, (0.14, 0.1, 0.14), r, segs=12)
    for k in range(8):
        a = 2 * math.pi * k / 8
        d = Vector((math.cos(a), 0, math.sin(a)))
        cylinder_between("Spoke", M("wooddark"), c, c + d * 0.5, 0.035, r, verts=6)
        cylinder_between("Handle", M("wood"), c + d * 0.55, c + d * 0.78, 0.045, r, verts=6, r2=0.035)
        sphere("HandleEnd", M("wood"), c + d * 0.78, 0.055, r, segs=8)


def hammock():
    r = pivot("Hammock")
    # Two wooden A-posts at the ends (Y +-1.55), canvas sagging between.
    for y in (-1.55, 1.55):
        for x in (-0.45, 0.45):
            cylinder_between("Post", M("wooddark"), (x, y, 0), (0, y, 1.25), 0.06, r, verts=6)
        sphere("PostTop", M("brass"), (0, y, 1.27), 0.08, r, segs=8)
        cylinder_between("Foot", M("wooddark"), (-0.5, y, 0.03), (0.5, y, 0.03), 0.06, r, verts=6)
    # canvas: a sagging sheet, striped cream/teal, with thickness
    NX, NY = 6, 14
    rings = []
    for i in range(NY + 1):
        y = -1.25 + 2.5 * i / NY
        sag = 0.45 * (1 - (y / 1.25) ** 2)
        row = []
        for j in range(NX + 1):
            x = -0.6 + 1.2 * j / NX
            curl = 0.25 * (x / 0.6) ** 2
            row.append(Vector((x * (0.75 + 0.25 * abs(y / 1.25)), y, 1.0 - sag + curl * (1 - abs(y / 1.25) ** 3))))
        rings.append(row)
    o = loft("Canvas", rings, [M("canvas"), M("teal")], lambda i, j: 1 if j in (1, 4) else 0, r, closed=False)
    solidify(o, 0.04)
    for y in (-1.25, 1.25):
        for x in (-0.45, 0.0, 0.45):
            cylinder_between("Cord", M("rope"), (x * 0.75 + 0, y, 1.0 + 0.25 * (x / 0.6) ** 2), (0, y * 1.24, 1.2), 0.015, r, verts=4)
    # pillow and a folded blanket
    sphere("Pillow", M("cream"), (0, 0.85, 0.78), (0.32, 0.2, 0.1), r, segs=10)
    obox("Blanket", M("red"), (0, -0.55, 0.62), (0.34, 0.28, 0.05), parent=r, bevel=0.04)


def archive_desk():
    r = pivot("ArchiveDesk")
    # desk body: 1 x 1 x 2.4 (Godot) -> X 1, Y 2.4, Z 1, centred.
    cube("Top", M("wood"), (-0.55, -1.25, 0.38), (0.55, 1.25, 0.5), r, bevel=0.05)
    cube("Body", M("wooddark"), (-0.46, -1.15, -0.5), (0.46, 1.15, 0.38), r, bevel=0.06)
    for y in (-0.6, 0.0, 0.6):
        cube("Drawer", M("wood3"), (-0.5, y - 0.26, -0.1), (-0.44, y + 0.26, 0.25), r, bevel=0.02)
        sphere("Pull", M("brass"), (-0.52, y, 0.08), 0.045, r, segs=8)
    for x in (-0.5, 0.5):
        for y in (-1.2, 1.2):
            cube("Corner", M("brass"), (x - 0.07, y - 0.07, 0.36), (x + 0.07, y + 0.07, 0.52), r, bevel=0.03)
    # the big archive book (ArchiveBook at Godot (0, 0.6, 0), 0.7 x 0.2 x 0.9), open
    for sx in (-1, 1):
        o = obox("Cover", M("book"), (sx * 0.2, 0, 0.53), (0.21, 0.46, 0.025), (0, sx * 6, 0), r, bevel=0.015)
        o2 = obox("Pages", M("paper"), (sx * 0.19, 0, 0.575), (0.18, 0.42, 0.035), (0, sx * 6, 0), r, bevel=0.03)
    cylinder_between("Spine", M("brass"), (0, -0.46, 0.53), (0, 0.46, 0.53), 0.03, r, verts=6)
    obox("Ribbon", M("red"), (0.1, -0.44, 0.56), (0.025, 0.08, 0.04), parent=r, bevel=0)
    # ink pot + quill, a candle lantern and a stack of scrolls
    cylinder_between("Ink", M("black"), (0.25, 0.75, 0.5), (0.25, 0.75, 0.62), 0.07, r, verts=10)
    cylinder_between("Quill", M("cream"), (0.25, 0.75, 0.6), (0.15, 0.95, 0.95), 0.015, r, verts=4, r2=0.04)
    cylinder_between("LampBase", M("brass"), (0.15, -0.9, 0.5), (0.15, -0.9, 0.56), 0.11, r, verts=10)
    sphere("LampGlass", M("glow"), (0.15, -0.9, 0.7), (0.09, 0.09, 0.12), r, segs=10)
    cylinder_between("LampCap", M("brass"), (0.15, -0.9, 0.81), (0.15, -0.9, 0.9), 0.1, r, verts=10, r2=0.02)
    for k, (x, y) in enumerate(((-0.25, 0.9), (-0.1, 1.0), (-0.3, 1.05))):
        cylinder_between("Scroll", M("paper"), (x - 0.18, y, 0.56 + 0.08 * (k == 2)), (x + 0.18, y, 0.56 + 0.08 * (k == 2)), 0.05, r, verts=8)


def workbench():
    r = pivot("Workbench")
    cube("Top", M("wood"), (-0.48, -0.95, 0.86), (0.48, 0.95, 1.0), r, bevel=0.04)
    for x in (-0.38, 0.38):
        for y in (-0.82, 0.82):
            cube("Leg", M("wooddark"), (x - 0.06, y - 0.06, 0), (x + 0.06, y + 0.06, 0.86), r, bevel=0.02)
    cube("Shelf", M("wood2"), (-0.42, -0.86, 0.22), (0.42, 0.86, 0.3), r, bevel=0.02)
    cube("Vice", M("iron"), (0.2, 0.55, 1.0), (0.42, 0.8, 1.16), r, bevel=0.03)
    disc("Gear", M("brass"), (-0.1, -0.3, 1.02), 0.2, 0.04, "Z", r, verts=12)
    disc("Gear2", M("copper"), (0.15, -0.55, 1.02), 0.13, 0.04, "Z", r, verts=10)
    cylinder_between("Wrench", M("iron"), (-0.3, 0.2, 1.02), (0.05, 0.4, 1.02), 0.03, r, verts=6)
    cube("Toolbox", M("red"), (-0.36, -0.85, 0.3), (0.1, -0.35, 0.55), r, bevel=0.03)
    spheres("Bolts", M("brass"), [(-0.2, 0.0, 1.02), (-0.15, 0.08, 1.02), (-0.25, 0.1, 1.02)], 0.03, r)
    # a pegboard of tools on posts at the back (towards the wall at -X)
    cube("Board", M("wood3"), (-0.48, -0.9, 1.0), (-0.42, 0.9, 1.9), r, bevel=0.02)
    for k, y in enumerate((-0.6, -0.25, 0.1, 0.45)):
        cylinder_between("Tool", M(("iron", "brass", "copper", "iron")[k]), (-0.4, y, 1.75), (-0.4, y, 1.3 - 0.05 * k), 0.025, r, verts=6)


def stove():
    r = pivot("Stove")
    # a 1.2 m pot-belly stove: origin at the cube centre (z -0.6 is the floor)
    cube("Plinth", M("brass"), (-0.6, -0.6, -0.6), (0.6, 0.6, -0.45), r, bevel=0.04)
    sphere("Belly", M("iron"), (0, 0, -0.05), (0.55, 0.55, 0.45), r, segs=16)
    cube("Top", M("iron"), (-0.58, -0.58, 0.35), (0.58, 0.58, 0.5), r, bevel=0.05)
    ring("TopRim", M("brass"), (0, 0, 0.5), 0.5, 0.05, "Z", r, seg=20, mseg=5)
    disc("Door", M("brass"), (0, 0.52, -0.1), 0.24, 0.06, "Y", r, verts=14)
    disc("Glow", M("glow"), (0, 0.55, -0.1), 0.16, 0.04, "Y", r, verts=12)
    # soup pot
    cylinder_between("Pot", M("copper"), (-0.15, -0.1, 0.5), (-0.15, -0.1, 0.82), 0.28, r, verts=14)
    ring("PotRim", M("brass"), (-0.15, -0.1, 0.82), 0.28, 0.03, "Z", r, seg=16, mseg=4)
    sphere("Soup", M("beakdark"), (-0.15, -0.1, 0.8), (0.26, 0.26, 0.03), r, segs=12)
    cylinder_between("Ladle", M("brass"), (-0.15, -0.1, 0.78), (0.05, -0.25, 1.15), 0.025, r, verts=5)
    # kettle
    sphere("Kettle", M("teal"), (0.3, 0.25, 0.62), (0.17, 0.17, 0.13), r, segs=12)
    cylinder_between("Spout", M("teal"), (0.4, 0.3, 0.62), (0.55, 0.38, 0.72), 0.03, r, verts=5)
    # flue pipe up through the roof (galley roof ~ 4 m above the floor: z 3.4+)
    cylinder_between("Flue", M("iron"), (0.3, -0.3, 0.5), (0.3, -0.3, 5.2), 0.13, r, verts=10)
    for z in (1.4, 2.4, 3.3, 4.6):
        disc("FlueBand", M("brass"), (0.3, -0.3, z), 0.16, 0.06, "Z", r, verts=10)
    cylinder_between("FlueCap", M("copper"), (0.3, -0.3, 5.2), (0.3, -0.3, 5.45), 0.26, r, verts=10, r2=0.1)


def crows_nest():
    r = pivot("CrowsNest")
    # basket: r 1.3, z -0.6..0.6 around the mast
    cylinder_between("Floor", M("wood"), (0, 0, -0.62), (0, 0, -0.45), 1.3, r, verts=20)
    ring("RimLow", M("brass"), (0, 0, -0.45), 1.3, 0.09, "Z", r, seg=28, mseg=6)
    ring("RimTop", M("brass"), (0, 0, 0.6), 1.3, 0.1, "Z", r, seg=28, mseg=6)
    ring("RimMid", M("copper"), (0, 0, 0.1), 1.3, 0.05, "Z", r, seg=28, mseg=5)
    for k in range(12):
        a = 2 * math.pi * k / 12
        p = Vector((math.cos(a) * 1.3, math.sin(a) * 1.3, 0))
        cylinder_between("Bar", M("brass"), p + Vector((0, 0, -0.45)), p + Vector((0, 0, 0.6)), 0.04, r, verts=5)
    for k in range(6):
        a = 2 * math.pi * k / 6
        cylinder_between("Brace", M("wooddark"), (0.35 * math.cos(a), 0.35 * math.sin(a), -1.5),
                         (1.1 * math.cos(a), 1.1 * math.sin(a), -0.6), 0.06, r, verts=5)
    # telescope on a swivel + a pennant
    cylinder_between("Scope", M("brass"), (0.9, 0.6, 0.75), (1.6, 1.3, 0.95), 0.08, r, verts=8, r2=0.11)
    cylinder_between("Flagpole", M("wooddark"), (-1.0, -0.6, 0.6), (-1.0, -0.6, 2.3), 0.04, r, verts=5)
    solidify(mesh_obj("Pennant", [(-1.0, -0.6, 2.25), (-1.0, -1.9, 2.05), (-1.0, -0.6, 1.8)], [(0, 1, 2)], [M("red")], None, r, smooth=False), 0.03)


def fog_lantern():
    r = pivot("FogLantern")
    # glass centre at origin; hangs from the upper beak (underside ~1.25 m above)
    sphere("Glass", M("glow"), (0, 0, 0), (0.5, 0.5, 0.62), r, segs=16)
    for k in range(6):
        a = 2 * math.pi * k / 6
        path = [(0.52 * math.cos(a) * s, 0.52 * math.sin(a) * s, z) for s, z in ((0.6, -0.7), (1.0, -0.3), (1.05, 0.0), (1.0, 0.3), (0.6, 0.7))]
        sweep("Cage", M("brass"), path, 0.04, r, verts=5)
    cylinder_between("Base", M("brass"), (0, 0, -0.85), (0, 0, -0.6), 0.36, r, verts=14, r2=0.42)
    sphere("Drop", M("brass"), (0, 0, -0.9), (0.12, 0.12, 0.12), r, segs=8)
    cylinder_between("Cap", M("copper"), (0, 0, 0.6), (0, 0, 0.95), 0.5, r, verts=14, r2=0.12)
    ring("Hook", M("brass"), (0, 0, 1.08), 0.13, 0.035, "Y", r, seg=12, mseg=5)
    # bracket arm up into the beak
    cylinder_between("Bracket", M("brass"), (0, 0, 1.2), (0, 0.2, 1.45), 0.06, r, verts=6)
    # big reflector dish behind (towards the head), so it reads as a fog lamp
    sphere("Reflector", M("brass"), (0, -0.45, 0), (0.75, 0.12, 0.75), r, segs=16)
    ring("ReflRim", M("copper"), (0, -0.4, 0), 0.75, 0.05, "Y", r, seg=20, mseg=5)


def cabin(kind):
    """Cabin around the CSG Outer (7 x 4 x 7 at y 0..4) / Inner (6.4 x 3.7 x 6.8,
    open towards the bow). Local Blender: X +-3.5, Y +-3.5 (bow at +Y), Z 0..4.
    Inside faces: x +-3.2, back wall y -2.9, ceiling 3.7."""
    r = pivot("Workshop" if kind == "workshop" else "Galley")
    # concept A (2026-12-13): both cabins teal with cream trim under dark teal roofs
    wall = M("cabinteal")
    trim = M("framecream")
    # walls: left, right, back (collision walls are 0.3 thick; back 0.6)
    for sx in (-1, 1):
        lo, hi = (3.2, 3.52) if sx > 0 else (-3.52, -3.2)
        cube("Wall", wall, (lo, -3.52, 0), (hi, 3.5, 3.72), r, bevel=0.03)
    cube("Back", wall, (-3.52, -3.52, 0), (3.52, -2.9, 3.72), r, bevel=0.03)
    # vertical boards on the outside (workshop) / timber framing (galley)
    if kind == "workshop":
        for sx in (-1, 1):
            y = -3.3
            k = 0
            while y < 3.3:
                cube("Board", M(("cabinteal", "cabinteal2")[k % 2]), (sx * 3.52 - 0.02 if sx > 0 else -3.56, y, 0.05),
                     (3.56 if sx > 0 else -3.5, y + 0.42, 3.65), r, bevel=0)
                y += 0.48
                k += 1
    else:
        for sx in (-1, 1):
            for y in (-3.4, -1.2, 1.2, 3.38):
                cube("Timber", M("framecream"), (sx * 3.5 - 0.06 if sx > 0 else -3.58, y - 0.1, 0), (3.58 if sx > 0 else -3.44, y + 0.1, 3.72), r, bevel=0.02)
            cube("TimberMid", M("framecream"), (3.44 if sx > 0 else -3.58, -3.4, 1.7), (3.58 if sx > 0 else -3.44, 3.4, 1.86), r, bevel=0.02)
    # front frame: corner posts within the side walls, lintel above the opening (y > 3.7 local z)
    for sx in (-1, 1):
        lo, hi = (3.18, 3.6) if sx > 0 else (-3.6, -3.18)
        cube("FrontPost", M("wooddark"), (lo, 3.3, 0), (hi, 3.6, 4.0), r, bevel=0.05)
        cube("BackPost", M("wooddark"), (lo, -3.6, 0), (hi, -3.3, 4.0), r, bevel=0.05)
    cube("Lintel", trim, (-3.6, 3.3, 3.7), (3.6, 3.62, 4.05), r, bevel=0.05)
    cube("SignBoard", M("wooddark"), (-1.55, 3.42, 3.05), (1.55, 3.48, 3.72), r, bevel=0.04)
    spheres("SignNails", M("brass"), [(x, 3.5, z) for x in (-1.4, 1.4) for z in (3.15, 3.6)], 0.04, r)
    # floor boards inside (deck top at z 0) and inner lining
    cube("Floor", M("wood3"), (-3.2, -2.9, 0.0), (3.2, 3.5, 0.02), r, bevel=0)
    cube("Ceiling", M("wooddark"), (-3.2, -2.9, 3.66), (3.2, 3.5, 3.72), r, bevel=0)
    for y in (-2.0, 0.0, 2.0):
        cube("Beam", M("wood2"), (-3.2, y - 0.1, 3.5), (3.2, y + 0.1, 3.7), r, bevel=0.02)
    # roof: rounded barrel roof above the box (no collision needed up there)
    N = 12
    rings = []
    for y in (-3.85, 3.85):
        row = []
        for k in range(N + 1):
            a = math.pi * k / N
            row.append(Vector((math.cos(a) * 3.95, y, 3.95 + math.sin(a) * 1.25)))
        rings.append(row)
    roof_m = M("roofteal")
    roof_m2 = M("brass") if kind == "workshop" else M("roofteal2")
    o = loft("Roof", rings, [roof_m, roof_m2], lambda i, j: (j // 2) % 2 if kind == "galley" else (1 if j % 4 == 0 else 0),
             r, closed=False)
    solidify(o, 0.16)
    for y in (-3.6, 3.6):
        # gable ends (half discs)
        pts = [Vector((math.cos(math.pi * k / N) * 3.6, y, 3.95 + math.sin(math.pi * k / N) * 1.05)) for k in range(N + 1)]
        solidify(mesh_obj("Gable", pts, [tuple(range(N + 1))], [wall], None, r, smooth=False), 0.12)
    cube("Eave", trim, (-3.75, -3.75, 3.72), (3.75, 3.75, 4.0), r, bevel=0.06)
    # square lit windows with cream frames on the sides (concept A)
    for sx in (-1, 1):
        for y in (-1.6, 0.0, 1.6):
            x0, x1 = (3.5, 3.64) if sx > 0 else (-3.64, -3.5)
            cube("WinFrame", M("framecream"), (x0, y - 0.48, 1.55), (x1, y + 0.48, 2.75), r, bevel=0.03)
            gx0, gx1 = (3.58, 3.66) if sx > 0 else (-3.66, -3.58)
            cube("WinGlass", M("winglow"), (gx0, y - 0.36, 1.67), (gx1, y + 0.36, 2.63), r, bevel=0.0)
            cube("WinBar", M("framecream"), (gx0 - 0.01 * sx, y - 0.03, 1.67), (gx1 + 0.01 * sx, y + 0.03, 2.63), r, bevel=0.0)
            cube("WinSill", M("framecream"), (x0 - 0.06 if sx < 0 else x0, y - 0.55, 1.47), (x1 + 0.06 if sx > 0 else x1, y + 0.55, 1.57), r, bevel=0.02)
    if kind == "workshop":
        # gear emblem on the gable and a copper pipe
        disc("Emblem", M("brass"), (0, 3.85, 4.5), 0.5, 0.1, "Y", r, verts=12)
        disc("EmblemHub", M("copper"), (0, 3.92, 4.5), 0.2, 0.1, "Y", r, verts=10)
        for k in range(8):
            a = 2 * math.pi * k / 8
            obox("Tooth", M("brass"), (0.58 * math.cos(a), 3.85, 4.5 + 0.58 * math.sin(a)), (0.1, 0.05, 0.1), (0, -math.degrees(a), 0), r, bevel=0.02, segs=1)
        sweep("Pipe", M("copper"), [(-3.6, -2.6, 0.2), (-3.75, -2.6, 0.2), (-3.75, -2.6, 4.6), (-3.2, -2.6, 5.2), (-3.2, -2.6, 5.8)], 0.12, r, verts=6)
        cylinder_between("PipeCap", M("brass"), (-3.2, -2.6, 5.8), (-3.2, -2.6, 6.0), 0.22, r, verts=8, r2=0.12)
        # tool rack on the back wall (flat)
        cube("Rack", M("wood3"), (-2.6, -2.92, 1.5), (1.0, -2.84, 2.6), r, bevel=0.02)
        for k, x in enumerate((-2.2, -1.5, -0.8, -0.1, 0.6)):
            cylinder_between("Tool", M(("iron", "brass", "copper")[k % 3]), (x, -2.82, 2.45), (x, -2.82, 1.7 + 0.1 * (k % 2)), 0.03, r, verts=5)
    else:
        # striped awning over the front
        rings = []
        for k in range(2):
            y = 3.64 + 0.85 * k
            z = 2.95 - 0.4 * k
            rings.append([Vector((x, y, z)) for x in [-3.4 + 6.8 * i / 10 for i in range(11)]])
        o = loft("Awning", rings, [M("cabinteal"), M("framecream")], lambda i, j: j % 2, r, closed=False)
        solidify(o, 0.05)
        # shelves with jars on the back wall (high)
        cube("Shelf", M("wooddark"), (-2.8, -2.9, 2.4), (0.6, -2.62, 2.48), r, bevel=0.02)
        for k, x in enumerate((-2.5, -2.0, -1.5, -1.0, -0.5, 0.1)):
            sphere("Jar", M(("glass", "beakdark", "green", "glass", "red", "glass")[k]), (x, -2.76, 2.64), (0.14, 0.12, 0.17), r, segs=8)
        # hanging pans on the left wall
        for k, y in enumerate((-1.6, -0.9, -0.2)):
            disc("Pan", M("copper"), (-3.12, y, 2.3), 0.26, 0.05, "X", r, verts=12)
            cylinder_between("PanHandle", M("wooddark"), (-3.12, y, 2.55), (-3.12, y, 3.0), 0.03, r, verts=5)
    # round 3: shelves, jars, herbs, lamps (rooms.py)
    import rooms
    (rooms.workshop if kind == "workshop" else rooms.galley)(r)


PARTS = {
    "helm": helm,
    "hammock": hammock,
    "archive_desk": archive_desk,
    "workbench": workbench,
    "stove": stove,
    "crows_nest": crows_nest,
    "fog_lantern": fog_lantern,
    "workshop": lambda: cabin("workshop"),
    "galley": lambda: cabin("galley"),
}
