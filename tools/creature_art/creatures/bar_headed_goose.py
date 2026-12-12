"""Bar-headed goose: a pale grey goose with a white head crossed by two black bars, orange bill and feet."""
import math
from kit import *


def wing(name, parent, loc, span, chord, m, tipm, n_tips=4):
    """A wing folded back along the flank (rest pose); fly anim rotates it out sideways."""
    w = pivot(name, loc, parent, rot=(-72, 0, 0))
    blob(name.lower() + "_arm", m, w, loc=(0, 0, -span * 0.42), size=(span * 0.07, chord * 0.5, span * 0.5))
    for k in range(n_tips):
        cone("%s_tip%d" % (name.lower(), k), tipm, w, loc=(0, chord * (0.25 - 0.5 * k / max(1, n_tips - 1)), -span * 0.72),
             r1=chord * 0.14, r2=chord * 0.02, depth=span * 0.36, rot=(180 + (k - (n_tips - 1) / 2) * 9, 0, 0),
             scale=(0.4, 1, 1), verts=8)
    return w


def build():
    grey = mat("bhg_grey", hexc("#c9cacd"), rough=0.7)
    wingc = mat("bhg_wing", hexc("#8d9199"), rough=0.7)
    dark = mat("bhg_dark", hexc("#4d5058"), rough=0.7)
    white = mat("bhg_white", hexc("#f7f6f1"), rough=0.75)
    black = mat("bhg_black", hexc("#1d1c22"), rough=0.6)
    orange = mat("bhg_orange", hexc("#ffad2e"), rough=0.45)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.2), root)
    blob("torso", grey, body, size=(0.13, 0.19, 0.12))
    blob("rump", white, body, loc=(0, -0.15, 0.0), size=(0.09, 0.07, 0.08))
    blob("breast", grey, body, loc=(0, 0.1, 0.01), size=(0.11, 0.1, 0.1))
    tail = pivot("Tail", (0, -0.19, 0.03), body)
    cone("tail", dark, tail, r1=0.05, r2=0.03, depth=0.07, rot=(110, 0, 0), scale=(1, 0.4, 1), verts=10)

    neck = pivot("Neck", (0, 0.15, 0.06), body, rot=(-15, 0, 0))
    cyl("neck_low", dark, neck, loc=(0, 0, -0.02), r=0.042, depth=0.12, verts=14)
    cyl("neck_high", dark, neck, loc=(0, 0, 0.09), r=0.036, depth=0.09, verts=14)
    for side, sx in SIDES:  # white stripe down each side of the neck
        blob("stripe_" + side, white, neck, loc=(0.036 * sx, 0, 0.11), size=(0.008, 0.016, 0.075))

    head = pivot("Head", (0, 0.01, 0.2), neck, rot=(15, 0, 0))
    blob("skull", white, head, loc=(0, 0.01, 0.02), size=(0.055, 0.075, 0.055))
    for k, y in enumerate((-0.02, -0.048)):  # the two black head bars
        torus("bar%d" % k, black, head, loc=(0, y + 0.02, 0.035), major=0.045, minor=0.01,
              rot=(0, 90, 0), scale=(1, 0.42, 1.25))
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.04 * sx, 0.05, 0.025), r=0.017, look=(0.5 * sx, 1, 0))
    beak = pivot("Beak", (0, 0.075, 0.01), head)
    cone("bill", orange, beak, r1=0.026, r2=0.013, depth=0.07, rot=(-100, 0, 0), scale=(1, 0.6, 1), verts=12)
    blob("nail", black, beak, loc=(0, 0.068, -0.012), size=(0.012, 0.01, 0.006))

    wings = []
    for side, sx in SIDES:
        wings.append(wing("Wing_" + side, body, (0.11 * sx, 0.08, 0.06), 0.3, 0.16, wingc, dark))
    band = pivot("Bandage", (0, 0, 0), wings[0])
    torus("bandage_wrap", bandage, band, loc=(0, 0, -0.09), major=0.035, minor=0.01, scale=(0.8, 2.3, 1))

    legs = []
    for side, sx in SIDES:
        l = pivot("Leg_" + side, (0.055 * sx, 0.02, 0.1), root)
        cyl("shin_" + side, orange, l, loc=(0, 0, -0.095), r=0.014, depth=0.1, verts=10)
        blob("foot_" + side, orange, l, loc=(0, 0.03, -0.094), size=(0.04, 0.045, 0.008))
        legs.append(l)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    wl, wr = wings
    ll, lr = legs

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.015 * math.sin(t), 1 + 0.015 * math.sin(t), 1 + 0.025 * math.sin(t)))
    idle.rot(neck, lambda t: (6 * math.sin(t), 0, 12 * math.sin(t - 1.25) ** 3))
    idle.rot(head, lambda t: (-6 * math.sin(t) + 5 * math.sin(t * 3), 0, 15 * math.sin(t - 1.25) ** 3))
    idle.rot(tail, lambda t: (0, 0, 12 * math.sin(t * 6) * max(0, math.sin(t))))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # waddle with a nodding neck
    walk.rot(body, lambda t: (0, 9 * math.sin(t * 2), 0))
    walk.loc(body, lambda t: (0, 0, 0.012 * abs(math.sin(t * 2))))
    walk.rot(neck, lambda t: (8 * math.sin(t * 4), -6 * math.sin(t * 2), 0))
    walk.rot(head, lambda t: (-8 * math.sin(t * 4), 0, 0))
    walk.rot(ll, lambda t: (-30 * math.sin(t * 2), 0, 0))
    walk.loc(ll, lambda t: (0, 0, 0.02 * max(0, math.sin(t * 2))))
    walk.rot(lr, lambda t: (30 * math.sin(t * 2), 0, 0))
    walk.loc(lr, lambda t: (0, 0, 0.02 * max(0, -math.sin(t * 2))))
    walk.rot(tail, lambda t: (0, 0, 10 * math.sin(t * 2)))

    sleep = Anim("sleep")  # sitting, neck curled back and bill tucked on the back
    sleep.loc(body, lambda t: (0, 0, -0.085))
    sleep.scl(body, lambda t: (1.05 + 0.02 * math.sin(t), 1.0, 0.95 + 0.025 * math.sin(t)))
    sleep.rot(neck, lambda t: (100, 0, 0))
    sleep.loc(neck, lambda t: (0, -0.04, 0.07))
    sleep.rot(head, lambda t: (80, 0, 20))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for l in legs:
        sleep.scl(l, lambda t: (1, 1, 0.2))
        sleep.loc(l, lambda t: (0, 0, -0.08))

    fly = Anim("fly")  # neck stretched forward, steady wingbeats
    fly.rot(body, lambda t: (-5, 0, 0))
    fly.loc(body, lambda t: (0, 0, 0.12 + 0.015 * math.sin(t * 4)))
    fly.rot(neck, lambda t: (-65, 0, 0))
    fly.rot(head, lambda t: (55, 0, 0))
    fly.rot(wl, lambda t: (72, -90 - 40 * math.sin(t * 4), 0))
    fly.rot(wr, lambda t: (72, 90 + 40 * math.sin(t * 4), 0))
    fly.rot(ll, lambda t: (-80, 0, 0))
    fly.rot(lr, lambda t: (-80, 0, 0))
    fly.loc(ll, lambda t: (0, -0.08, 0.06))
    fly.loc(lr, lambda t: (0, -0.08, 0.06))

    animate([idle, walk, sleep, fly])
