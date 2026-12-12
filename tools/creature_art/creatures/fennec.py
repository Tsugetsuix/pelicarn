"""Fennec fox: a tiny cream desert fox with enormous ears and a black-tipped bushy tail."""
import math
from kit import *


def build():
    fur = mat("fennec_fur", hexc("#e9bb7c"), rough=0.85)
    cream = mat("fennec_cream", hexc("#fbf0dc"), rough=0.85)
    pink = mat("fennec_pink", hexc("#f2b0a0"), rough=0.7)
    nose = mat("fennec_nose", hexc("#231d20"), rough=0.3)
    tip = mat("fennec_tip", hexc("#3a2a24"), rough=0.8)
    stripe = mat("fennec_stripe", hexc("#b8884e"), rough=0.8)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    legs = {}
    for name, x, y in (("FL", 0.03, 0.055), ("FR", -0.03, 0.055), ("BL", 0.035, -0.055), ("BR", -0.035, -0.055)):
        leg = pivot("Leg_" + name, (x, y, 0.07), root)
        cyl("limb_" + name, fur, leg, loc=(0, 0, -0.066), r=0.012, depth=0.07)
        blob("paw_" + name, cream, leg, loc=(0, 0.008, -0.064), size=(0.015, 0.02, 0.009))
        legs[name] = leg
    band = pivot("Bandage", (0, 0, 0), legs["FR"])
    torus("bandage_wrap", bandage, band, loc=(0, 0.004, -0.058), major=0.015, minor=0.006, scale=(1, 1.2, 1))

    body = pivot("Body", (0, 0, 0.1), root)
    blob("torso", fur, body, loc=(0, -0.005, 0), size=(0.055, 0.09, 0.05))
    blob("chest", cream, body, loc=(0, 0.045, -0.012), size=(0.042, 0.045, 0.04))
    tail = pivot("Tail", (0, -0.085, 0.01), body)
    blob("tail", fur, tail, loc=(0, -0.06, -0.02), size=(0.032, 0.07, 0.032), rot=(30, 0, 0))
    blob("tail_tip", tip, tail, loc=(0, -0.112, -0.05), size=(0.024, 0.028, 0.024), rot=(30, 0, 0))

    head = pivot("Head", (0, 0.08, 0.045), body)
    blob("head", fur, head, loc=(0, 0.0, 0.0), size=(0.048, 0.044, 0.042))
    blob("cheeks", cream, head, loc=(0, 0.015, -0.016), size=(0.042, 0.035, 0.026))
    snout = pivot("Snout", (0, 0.035, -0.01), head)
    cone("snout", cream, snout, r1=0.02, r2=0.008, depth=0.035, rot=(-90, 0, 0))
    blob("nose", nose, snout, loc=(0, 0.036, 0.002), size=(0.008, 0.007, 0.007))
    ears = []
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.026 * sx, 0.035, 0.008), r=0.013, look=(0.5 * sx, 1, 0))
        e = pivot("Ear_" + side, (0.026 * sx, -0.005, 0.03), head, rot=(0, 30 * sx, 0))
        cone("ear_" + side, fur, e, r1=0.038, depth=0.11, scale=(1, 0.35, 1), verts=16)
        cone("earin_" + side, pink, e, loc=(0, 0.007, 0.008), r1=0.029, depth=0.09, scale=(1, 0.2, 1), verts=16)
        ears.append(e)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    el, er = ears

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t * 2), 1, 1 + 0.025 * math.sin(t * 2)))
    idle.rot(head, lambda t: (6 * math.sin(t), 0, 22 * math.sin(t) ** 3))
    idle.rot(el, lambda t: (0, 8 * math.sin(t * 4) * (math.sin(t) > 0), 10 * math.sin(t * 2)))  # ears swivel
    idle.rot(er, lambda t: (0, -8 * math.sin(t * 4) * (math.sin(t) < 0), -10 * math.sin(t * 2)))
    idle.rot(tail, lambda t: (0, 0, 15 * math.sin(t * 2)))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # bouncy trot
    walk.loc(body, lambda t: (0, 0, 0.008 * abs(math.sin(t * 4))))
    walk.rot(head, lambda t: (4 * math.sin(t * 4), 0, 0))
    walk.rot(el, lambda t: (-6 * math.sin(t * 4), 0, 0))
    walk.rot(er, lambda t: (-6 * math.sin(t * 4), 0, 0))
    walk.rot(tail, lambda t: (10, 0, 12 * math.sin(t * 4)))
    for name, ph in (("FL", 0), ("BR", 0), ("FR", math.pi), ("BL", math.pi)):
        walk.rot(legs[name], lambda t, ph=ph: (-38 * math.sin(t * 4 + ph), 0, 0))
        walk.loc(legs[name], lambda t, ph=ph: (0, 0, 0.012 * max(0, math.sin(t * 4 + ph))))

    sleep = Anim("sleep")  # curled up with the bushy tail wrapped round
    sleep.loc(body, lambda t: (0, 0, -0.055))
    sleep.rot(body, lambda t: (0, 0, 0))
    sleep.scl(body, lambda t: (1.15 + 0.025 * math.sin(t), 0.85, 0.95 + 0.025 * math.sin(t)))
    sleep.rot(head, lambda t: (-20, 0, 20))
    sleep.loc(head, lambda t: (0.02, -0.02, -0.035))
    sleep.rot(el, lambda t: (70, -15, 0))
    sleep.rot(er, lambda t: (70, 15, 0))
    sleep.rot(tail, lambda t: (25, 0, -110))
    sleep.loc(tail, lambda t: (0, 0.02, -0.01))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for name in legs:
        sleep.rot(legs[name], lambda t, n=name: (-80 if n[0] == "F" else 80, 0, 0))
        sleep.loc(legs[name], lambda t, n=name: (0, 0, -0.045))
        sleep.scl(legs[name], lambda t: (1, 1, 0.5))

    animate([idle, walk, sleep])
