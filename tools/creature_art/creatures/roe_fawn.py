"""Roe deer fawn: a gangly russet baby deer with rows of white spots, big
dark eyes, huge ears, a black button nose and a white chin. Lies folded up
in long grass to sleep."""
import math
from kit import *


def build():
    russet = mat("fawn_russet", hexc("#c07a3e"), rough=0.75)
    dark = mat("fawn_dark", hexc("#8c5228"), rough=0.75)
    spot = mat("fawn_spot", hexc("#fbf2e0"), rough=0.8)
    cream = mat("fawn_cream", hexc("#f1dcbc"), rough=0.8)
    pink = mat("fawn_pink", hexc("#eab09c"), rough=0.7)
    black = mat("fawn_black", hexc("#221a1a"), rough=0.35)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.27), root)
    blob("torso", russet, body, size=(0.08, 0.15, 0.08))
    blob("belly", cream, body, loc=(0, 0.0, -0.03), size=(0.065, 0.12, 0.055))
    # two rows of spots along each flank, and a few down the back
    for side, sx in SIDES:
        for row, (z, xx) in enumerate(((0.035, 0.064), (0.0, 0.078))):
            for i in range(4):
                y = 0.08 - i * 0.05 - row * 0.02
                blob("spot%d%d_" % (row, i) + side, spot, body, loc=(xx * sx, y, z), size=(0.009, 0.012, 0.01), segs=10)
    for i in range(3):
        blob("backspot%d" % i, spot, body, loc=(0, 0.06 - i * 0.06, 0.08), size=(0.01, 0.012, 0.006), segs=10)
    tail = pivot("Tail", (0, -0.145, 0.03), body)
    blob("tail", cream, tail, size=(0.022, 0.02, 0.025))

    neck = pivot("Neck", (0, 0.12, 0.03), body, rot=(-30, 0, 0))
    cone("neck", russet, neck, r1=0.045, r2=0.035, depth=0.1, scale=(1, 0.9, 1), verts=12)
    head = pivot("Head", (0, 0.0, 0.11), neck, rot=(30, 0, 0))
    blob("head", russet, head, size=(0.065, 0.07, 0.06))
    snout = pivot("Snout", (0, 0.05, -0.02), head)
    cone("snout", dark, snout, r1=0.035, r2=0.02, depth=0.05, rot=(-100, 0, 0), scale=(1, 0.85, 1))
    blob("nose", black, snout, loc=(0, 0.05, -0.005), size=(0.017, 0.01, 0.013))
    blob("chin", cream, snout, loc=(0, 0.035, -0.022), size=(0.018, 0.02, 0.01))
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.042 * sx, 0.04, 0.016), r=0.02, look=(0.6 * sx, 1, 0))
        ear = pivot("Ear_" + side, (0.035 * sx, -0.02, 0.045), head, rot=(-10, 50 * sx, 0))
        blob("ear_" + side, russet, ear, loc=(0, 0, 0.04), size=(0.028, 0.01, 0.05))
        blob("ear_in_" + side, pink, ear, loc=(0, 0.006, 0.04), size=(0.019, 0.006, 0.038))

    legs = {}
    for name, x, y in (("FL", 0.045, 0.1), ("FR", -0.045, 0.1), ("BL", 0.05, -0.1), ("BR", -0.05, -0.1)):
        leg = pivot("Leg_" + name, (x, y, 0.23), root)
        blob("thigh_" + name, russet, leg, loc=(0, 0, 0.0), size=(0.03, 0.035, 0.045))
        cyl("leg_" + name, russet, leg, loc=(0, 0, -0.21), r=0.013, depth=0.21, verts=10)
        cone("hoof_" + name, black, leg, loc=(0, 0.002, -0.23), r1=0.016, r2=0.012, depth=0.024, verts=10)
        legs[name] = leg
    band = pivot("Bandage", (0, 0, 0), legs["FL"])
    torus("bandage_wrap", bandage, band, loc=(0, 0, -0.12), major=0.016, minor=0.006)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    el = bpy.data.objects["Ear_L"]
    er = bpy.data.objects["Ear_R"]

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t * 2), 1, 1 + 0.025 * math.sin(t * 2)))
    idle.rot(neck, lambda t: (4 * math.sin(t), 0, 10 * math.sin(t)))
    idle.rot(head, lambda t: (0, 10 * math.sin(t) ** 3, 18 * math.sin(t) ** 3))
    idle.rot(el, lambda t: (0, 15 * max(0, math.sin(t * 3)) ** 6, 0))
    idle.rot(er, lambda t: (0, -15 * max(0, math.sin(t * 3 + 2)) ** 6, 0))
    idle.rot(tail, lambda t: (20 * max(0, math.sin(t * 4)) ** 4, 0, 0))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # wobbly, bouncy steps
    walk.loc(body, lambda t: (0, 0, 0.012 * abs(math.sin(t * 4))))
    walk.rot(body, lambda t: (0, 3 * math.sin(t * 2), 3 * math.sin(t * 2)))
    walk.rot(neck, lambda t: (5 * math.sin(t * 4), 0, 0))
    walk.rot(tail, lambda t: (15 * math.sin(t * 8), 0, 0))
    for name, ph in (("FL", 0), ("BR", 0), ("FR", math.pi), ("BL", math.pi)):
        walk.rot(legs[name], lambda t, ph=ph: (-25 * math.sin(t * 4 + ph), 0, 0))
        walk.loc(legs[name], lambda t, ph=ph: (0, 0, 0.015 * max(0, math.sin(t * 4 + ph))))

    sleep = Anim("sleep")  # lying folded up, head resting back on its flank
    sleep.loc(body, lambda t: (0, 0, -0.19))
    sleep.scl(body, lambda t: (1.04 + 0.025 * math.sin(t), 1, 0.96 + 0.025 * math.sin(t)))
    # neck stretched low, chin resting on the ground, slightly turned
    sleep.rot(neck, lambda t: (-50 + 2 * math.sin(t), 0, -25))
    sleep.loc(neck, lambda t: (0, -0.02, -0.02))
    sleep.rot(head, lambda t: (35, 0, -10))
    sleep.rot(el, lambda t: (-40, 0, 0))
    sleep.rot(er, lambda t: (-40, 0, 0))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for name, leg in legs.items():
        front = name[0] == "F"
        sleep.loc(leg, lambda t: (0, 0, -0.19))
        sleep.rot(leg, lambda t, front=front: (-85 if front else 85, 0, 0))
        sleep.scl(leg, lambda t: (1, 1, 0.45))

    animate([idle, walk, sleep])
