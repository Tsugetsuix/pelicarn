"""Glass greenhouse over a care pen (concept A, Romke 2026-12-13).

Visual only (no colliders): it stands just outside the pen's fences
(enclosure.tscn: fences at x +-5, back z +5, gate gap x -2..2 at the front,
Godot z -5). Local Blender coords: X +-5.4, Y +-5.3 (front/gate at +Y), Z up
from the deck. Teal-painted iron ribs, thin brass purlins, pale glass, a
doorway over the gate, a ridge vent and two hanging planters.
"""
import math

from mathutils import Vector

import kit
from shipkit import M, cube, cylinder_between, loft, mesh_obj, pivot, sphere, spheres, sweep

W = 5.4        # half width at the ribs
WALL = 2.1     # height where the walls start to curve
RISE = 2.5     # extra height of the arch above WALL (apex = 4.6)
L = 5.3        # half length (y)
DOOR_W = 1.9   # half width of the doorway over the gate
DOOR_H = 3.15
N_ARCH = 14


def glass_mat():
    """Pale see-through glass (alpha blended in the GLB)."""
    m = kit.mat("ship_greenhouse_glass", (0.70, 0.86, 0.84), rough=0.06)
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Alpha"].default_value = 0.2
    for attr, val in (("surface_render_method", "BLENDED"), ("blend_method", "BLEND")):
        if hasattr(m, attr):
            try:
                setattr(m, attr, val)
            except (TypeError, ValueError):
                pass
    if hasattr(m, "use_backface_culling"):
        m.use_backface_culling = False
    return m


def profile():
    """Cross-section from the left foot over the top to the right foot."""
    pts = [Vector((-W, 0, 0.0)), Vector((-W, 0, WALL * 0.5))]
    for k in range(N_ARCH + 1):
        a = math.pi - math.pi * k / N_ARCH
        pts.append(Vector((W * math.cos(a), 0, WALL + RISE * math.sin(a))))
    pts += [Vector((W, 0, WALL * 0.5)), Vector((W, 0, 0.0))]
    return pts


def arch_x(z):
    """Half width of the arch at height z."""
    if z <= WALL:
        return W
    return W * math.cos(math.asin(min(1.0, (z - WALL) / RISE)))


def greenhouse():
    r = pivot("Greenhouse")
    glass = glass_mat()
    prof = profile()
    # glass skin
    rings = [[p + Vector((0, y, 0)) for p in prof] for y in (-L, L)]
    loft("GlassRoof", rings, [glass], None, r, closed=False)
    # back gable: full glass
    back = [p + Vector((0, -L, 0)) for p in prof[1:-1]]
    mesh_obj("GlassBack", back, [tuple(range(len(back)))], [glass], None, r, smooth=False)
    # front gable around the doorway: two side panels and the top
    xs = arch_x(DOOR_H)
    for sx in (-1, 1):
        pts = [Vector((sx * DOOR_W, L, 0)), Vector((sx * W, L, 0)), Vector((sx * W, L, WALL)),
               Vector((sx * xs, L, DOOR_H)), Vector((sx * DOOR_W, L, DOOR_H))]
        if sx > 0:
            pts.reverse()
        mesh_obj("GlassFront", pts, [tuple(range(len(pts)))], [glass], None, r, smooth=False)
    top = [Vector((-xs, L, DOOR_H))]
    for k in range(N_ARCH + 1):
        a = math.pi - math.pi * k / N_ARCH
        z = WALL + RISE * math.sin(a)
        if z > DOOR_H:
            top.append(Vector((W * math.cos(a), L, z)))
    top.append(Vector((xs, L, DOOR_H)))
    mesh_obj("GlassTop", top, [tuple(range(len(top)))], [glass], None, r, smooth=False)

    # ribs (painted iron), with brass feet
    for y in (-L, -L / 2, 0.0, L / 2, L):
        sweep("Rib", M("roofteal"), [p + Vector((0, y, 0)) for p in prof], 0.09, r, verts=6)
        for sx in (-1, 1):
            cube("RibFoot", M("brass"), (sx * W - 0.16, y - 0.16, 0.0), (sx * W + 0.16, y + 0.16, 0.22), r, bevel=0.03)
    # purlins along the length
    for k in (0, 3, 6, 8, 11, 14):
        a = math.pi - math.pi * k / N_ARCH
        p = Vector((W * math.cos(a), 0, WALL + RISE * math.sin(a)))
        cylinder_between("Purlin", M("brass"), p + Vector((0, -L, 0)), p + Vector((0, L, 0)), 0.04, r, verts=5)
    for sx in (-1, 1):
        for z in (0.75, 1.5):
            cylinder_between("Rail", M("roofteal"), (sx * W, -L, z), (sx * W, L, z), 0.05, r, verts=5)
        # glazing bars on the end walls
        for x in (2.6, 4.0):
            zt = WALL + RISE * math.sin(math.acos(min(1.0, x / W)))
            cylinder_between("BackBar", M("roofteal"), (sx * x, -L, 0), (sx * x, -L, zt), 0.04, r, verts=5)
            if x > DOOR_W:
                cylinder_between("FrontBar", M("roofteal"), (sx * x, L, 0), (sx * x, L, min(zt, DOOR_H) if x < xs else zt), 0.04, r, verts=5)
    # doorway frame over the gate
    for sx in (-1, 1):
        cube("DoorPost", M("framecream"), (sx * DOOR_W - 0.1, L - 0.1, 0.0), (sx * DOOR_W + 0.1, L + 0.1, DOOR_H), r, bevel=0.03)
    cube("DoorLintel", M("framecream"), (-DOOR_W - 0.12, L - 0.12, DOOR_H - 0.05), (DOOR_W + 0.12, L + 0.12, DOOR_H + 0.18), r, bevel=0.03)
    cube("DoorSign", M("wooddark"), (-0.9, L + 0.12, DOOR_H + 0.25), (0.9, L + 0.18, DOOR_H + 0.75), r, bevel=0.04)
    spheres("SignNails", M("brass"), [(x, L + 0.2, z) for x in (-0.75, 0.75) for z in (DOOR_H + 0.35, DOOR_H + 0.65)], 0.04, r)
    # ridge vent and finials
    top_z = WALL + RISE
    cube("Vent", M("roofteal2"), (-0.45, -L + 0.4, top_z - 0.05), (0.45, L - 0.4, top_z + 0.28), r, bevel=0.06)
    cube("VentCap", M("brass"), (-0.55, -L + 0.3, top_z + 0.25), (0.55, L - 0.3, top_z + 0.34), r, bevel=0.03)
    for y in (-L, L):
        cylinder_between("Finial", M("brass"), (0, y, top_z), (0, y, top_z + 0.7), 0.05, r, verts=6)
        sphere("FinialBall", M("brass"), (0, y, top_z + 0.75), 0.14, r, segs=10)
    # two hanging planters inside, high up
    for x in (-2.8, 2.8):
        z0 = WALL + RISE * math.sin(math.acos(abs(x) / W)) - 0.05
        cylinder_between("PlanterChain", M("brass"), (x, 0, z0), (x, 0, 3.25), 0.02, r, verts=4)
        cylinder_between("Planter", M("terracotta"), (x, 0, 2.85), (x, 0, 3.25), 0.3, r, verts=10, r2=0.22)
        for k in range(5):
            a = 2 * math.pi * k / 5
            sphere("Leaves", M("leaf" if k % 2 else "leafdark"), (x + 0.25 * math.cos(a), 0.25 * math.sin(a), 3.2 - 0.25 * (k % 2)),
                   (0.22, 0.22, 0.32), r, segs=8)
    return r


PARTS = {"greenhouse": greenhouse}
