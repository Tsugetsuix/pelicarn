"""Helpers for building the Pelicarn airship in Blender (bpy as a module).

Coordinates: everything here is written in Blender space, metres:
  X = ship's right (same as Godot x), Y = towards the bow (= Godot -z), Z = up (= Godot y).
Use B(gx, gy, gz) to convert a position given in Godot ship coordinates.
Flat colours only, soft bevels, chunky shapes.
"""
import math
import os
import sys

import bpy  # noqa: F401  (must come before bmesh)
import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "creature_art"))
import kit  # noqa: E402  (mat, hexc, pivot, Anim, animate, export, reset)

from kit import hexc, pivot  # noqa: E402,F401


def B(gx, gy, gz):
    """Godot ship-local position -> Blender position."""
    return Vector((gx, -gz, gy))


# --- Palette -----------------------------------------------------------------

def M(name):
    """Named palette material."""
    p = PALETTE[name]
    return kit.mat("ship_" + name, hexc(p[0]), rough=p[1], metal=p[2], emit=p[3] if len(p) > 3 else 0.0)


PALETTE = {
    "wood": ("#d29454", 0.7, 0.0),        # honey wood
    "wood2": ("#c07e44", 0.72, 0.0),      # alternate plank
    "wood3": ("#e0a868", 0.7, 0.0),       # light plank
    "wooddark": ("#7e4a2a", 0.75, 0.0),   # beams, ribs
    "brass": ("#e7b54a", 0.32, 0.85),
    "copper": ("#cf6f3e", 0.38, 0.8),
    "iron": ("#3b3a40", 0.5, 0.6),
    "teal": ("#2c8f8c", 0.55, 0.0),
    "tealdark": ("#1f6b6b", 0.6, 0.0),
    "red": ("#d6493d", 0.6, 0.0),
    "cream": ("#f5ead0", 0.85, 0.0),
    "canvas": ("#efe0bd", 0.9, 0.0),
    "feather": ("#fbf6ea", 0.8, 0.0),
    "feather2": ("#efe6d2", 0.85, 0.0),
    "crest": ("#f6dc8c", 0.8, 0.0),
    "beak": ("#f9b13a", 0.5, 0.0),
    "beakdark": ("#ef8a2c", 0.55, 0.0),
    "pouch": ("#f2954a", 0.6, 0.0),
    "nail": ("#e0582e", 0.5, 0.0),
    "palate": ("#f0a08c", 0.7, 0.0),
    "glass": ("#a8e2e6", 0.1, 0.1, 0.6),
    "glow": ("#ffd27a", 0.4, 0.0, 3.0),
    "black": ("#17151b", 0.12, 0.0),
    "white": ("#ffffff", 0.3, 0.0, 0.6),
    "iris": ("#f2d35a", 0.3, 0.0),
    "rope": ("#c9b183", 0.95, 0.0),
    "book": ("#7a2f2f", 0.7, 0.0),
    "paper": ("#fbf3dc", 0.9, 0.0),
    "green": ("#5a8f3c", 0.8, 0.0),
    # round 2
    "winglow": ("#ffc96b", 0.3, 0.0, 2.2),   # lit windows / portholes (warm, glows at night)
    "lampglow": ("#ffe2a0", 0.3, 0.0, 2.6),  # lantern flames
    "blush": ("#ff8f9c", 0.7, 0.0),
    "lash": ("#2a2230", 0.5, 0.0),
    "browfeather": ("#e9cf8f", 0.8, 0.0),
    "mint": ("#9fdcc0", 0.7, 0.0),
    "mintdark": ("#5fb79a", 0.7, 0.0),
    "whitewall": ("#f6f4ec", 0.8, 0.0),
    "crossred": ("#e2464a", 0.55, 0.0),
    "navy": ("#2a3f6e", 0.7, 0.0),
    "navydark": ("#1d2c4f", 0.7, 0.0),
    "gold": ("#f2c34e", 0.3, 0.9),
    "leaf": ("#6fb547", 0.8, 0.0),
    "leafdark": ("#4a8a35", 0.8, 0.0),
    "soil": ("#5b3b26", 0.95, 0.0),
    "terracotta": ("#d0704a", 0.8, 0.0),
    "flowerpink": ("#ff8fb4", 0.7, 0.0),
    "floweryellow": ("#ffd84a", 0.7, 0.0),
    "tomato": ("#e8453a", 0.5, 0.0),
    "hay": ("#e8c766", 0.95, 0.0),
    "sky": ("#7fc6e8", 0.6, 0.0),
    "lilac": ("#b49ae0", 0.7, 0.0),
    "seam": ("#9e2f2c", 0.6, 0.0),
    "sea": ("#5fb4d8", 0.8, 0.0),
    "land": ("#9ccf6a", 0.8, 0.0),
    # round 3 (cosy interiors, cosy.py): tinted glass stays glossy (LookToonify keeps roughness < 0.2)
    "jaramber": ("#e8a23e", 0.12, 0.0),
    "jargreen": ("#86c27e", 0.12, 0.0),
    "jarblue": ("#74b6dc", 0.12, 0.0),
    "jarrose": ("#e892a6", 0.12, 0.0),
    "jarclear": ("#d6eee8", 0.12, 0.0),
    "cork": ("#b98a5a", 0.9, 0.0),
    "herb": ("#7fa851", 0.9, 0.0),
    "herbdry": ("#b3a25c", 0.9, 0.0),
    "lavender": ("#9a85cc", 0.85, 0.0),
    "plum": ("#7b4a7f", 0.85, 0.0),
    "leather": ("#9a5134", 0.65, 0.0),
    "bread": ("#d99a52", 0.9, 0.0),
    "blueprint": ("#3f6fa8", 0.85, 0.0),
    "carrot": ("#f08a3a", 0.8, 0.0),
    # concept A ship (2026-12-13): warmer canvas, darker hull wood, dark wing tips
    "envcanvas": ("#ecdcb8", 0.9, 0.0),
    "envcanvas2": ("#dcc59c", 0.9, 0.0),
    "featherdark": ("#3b3633", 0.8, 0.0),
    "hullwood": ("#ad6d3d", 0.72, 0.0),
    "hullwood2": ("#9c5f33", 0.74, 0.0),
    "beakA": ("#f0c27c", 0.5, 0.0),
    "beakA2": ("#d99a55", 0.55, 0.0),
    "beaktipA": ("#e0784a", 0.5, 0.0),
    "pouchA": ("#e7a07a", 0.6, 0.0),
    "cabinteal": ("#2f716d", 0.7, 0.0),
    "cabinteal2": ("#28625f", 0.72, 0.0),
    "roofteal": ("#21484c", 0.65, 0.0),
    "roofteal2": ("#2a565a", 0.65, 0.0),
    "framecream": ("#efe3c6", 0.75, 0.0),
}


# --- Mesh building -------------------------------------------------------------

def link(obj, parent=None):
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = parent
    return obj


def mesh_obj(name, verts, faces, mats, face_mats=None, parent=None, smooth=True, loc=(0, 0, 0)):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.validate()
    for m in mats:
        me.materials.append(m)
    if face_mats is not None:
        for p, mi in zip(me.polygons, face_mats):
            p.material_index = mi
    for p in me.polygons:
        p.use_smooth = smooth
    obj = bpy.data.objects.new(name, me)
    obj.location = loc
    return link(obj, parent)


def loft(name, rings, mats, mat_fn=None, parent=None, closed=True, cap_start=False, cap_end=False, smooth=True, flip=False):
    """rings: list of point lists (same length). mat_fn(i, j) -> material index for
    the quad between ring i..i+1 and point j..j+1."""
    n = len(rings[0])
    verts = [p for r in rings for p in r]
    faces, fm = [], []
    segs = n if closed else n - 1
    for i in range(len(rings) - 1):
        for j in range(segs):
            a = i * n + j
            b = i * n + (j + 1) % n
            c = (i + 1) * n + (j + 1) % n
            d = (i + 1) * n + j
            faces.append((a, b, c, d))
            fm.append(mat_fn(i, j) if mat_fn else 0)
    if cap_start:
        faces.append(tuple(reversed(range(n))))
        fm.append(mat_fn(-1, 0) if mat_fn else 0)
    if cap_end:
        base = (len(rings) - 1) * n
        faces.append(tuple(base + j for j in range(n)))
        fm.append(mat_fn(len(rings), 0) if mat_fn else 0)
    if flip:
        faces = [tuple(reversed(f)) for f in faces]
    obj = mesh_obj(name, verts, faces, mats, fm, parent, smooth)
    return obj


def cube(name, material, lo, hi, parent=None, bevel=0.04, segs=2):
    """Axis-aligned box from corner lo to corner hi (Blender coords, in the
    parent's space), with an absolute bevel width."""
    lo, hi = Vector(lo), Vector(hi)
    c = (lo + hi) / 2
    h = (hi - lo) / 2
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=2.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * h.x, v.co.y * h.y, v.co.z * h.z))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material)
    obj = bpy.data.objects.new(name, me)
    obj.location = c
    link(obj, parent)
    if bevel > 0:
        m = obj.modifiers.new("bevel", "BEVEL")
        m.width = min(bevel, min(h) * 0.9)
        m.segments = segs
        m.limit_method = "ANGLE"
        for p in obj.data.polygons:
            p.use_smooth = False
    return obj


def obox(name, material, center, half, rot=(0, 0, 0), parent=None, bevel=0.04, segs=2):
    """Box centred at center with half extents, rotated (degrees, XYZ)."""
    obj = cube(name, material, (-half[0], -half[1], -half[2]), half, parent, bevel, segs)
    obj.location = center
    obj.rotation_euler = [math.radians(a) for a in rot]
    return obj


def cylinder_between(name, material, p1, p2, r, parent=None, verts=8, r2=None, smooth=True, cap=True):
    p1, p2 = Vector(p1), Vector(p2)
    d = p2 - p1
    L = d.length
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=cap, cap_tris=False, segments=verts, radius1=r,
                          radius2=r if r2 is None else r2, depth=L)
    for v in bm.verts:
        v.co.z += L / 2
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material)
    for p in me.polygons:
        p.use_smooth = smooth
    obj = bpy.data.objects.new(name, me)
    obj.location = p1
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized())
    return link(obj, parent)


def sphere(name, material, center, radius, parent=None, segs=16, rings=None, scale=(1, 1, 1)):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings or max(6, segs // 2), radius=1.0)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material)
    for p in me.polygons:
        p.use_smooth = True
    obj = bpy.data.objects.new(name, me)
    obj.location = center
    r = radius if isinstance(radius, (tuple, list)) else (radius, radius, radius)
    obj.scale = (r[0] * scale[0], r[1] * scale[1], r[2] * scale[2])
    return link(obj, parent)


def ring(name, material, center, major, minor, axis="X", parent=None, seg=24, mseg=8, scale=(1, 1, 1)):
    """A torus whose hole points along axis ('X', 'Y' or 'Z'). scale stretches
    the major radius only (elliptical ring, constant tube thickness)."""
    verts, faces = [], []
    for i in range(seg):
        a = 2 * math.pi * i / seg
        for j in range(mseg):
            b = 2 * math.pi * j / mseg
            ca, sa = math.cos(a), math.sin(a)
            # normal of the ellipse in the ring plane
            n = Vector((ca / max(scale[0], 1e-6), sa / max(scale[1], 1e-6), 0)).normalized()
            p = Vector((major * scale[0] * ca, major * scale[1] * sa, 0))
            p = p + n * (minor * math.cos(b)) + Vector((0, 0, minor * math.sin(b)))
            verts.append(tuple(p))
    for i in range(seg):
        for j in range(mseg):
            a = i * mseg + j
            b = i * mseg + (j + 1) % mseg
            c = ((i + 1) % seg) * mseg + (j + 1) % mseg
            d = ((i + 1) % seg) * mseg + j
            faces.append((a, b, c, d))
    obj = mesh_obj(name, verts, faces, [material], None, parent, True, center)
    rot = {"X": (0, math.pi / 2, 0), "Y": (math.pi / 2, 0, 0), "Z": (0, 0, 0)}[axis]
    obj.rotation_euler = rot
    return obj


def disc(name, material, center, r, depth, axis="X", parent=None, verts=16):
    """A short cylinder centred at center, axis along X/Y/Z."""
    c = Vector(center)
    d = Vector({"X": (1, 0, 0), "Y": (0, 1, 0), "Z": (0, 0, 1)}[axis]) * depth / 2
    return cylinder_between(name, material, c - d, c + d, r, parent, verts)


def superellipsoid(name, material, center, half, e=0.5, segs=32, rings=20, parent=None):
    """|x/a|^(2/e) + ... = 1 : e=1 sphere, e=0.5 rounded box."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    for v in bm.verts:
        co = v.co.normalized()
        v.co = Vector(tuple(math.copysign(abs(c) ** e, c) * h for c, h in zip(co, half)))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material)
    for p in me.polygons:
        p.use_smooth = True
    obj = bpy.data.objects.new(name, me)
    obj.location = center
    return link(obj, parent)


def boolean(obj, cutter, op="DIFFERENCE"):
    """Apply a boolean with cutter on obj, then delete the cutter."""
    m = obj.modifiers.new("bool", "BOOLEAN")
    m.operation = op
    m.object = cutter
    m.solver = "EXACT"
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.data.objects.remove(cutter, do_unlink=True)


def cutter_box(lo, hi):
    me = bpy.data.meshes.new("cut")
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    lo, hi = Vector(lo), Vector(hi)
    for v in bm.verts:
        v.co = Vector(((lo.x + hi.x) / 2 + v.co.x * (hi.x - lo.x), (lo.y + hi.y) / 2 + v.co.y * (hi.y - lo.y),
                       (lo.z + hi.z) / 2 + v.co.z * (hi.z - lo.z)))
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("cut", me)
    return link(obj)


def solidify(obj, t=0.05):
    m = obj.modifiers.new("solid", "SOLIDIFY")
    m.thickness = t
    m.offset = 0
    return obj


def spheres(name, material, centers, r, parent=None, segs=5, rings=3):
    """Many small spheres (rivets) in one mesh."""
    bm = bmesh.new()
    for c in centers:
        ret = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=r)
        bmesh.ops.translate(bm, vec=Vector(c), verts=ret["verts"])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material)
    for p in me.polygons:
        p.use_smooth = True
    return link(bpy.data.objects.new(name, me), parent)


def sweep(name, material, path, radius, parent=None, verts=8, closed=False):
    """A tube along a polyline (rope, pipe, rail)."""
    path = [Vector(p) for p in path]
    rings = []
    for i, p in enumerate(path):
        if i == 0:
            t = path[1] - path[0]
        elif i == len(path) - 1:
            t = path[-1] - path[-2]
        else:
            t = path[i + 1] - path[i - 1]
        t.normalize()
        up = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
        n1 = t.cross(up).normalized()
        n2 = t.cross(n1).normalized()
        r = radius(i) if callable(radius) else radius
        rings.append([p + (n1 * math.cos(2 * math.pi * k / verts) + n2 * math.sin(2 * math.pi * k / verts)) * r
                      for k in range(verts)])
    return loft(name, rings, [material], None, parent, True, cap_start=True, cap_end=True)


# --- Finishing ---------------------------------------------------------------

def bake_and_join(keep_separate=()):
    """Apply modifiers on all meshes, then join meshes that share a parent so the
    GLB has few nodes. Objects whose name is in keep_separate stay alone."""
    bpy.ops.object.select_all(action="DESELECT")
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in meshes:
        if o.modifiers:
            bpy.context.view_layer.objects.active = o
            for m in list(o.modifiers):
                bpy.ops.object.modifier_apply(modifier=m.name)
    groups = {}
    for o in meshes:
        if o.name in keep_separate or "colonly" in o.name:
            continue
        groups.setdefault(o.parent.name if o.parent else "", []).append(o)
    for key, objs in groups.items():
        if len(objs) < 2:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.object.join()
        objs[0].name = (key or "Mesh") + "_mesh"


def linearize_actions():
    for a in bpy.data.actions:
        try:
            curves = a.fcurves
        except AttributeError:
            curves = [fc for layer in a.layers for strip in layer.strips
                      for bag in strip.channelbags for fc in bag.fcurves]
        for fc in curves:
            for k in fc.keyframe_points:
                k.interpolation = "LINEAR"


def tri_count():
    n = 0
    dg = bpy.context.evaluated_depsgraph_get()
    for o in bpy.data.objects:
        if o.type == "MESH":
            me = o.evaluated_get(dg).to_mesh()
            n += sum(len(p.vertices) - 2 for p in me.polygons)
    return n
