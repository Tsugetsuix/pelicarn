"""Grey heron: tall grey wader with a white S-neck, black eye stripe and plume, and a yellow dagger beak."""
import math
from kit import *


def build():
    grey = mat("heron_grey", hexc("#7d8896"), rough=0.7)
    dark = mat("heron_dark", hexc("#3a3d48"), rough=0.6)
    white = mat("heron_white", hexc("#f4f2ec"), rough=0.7)
    black = mat("heron_black", hexc("#202028"), rough=0.5)
    yellow = mat("heron_yellow", hexc("#f2c23a"), rough=0.45)
    leg = mat("heron_leg", hexc("#c9a25a"), rough=0.6)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    legs = []
    for side, sx in SIDES:
        l = pivot("Leg_" + side, (0.04 * sx, -0.01, 0.36), root)
        cyl("thigh_" + side, grey, l, loc=(0, 0, -0.06), r=0.02, depth=0.07)
        cyl("shin_" + side, leg, l, loc=(0, 0, -0.355), r=0.012, depth=0.32)
        blob("knee_" + side, leg, l, loc=(0, 0, -0.17), size=(0.016, 0.016, 0.018))
        for i, a in enumerate((-30, 0, 30)):
            cone("toe_%s%d" % (side, i), leg, l, loc=(0, 0, -0.355), r1=0.007, depth=0.06, rot=(-90, 0, a), verts=8)
        cone("toe_%s_back" % side, leg, l, loc=(0, 0, -0.355), r1=0.006, depth=0.035, rot=(90, 0, 0), verts=8)
        legs.append(l)
    band = pivot("Bandage", (0, 0, 0), legs[0])
    torus("bandage_wrap", bandage, band, loc=(0, 0, -0.27), major=0.017, minor=0.007)
    cyl("bandage_line", bandage, band, loc=(0, 0, -0.24), r=0.014, depth=0.03)

    body = pivot("Body", (0, 0, 0.45), root)
    blob("torso", grey, body, loc=(0, -0.01, 0), size=(0.085, 0.15, 0.085), rot=(-15, 0, 0))
    blob("breast", white, body, loc=(0, 0.08, 0.0), size=(0.065, 0.06, 0.075))
    tail = pivot("Tail", (0, -0.14, -0.03), body)
    cone("tail", dark, tail, r1=0.035, depth=0.07, rot=(110, 0, 0), scale=(1.4, 0.5, 1))

    wings = []
    for side, sx in SIDES:
        w = pivot("Wing_" + side, (0.07 * sx, 0.08, 0.03), body)
        blob("wing_" + side, grey, w, loc=(0, -0.1, -0.01), size=(0.025, 0.13, 0.05), rot=(-12, 0, 0))
        blob("wingtip_" + side, dark, w, loc=(0, -0.2, -0.025), size=(0.018, 0.05, 0.026), rot=(-12, 0, 0))
        wings.append(w)

    neck = pivot("Neck", (0, 0.11, 0.04), body)
    blob("neck_low", white, neck, loc=(0, 0.02, 0.05), size=(0.033, 0.035, 0.07), rot=(-25, 0, 0))
    blob("neck_high", white, neck, loc=(0, 0.035, 0.14), size=(0.028, 0.03, 0.06), rot=(15, 0, 0))
    for i in range(4):
        blob("streak%d" % i, black, neck, loc=(0, 0.05 + 0.004 * i, 0.04 + 0.03 * i), size=(0.004, 0.006, 0.012))
    head = pivot("Head", (0, 0.02, 0.2), neck)
    blob("head", white, head, loc=(0, 0.01, 0), size=(0.042, 0.055, 0.042))
    for side, sx in SIDES:
        blob("stripe_" + side, black, head, loc=(0.025 * sx, -0.01, 0.022), size=(0.02, 0.05, 0.012))
        eye("Eye_" + side, head, (0.033 * sx, 0.03, 0.012), r=0.014, look=(0.5 * sx, 1, 0))
    cone("plume_a", black, head, loc=(0, -0.04, 0.02), r1=0.008, depth=0.09, rot=(105, 0, 0), verts=8)
    cone("plume_b", black, head, loc=(0, -0.04, 0.015), r1=0.006, depth=0.075, rot=(112, 0, 0), verts=8)
    beak = pivot("Beak", (0, 0.05, -0.005), head)
    cone("beak", yellow, beak, r1=0.017, depth=0.15, rot=(-90, 0, 0), scale=(0.8, 1, 1))

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    wl, wr = wings
    ll, lr = legs

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t), 1, 1 + 0.025 * math.sin(t)))
    idle.rot(neck, lambda t: (4 * math.sin(t), 0, 0))
    idle.rot(head, lambda t: (6 * math.sin(t * 2), 0, 30 * math.sin(t) ** 3))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # slow, careful stalking strides
    walk.loc(body, lambda t: (0, 0, 0.01 * abs(math.sin(t))))
    walk.rot(body, lambda t: (0, 3 * math.sin(t), 0))
    walk.loc(neck, lambda t: (0, 0.02 * math.sin(t * 2), 0))
    walk.rot(ll, lambda t: (-28 * math.sin(t), 0, 0))
    walk.loc(ll, lambda t: (0, 0, 0.03 * max(0, math.sin(t))))
    walk.rot(lr, lambda t: (28 * math.sin(t), 0, 0))
    walk.loc(lr, lambda t: (0, 0, 0.03 * max(0, -math.sin(t))))

    sleep = Anim("sleep")  # hunched on one leg, neck sunk into the shoulders
    sleep.loc(body, lambda t: (0, 0, -0.03 + 0.004 * math.sin(t)))
    sleep.scl(body, lambda t: (1.05 + 0.02 * math.sin(t), 1, 1.0 + 0.02 * math.sin(t)))
    sleep.rot(neck, lambda t: (25, 0, 0))
    sleep.loc(neck, lambda t: (0, -0.05, -0.13))
    sleep.rot(head, lambda t: (-35, 0, 0))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    sleep.loc(lr, lambda t: (0, 0, 0.17))
    sleep.rot(lr, lambda t: (-60, 0, 0))
    sleep.scl(lr, lambda t: (1, 1, 0.55))

    fly = Anim("fly")  # neck folded back, legs trailing, big slow beats
    fly.loc(body, lambda t: (0, 0, 0.1 + 0.015 * math.sin(t * 2)))
    fly.rot(neck, lambda t: (-50, 0, 0))
    fly.loc(neck, lambda t: (0, -0.02, -0.08))
    fly.rot(head, lambda t: (50, 0, 0))
    fly.rot(wl, lambda t: (-10 - 40 * math.sin(t * 2), 0, 85))
    fly.rot(wr, lambda t: (-10 - 40 * math.sin(t * 2), 0, -85))
    fly.rot(ll, lambda t: (-85, 0, 0))
    fly.rot(lr, lambda t: (-85, 0, 0))
    fly.loc(ll, lambda t: (0, -0.08, 0.1))
    fly.loc(lr, lambda t: (0, -0.08, 0.1))

    animate([idle, walk, sleep, fly])
