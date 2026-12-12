"""Mallard drake: grey duck with a glossy green head, white collar, chestnut chest and a blue wing patch."""
import math
from kit import *


def build():
    green = mat("mallard_green", hexc("#1f8a4c"), rough=0.25)
    white = mat("mallard_white", hexc("#f6f3ec"), rough=0.7)
    chest = mat("mallard_chest", hexc("#8a4a2c"), rough=0.6)
    grey = mat("mallard_grey", hexc("#b3afa8"), rough=0.7)
    brown = mat("mallard_brown", hexc("#7a6552"), rough=0.7)
    blue = mat("mallard_blue", hexc("#3a5fd6"), rough=0.3)
    black = mat("mallard_black", hexc("#26242b"), rough=0.5)
    bill = mat("mallard_bill", hexc("#f2c84a"), rough=0.45)
    orange = mat("mallard_orange", hexc("#ff8a2a"), rough=0.5)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.1), root)
    blob("torso", grey, body, loc=(0, -0.01, 0), size=(0.1, 0.15, 0.085))
    blob("chest", chest, body, loc=(0, 0.075, 0.015), size=(0.082, 0.07, 0.075))
    blob("back", brown, body, loc=(0, -0.03, 0.04), size=(0.07, 0.11, 0.05))
    blob("rump", black, body, loc=(0, -0.13, 0.02), size=(0.06, 0.05, 0.05))
    tail = pivot("Tail", (0, -0.16, 0.03), body)
    cone("tail", white, tail, r1=0.035, depth=0.05, rot=(100, 0, 0), scale=(1.4, 0.5, 1))
    torus("tail_curl", black, tail, loc=(0, 0.005, 0.045), major=0.014, minor=0.005, rot=(0, 90, 0))

    neck = pivot("Neck", (0, 0.1, 0.05), body)
    cyl("neck", green, neck, loc=(0, 0, -0.01), r=0.035, depth=0.06)
    torus("collar", white, neck, loc=(0, 0, 0.0), major=0.036, minor=0.008)
    head = pivot("Head", (0, 0.0, 0.08), neck)
    blob("head", green, head, loc=(0, 0.0, 0.0), size=(0.058, 0.07, 0.058))
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.042 * sx, 0.03, 0.015), r=0.015, look=(0.5 * sx, 1, 0))
    beak = pivot("Beak", (0, 0.055, -0.008), head)
    blob("bill", bill, beak, loc=(0, 0.03, 0), size=(0.026, 0.04, 0.011))
    blob("nail", black, beak, loc=(0, 0.066, 0.003), size=(0.008, 0.006, 0.005))

    wings = []
    for side, sx in SIDES:
        w = pivot("Wing_" + side, (0.08 * sx, 0.05, 0.02), body)
        blob("wing_" + side, brown, w, loc=(0.0, -0.085, 0.0), size=(0.022, 0.1, 0.034), rot=(-4, 0, 0))
        blob("speculum_" + side, blue, w, loc=(0.013 * sx, -0.115, 0.0), size=(0.012, 0.035, 0.02))
        blob("spec_edge_" + side, white, w, loc=(0.011 * sx, -0.152, 0.0), size=(0.012, 0.006, 0.02))
        wings.append(w)

    feet = []
    for side, sx in SIDES:
        f = pivot("Foot_" + side, (0.045 * sx, 0.01, 0.03), root)
        cyl("leg_" + side, orange, f, loc=(0, 0, -0.025), r=0.011, depth=0.04)
        blob("foot_" + side, orange, f, loc=(0, 0.028, -0.024), size=(0.032, 0.04, 0.007))
        feet.append(f)
    band = pivot("Bandage", (0, 0, 0), feet[0])
    torus("bandage_wrap", bandage, band, loc=(0, 0, -0.005), major=0.015, minor=0.006)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    wl, wr = wings
    fl, fr = feet

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t), 1, 1 + 0.03 * math.sin(t)))
    idle.rot(head, lambda t: (5 * math.sin(t * 2), 0, 30 * math.sin(t) ** 3))
    idle.rot(tail, lambda t: (0, 0, 15 * math.sin(t * 6) * (abs(t - 1.5) < 0.6)))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # waddle
    walk.rot(body, lambda t: (0, 14 * math.sin(t * 2), 6 * math.sin(t * 2)))
    walk.loc(body, lambda t: (0, 0, 0.01 * abs(math.sin(t * 2))))
    walk.rot(neck, lambda t: (8 * math.sin(t * 4), 0, 0))
    walk.rot(tail, lambda t: (0, 0, 20 * math.sin(t * 4)))
    walk.rot(fl, lambda t: (-35 * math.sin(t * 2), 0, 0))
    walk.loc(fl, lambda t: (0, 0, 0.015 * max(0, math.sin(t * 2))))
    walk.rot(fr, lambda t: (35 * math.sin(t * 2), 0, 0))
    walk.loc(fr, lambda t: (0, 0, 0.015 * max(0, -math.sin(t * 2))))

    sleep = Anim("sleep")  # sitting down, bill tucked into the back
    sleep.loc(body, lambda t: (0, 0, -0.04))
    sleep.scl(body, lambda t: (1.04 + 0.02 * math.sin(t), 1, 0.95 + 0.02 * math.sin(t)))
    sleep.rot(neck, lambda t: (60, 0, 0))
    sleep.loc(neck, lambda t: (0, -0.02, -0.02))
    sleep.rot(head, lambda t: (-10, 0, 130))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    sleep.loc(fl, lambda t: (0, 0, 0.02))
    sleep.loc(fr, lambda t: (0, 0, 0.02))

    fly = Anim("fly")
    fly.rot(body, lambda t: (-10, 0, 0))
    fly.loc(body, lambda t: (0, 0, 0.05 + 0.01 * math.sin(t * 6)))
    fly.rot(neck, lambda t: (-40, 0, 0))
    fly.rot(head, lambda t: (40, 0, 0))
    fly.rot(wl, lambda t: (-10 - 40 * math.sin(t * 6), 0, 85))
    fly.rot(wr, lambda t: (-10 - 40 * math.sin(t * 6), 0, -85))
    fly.rot(fl, lambda t: (-80, 0, 0))
    fly.rot(fr, lambda t: (-80, 0, 0))

    animate([idle, walk, sleep, fly])
