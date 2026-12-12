"""Dromedary calf: a gangly, woolly young one-humped camel with knobbly knees and soft round feet."""
import math
from kit import *


def build():
    wool = mat("camel_wool", hexc("#d9b27a"), rough=0.9)
    light = mat("camel_light", hexc("#e8c898"), rough=0.9)
    tuft = mat("camel_tuft", hexc("#b8884e"), rough=0.9)
    pad = mat("camel_pad", hexc("#7a5a40"), rough=0.8)
    nose = mat("camel_nose", hexc("#4a3428"), rough=0.5)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    legs = {}
    for name, x, y in (("FL", 0.12, 0.28), ("FR", -0.12, 0.28), ("BL", 0.12, -0.28), ("BR", -0.12, -0.28)):
        l = pivot("Leg_" + name, (x, y, 0.8), root)
        cyl("upper_" + name, wool, l, loc=(0, 0, -0.4), r=0.05, depth=0.4)
        blob("knee_" + name, wool, l, loc=(0, 0.005, -0.42), size=(0.05, 0.05, 0.05))
        cyl("lower_" + name, wool, l, loc=(0, 0, -0.76), r=0.035, depth=0.36)
        blob("foot_" + name, light, l, loc=(0, 0.02, -0.77), size=(0.07, 0.085, 0.03))
        blob("pad_" + name, pad, l, loc=(0, 0.02, -0.785), size=(0.066, 0.08, 0.016))
        legs[name] = l
    band = pivot("Bandage", (0, 0, 0), legs["FL"])
    torus("bandage_wrap", bandage, band, loc=(0, 0, -0.68), major=0.04, minor=0.012)
    torus("bandage_wrap2", bandage, band, loc=(0, 0, -0.65), major=0.039, minor=0.012)

    body = pivot("Body", (0, 0, 0.92), root)
    blob("torso", wool, body, loc=(0, 0, 0), size=(0.2, 0.37, 0.19))
    blob("belly", light, body, loc=(0, 0.0, -0.06), size=(0.17, 0.3, 0.13))
    hump = pivot("Hump", (0, -0.03, 0.15), body)
    blob("hump", wool, hump, size=(0.13, 0.17, 0.12))
    for i in range(5):
        blob("humptuft%d" % i, tuft, hump, loc=(0.03 * math.sin(i * 2.1), -0.1 + 0.05 * i, 0.105 - 0.03 * abs(i - 2) * 0.6),
             size=(0.04, 0.035, 0.025), segs=12)
    tail = pivot("Tail", (0, -0.36, 0.05), body)
    cyl("tail", wool, tail, r=0.018, depth=0.2, rot=(165, 0, 0), verts=10)
    blob("tailtuft", tuft, tail, loc=(0, -0.05, -0.2), size=(0.028, 0.028, 0.05))

    neck = pivot("Neck", (0, 0.3, 0.06), body)
    blob("neck", wool, neck, loc=(0, 0.1, 0.18), size=(0.075, 0.08, 0.24), rot=(-35, 0, 0))
    head = pivot("Head", (0, 0.2, 0.38), neck)
    head.scale = (1.2, 1.2, 1.2)
    blob("head", wool, head, loc=(0, 0.02, 0.0), size=(0.09, 0.11, 0.085))
    blob("muzzle", light, head, loc=(0, 0.13, -0.035), size=(0.07, 0.085, 0.06))
    blob("lip", light, head, loc=(0, 0.19, -0.06), size=(0.045, 0.03, 0.025))
    for i in range(4):
        blob("topknot%d" % i, tuft, head, loc=(0.025 * math.sin(i * 1.9), -0.02 + 0.03 * i, 0.08 - 0.008 * i), size=(0.035, 0.03, 0.025), segs=12)
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.07 * sx, 0.07, 0.025), r=0.03, look=(0.5 * sx, 1, 0))
        for k in range(3):
            cone("lash_%s%d" % (side, k), nose, head, loc=(0.08 * sx, 0.075 + 0.012 * (k - 1), 0.05), r1=0.004, depth=0.025,
                 rot=(-20 + 20 * (k - 1), 40 * sx, 0), verts=5)
        blob("nostril_" + side, nose, head, loc=(0.025 * sx, 0.205, -0.02), size=(0.01, 0.006, 0.012))
        cone("ear_" + side, wool, head, loc=(0.06 * sx, -0.06, 0.05), r1=0.025, depth=0.06, rot=(30, 50 * sx, 0), verts=10, scale=(1, 0.6, 1))

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.015 * math.sin(t * 2), 1, 1 + 0.02 * math.sin(t * 2)))
    idle.rot(neck, lambda t: (5 * math.sin(t), 0, 6 * math.sin(t)))
    idle.rot(head, lambda t: (5 * math.sin(t * 2), 0, 25 * math.sin(t) ** 3))
    idle.rot(tail, lambda t: (0, 20 * math.sin(t * 4), 0))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # camel pace: both legs on one side move together, rolling sway
    walk.loc(body, lambda t: (0, 0, 0.02 * abs(math.sin(t * 2))))
    walk.rot(body, lambda t: (0, 4 * math.sin(t * 2), 0))
    walk.rot(neck, lambda t: (6 * math.sin(t * 4), 0, -4 * math.sin(t * 2)))
    walk.rot(head, lambda t: (-5 * math.sin(t * 4), 0, 0))
    walk.rot(tail, lambda t: (0, 15 * math.sin(t * 2), 0))
    for name, ph in (("FL", 0), ("BL", 0), ("FR", math.pi), ("BR", math.pi)):
        walk.rot(legs[name], lambda t, ph=ph: (-24 * math.sin(t * 2 + ph), 0, 0))
        walk.loc(legs[name], lambda t, ph=ph: (0, 0, 0.03 * max(0, math.sin(t * 2 + ph))))

    sleep = Anim("sleep")  # kneeling in the sand, neck curved down, chin resting
    sleep.loc(body, lambda t: (0, 0, -0.58 + 0.006 * math.sin(t)))
    sleep.scl(body, lambda t: (1.02 + 0.015 * math.sin(t), 1, 1 + 0.015 * math.sin(t)))
    sleep.rot(neck, lambda t: (-55, 0, 0))
    sleep.loc(neck, lambda t: (0, 0.02, -0.05))
    sleep.rot(head, lambda t: (45, 0, 0))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for name in legs:
        sleep.loc(legs[name], lambda t: (0, 0, -0.52))
        sleep.scl(legs[name], lambda t: (1.05, 1.0, 0.33))

    animate([idle, walk, sleep])
