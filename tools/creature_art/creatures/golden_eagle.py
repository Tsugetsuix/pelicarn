"""Golden eagle: a big dark-brown eagle with a golden nape, yellow hooked beak and feathered legs."""
import math
from kit import *


def wing(name, parent, loc, sx, span, chord, m, tipm, n_tips=4):
    """A wing folded back along the flank (rest pose); fly anim rotates it out sideways."""
    w = pivot(name, loc, parent, rot=(-62, 0, 0))
    blob(name.lower() + "_arm", m, w, loc=(0, 0, -span * 0.42), size=(0.03, chord * 0.5, span * 0.5))
    for k in range(n_tips):
        cone("%s_tip%d" % (name.lower(), k), tipm, w, loc=(0, chord * (0.25 - 0.5 * k / max(1, n_tips - 1)), -span * 0.72),
             r1=chord * 0.13, r2=chord * 0.02, depth=span * 0.36, rot=(180 + (k - (n_tips - 1) / 2) * 9, 0, 0),
             scale=(0.4, 1, 1), verts=8)
    return w


def build():
    brown = mat("eagle_brown", hexc("#5a3b24"), rough=0.7)
    dark = mat("eagle_dark", hexc("#3a2618"), rough=0.7)
    gold = mat("eagle_gold", hexc("#c99238"), rough=0.6)
    tawny = mat("eagle_tawny", hexc("#8a5a32"), rough=0.7)
    yellow = mat("eagle_yellow", hexc("#ffc83a"), rough=0.45)
    horn = mat("eagle_horn", hexc("#3b3a40"), rough=0.35)
    pale = mat("eagle_pale", hexc("#d8c6a6"), rough=0.7)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.28), root, rot=(-12, 0, 0))
    blob("torso", brown, body, size=(0.15, 0.15, 0.19))
    blob("chest", tawny, body, loc=(0, 0.05, 0.01), size=(0.12, 0.11, 0.15))
    tail = pivot("Tail", (0, -0.12, -0.12), body)
    for k, a in enumerate((-14, 0, 14)):
        cone("tail%d" % k, dark, tail, r1=0.06, r2=0.04, depth=0.2, rot=(125, 0, a), scale=(1, 0.3, 1), verts=10)
    cone("tail_band", pale, tail, loc=(0, -0.01, 0.005), r1=0.062, r2=0.055, depth=0.06, rot=(125, 0, 0), scale=(1.6, 0.32, 1), verts=10)

    head = pivot("Head", (0, 0.06, 0.2), body, rot=(12, 0, 0))
    blob("skull", brown, head, loc=(0, 0, 0.02), size=(0.11, 0.115, 0.1))
    blob("nape", gold, head, loc=(0, -0.045, 0.02), size=(0.1, 0.085, 0.085))
    blob("crown", gold, head, loc=(0, -0.01, 0.06), size=(0.07, 0.07, 0.04))
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.062 * sx, 0.075, 0.035), r=0.028, look=(0.45 * sx, 1, 0))
        blob("brow_" + side, dark, head, loc=(0.058 * sx, 0.083, 0.067), size=(0.035, 0.018, 0.012), rot=(0, 15 * sx, 0))
    beak = pivot("Beak", (0, 0.1, 0.01), head)
    blob("cere", yellow, beak, loc=(0, -0.005, 0.01), size=(0.04, 0.035, 0.03))
    cone("beak_top", horn, beak, loc=(0, 0.01, 0.01), r1=0.032, r2=0.012, depth=0.06, rot=(-95, 0, 0), scale=(0.8, 1, 1), verts=12)
    cone("beak_hook", horn, beak, loc=(0, 0.065, 0.012), r1=0.013, r2=0.002, depth=0.035, rot=(-160, 0, 0), verts=10)
    blob("gape", yellow, beak, loc=(0, 0.01, -0.012), size=(0.03, 0.03, 0.012))

    wings = []
    for side, sx in SIDES:
        wings.append(wing("Wing_" + side, body, (0.13 * sx, 0.02, 0.1), sx, 0.42, 0.22, brown, dark))
    band = pivot("Bandage", (0, 0, 0), wings[0])
    torus("bandage_wrap", bandage, band, loc=(0, 0, -0.12), major=0.05, minor=0.018, rot=(0, 0, 0), scale=(0.8, 2.2, 1))

    legs = []
    for side, sx in SIDES:
        l = pivot("Leg_" + side, (0.065 * sx, 0.02, 0.13), root)
        blob("trouser_" + side, brown, l, loc=(0, 0, -0.03), size=(0.05, 0.055, 0.07))
        cyl("shank_" + side, yellow, l, loc=(0, 0.01, -0.12), r=0.016, depth=0.07, verts=10)
        for k, a in enumerate((-30, 0, 30)):
            cone("toe_%s%d" % (side, k), yellow, l, loc=(0, 0.01, -0.118), r1=0.012, r2=0.008, depth=0.05, rot=(-88, 0, a), verts=8)
            cone("claw_%s%d" % (side, k), horn, l, loc=(math.sin(math.radians(-a)) * 0.05, 0.01 + math.cos(math.radians(a)) * 0.05, -0.118),
                 r1=0.008, depth=0.022, rot=(-120, 0, a), verts=8)
        legs.append(l)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    wl, wr = wings
    ll, lr = legs

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.015 * math.sin(t), 1 + 0.015 * math.sin(t), 1 + 0.02 * math.sin(t)))
    idle.rot(head, lambda t: (5 * math.sin(t * 2), 0, 35 * math.sin(t - 1.25) ** 3))
    idle.rot(tail, lambda t: (0, 0, 4 * math.sin(t * 2)))
    idle.rot(wl, lambda t: (0, -5 * max(0, math.sin(t * 2)), 0))
    idle.rot(wr, lambda t: (0, 5 * max(0, math.sin(t * 2)), 0))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # a heavy, rolling stride with wings half open for balance
    walk.rot(body, lambda t: (4, 8 * math.sin(t * 2), 0))
    walk.loc(body, lambda t: (0, 0, 0.02 * abs(math.sin(t * 2))))
    walk.rot(head, lambda t: (-4 + 5 * math.sin(t * 4), -8 * math.sin(t * 2), 0))
    walk.rot(ll, lambda t: (-28 * math.sin(t * 2), 0, 0))
    walk.loc(ll, lambda t: (0, 0, 0.03 * max(0, math.sin(t * 2))))
    walk.rot(lr, lambda t: (28 * math.sin(t * 2), 0, 0))
    walk.loc(lr, lambda t: (0, 0, 0.03 * max(0, -math.sin(t * 2))))
    walk.rot(wl, lambda t: (10, -25 - 8 * math.sin(t * 2), 0))
    walk.rot(wr, lambda t: (10, 25 - 8 * math.sin(t * 2), 0))

    sleep = Anim("sleep")  # hunched, head sunk between the shoulders
    sleep.loc(body, lambda t: (0, 0, -0.07))
    sleep.rot(body, lambda t: (8, 0, 0))
    sleep.scl(body, lambda t: (1.06 + 0.02 * math.sin(t), 1.04, 0.96 + 0.02 * math.sin(t)))
    sleep.loc(head, lambda t: (0, -0.03, -0.07))
    sleep.rot(head, lambda t: (20, 0, 30))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for l in legs:
        sleep.loc(l, lambda t: (0, 0, -0.03))
        sleep.scl(l, lambda t: (1, 1, 0.6))

    fly = Anim("fly")  # slow, deep wingbeats
    fly.rot(body, lambda t: (-60, 0, 0))
    fly.loc(body, lambda t: (0, 0, 0.12 + 0.02 * math.sin(t * 2)))
    fly.rot(head, lambda t: (50, 0, 0))
    fly.rot(wl, lambda t: (62, -90 - 35 * math.sin(t * 2), 0))
    fly.rot(wr, lambda t: (62, 90 + 35 * math.sin(t * 2), 0))
    fly.rot(tail, lambda t: (45, 0, 0))
    fly.rot(ll, lambda t: (-70, 0, 0))
    fly.rot(lr, lambda t: (-70, 0, 0))
    fly.loc(ll, lambda t: (0, -0.06, 0.12))
    fly.loc(lr, lambda t: (0, -0.06, 0.12))

    animate([idle, walk, sleep, fly])
