"""Alpine ibex kid: a leggy young mountain goat in soft fawn fur with little horn nubs."""
import math
from kit import *


def build():
    fawn = mat("ibex_fawn", hexc("#b0804f"), rough=0.85)
    cream = mat("ibex_cream", hexc("#f1e2c6"), rough=0.9)
    dark = mat("ibex_dark", hexc("#5a4130"), rough=0.8)
    hoof = mat("ibex_hoof", hexc("#2e2628"), rough=0.5)
    horn = mat("ibex_horn", hexc("#a89a86"), rough=0.6)
    nose = mat("ibex_nose", hexc("#3a2c2c"), rough=0.4)
    pink = mat("ibex_pink", hexc("#e8b3a0"), rough=0.7)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.36), root)
    blob("torso", fawn, body, size=(0.1, 0.19, 0.1))
    blob("belly", cream, body, loc=(0, 0.01, -0.035), size=(0.08, 0.15, 0.07))
    blob("stripe", dark, body, loc=(0, -0.02, 0.07), size=(0.025, 0.15, 0.035))
    tail = pivot("Tail", (0, -0.18, 0.05), body)
    cone("tail", dark, tail, r1=0.022, r2=0.006, depth=0.06, rot=(-150, 0, 0), verts=10)

    neck = pivot("Neck", (0, 0.15, 0.05), body, rot=(-30, 0, 0))
    cyl("neck", fawn, neck, loc=(0, 0, -0.03), r=0.045, depth=0.14, verts=14)
    head = pivot("Head", (0, 0, 0.12), neck, rot=(30, 0, 0))
    blob("skull", fawn, head, loc=(0, 0.01, 0.02), size=(0.065, 0.07, 0.065))
    blob("muzzle", cream, head, loc=(0, 0.075, -0.01), size=(0.04, 0.055, 0.04))
    blob("nose", nose, head, loc=(0, 0.125, 0.0), size=(0.018, 0.01, 0.012))
    blob("face_stripe", dark, head, loc=(0, 0.06, 0.03), size=(0.02, 0.05, 0.02))
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.045 * sx, 0.05, 0.035), r=0.019, look=(0.6 * sx, 1, 0))
        ear = pivot("Ear_" + side, (0.055 * sx, -0.01, 0.045), head, rot=(0, 70 * sx, 0))
        blob("ear_" + side, fawn, ear, loc=(0, 0, 0.035), size=(0.016, 0.01, 0.04))
        blob("ear_in_" + side, pink, ear, loc=(0, 0.006, 0.035), size=(0.011, 0.006, 0.03))
        cone("horn_" + side, horn, head, loc=(0.022 * sx, 0.01, 0.07), r1=0.014, r2=0.006, depth=0.055,
             rot=(30, 8 * sx, 0), verts=10)

    legs = {}
    for name, x, y in (("FL", 0.055, 0.12), ("FR", -0.055, 0.12), ("BL", 0.055, -0.12), ("BR", -0.055, -0.12)):
        leg = pivot("Leg_" + name, (x, y, 0.32), root)
        blob("upper_" + name, fawn, leg, loc=(0, 0, -0.03), size=(0.032, 0.04, 0.07))
        cyl("shin_" + name, dark if name[0] == "F" else fawn, leg, loc=(0, 0, -0.29), r=0.016, depth=0.24, verts=10)
        cyl("hoof_" + name, hoof, leg, loc=(0, 0.004, -0.32), r=0.021, depth=0.035, verts=10)
        legs[name] = leg

    band = pivot("Bandage", (0, 0, 0), legs["FL"])
    cyl("bandage_wrap", bandage, band, loc=(0, 0, -0.22), r=0.024, depth=0.05, verts=12)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    ears = [o for o in bpy.data.objects if o.name.startswith("Ear_") and o.type == "EMPTY"]

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t * 2), 1, 1 + 0.02 * math.sin(t * 2)))
    idle.rot(neck, lambda t: (5 * math.sin(t), 0, 15 * math.sin(t - 1.25) ** 3))
    idle.rot(head, lambda t: (6 * math.sin(t * 2), 0, 12 * math.sin(t - 1.25) ** 3))
    idle.rot(tail, lambda t: (20 * math.sin(t * 8) * max(0, math.sin(t * 2)), 0, 0))
    for i, e in enumerate(ears):
        idle.rot(e, lambda t, i=i: (12 * math.sin(t * 3 + i), 0, 0))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # springy trot
    walk.loc(body, lambda t: (0, 0, 0.015 * abs(math.sin(t * 2))))
    walk.rot(body, lambda t: (2 * math.sin(t * 4), 0, 0))
    walk.rot(neck, lambda t: (5 * math.sin(t * 4), 0, 0))
    walk.rot(tail, lambda t: (15 * math.sin(t * 4), 0, 0))
    for name, ph in (("FL", 0), ("BR", 0), ("FR", math.pi), ("BL", math.pi)):
        walk.rot(legs[name], lambda t, ph=ph: (-28 * math.sin(t * 2 + ph), 0, 0))
        walk.loc(legs[name], lambda t, ph=ph: (0, 0, 0.03 * max(0, math.sin(t * 2 + ph))))

    sleep = Anim("sleep")  # lying down, legs tucked, head curled round to the flank
    sleep.loc(body, lambda t: (0, 0, -0.25))
    sleep.scl(body, lambda t: (1.05 + 0.02 * math.sin(t), 1, 0.95 + 0.02 * math.sin(t)))
    sleep.rot(neck, lambda t: (-50, 0, 0))
    sleep.rot(head, lambda t: (30, 0, 15))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for name in legs:
        f = name[0] == "F"
        sleep.loc(legs[name], lambda t, f=f: (0, 0.0, -0.25))
        sleep.rot(legs[name], lambda t, f=f: (-90 if f else 90, 0, 0))
        sleep.scl(legs[name], lambda t: (1, 1, 0.45))

    animate([idle, walk, sleep])
