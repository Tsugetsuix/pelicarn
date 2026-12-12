"""Helpers for Pelicarn scenery props (static, no animation).

Builds on tools/creature_art/kit.py (mat, hexc, blob, cone, cyl, box ...) and adds
low-poly shapes that suit scenery that is placed hundreds of times:

  lump()  - a jittered ico-sphere: rocks (flat shaded) or leafy puffs (smooth)
  post()  - a low-sided cylinder with optional taper
  C()     - a flat colour material by hex (cached)
  finish()- joins every mesh into ONE object named after the prop (one
            MeshInstance3D with one surface per colour in Godot), base on z=0.

Conventions: 1 unit = 1 m, z up, base centre at the origin, front faces +Y.
"""
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "creature_art"))

import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Vector, noise  # noqa: E402

import kit  # noqa: E402
from kit import blob, box, cone, cyl, hexc, mat, torus  # noqa: E402,F401

_count = [0]


def _n(base):
    _count[0] += 1
    return f"{base}_{_count[0]}"


def C(h, rough=0.8, metal=0.0, emit=0.0):
    """Flat material named after its colour, e.g. C('#3f7f3a')."""
    return mat("c_" + h.lstrip("#") + ("_e" if emit else "") + ("_m" if metal else ""), hexc(h), rough=rough, metal=metal, emit=emit)


def _shade(obj, smooth):
    for p in obj.data.polygons:
        p.use_smooth = smooth


def _place(obj, material, loc, rot, scale):
    obj.name = _n("p")
    obj.location = loc
    obj.rotation_euler = [math.radians(a) for a in rot]
    obj.scale = scale
    if material:
        obj.data.materials.append(material)
    return obj


def lump(material, loc=(0, 0, 0), size=(1, 1, 1), rot=(0, 0, 0), sub=1, jitter=0.15, seed=0,
         smooth=False, flat_bottom=None, squash_top=0.0):
    """Jittered ico-sphere. size = radii. sub 0 = 20 tris, sub 1 = 80, sub 2 = 320.
    flat_bottom: local z (-1..1) below which vertices are clamped (a flat base)."""
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub + 1, radius=1.0)
    obj = bpy.context.object
    rnd = random.Random(seed)
    off = Vector((rnd.uniform(-50, 50), rnd.uniform(-50, 50), rnd.uniform(-50, 50)))
    for v in obj.data.vertices:
        d = v.co.normalized()
        n = noise.noise(d * 1.6 + off)
        v.co = d * (1.0 + jitter * n + jitter * 0.5 * rnd.uniform(-1, 1))
        if squash_top and v.co.z > 0.3:
            v.co.z = 0.3 + (v.co.z - 0.3) * (1 - squash_top)
        if flat_bottom is not None and v.co.z < flat_bottom:
            v.co.z = flat_bottom
    _shade(obj, smooth)
    return _place(obj, material, loc, rot, size)


def puff(material, loc=(0, 0, 0), size=(1, 1, 1), seed=0, sub=2, jitter=0.08, rot=(0, 0, 0)):
    """Soft leafy/cloudy blob: smooth shaded, gently lumpy."""
    return lump(material, loc, size, rot, sub=sub, jitter=jitter, seed=seed, smooth=True)


def post(material, loc=(0, 0, 0), r=0.1, depth=1.0, r2=None, rot=(0, 0, 0), verts=8, scale=(1, 1, 1), smooth=True, cap_bevel=False):
    """Cylinder/frustum along local +Z with its base at loc."""
    r2 = r if r2 is None else r2
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r2, depth=depth)
    obj = bpy.context.object
    for v in obj.data.vertices:
        v.co.z += depth / 2
    _shade(obj, smooth)
    # Keep caps flat-looking with an edge split so smooth sides don't smear them.
    if smooth:
        m = obj.modifiers.new("es", "EDGE_SPLIT")
        m.split_angle = math.radians(50)
    return _place(obj, material, loc, rot, scale)


def spike(material, loc=(0, 0, 0), r=0.2, depth=1.0, rot=(0, 0, 0), verts=6, scale=(1, 1, 1), smooth=False, r2=0.0):
    """A cone (crystal, pine layer, reed tip)."""
    return post(material, loc, r, depth, r2=r2, rot=rot, verts=verts, scale=scale, smooth=smooth)


def slab(material, loc=(0, 0, 0), size=(0.5, 0.5, 0.5), rot=(0, 0, 0), bevel=0.15, segs=1):
    """A box; size = HALF extents; loc is the box centre. Soft bevel (1 segment keeps it light)."""
    bpy.ops.mesh.primitive_cube_add(size=2.0)
    obj = bpy.context.object
    _place(obj, material, loc, rot, size)
    if bevel > 0:
        m = obj.modifiers.new("bevel", "BEVEL")
        m.width = bevel
        m.segments = segs
        m.affect = "EDGES"
        m.limit_method = "NONE"
    # Apply the scale first so the bevel is even on long boards.
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0:
        m.width = bevel * min(size)
    _shade(obj, False)
    return obj


def ring(material, loc=(0, 0, 0), major=0.5, minor=0.05, rot=(0, 0, 0), scale=(1, 1, 1), seg=16, mseg=6):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=seg, minor_segments=mseg)
    obj = bpy.context.object
    _shade(obj, True)
    return _place(obj, material, loc, rot, scale)


def leaf(material, loc, length=1.0, width=0.3, yaw=0.0, droop=20.0, thick=0.04, segs=4, curl=0.0, pitch=0.0):
    """A flat drooping leaf/frond made of a bent strip, root at loc pointing along yaw."""
    bm = bmesh.new()
    rows = []
    for i in range(segs + 1):
        t = i / segs
        w = width * math.sin(math.pi * min(1.0, t * 0.85 + 0.12))
        x = length * t
        z = -math.sin(math.radians(droop)) * length * t * t
        rows.append([bm.verts.new((x, -w, z + curl * w)), bm.verts.new((x, 0, z + thick)),
                     bm.verts.new((x, w, z + curl * w)), bm.verts.new((x, 0, z - thick * 0.5))])
    for i in range(segs):
        a, b = rows[i], rows[i + 1]
        bm.faces.new((a[0], b[0], b[1], a[1]))
        bm.faces.new((a[1], b[1], b[2], a[2]))
        bm.faces.new((a[3], b[3], b[0], a[0]))
        bm.faces.new((a[2], b[2], b[3], a[3]))
    me = bpy.data.meshes.new(_n("leaf"))
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(me.name, me)
    bpy.context.scene.collection.objects.link(obj)
    _shade(obj, False)
    return _place(obj, material, loc, (0, -pitch, yaw), (1, 1, 1))


def disc(material, loc=(0, 0, 0), r=0.5, depth=0.04, verts=10, scale=(1, 1, 1), rot=(0, 0, 0)):
    return post(material, loc, r, depth, verts=verts, scale=scale, rot=rot, smooth=False)


def ring_of(n, radius, start=0.0):
    for i in range(n):
        a = start + 2 * math.pi * i / n
        yield i, a, math.cos(a) * radius, math.sin(a) * radius


def finish(name):
    """Apply modifiers, join every mesh into one object named `name`, base at z=0."""
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    obj.name = name
    obj.data.name = name
    for o in [o for o in bpy.data.objects if o.type != "MESH"]:
        bpy.data.objects.remove(o)
    # Merge duplicate materials (same name) and drop unused slots.
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=0.0005)
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.data.update()
    xs = [v.co.x for v in obj.data.vertices]
    ys = [v.co.y for v in obj.data.vertices]
    zs = [v.co.z for v in obj.data.vertices]
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    return {"w": max(xs) - min(xs), "d": max(ys) - min(ys), "h": max(zs), "below": min(zs), "tris": tris}


def export(path):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        export_apply=True,
        export_animations=False,
        export_yup=True,
        export_lights=False,
        export_cameras=False,
    )
