"""Large flying fox: a big fruit bat with a fox-like face, golden mantle and wide leathery wings."""
import math
from kit import *


def build():
    fur = mat("ffox_fur", hexc("#3a2c28"), rough=0.85)
    mantle = mat("ffox_mantle", hexc("#e09a30"), rough=0.85)
    face = mat("ffox_face", hexc("#7a4a2a"), rough=0.85)
    wing = mat("ffox_wing", hexc("#4a3630"), rough=0.6)
    bone = mat("ffox_bone", hexc("#2a201e"), rough=0.6)
    nose = mat("ffox_nose", hexc("#1e1618"), rough=0.3)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    feet = []
    for side, sx in SIDES:
        f = pivot("Foot_" + side, (0.03 * sx, -0.01, 0.02), root)
        blob("foot_" + side, fur, f, loc=(0, 0.01, -0.01), size=(0.015, 0.02, 0.01))
        for k in range(3):
            cone("claw_%s%d" % (side, k), bone, f, loc=(0.007 * (k - 1), 0.025, -0.012), r1=0.003, depth=0.012, rot=(-90, 0, 0), verts=6)
        feet.append(f)

    body = pivot("Body", (0, 0, 0.11), root)  # sits upright, wrapped in its wings
    blob("torso", fur, body, loc=(0, 0, 0), size=(0.06, 0.055, 0.095))
    blob("mantle", mantle, body, loc=(0, 0.005, 0.07), size=(0.058, 0.052, 0.04))
    head = pivot("Head", (0, 0.01, 0.1), body)
    blob("head", face, head, loc=(0, 0.0, 0.0), size=(0.045, 0.045, 0.042))
    snout = pivot("Snout", (0, 0.035, -0.008), head)
    cone("snout", face, snout, r1=0.022, r2=0.009, depth=0.04, rot=(-90, 0, 0), scale=(1, 0.85, 1))
    blob("nose", nose, snout, loc=(0, 0.04, 0.002), size=(0.009, 0.007, 0.007))
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.026 * sx, 0.035, 0.012), r=0.015, look=(0.5 * sx, 1, 0))
        cone("ear_" + side, fur, head, loc=(0.025 * sx, -0.005, 0.03), r1=0.013, depth=0.035, rot=(0, 20 * sx, 0), verts=10, scale=(1, 0.6, 1))

    wings = []
    for side, sx in SIDES:
        w = pivot("Wing_" + side, (0.05 * sx, 0.0, 0.06), body)
        # Folded: the membrane hangs down the side like a cloak. Spread: swing it out sideways.
        blob("membrane_" + side, wing, w, loc=(0.01 * sx, 0.01, -0.08), size=(0.008, 0.07, 0.1), rot=(0, -8 * sx, 0))
        cyl("arm_" + side, bone, w, loc=(0.012 * sx, 0.0, 0.0), r=0.008, depth=0.14, rot=(180, 0, 0), verts=8)
        for k, a in enumerate((25, 50)):
            cyl("finger_%s%d" % (side, k), bone, w, loc=(0.018 * sx, 0.0, -0.12), r=0.0035, depth=0.09,
                rot=(-a, 0, 0), verts=6)
        cone("thumb_" + side, bone, w, loc=(0.0, 0.01, 0.005), r1=0.005, depth=0.018, rot=(-60, 0, 0), verts=6)
        wings.append(w)
    band = pivot("Bandage", (0, 0, 0), wings[0])
    torus("bandage_wrap", bandage, band, loc=(0.012, 0.0, -0.05), major=0.03, minor=0.008, scale=(0.55, 1.05, 1))

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    wl, wr = wings
    fl, fr = feet

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t * 2), 1 + 0.02 * math.sin(t * 2), 1))
    idle.rot(head, lambda t: (6 * math.sin(t * 2), 0, 30 * math.sin(t) ** 3))
    idle.rot(snout, lambda t: (5 * math.sin(t * 8), 0, 0))
    idle.rot(wl, lambda t: (0, -8 * max(0, math.sin(t * 2)), 0))
    idle.rot(wr, lambda t: (0, 8 * max(0, math.sin(t * 2)), 0))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # clambering on its wrists, hunched forward
    walk.rot(body, lambda t: (-45, 0, 8 * math.sin(t * 2)))
    walk.loc(body, lambda t: (0, 0.02, -0.02 + 0.01 * abs(math.sin(t * 2))))
    walk.rot(head, lambda t: (40, 0, 0))
    walk.rot(wl, lambda t: (35 * math.sin(t * 2), -15, 0))
    walk.rot(wr, lambda t: (-35 * math.sin(t * 2), 15, 0))
    walk.rot(fl, lambda t: (-30 * math.sin(t * 2), 0, 0))
    walk.rot(fr, lambda t: (30 * math.sin(t * 2), 0, 0))

    sleep = Anim("sleep")  # wrapped up tight, head tucked
    sleep.loc(body, lambda t: (0, 0, -0.01))
    sleep.scl(body, lambda t: (1 + 0.02 * math.sin(t), 1 + 0.02 * math.sin(t), 0.97))
    sleep.rot(head, lambda t: (-35, 0, 0))
    sleep.loc(head, lambda t: (0, 0.0, -0.015))
    sleep.rot(wl, lambda t: (0, 0, -35))
    sleep.rot(wr, lambda t: (0, 0, 35))
    sleep.scl(wl, lambda t: (1.6, 1.3, 1))
    sleep.scl(wr, lambda t: (1.6, 1.3, 1))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))

    fly = Anim("fly")  # body flat, huge wings rowing
    fly.rot(body, lambda t: (-80, 0, 0))
    fly.loc(body, lambda t: (0, 0, 0.12 + 0.02 * math.sin(t * 4)))
    fly.rot(head, lambda t: (70, 0, 0))
    fly.rot(wl, lambda t: (0, -95 + 35 * math.sin(t * 4), 0))
    fly.rot(wr, lambda t: (0, 95 - 35 * math.sin(t * 4), 0))
    fly.scl(wl, lambda t: (1, 2.2, 2.0))
    fly.scl(wr, lambda t: (1, 2.2, 2.0))
    fly.loc(fl, lambda t: (0, -0.08, 0.11))
    fly.loc(fr, lambda t: (0, -0.08, 0.11))

    animate([idle, walk, sleep, fly])
