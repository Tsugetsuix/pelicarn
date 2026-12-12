"""Dawn heron (legendary): a tall rose-gold heron whose plumes glow like a second sunrise."""
import math
from kit import *


def wing(name, parent, loc, span, chord, m, tipm, n_tips=5):
    """A wing folded back along the flank (rest pose); fly anim rotates it out sideways."""
    w = pivot(name, loc, parent, rot=(-75, 0, 0))
    blob(name.lower() + "_arm", m, w, loc=(0, 0, -span * 0.42), size=(span * 0.06, chord * 0.5, span * 0.5))
    for k in range(n_tips):
        cone("%s_tip%d" % (name.lower(), k), tipm, w, loc=(0, chord * (0.3 - 0.6 * k / max(1, n_tips - 1)), -span * 0.72),
             r1=chord * 0.12, r2=chord * 0.02, depth=span * 0.38, rot=(180 + (k - (n_tips - 1) / 2) * 8, 0, 0),
             scale=(0.4, 1, 1), verts=8)
    return w


def build():
    rose = mat("dheron_rose", hexc("#ee8580"), rough=0.5)
    blush = mat("dheron_blush", hexc("#ffb79e"), rough=0.55)
    gold = mat("dheron_gold", hexc("#f2b648"), rough=0.3, metal=0.75)
    glow = mat("dheron_glow", hexc("#ffc24a"), rough=0.4, emit=2.0)
    deep = mat("dheron_deep", hexc("#c95466"), rough=0.5)
    leg = mat("dheron_leg", hexc("#e7a25a"), rough=0.45, metal=0.3)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.78), root, rot=(-18, 0, 0))
    blob("torso", rose, body, size=(0.17, 0.25, 0.17))
    blob("breast", blush, body, loc=(0, 0.12, -0.03), size=(0.13, 0.12, 0.13))
    for k, (x, a) in enumerate(((-0.05, -10), (0.0, 0), (0.05, 10))):  # breast plumes
        cone("plume%d" % k, blush, body, loc=(x, 0.17, -0.08), r1=0.035, r2=0.004, depth=0.2, rot=(180 - 15, 0, a), scale=(1, 0.4, 1), verts=8)
    tail = pivot("Tail", (0, -0.24, -0.0), body)
    for k, a in enumerate((-15, 0, 15)):
        cone("tail%d" % k, deep, tail, r1=0.045, r2=0.01, depth=0.16, rot=(100, 0, a), scale=(1, 0.35, 1), verts=8)

    neck = pivot("Neck", (0, 0.18, 0.08), body, rot=(-10, 0, 0))
    cyl("neck_low", blush, neck, loc=(0, 0, -0.02), r=0.055, depth=0.2, verts=14, scale=(1, 0.9, 1))
    neck2 = pivot("Neck2", (0, 0, 0.18), neck, rot=(40, 0, 0))
    cyl("neck_mid", blush, neck2, loc=(0, 0, -0.02), r=0.045, depth=0.2, verts=14, scale=(1, 0.9, 1))
    head = pivot("Head", (0, 0, 0.2), neck2, rot=(-25, 0, 0))
    blob("skull", rose, head, loc=(0, 0.02, 0.02), size=(0.07, 0.1, 0.07))
    blob("face", blush, head, loc=(0, 0.06, 0.0), size=(0.05, 0.06, 0.045))
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.045 * sx, 0.07, 0.03), r=0.024, look=(0.5 * sx, 1, 0))
    beak = pivot("Beak", (0, 0.1, 0.01), head)
    cone("bill", gold, beak, r1=0.03, r2=0.002, depth=0.24, rot=(-92, 0, 0), scale=(0.8, 0.65, 1), verts=12)
    crest = pivot("Crest", (0, -0.04, 0.06), head)
    for k, (x, a, d) in enumerate(((-0.02, -10, 0.3), (0.0, 0, 0.36), (0.02, 10, 0.28))):
        cone("crest%d" % k, glow, crest, loc=(x, 0, 0), r1=0.016, r2=0.003, depth=d, rot=(110, 0, a), verts=8)

    wings = []
    for side, sx in SIDES:
        wings.append(wing("Wing_" + side, body, (0.15 * sx, 0.1, 0.07), 0.5, 0.3, rose, glow))
    band = pivot("Bandage", (0, 0, 0), wings[0])
    torus("bandage_wrap", bandage, band, loc=(0, 0, -0.15), major=0.05, minor=0.015, scale=(0.7, 2.3, 1))

    legs = []
    for side, sx in SIDES:
        l = pivot("Leg_" + side, (0.07 * sx, 0.0, 0.65), root)
        blob("thigh_" + side, rose, l, loc=(0, 0, 0.0), size=(0.05, 0.06, 0.08))
        cyl("upper_" + side, leg, l, loc=(0, 0, -0.33), r=0.017, depth=0.33, verts=10)
        blob("knee_" + side, leg, l, loc=(0, 0, -0.33), size=(0.024, 0.024, 0.024), segs=12)
        cyl("lower_" + side, leg, l, loc=(0, 0, -0.64), r=0.015, depth=0.31, verts=10)
        for k, a in enumerate((-30, 0, 30, 180)):
            cone("toe_%s%d" % (side, k), leg, l, loc=(0, 0, -0.64), r1=0.012, r2=0.005, depth=0.1 if a != 180 else 0.05,
                 rot=(-89, 0, a), verts=8)
        legs.append(l)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    wl, wr = wings
    ll, lr = legs

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.015 * math.sin(t), 1 + 0.015 * math.sin(t), 1 + 0.02 * math.sin(t)))
    idle.rot(neck, lambda t: (4 * math.sin(t), 0, 10 * math.sin(t - 1.25) ** 3))
    idle.rot(neck2, lambda t: (-6 * math.sin(t), 0, 0))
    idle.rot(head, lambda t: (4 * math.sin(t * 2), 0, 18 * math.sin(t - 1.25) ** 3))
    idle.rot(crest, lambda t: (6 * math.sin(t * 2), 0, 4 * math.sin(t * 3)))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # slow, stately stalking steps
    walk.loc(body, lambda t: (0, 0, 0.015 * abs(math.sin(t * 2))))
    walk.rot(body, lambda t: (0, 4 * math.sin(t * 2), 0))
    walk.rot(neck, lambda t: (10 * math.sin(t * 2 + 0.6), 0, 0))
    walk.rot(neck2, lambda t: (-12 * math.sin(t * 2 + 0.6), 0, 0))
    walk.rot(head, lambda t: (4 * math.sin(t * 2), 0, 0))
    walk.rot(ll, lambda t: (-22 * math.sin(t * 2), 0, 0))
    walk.loc(ll, lambda t: (0, 0, 0.05 * max(0, math.sin(t * 2))))
    walk.rot(lr, lambda t: (22 * math.sin(t * 2), 0, 0))
    walk.loc(lr, lambda t: (0, 0, 0.05 * max(0, -math.sin(t * 2))))
    walk.rot(crest, lambda t: (8 * math.sin(t * 4), 0, 0))

    sleep = Anim("sleep")  # on one leg, neck folded down, bill tucked in the back feathers
    sleep.loc(body, lambda t: (0, 0, -0.04))
    sleep.scl(body, lambda t: (1.06 + 0.02 * math.sin(t), 1.0, 0.96 + 0.02 * math.sin(t)))
    sleep.rot(body, lambda t: (10, 0, 0))
    sleep.rot(neck, lambda t: (20, 0, 0))
    sleep.rot(neck2, lambda t: (118, 0, 0))
    sleep.rot(head, lambda t: (-150, 0, 0))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    sleep.rot(lr, lambda t: (-30, 0, 0))
    sleep.scl(lr, lambda t: (1, 1, 0.45))
    sleep.loc(lr, lambda t: (0, 0, 0.0))
    sleep.loc(ll, lambda t: (-0.04, 0, 0))

    fly = Anim("fly")  # long slow wingbeats, legs trailing behind
    fly.rot(body, lambda t: (8, 0, 0))
    fly.loc(body, lambda t: (0, 0, 0.1 + 0.03 * math.sin(t * 2)))
    fly.rot(neck, lambda t: (-50, 0, 0))
    fly.rot(neck2, lambda t: (-10, 0, 0))
    fly.rot(head, lambda t: (70, 0, 0))
    fly.rot(wl, lambda t: (75, -90 - 35 * math.sin(t * 2), 0))
    fly.rot(wr, lambda t: (75, 90 + 35 * math.sin(t * 2), 0))
    fly.rot(ll, lambda t: (-80, 0, 0))
    fly.rot(lr, lambda t: (-80, 0, 0))
    fly.loc(ll, lambda t: (0, -0.1, 0.1))
    fly.loc(lr, lambda t: (0, -0.1, 0.1))
    fly.rot(crest, lambda t: (-20 + 6 * math.sin(t * 4), 0, 0))

    animate([idle, walk, sleep, fly])
