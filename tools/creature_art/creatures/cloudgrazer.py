"""Cloudgrazer: a round, woolly sky grazer like a little walking cloud, with wing-shaped ears.
When its wool is dry it floats gently on the wind."""
import math
from kit import *


def build():
    wool = mat("cgz_wool", hexc("#fbfbff"), rough=0.95)
    wool2 = mat("cgz_wool_shade", hexc("#dfe6f7"), rough=0.95)
    face_m = mat("cgz_face", hexc("#7d8fc4"), rough=0.75)
    muzzle_m = mat("cgz_muzzle", hexc("#a9b8e6"), rough=0.75)
    nose = mat("cgz_nose", hexc("#3b3f66"), rough=0.4)
    feather = mat("cgz_feather", hexc("#ffffff"), rough=0.8)
    tipf = mat("cgz_feather_tip", hexc("#9fd0ef"), rough=0.7)
    hoof = mat("cgz_hoof", hexc("#4a5280"), rough=0.5)
    blush = mat("cgz_blush", hexc("#f6a8c0"), rough=0.7)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.6), root)
    blob("core", wool, body, size=(0.42, 0.5, 0.38))
    # Cloud puffs all round the body.
    n = 34
    for i in range(n):
        z = 1 - 2 * (i + 0.5) / n
        if z < -0.55:
            continue
        r = math.sqrt(1 - z * z)
        th = i * 2.39996
        nx, ny = r * math.cos(th), r * math.sin(th)
        if ny > 0.75 and abs(z) < 0.5:
            continue  # head goes there
        s = 0.16 + 0.05 * ((i * 7) % 3) / 2
        blob("puff%02d" % i, wool2 if i % 5 == 0 else wool, body, loc=(0.4 * nx, 0.48 * ny, 0.36 * z), size=(s, s, s * 0.9), segs=16)
    tail = pivot("Tail", (0, -0.55, 0.1), body)
    blob("tail", wool, tail, loc=(0, -0.05, 0), size=(0.1, 0.1, 0.1), segs=16)

    head = pivot("Head", (0, 0.56, 0.05), body)
    blob("face", face_m, head, loc=(0, 0.05, 0.0), size=(0.2, 0.18, 0.2))
    blob("muzzle", muzzle_m, head, loc=(0, 0.18, -0.07), size=(0.13, 0.09, 0.09))
    blob("nose", nose, head, loc=(0, 0.26, -0.04), size=(0.04, 0.015, 0.025), segs=12)
    for k, (x, z) in enumerate(((0, 0.17), (0.09, 0.14), (-0.09, 0.14), (0.0, 0.08))):
        blob("cap%d" % k, wool, head, loc=(x, 0.03, z), size=(0.1, 0.1, 0.08), segs=16)
    ears = []
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.1 * sx, 0.17, 0.04), r=0.04, look=(0.5 * sx, 1, 0))
        blob("blush_" + side, blush, head, loc=(0.14 * sx, 0.15, -0.04), size=(0.03, 0.015, 0.02))
        # Wing-shaped ears: a little fan of feathers.
        ear = pivot("Ear_" + side, (0.17 * sx, 0.02, 0.12), head, rot=(0, -25 * sx, 0))
        for k, (a, ln) in enumerate(((10, 0.3), (30, 0.25), (50, 0.19))):
            blob("ear_%s%d" % (side, k), feather, ear, loc=(sx * ln * 0.5 * math.cos(math.radians(a)), -0.02 * k, ln * 0.5 * math.sin(math.radians(a))),
                 size=(ln * 0.55, 0.035, 0.05), rot=(0, -a * sx, 0), segs=14)
        blob("ear_tip_" + side, tipf, ear, loc=(sx * 0.29, 0.0, 0.05), size=(0.045, 0.035, 0.04), segs=12)
        ears.append(ear)

    legs = {}
    for name, x, y in (("FL", 0.2, 0.25), ("FR", -0.2, 0.25), ("BL", 0.2, -0.25), ("BR", -0.2, -0.25)):
        leg = pivot("Leg_" + name, (x, y, 0.3), root)
        cyl("leg_" + name, face_m, leg, loc=(0, 0, -0.28), r=0.055, depth=0.28, verts=12)
        cyl("hoof_" + name, hoof, leg, loc=(0, 0.005, -0.3), r=0.065, depth=0.06, verts=12)
        legs[name] = leg

    band = pivot("Bandage", (0, 0, 0), legs["FL"])
    cyl("bandage_wrap", bandage, band, loc=(0, 0, -0.2), r=0.065, depth=0.06, verts=12)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    el, er = ears

    idle = Anim("idle")  # breathing, chewing, ears fluttering
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t), 1 + 0.02 * math.sin(t), 1 + 0.03 * math.sin(t)))
    idle.rot(head, lambda t: (4 * math.sin(t * 4), 0, 15 * math.sin(t - 1.25) ** 3))
    idle.rot(el, lambda t: (0, -15 * math.sin(t * 6) * max(0, math.sin(t)), 0))
    idle.rot(er, lambda t: (0, 15 * math.sin(t * 6) * max(0, math.sin(t)), 0))
    idle.rot(tail, lambda t: (0, 0, 15 * math.sin(t * 2)))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # a bouncy, springy trot, like a cloud bobbing along
    walk.loc(body, lambda t: (0, 0, 0.04 * abs(math.sin(t * 2))))
    walk.scl(body, lambda t: (1 + 0.03 * math.cos(t * 4), 1, 1 - 0.03 * math.cos(t * 4)))
    walk.rot(head, lambda t: (5 * math.sin(t * 4), 0, 0))
    walk.rot(el, lambda t: (0, -20 * math.sin(t * 4), 0))
    walk.rot(er, lambda t: (0, 20 * math.sin(t * 4), 0))
    for name, ph in (("FL", 0), ("BR", 0), ("FR", math.pi), ("BL", math.pi)):
        walk.rot(legs[name], lambda t, ph=ph: (-30 * math.sin(t * 2 + ph), 0, 0))
        walk.loc(legs[name], lambda t, ph=ph: (0, 0, 0.04 * max(0, math.sin(t * 2 + ph))))

    sleep = Anim("sleep")  # settled like a cloud on a hilltop
    sleep.loc(body, lambda t: (0, 0, -0.24 + 0.005 * math.sin(t)))
    sleep.scl(body, lambda t: (1.08 + 0.02 * math.sin(t), 1.04, 0.92 + 0.02 * math.sin(t)))
    sleep.loc(head, lambda t: (0, -0.04, -0.1))
    sleep.rot(head, lambda t: (15, 0, 0))
    sleep.rot(el, lambda t: (0, 40, 0))
    sleep.rot(er, lambda t: (0, -40, 0))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for name in legs:
        sleep.loc(legs[name], lambda t: (0, 0, -0.22))
        sleep.scl(legs[name], lambda t: (1, 1, 0.25))

    fly = Anim("fly")  # floating on the wind, legs dangling, ears flapping
    fly.loc(body, lambda t: (0, 0, 0.35 + 0.05 * math.sin(t * 2)))
    fly.rot(body, lambda t: (4 * math.sin(t * 2), 0, 5 * math.sin(t)))
    fly.rot(head, lambda t: (-8, 0, 0))
    fly.rot(el, lambda t: (0, -35 * math.sin(t * 6), 0))
    fly.rot(er, lambda t: (0, 35 * math.sin(t * 6), 0))
    for name, ph in (("FL", 0), ("BR", 0.6), ("FR", 1.2), ("BL", 1.8)):
        fly.loc(legs[name], lambda t: (0, 0, 0.35 + 0.05 * math.sin(t * 2)))
        fly.rot(legs[name], lambda t, ph=ph: (12 * math.sin(t * 2 + ph), 0, 0))

    animate([idle, walk, sleep, fly])
