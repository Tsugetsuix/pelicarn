"""Crew portraits from the game's character models, dressed in a proposed grounded costume palette.

python characters.py [ids...]  -> CONCEPT_OUT/chars/<id>.png (transparent)
Reads the hand-picked looks (head, hair, hat, extras) from game/scripts/art/npc_look.gd PEOPLE,
but colours come from COSTUMES below: the palette proposal shown on the sheet.
"""
import math
import os
import re
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(__file__))
import kit  # noqa: E402

SKINS = ["e0aa86", "cf956d", "b07650", "885435", "e8b994", "6a4029"]
HAIR = ["7a4426", "2e2420", "c98a3d", "c9c4bc", "a8442a", "e3c77a", "4a3326"]

# Proposed costume palettes: earthy bases, one warm accent each, brass and leather shared.
COSTUMES = {
    "maren": dict(coat="3f5a6e", hat="d9a63c", trousers="4a3a2e", scarf="b5523a", accent="8a6a4a", apron="d8ccb2", trim="2c2a28"),
    "bo": dict(coat="e6dccb", hat="b5523a", trousers="5a4a3a", scarf="c98a3d", accent="7a5a3a", apron="f0ebe0", trim="6a4a30"),
    "nell": dict(coat="4f5a52", hat="3a3430", trousers="4a3e34", scarf="c98a3d", accent="9a6a2a", apron="c8b89a", trim="2a2420"),
    "archivist": dict(coat="5a3f5a", hat="3a2e3a", trousers="3a3430", scarf="b89a5a", accent="7a5a3a", apron="d8ccb2", trim="c9a45a"),
    "ada": dict(coat="ece6da", hat="3f6a6a", trousers="3e4a52", scarf="5a8a8a", accent="6a5a4a", apron="f0ebe0", trim="3f6a6a"),
    "juno": dict(coat="6a5a3a", hat="4a3a2a", trousers="3e3a36", scarf="3f6a7a", accent="8a5a3a", apron="d8ccb2", trim="2a2a2a"),
}
ROLES = {"maren": "Old Maren, fisher", "bo": "Bo, cook", "nell": "Nell, engineer", "archivist": "Archivist Wren",
         "ada": "Dr. Ada, ship's doctor", "juno": "Juno, navigator"}
HIDE_ALWAYS = ["Icosphere", "Hammer"]
EXTRAS = ["Apron", "Bag", "Beard", "Flower", "Glasses", "LongCoat", "Moustache", "Pipe", "Scarf", "ToolBelt", "Vest", "Hammer"]


def _people():
    src = open(os.path.join(kit.GAME, "scripts", "art", "npc_look.gd")).read()
    out = {}
    for m in re.finditer(r'"(\w+)":\s*\{(.*?)\},?\s*\n(?=\t"|\})', src, re.S):
        body = m.group(2)
        d = {}
        for k in ("head", "hair_style", "hat_style", "idle"):
            mm = re.search(rf'"{k}":\s*"(\w+)"', body)
            if mm:
                d[k] = mm.group(1)
        for k in ("hair", "skin"):
            mm = re.search(rf'"{k}":\s*(\d+)', body)
            if mm:
                d[k] = int(mm.group(1))
        mm = re.search(r'"extras":\s*\[([^\]]*)\]', body)
        d["extras"] = re.findall(r'"(\w+)"', mm.group(1)) if mm else []
        out[m.group(1)] = d
    return out


def hexc(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(v ** 2.2 for v in c)


def set_col(mat, hx, rough=None):
    if not mat or not mat.use_nodes:
        return
    b = mat.node_tree.nodes.get("Principled BSDF")
    if not b:
        return
    # drop any vertex-colour / texture link so the flat colour shows
    for l in list(b.inputs["Base Color"].links):
        mat.node_tree.links.remove(l)
    b.inputs["Base Color"].default_value = (*hexc(hx), 1)
    if rough is not None:
        b.inputs["Roughness"].default_value = rough


def dress(root, look, cos):
    objs = [o for o in root.children_recursive if o.type == "MESH"]
    show = {look.get("head", "Head_A"), look.get("hair_style", "Hair_Short"), "Body"}
    if look.get("hat_style"):
        show.add(look["hat_style"])
    show |= set(look.get("extras", []))
    for o in objs:
        base = o.name.split(".")[0]
        if base in HIDE_ALWAYS or base.startswith(("Head_", "Hair_", "Hat_")) or base in EXTRAS:
            o.hide_render = base not in show
    skin = SKINS[look.get("skin", 0)]
    hair = HAIR[look.get("hair", 0)]
    for o in objs:
        for m in o.data.materials:
            if not m:
                continue
            n = m.name.split(".")[0]
            if n == "npc_coat":
                set_col(m, cos["coat"], 0.8)
            elif n == "npc_hat":
                set_col(m, cos["hat"], 0.8)
            elif n == "npc_skin" or n == "npc_nose":
                set_col(m, skin, 0.6)
            elif n == "npc_hair":
                set_col(m, hair, 0.7)
            elif n == "npc_trousers":
                set_col(m, cos["trousers"], 0.85)
            elif n == "npc_scarf":
                set_col(m, cos["scarf"], 0.85)
            elif n == "npc_accent":
                set_col(m, cos["accent"], 0.7)
            elif n == "npc_trim":
                set_col(m, cos["trim"], 0.6)
            elif n == "apron":
                set_col(m, cos["apron"], 0.9)


def pose(root, idle):
    for o in [root] + list(root.children_recursive):
        if o.type == "ARMATURE":
            act = None
            for a in bpy.data.actions:
                if a.name.lower().startswith(idle) or a.name.lower() == idle:
                    act = a
                    break
            if act is None:
                for a in bpy.data.actions:
                    if "idle" in a.name.lower():
                        act = a
                        break
            if act:
                o.animation_data_create()
                o.animation_data.action = act
                try:
                    slot = act.slots[0] if hasattr(act, "slots") and len(act.slots) else None
                    if slot is not None:
                        o.animation_data.action_slot = slot
                except Exception:
                    pass
                bpy.context.scene.frame_set(int(act.frame_range[0] + 6))


def shoot(pid, look, cos):
    kit.reset()
    kit.flat_world((0.55, 0.60, 0.70), 0.5)
    kit.sun(elev=35, azim=-140, energy=4.0, color=(1.0, 0.84, 0.66))
    kit.sun(elev=20, azim=60, energy=2.0, color=(0.6, 0.72, 1.0), angle=10, name="Rim")
    root = kit.import_glb(os.path.join(kit.GAME, "assets", "characters", "npc", "npc.glb"), pid)
    # importing keeps actions; import_glb cleared them on objects, so re-pose
    dress(root, look, cos)
    pose(root, look.get("idle", "idle"))
    bpy.context.view_layer.update()
    mn, mx = kit.bounds(root)
    c = (mn + mx) / 2
    hgt = (mx - mn).z
    cam = kit.camera((0, 0, 0), (0, 0, 0), 60)
    d = Vector((-0.55, 1.0, 0.12)).normalized()
    cam.location = c + d * hgt * 1.55
    cam.rotation_euler = (c - cam.location).to_track_quat("-Z", "Y").to_euler()
    kit.render(os.path.join("chars", pid), 700, 1000, samples=32, transparent=True)


if __name__ == "__main__":
    os.makedirs(os.path.join(kit.OUT, "chars"), exist_ok=True)
    people = _people()
    ids = sys.argv[1:] or list(COSTUMES)
    for pid in ids:
        shoot(pid, people.get(pid, {}), COSTUMES[pid])
