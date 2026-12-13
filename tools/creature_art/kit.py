"""Shared helpers for building Pelicarn creatures in Blender from a script.

Style: bright, chunky, rounded shapes with flat colours (no textures), big
friendly eyes. Every creature is a tree of "pivot" empties with smooth meshes
under them; animations move the pivots (rigid parts, no skinning), which keeps
models light and easy to generate.

Conventions (so every creature drops into the game the same way):
  - 1 Blender unit = 1 metre. Feet / belly rest on z = 0.
  - The creature faces +Y in Blender, which becomes -Z (Godot "forward").
  - Animations: "idle", "walk", "sleep" (always), plus optional "fly", made
    in creatures/<id>.py. clips.py then adds the behaviour clips the loose
    creature AI uses: "hide" and "eat" (all), "hop", "swim" (some).
    Each is a seamless loop of LOOP frames at 24 fps.

Run a creature script with:  python -I tools/creature_art/build.py <id> [...]
"""

import math

import bpy
from mathutils import Vector

FPS = 24
LOOP = 48  # frames per loop: 2 seconds

_materials = {}
_clips = []  # every Anim made since reset(), so clips.py can reuse their poses


# --- Scene -------------------------------------------------------------------

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _materials.clear()
    _clips.clear()
    scene = bpy.context.scene
    scene.render.fps = FPS
    scene.frame_start = 0
    scene.frame_end = LOOP


def mat(name, rgb, rough=0.65, metal=0.0, emit=0.0):
    """A flat-coloured material; reused by name."""
    if name in _materials:
        return _materials[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit > 0:
        b.inputs["Emission Color"].default_value = (*rgb, 1.0)
        b.inputs["Emission Strength"].default_value = emit
    _materials[name] = m
    return m


def hexc(h):
    """'#ff8800' -> linear rgb tuple (Blender wants linear colour)."""
    h = h.lstrip("#")
    srgb = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in srgb)


def pivot(name, loc=(0, 0, 0), parent=None, rot=(0, 0, 0)):
    """An empty that parts hang from and animations move."""
    e = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(e)
    e.empty_display_size = 0.03
    e.parent = parent
    e.location = loc
    e.rotation_mode = "XYZ"
    e.rotation_euler = [math.radians(a) for a in rot]
    return e


def _finish(obj, name, material, parent, loc, rot, scale, smooth=True, subdiv=0):
    obj.name = name
    obj.data.name = name
    obj.parent = parent
    obj.location = loc
    obj.rotation_euler = [math.radians(a) for a in rot]
    obj.scale = scale
    if material:
        obj.data.materials.append(material)
    if subdiv:
        mod = obj.modifiers.new("sub", "SUBSURF")
        mod.levels = subdiv
        mod.render_levels = subdiv
    if smooth:
        for p in obj.data.polygons:
            p.use_smooth = True
    return obj


def blob(name, material, parent=None, loc=(0, 0, 0), size=(0.1, 0.1, 0.1), rot=(0, 0, 0), segs=32):
    """A smooth ellipsoid; size is the radius along x, y, z."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=max(8, segs // 2), radius=1.0)
    return _finish(bpy.context.object, name, material, parent, loc, rot, size)


def cone(name, material, parent=None, loc=(0, 0, 0), r1=0.05, r2=0.0, depth=0.1, rot=(0, 0, 0), verts=14, scale=(1, 1, 1), smooth=True):
    """A cone along local +Z, base centred at loc (not the middle)."""
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=depth)
    obj = bpy.context.object
    # Move the origin to the base so rotating swings the tip.
    for v in obj.data.vertices:
        v.co.z += depth / 2
    return _finish(obj, name, material, parent, loc, rot, scale, smooth=smooth)


def cyl(name, material, parent=None, loc=(0, 0, 0), r=0.05, depth=0.1, rot=(0, 0, 0), verts=14, scale=(1, 1, 1)):
    """A cylinder along local +Z, base at loc."""
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth)
    obj = bpy.context.object
    for v in obj.data.vertices:
        v.co.z += depth / 2
    return _finish(obj, name, material, parent, loc, rot, scale)


def box(name, material, parent=None, loc=(0, 0, 0), size=(0.1, 0.1, 0.1), rot=(0, 0, 0), bevel=0.3):
    """A rounded box; size is the half extent; bevel is a fraction of the smallest side."""
    bpy.ops.mesh.primitive_cube_add(size=2.0)
    obj = _finish(bpy.context.object, name, material, parent, loc, rot, size, smooth=True)
    if bevel > 0:
        m = obj.modifiers.new("bevel", "BEVEL")
        m.width = bevel
        m.segments = 3
        m.affect = "EDGES"
    return obj


def torus(name, material, parent=None, loc=(0, 0, 0), major=0.1, minor=0.03, rot=(0, 0, 0), scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=24, minor_segments=10)
    return _finish(bpy.context.object, name, material, parent, loc, rot, scale)


def eye(name, parent, loc, r=0.03, look=(0, 1, 0), lid_mat=None):
    """A glossy black eye with a white glint. Returns the eye pivot (scale z to blink)."""
    p = pivot(name, loc, parent)
    black = mat("eye_black", hexc("#141218"), rough=0.15)
    white = mat("eye_glint", hexc("#ffffff"), rough=0.3, emit=0.4)
    blob(name + "_ball", black, p, size=(r, r, r), segs=16)
    d = Vector(look).normalized()
    glint = d * (r * 0.75) + Vector((0.0, 0.0, r * 0.45))
    blob(name + "_glint", white, p, loc=tuple(glint), size=(r * 0.3, r * 0.3, r * 0.3), segs=10)
    return p


SIDES = (("L", 1), ("R", -1))  # loop "for side, sx in SIDES" for left/right parts


# --- Animation ---------------------------------------------------------------

class Anim:
    """Collects keyframes for one clip, then stores them as NLA tracks named
    after the clip so the glTF exporter writes one animation per clip.

    Usage:
        a = Anim("walk")
        a.rot(leg_l, lambda t: (math.sin(t) * 30, 0, 0))   # t in 0..2*pi
        a.loc(body, lambda t: (0, 0, abs(math.sin(t)) * 0.01))
        a.done()
    Functions receive t = 2*pi*frame/LOOP so sin/cos loop seamlessly.
    rot values are degrees, added to the rest rotation; loc values are added
    to the rest location.
    """

    STEP = 4  # key every 4 frames; Blender interpolates between

    def __init__(self, name):
        self.name = name
        self.tracks = []  # (obj, kind, fn)
        _clips.append(self)

    def rot(self, obj, fn):
        self.tracks.append((obj, "rotation_euler", fn))
        return self

    def loc(self, obj, fn):
        self.tracks.append((obj, "location", fn))
        return self

    def scl(self, obj, fn):
        self.tracks.append((obj, "scale", fn))
        return self

    def done(self, all_objects):
        """Key every pivot (moved or not) so clips fully reset each other."""
        moved = {}
        for obj, kind, fn in self.tracks:
            moved.setdefault(obj, []).append((kind, fn))
        for obj in all_objects:
            rest = {
                "location": tuple(obj.location),
                "rotation_euler": tuple(obj.rotation_euler),
                "scale": tuple(obj.scale),
            }
            obj.animation_data_create()
            action = bpy.data.actions.new(f"{obj.name}_{self.name}")
            obj.animation_data.action = action
            for f in range(0, LOOP + 1, self.STEP):
                t = 2 * math.pi * f / LOOP
                for kind in ("location", "rotation_euler", "scale"):
                    val = list(rest[kind])
                    for k, fn in moved.get(obj, []):
                        if k != kind:
                            continue
                        d = fn(t)
                        if kind == "rotation_euler":
                            val = [v + math.radians(x) for v, x in zip(val, d)]
                        elif kind == "location":
                            val = [v + x for v, x in zip(val, d)]
                        else:
                            val = [v * x for v, x in zip(val, d)]
                    setattr(obj, kind, val)
                    obj.keyframe_insert(kind, frame=f)
                obj.location = rest["location"]
                obj.rotation_euler = rest["rotation_euler"]
                obj.scale = rest["scale"]
            track = obj.animation_data.nla_tracks.new()
            track.name = self.name
            track.strips.new(self.name, 0, action)
            obj.animation_data.action = None


def animate(clips):
    """clips: list of Anim. Keys every pivot in the scene for every clip."""
    pivots = [o for o in bpy.data.objects if o.type == "EMPTY"]
    for c in clips:
        c.done(pivots)


# --- Export ------------------------------------------------------------------

def merge_parts():
    """Join the meshes that hang from the same pivot and share a material into
    one mesh, so the game draws each creature with a handful of draw calls
    instead of one per spine, toe and feather (the hedgehog went from 94 to
    about a dozen). The look does not change: modifiers are applied first and
    every part keeps its exact place, size and smooth/flat shading.

    Left alone: pivots (animations move those), meshes that are animated
    themselves, and meshes with more than one material. Returns
    (meshes before, meshes after) so the build can print what it changed.
    Set CREATURE_NO_MERGE=1 to skip it (e.g. to compare before/after)."""
    import os
    import bmesh
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    before = len(meshes)
    if os.environ.get("CREATURE_NO_MERGE"):
        return before, before
    groups = {}
    for o in meshes:
        if o.animation_data or len(o.data.materials) > 1:
            continue
        m = o.data.materials[0] if o.data.materials else None
        if m and _see_through(m):
            continue  # see-through parts are sorted one by one; keep them apart
        groups.setdefault((o.parent.name if o.parent else "", m.name if m else ""), []).append(o)
    depsgraph = bpy.context.evaluated_depsgraph_get()
    for (_parent, _mat), objs in sorted(groups.items()):
        if len(objs) < 2:
            continue
        objs.sort(key=lambda o: o.name)
        keep = objs[0]
        # The joined mesh sits at its pivot with no offset of its own, so its
        # bounds stay tight; every part's own placement goes into the mesh.
        from mathutils import Matrix
        to_keep = keep.parent.matrix_world.inverted() if keep.parent else Matrix.Identity(4)
        bm = bmesh.new()
        for o in objs:
            ev = o.evaluated_get(depsgraph)
            me = bpy.data.meshes.new_from_object(ev, preserve_all_data_layers=True, depsgraph=depsgraph)
            me.transform(to_keep @ o.matrix_world)
            if (to_keep @ o.matrix_world).is_negative:
                me.flip_normals()
            bm.from_mesh(me)
            bpy.data.meshes.remove(me)
        merged = bpy.data.meshes.new(keep.name)
        bm.to_mesh(merged)
        bm.free()
        for m in keep.data.materials:
            merged.materials.append(m)
        old_mesh = keep.data
        keep.modifiers.clear()
        keep.data = merged
        keep.matrix_parent_inverse = Matrix.Identity(4)
        keep.location = (0, 0, 0)
        keep.rotation_euler = (0, 0, 0)
        keep.scale = (1, 1, 1)
        if old_mesh.users == 0:
            bpy.data.meshes.remove(old_mesh)
        for o in objs[1:]:
            bpy.data.objects.remove(o, do_unlink=True)
    after = len([o for o in bpy.data.objects if o.type == "MESH"])
    return before, after


def _see_through(m):
    if getattr(m, "surface_render_method", "DITHERED") == "BLENDED":
        return True
    if getattr(m, "blend_method", "OPAQUE") not in ("OPAQUE", "CLIP", "HASHED"):
        return True
    b = m.node_tree.nodes.get("Principled BSDF") if m.use_nodes and m.node_tree else None
    return bool(b and b.inputs["Alpha"].default_value < 1.0)


def export(path):
    before, after = merge_parts()
    if before != after:
        print("  merged %d meshes into %d" % (before, after))
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        export_apply=True,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_force_sampling=True,
        export_optimize_animation_size=False,
        export_optimize_animation_keep_anim_object=True,
        export_optimize_animation_keep_anim_armature=True,
        export_nla_strips_merged_animation_name="all",
        export_frame_range=False,
        export_yup=True,
        export_lights=False,
        export_cameras=False,
    )


def wave(t, speed=1, phase=0.0):
    return math.sin(t * speed + phase)
