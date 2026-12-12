"""Red fox cub: fluffy orange cub with big black-backed ears, a white muzzle
and chest, dark socks and a bushy tail with a bright white tip."""
import math
from kit import *


def build():
    orange = mat("fox_orange", hexc("#ec7a2c"), rough=0.75)
    white = mat("fox_white", hexc("#fbf3e6"), rough=0.8)
    dark = mat("fox_dark", hexc("#3a2a26"), rough=0.7)
    pink = mat("fox_pink", hexc("#f0a49a"), rough=0.7)
    nose = mat("fox_nose", hexc("#221a1c"), rough=0.3)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.13), root)
    blob("torso", orange, body, size=(0.075, 0.12, 0.075))
    blob("chest", white, body, loc=(0, 0.08, -0.01), size=(0.055, 0.05, 0.06))

    tail = pivot("Tail", (0, -0.11, 0.02), body, rot=(-30, 0, 0))
    blob("tail", orange, tail, loc=(0, -0.08, 0), size=(0.045, 0.09, 0.045), rot=(0, 0, 0))
    blob("tail_tip", white, tail, loc=(0, -0.16, 0), size=(0.035, 0.035, 0.035))

    neck = pivot("Neck", (0, 0.1, 0.04), body)
    head = pivot("Head", (0, 0.03, 0.06), neck)
    blob("head", orange, head, size=(0.085, 0.075, 0.07))
    for side, sx in SIDES:
        blob("cheek_" + side, white, head, loc=(0.045 * sx, 0.035, -0.025), size=(0.035, 0.035, 0.03))
    snout = pivot("Snout", (0, 0.055, -0.015), head)
    cone("snout", orange, snout, r1=0.035, r2=0.012, depth=0.06, rot=(-90, 0, 0), scale=(1, 0.8, 1))
    blob("muzzle", white, snout, loc=(0, 0.02, -0.012), size=(0.026, 0.035, 0.015))
    blob("nose", nose, snout, loc=(0, 0.06, 0.0), size=(0.012, 0.01, 0.01))
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.04 * sx, 0.06, 0.018), r=0.019, look=(0.5 * sx, 1, 0))
        ear = pivot("Ear_" + side, (0.045 * sx, 0.0, 0.05), head, rot=(-5, 18 * sx, 0))
        cone("ear_" + side, dark, ear, r1=0.032, depth=0.075, scale=(1, 0.45, 1), verts=10)
        cone("ear_in_" + side, pink, ear, loc=(0, 0.008, 0.004), r1=0.022, depth=0.055, scale=(1, 0.35, 1), verts=10)

    legs = {}
    for name, x, y in (("FL", 0.04, 0.075), ("FR", -0.04, 0.075), ("BL", 0.045, -0.07), ("BR", -0.045, -0.07)):
        leg = pivot("Leg_" + name, (x, y, 0.11), root)
        cyl("leg_" + name, orange, leg, loc=(0, 0, -0.07), r=0.02, depth=0.07, verts=10)
        cyl("sock_" + name, dark, leg, loc=(0, 0, -0.1), r=0.019, depth=0.045, verts=10)
        blob("paw_" + name, dark, leg, loc=(0, 0.008, -0.1), size=(0.022, 0.027, 0.012))
        legs[name] = leg
    band = pivot("Bandage", (0, 0, 0), legs["FL"])
    torus("bandage_wrap", bandage, band, loc=(0, 0, -0.06), major=0.022, minor=0.007)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    el = bpy.data.objects["Ear_L"]
    er = bpy.data.objects["Ear_R"]

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t * 2), 1, 1 + 0.025 * math.sin(t * 2)))
    idle.rot(head, lambda t: (5 * math.sin(t), 14 * math.sin(t) ** 3, 25 * math.sin(t)))  # curious head tilt
    idle.rot(tail, lambda t: (0, 0, 20 * math.sin(t * 2)))
    idle.rot(el, lambda t: (10 * max(0, math.sin(t * 3)) ** 6, 0, 0))
    idle.rot(er, lambda t: (10 * max(0, math.sin(t * 3 + 1)) ** 6, 0, 0))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # bouncy trot
    walk.loc(body, lambda t: (0, 0, 0.01 * abs(math.sin(t * 4))))
    walk.rot(body, lambda t: (2 * math.sin(t * 4), 0, 3 * math.sin(t * 2)))
    walk.rot(head, lambda t: (-4 * math.sin(t * 4), 0, 0))
    walk.rot(tail, lambda t: (6 * math.sin(t * 4), 0, 15 * math.sin(t * 2)))
    for name, ph in (("FL", 0), ("BR", 0), ("FR", math.pi), ("BL", math.pi)):
        walk.rot(legs[name], lambda t, ph=ph: (-32 * math.sin(t * 4 + ph), 0, 0))
        walk.loc(legs[name], lambda t, ph=ph: (0, 0, 0.012 * max(0, math.sin(t * 4 + ph))))

    sleep = Anim("sleep")  # curled up nose-to-tail
    sleep.loc(body, lambda t: (0, 0, -0.07))
    sleep.rot(body, lambda t: (0, 0, 0))
    sleep.scl(body, lambda t: (1.08 + 0.025 * math.sin(t), 1.0, 0.92 + 0.025 * math.sin(t)))
    sleep.rot(neck, lambda t: (-25, 0, -50))
    sleep.loc(neck, lambda t: (0.03, -0.03, -0.045))
    sleep.rot(head, lambda t: (-10, 15, -30))
    sleep.rot(tail, lambda t: (28, 0, 115))
    sleep.loc(tail, lambda t: (0.0, 0.02, -0.02))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    sleep.rot(el, lambda t: (-30, 0, 0))
    sleep.rot(er, lambda t: (-30, 0, 0))
    for name, leg in legs.items():
        sleep.loc(leg, lambda t, n=name: (0, 0.02 if n[0] == "B" else -0.02, -0.065))
        sleep.rot(leg, lambda t, n=name: (-75 if n[0] == "F" else 75, 0, 0))

    animate([idle, walk, sleep])
