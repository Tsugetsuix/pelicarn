"""Feral pigeon: plump blue-grey town pigeon with a shiny green-and-purple
neck, two black wing bars, a dark tail band and pink feet. Bobs its head as it walks."""
import math
from kit import *


def build():
    grey = mat("pigeon_grey", hexc("#8e98ad"), rough=0.6)
    dark = mat("pigeon_dark", hexc("#6d7488"), rough=0.6)
    pale = mat("pigeon_pale", hexc("#c2c8d4"), rough=0.6)
    green = mat("pigeon_green", hexc("#4fae8a"), rough=0.3, metal=0.2)
    purple = mat("pigeon_purple", hexc("#9a5fae"), rough=0.3, metal=0.2)
    black = mat("pigeon_black", hexc("#2a2a32"), rough=0.5)
    bill = mat("pigeon_bill", hexc("#3a3438"), rough=0.4)
    cere = mat("pigeon_cere", hexc("#f2efe8"), rough=0.7)
    pink = mat("pigeon_pink", hexc("#e8707a"), rough=0.55)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.1), root, rot=(-10, 0, 0))
    blob("torso", grey, body, size=(0.075, 0.1, 0.075))
    blob("breast", dark, body, loc=(0, 0.045, 0.02), size=(0.062, 0.055, 0.062))
    blob("neck_green", green, body, loc=(0, 0.055, 0.055), size=(0.052, 0.045, 0.04))
    blob("neck_purple", purple, body, loc=(0, 0.07, 0.03), size=(0.045, 0.035, 0.03))
    tail = pivot("Tail", (0, -0.085, 0.01), body)
    box("tail", pale, tail, loc=(0, -0.045, 0), size=(0.032, 0.045, 0.008), rot=(-12, 0, 0), bevel=0.006)
    box("tail_band", black, tail, loc=(0, -0.09, -0.009), size=(0.033, 0.012, 0.008), rot=(-12, 0, 0), bevel=0.006)

    head = pivot("Head", (0, 0.07, 0.085), body, rot=(10, 0, 0))
    blob("head", dark, head, size=(0.052, 0.055, 0.05))
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.036 * sx, 0.03, 0.014), r=0.014, look=(0.6 * sx, 1, 0))
        blob("eyering_" + side, mat("pigeon_iris", hexc("#f08a2a"), rough=0.4), head,
             loc=(0.033 * sx, 0.028, 0.014), size=(0.016, 0.016, 0.016), segs=12)
    beak = pivot("Beak", (0, 0.05, -0.004), head)
    blob("cere", cere, beak, loc=(0, 0.0, 0.004), size=(0.012, 0.012, 0.008))
    cone("bill", bill, beak, loc=(0, 0.0, 0), r1=0.009, r2=0.003, depth=0.03, rot=(-95, 0, 0), verts=8)

    wings = []
    for side, sx in SIDES:
        w = pivot("Wing_" + side, (0.062 * sx, 0.03, 0.03), body)
        blob("wing_" + side, grey, w, loc=(0.004 * sx, -0.06, -0.01), size=(0.02, 0.075, 0.045))
        for i, y in enumerate((-0.045, -0.075)):
            blob("wingbar%d_" % i + side, black, w, loc=(0.017 * sx, y, -0.01), size=(0.008, 0.009, 0.035), rot=(-10, 0, 0))
        cone("primaries_" + side, dark, w, loc=(0, -0.11, 0.0), r1=0.02, depth=0.06, rot=(100, 0, 0), scale=(0.6, 1.4, 1), verts=8)
        wings.append(w)

    feet = []
    for side, sx in SIDES:
        f = pivot("Foot_" + side, (0.028 * sx, 0.005, 0.035), root)
        cyl("leg_" + side, pink, f, loc=(0, 0, -0.035), r=0.007, depth=0.04, verts=8)
        for j, a in enumerate((-30, 0, 30)):
            cone("toe%d_" % j + side, pink, f, loc=(0, 0, -0.032), r1=0.005, r2=0.003, depth=0.026,
                 rot=(-90, 0, a), verts=6)
        feet.append(f)
    # Pigeons get string round their toes: the wrap sits on the left leg.
    band = pivot("Bandage", (0, 0, 0), feet[0])
    torus("bandage_wrap", bandage, band, loc=(0, 0, -0.018), major=0.011, minor=0.005)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    wl, wr = wings
    fl, fr = feet

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t), 1, 1 + 0.025 * math.sin(t)))
    idle.rot(head, lambda t: (0, 0, 35 * math.sin(t) ** 3))
    idle.loc(head, lambda t: (0, 0.008 * math.sin(t * 2), 0))
    idle.rot(tail, lambda t: (6 * math.sin(t * 2), 0, 0))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # quick steps with the classic head bob
    walk.rot(body, lambda t: (0, 5 * math.sin(t * 4), 3 * math.sin(t * 4)))
    walk.loc(body, lambda t: (0, 0, 0.005 * abs(math.sin(t * 4))))
    walk.loc(head, lambda t: (0, 0.02 * math.sin(t * 8), 0))
    walk.rot(fl, lambda t: (-35 * math.sin(t * 4), 0, 0))
    walk.loc(fl, lambda t: (0, 0, 0.01 * max(0, math.sin(t * 4))))
    walk.rot(fr, lambda t: (35 * math.sin(t * 4), 0, 0))
    walk.loc(fr, lambda t: (0, 0, 0.01 * max(0, -math.sin(t * 4))))
    walk.rot(tail, lambda t: (5 * math.sin(t * 8), 0, 0))

    sleep = Anim("sleep")  # puffed up and sunk down, head drawn into the shoulders
    sleep.loc(body, lambda t: (0, 0, -0.03))
    sleep.rot(body, lambda t: (10, 0, 0))
    sleep.scl(body, lambda t: (1.12 + 0.02 * math.sin(t), 1.05, 1.0 + 0.025 * math.sin(t)))
    sleep.loc(head, lambda t: (0, -0.03, -0.035))
    sleep.rot(head, lambda t: (15, 0, 20))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for f in feet:
        sleep.scl(f, lambda t: (1, 1, 0.3))

    fly = Anim("fly")
    fly.rot(body, lambda t: (10, 0, 0))
    fly.loc(body, lambda t: (0, 0, 0.05 + 0.008 * math.sin(t * 8)))
    fly.rot(wl, lambda t: (-55 * math.sin(t * 8), 0, 85))
    fly.rot(wr, lambda t: (-55 * math.sin(t * 8), 0, -85))
    fly.rot(tail, lambda t: (-8, 0, 0))
    for f in feet:
        fly.rot(f, lambda t: (-80, 0, 0))
        fly.loc(f, lambda t: (0, -0.04, 0.06))

    animate([idle, walk, sleep, fly])
