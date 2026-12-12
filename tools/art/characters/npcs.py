"""NPC variants. Every variant is its own mesh (a separate node in Godot) skinned
to the shared armature, so game/scripts/art/npc_look.gd can switch them on/off.

Mesh names (= Godot node names under Armature/Skeleton3D):
  Body                         always on
  Hair_Short Hair_Bun Hair_Braid Hair_Bald Hair_Curly Hair_Pony Hair_Long Hair_Bob
  Hat_Brim Hat_Cap Hat_Top Hat_Beanie Hat_Bandana
  Beard Moustache Glasses Pipe Flower
  Apron Scarf Bag ToolBelt LongCoat Vest Hammer
Tinted materials: npc_coat npc_trim npc_trousers npc_skin npc_nose npc_hair
  npc_hat npc_scarf npc_accent.
"""
import math

import bpy  # noqa: F401  (bpy first: it provides bmesh)
import bmesh
from mathutils import Vector

from kit import blob, box, cone, cyl, hexc, mat, torus
from people import HEAD_C, TORSO_W, face_point, face_rot, torso_at
from rig import add, along, by_z, ellipsoid_rings, lathe, mix, place, rigid, smooth, tube

SIDES = (("L", -1), ("R", 1))


def carve(obj, remove):
    """Apply obj's transform, then delete faces whose centre makes remove(co) true."""
    bpy.context.view_layer.objects.active = obj
    for o in bpy.context.selected_objects:
        o.select_set(False)
    obj.select_set(True)
    for m in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    dead = [f for f in bm.faces if remove(f.calc_center_median())]
    bmesh.ops.delete(bm, geom=dead, context="FACES")
    bm.to_mesh(obj.data)
    bm.free()
    return obj


def hair_shell(name, m, hairline=1.5, back=1.17, puff=1.0, sideburn=1.3):
    """A cap of hair over the head that leaves the face clear."""
    o = place(blob(name, m, size=(0.288 * puff, 0.272 * puff, 0.28 * puff), segs=24), (0, -0.014, HEAD_C.z + 0.012))

    def remove(co):
        if co.z < back:
            return True
        x = abs(co.x)
        line = hairline - 1.3 * x * x
        if co.y > 0.03 and co.z < line:
            return True
        if co.y > -0.06 and co.z < sideburn:
            return True
        return False
    return carve(o, remove)


def gear(p):
    hair, hat = p["hair"], p["hat"]
    accent = mat("npc_accent", hexc("#d9534f"), rough=0.7)
    # Plain NPC body bits: collar, buttons, belt.
    add(place(torus("collar", p["coat_dark"], major=0.135, minor=0.045), (0, 0, 1.06), (8, 0, 0), (1.05, 1, 0.9)),
        by_z([(1.05, "chest"), (1.12, "neck")]))
    for i, (z, y) in enumerate(((0.9, 0.193), (0.8, 0.22), (0.7, 0.236))):
        add(place(blob("button_%d" % i, p["brass"], size=(0.018, 0.012, 0.018), segs=8), (0.0, y, z)), TORSO_W)
    add(place(torus("belt", p["leather"], major=0.27, minor=0.026), (0, 0.006, 0.6), scale=(1.02, 0.9, 1.0)), "hips")
    add(place(box("buckle", p["brass"], size=(0.036, 0.012, 0.032), bevel=0.3), (0, 0.255, 0.6)), "hips")

    # --- Hair ------------------------------------------------------------
    add(hair_shell("Hair_Short", hair, hairline=1.52), "head", "Hair_Short")
    add(place(blob("short_quiff", hair, size=(0.12, 0.08, 0.06), segs=12), (0.05, 0.19, 1.56), (20, 0, -20)), "head", "Hair_Short")

    add(hair_shell("Hair_Bun", hair, hairline=1.5), "head", "Hair_Bun")
    add(place(blob("bun", hair, size=(0.11, 0.1, 0.1), segs=14), (0, -0.16, 1.6)), "head", "Hair_Bun")
    add(place(torus("bun_tie", accent, major=0.07, minor=0.018), (0, -0.12, 1.56), (-50, 0, 0)), "head", "Hair_Bun")

    add(hair_shell("Hair_Braid", hair, hairline=1.5, back=1.2), "head", "Hair_Braid")
    braid = []
    for i in range(5):
        c = Vector((0.0, -0.26 - 0.015 * i, 1.24 - 0.085 * i))
        braid.append(c)
        w = "head" if i < 2 else by_z([(1.0, "chest"), (1.12, "head")])
        add(place(blob("braid_%d" % i, hair, size=(0.05 - 0.004 * i, 0.045, 0.055), segs=10), c), w, "Hair_Braid")
    add(place(torus("braid_tie", accent, major=0.03, minor=0.012), braid[-1] + Vector((0, 0, -0.05))), "chest", "Hair_Braid")

    for s, sx in SIDES:
        add(place(blob("tuft_" + s, hair, size=(0.07, 0.13, 0.1), segs=12), (0.23 * sx, -0.07, 1.38)), "head", "Hair_Bald")
    add(place(blob("bald_back", hair, size=(0.2, 0.11, 0.1), segs=12), (0, -0.2, 1.32)), "head", "Hair_Bald")

    add(hair_shell("Hair_Curly", hair, hairline=1.54, puff=1.08), "head", "Hair_Curly")
    for i in range(14):
        a = 2 * math.pi * i / 14
        el = 0.35 + 0.5 * (i % 3) / 2
        d = Vector((math.cos(a) * math.cos(el), math.sin(a) * math.cos(el) - 0.15, math.sin(el) + 0.25)).normalized()
        if d.y > 0.55 and d.z < 0.6:
            continue
        c = HEAD_C + Vector((d.x * 0.3, d.y * 0.29, d.z * 0.29))
        add(place(blob("curl_%d" % i, hair, size=(0.085, 0.085, 0.08), segs=10), c), "head", "Hair_Curly")

    add(hair_shell("Hair_Pony", hair, hairline=1.52, back=1.22), "head", "Hair_Pony")
    pts = [(0, -0.24, 1.5, 0.05), (0, -0.3, 1.44, 0.06), (0, -0.31, 1.33, 0.055), (0, -0.29, 1.22, 0.04), (0, -0.27, 1.13, 0.015)]
    add(tube("pony", hair, pts, segs=10), "head", "Hair_Pony")
    add(place(torus("pony_tie", accent, major=0.045, minor=0.014), (0, -0.255, 1.49), (-40, 0, 0)), "head", "Hair_Pony")

    add(hair_shell("Hair_Long", hair, hairline=1.5, back=1.0, sideburn=1.0), "head", "Hair_Long")
    add(place(blob("long_back", hair, size=(0.27, 0.12, 0.2), segs=16), (0, -0.16, 1.1)), by_z([(1.0, "chest"), (1.16, "head")]), "Hair_Long")

    add(hair_shell("Hair_Bob", hair, hairline=1.5, back=1.16, sideburn=1.17, puff=1.04), "head", "Hair_Bob")
    add(place(blob("bob_fringe", hair, size=(0.2, 0.07, 0.06), segs=14), face_point(0, 1.5, 0.0)), "head", "Hair_Bob")

    # --- Hats -------------------------------------------------------------
    add(place(cyl("hatb_brim", hat, r=0.43, depth=0.03, verts=24), (0, -0.01, 1.53), (-4, 0, 0)), "head", "Hat_Brim")
    add(lathe("hatb_crown", hat, [(1.53, 0.25, 0.24), (1.66, 0.235, 0.225), (1.74, 0.2, 0.19), (1.76, 0.12, 0.11)],
              segs=20, center=(0, -0.02)), "head", "Hat_Brim")
    add(place(torus("hatb_band", p["coat_dark"], major=0.245, minor=0.024), (0, -0.02, 1.565)), "head", "Hat_Brim")
    add(place(blob("hatb_feather", p["scarf2"], size=(0.03, 0.12, 0.025), segs=10), (0.22, -0.08, 1.62), (40, 0, -15)), "head", "Hat_Brim")

    add(place(blob("hatc_dome", hat, size=(0.295, 0.29, 0.2), segs=20), (0, -0.02, 1.5)), "head", "Hat_Cap")
    add(place(blob("hatc_peak", hat, size=(0.2, 0.13, 0.022), segs=16), (0, 0.25, 1.48), (-14, 0, 0)), "head", "Hat_Cap")
    add(place(blob("hatc_button", p["brass"], size=(0.034, 0.034, 0.02), segs=8), (0, -0.02, 1.7)), "head", "Hat_Cap")

    add(lathe("hatt_crown", hat, [(1.5, 0.22, 0.21), (1.6, 0.205, 0.195), (1.76, 0.21, 0.2), (1.86, 0.225, 0.215), (1.87, 0.2, 0.19)],
              segs=22, center=(0, -0.02)), "head", "Hat_Top")
    add(place(cyl("hatt_brim", hat, r=0.33, depth=0.025, verts=24), (0, -0.02, 1.5), scale=(1, 0.95, 1)), "head", "Hat_Top")
    add(place(torus("hatt_band", p["coat_dark"], major=0.21, minor=0.03), (0, -0.02, 1.57), scale=(1, 0.96, 1)), "head", "Hat_Top")
    for s, sx in SIDES:
        add(place(torus("hatt_goggle_" + s, p["brass"], major=0.045, minor=0.016), (0.07 * sx, 0.18, 1.6), (90, 0, 0)), "head", "Hat_Top")
        add(place(blob("hatt_lens_" + s, p["glass"], size=(0.038, 0.016, 0.038), segs=12), (0.07 * sx, 0.185, 1.6)), "head", "Hat_Top")

    add(place(blob("beanie", hat, size=(0.29, 0.28, 0.24), segs=20), (0, -0.02, 1.44)), "head", "Hat_Beanie")
    add(place(torus("beanie_cuff", hat, major=0.275, minor=0.04), (0, -0.01, 1.44), (8, 0, 0), (1.03, 1.0, 1.0)), "head", "Hat_Beanie")
    add(place(blob("beanie_pom", p["white"], size=(0.075, 0.075, 0.075), segs=12), (0, -0.04, 1.71)), "head", "Hat_Beanie")
    # beanie: keep the face clear by carving the dome
    carve(bpy.data.objects["beanie"], lambda co: co.z < 1.44 or (co.y > 0.05 and co.z < 1.47))

    add(place(blob("bandana", hat, size=(0.29, 0.28, 0.22), segs=20), (0, -0.02, 1.42)), "head", "Hat_Bandana")
    carve(bpy.data.objects["bandana"], lambda co: co.z < 1.44 + 0.25 * max(0.0, -co.y) or (co.y > 0.0 and co.z < 1.47))
    add(place(blob("bandana_knot", hat, size=(0.05, 0.04, 0.04), segs=10), (0, -0.28, 1.45)), "head", "Hat_Bandana")
    for s, sx in SIDES:
        add(place(box("bandana_tail_" + s, hat, size=(0.03, 0.012, 0.07), bevel=0.5), (0.04 * sx, -0.29, 1.38), (10, 0, 20 * sx)), "head", "Hat_Bandana")

    # --- Face extras ---------------------------------------------------------
    add(place(blob("beard", hair, size=(0.22, 0.13, 0.15), segs=16), (0, 0.13, 1.16)), "head", "Beard")
    for s, sx in SIDES:
        add(place(blob("beard_side_" + s, hair, size=(0.07, 0.1, 0.13), segs=12), (0.2 * sx, 0.04, 1.24)), "head", "Beard")
        q = face_point(0.04 * sx, 1.268, 0.006)
        add(place(blob("moustache_" + s, hair, size=(0.045, 0.022, 0.022), segs=10), q, (0, 18 * sx, 0)), "head", "Beard")
        q2 = face_point(0.045 * sx, 1.268, 0.008)
        add(place(blob("mst_" + s, hair, size=(0.052, 0.022, 0.024), segs=10), q2, (0, 22 * sx, -10 * sx)), "head", "Moustache")
        add(place(blob("mst_curl_" + s, hair, size=(0.02, 0.02, 0.022), segs=8), q2 + Vector((0.05 * sx, -0.012, 0.02))), "head", "Moustache")
    for s, sx in SIDES:
        q = face_point(0.1 * sx, 1.355, 0.03)
        add(place(torus("glass_rim_" + s, p["brass"], major=0.062, minor=0.011), q, (face_rot(0.1 * sx, 1.355)[0] - 90, 0, face_rot(0.1 * sx, 1.355)[2])), "head", "Glasses")
        add(place(cyl("glass_arm_" + s, p["brass"], r=0.008, depth=0.24, verts=6), (0.25 * sx, 0.06, 1.37), (90, 0, 0)), "head", "Glasses")
    add(place(box("glass_bridge", p["brass"], size=(0.03, 0.008, 0.008), bevel=0.3), face_point(0, 1.37, 0.03)), "head", "Glasses")

    pq = face_point(0.05, 1.24, 0.0)
    add(place(cyl("pipe_stem", p["leather_dk"], r=0.009, depth=0.12, verts=6), pq, (-80, 0, -25)), "head", "Pipe")
    bowl = pq + Vector((0.05, 0.1, -0.03))
    add(place(cyl("pipe_bowl", p["wood"], r=0.025, depth=0.06, verts=10), bowl), "head", "Pipe")
    add(place(cyl("pipe_ash", p["iron"], r=0.019, depth=0.004, verts=10), bowl + Vector((0, 0, 0.058))), "head", "Pipe")

    fc = Vector((-0.24, 0.06, 1.5))
    for i in range(5):
        a = 2 * math.pi * i / 5
        add(place(blob("petal_%d" % i, p["flower"], size=(0.03, 0.016, 0.03), segs=8), fc + Vector((math.cos(a) * 0.03, 0.0, math.sin(a) * 0.03)), (0, 0, 70)), "head", "Flower")
    add(place(blob("flower_c", p["flower_c"], size=(0.018, 0.018, 0.018), segs=8), fc + Vector((-0.012, 0.0, 0))), "head", "Flower")
    add(place(blob("flower_leaf", p["leaf"], size=(0.04, 0.012, 0.018), segs=8), fc + Vector((0.01, -0.04, -0.03)), (0, 0, 60)), "head", "Flower")

    # --- Clothes ---------------------------------------------------------------
    apm = mat("apron", hexc("#f1e6cf"), rough=0.9)
    pts = []
    for i in range(9):
        z = 0.95 - 0.55 * i / 8
        q = torso_at(max(0.46, z), math.pi / 2, 0.01)
        pts.append((0, q.y if z >= 0.46 else 0.25 + (0.46 - z) * 0.1, z, 0.15 if z < 0.62 else 0.11))
    add(tube("apron", apm, pts, segs=12, flat=0.12, turn=True),
        mix(TORSO_W, lambda co: {"thigh_L": 0.5, "thigh_R": 0.5}, lambda co: smooth(0.5, 0.36, co.z) * 0.6), "Apron")
    add(place(box("apron_pocket", mat("apron_pocket", hexc("#ddcca8"), rough=0.9), size=(0.08, 0.01, 0.045), bevel=0.4), (0, 0.27, 0.52)), "hips", "Apron")
    strap = [(*torso_at(z, a, 0.008), 0.012) for z, a in ((0.95, 0.55 * math.pi), (1.0, 0.35 * math.pi), (1.03, 0.0), (1.0, -0.4 * math.pi), (0.95, -0.5 * math.pi))]
    add(tube("apron_strap", apm, strap, segs=6), TORSO_W, "Apron")

    sw = by_z([(1.05, "chest"), (1.12, "neck")])
    add(place(torus("npc_scarf", p["scarf"], major=0.15, minor=0.06), (0, 0, 1.07), (8, 0, 0), (1.05, 1, 1)), sw, "Scarf")
    add(place(blob("npc_scarf_knot", p["scarf"], size=(0.06, 0.05, 0.055), segs=10), (-0.09, 0.15, 1.04)), "chest", "Scarf")
    tail = [(-0.09 - 0.02 * u, 0.17 + 0.03 * u, 1.02 - 0.24 * u, 0.045) for u in (i / 6 for i in range(7))]
    add(tube("npc_scarf_tail", p["scarf"], tail, segs=8, flat=0.3), TORSO_W, "Scarf")

    strap = []
    for i in range(33):
        a = 2 * math.pi * i / 32
        z = 0.8 + 0.17 * math.cos(a)
        strap.append((*torso_at(z, a, 0.012), 0.018))
    add(tube("bag_strap", p["leather_dk"], strap, segs=6, flat=0.4, caps=False), TORSO_W, "Bag")
    add(place(box("bag", accent, size=(0.05, 0.12, 0.1), bevel=0.45), (-0.31, 0.0, 0.62)), "satchel", "Bag")
    add(place(box("bag_flap", p["leather_dk"], size=(0.012, 0.122, 0.06), bevel=0.45), (-0.36, 0.0, 0.66)), "satchel", "Bag")

    add(place(torus("toolbelt", p["leather_dk"], major=0.282, minor=0.03), (0, 0.006, 0.53), (4, 0, 0), (1.02, 0.9, 1)), "hips", "ToolBelt")
    for s, sx in SIDES:
        add(place(box("pouch_" + s, p["leather"], size=(0.05, 0.035, 0.055), bevel=0.4), (0.2 * sx, 0.17, 0.48), (0, 0, -40 * sx)), "hips", "ToolBelt")
    add(place(cyl("wrench", p["iron"], r=0.012, depth=0.18, verts=6), (0.27, 0.06, 0.38), (0, 8, 0)), "hips", "ToolBelt")
    add(place(torus("wrench_head", p["iron"], major=0.025, minor=0.01), (0.272, 0.06, 0.37), (90, 0, 0)), "hips", "ToolBelt")

    def coat_w(co):
        k = smooth(0.48, 0.3, co.z) * smooth(0.0, 0.1, abs(co.x)) * 0.7
        side = "thigh_L" if co.x < 0 else "thigh_R"
        return {"hips": 1 - k, side: k}
    add(lathe("longcoat", p["coat"], [(0.22, 0.31, 0.27), (0.3, 0.305, 0.265), (0.4, 0.292, 0.252), (0.48, 0.282, 0.244), (0.5, 0.27, 0.235)],
              segs=24, cap_top=False, cap_bottom=False), coat_w, "LongCoat")
    add(place(torus("longcoat_hem", p["coat_dark"], major=0.31, minor=0.018), (0, 0, 0.225), scale=(1, 0.87, 1)), coat_w, "LongCoat")

    vm = p["coat_dark"]
    for s, sx in SIDES:
        pts = [(*torso_at(z, math.pi / 2 - sx * a, 0.012), 0.07) for z, a in ((1.0, 0.3), (0.85, 0.55), (0.7, 0.7), (0.56, 0.75))]
        add(tube("vest_" + s, vm, pts, segs=10, flat=0.18, turn=True), TORSO_W, "Vest")

    # A hammer for the tending idle.
    add(place(cyl("hammer_handle", p["wood"], r=0.014, depth=0.25, verts=8), (0.255, 0.02, 0.36)), "hand_R", "Hammer")
    add(place(box("hammer_head", p["iron"], size=(0.03, 0.065, 0.03), bevel=0.3), (0.255, 0.02, 0.37)), "hand_R", "Hammer")
