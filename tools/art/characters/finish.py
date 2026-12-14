"""Post steps for the grounded characters: vertex paint + baked ambient
occlusion into a colour attribute, box-projected UVs for detail textures,
export with vertex colours."""
import math
import random

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import rig

UV_SCALE = 1.0 / 0.15  # one UV unit = 15 cm (detail textures tile at that size)


def _apply(obj):
    for o in bpy.context.selected_objects:
        o.select_set(False)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    mw = obj.matrix_world.copy()
    obj.parent = None
    obj.matrix_world = mw
    for m in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


def paint_parts(paint):
    """Give every registered part a 'Col' attribute (white or painted)."""
    for obj, group, w in rig._parts:
        _apply(obj)
        me = obj.data
        attr = me.color_attributes.get("Col") or me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        fn = paint.get(obj.name)
        cols = []
        for v in me.vertices:
            if fn:
                r, g, b = fn(v.co, v.normal)
            else:
                r = g = b = 1.0
            cols += [r, g, b, 1.0]
        attr.data.foreach_set("color", cols)
        me.color_attributes.active_color = attr


def _hemi(n, k):
    """k cosine-weighted directions around normal n."""
    out = []
    t = n.orthogonal().normalized()
    b = n.cross(t)
    for i in range(k):
        u = (i + 0.5) / k
        r = math.sqrt(u)
        a = 2.39996 * i + random.random() * 0.3
        out.append((t * (r * math.cos(a)) + b * (r * math.sin(a)) + n * math.sqrt(max(0.0, 1 - u))).normalized())
    return out


## How much of the baked AO skin keeps (1 = all of it).
SKIN_AO = 0.5


def bake_ao(meshes, occluders, rays=20, dist=0.18, strength=0.75):
    """Multiply 'Col' by ambient occlusion from rays against `occluders`."""
    random.seed(4)
    verts, polys = [], []
    for o in occluders:
        base = len(verts)
        mw = o.matrix_world
        verts += [mw @ v.co for v in o.data.vertices]
        polys += [[base + i for i in p.vertices] for p in o.data.polygons]
    tree = BVHTree.FromPolygons(verts, polys, epsilon=0.0)
    for o in meshes:
        me = o.data
        attr = me.color_attributes["Col"]
        cols = [0.0] * (len(me.vertices) * 4)
        attr.data.foreach_get("color", cols)
        mw = o.matrix_world
        aos = [1.0] * len(me.vertices)
        for v in me.vertices:
            n = (mw.to_3x3() @ v.normal).normalized()
            p = mw @ v.co + n * 0.0015
            hit = 0.0
            for d in _hemi(n, rays):
                loc, _n, _i, dd = tree.ray_cast(p, d, dist)
                if loc is not None:
                    hit += 1.0 - (dd / dist) ** 2 * 0.6
            aos[v.index] = 1.0 - strength * hit / rays
        # Smooth the AO over neighbours: per-vertex noise on a decimated mesh
        # otherwise shows up as triangle-shaped light/dark patches.
        nb = [[] for _ in me.vertices]
        for e in me.edges:
            a, b = e.vertices
            nb[a].append(b)
            nb[b].append(a)
        for _ in range(3):
            aos = [0.5 * aos[i] + 0.5 * (sum(aos[j] for j in nb[i]) / len(nb[i]) if nb[i] else aos[i])
                   for i in range(len(aos))]
        # Round 6: skin takes only part of it. The sharper faces have deep creases
        # (nose, sockets, under the cheekbones) and full AO made them look gaunt.
        soft = set()
        for poly in me.polygons:
            mt = me.materials[poly.material_index] if poly.material_index < len(me.materials) else None
            if mt and ("skin" in mt.name or "nose" in mt.name):
                soft.update(poly.vertices)
        for i in soft:
            aos[i] = 1.0 - (1.0 - aos[i]) * SKIN_AO
        for i, ao in enumerate(aos):
            cols[i * 4] *= ao
            cols[i * 4 + 1] *= ao
            cols[i * 4 + 2] *= ao
        attr.data.foreach_set("color", cols)


def box_uv(o):
    me = o.data
    uv = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap")
    me.uv_layers.active = uv
    for p in me.polygons:
        n = p.normal
        ax = max(range(3), key=lambda a: abs(n[a]))
        for li in p.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            if ax == 0:
                u, v = co.y * math.copysign(1, n.x), co.z
            elif ax == 1:
                u, v = -co.x * math.copysign(1, n.y), co.z
            else:
                u, v = co.x, co.y * math.copysign(1, n.z)
            uv.data[li].uv = (u * UV_SCALE, v * UV_SCALE)


def finish(paint, ao=True):
    """Call after rig.Rig(...).bind() returned {group: mesh}."""
    pass


def export(path):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        export_apply=False,
        export_skins=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_force_sampling=True,
        export_optimize_animation_size=False,
        export_def_bones=False,
        export_frame_range=False,
        export_yup=True,
        export_lights=False,
        export_cameras=False,
        export_vertex_color="ACTIVE",
        export_all_vertex_colors=False,
        export_active_vertex_color_when_no_material=True,
    )


def tri_count(objs):
    n = 0
    for o in objs:
        o.data.calc_loop_triangles()
        n += len(o.data.loop_triangles)
    return n


def apply_ao(groups):
    body = groups.get("Body")
    for name, o in groups.items():
        occ = [body] if name == "Body" else [body, o]
        bake_ao([o], [x for x in occ if x is not None])
    for o in groups.values():
        box_uv(o)


__all__ = ["paint_parts", "apply_ao", "export", "tri_count", "Vector"]
