"""European badger: a sturdy, low grey digger with black legs, a white face
with two bold black stripes, small white-rimmed ears and big front claws."""
import math
from kit import *


def build():
    grey = mat("badger_grey", hexc("#74706c"), rough=0.8)
    pale = mat("badger_pale", hexc("#94908a"), rough=0.8)
    black = mat("badger_black", hexc("#26232a"), rough=0.7)
    white = mat("badger_white", hexc("#f8f5ee"), rough=0.8)
    nose = mat("badger_nose", hexc("#1a1618"), rough=0.3)
    claw = mat("badger_claw", hexc("#e8dcc4"), rough=0.5)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.13), root)
    blob("torso", grey, body, size=(0.12, 0.19, 0.095))
    blob("back", pale, body, loc=(0, -0.02, 0.035), size=(0.1, 0.15, 0.065))
    blob("belly", black, body, loc=(0, 0.0, -0.045), size=(0.1, 0.16, 0.05))
    tail = pivot("Tail", (0, -0.18, 0.02), body, rot=(-20, 0, 0))
    cone("tail", pale, tail, r1=0.03, r2=0.01, depth=0.06, rot=(110, 0, 0), verts=10)

    head = pivot("Head", (0, 0.18, 0.0), body)
    blob("head", white, head, size=(0.092, 0.095, 0.08))
    for side, sx in SIDES:
        # the famous stripes: from the snout over the eye to the ear
        blob("stripe_" + side, black, head, loc=(0.04 * sx, 0.03, 0.03), size=(0.028, 0.075, 0.045), rot=(-15, 0, -10 * sx))
        blob("eyerim_" + side, mat("badger_rim", hexc("#4a454c"), rough=0.6), head, loc=(0.05 * sx, 0.08, 0.017), size=(0.025, 0.02, 0.025))
        eye("Eye_" + side, head, (0.052 * sx, 0.092, 0.018), r=0.019, look=(0.5 * sx, 1, 0))
        ear = pivot("Ear_" + side, (0.065 * sx, -0.04, 0.05), head)
        blob("ear_" + side, black, ear, size=(0.02, 0.01, 0.017))
        blob("ear_rim_" + side, white, ear, loc=(0, 0.002, 0.01), size=(0.02, 0.009, 0.01))
    snout = pivot("Snout", (0, 0.082, -0.012), head)
    cone("snout", white, snout, r1=0.04, r2=0.02, depth=0.055, rot=(-95, 0, 0), scale=(1, 0.8, 1))
    blob("nose", nose, snout, loc=(0, 0.055, -0.005), size=(0.02, 0.012, 0.014))

    legs = {}
    for name, x, y in (("FL", 0.07, 0.11), ("FR", -0.07, 0.11), ("BL", 0.075, -0.11), ("BR", -0.075, -0.11)):
        leg = pivot("Leg_" + name, (x, y, 0.08), root)
        cyl("leg_" + name, black, leg, loc=(0, 0, -0.07), r=0.03, depth=0.07, verts=10)
        blob("paw_" + name, black, leg, loc=(0, 0.012, -0.07), size=(0.034, 0.04, 0.015))
        if name[0] == "F":
            for j, dx in enumerate((-0.016, 0, 0.016)):
                cone("claw%d_" % j + name, claw, leg, loc=(dx, 0.042, -0.072), r1=0.006, depth=0.02, rot=(-100, 0, 0), verts=6)
        legs[name] = leg
    band = pivot("Bandage", (0, 0, 0), legs["BL"])
    torus("bandage_wrap", bandage, band, loc=(0, 0, -0.035), major=0.032, minor=0.009)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t * 2), 1, 1 + 0.025 * math.sin(t * 2)))
    idle.rot(head, lambda t: (-10 + 8 * math.sin(t), 0, 25 * math.sin(t) ** 3))
    idle.rot(snout, lambda t: (6 * math.sin(t * 8), 0, 0))  # sniffing the ground
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # rolling, waddling trot
    walk.loc(body, lambda t: (0, 0, 0.006 * abs(math.sin(t * 4))))
    walk.rot(body, lambda t: (0, 6 * math.sin(t * 2), 4 * math.sin(t * 2)))
    walk.rot(head, lambda t: (-8 + 4 * math.sin(t * 4), 0, -4 * math.sin(t * 2)))
    walk.rot(tail, lambda t: (0, 0, 14 * math.sin(t * 4)))
    for name, ph in (("FL", 0), ("BR", 0), ("FR", math.pi), ("BL", math.pi)):
        walk.rot(legs[name], lambda t, ph=ph: (-28 * math.sin(t * 4 + ph), 0, 0))
        walk.loc(legs[name], lambda t, ph=ph: (0, 0, 0.012 * max(0, math.sin(t * 4 + ph))))

    sleep = Anim("sleep")  # curled into a ball, nose tucked under
    sleep.loc(body, lambda t: (0, 0, -0.035))
    sleep.scl(body, lambda t: (1.08 + 0.025 * math.sin(t), 0.85, 1.04 + 0.025 * math.sin(t)))
    sleep.rot(head, lambda t: (-45, 0, -30))
    sleep.loc(head, lambda t: (0.02, -0.06, -0.03))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for name, leg in legs.items():
        sleep.loc(leg, lambda t, n=name: (0, -0.03 if n[0] == "F" else 0.03, 0.02))
        sleep.scl(leg, lambda t: (0.5, 0.5, 0.5))

    animate([idle, walk, sleep])
