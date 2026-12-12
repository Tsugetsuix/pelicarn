"""Common eider (drake): big calm sea duck, white back, black belly and cap,
mint-green nape and a long sloping olive bill."""
import math
from kit import *


def build():
    white = mat("eider_white", hexc("#f7f3ea"), rough=0.7)
    breast = mat("eider_breast", hexc("#f3dcc4"), rough=0.7)
    black = mat("eider_black", hexc("#2a2830"), rough=0.55)
    green = mat("eider_green", hexc("#b4dc8c"), rough=0.6)
    bill = mat("eider_bill", hexc("#c9c873"), rough=0.45)
    leg = mat("eider_leg", hexc("#8e9a64"), rough=0.6)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.15), root)
    blob("torso", black, body, loc=(0, -0.01, -0.01), size=(0.125, 0.185, 0.11))
    blob("back", white, body, loc=(0, 0.01, 0.025), size=(0.118, 0.16, 0.088))
    blob("breast", breast, body, loc=(0, 0.1, 0.02), size=(0.095, 0.085, 0.09))
    tail = pivot("Tail", (0, -0.17, 0.0), body)
    cone("tail", black, tail, r1=0.045, depth=0.07, rot=(110, 0, 0), scale=(1.3, 0.55, 1), verts=10)

    head = pivot("Head", (0, 0.15, 0.11), body)
    blob("neck", white, head, loc=(0, -0.02, -0.05), size=(0.065, 0.065, 0.075))
    blob("head", white, head, loc=(0, 0.0, 0.005), size=(0.088, 0.095, 0.083))
    blob("cap", black, head, loc=(0, 0.02, 0.04), size=(0.084, 0.088, 0.05))
    for side, sx in SIDES:
        blob("nape_" + side, green, head, loc=(0.045 * sx, -0.045, -0.005), size=(0.05, 0.05, 0.042))
        eye("Eye_" + side, head, (0.068 * sx, 0.04, 0.016), r=0.02, look=(0.6 * sx, 1, 0))
    beak = pivot("Beak", (0, 0.085, 0.0), head)
    cone("bill", bill, beak, loc=(0, -0.01, 0), r1=0.042, r2=0.014, depth=0.095, rot=(-102, 0, 0), scale=(0.9, 0.7, 1), verts=12)
    blob("bill_nail", bill, beak, loc=(0, 0.08, -0.016), size=(0.016, 0.012, 0.009))

    wings = []
    for side, sx in SIDES:
        w = pivot("Wing_" + side, (0.098 * sx, 0.04, 0.045), body)
        blob("wing_" + side, white, w, loc=(0.006 * sx, -0.07, -0.01), size=(0.026, 0.11, 0.05), rot=(8, 0, 0))
        blob("wingtip_" + side, black, w, loc=(-0.002 * sx, -0.15, 0.005), size=(0.022, 0.06, 0.028), rot=(14, 0, 0))
        wings.append(w)
    band = pivot("Bandage", (0, 0, 0), wings[0])
    torus("bandage_wrap", bandage, band, loc=(0.006, -0.06, -0.008), major=0.03, minor=0.009, rot=(98, 0, 0), scale=(1.0, 1.85, 1.3))

    feet = []
    for side, sx in SIDES:
        f = pivot("Foot_" + side, (0.05 * sx, 0.0, 0.05), root)
        cyl("leg_" + side, leg, f, loc=(0, 0, -0.045), r=0.013, depth=0.05)
        blob("foot_" + side, leg, f, loc=(0, 0.03, -0.042), size=(0.035, 0.045, 0.008))
        feet.append(f)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    wl, wr = wings
    fl, fr = feet

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t), 1, 1 + 0.025 * math.sin(t)))
    idle.rot(head, lambda t: (5 * math.sin(t * 2), 0, 28 * math.sin(t) ** 3))
    idle.rot(tail, lambda t: (0, 0, 12 * math.sin(t * 4) * max(0, math.sin(t))))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # side-to-side waddle
    walk.rot(body, lambda t: (3, 12 * math.sin(t * 2), 6 * math.sin(t * 2)))
    walk.loc(body, lambda t: (0, 0, 0.01 * abs(math.sin(t * 2))))
    walk.rot(head, lambda t: (6 * math.sin(t * 4), -8 * math.sin(t * 2), 0))
    walk.rot(fl, lambda t: (-30 * math.sin(t * 2), 0, 0))
    walk.loc(fl, lambda t: (0, 0, 0.015 * max(0, math.sin(t * 2))))
    walk.rot(fr, lambda t: (30 * math.sin(t * 2), 0, 0))
    walk.loc(fr, lambda t: (0, 0, 0.015 * max(0, -math.sin(t * 2))))
    walk.rot(tail, lambda t: (0, 0, 15 * math.sin(t * 2)))

    sleep = Anim("sleep")  # sitting low, bill tucked into the back feathers
    sleep.loc(body, lambda t: (0, 0, -0.04))
    sleep.scl(body, lambda t: (1.04 + 0.02 * math.sin(t), 1.0, 0.95 + 0.025 * math.sin(t)))
    sleep.rot(head, lambda t: (10, 0, 155))
    sleep.loc(head, lambda t: (0, -0.12, -0.03))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.12))
    sleep.loc(fl, lambda t: (0, 0, 0.03))
    sleep.loc(fr, lambda t: (0, 0, 0.03))

    fly = Anim("fly")
    fly.rot(body, lambda t: (-8, 0, 0))
    fly.loc(body, lambda t: (0, 0, 0.06 + 0.012 * math.sin(t * 6)))
    fly.rot(head, lambda t: (6, 0, 0))
    fly.loc(head, lambda t: (0, 0.03, -0.03))
    # folded wings swing out sideways (z) and flap up and down (x)
    fly.rot(wl, lambda t: (-45 * math.sin(t * 6), 0, 85))
    fly.rot(wr, lambda t: (-45 * math.sin(t * 6), 0, -85))
    for f in feet:  # tucked back under the tail
        fly.rot(f, lambda t: (-75, 0, 0))
        fly.loc(f, lambda t: (0, -0.08, 0.1))

    animate([idle, walk, sleep, fly])
