"""Atlantic puffin: round black-and-white seabird with a big striped beak."""
import math
from kit import *


def build():
    black = mat("puffin_black", hexc("#26242b"), rough=0.55)
    white = mat("puffin_white", hexc("#f6f3ec"), rough=0.7)
    grey = mat("puffin_cheek", hexc("#d9d8dc"), rough=0.7)
    orange = mat("puffin_orange", hexc("#ff7a1f"), rough=0.45)
    red = mat("puffin_red", hexc("#e8402a"), rough=0.45)
    slate = mat("puffin_slate", hexc("#5b6a86"), rough=0.5)
    yellow = mat("puffin_yellow", hexc("#ffd23a"), rough=0.5)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.11), root)
    blob("torso", black, body, size=(0.1, 0.105, 0.125))
    blob("belly", white, body, loc=(0, 0.036, -0.012), size=(0.082, 0.085, 0.105))
    cone("tail", black, body, loc=(0, -0.085, -0.03), r1=0.04, depth=0.06, rot=(115, 0, 0), scale=(1.3, 0.6, 1))

    head = pivot("Head", (0, 0.015, 0.115), body)
    blob("crown", black, head, loc=(0, -0.012, 0.03), size=(0.078, 0.075, 0.07))
    blob("face", grey, head, loc=(0, 0.03, 0.008), size=(0.074, 0.055, 0.062))
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.043 * sx, 0.07, 0.03), r=0.019, look=(0.4 * sx, 1, 0))

    beak = pivot("Beak", (0, 0.078, 0.02), head)
    cyl("beak_base", slate, beak, loc=(0, -0.004, 0), r=0.045, depth=0.014, rot=(-90, 0, 0), scale=(0.55, 1.2, 1))
    cone("beak_mid", yellow, beak, loc=(0, 0.008, 0), r1=0.043, r2=0.036, depth=0.008, rot=(-90, 0, 0), scale=(0.55, 1.2, 1))
    cone("beak_tip", orange, beak, loc=(0, 0.014, 0), r1=0.038, r2=0.004, depth=0.06, rot=(-90, 0, 0), scale=(0.5, 1.15, 1))
    cone("beak_stripe", red, beak, loc=(0, 0.038, 0.0), r1=0.026, r2=0.003, depth=0.038, rot=(-90, 0, 0), scale=(0.53, 1.15, 1))
    blob("gape", orange, beak, loc=(0, -0.006, -0.004), size=(0.034, 0.012, 0.012))

    wings = []
    for side, sx in SIDES:
        w = pivot("Wing_" + side, (0.085 * sx, -0.01, 0.06), body)
        blob("wing_" + side, black, w, loc=(0.004 * sx, -0.01, -0.055), size=(0.02, 0.05, 0.072), rot=(18, 0, 0))
        wings.append(w)
    # The bandage around the hurt (left) wing; the game hides it once healed.
    band = pivot("Bandage", (0, 0, 0), wings[0])
    torus("bandage_wrap", bandage, band, loc=(0.004, -0.01, -0.05), major=0.026, minor=0.008, rot=(0, 90, 0), scale=(1, 1.9, 1.0))

    feet = []
    for side, sx in SIDES:
        f = pivot("Foot_" + side, (0.04 * sx, 0.01, 0.02), root)
        cyl("leg_" + side, orange, f, loc=(0, 0, -0.012), r=0.012, depth=0.03)
        blob("foot_" + side, orange, f, loc=(0.004 * sx, 0.03, -0.012), size=(0.032, 0.048, 0.01))
        feet.append(f)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    wl, wr = wings
    fl, fr = feet

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t), 1 + 0.02 * math.sin(t), 1 + 0.03 * math.sin(t)))
    idle.rot(head, lambda t: (4 * math.sin(t * 2), 0, 25 * math.sin(t) ** 3))
    idle.rot(wl, lambda t: (0, -6 * max(0, math.sin(t * 2)), 0))
    idle.rot(wr, lambda t: (0, 6 * max(0, math.sin(t * 2)), 0))
    for e in eyes:  # one blink per loop
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")
    walk.rot(body, lambda t: (4, 12 * math.sin(t * 2), 0))
    walk.loc(body, lambda t: (0, 0, 0.012 * abs(math.sin(t * 2))))
    walk.rot(head, lambda t: (-4 + 5 * math.sin(t * 4), -8 * math.sin(t * 2), 0))
    walk.rot(fl, lambda t: (-30 * math.sin(t * 2), 0, 0))
    walk.loc(fl, lambda t: (0, 0, 0.015 * max(0, math.sin(t * 2))))
    walk.rot(fr, lambda t: (30 * math.sin(t * 2), 0, 0))
    walk.loc(fr, lambda t: (0, 0, 0.015 * max(0, -math.sin(t * 2))))
    walk.rot(wl, lambda t: (0, -15 - 10 * math.sin(t * 2), 0))
    walk.rot(wr, lambda t: (0, 15 - 10 * math.sin(t * 2), 0))

    sleep = Anim("sleep")
    sleep.loc(body, lambda t: (0, 0, -0.03))
    sleep.scl(body, lambda t: (1.05 + 0.02 * math.sin(t), 1.05, 0.95 + 0.025 * math.sin(t)))
    sleep.rot(head, lambda t: (25, 0, 150))  # beak tucked over the back
    sleep.loc(head, lambda t: (0, -0.025, -0.03))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.12))
    sleep.loc(fl, lambda t: (0, 0, 0.012))
    sleep.loc(fr, lambda t: (0, 0, 0.012))

    fly = Anim("fly")
    fly.rot(body, lambda t: (-55, 0, 0))
    fly.loc(body, lambda t: (0, 0, 0.04 + 0.01 * math.sin(t * 6)))
    fly.rot(head, lambda t: (50, 0, 0))
    fly.rot(wl, lambda t: (0, -80 - 55 * math.sin(t * 6), 0))
    fly.rot(wr, lambda t: (0, 80 + 55 * math.sin(t * 6), 0))
    fly.rot(fl, lambda t: (-70, 0, 0))
    fly.rot(fr, lambda t: (-70, 0, 0))

    animate([idle, walk, sleep, fly])
