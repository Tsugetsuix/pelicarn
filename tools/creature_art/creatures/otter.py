"""Eurasian otter: long, sleek chocolate-brown swimmer with a pale throat,
a flat round head with tiny ears, whisker pads, short webbed legs and a thick
tapering tail. Lopes with a humped back."""
import math
from kit import *


def build():
    brown = mat("otter_brown", hexc("#6a3c20"), rough=0.5)
    dark = mat("otter_dark", hexc("#4e2c18"), rough=0.5)
    cream = mat("otter_cream", hexc("#ecd6b2"), rough=0.7)
    nose = mat("otter_nose", hexc("#2a1e1c"), rough=0.3)
    whisk = mat("otter_whisker", hexc("#fbf6ec"), rough=0.6)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.085), root)
    blob("torso", brown, body, loc=(0, -0.03, 0), size=(0.075, 0.17, 0.068))
    blob("throat", cream, body, loc=(0, 0.1, -0.012), size=(0.055, 0.06, 0.05))
    tail = pivot("Tail", (0, -0.18, -0.005), body)
    tail2 = pivot("Tail2", (0, -0.09, -0.01), tail)
    cone("tail", brown, tail, r1=0.045, r2=0.03, depth=0.1, rot=(95, 0, 0), scale=(1, 0.8, 1), verts=12)
    cone("tail_tip", dark, tail2, r1=0.032, r2=0.004, depth=0.1, rot=(95, 0, 0), scale=(1, 0.8, 1), verts=12)

    neck = pivot("Neck", (0, 0.12, 0.03), body)
    head = pivot("Head", (0, 0.05, 0.03), neck)
    blob("neck", brown, neck, loc=(0, 0.02, 0.01), size=(0.055, 0.06, 0.05))
    blob("head", brown, head, size=(0.075, 0.07, 0.06))
    blob("chin", cream, head, loc=(0, 0.03, -0.03), size=(0.05, 0.04, 0.03))
    for side, sx in SIDES:
        blob("pad_" + side, cream, head, loc=(0.02 * sx, 0.065, -0.012), size=(0.024, 0.02, 0.018))
        for j in range(3):
            blob("whisk%d_" % j + side, whisk, head, loc=(0.033 * sx, 0.075, -0.004 - 0.008 * j), size=(0.018, 0.002, 0.002),
                 rot=(0, (j - 1) * 14 * sx, -12 * sx), segs=8)
        eye("Eye_" + side, head, (0.034 * sx, 0.052, 0.022), r=0.016, look=(0.4 * sx, 1, 0))
        blob("ear_" + side, dark, head, loc=(0.06 * sx, -0.02, 0.03), size=(0.014, 0.01, 0.014))
    blob("nose", nose, head, loc=(0, 0.084, 0.002), size=(0.016, 0.01, 0.01))

    legs = {}
    for name, x, y in (("FL", 0.05, 0.08), ("FR", -0.05, 0.08), ("BL", 0.055, -0.12), ("BR", -0.055, -0.12)):
        leg = pivot("Leg_" + name, (x, y, 0.05), root)
        cyl("leg_" + name, dark, leg, loc=(0, 0, -0.04), r=0.02, depth=0.045, verts=10)
        blob("paw_" + name, dark, leg, loc=(0, 0.014, -0.042), size=(0.026, 0.032, 0.01))
        legs[name] = leg
    band = pivot("Bandage", (0, 0, 0), legs["FR"])
    torus("bandage_wrap", bandage, band, loc=(0, 0.012, -0.038), major=0.026, minor=0.008, scale=(1, 1.25, 1))

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]

    idle = Anim("idle")  # head up, sniffing and looking round
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t * 2), 1, 1 + 0.025 * math.sin(t * 2)))
    idle.rot(neck, lambda t: (-20 + 6 * math.sin(t), 0, 18 * math.sin(t)))
    idle.rot(head, lambda t: (20 + 5 * math.sin(t * 8) * max(0, -math.sin(t)), 0, 15 * math.sin(t) ** 3))
    idle.rot(tail, lambda t: (0, 0, 10 * math.sin(t * 2)))
    idle.rot(tail2, lambda t: (0, 0, 14 * math.sin(t * 2 - 0.8)))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # humping lope: front and back pairs together
    walk.rot(body, lambda t: (8 * math.sin(t * 4), 0, 0))
    walk.loc(body, lambda t: (0, 0, 0.012 * abs(math.sin(t * 4))))
    walk.rot(neck, lambda t: (-10 * math.sin(t * 4), 0, 0))
    walk.rot(tail, lambda t: (-8 * math.sin(t * 4), 0, 0))
    walk.rot(tail2, lambda t: (-10 * math.sin(t * 4 - 1), 0, 0))
    for name in legs:
        ph = 0 if name[0] == "F" else math.pi
        walk.rot(legs[name], lambda t, ph=ph: (-40 * math.sin(t * 4 + ph), 0, 0))
        walk.loc(legs[name], lambda t, ph=ph: (0, 0, 0.012 * max(0, math.sin(t * 4 + ph))))

    sleep = Anim("sleep")  # curled into a donut, tail wrapped round
    sleep.loc(body, lambda t: (0, 0.03, -0.035))
    sleep.rot(body, lambda t: (0, 0, -30))
    sleep.scl(body, lambda t: (1.05 + 0.025 * math.sin(t), 0.9, 0.95 + 0.02 * math.sin(t)))
    sleep.rot(neck, lambda t: (-10, 0, -70))
    sleep.rot(head, lambda t: (-5, 0, -40))
    sleep.rot(tail, lambda t: (0, 0, 60))
    sleep.rot(tail2, lambda t: (0, 0, 70))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for name, leg in legs.items():
        sleep.loc(leg, lambda t: (0, 0, 0.03))
        sleep.scl(leg, lambda t: (0.4, 0.4, 0.4))

    animate([idle, walk, sleep])
