"""Sparkfinch: a sparrow-sized sky finch with copper-tipped feathers that crackle with tiny sparks."""
import math
from kit import *


def build():
    buff = mat("spark_buff", hexc("#f2dcb6"), rough=0.75)
    brown = mat("spark_brown", hexc("#9b6a45"), rough=0.7)
    slate = mat("spark_slate", hexc("#6f7f9c"), rough=0.65)
    copper = mat("spark_copper", hexc("#f08a3c"), rough=0.35, metal=0.4)
    beakm = mat("spark_beak", hexc("#f0c070"), rough=0.4)
    sparkm = mat("spark_glow", hexc("#ffd23a"), rough=0.3, emit=1.5)
    pink = mat("spark_leg", hexc("#d99a86"), rough=0.6)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.058), root, rot=(-8, 0, 0))
    blob("torso", brown, body, size=(0.042, 0.05, 0.045))
    blob("belly", buff, body, loc=(0, 0.016, -0.006), size=(0.036, 0.04, 0.038))
    tail = pivot("Tail", (0, -0.042, 0.006), body)
    for k, a in enumerate((-12, 0, 12)):
        cone("tail%d" % k, slate, tail, r1=0.012, r2=0.011, depth=0.045, rot=(108, 0, a), scale=(1, 0.35, 1), verts=8)
        blob("tailtip%d" % k, copper, tail, loc=(math.sin(math.radians(a)) * 0.045, -0.043, -0.014), size=(0.014, 0.011, 0.005),
             rot=(18, 0, -a))

    head = pivot("Head", (0, 0.03, 0.042), body, rot=(8, 0, 0))
    blob("skull", slate, head, loc=(0, 0, 0.008), size=(0.036, 0.036, 0.034))
    blob("cheeks", buff, head, loc=(0, 0.016, -0.006), size=(0.03, 0.024, 0.022))
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.022 * sx, 0.025, 0.012), r=0.011, look=(0.5 * sx, 1, 0))
    cone("beak", beakm, head, loc=(0, 0.032, 0.0), r1=0.01, r2=0.002, depth=0.018, rot=(-95, 0, 0), verts=10)
    crest = pivot("Crest", (0, -0.006, 0.038), head)
    for k, a in enumerate((-20, 0, 20)):
        cone("crest%d" % k, copper, crest, r1=0.006, r2=0.001, depth=0.026, rot=(-25 + 0.0 * a, a, 0), verts=8)
    sparks = []
    for k, (x, y, z) in enumerate(((0.012, 0.0, 0.032), (-0.014, -0.004, 0.026), (0.0, -0.012, 0.04))):
        sp = pivot("Spark%d" % k, (x, y, z), crest)
        for j, r in enumerate(((0, 0, 0), (90, 0, 0), (0, 90, 0))):
            cone("spark%d_%d" % (k, j), sparkm, sp, loc=(0, 0, 0), r1=0.004, depth=0.011, rot=r, verts=6)
            cone("spark%d_%db" % (k, j), sparkm, sp, loc=(0, 0, 0), r1=0.004, depth=0.011, rot=(r[0] + 180, r[1], r[2]), verts=6)
        sparks.append(sp)

    wings = []
    for side, sx in SIDES:
        w = pivot("Wing_" + side, (0.036 * sx, 0.004, 0.022), body, rot=(-30, 0, 0))
        blob("wing_" + side, slate, w, loc=(0.002 * sx, 0, -0.03), size=(0.01, 0.026, 0.038))
        for k in range(3):
            blob("wingtip_%s%d" % (side, k), copper, w, loc=(0.004 * sx, 0.01 - 0.01 * k, -0.062), size=(0.01, 0.011, 0.016))
        wings.append(w)
    band = pivot("Bandage", (0, 0, 0), wings[0])
    torus("bandage_wrap", bandage, band, loc=(0.002, 0, -0.028), major=0.012, minor=0.004, rot=(0, 90, 0), scale=(1, 2.1, 1))

    legs = []
    for side, sx in SIDES:
        l = pivot("Leg_" + side, (0.016 * sx, 0.006, 0.025), root)
        cyl("shin_" + side, pink, l, loc=(0, 0, -0.024), r=0.004, depth=0.026, verts=8)
        for k, a in enumerate((-30, 0, 30, 180)):
            cone("toe_%s%d" % (side, k), pink, l, loc=(0, 0, -0.024), r1=0.003, r2=0.002, depth=0.013, rot=(-88, 0, a), verts=6)
        legs.append(l)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    wl, wr = wings
    ll, lr = legs

    def flicker(k):
        return lambda t: tuple([0.4 + 0.8 * max(0, math.sin(t * (5 + k) + k * 2.1))] * 3)

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.03 * math.sin(t * 2), 1 + 0.03 * math.sin(t * 2), 1 + 0.04 * math.sin(t * 2)))
    idle.rot(head, lambda t: (10 * math.sin(t * 3), 0, 35 * math.sin(t - 1.25) ** 3))
    idle.rot(tail, lambda t: (12 * math.sin(t * 4), 0, 0))
    idle.rot(crest, lambda t: (8 * math.sin(t * 4), 0, 0))
    for k, sp in enumerate(sparks):
        idle.scl(sp, flicker(k))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # quick little hops
    walk.loc(root, lambda t: (0, 0, 0.018 * abs(math.sin(t * 4))))
    walk.rot(body, lambda t: (-8 * math.cos(t * 8), 0, 0))
    walk.rot(ll, lambda t: (-30 * math.cos(t * 8), 0, 0))
    walk.rot(lr, lambda t: (-30 * math.cos(t * 8), 0, 0))
    walk.rot(tail, lambda t: (15 * math.cos(t * 8), 0, 0))
    walk.rot(wl, lambda t: (0, -12 * abs(math.sin(t * 4)), 0))
    walk.rot(wr, lambda t: (0, 12 * abs(math.sin(t * 4)), 0))
    for k, sp in enumerate(sparks):
        walk.scl(sp, flicker(k))

    sleep = Anim("sleep")  # a fluffed-up ball, sparks out
    sleep.loc(body, lambda t: (0, 0, -0.012))
    sleep.scl(body, lambda t: (1.15 + 0.03 * math.sin(t), 1.1, 1.0 + 0.03 * math.sin(t)))
    sleep.rot(head, lambda t: (25, 0, 150))
    sleep.loc(head, lambda t: (0, -0.018, -0.012))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for sp in sparks:
        sleep.scl(sp, lambda t: (0.01, 0.01, 0.01))
    for l in legs:
        sleep.scl(l, lambda t: (1, 1, 0.4))
        sleep.loc(l, lambda t: (0, 0, -0.014))

    fly = Anim("fly")
    fly.rot(body, lambda t: (-35, 0, 0))
    fly.loc(body, lambda t: (0, 0, 0.03 + 0.008 * math.sin(t * 8)))
    fly.rot(head, lambda t: (30, 0, 0))
    fly.rot(wl, lambda t: (30, -90 - 60 * math.sin(t * 10), 0))
    fly.rot(wr, lambda t: (30, 90 + 60 * math.sin(t * 10), 0))
    fly.rot(ll, lambda t: (-70, 0, 0))
    fly.rot(lr, lambda t: (-70, 0, 0))
    for k, sp in enumerate(sparks):
        fly.scl(sp, flicker(k))

    animate([idle, walk, sleep, fly])
