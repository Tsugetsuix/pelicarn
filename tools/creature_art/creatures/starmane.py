"""Starmane (legendary): a huge, shaggy mountain beast whose long midnight coat shimmers green and violet,
with little stars caught in its mane."""
import math
from kit import *


def build():
    coat = mat("smane_coat", hexc("#2e3466"), rough=0.85)
    coat2 = mat("smane_coat2", hexc("#3d4583"), rough=0.85)
    green = mat("smane_green", hexc("#45e0a6"), rough=0.6, emit=0.6)
    violet = mat("smane_violet", hexc("#a678ff"), rough=0.6, emit=0.6)
    face_m = mat("smane_face", hexc("#9aa4d8"), rough=0.8)
    nose = mat("smane_nose", hexc("#262040"), rough=0.4)
    horn = mat("smane_horn", hexc("#f2e6c8"), rough=0.5)
    hoof = mat("smane_hoof", hexc("#1d1a2c"), rough=0.5)
    star = mat("smane_star", hexc("#fff6c8"), rough=0.3, emit=3.0)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 1.0), root)
    blob("torso", coat, body, size=(0.45, 0.75, 0.42))
    blob("hump", coat2, body, loc=(0, 0.3, 0.22), size=(0.38, 0.4, 0.3))
    # Long shaggy fringe hanging from the flanks, some strands green or violet.
    fringe = []
    for k in range(22):
        a = k * 2 * math.pi / 22
        x, y = 0.4 * math.cos(a), 0.68 * math.sin(a)
        m = green if k % 6 == 1 else violet if k % 6 == 4 else coat if k % 2 else coat2
        f = pivot("Fringe%02d" % k, (x, y, -0.08), body, rot=(-12 * math.sin(a), 12 * math.cos(a), 0))
        blob("fringe%02d" % k, m, f, loc=(0, 0, -0.22), size=(0.1, 0.1, 0.3), segs=14)
        fringe.append(f)
    tail = pivot("Tail", (0, -0.72, 0.1), body)
    cone("tail", coat2, tail, r1=0.07, r2=0.03, depth=0.4, rot=(160, 0, 0), verts=10)
    cone("tail_tuft", violet, tail, loc=(0, -0.13, -0.36), r1=0.09, r2=0.0, depth=0.25, rot=(170, 0, 0), verts=10)

    head = pivot("Head", (0, 0.72, 0.15), body)
    blob("skull", coat2, head, loc=(0, 0.08, 0.0), size=(0.27, 0.28, 0.26))
    blob("muzzle", face_m, head, loc=(0, 0.3, -0.08), size=(0.17, 0.14, 0.13))
    for side, sx in SIDES:
        blob("nostril_" + side, nose, head, loc=(0.06 * sx, 0.43, -0.06), size=(0.025, 0.012, 0.018), segs=10)
        eye("Eye_" + side, head, (0.15 * sx, 0.27, 0.08), r=0.055, look=(0.4 * sx, 1, 0))
        hp = pivot("Horn_" + side, (0.18 * sx, 0.05, 0.18), head)
        cone("horn_a_" + side, horn, hp, r1=0.06, r2=0.04, depth=0.18, rot=(0, 70 * sx, 0), verts=12)
        cone("horn_b_" + side, horn, hp, loc=(0.16 * sx, 0.0, 0.06), r1=0.042, r2=0.0, depth=0.22, rot=(-20, 10 * sx, 0), verts=12)
        blob("ear_" + side, coat2, head, loc=(0.26 * sx, 0.05, 0.03), size=(0.09, 0.03, 0.05), rot=(0, -20 * sx, 0))
    blob("beard", coat, head, loc=(0, 0.18, -0.25), size=(0.14, 0.1, 0.18))
    # The mane: shaggy strands over the neck and a forelock, with stars caught in them.
    mane = pivot("Mane", (0, 0.5, 0.3), body)
    for k, (x, y, z, a, m) in enumerate(((0.22, 0.05, 0.0, 25, green), (-0.22, 0.05, 0.0, -25, violet), (0.26, -0.15, -0.02, 30, coat2),
                                         (-0.26, -0.15, -0.02, -30, coat2), (0.12, 0.15, 0.08, 15, violet), (-0.12, 0.15, 0.08, -15, green),
                                         (0.0, 0.0, 0.14, 0, coat2), (0.18, -0.3, 0.0, 25, green), (-0.18, -0.3, 0.0, -25, violet))):
        blob("mane%d" % k, m, mane, loc=(x * 1.35, y, z - 0.05), size=(0.11, 0.12, 0.3), rot=(10, a, 0), segs=14)
    blob("forelock", green, head, loc=(0, 0.2, 0.22), size=(0.1, 0.12, 0.08), rot=(30, 0, 0))
    blob("forelock2", violet, head, loc=(0.0, 0.1, 0.25), size=(0.12, 0.1, 0.08))
    stars = []
    for k, (x, y, z) in enumerate(((0.3, 0.05, 0.0), (-0.3, 0.0, -0.05), (0.12, -0.25, 0.25), (-0.1, 0.1, 0.27), (0.32, -0.3, -0.1),
                                    (-0.3, -0.35, 0.0))):
        sp = pivot("Star%d" % k, (x * 1.4, y, z + 0.05), mane)
        for j, r in enumerate(((0, 0, 0), (180, 0, 0), (90, 0, 0), (-90, 0, 0), (0, 90, 0), (0, -90, 0))):
            cone("star%d_%d" % (k, j), star, sp, r1=0.016, depth=0.055, rot=r, verts=6)
        stars.append(sp)

    legs = {}
    for name, x, y in (("FL", 0.26, 0.45), ("FR", -0.26, 0.45), ("BL", 0.26, -0.45), ("BR", -0.26, -0.45)):
        leg = pivot("Leg_" + name, (x, y, 0.65), root)
        cyl("leg_" + name, coat, leg, loc=(0, 0, -0.6), r=0.1, depth=0.6, verts=14)
        blob("cuff_" + name, coat2, leg, loc=(0, 0, -0.48), size=(0.13, 0.13, 0.12))
        cyl("hoof_" + name, hoof, leg, loc=(0, 0.01, -0.65), r=0.11, depth=0.08, verts=14)
        legs[name] = leg

    band = pivot("Bandage", (0, 0, 0), legs["FL"])
    cyl("bandage_wrap", bandage, band, loc=(0, 0, -0.4), r=0.115, depth=0.1, verts=14)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]

    def twinkle(anim):
        for k, sp in enumerate(stars):
            anim.scl(sp, lambda t, k=k: tuple([0.5 + 0.7 * max(0, math.sin(t * (2 + k % 3) + k * 1.7))] * 3))

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.015 * math.sin(t), 1, 1 + 0.02 * math.sin(t)))
    idle.rot(head, lambda t: (5 * math.sin(t * 2), 0, 15 * math.sin(t - 1.25) ** 3))
    idle.rot(mane, lambda t: (4 * math.sin(t * 2), 0, 3 * math.sin(t)))
    idle.rot(tail, lambda t: (0, 0, 15 * math.sin(t)))
    for k, f in enumerate(fringe):
        idle.rot(f, lambda t, k=k: (4 * math.sin(t * 2 + k), 4 * math.cos(t + k), 0))
    twinkle(idle)
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.12 if abs(t - 4.2) < 0.3 else 1))

    walk = Anim("walk")  # big, slow, rolling stride; the coat swings
    walk.loc(body, lambda t: (0, 0, 0.03 * abs(math.sin(t * 2))))
    walk.rot(body, lambda t: (0, 3 * math.sin(t * 2), 0))
    walk.rot(head, lambda t: (5 * math.sin(t * 4), 0, 4 * math.sin(t * 2)))
    walk.rot(tail, lambda t: (0, 0, 20 * math.sin(t * 2)))
    for k, f in enumerate(fringe):
        walk.rot(f, lambda t, k=k: (-10 * math.sin(t * 4 + k * 0.4), 6 * math.sin(t * 2), 0))
    for name, ph in (("FL", 0), ("BR", 0), ("FR", math.pi), ("BL", math.pi)):
        walk.rot(legs[name], lambda t, ph=ph: (-22 * math.sin(t * 2 + ph), 0, 0))
        walk.loc(legs[name], lambda t, ph=ph: (0, 0, 0.06 * max(0, math.sin(t * 2 + ph))))
    twinkle(walk)

    sleep = Anim("sleep")  # lying down in its coat, chin on the ground
    sleep.loc(body, lambda t: (0, 0, -0.5))
    sleep.scl(body, lambda t: (1.08 + 0.02 * math.sin(t), 1, 0.95 + 0.02 * math.sin(t)))
    sleep.rot(head, lambda t: (22, 0, 10))
    sleep.loc(head, lambda t: (0, 0.0, -0.22))
    for k, f in enumerate(fringe):
        sleep.rot(f, lambda t, k=k: (0, 0, 0))
        sleep.scl(f, lambda t: (1.3, 1.3, 0.5))
    for name in legs:
        f = name[0] == "F"
        sleep.loc(legs[name], lambda t: (0, 0, -0.5))
        sleep.rot(legs[name], lambda t, f=f: (-90 if f else 90, 0, 0))
        sleep.scl(legs[name], lambda t: (1, 1, 0.5))
    for k, sp in enumerate(stars):
        sleep.scl(sp, lambda t, k=k: tuple([0.6 + 0.3 * math.sin(t + k)] * 3))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))

    animate([idle, walk, sleep])
