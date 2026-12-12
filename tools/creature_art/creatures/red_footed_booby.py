"""Red-footed booby (brown form): brown seabird with bright red feet and a pale blue beak with a pink base."""
import math
from kit import *


def build():
    brown = mat("booby_brown", hexc("#6e4e34"), rough=0.7)
    pale = mat("booby_pale", hexc("#d8bc94"), rough=0.75)
    dark = mat("booby_dark", hexc("#4a3a2c"), rough=0.6)
    white = mat("booby_white", hexc("#f4f0e6"), rough=0.7)
    blue = mat("booby_blue", hexc("#8fc4ea"), rough=0.45)
    pink = mat("booby_pink", hexc("#f29ab0"), rough=0.5)
    red = mat("booby_red", hexc("#ff2d2d"), rough=0.45)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    feet = []
    for side, sx in SIDES:
        f = pivot("Foot_" + side, (0.045 * sx, 0.01, 0.045), root)
        cyl("leg_" + side, red, f, loc=(0, 0, -0.04), r=0.013, depth=0.045)
        blob("foot_" + side, red, f, loc=(0.005 * sx, 0.035, -0.038), size=(0.04, 0.048, 0.008))
        feet.append(f)

    body = pivot("Body", (0, 0, 0.15), root)
    blob("torso", brown, body, loc=(0, -0.01, 0), size=(0.1, 0.14, 0.12), rot=(-25, 0, 0))
    blob("belly", pale, body, loc=(0, 0.035, -0.02), size=(0.08, 0.08, 0.095))
    tail = pivot("Tail", (0, -0.13, -0.06), body)
    cone("tail", white, tail, r1=0.035, depth=0.09, rot=(125, 0, 0), scale=(1.3, 0.5, 1))

    wings = []
    for side, sx in SIDES:
        w = pivot("Wing_" + side, (0.085 * sx, 0.06, 0.05), body)
        blob("wing_" + side, dark, w, loc=(0, -0.1, -0.02), size=(0.022, 0.13, 0.06), rot=(-25, 0, 0))
        wings.append(w)

    neck = pivot("Neck", (0, 0.09, 0.08), body)
    blob("neck", brown, neck, loc=(0, 0.0, 0.03), size=(0.05, 0.05, 0.06))
    head = pivot("Head", (0, 0.01, 0.09), neck)
    blob("head", brown, head, loc=(0, 0.0, 0), size=(0.058, 0.064, 0.056))
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.04 * sx, 0.035, 0.012), r=0.017, look=(0.5 * sx, 1, 0))
    beak = pivot("Beak", (0, 0.05, -0.008), head)
    cone("beak_base", pink, beak, loc=(0, -0.005, 0), r1=0.026, r2=0.022, depth=0.02, rot=(-90, 0, 0), scale=(0.85, 1, 1))
    cone("beak", blue, beak, loc=(0, 0.014, 0), r1=0.022, r2=0.003, depth=0.09, rot=(-90, 0, 0), scale=(0.85, 1, 1))

    band = pivot("Bandage", (0, 0, 0), feet[1])
    torus("bandage_wrap", bandage, band, loc=(0, 0, -0.02), major=0.017, minor=0.007)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    wl, wr = wings
    fl, fr = feet

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t), 1, 1 + 0.03 * math.sin(t)))
    idle.rot(head, lambda t: (6 * math.sin(t * 2), 0, 28 * math.sin(t) ** 3))
    idle.rot(fl, lambda t: (0, 0, 0))
    idle.loc(fr, lambda t: (0, 0, 0.012 * max(0, math.sin(t * 2 + 1)) ** 4))  # a little foot shuffle
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")
    walk.rot(body, lambda t: (0, 12 * math.sin(t * 2), 0))
    walk.loc(body, lambda t: (0, 0, 0.012 * abs(math.sin(t * 2))))
    walk.rot(head, lambda t: (-4 + 5 * math.sin(t * 4), -8 * math.sin(t * 2), 0))
    walk.rot(fl, lambda t: (-30 * math.sin(t * 2), 0, 0))
    walk.loc(fl, lambda t: (0, 0, 0.018 * max(0, math.sin(t * 2))))
    walk.rot(fr, lambda t: (30 * math.sin(t * 2), 0, 0))
    walk.loc(fr, lambda t: (0, 0, 0.018 * max(0, -math.sin(t * 2))))

    sleep = Anim("sleep")
    sleep.loc(body, lambda t: (0, 0, -0.045))
    sleep.rot(body, lambda t: (15, 0, 0))
    sleep.scl(body, lambda t: (1.05 + 0.02 * math.sin(t), 1, 0.95 + 0.02 * math.sin(t)))
    sleep.rot(neck, lambda t: (30, 0, 0))
    sleep.loc(neck, lambda t: (0, -0.04, -0.03))
    sleep.rot(head, lambda t: (-20, 0, 150))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))

    fly = Anim("fly")
    fly.rot(body, lambda t: (20, 0, 0))
    fly.loc(body, lambda t: (0, 0, 0.08 + 0.015 * math.sin(t * 4)))
    fly.rot(neck, lambda t: (-20, 0, 0))
    fly.rot(wl, lambda t: (-30 * math.sin(t * 4), 0, 85))
    fly.rot(wr, lambda t: (-30 * math.sin(t * 4), 0, -85))
    fly.rot(fl, lambda t: (-80, 0, 0))
    fly.rot(fr, lambda t: (-80, 0, 0))
    fly.loc(fl, lambda t: (0, -0.08, 0.08))
    fly.loc(fr, lambda t: (0, -0.08, 0.08))

    animate([idle, walk, sleep, fly])
