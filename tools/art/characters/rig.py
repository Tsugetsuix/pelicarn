"""Skinned-character helpers for the Pelicarn people (player + NPCs).

Builds parts as separate Blender objects in world space, gives every vertex
weights through a small weight function, then joins the parts into a few
meshes that are skinned to one armature. Animations key pose bones with
rotations given as world-axis Euler degrees (like the rigid-part kit), which
are converted into each bone's local frame.

Axes: z up, the character faces +Y. The character's LEFT is -X.
Rotation hints for authoring (degrees about world axes):
  legs / arms (pointing down): +x swings forward, -x swings back
  spine / neck / head (pointing up): -x leans forward, +x leans back
  z turns (yaw), y tilts sideways.
"""
import math

import bpy  # noqa: I001  (bpy first: it provides bmesh)
import bmesh
from mathutils import Euler, Matrix, Quaternion, Vector

import kit  # noqa: F401  (materials and primitives)

FPS = 24

# ----------------------------------------------------------------------------
# Parts with weights
# ----------------------------------------------------------------------------

_parts = []  # (obj, group, weight_fn)


def reset():
    kit.reset()
    _parts.clear()


def add(obj, weights, group="Body"):
    """Register a part. weights: bone name, or fn(Vector co) -> {bone: w}."""
    _parts.append((obj, group, weights))
    return obj


def rigid(bone):
    return lambda co: {bone: 1.0}


def smooth(e0, e1, x):
    t = min(1.0, max(0.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def along(p0, p1, bones, joints):
    """Blend down a chain: bones[i] -> bones[i+1] around joint parameter
    joints[i] (0..1 along p0->p1), with a blend half-width of 0.08."""
    p0 = Vector(p0)
    d = Vector(p1) - p0
    L2 = d.length_squared

    def fn(co):
        t = (co - p0).dot(d) / L2
        w = {bones[0]: 1.0}
        for i, j in enumerate(joints):
            k = smooth(j - 0.08, j + 0.08, t)
            if k <= 0:
                break
            nw = {b: v * (1 - k) for b, v in w.items()}
            nw[bones[i + 1]] = nw.get(bones[i + 1], 0) + k
            w = nw
        return w
    return fn


def by_z(stops):
    """stops: [(z, bone), ...] ascending z. Linear blend between stops."""
    def fn(co):
        z = co.z
        if z <= stops[0][0]:
            return {stops[0][1]: 1.0}
        for (z0, b0), (z1, b1) in zip(stops, stops[1:]):
            if z <= z1:
                k = smooth(z0, z1, z)
                return {b0: 1 - k, b1: k} if b0 != b1 else {b0: 1.0}
        return {stops[-1][1]: 1.0}
    return fn


def mix(fn_a, fn_b, k_fn):
    """Blend two weight functions; k_fn(co) in 0..1 picks b."""
    def fn(co):
        k = k_fn(co)
        out = {}
        for b, v in fn_a(co).items():
            out[b] = out.get(b, 0) + v * (1 - k)
        if k > 0:
            for b, v in fn_b(co).items():
                out[b] = out.get(b, 0) + v * k
        return out
    return fn


# ----------------------------------------------------------------------------
# Mesh builders (bmesh, world space)
# ----------------------------------------------------------------------------

def _obj_from_bm(name, bm, material):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    if material:
        me.materials.append(material)
    return ob


def lathe(name, material, rings, segs=20, center=(0.0, 0.0), cap_top=True, cap_bottom=True, open_back=None):
    """Surface of revolution with elliptical rings.
    rings: [(z, rx, ry) or (z, rx, ry, dy)] from bottom to top. dy shifts the ring in y.
    open_back: None, or (half-angle degrees) to leave a gap at the back (-Y)."""
    bm = bmesh.new()
    cx, cy = center
    loops = []
    for r in rings:
        z, rx, ry = r[0], r[1], r[2]
        dy = r[3] if len(r) > 3 else 0.0
        ring = []
        for i in range(segs + (1 if open_back else 0)):
            if open_back:
                a0 = math.radians(-90 + open_back)
                a1 = math.radians(270 - open_back)
                a = a0 + (a1 - a0) * i / segs
            else:
                a = 2 * math.pi * i / segs
            ring.append(bm.verts.new((cx + rx * math.cos(a), cy + dy + ry * math.sin(a), z)))
        loops.append(ring)
    n = len(loops[0])
    for a, b in zip(loops, loops[1:]):
        rng = range(n - 1) if open_back else range(n)
        for i in rng:
            j = (i + 1) % n
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if not open_back:
        if cap_bottom:
            c = bm.verts.new((cx, cy + (rings[0][3] if len(rings[0]) > 3 else 0), rings[0][0]))
            for i in range(n):
                bm.faces.new((loops[0][(i + 1) % n], loops[0][i], c))
        if cap_top:
            c = bm.verts.new((cx, cy + (rings[-1][3] if len(rings[-1]) > 3 else 0), rings[-1][0]))
            for i in range(n):
                bm.faces.new((loops[-1][i], loops[-1][(i + 1) % n], c))
    bm.normal_update()
    return _obj_from_bm(name, bm, material)


def ellipsoid_rings(z0, z1, rx, ry, n=10, dy=0.0, power=1.0):
    """Rings for a lathe that make an ellipsoid between z0 and z1."""
    out = []
    for i in range(n + 1):
        a = -math.pi / 2 + math.pi * i / n
        s = max(0.0, math.cos(a)) ** power
        z = (z0 + z1) / 2 + (z1 - z0) / 2 * math.sin(a)
        out.append((z, max(1e-4, rx * s), max(1e-4, ry * s), dy))
    return out


def tube(name, material, pts, segs=10, caps=True, flat=1.0, turn=False):
    """Sweep a circle along points [(x,y,z,r), ...]. flat < 1 squashes the
    section along the frame's second axis (for straps, scarf tails)."""
    P = [Vector(p[:3]) for p in pts]
    R = [p[3] for p in pts]
    bm = bmesh.new()
    # Parallel-transport frames.
    tans = []
    for i in range(len(P)):
        a = P[max(0, i - 1)]
        b = P[min(len(P) - 1, i + 1)]
        tans.append((b - a).normalized())
    up = Vector((0, 0, 1)) if abs(tans[0].z) < 0.9 else Vector((1, 0, 0))
    n0 = tans[0].cross(up).normalized()
    normals = [n0]
    for i in range(1, len(P)):
        n = normals[-1] - tans[i] * normals[-1].dot(tans[i])
        normals.append(n.normalized() if n.length > 1e-6 else normals[-1])
    loops = []
    for p, t, n, r in zip(P, tans, normals, R):
        b = t.cross(n)
        if turn:  # squash the other way
            n, b = b, -n
        ring = []
        for i in range(segs):
            a = 2 * math.pi * i / segs
            ring.append(bm.verts.new(p + n * (r * math.cos(a)) + b * (r * flat * math.sin(a))))
        loops.append(ring)
    for a, b in zip(loops, loops[1:]):
        for i in range(segs):
            j = (i + 1) % segs
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if caps:
        for ring, p, flip in ((loops[0], P[0], True), (loops[-1], P[-1], False)):
            c = bm.verts.new(p)
            for i in range(segs):
                v = (ring[(i + 1) % segs], ring[i], c) if flip else (ring[i], ring[(i + 1) % segs], c)
                bm.faces.new(v)
    bm.normal_update()
    return _obj_from_bm(name, bm, material)


def limb(name, material, p0, p1, r0, r1, n=10, segs=12, bulge=0.0):
    """A rounded limb tube from p0 to p1 with radius r0 -> r1 and soft round ends."""
    p0, p1 = Vector(p0), Vector(p1)
    pts = []
    for i in range(n + 1):
        t = i / n
        r = r0 + (r1 - r0) * t + bulge * math.sin(math.pi * t)
        pts.append((*(p0 + (p1 - p0) * t), r))
    # round ends: shrink just beyond the ends
    d = (p1 - p0).normalized()
    pre = [(*(p0 - d * r0 * k), r0 * math.sqrt(max(0.0, 1 - k * k))) for k in (0.95, 0.7, 0.4)]
    post = [(*(p1 + d * r1 * k), r1 * math.sqrt(max(0.0, 1 - k * k))) for k in (0.4, 0.7, 0.95)]
    pts = pre + pts + post
    return tube(name, material, pts, segs=segs)


def bend_points(p0, p1, sag, n=8):
    """Points on a gentle curve from p0 to p1 sagging by vector sag."""
    p0, p1, sag = Vector(p0), Vector(p1), Vector(sag)
    return [p0 + (p1 - p0) * (i / n) + sag * math.sin(math.pi * i / n) for i in range(n + 1)]


def place(obj, loc=(0, 0, 0), rot=(0, 0, 0), scale=None):
    """Move a kit primitive into place; scale multiplies its size."""
    obj.location = loc
    obj.rotation_euler = [math.radians(a) for a in rot]
    if scale:
        obj.scale = [a * b for a, b in zip(obj.scale, scale)]
    return obj


def prim(fn, *args, **kw):
    """Call a kit primitive (blob, box, cone, cyl, torus) in world space."""
    kw.setdefault("parent", None)
    return fn(*args, **kw)


# ----------------------------------------------------------------------------
# Armature
# ----------------------------------------------------------------------------

class Rig:
    def __init__(self, bones):
        """bones: list of (name, parent, head, tail)."""
        arm = bpy.data.armatures.new("Armature")
        ob = bpy.data.objects.new("Armature", arm)
        bpy.context.scene.collection.objects.link(ob)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.mode_set(mode="EDIT")
        for name, parent, head, tail in bones:
            eb = arm.edit_bones.new(name)
            eb.head = head
            eb.tail = tail
            eb.roll = 0.0
            if parent:
                eb.parent = arm.edit_bones[parent]
                eb.use_connect = False
        bpy.ops.object.mode_set(mode="OBJECT")
        self.ob = ob
        self.names = [b[0] for b in bones]
        self.rest = {b.name: b.matrix_local.to_3x3() for b in arm.bones}
        self.head = {b.name: Vector(b.head_local) for b in arm.bones}
        for pb in ob.pose.bones:
            pb.rotation_mode = "QUATERNION"

    def bind(self):
        """Join registered parts into meshes per group, weight and skin them."""
        groups = {}
        for obj, group, w in _parts:
            # Apply modifiers + transforms so coordinates are world space.
            bpy.context.view_layer.objects.active = obj
            for o in bpy.context.selected_objects:
                o.select_set(False)
            obj.select_set(True)
            # parent from kit primitives (None here) - clear just in case
            mw = obj.matrix_world.copy()
            obj.parent = None
            obj.matrix_world = mw
            for m in list(obj.modifiers):
                bpy.ops.object.modifier_apply(modifier=m.name)
            bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
            fn = rigid(w) if isinstance(w, str) else w
            vgs = {}
            for v in obj.data.vertices:
                ws = fn(v.co)
                tot = sum(ws.values()) or 1.0
                for b, val in ws.items():
                    if val <= 1e-4:
                        continue
                    if b not in vgs:
                        vgs[b] = obj.vertex_groups.get(b) or obj.vertex_groups.new(name=b)
                    vgs[b].add([v.index], val / tot, "REPLACE")
            groups.setdefault(group, []).append(obj)
        out = {}
        for group, objs in groups.items():
            for o in bpy.context.selected_objects:
                o.select_set(False)
            for o in objs:
                o.select_set(True)
            bpy.context.view_layer.objects.active = objs[0]
            if len(objs) > 1:
                bpy.ops.object.join()
            j = bpy.context.view_layer.objects.active
            j.name = group
            j.data.name = group
            j.parent = self.ob
            mod = j.modifiers.new("Armature", "ARMATURE")
            mod.object = self.ob
            out[group] = j
        return out

    # -- posing helpers ---------------------------------------------------

    def q(self, bone, deg):
        R = self.rest[bone]
        Rw = Euler([math.radians(a) for a in deg], "XYZ").to_matrix()
        return (R.inverted() @ Rw @ R).to_quaternion()

    def lv(self, bone, v):
        return self.rest[bone].inverted() @ Vector(v)

    def ls(self, bone, s):
        R = self.rest[bone]
        out = [1.0, 1.0, 1.0]
        for i in range(3):
            col = Vector((R[0][i], R[1][i], R[2][i]))
            k = max(range(3), key=lambda a: abs(col[a]))
            out[i] = s[k]
        return out


class Clip:
    """One animation. Track functions get t in [0, 2*pi) over the clip
    (u = t / 2pi for one-shots). rot -> world-axis degrees added to the
    base pose, loc -> metres added, scl -> multipliers."""

    def __init__(self, name, frames=48, base=None, step=2):
        self.name = name
        self.frames = frames
        self.step = step
        self.tracks = {}
        self.base = base or {}

    def rot(self, bone, fn):
        self.tracks.setdefault(bone, []).append(("rot", fn))
        return self

    def loc(self, bone, fn):
        self.tracks.setdefault(bone, []).append(("loc", fn))
        return self

    def scl(self, bone, fn):
        self.tracks.setdefault(bone, []).append(("scl", fn))
        return self

    def pose_at(self, rig, t):
        """{bone: (rot_deg, loc, scl)} at t."""
        out = {}
        for b in rig.names:
            r, l, s = [0.0, 0.0, 0.0], [0.0, 0.0, 0.0], [1.0, 1.0, 1.0]
            for kind, fn in self.base.get(b, []) + self.tracks.get(b, []):
                d = fn(t)
                if kind == "rot":
                    r = [a + x for a, x in zip(r, d)]
                elif kind == "loc":
                    l = [a + x for a, x in zip(l, d)]
                else:
                    s = [a * x for a, x in zip(s, d)]
            out[b] = (r, l, s)
        return out

    def bake(self, rig):
        ob = rig.ob
        ob.animation_data_create()
        action = bpy.data.actions.new(self.name)
        ob.animation_data.action = action
        frames = list(range(0, self.frames + 1, self.step))
        if frames[-1] != self.frames:
            frames.append(self.frames)
        for f in frames:
            t = 2 * math.pi * f / self.frames
            pose = self.pose_at(rig, t)
            for b, (r, l, s) in pose.items():
                pb = ob.pose.bones[b]
                pb.rotation_quaternion = rig.q(b, r)
                pb.location = rig.lv(b, l)
                pb.scale = rig.ls(b, s)
                pb.keyframe_insert("rotation_quaternion", frame=f)
                pb.keyframe_insert("location", frame=f)
                pb.keyframe_insert("scale", frame=f)
        track = ob.animation_data.nla_tracks.new()
        track.name = self.name
        track.strips.new(self.name, 0, action)
        ob.animation_data.action = None
        for pb in ob.pose.bones:
            pb.rotation_quaternion = Quaternion()
            pb.location = (0, 0, 0)
            pb.scale = (1, 1, 1)


def bake_all(rig, clips):
    for c in clips:
        c.bake(rig)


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
    )
