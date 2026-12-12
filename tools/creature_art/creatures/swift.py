"""Common swift: sooty-brown bird with long sickle wings that reach far past
its forked tail, a pale throat and tiny legs. On the ground it lies flat and shuffles."""
import math
from kit import *


def build():
    soot = mat("swift_soot", hexc("#4a4048"), rough=0.6)
    dark = mat("swift_dark", hexc("#332c34"), rough=0.55)
    throat = mat("swift_throat", hexc("#e6ddd2"), rough=0.7)
    bill = mat("swift_bill", hexc("#1e1a1e"), rough=0.4)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.042), root)
    blob("torso", soot, body, size=(0.048, 0.085, 0.042))
    tail = pivot("Tail", (0, -0.075, 0.005), body)
    for side, sx in SIDES:  # forked tail
        cone("tail_" + side, dark, tail, r1=0.014, depth=0.06, rot=(92, 0, -14 * sx), scale=(1.4, 0.4, 1), verts=8)

    head = pivot("Head", (0, 0.07, 0.012), body)
    blob("head", soot, head, size=(0.045, 0.045, 0.04))
    blob("throat", throat, head, loc=(0, 0.026, -0.016), size=(0.022, 0.02, 0.016))
    blob("brow", dark, head, loc=(0, 0.012, 0.024), size=(0.04, 0.034, 0.02))
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.03 * sx, 0.028, 0.008), r=0.0135, look=(0.6 * sx, 1, 0))
    beak = pivot("Beak", (0, 0.042, 0.0), head)
    cone("bill", bill, beak, r1=0.008, r2=0.0, depth=0.014, rot=(-100, 0, 0), verts=8)

    # Long sickle wings: two segments per side, the outer one curving back.
    wings = []
    for side, sx in SIDES:
        w = pivot("Wing_" + side, (0.04 * sx, 0.025, 0.02), body)
        blob("wing_" + side, dark, w, loc=(0.004 * sx, -0.045, 0), size=(0.012, 0.055, 0.022), rot=(4, 0, -6 * sx))
        hand = pivot("Hand_" + side, (0.009 * sx, -0.09, 0.0), w)
        cone("hand_" + side, dark, hand, r1=0.018, depth=0.12, rot=(92, 0, 5 * sx), scale=(0.5, 1, 1), verts=10)
        wings.append(w)
    band = pivot("Bandage", (0, 0, 0), wings[0])
    torus("bandage_wrap", bandage, band, loc=(0.004, -0.045, 0), major=0.0135, minor=0.004, rot=(90, 0, 0), scale=(1, 1.75, 1.3))

    feet = []
    for side, sx in SIDES:
        f = pivot("Foot_" + side, (0.02 * sx, 0.02, 0.012), root)
        blob("foot_" + side, soot, f, loc=(0, 0.005, -0.006), size=(0.01, 0.012, 0.007), segs=12)
        feet.append(f)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    wl, wr = wings
    hl = bpy.data.objects["Hand_L"]
    hr = bpy.data.objects["Hand_R"]
    fl, fr = feet

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.025 * math.sin(t), 1, 1 + 0.03 * math.sin(t)))
    idle.rot(head, lambda t: (8 * math.sin(t * 2), 0, 30 * math.sin(t) ** 3))
    idle.rot(wl, lambda t: (0, -8 * max(0, math.sin(t * 2)), 0))
    idle.rot(wr, lambda t: (0, 8 * max(0, math.sin(t * 2)), 0))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # belly shuffle, pushing with the wings
    walk.loc(body, lambda t: (0, 0.006 * math.sin(t * 4), 0.004 * abs(math.sin(t * 4))))
    walk.rot(body, lambda t: (0, 6 * math.sin(t * 2), 4 * math.sin(t * 2)))
    walk.rot(wl, lambda t: (-10 * math.sin(t * 2), 0, 12 * max(0, math.sin(t * 2))))
    walk.rot(wr, lambda t: (10 * math.sin(t * 2), 0, -12 * max(0, -math.sin(t * 2))))
    walk.rot(head, lambda t: (4 * math.sin(t * 4), 0, 0))

    sleep = Anim("sleep")
    sleep.loc(body, lambda t: (0, 0, -0.006))
    sleep.scl(body, lambda t: (1.06 + 0.025 * math.sin(t), 1, 0.96 + 0.025 * math.sin(t)))
    sleep.rot(head, lambda t: (12, 0, 0))
    sleep.loc(head, lambda t: (0, -0.016, -0.012))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))

    fly = Anim("fly")  # fast flicking wingbeats with glides between
    fly.loc(body, lambda t: (0, 0, 0.06 + 0.006 * math.sin(t * 2)))
    fly.rot(wl, lambda t: (-30 * math.sin(t * 8) * max(0, math.sin(t * 2)), 0, 70))
    fly.rot(wr, lambda t: (-30 * math.sin(t * 8) * max(0, math.sin(t * 2)), 0, -70))
    fly.rot(hl, lambda t: (0, 0, -35))
    fly.rot(hr, lambda t: (0, 0, 35))
    fly.rot(tail, lambda t: (0, 0, 0))
    for f in feet:
        fly.scl(f, lambda t: (0.3, 0.3, 0.3))
        fly.loc(f, lambda t: (0, 0, 0.06))

    animate([idle, walk, sleep, fly])
