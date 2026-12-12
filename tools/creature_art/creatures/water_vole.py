"""Water vole: a round, chocolate-brown swimmer with a blunt face, tiny ears and a thin tail."""
import math
from kit import *


def build():
    fur = mat("vole_fur", hexc("#6b4630"), rough=0.85)
    belly = mat("vole_belly", hexc("#b08a66"), rough=0.85)
    pink = mat("vole_pink", hexc("#d99a88"), rough=0.7)
    nose = mat("vole_nose", hexc("#2a2024"), rough=0.3)
    tailm = mat("vole_tail", hexc("#4a3226"), rough=0.8)
    whisk = mat("vole_whisker", hexc("#f0e6d6"), rough=0.6)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.055), root)
    blob("coat", fur, body, loc=(0, -0.01, 0.005), size=(0.068, 0.095, 0.058))
    blob("belly", belly, body, loc=(0, 0.01, -0.02), size=(0.055, 0.075, 0.035))
    tail = pivot("Tail", (0, -0.095, -0.01), body)
    cone("tail", tailm, tail, r1=0.009, r2=0.004, depth=0.08, rot=(100, 0, 0), verts=8)

    head = pivot("Head", (0, 0.075, 0.012), body)
    blob("head", fur, head, loc=(0, 0.01, 0.0), size=(0.05, 0.048, 0.044))
    blob("muzzle", belly, head, loc=(0, 0.045, -0.012), size=(0.028, 0.02, 0.02))
    blob("nose", nose, head, loc=(0, 0.062, -0.006), size=(0.009, 0.007, 0.007))
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.03 * sx, 0.038, 0.012), r=0.012, look=(0.5 * sx, 1, 0))
        blob("ear_" + side, fur, head, loc=(0.035 * sx, -0.005, 0.03), size=(0.013, 0.007, 0.012), rot=(0, 20 * sx, 0))
        blob("earin_" + side, pink, head, loc=(0.035 * sx, 0.0, 0.03), size=(0.009, 0.004, 0.008), rot=(0, 20 * sx, 0))
        for k in (-1, 1):
            cyl("whisker_%s%d" % (side, k), whisk, head, loc=(0.012 * sx, 0.05, -0.008), r=0.0012, depth=0.035,
                rot=(0, 75 * sx, 8 * k), verts=4)

    legs = {}
    for name, x, y in (("FL", 0.035, 0.05), ("FR", -0.035, 0.05), ("BL", 0.042, -0.05), ("BR", -0.042, -0.05)):
        leg = pivot("Leg_" + name, (x, y, 0.02), root)
        blob("paw_" + name, pink if name[0] == "F" else fur, leg, loc=(0, 0.008, -0.012), size=(0.014, 0.02, 0.01))
        legs[name] = leg
    band = pivot("Bandage", (0, 0, 0), legs["FL"])
    torus("bandage_wrap", bandage, band, loc=(0, 0.004, -0.006), major=0.013, minor=0.005, scale=(1, 1.2, 1))

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.025 * math.sin(t * 2), 1, 1 + 0.03 * math.sin(t * 2)))
    idle.rot(head, lambda t: (6 * math.sin(t * 8) * (math.sin(t) > 0.3), 0, 22 * math.sin(t)))  # nibble-sniff
    idle.rot(tail, lambda t: (0, 0, 10 * math.sin(t * 2)))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # bustling scurry
    walk.loc(body, lambda t: (0, 0, 0.008 * abs(math.sin(t * 4))))
    walk.rot(body, lambda t: (3 * math.sin(t * 4), 0, 0))
    walk.rot(head, lambda t: (4 * math.sin(t * 4), 0, 0))
    walk.rot(tail, lambda t: (0, 0, 15 * math.sin(t * 4)))
    for name, ph in (("FL", 0), ("BR", 0), ("FR", math.pi), ("BL", math.pi)):
        walk.rot(legs[name], lambda t, ph=ph: (-40 * math.sin(t * 4 + ph), 0, 0))
        walk.loc(legs[name], lambda t, ph=ph: (0, 0, 0.01 * max(0, math.sin(t * 4 + ph))))

    sleep = Anim("sleep")  # curled into a ball, nose to tail
    sleep.loc(body, lambda t: (0, 0, -0.008))
    sleep.scl(body, lambda t: (1.08 + 0.025 * math.sin(t), 0.9, 1.0 + 0.025 * math.sin(t)))
    sleep.rot(head, lambda t: (-35, 0, 25))
    sleep.loc(head, lambda t: (0.005, -0.012, -0.012))
    sleep.rot(tail, lambda t: (0, 0, 70))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for name in legs:
        sleep.scl(legs[name], lambda t: (0.4, 0.4, 0.4))
        sleep.loc(legs[name], lambda t, n=name: (0, -0.02 if n[0] == "F" else 0.02, 0.01))

    animate([idle, walk, sleep])
