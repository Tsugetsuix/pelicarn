"""Pelicarn people from the Quaternius CC0 packs (art round 7, Romke's pick 2026-12-14).

    QPACK=<unzipped packs> CHAR_GEAR=<old builds> /opt/tools/venv/bin/python -I tools/art/characters_q/build_q.py [player] [npc]

Sources (all CC0 1.0, by Quaternius, quaternius.com; free "Standard" versions):
  Universal Base Characters, Modular Character Outfits - Fantasy, Universal Animation Library.
  Romke keeps the zips in D:\\Projects\\Pelicarn\\_downloads; unzip each into its own folder
  under QPACK (default /tmp/qpk): Universal_Base_Characters/, Modular_Character_Outfits_-_Fantasy/,
  Universal_Animation_Library/ (see README.md).
Our own hats and extras come from the round 6 builds of tools/art/characters (CHAR_GEAR,
default /tmp/oldchars: run `CHAR_OUT=/tmp/oldchars python tools/art/characters/build.py`).

Each model holds two rigs, `RigM` and `RigF` (the male and female base bodies, each
with its own skeleton); the game shows one of them (crew look / NPC face). Mesh names
end in `__M` / `__F`; the import script (assets/characters/rig_names.gd) drops that, so
both rigs have the same node names. Every clip drives both skeletons.

player -> game/assets/characters/player/player.glb
          per rig: Head (skin, eyes, brows), Body (outfit: coat, trousers, boot),
          Scarf, Look0_Hat..Look3_Hat (our hats, refitted to the new heads).
npc    -> game/assets/characters/npc/npc.glb
          per rig: Head_A (M) / Head_B (F), Body, Hair_Short/Bun/Long/Bald, Beard (M),
          Hat_*, extras (Glasses, Pipe, Moustache, Scarf, Kerchief, Shawl, Jumper, Vest,
          LongCoat, Apron, ToolBelt, Bag, Flower; no Hammer).
Material names are the ones crew_look.gd / npc_look.gd tint (coat, trousers, skin, hair /
npc_coat, npc_trousers, npc_skin, npc_hair; the women's sleeves use coat_trim / npc_trim);
their textures become soft-contrast grey so a tint sets the colour and the texture keeps the
detail. Vertex colours are dropped (the game multiplies by them).
"""
import math
import os
import sys

import bpy  # noqa: I001  (bpy first: it makes bmesh/mathutils importable)
import bmesh
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
QPACK = os.environ.get("QPACK", "/tmp/qpk")
GEAR = os.environ.get("CHAR_GEAR", "/tmp/oldchars")
GAME = os.environ.get("CHAR_OUT") or os.path.join(HERE, "..", "..", "..", "game", "assets", "characters")
BASE = QPACK + "/Universal_Base_Characters/Universal Base Characters[Standard]"
BODY_DIR = BASE + "/Base Characters/Godot - UE"
HAIR_DIR = BASE + "/Hairstyles/Rigged to Head Bone/glTF (Godot -Unreal)"
OUTFIT_DIR = (QPACK + "/Modular_Character_Outfits_-_Fantasy/Modular Character Outfits - Fantasy[Standard]"
              "/Exports/glTF (Godot-Unreal)/Outfits")
UAL = QPACK + "/Universal_Animation_Library/Universal Animation Library[Standard]/Unreal-Godot/UAL1_Standard.glb"

TEX_MAX = 1024
## Body skin the outfit hides: kept only for these bones, and dropped within this
## distance of the clothes.
SKIN_KEEP = ("Head", "neck_01", "upperarm_", "lowerarm_", "hand_", "index_", "middle_", "pinky_", "ring_", "thumb_")
SKIN_CUT = 0.045
## Forearm skin closer outside the cloth than this is cut too (it would show through).
SKIN_UNDER = 0.004
## ...and forearm skin this close to the cloth on either side (the elbow poked through the sleeve).
SKIN_NEAR = 0.018
## Parts with more triangles than this are decimated to it (Godot budget, see asset_check.gd).
PART_TRIS = {"Body": 7000, "Head": 6000, "Hair": 1800, "Beard": 1200}

## Our bone names -> the Quaternius rig (for our hats and extras).
BONE_MAP = {
    "root": "root", "hips": "pelvis", "spine": "spine_01", "chest": "spine_03", "neck": "neck_01",
    "head": "Head", "brow_L": "Head", "brow_R": "Head", "eye_L": "Head", "eye_R": "Head", "flap_L": "Head",
    "flap_R": "Head", "hat": "Head", "mouth": "Head", "mouth_open": "Head", "scarf_1": "neck_01",
    "scarf_2": "spine_03", "satchel": "pelvis", "upper_arm_L": "upperarm_l", "forearm_L": "lowerarm_l",
    "hand_L": "hand_l", "upper_arm_R": "upperarm_r", "forearm_R": "lowerarm_r", "hand_R": "hand_r",
    "tail_L": "thigh_l", "tail_R": "thigh_r", "thigh_L": "thigh_l", "shin_L": "calf_l", "foot_L": "foot_l",
    "thigh_R": "thigh_r", "shin_R": "calf_r", "foot_R": "foot_r",
}
HEAD_BONES = {"head", "brow_L", "brow_R", "eye_L", "eye_R", "flap_L", "flap_R", "hat", "mouth", "mouth_open"}

## NPC hair: our style name -> Quaternius hair file.
NPC_HAIR = {"Hair_Short": "Hair_SimpleParted", "Hair_Bun": "Hair_Buns", "Hair_Long": "Hair_Long",
            "Hair_Bald": "Hair_Buzzed"}
NPC_GEAR = ["Hat_Bandana", "Hat_Beanie", "Hat_Brim", "Hat_Cap", "Hat_Souwester", "Hat_Top", "Glasses", "Pipe",
            "Moustache", "Flower", "Scarf", "Kerchief", "Shawl", "Jumper", "Vest", "LongCoat", "Apron", "ToolBelt",
            "Bag"]  # no Hammer: a held tool doesn't follow the new hands

# Our clip name -> (UAL clip, how it is changed). See CLIPS below for the poses.
CLIP_FROM = {
    "idle": "Idle_Loop", "idle_fidget": "Idle_Loop", "idle_look": "Idle_Loop", "idle_hips": "Idle_Loop",
    "idle_crossed": "Idle_Loop", "idle_tend": "Fixing_Kneeling", "walk": "Walk_Loop", "run": "Jog_Fwd_Loop",
    "sprint": "Sprint_Loop", "jump_up": "Jump_Start", "fall": "Jump_Loop", "land": "Jump_Land",
    "carry_idle": "Idle_Loop", "carry_walk": "Walk_Loop", "talk": "Idle_Talking_Loop", "talk2": "Idle_Talking_Loop",
    "talk3": "Idle_Talking_Loop", "wave": "Idle_Loop", "pickup": "PickUp_Table", "swim_idle": "Swim_Idle_Loop",
    "swim": "Swim_Fwd_Loop", "sit": "Sitting_Idle_Loop", "sit_ground": "Sitting_Idle_Loop", "sleep": "Death01",
    "cheer": "Idle_Loop", "clap": "Idle_Loop", "dance": "Dance_Loop", "point": "Idle_Loop", "shrug": "Idle_Loop",
}
NPC_CLIPS = ["idle", "idle_crossed", "idle_fidget", "idle_hips", "idle_look", "idle_tend", "pickup", "run", "sit",
             "sleep", "talk", "talk2", "talk3", "walk", "wave"]


def log(*a):
    print("[build_q]", *a, flush=True)


def imp(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    return [o for o in bpy.data.objects if o not in before]


def tris(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


def dominant(o):
    """Per vertex: name of the group with the largest weight (or None)."""
    names = {g.index: g.name for g in o.vertex_groups}
    out = []
    for v in o.data.vertices:
        best, bw = None, 0.0
        for g in v.groups:
            if g.weight > bw:
                best, bw = names.get(g.group), g.weight
        out.append(best)
    return out


def world_coords(o):
    m = o.matrix_world
    return np.array([tuple(m @ v.co) for v in o.data.vertices]) if len(o.data.vertices) else np.zeros((0, 3))


def bbox_of(points):
    return points.min(axis=0), points.max(axis=0)


def delete_objects(objs):
    for o in objs:
        try:
            name = o.name
        except ReferenceError:
            continue  # already gone
        if name in bpy.data.objects:
            bpy.data.objects.remove(bpy.data.objects[name], do_unlink=True)


def bind(o, arm):
    """Skin mesh `o` to armature `arm` (keeps its place)."""
    mw = o.matrix_world.copy()
    o.parent = arm
    o.matrix_parent_inverse = arm.matrix_world.inverted()
    o.matrix_world = mw
    mods = [m for m in o.modifiers if m.type == "ARMATURE"]
    if not mods:
        mods = [o.modifiers.new("Armature", "ARMATURE")]
    for m in mods:
        m.object = arm


def decimate(o, target):
    t = tris(o)
    if t <= target:
        return
    if o.data.shape_keys:
        o.shape_key_clear()
    m = o.modifiers.new("dec", "DECIMATE")
    m.ratio = target / t
    bpy.context.view_layer.objects.active = o
    with bpy.context.temp_override(object=o, active_object=o):
        bpy.ops.object.modifier_move_to_index(modifier="dec", index=0)
        bpy.ops.object.modifier_apply(modifier="dec")


def join(objs, name):
    objs = [o for o in objs if o is not None]
    if not objs:
        return None
    with bpy.context.temp_override(active_object=objs[0], selected_editable_objects=objs, object=objs[0]):
        bpy.ops.object.join()
    objs[0].name = name
    objs[0].data.name = name
    return objs[0]


# ---------------------------------------------------------------- textures

_tint_imgs = {}


def small(img):
    if img and max(img.size) > TEX_MAX:
        img.scale(TEX_MAX, TEX_MAX)
    return img


def tint_image(img):
    """img as soft-contrast grey around 0.85: an albedo tint then sets the colour."""
    if img.name in _tint_imgs:
        return _tint_imgs[img.name]
    small(img)
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(-1, 4)
    used = px[:, 3] > 0.5
    mean = px[used, :3].mean(axis=0) if used.any() else px[:, :3].mean(axis=0)
    # Grey with soft contrast: the outfits' near-black leather would stay black under any tint.
    wts = np.array([0.3, 0.59, 0.11], dtype=np.float32)
    lum = px[:, :3] @ wts
    rel = np.clip(lum / max(float(mean @ wts), 1e-3), 0.0, 1.5)
    out = px.copy()
    out[:, :3] = np.clip(0.85 * (0.62 + 0.38 * rel), 0.0, 1.0)[:, None]
    new = bpy.data.images.new(img.name + "_tint", w, h, alpha=True)
    new.pixels[:] = out.ravel()
    new.pack()
    _tint_imgs[img.name] = new
    return new


def base_image(mat):
    if not mat or not mat.use_nodes:
        return None, None
    bsdf = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if not bsdf:
        return None, None
    link = bsdf.inputs["Base Color"].links
    if not link:
        return None, bsdf
    n = link[0].from_node
    while n and n.type != "TEX_IMAGE" and n.inputs:
        n = n.inputs[0].links[0].from_node if n.inputs[0].links else None
    return (n if n and n.type == "TEX_IMAGE" else None), bsdf


def make_mat(src, name, tint=True):
    """A copy of material `src` called `name`, its base colour texture made tintable."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m = src.copy()
    m.name = name
    tex, bsdf = base_image(m)
    if tex and tex.image:
        tex.image = tint_image(tex.image) if tint else small(tex.image)
    for n in m.node_tree.nodes:
        if n.type == "TEX_IMAGE" and n.image and n is not tex:
            small(n.image)
    return m


def set_mat(o, mat):
    o.data.materials.clear()
    o.data.materials.append(mat)


# ---------------------------------------------------------------- rigs

def load_rig(sex, tag):
    """Base body of `sex` (Male/Female) as rig `Rig<tag>`; returns (armature, parts dict)."""
    objs = imp(f"{BODY_DIR}/Superhero_{sex}_FullBody.gltf")
    arm = next(o for o in objs if o.type == "ARMATURE")
    arm.name = "Rig" + tag
    arm.data.name = "Rig" + tag
    parts = {}
    for o in objs:
        if o.type != "MESH":
            continue
        if o.name.startswith("Icosphere"):
            delete_objects([o])
        elif o.name.startswith("Eyes"):
            parts["eyes"] = o
        elif o.name.startswith("Eyebrows"):
            parts["brows"] = o
        else:
            parts["body"] = o
    return arm, parts


def add_part(path, arm):
    """Import a rigged part (outfit, hair) and skin it to `arm`."""
    objs = imp(path)
    meshes = []
    for o in objs:
        if o.type == "MESH" and not o.name.startswith("Icosphere"):
            # Some pieces carry black vertex colours (a mask for their own shader); the game's
            # materials multiply by vertex colour, so drop them.
            for ca in list(o.data.color_attributes):
                o.data.color_attributes.remove(ca)
            bind(o, arm)
            meshes.append(o)
    delete_objects([o for o in objs if o not in meshes])
    return meshes


HAND_BONES = ("hand_", "index_", "middle_", "pinky_", "ring_", "thumb_")


def cut_skin(body, cloth, gloved=False):
    """Remove the body skin under the clothes (it would poke through); `gloved` drops the
    hands too (the women's outfit has gloves, and fingertips showed through them)."""
    trees = []
    for c in cloth:
        cb = bmesh.new()
        cb.from_mesh(c.data)
        cb.transform(c.matrix_world)
        trees.append(BVHTree.FromBMesh(cb))
        cb.free()
    dom = dominant(body)
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.verts.ensure_lookup_table()
    mw = body.matrix_world
    kill = []
    for v in bm.verts:
        g = dom[v.index] or ""
        if not g.startswith(SKIN_KEEP):
            kill.append(v)
            continue
        if g in ("Head", "neck_01"):
            continue
        if gloved and g.startswith(HAND_BONES):
            kill.append(v)
            continue
        p = mw @ v.co
        if not gloved and g.startswith(("lowerarm_",) + HAND_BONES):
            # Bare forearms show below the men's short sleeves: only cut skin that is actually
            # under the cloth (behind its surface), or a gap opens between sleeve and arm.
            # (The women's bracers have no consistent inside, so they keep the plain cut.)
            for t in trees:
                loc, n, _i, _d = t.find_nearest(p, SKIN_CUT)
                if loc is not None and ((p - loc).dot(n) < SKIN_UNDER or (p - loc).length < SKIN_NEAR):
                    kill.append(v)
                    break
            continue
        if any(t.find_nearest(p, SKIN_CUT)[0] is not None for t in trees):
            kill.append(v)
    bmesh.ops.delete(bm, geom=kill, context="VERTS")
    bm.to_mesh(body.data)
    bm.free()


def regions(arm, meshes):
    """Head and torso boxes of a rig (world space), from the meshes' vertex weights."""
    head, torso = [], []
    for o in meshes:
        co = world_coords(o)
        for i, g in enumerate(dominant(o)):
            if g == "Head":
                head.append(co[i])
            elif g in ("spine_01", "spine_02", "spine_03"):
                torso.append(co[i])
    return bbox_of(np.array(head)), bbox_of(np.array(torso))


def src_regions(objs):
    head, torso = [], []
    for o in objs:
        co = world_coords(o)
        for i, g in enumerate(dominant(o)):
            if g == "head":
                head.append(co[i])
            elif g in ("chest", "spine"):
                torso.append(co[i])
    return bbox_of(np.array(head)), bbox_of(np.array(torso))


def box_map(src, dst):
    (s0, s1), (d0, d1) = src, dst
    sc, dc = (s0 + s1) / 2, (d0 + d1) / 2
    k = (d1 - d0) / np.maximum(s1 - s0, 1e-4)
    return sc, dc, k


def heights(arm):
    """Landmark heights of a rig for mapping our gear: ground, hips, chest, neck, head."""
    b = arm.data.bones
    w = arm.matrix_world
    return [0.0, (w @ b["pelvis"].head_local).z, (w @ b["spine_03"].head_local).z,
            (w @ b["neck_01"].head_local).z, (w @ b["Head"].head_local).z]


SRC_HEIGHTS = None


def refit(o, src_reg, dst_reg, dst_h, arm):
    """Move one of our gear meshes onto a Quaternius rig and skin it there."""
    dom = dominant(o)
    n_head = sum(1 for g in dom if g in HEAD_BONES)
    on_head = n_head > len(dom) * 0.5
    mw = o.matrix_world
    if on_head:
        sc, dc, k = box_map(src_reg[0], dst_reg[0])
        k = np.array([k[0], (k[0] + k[1]) / 2, k[2]])  # keep hats round
    else:
        sc, dc, k = box_map(src_reg[1], dst_reg[1])
    for v in o.data.vertices:
        p = np.array(tuple(mw @ v.co))
        # Our gear faces +Y, the Quaternius rig (before its turn) faces -Y: turn 180 about the box centre.
        p = np.array([2 * sc[0] - p[0], 2 * sc[1] - p[1], p[2]])
        if on_head:
            q = dc + (p - sc) * k
        else:
            q = dc[:2] + (p[:2] - sc[:2]) * k[:2]
            q = np.array([q[0], q[1], float(np.interp(p[2], SRC_HEIGHTS, dst_h))])
        v.co = mw.inverted() @ Vector(q)
    for g in o.vertex_groups:
        g.name = BONE_MAP.get(g.name, g.name)
    merge_groups(o)
    bind(o, arm)


def trim_back_tail(o, torso, h):
    """Drop the scarf tail that hangs down the back (it floats off the new coat)."""
    import bmesh
    mw = o.matrix_world
    cy = (torso[0][1] + torso[1][1]) / 2
    bm = bmesh.new()
    bm.from_mesh(o.data)
    cut = [v for v in bm.verts if (mw @ v.co).z < h[3] - 0.05 and (mw @ v.co).y > cy]
    bmesh.ops.delete(bm, geom=cut, context="VERTS")
    bm.to_mesh(o.data)
    bm.free()
    log("scarf tail cut", len(cut))


def merge_groups(o):
    """Several of our bones map to one Quaternius bone: merge their groups."""
    by = {}
    for g in list(o.vertex_groups):
        base = g.name.split(".")[0]
        by.setdefault(base, []).append(g)
    for base, gs in by.items():
        if len(gs) < 2:
            if gs[0].name != base:
                gs[0].name = base
            continue
        keep = gs[0]
        for v in o.data.vertices:
            w = 0.0
            for g in gs[1:]:
                try:
                    w += g.weight(v.index)
                except RuntimeError:
                    pass
            if w > 0:
                try:
                    w += keep.weight(v.index)
                except RuntimeError:
                    pass
                keep.add([v.index], min(1.0, w), "REPLACE")
        for g in gs[1:]:
            o.vertex_groups.remove(g)
        keep.name = base


# ---------------------------------------------------------------- clips

FPS = 30


def ual_actions():
    objs = imp(UAL)
    arm = next(o for o in objs if o.type == "ARMATURE")
    delete_objects([o for o in objs if o.type == "MESH"])
    arm.name = "UAL"
    return arm


def frames_of(a):
    f0, f1 = a.frame_range
    return int(round(f0)), int(round(f1))


def set_dir(arm, pb, d, roll=None):
    """Turn pose bone `pb` (in armature space) so it points along `d`."""
    d = Vector(d).normalized()
    m = pb.matrix.copy()
    cur = (m.to_3x3() @ Vector((0, 1, 0))).normalized()
    q = cur.rotation_difference(d)
    rot = q.to_matrix() @ m.to_3x3()
    pb.matrix = Matrix.Translation(m.translation) @ rot.to_4x4()
    bpy.context.view_layer.update()


def key_bones(pbs, f):
    for pb in pbs:
        pb.keyframe_insert("rotation_quaternion", frame=f)
        pb.keyframe_insert("location", frame=f)


def side(s, v):
    """Mirror vector v (given for the left side) for side s ('l' / 'r')."""
    return (v[0], v[1], v[2]) if s == "l" else (-v[0], v[1], v[2])


# Directions in armature space: the rigs face -Y, their left is +X, Z is up.
def pose_carry(t):
    return {f"upperarm_{s}": side(s, (0.22, -0.62, -0.75)) for s in "lr"} | \
           {f"lowerarm_{s}": side(s, (-0.38, -0.92, 0.08)) for s in "lr"}


def pose_crossed(t):
    return {"upperarm_l": (0.3, -0.25, -0.92), "upperarm_r": (-0.3, -0.25, -0.92),
            "lowerarm_l": (-0.93, -0.33, 0.12), "lowerarm_r": (0.93, -0.4, 0.06)}


def pose_hips(t):
    return {f"upperarm_{s}": side(s, (0.62, 0.22, -0.75)) for s in "lr"} | \
           {f"lowerarm_{s}": side(s, (-0.55, -0.05, -0.83)) for s in "lr"}


def pose_wave(t):
    a = math.sin(t * math.tau * 2.0)
    return {"upperarm_r": (-0.82, -0.12, 0.56), "lowerarm_r": (-0.12 + 0.38 * a, -0.15, 0.97)}


def pose_cheer(t):
    a = math.sin(t * math.tau * 3.0)
    return {f"upperarm_{s}": side(s, (0.38, -0.08, 0.92)) for s in "lr"} | \
           {f"lowerarm_{s}": side(s, (0.18 + 0.12 * a, -0.06, 0.98)) for s in "lr"}


def pose_clap(t):
    a = 0.5 + 0.5 * math.cos(t * math.tau * 5.0)
    return {f"upperarm_{s}": side(s, (0.3, -0.55, -0.78)) for s in "lr"} | \
           {f"lowerarm_{s}": side(s, (-0.12 - 0.42 * a, -0.92, 0.25)) for s in "lr"}


def pose_point(t):
    return {"upperarm_r": (-0.18, -0.96, 0.18), "lowerarm_r": (-0.08, -0.99, 0.08)}


def pose_shrug(t):
    a = math.sin(min(1.0, t * 2.0) * math.pi)
    return {f"upperarm_{s}": side(s, (0.25, -0.05 - 0.2 * a, -0.96)) for s in "lr"} | \
           {f"lowerarm_{s}": side(s, (0.45 + 0.35 * a, -0.75, 0.25 * a)) for s in "lr"}


def pose_sit_ground(t):
    return {f"thigh_{s}": side(s, (0.08, -0.99, 0.08)) for s in "lr"} | \
           {f"calf_{s}": side(s, (0.04, -0.98, -0.18)) for s in "lr"}


POSES = {"carry_idle": pose_carry, "carry_walk": pose_carry, "idle_crossed": pose_crossed, "idle_hips": pose_hips,
         "wave": pose_wave, "cheer": pose_cheer, "clap": pose_clap, "point": pose_point, "shrug": pose_shrug,
         "sit_ground": pose_sit_ground}
ORDER = ["thigh_l", "thigh_r", "calf_l", "calf_r", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r"]


def make_clips(rig, names):
    """Actions named like our clips (copies of UAL clips, some with arm poses)."""
    src = {a.name: a for a in bpy.data.actions}
    rig.animation_data_create()
    made = {}
    # Our old glbs (imported for their gear) bring actions with our clip names: keep them apart.
    for a in list(bpy.data.actions):
        if a.name in CLIP_FROM:
            a.name = "old_" + a.name
    for name in names:
        base = src[CLIP_FROM[name]]
        a = base.copy()
        a.name = name
        made[name] = a
        f0, f1 = frames_of(a)
        if name == "sleep":
            _hold_last(rig, a)
        if name == "talk2":
            _shift(rig, a, 0.5)
        if name == "talk3":
            _shift(rig, a, 0.25)
        if name in POSES or name == "sit_ground":
            rig.animation_data.action = a
            if hasattr(rig.animation_data, "action_slot") and a.slots:
                rig.animation_data.action_slot = a.slots[0]
            pose = POSES[name]
            for f in range(f0, f1 + 1):
                bpy.context.scene.frame_set(f)
                want = pose((f - f0) / max(1, f1 - f0))
                pbs = []
                if name == "sit_ground":
                    pv = rig.pose.bones["pelvis"]
                    m = pv.matrix.copy()
                    m.translation.z -= 0.36
                    pv.matrix = m
                    bpy.context.view_layer.update()
                    pbs.append(pv)
                for bn in ORDER:
                    if bn in want:
                        pb = rig.pose.bones[bn]
                        set_dir(rig, pb, want[bn])
                        pbs.append(pb)
                key_bones(pbs, f)
            rig.animation_data.action = None
        _relax_fingers(a)
    return made


## The UAL clips curl the fingers hard: fists on the men, claws on the women (whose longer
## gloved fingers spread). Every clip keeps only this share of the finger bends.
FINGER_CURL = 0.45
FINGERS = ("index_", "middle_", "ring_", "pinky_", "thumb_")


def _relax_fingers(a):
    """Ease every finger bone's rotation in clip `a` towards its rest pose (straight)."""
    by_bone = {}
    for fc in _fcurves(a):
        dp = fc.data_path
        if not dp.endswith("rotation_quaternion") or '"' not in dp:
            continue
        bone = dp.split('"')[1]
        if bone.startswith(FINGERS):
            by_bone.setdefault(bone, {})[fc.array_index] = fc
    rest = Quaternion()
    for bone, fcs in by_bone.items():
        if len(fcs) != 4:
            continue
        frames = sorted({round(k.co[0]) for fc in fcs.values() for k in fc.keyframe_points})
        vals = []
        for f in frames:
            q = Quaternion([fcs[i].evaluate(f) for i in range(4)])
            q.normalize()
            vals.append(rest.slerp(q, FINGER_CURL))
        for i in range(4):
            fcs[i].keyframe_points.clear()
            for f, q in zip(frames, vals):
                fcs[i].keyframe_points.insert(f, q[i], options={"FAST"})


def _fcurves(a):
    if hasattr(a, "fcurves") and len(getattr(a, "fcurves", [])):
        return list(a.fcurves)
    out = []
    for layer in getattr(a, "layers", []):
        for strip in layer.strips:
            for cb in strip.channelbags:
                out += list(cb.fcurves)
    return out


def _hold_last(rig, a):
    f0, f1 = frames_of(a)
    for fc in _fcurves(a):
        v = fc.evaluate(f1)
        fc.keyframe_points.clear()
        fc.keyframe_points.insert(f0, v)
        fc.keyframe_points.insert(f0 + 30, v)


def _shift(rig, a, frac):
    f0, f1 = frames_of(a)
    n = f1 - f0
    for fc in _fcurves(a):
        vals = [fc.evaluate(f0 + ((f - f0 + frac * n) % n)) for f in range(f0, f1 + 1)]
        fc.keyframe_points.clear()
        for i, v in enumerate(vals):
            fc.keyframe_points.insert(f0 + i, v)


def put_clips(arm, actions):
    arm.animation_data_create()
    arm.animation_data.action = None
    for name, a in actions.items():
        tr = arm.animation_data.nla_tracks.new()
        tr.name = name
        st = tr.strips.new(name, int(a.frame_range[0]), a)
        if hasattr(st, "action_slot") and a.slots:
            st.action_slot = a.slots[0]


# ---------------------------------------------------------------- hats over hair

## Hats are refitted from our old heads, so the new scalp and hair poke through them.
## Seen from the middle of the head, every hat point must sit at least HAT_CLEAR outside
## the scalp, and hair under a hat at least HAIR_UNDER inside the hat's cloth.
HAT_CLEAR = 0.008
HAIR_UNDER = 0.006
HAIR_FLOOR = 0.003
HAT_SPREAD = 0.25
HAT_EVEN_PCT = 90
HAT_MAX_GROW = 1.25
## Looks whose hair is meant to come out through the top of the hat (Look3's bun through
## the headscarf): hair higher than this share of the way from the middle of the head to
## the top of the cloth is left showing.
HAIR_SHOWS = {"Look3_Hat": 0.6}


def _bvh(objs, face_ok=None):
    """BVH of `objs` (world space), optionally only faces where face_ok(obj, poly) is true."""
    verts, polys = [], []
    for o in objs:
        mw = o.matrix_world
        base = len(verts)
        verts += [tuple(mw @ v.co) for v in o.data.vertices]
        for p in o.data.polygons:
            if face_ok is None or face_ok(o, p):
                polys.append([base + i for i in p.vertices])
    if not polys:
        return None
    return BVHTree.FromPolygons(verts, polys)


def _outer(tree, c, d):
    """Distance from c to the outermost surface of `tree` along direction d (None if missed)."""
    if tree is None:
        return None
    hit = tree.ray_cast(c + d * 2.0, -d, 2.0)
    if hit[0] is None:
        return None
    return 2.0 - hit[3]


def _is_hair(o, p):
    m = o.data.materials[p.material_index] if o.data.materials else None
    return m is not None and m.name.split(".")[0] in ("hair", "npc_hair")


def _neighbours(o):
    nb = [set() for _ in o.data.vertices]
    for e in o.data.edges:
        a, b = e.vertices
        nb[a].add(b)
        nb[b].add(a)
    return nb


def _push(o, c, delta, mask):
    """Move the masked vertices of `o` along the ray from c by delta (smoothed, never less)."""
    nb = _neighbours(o)
    d = np.array(delta)
    for _ in range(4):
        d2 = d.copy()
        for i, ns in enumerate(nb):
            if mask[i] and ns:
                d2[i] = (d[i] + sum(d[j] for j in ns if mask[j])) / (1 + sum(1 for j in ns if mask[j]))
        d = np.maximum(d2, delta) if np.any(delta > 0) else np.minimum(d2, delta)
    mw = o.matrix_world
    inv = mw.inverted()
    moved = 0
    for i, v in enumerate(o.data.vertices):
        if not mask[i] or abs(d[i]) < 1e-5:
            continue
        p = mw @ v.co
        r = (p - c)
        if r.length < 1e-4:
            continue
        v.co = inv @ (p + r.normalized() * float(d[i]))
        moved += 1
    return moved


def head_centre(arm, head):
    co = world_coords(head)
    co = co[[g == "Head" for g in dominant(head)]]
    lo, hi = bbox_of(co)
    hb = arm.matrix_world @ arm.data.bones["Head"].head_local
    # Middle of the skull: box centre sideways and front-back, a little above the head bone.
    return Vector(((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, hb.z + (hi[2] - hb.z) * 0.45))


def _grow(o, c, need):
    """Scale `o` about c: evenly by what most of its vertices need (HAT_EVEN_PCT), plus a
    factor that changes smoothly with direction for the rest: each vertex that needs more
    spreads that to its neighbours within about HAT_SPREAD radians, so a hat's shells,
    band and trim grow together and don't tear."""
    mw = o.matrix_world
    pts = np.array([tuple(mw @ v.co) for v in o.data.vertices]) - np.array(tuple(c))
    r = np.linalg.norm(pts, axis=1)
    dirs = pts / np.maximum(r, 1e-6)[:, None]
    idx = np.nonzero(need > 1.0)[0]
    if not len(idx):
        return 0
    # One even scale for most of it (keeps bands, buckles and brims in shape), and a
    # smooth local bulge for the few spots that need more than that.
    base = float(np.percentile(need[idx], HAT_EVEN_PCT))
    k = np.full(len(pts), base)
    rest = need / base
    j_all = np.nonzero(rest > 1.0)[0]
    for start in range(0, len(j_all), 256):
        j = j_all[start:start + 256]
        cos = np.clip(dirs @ dirs[j].T, -1.0, 1.0)
        w = np.exp(-(np.arccos(cos) / HAT_SPREAD) ** 2)
        k = np.maximum(k, base * (1.0 + ((rest[j] - 1.0)[None, :] * w).max(axis=1)))
    inv = mw.inverted()
    for i, v in enumerate(o.data.vertices):
        if k[i] > 1.0 + 1e-4:
            v.co = inv @ (c + Vector(tuple(pts[i] * k[i])))
    return int((k > 1.0 + 1e-4).sum())


def fit_hats(arm, head, hats, under_hair, hat_hair=None):
    """Grow each hat out of the scalp (`head` and `under_hair`), then pull hair that still
    pokes out through the cloth back under it: the hair faces inside each hat mesh (the
    player's looks), and the separate `hat_hair` meshes, which must stay under every hat
    they are worn with (NPCs)."""
    c = head_centre(arm, head)
    # Only the head itself: the head mesh also holds the neck, arms and hands.
    on_head = {head.name: [g == "Head" for g in dominant(head)]}
    scalp = _bvh([head] + [h for h in under_hair if h is not None],
                 lambda ob, p: ob.name not in on_head or all(on_head[ob.name][i] for i in p.vertices))
    for hat in hats:
        mw = hat.matrix_world
        cloth_v = np.zeros(len(hat.data.vertices), bool)
        hair_v = np.zeros(len(hat.data.vertices), bool)
        for p in hat.data.polygons:
            for i in p.vertices:
                if _is_hair(hat, p):
                    hair_v[i] = True
                else:
                    cloth_v[i] = True
        cloth_v &= ~hair_v
        # The cloth goes over the scalp and over the look's own hair (a fringe, a bob).
        under = scalp
        if hair_v.any():
            under = _bvh([head, hat] + [h for h in under_hair if h is not None],
                         lambda ob, p: (_is_hair(ob, p) if ob is hat else
                                        ob.name not in on_head or all(on_head[ob.name][i] for i in p.vertices)))
        need = np.ones(len(hat.data.vertices))
        for i, v in enumerate(hat.data.vertices):
            if not cloth_v[i]:
                continue
            r = mw @ v.co - c
            s = _outer(under, c, r.normalized())
            if s is not None and r.length < s + HAT_CLEAR:
                k = (s + HAT_CLEAR) / max(r.length, 1e-3)
                # Much deeper than the scalp = a hidden inner part (a strap end): leave it.
                if k <= HAT_MAX_GROW:
                    need[i] = k
        n1 = _grow(hat, c, need)
        n2 = _tuck(hat, c, [hat], scalp, hair_v, HAIR_SHOWS.get(hat.name.split("__")[0])) if hair_v.any() else 0
        log("hat fit", hat.name, "grown", n1, "max", round(float(need.max()), 3), "hair tucked", n2)
    for hh in hat_hair or []:
        n = _tuck(hh, c, hats, scalp, np.ones(len(hh.data.vertices), bool))
        log("hat hair", hh.name, "tucked", n)


def _tuck(o, c, hats, scalp, mask, shows=None):
    """Pull hair vertices of `o` that stick out through the cloth of `hats` back in under
    the nearest cloth, but never into the scalp. Hair already hidden inside a cloth shell
    (the next cloth further out faces outwards) is left alone, and so is hair above
    `shows` of the cloth's height over c: that is meant to show (a bun through a headscarf)."""
    cloth = [t for t in (_bvh([h], lambda ob, p: not _is_hair(ob, p)) for h in hats) if t]
    mw = o.matrix_world
    delta = np.zeros(len(o.data.vertices))
    keep_above = None
    if shows is not None:
        top = max((h.matrix_world @ v.co).z for h in hats for v in h.data.vertices)
        keep_above = c.z + (top - c.z) * shows
    for i, v in enumerate(o.data.vertices):
        if not mask[i]:
            continue
        p = mw @ v.co
        if keep_above is not None and p.z > keep_above:
            continue
        r = p - c
        d = r.normalized()
        s = _outer(scalp, c, d)
        start = s if s is not None else 0.0
        if r.length <= start:
            continue
        lim = None
        for t in cloth:
            h = t.ray_cast(c + d * start, d, r.length - start)
            if h[0] is None:
                continue
            beyond = t.ray_cast(p + d * 1e-4, d, 1.0)
            if beyond[0] is not None and beyond[1].dot(d) > 0:
                continue  # inside a shell: hidden
            f = start + h[3] - HAIR_UNDER
            lim = f if lim is None else min(lim, f)
        if lim is None:
            continue
        if s is not None:
            lim = max(lim, s + HAIR_FLOOR)
        if r.length > lim:
            delta[i] = lim - r.length
    # Each vertex on its own: smoothing would drag hair that should show (a bun) in too.
    inv = mw.inverted()
    for i, v in enumerate(o.data.vertices):
        if delta[i] < 0.0:
            p = mw @ v.co
            v.co = inv @ (p + (p - c).normalized() * float(delta[i]))
    return int((delta < 0.0).sum())


# ---------------------------------------------------------------- build

def gear_source(path, names):
    objs = imp(path)
    arm = next(o for o in objs if o.type == "ARMATURE")
    meshes = {o.name: o for o in objs if o.type == "MESH"}
    return arm, meshes, objs


def build(cid):
    global SRC_HEIGHTS
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    npc = cid == "npc"
    ual = ual_actions()
    src_arm, src_meshes, src_objs = gear_source(f"{GEAR}/{cid}/{cid}.glb", None)
    sb = src_arm.data.bones
    sw = src_arm.matrix_world
    SRC_HEIGHTS = [0.0, (sw @ sb["hips"].head_local).z, (sw @ sb["chest"].head_local).z,
                   (sw @ sb["neck"].head_local).z, (sw @ sb["head"].head_local).z]
    src_reg = src_regions([src_meshes["Body"]] + ([src_meshes["Head_A"]] if npc else []))
    if not npc:
        # The player's scarf is part of Body: split it out by material.
        body = src_meshes["Body"]
        bpy.ops.object.select_all(action="DESELECT")
        body.select_set(True)
        bpy.context.view_layer.objects.active = body
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="DESELECT")
        for i, m in enumerate(body.data.materials):
            if m and m.name in ("scarf", "scarf_stripe"):
                body.active_material_index = i
                bpy.ops.object.material_slot_select()
        bpy.ops.mesh.separate(type="SELECTED")
        bpy.ops.object.mode_set(mode="OBJECT")
        scarf = next(o for o in bpy.context.selected_objects if o is not body)
        scarf.name = "Scarf"
        src_meshes["Scarf"] = scarf
    gear_names = NPC_GEAR if npc else ["Look0_Hat", "Look1_Hat", "Look2_Hat", "Look3_Hat", "Scarf"]
    pfx = "npc_" if npc else ""
    actions = None
    for sex, tag in (("Male", "M"), ("Female", "F")):
        arm, parts = load_rig(sex, tag)
        cloth = add_part(f"{OUTFIT_DIR}/{sex}_Peasant.gltf", arm)
        # Materials: outfit pieces -> coat / trousers / boot; skin; hair.
        for o in cloth:
            src = o.data.materials[0]
            if "Legs" in o.name:
                set_mat(o, make_mat(src, pfx + "trousers"))
            elif "Arms" in o.name and tag == "F":
                # The women's sleeves run into gloves: a darker shade of the coat reads as leather.
                set_mat(o, make_mat(src, pfx + ("trim" if npc else "coat_trim")))
            elif "Feet" in o.name:
                set_mat(o, make_mat(src, "boot_q", tint=False))
            else:
                set_mat(o, make_mat(src, pfx + "coat"))
        cut_skin(parts["body"], cloth, gloved=tag == "F")
        set_mat(parts["body"], make_mat(parts["body"].data.materials[0], pfx + "skin"))
        hair_src = parts["brows"].data.materials[0]
        set_mat(parts["brows"], make_mat(hair_src, pfx + "hair"))
        parts["eyes"].data.materials[0].name = "eyes_q"
        dst_reg = regions(arm, [parts["body"]] + cloth)
        dst_h = heights(arm)
        for o in cloth:
            decimate(o, PART_TRIS["Body"] // 2)
        body = join(cloth, "Body__" + tag)
        head_name = ("Head_A" if tag == "M" else "Head_B") if npc else "Head"
        decimate(parts["body"], PART_TRIS["Head"])
        head = join([parts["body"], parts["eyes"], parts["brows"]], head_name + "__" + tag)
        # Hair (NPCs) and beard (men).
        if npc:
            for ours, theirs in NPC_HAIR.items():
                hs = add_part(f"{HAIR_DIR}/{theirs}.gltf", arm)
                for h in hs:
                    set_mat(h, make_mat(h.data.materials[0], "npc_hair"))
                    decimate(h, PART_TRIS["Hair"])
                join(hs, ours + "__" + tag)
            if tag == "M":
                bs = add_part(f"{HAIR_DIR}/Hair_Beard.gltf", arm)
                for b in bs:
                    set_mat(b, make_mat(b.data.materials[0], "npc_hair"))
                    decimate(b, PART_TRIS["Beard"])
                join(bs, "Beard__M")
        # Our hats and extras, refitted.
        for g in gear_names:
            s = src_meshes.get(g)
            if s is None:
                log("no gear", g)
                continue
            c = s.copy()
            c.data = s.data.copy()
            bpy.context.scene.collection.objects.link(c)
            c.name = g + "__" + tag
            refit(c, src_reg, dst_reg, dst_h, arm)
            if g == "Scarf":
                trim_back_tail(c, dst_reg[1], dst_h)
        hats = [bpy.data.objects[g + "__" + tag] for g in gear_names
                if g.startswith(("Hat_", "Look")) and (g + "__" + tag) in bpy.data.objects]
        if npc:
            # Under a hat NPCs wear long or buzzed hair: copies of those, tucked in under every hat.
            tucked = []
            for style in ("Hair_Long", "Hair_Bald"):
                src = bpy.data.objects[style + "__" + tag]
                t = src.copy()
                t.data = src.data.copy()
                bpy.context.scene.collection.objects.link(t)
                t.name = t.data.name = style + "Hat__" + tag
                tucked.append(t)
            fit_hats(arm, head, hats, [], tucked)
        else:
            fit_hats(arm, head, hats, [])
        # Face +Y like our models (children follow; glTF import leaves quaternion mode).
        arm.rotation_mode = "XYZ"
        arm.rotation_euler = (0, 0, math.pi)
        bpy.context.view_layer.update()
        if actions is None:
            actions = make_clips(arm, NPC_CLIPS if npc else list(CLIP_FROM))
        put_clips(arm, actions)
        log(cid, tag, "tris", sum(tris(o) for o in bpy.data.objects if o.type == "MESH" and o.parent == arm))
    delete_objects(src_objs + [o for o in bpy.data.objects if o.name.startswith("UAL") or
                               (o.type == "MESH" and o.name in src_meshes)])
    delete_objects([ual])
    for o in list(bpy.data.objects):
        if o.type == "MESH" and (o.parent is None or not o.parent.name.startswith("Rig")):
            delete_objects([o])
    out = os.path.join(GAME, cid, cid + ".glb")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=out, export_format="GLB", export_apply=False, export_skins=True, export_animations=True,
        export_animation_mode="NLA_TRACKS", export_force_sampling=True, export_def_bones=False,
        export_yup=True, export_lights=False, export_cameras=False, export_image_format="AUTO",
        export_morph=False)
    log("built", out, round(os.path.getsize(out) / 1e6, 1), "MB")


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    for cid in args or ["player", "npc"]:
        build(cid)
