"""Tawny owl: a round brown woodland owl with a pale facial disc, big dark
eyes, a small hooked bill, a streaky front and pale spots along the wings."""
import math
from kit import *


def build():
    brown = mat("owl_brown", hexc("#8a5028"), rough=0.75)
    dark = mat("owl_dark", hexc("#5e341c"), rough=0.75)
    buff = mat("owl_buff", hexc("#e0b47c"), rough=0.8)
    disc = mat("owl_disc", hexc("#c78f5a"), rough=0.8)
    cream = mat("owl_cream", hexc("#f2dcb4"), rough=0.8)
    bill = mat("owl_bill", hexc("#e6d29a"), rough=0.4)
    talon = mat("owl_talon", hexc("#3a3034"), rough=0.4)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.13), root)
    blob("torso", brown, body, size=(0.12, 0.11, 0.135))
    blob("front", buff, body, loc=(0, 0.04, -0.01), size=(0.095, 0.08, 0.11))
    for i, (x, z) in enumerate(((-0.03, 0.03), (0.03, 0.03), (0.0, -0.02), (-0.045, -0.04), (0.045, -0.04), (0, 0.07), (-0.025, -0.08), (0.025, -0.08))):
        blob("streak%d" % i, dark, body, loc=(x, 0.112 - abs(x) * 0.35 - abs(z) * 0.18, z), size=(0.007, 0.006, 0.018), segs=10)
    tail = pivot("Tail", (0, -0.09, -0.07), body)
    cone("tail", dark, tail, r1=0.04, depth=0.05, rot=(140, 0, 0), scale=(1.3, 0.5, 1), verts=10)

    head = pivot("Head", (0, 0.01, 0.15), body)
    blob("head", brown, head, size=(0.11, 0.095, 0.09))
    blob("facedisc", disc, head, loc=(0, 0.05, -0.005), size=(0.092, 0.05, 0.075))
    blob("brow", dark, head, loc=(0, 0.075, 0.032), size=(0.012, 0.02, 0.035), rot=(20, 0, 0))
    for side, sx in SIDES:
        blob("eyedisc_" + side, cream, head, loc=(0.038 * sx, 0.07, 0.0), size=(0.034, 0.03, 0.034), rot=(0, 0, -20 * sx))
        eye("Eye_" + side, head, (0.036 * sx, 0.092, 0.004), r=0.026, look=(0.25 * sx, 1, 0))
    beak = pivot("Beak", (0, 0.098, -0.022), head)
    cone("bill", bill, beak, r1=0.012, r2=0.0, depth=0.028, rot=(-150, 0, 0), scale=(0.8, 1, 1), verts=8)

    wings = []
    for side, sx in SIDES:
        w = pivot("Wing_" + side, (0.105 * sx, 0.0, 0.07), body)
        blob("wing_" + side, dark, w, loc=(0.008 * sx, -0.015, -0.075), size=(0.03, 0.08, 0.1), rot=(12, 0, 0))
        for j, (y, z) in enumerate(((0.02, -0.03), (-0.01, -0.06), (-0.04, -0.09), (0.0, -0.11))):
            blob("wingspot%d_" % j + side, cream, w, loc=(0.035 * sx, y - 0.01, z), size=(0.006, 0.012, 0.008), segs=10)
        wings.append(w)
    band = pivot("Bandage", (0, 0, 0), wings[0])
    torus("bandage_wrap", bandage, band, loc=(0.008, -0.012, -0.07), major=0.033, minor=0.0075, rot=(0, 0, 0), scale=(1.05, 2.5, 1.2))

    feet = []
    for side, sx in SIDES:
        f = pivot("Foot_" + side, (0.045 * sx, 0.04, 0.02), root)
        blob("leg_" + side, buff, f, loc=(0, 0, 0.0), size=(0.026, 0.026, 0.026), segs=16)
        for j, a in enumerate((-25, 0, 25)):
            cone("talon%d_" % j + side, talon, f, loc=(0, 0.015, -0.012), r1=0.006, r2=0.0, depth=0.03,
                 rot=(-95, 0, a), verts=6)
        feet.append(f)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    wl, wr = wings

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t), 1, 1 + 0.025 * math.sin(t)))
    # owls swivel their whole head and tilt it curiously
    idle.rot(head, lambda t: (0, 14 * math.sin(t * 2) * max(0, math.sin(t)), 70 * math.sin(t) ** 3))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.12 if abs(t - 3.3) < 0.3 else 1))

    walk = Anim("walk")  # a hopping, side-to-side shuffle
    walk.loc(root, lambda t: (0, 0, 0.025 * abs(math.sin(t * 2))))
    walk.rot(body, lambda t: (0, 10 * math.sin(t * 2), 0))
    walk.rot(head, lambda t: (0, -10 * math.sin(t * 2), 0))
    walk.rot(wl, lambda t: (0, -12 * abs(math.sin(t * 2)), 0))
    walk.rot(wr, lambda t: (0, 12 * abs(math.sin(t * 2)), 0))
    walk.rot(tail, lambda t: (0, 0, 10 * math.sin(t * 2)))

    sleep = Anim("sleep")  # fluffed up, eyes shut, head sunk
    sleep.scl(body, lambda t: (1.1 + 0.025 * math.sin(t), 1.05, 0.96 + 0.025 * math.sin(t)))
    sleep.loc(body, lambda t: (0, 0, -0.01))
    sleep.loc(head, lambda t: (0, 0, -0.03))
    sleep.rot(head, lambda t: (12, 10, 0))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))

    fly = Anim("fly")
    fly.rot(body, lambda t: (-50, 0, 0))
    fly.loc(body, lambda t: (0, 0, 0.08 + 0.012 * math.sin(t * 4)))
    fly.rot(head, lambda t: (45, 0, 0))
    fly.rot(wl, lambda t: (0, -80 - 50 * math.sin(t * 4), 0))
    fly.rot(wr, lambda t: (0, 80 + 50 * math.sin(t * 4), 0))
    for f in feet:
        fly.loc(f, lambda t: (0, -0.02, 0.06))
        fly.rot(f, lambda t: (-40, 0, 0))

    animate([idle, walk, sleep, fly])
