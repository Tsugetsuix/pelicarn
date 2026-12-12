"""Mistwader (invented, legendary): a towering pale wader with shaggy grey fur, plate-wide feet and soft
glowing mist that curls around its legs. Only walks when the fog is thick."""
import math
from kit import *


def build():
    fur = mat("mist_fur", hexc("#b4bdc9"), rough=0.9)
    fur2 = mat("mist_fur2", hexc("#8893a5"), rough=0.9)
    fur3 = mat("mist_fur3", hexc("#dce2e9"), rough=0.9)
    legm = mat("mist_leg", hexc("#8e98a8"), rough=0.6)
    beakm = mat("mist_beak", hexc("#5c6680"), rough=0.4)
    tipm = mat("mist_tip", hexc("#e6c86a"), rough=0.4)
    mist = mat("mist_mist", hexc("#d6e6f8"), rough=0.9, emit=0.6)
    glow = mat("mist_glow", hexc("#bfe4ff"), rough=0.3, emit=1.5)
    chain = mat("mist_chain", hexc("#6a5040"), rough=0.5, metal=0.6)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    legs = []
    for side, sx in SIDES:
        l = pivot("Leg_" + side, (0.2 * sx, 0.0, 1.55), root)
        cyl("thigh_" + side, fur2, l, loc=(0, 0, -0.35), r=0.11, depth=0.4)
        cyl("shin_" + side, legm, l, loc=(0, 0, -1.5), r=0.05, depth=1.2)
        blob("knee_" + side, legm, l, loc=(0, 0, -0.75), size=(0.075, 0.075, 0.08))
        blob("foot_" + side, legm, l, loc=(0, 0.05, -1.52), size=(0.15, 0.17, 0.03))
        for i, a in enumerate((-35, 0, 35)):
            cone("toe_%s%d" % (side, i), legm, l, loc=(0, 0.05, -1.52), r1=0.04, depth=0.26, rot=(-90, 0, a), verts=8, scale=(1, 1, 1))
        legs.append(l)
    band = pivot("Bandage", (0, 0, 0), legs[0])
    torus("bandage_wrap", bandage, band, loc=(0, 0, -1.2), major=0.065, minor=0.022)
    torus("bandage_wrap2", bandage, band, loc=(0, 0, -1.13), major=0.063, minor=0.022)
    torus("chain_link", chain, band, loc=(0.06, 0.02, -1.28), major=0.045, minor=0.013, rot=(90, 0, 30), scale=(1, 1.5, 1))

    mists = []
    for i in range(5):  # soft mist puffs drifting round the feet
        a = i * 2 * math.pi / 5
        p = pivot("Mist%d" % i, (0.55 * math.cos(a), 0.55 * math.sin(a), 0.12), root)
        for j, (dx, dy, dz, r) in enumerate(((0, 0, 0.05, 0.16), (0.14, 0.04, 0.03, 0.11), (-0.12, -0.05, 0.02, 0.1))):
            blob("mist%d_%d" % (i, j), mist, p, loc=(dx, dy, dz), size=(r, r, r * 0.75), segs=14)
        mists.append(p)

    body = pivot("Body", (0, 0, 1.75), root)
    blob("torso", fur, body, loc=(0, 0, 0), size=(0.42, 0.55, 0.42), rot=(-10, 0, 0))
    blob("chest", fur3, body, loc=(0, 0.3, 0.02), size=(0.3, 0.25, 0.32))
    # Shaggy skirt of hanging fur tufts.
    n = 0
    for ring, (zz, rr, ln) in enumerate(((-0.15, 0.42, 0.35), (0.12, 0.4, 0.28))):
        for k in range(14):
            a = 2 * math.pi * (k + 0.5 * ring) / 14
            x, y = rr * math.sin(a), rr * 1.25 * math.cos(a)
            cone("tuft%02d" % n, (fur, fur2, fur3)[(k + ring) % 3], body, loc=(x, y, zz), r1=0.11, depth=ln,
                 rot=(180 - 25 * math.cos(a), -25 * math.sin(a), 0), verts=7)
            n += 1
    tail = pivot("Tail", (0, -0.5, 0.0), body)
    for k in range(3):
        cone("tailplume%d" % k, (fur3, fur, fur2)[k], tail, loc=(0.08 * (k - 1), 0, 0), r1=0.08, depth=0.5, rot=(120, 0, 15 * (k - 1)), verts=8)

    wings = []
    for side, sx in SIDES:
        w = pivot("Wing_" + side, (0.36 * sx, 0.2, 0.1), body)
        blob("wing_" + side, fur2, w, loc=(0, -0.3, -0.05), size=(0.08, 0.42, 0.24), rot=(-12, 0, 0))
        for k in range(3):
            cone("wtuft_%s%d" % (side, k), fur, w, loc=(0.03 * sx, -0.2 - 0.18 * k, -0.15), r1=0.07, depth=0.22, rot=(180, 0, 0), verts=7)
        wings.append(w)

    neck = pivot("Neck", (0, 0.38, 0.22), body)
    blob("neck_low", fur, neck, loc=(0, 0.05, 0.25), size=(0.16, 0.16, 0.34), rot=(-20, 0, 0))
    blob("neck_high", fur3, neck, loc=(0, 0.12, 0.62), size=(0.12, 0.12, 0.25), rot=(10, 0, 0))
    for k in range(6):  # shaggy mane
        cone("mane%d" % k, (fur2, fur)[k % 2], neck, loc=(0, -0.08 + 0.025 * k, 0.15 + 0.1 * k), r1=0.08, depth=0.3,
             rot=(150, 0, 0), verts=7)
    head = pivot("Head", (0, 0.13, 0.85), neck)
    head.scale = (1.35, 1.35, 1.35)
    blob("head", fur3, head, loc=(0, 0.02, 0.0), size=(0.16, 0.19, 0.15))
    for k in range(4):  # wispy crest plumes
        cone("plume%d" % k, (fur, fur3)[k % 2], head, loc=(0.03 * (k - 1.5), -0.1, 0.08), r1=0.035, depth=0.45 - 0.05 * k,
             rot=(115 + 6 * k, 0, 8 * (k - 1.5)), verts=8)
    blob("crest_glow", glow, head, loc=(0, -0.05, 0.14), size=(0.035, 0.035, 0.035), segs=12)
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.115 * sx, 0.08, 0.04), r=0.055, look=(0.5 * sx, 1, 0))
        blob("brow_" + side, fur, head, loc=(0.1 * sx, 0.06, 0.1), size=(0.06, 0.05, 0.03), rot=(0, 20 * sx, 0))
    beak = pivot("Beak", (0, 0.17, -0.02), head)
    cone("beak", beakm, beak, r1=0.065, depth=0.6, rot=(-92, 0, 0), scale=(0.75, 1, 1))
    cone("beaktip", tipm, beak, loc=(0, 0.45, -0.016), r1=0.022, depth=0.15, rot=(-92, 0, 0), scale=(0.75, 1, 1))

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    wl, wr = wings
    ll, lr = legs

    def drift(anim, k, amp):
        for i, p in enumerate(mists):
            anim.loc(p, lambda t, i=i: (amp * math.sin(t * k + i * 1.3), amp * math.cos(t * k + i * 1.3), 0.04 * math.sin(t * 2 + i)))
            anim.scl(p, lambda t, i=i: (1 + 0.2 * math.sin(t * 2 + i * 2),) * 3)

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.015 * math.sin(t), 1, 1 + 0.02 * math.sin(t)))
    idle.rot(neck, lambda t: (4 * math.sin(t), 0, 5 * math.sin(t)))
    idle.rot(head, lambda t: (5 * math.sin(t * 2), 0, 28 * math.sin(t) ** 3))
    idle.rot(tail, lambda t: (0, 0, 6 * math.sin(t * 2)))
    drift(idle, 1, 0.08)
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # slow, high-stepping wade
    walk.loc(body, lambda t: (0, 0, 0.04 * abs(math.sin(t))))
    walk.rot(body, lambda t: (0, 3 * math.sin(t), 0))
    walk.loc(neck, lambda t: (0, 0.06 * math.sin(t * 2), 0))
    walk.rot(head, lambda t: (-4 * math.sin(t * 2), 0, 0))
    walk.rot(ll, lambda t: (-24 * math.sin(t), 0, 0))
    walk.loc(ll, lambda t: (0, 0, 0.12 * max(0, math.sin(t))))
    walk.rot(lr, lambda t: (24 * math.sin(t), 0, 0))
    walk.loc(lr, lambda t: (0, 0, 0.12 * max(0, -math.sin(t))))
    drift(walk, 1, 0.15)

    sleep = Anim("sleep")  # settled low on folded legs, head buried in its shaggy shoulders
    sleep.loc(body, lambda t: (0, 0, -1.25 + 0.015 * math.sin(t)))
    sleep.scl(body, lambda t: (1.04 + 0.02 * math.sin(t), 1, 1 + 0.02 * math.sin(t)))
    sleep.rot(neck, lambda t: (30, 0, 0))
    sleep.loc(neck, lambda t: (0, -0.2, -0.5))
    sleep.rot(head, lambda t: (-40, 0, 0))
    for l in legs:
        sleep.loc(l, lambda t: (0, 0, -1.2))
        sleep.scl(l, lambda t: (1, 1, 0.22))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    drift(sleep, 1, 0.05)

    animate([idle, walk, sleep])
