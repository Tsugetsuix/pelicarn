"""Alpine chough: a glossy black crow with a curved yellow beak and bright red legs."""
import math
from kit import *


def wing(name, parent, loc, span, chord, m, tipm, n_tips=4):
    """A wing folded back along the flank (rest pose); fly anim rotates it out sideways."""
    w = pivot(name, loc, parent, rot=(-65, 0, 0))
    blob(name.lower() + "_arm", m, w, loc=(0, 0, -span * 0.42), size=(span * 0.08, chord * 0.5, span * 0.5))
    for k in range(n_tips):
        cone("%s_tip%d" % (name.lower(), k), tipm, w, loc=(0, chord * (0.25 - 0.5 * k / max(1, n_tips - 1)), -span * 0.72),
             r1=chord * 0.14, r2=chord * 0.02, depth=span * 0.36, rot=(180 + (k - (n_tips - 1) / 2) * 9, 0, 0),
             scale=(0.4, 1, 1), verts=8)
    return w


def build():
    black = mat("chough_black", hexc("#1f1d26"), rough=0.3)
    sheen = mat("chough_sheen", hexc("#272b3c"), rough=0.25, metal=0.2)
    yellow = mat("chough_yellow", hexc("#ffd23a"), rough=0.4)
    red = mat("chough_red", hexc("#e8402a"), rough=0.45)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.1), root, rot=(-10, 0, 0))
    blob("torso", black, body, size=(0.07, 0.095, 0.075))
    blob("chest", sheen, body, loc=(0, 0.03, -0.01), size=(0.058, 0.07, 0.06))
    tail = pivot("Tail", (0, -0.08, 0.0), body)
    cone("tail", black, tail, r1=0.035, r2=0.04, depth=0.11, rot=(105, 0, 0), scale=(1, 0.3, 1), verts=10)

    head = pivot("Head", (0, 0.07, 0.06), body, rot=(10, 0, 0))
    blob("skull", black, head, loc=(0, 0, 0.01), size=(0.058, 0.062, 0.055))
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.036 * sx, 0.04, 0.022), r=0.017, look=(0.5 * sx, 1, 0))
    beak = pivot("Beak", (0, 0.05, 0.0), head)
    cone("beak", yellow, beak, r1=0.016, r2=0.004, depth=0.07, rot=(-100, 0, 0), scale=(0.8, 1, 1), verts=10)
    cone("beak_tip", yellow, beak, loc=(0, 0.062, -0.01), r1=0.006, r2=0.001, depth=0.018, rot=(-140, 0, 0), verts=8)

    wings = []
    for side, sx in SIDES:
        wings.append(wing("Wing_" + side, body, (0.06 * sx, 0.02, 0.035), 0.15, 0.09, black, black))
    band = pivot("Bandage", (0, 0, 0), wings[0])
    torus("bandage_wrap", bandage, band, loc=(0, 0, -0.045), major=0.022, minor=0.009, scale=(0.7, 2.2, 1))

    legs = []
    for side, sx in SIDES:
        l = pivot("Leg_" + side, (0.025 * sx, 0.01, 0.055), root)
        cyl("shin_" + side, red, l, loc=(0, 0, -0.052), r=0.007, depth=0.055, verts=8)
        for k, a in enumerate((-30, 0, 30, 180)):
            cone("toe_%s%d" % (side, k), red, l, loc=(0, 0, -0.052), r1=0.005, r2=0.003, depth=0.025, rot=(-88, 0, a), verts=8)
        legs.append(l)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    wl, wr = wings
    ll, lr = legs

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t), 1 + 0.02 * math.sin(t), 1 + 0.03 * math.sin(t)))
    idle.rot(head, lambda t: (8 * math.sin(t * 2), 0, 30 * math.sin(t - 1.25) ** 3))
    idle.rot(tail, lambda t: (6 * math.sin(t * 4), 0, 0))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # bouncy two-footed hops
    walk.loc(root, lambda t: (0, 0, 0.03 * abs(math.sin(t * 3))))
    walk.rot(body, lambda t: (-6 * math.cos(t * 6), 0, 0))
    walk.rot(head, lambda t: (6 * math.cos(t * 6), 0, 0))
    walk.rot(ll, lambda t: (-25 * math.cos(t * 6), 0, 0))
    walk.rot(lr, lambda t: (-25 * math.cos(t * 6), 0, 0))
    walk.rot(tail, lambda t: (10 * math.cos(t * 6), 0, 0))
    walk.rot(wl, lambda t: (0, -10 * abs(math.sin(t * 3)), 0))
    walk.rot(wr, lambda t: (0, 10 * abs(math.sin(t * 3)), 0))

    sleep = Anim("sleep")
    sleep.loc(body, lambda t: (0, 0, -0.03))
    sleep.scl(body, lambda t: (1.08 + 0.02 * math.sin(t), 1.0, 0.95 + 0.025 * math.sin(t)))
    sleep.rot(head, lambda t: (20, 0, 150))
    sleep.loc(head, lambda t: (0, -0.06, -0.02))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for l in legs:
        sleep.scl(l, lambda t: (1, 1, 0.45))
        sleep.loc(l, lambda t: (0, 0, -0.028))

    fly = Anim("fly")
    fly.rot(body, lambda t: (-5, 0, 0))
    fly.loc(body, lambda t: (0, 0, 0.05 + 0.01 * math.sin(t * 4)))
    fly.rot(head, lambda t: (-5, 0, 0))
    fly.rot(wl, lambda t: (65, -90 - 45 * math.sin(t * 4), 0))
    fly.rot(wr, lambda t: (65, 90 + 45 * math.sin(t * 4), 0))
    fly.rot(ll, lambda t: (-70, 0, 0))
    fly.rot(lr, lambda t: (-70, 0, 0))
    fly.loc(ll, lambda t: (0, -0.04, 0.03))
    fly.loc(lr, lambda t: (0, -0.04, 0.03))

    animate([idle, walk, sleep, fly])
