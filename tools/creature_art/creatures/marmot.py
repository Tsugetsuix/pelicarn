"""Alpine marmot: a plump brown ground squirrel with a pale muzzle, buck teeth and a dark-tipped tail.
Idle shows it sitting up on its haunches, the classic lookout pose."""
import math
from kit import *


def build():
    fur = mat("marmot_fur", hexc("#7d5a3c"), rough=0.85)
    dark = mat("marmot_dark", hexc("#4a3324"), rough=0.85)
    pale = mat("marmot_pale", hexc("#d9b88a"), rough=0.9)
    nose = mat("marmot_nose", hexc("#2a2024"), rough=0.3)
    tooth = mat("marmot_tooth", hexc("#fff4dc"), rough=0.4)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    # Body pivot sits at the hips so the idle sit-up hinges there.
    body = pivot("Body", (0, -0.1, 0.07), root)
    blob("torso", fur, body, loc=(0, 0.1, 0.06), size=(0.12, 0.17, 0.11))
    blob("belly", pale, body, loc=(0, 0.12, 0.03), size=(0.1, 0.14, 0.085))
    blob("back", dark, body, loc=(0, 0.06, 0.12), size=(0.08, 0.11, 0.05))
    tail = pivot("Tail", (0, -0.05, 0.06), body)
    blob("tail", fur, tail, loc=(0, -0.06, 0.0), size=(0.03, 0.07, 0.03), rot=(-20, 0, 0))
    blob("tail_tip", dark, tail, loc=(0, -0.12, -0.02), size=(0.03, 0.04, 0.03))

    head = pivot("Head", (0, 0.25, 0.11), body)
    blob("skull", fur, head, loc=(0, 0.0, 0.02), size=(0.085, 0.08, 0.075))
    blob("cap", dark, head, loc=(0, -0.0, 0.06), size=(0.07, 0.07, 0.035))
    blob("muzzle", pale, head, loc=(0, 0.06, -0.005), size=(0.05, 0.04, 0.04))
    blob("nose", nose, head, loc=(0, 0.097, 0.01), size=(0.016, 0.01, 0.012))
    for side, sx in SIDES:
        blob("tooth_" + side, tooth, head, loc=(0.006 * sx, 0.09, -0.035), size=(0.007, 0.004, 0.012))
        eye("Eye_" + side, head, (0.05 * sx, 0.05, 0.035), r=0.02, look=(0.5 * sx, 1, 0))
        blob("ear_" + side, dark, head, loc=(0.06 * sx, -0.015, 0.07), size=(0.02, 0.01, 0.018), rot=(0, 20 * sx, 0))

    legs = {}
    for name, x, y, par, z in (("FL", 0.06, 0.2, body, -0.02), ("FR", -0.06, 0.2, body, -0.02)):
        leg = pivot("Leg_" + name, (x, y, z), par)
        blob("arm_" + name, fur, leg, loc=(0, 0, -0.02), size=(0.025, 0.03, 0.04))
        blob("paw_" + name, dark, leg, loc=(0, 0.012, -0.05), size=(0.024, 0.03, 0.014))
        legs[name] = leg
    for name, x in (("BL", 0.075), ("BR", -0.075)):
        leg = pivot("Leg_" + name, (x, -0.06, 0.05), root)
        blob("haunch_" + name, fur, leg, loc=(0, 0, -0.005), size=(0.04, 0.06, 0.05))
        blob("foot_" + name, dark, leg, loc=(0, 0.03, -0.04), size=(0.025, 0.045, 0.012))
        legs[name] = leg

    band = pivot("Bandage", (0, 0, 0), legs["FL"])
    torus("bandage_wrap", bandage, band, loc=(0, 0, -0.03), major=0.027, minor=0.009, scale=(1, 1.15, 1))

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]

    idle = Anim("idle")  # sitting up to keep watch
    idle.rot(body, lambda t: (38 + 2 * math.sin(t), 0, 0))
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t * 2), 1, 1 + 0.02 * math.sin(t * 2)))
    idle.rot(head, lambda t: (-38 + 6 * math.sin(t * 2), 0, 30 * math.sin(t - 1.25) ** 3))
    idle.rot(legs["FL"], lambda t: (-40, 0, -10))
    idle.rot(legs["FR"], lambda t: (-40, 0, 10))
    idle.rot(tail, lambda t: (-30, 0, 10 * math.sin(t * 2)))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # a rolling, bouncy bound
    walk.loc(body, lambda t: (0, 0, 0.01 * abs(math.sin(t * 2))))
    walk.rot(body, lambda t: (4 * math.sin(t * 2), 0, 3 * math.sin(t * 2)))
    walk.rot(head, lambda t: (-4 * math.sin(t * 2), 0, 0))
    walk.rot(tail, lambda t: (10 * math.sin(t * 2), 0, 0))
    for name, ph in (("FL", 0), ("BR", 0), ("FR", math.pi), ("BL", math.pi)):
        walk.rot(legs[name], lambda t, ph=ph: (-35 * math.sin(t * 2 + ph), 0, 0))
        walk.loc(legs[name], lambda t, ph=ph: (0, 0, 0.012 * max(0, math.sin(t * 2 + ph))))

    sleep = Anim("sleep")  # curled in a ball, nose to tail
    sleep.loc(body, lambda t: (0, 0, -0.03))
    sleep.rot(body, lambda t: (0, 0, 30))
    sleep.scl(body, lambda t: (1.05 + 0.025 * math.sin(t), 0.92, 0.92 + 0.025 * math.sin(t)))
    sleep.rot(head, lambda t: (-30, 0, -70))
    sleep.loc(head, lambda t: (0.04, -0.05, -0.05))
    sleep.rot(tail, lambda t: (0, 0, -80))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for name in legs:
        sleep.scl(legs[name], lambda t: (0.6, 0.6, 0.6))
        sleep.loc(legs[name], lambda t: (0, 0, 0.01))

    animate([idle, walk, sleep])
