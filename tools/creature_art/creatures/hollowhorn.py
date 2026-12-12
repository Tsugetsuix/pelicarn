"""Hollowhorn (invented, legendary): a huge, ancient woodland stag, so old that
little oak trees grow from its great antlers. Mossy back, a pale shaggy ruff,
gentle eyes, big hooves and a few glowing toadstools tucked in the moss."""
import math
from kit import *


def build():
    coat = mat("hollowhorn_coat", hexc("#7a5e42"), rough=0.85)
    dark = mat("hollowhorn_dark", hexc("#5a4230"), rough=0.85)
    ruff = mat("hollowhorn_ruff", hexc("#e2d2ae"), rough=0.9)
    moss = mat("hollowhorn_moss", hexc("#6fae4a"), rough=0.9)
    moss2 = mat("hollowhorn_moss2", hexc("#8fc85a"), rough=0.9)
    antler = mat("hollowhorn_antler", hexc("#c9b08a"), rough=0.7)
    bark = mat("hollowhorn_bark", hexc("#6a4a30"), rough=0.85)
    leaf = mat("hollowhorn_leaf", hexc("#58b04a"), rough=0.8)
    leaf2 = mat("hollowhorn_leaf2", hexc("#9ad25e"), rough=0.8)
    hoof = mat("hollowhorn_hoof", hexc("#3a302c"), rough=0.5)
    nose = mat("hollowhorn_nose", hexc("#2a2224"), rough=0.35)
    shroom = mat("hollowhorn_shroom", hexc("#ffb08a"), rough=0.5, emit=0.8)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 1.35), root)
    blob("torso", coat, body, size=(0.45, 0.85, 0.46))
    blob("belly", dark, body, loc=(0, 0, -0.2), size=(0.38, 0.7, 0.28))
    blob("chest_ruff", ruff, body, loc=(0, 0.62, 0.05), size=(0.36, 0.34, 0.44))
    for i, (x, y, z, r) in enumerate(((0.0, 0.2, 0.42, 0.3), (0.18, -0.25, 0.38, 0.26), (-0.2, -0.05, 0.38, 0.24),
                                      (0.05, -0.55, 0.32, 0.22), (-0.12, 0.45, 0.36, 0.2), (0.25, 0.25, 0.3, 0.16))):
        blob("moss%d" % i, moss if i % 2 == 0 else moss2, body, loc=(x, y, z), size=(r, r * 1.2, r * 0.35))
    for i, (x, y, z) in enumerate(((0.12, 0.05, 0.53), (0.16, 0.12, 0.5), (-0.22, -0.32, 0.47))):
        s = pivot("Shroom%d" % i, (x, y, z), body)
        cyl("shroom_stem%d" % i, ruff, s, r=0.018, depth=0.07, verts=8)
        blob("shroom_cap%d" % i, shroom, s, loc=(0, 0, 0.07), size=(0.05, 0.05, 0.025), segs=12)
    tail = pivot("Tail", (0, -0.82, 0.2), body, rot=(-30, 0, 0))
    blob("tail", ruff, tail, loc=(0, -0.05, -0.06), size=(0.1, 0.08, 0.14))

    neck = pivot("Neck", (0, 0.65, 0.25), body, rot=(-35, 0, 0))
    cone("neck", coat, neck, r1=0.3, r2=0.22, depth=0.6, scale=(1, 0.9, 1), verts=16)
    blob("neck_ruff", ruff, neck, loc=(0, 0.12, 0.2), size=(0.24, 0.18, 0.32))
    head = pivot("Head", (0, 0.0, 0.62), neck, rot=(35, 0, 0))
    blob("head", coat, head, size=(0.31, 0.34, 0.29))
    snout = pivot("Snout", (0, 0.3, -0.08), head)
    cone("snout", dark, snout, r1=0.16, r2=0.11, depth=0.22, rot=(-100, 0, 0), scale=(1, 0.85, 1), verts=16)
    blob("nose", nose, snout, loc=(0, 0.22, -0.02), size=(0.09, 0.05, 0.06))
    blob("beard", ruff, snout, loc=(0, 0.06, -0.15), size=(0.1, 0.12, 0.08))
    ears = []
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.21 * sx, 0.18, 0.07), r=0.08, look=(0.6 * sx, 1, 0))
        ear = pivot("Ear_" + side, (0.24 * sx, -0.06, 0.12), head, rot=(0, -60 * sx, 0))
        blob("ear_" + side, coat, ear, loc=(0, 0, 0.13), size=(0.07, 0.03, 0.14))
        blob("ear_in_" + side, ruff, ear, loc=(0, 0.015, 0.13), size=(0.045, 0.02, 0.1))
        ears.append(ear)

    # Antlers: branching beams with little trees growing from the tips.
    def seg(name, parent, loc, rot, length, r, r2=None):
        p = pivot(name, loc, parent, rot=rot)
        cone(name.lower() + "_bone", antler, p, r1=r, r2=r2 if r2 is not None else r * 0.75, depth=length, verts=10)
        return p

    def tree(name, parent, loc, size):
        t = pivot(name, loc, parent)
        cyl(name.lower() + "_trunk", bark, t, r=size * 0.12, depth=size * 0.7, verts=8)
        blob(name.lower() + "_crown", leaf, t, loc=(0, 0, size * 0.85), size=(size * 0.45, size * 0.45, size * 0.4), segs=16)
        blob(name.lower() + "_crown2", leaf2, t, loc=(size * 0.2, size * 0.1, size * 1.1), size=(size * 0.3, size * 0.3, size * 0.27), segs=12)
        return t

    antlers = []
    for side, sx in SIDES:
        a = pivot("Antler_" + side, (0.13 * sx, -0.06, 0.23), head)
        b1 = seg("Beam1_" + side, a, (0, 0, 0), (-15, 35 * sx, 0), 0.45, 0.095)
        b2 = seg("Beam2_" + side, b1, (0, 0, 0.45), (-20, -15 * sx, 0), 0.4, 0.072)
        b3 = seg("Beam3_" + side, b2, (0, 0, 0.4), (25, -20 * sx, 0), 0.35, 0.055)
        seg("Tine1_" + side, b1, (0, 0, 0.18), (-70, 0, 0), 0.25, 0.055)  # brow tine forward
        t2 = seg("Tine2_" + side, b2, (0, 0, 0.2), (0, 45 * sx, 0), 0.28, 0.048)
        seg("Tine3_" + side, b3, (0, 0, 0.18), (-45, -30 * sx, 0), 0.22, 0.04)
        tree("Tree1_" + side, b3, (0, 0, 0.3), 0.6)
        tree("Tree2_" + side, t2, (0, 0, 0.24), 0.42)
        antlers.append(a)

    legs = {}
    for name, x, y in (("FL", 0.27, 0.55), ("FR", -0.27, 0.55), ("BL", 0.28, -0.55), ("BR", -0.28, -0.55)):
        leg = pivot("Leg_" + name, (x, y, 1.15), root)
        blob("thigh_" + name, coat, leg, loc=(0, 0, 0.0), size=(0.17, 0.2, 0.3))
        cyl("leg_" + name, coat, leg, loc=(0, 0, -1.08), r=0.11, depth=1.0, verts=12)
        blob("fetlock_" + name, ruff, leg, loc=(0, 0, -0.98), size=(0.14, 0.14, 0.09))
        cone("hoof_" + name, hoof, leg, loc=(0, 0.02, -1.15), r1=0.12, r2=0.09, depth=0.12, verts=12)
        legs[name] = leg
    band = pivot("Bandage", (0, 0, 0), legs["FL"])
    torus("bandage_wrap", bandage, band, loc=(0, 0, -0.6), major=0.12, minor=0.035)
    torus("bandage_wrap2", bandage, band, loc=(0, 0, -0.51), major=0.12, minor=0.035)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    el, er = ears

    idle = Anim("idle")  # slow, calm breathing; a long look around
    idle.scl(body, lambda t: (1 + 0.015 * math.sin(t), 1, 1 + 0.02 * math.sin(t)))
    idle.rot(neck, lambda t: (5 * math.sin(t), 0, 12 * math.sin(t)))
    idle.rot(head, lambda t: (-4 * math.sin(t), 0, 10 * math.sin(t) ** 3))
    idle.rot(el, lambda t: (0, 15 * max(0, math.sin(t * 3)) ** 6, 0))
    idle.rot(er, lambda t: (0, -15 * max(0, math.sin(t * 3 + 2)) ** 6, 0))
    idle.rot(tail, lambda t: (12 * max(0, math.sin(t * 2)) ** 4, 0, 0))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # slow, stately stride
    walk.loc(body, lambda t: (0, 0, 0.03 * abs(math.sin(t * 2))))
    walk.rot(body, lambda t: (0, 2 * math.sin(t * 2), 2 * math.sin(t * 2)))
    walk.rot(neck, lambda t: (4 * math.sin(t * 4), 0, -3 * math.sin(t * 2)))
    walk.rot(head, lambda t: (-3 * math.sin(t * 4), 0, 0))
    for name, ph in (("FL", 0), ("BL", math.pi * 0.5), ("FR", math.pi), ("BR", math.pi * 1.5)):
        walk.rot(legs[name], lambda t, ph=ph: (-20 * math.sin(t * 2 + ph), 0, 0))
        walk.loc(legs[name], lambda t, ph=ph: (0, 0, 0.06 * max(0, math.sin(t * 2 + ph))))

    sleep = Anim("sleep")  # lying down, chin resting on the moss
    sleep.loc(body, lambda t: (0, 0, -0.85))
    sleep.scl(body, lambda t: (1.04 + 0.02 * math.sin(t), 1, 0.96 + 0.02 * math.sin(t)))
    sleep.rot(neck, lambda t: (-38 + 2 * math.sin(t), 0, -12))
    sleep.loc(neck, lambda t: (0, 0.05, -0.1))
    sleep.rot(head, lambda t: (30, 0, -8))
    sleep.rot(el, lambda t: (-30, 0, 0))
    sleep.rot(er, lambda t: (-30, 0, 0))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for name, leg in legs.items():
        front = name[0] == "F"
        sleep.loc(leg, lambda t: (0, 0, -0.85))
        sleep.rot(leg, lambda t, front=front: (-88 if front else 88, 0, 0))
        sleep.scl(leg, lambda t: (1, 1, 0.42))

    animate([idle, walk, sleep])
