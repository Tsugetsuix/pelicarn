"""Herring gull: big bold gull, white head and body, silver-grey back,
black wingtips with white spots, yellow hooked bill with a red spot, pink legs."""
import math
from kit import *

P = dict(
    s=1.0,                 # overall scale
    body="#f8f8f4", back="#8c96a3", tip="#2b2a30", tip_spot=True,
    bill="#ffcf3a", spot="#e8402a", leg="#f0a8a0", hook=True,
    bill_len=0.085, bill_r=0.024, leg_len=0.07,
    head=None, mask=None,
)


def gull(P):
    s = P["s"]
    white = mat("gull_white", hexc(P["body"]), rough=0.7)
    back = mat("gull_back", hexc(P["back"]), rough=0.6)
    tipm = mat("gull_tip", hexc(P["tip"]), rough=0.5)
    billm = mat("gull_bill", hexc(P["bill"]), rough=0.4)
    legm = mat("gull_leg", hexc(P["leg"]), rough=0.6)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, (P["leg_len"] + 0.075) * s), root, rot=(-12, 0, 0))
    blob("torso", white, body, size=(0.1 * s, 0.15 * s, 0.095 * s))
    blob("mantle", back, body, loc=(0, -0.02 * s, 0.035 * s), size=(0.092 * s, 0.13 * s, 0.07 * s))
    tail = pivot("Tail", (0, -0.13 * s, 0.01 * s), body)
    cone("tail", white, tail, r1=0.05 * s, depth=0.07 * s, rot=(100, 0, 0), scale=(1.2, 0.45, 1), verts=10)

    head = pivot("Head", (0, 0.12 * s, 0.1 * s), body, rot=(12, 0, 0))
    blob("neck", white, head, loc=(0, -0.02 * s, -0.05 * s), size=(0.058 * s, 0.06 * s, 0.07 * s))
    headm = mat("gull_head", hexc(P["head"]), rough=0.65) if P["head"] else white
    blob("head", headm, head, size=(0.075 * s, 0.08 * s, 0.072 * s))
    if P["mask"]:  # dark bare skin round the eyes and bill base
        maskm = mat("gull_mask", hexc(P["mask"]), rough=0.5)
        for side, sx in SIDES:
            blob("mask_" + side, maskm, head, loc=(0.03 * sx * s, 0.075 * s, -0.004 * s), size=(0.012 * s, 0.022 * s, 0.008 * s),
                 rot=(-10, 0, 25 * sx))
        blob("throat_stripe", maskm, head, loc=(0, 0.06 * s, -0.035 * s), size=(0.008 * s, 0.03 * s, 0.012 * s))
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.052 * sx * s, 0.045 * s, 0.018 * s), r=0.018 * s, look=(0.6 * sx, 1, 0))
    beak = pivot("Beak", (0, 0.07 * s, -0.005 * s), head)
    cone("bill", billm, beak, loc=(0, -0.01 * s, 0), r1=P["bill_r"] * s, r2=0.008 * s, depth=P["bill_len"] * s,
         rot=(-90, 0, 0), scale=(0.75, 1.0, 1), verts=10)
    if P["hook"]:
        blob("bill_hook", billm, beak, loc=(0, (P["bill_len"] - 0.014) * s, -0.006 * s), size=(0.008 * s, 0.012 * s, 0.012 * s))
    if P["spot"]:
        blob("bill_spot", mat("gull_spot", hexc(P["spot"]), rough=0.4), beak,
             loc=(0, (P["bill_len"] - 0.024) * s, -0.012 * s), size=(0.008 * s, 0.01 * s, 0.008 * s))

    wings = []
    for side, sx in SIDES:
        w = pivot("Wing_" + side, (0.074 * sx * s, 0.06 * s, 0.035 * s), body)
        blob("wing_" + side, back, w, loc=(0.004 * sx * s, -0.09 * s, 0), size=(0.024 * s, 0.12 * s, 0.05 * s))
        cone("wingtip_" + side, tipm, w, loc=(0.0, -0.17 * s, 0.005 * s), r1=0.025 * s, depth=0.12 * s,
             rot=(95, 0, 0), scale=(0.7, 1.3, 1), verts=10)
        if P["tip_spot"]:
            blob("tipspot_" + side, white, w, loc=(0.008 * sx * s, -0.255 * s, 0.002 * s), size=(0.008 * s, 0.014 * s, 0.009 * s))
        wings.append(w)
    band = pivot("Bandage", (0, 0, 0), wings[0])
    torus("bandage_wrap", bandage, band, loc=(0.004 * s, -0.06 * s, 0), major=0.028 * s, minor=0.008 * s,
          rot=(90, 0, 0), scale=(1.0, 1.9, 1.3))

    feet = []
    for side, sx in SIDES:
        f = pivot("Foot_" + side, (0.035 * sx * s, 0.0, P["leg_len"] * s), root)
        cyl("leg_" + side, legm, f, loc=(0, 0, -P["leg_len"] * s), r=0.009 * s, depth=(P["leg_len"] + 0.02) * s, verts=8)
        blob("foot_" + side, legm, f, loc=(0, 0.022 * s, -P["leg_len"] * s + 0.004 * s), size=(0.026 * s, 0.034 * s, 0.006 * s))
        feet.append(f)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    wl, wr = wings
    fl, fr = feet
    L = P["leg_len"] * s

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t), 1, 1 + 0.025 * math.sin(t)))
    idle.rot(head, lambda t: (6 * math.sin(t * 2), 0, 30 * math.sin(t) ** 3))
    idle.rot(beak, lambda t: (-10 * max(0, math.sin(t * 3)) ** 8, 0, 0))  # little call
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")
    walk.rot(body, lambda t: (0, 6 * math.sin(t * 2), 5 * math.sin(t * 2)))
    walk.loc(body, lambda t: (0, 0, 0.008 * s * abs(math.sin(t * 2))))
    walk.rot(head, lambda t: (8 * math.sin(t * 4), 0, 0))
    walk.loc(head, lambda t: (0, 0.012 * s * math.sin(t * 4), 0))
    walk.rot(fl, lambda t: (-30 * math.sin(t * 2), 0, 0))
    walk.loc(fl, lambda t: (0, 0, 0.012 * s * max(0, math.sin(t * 2))))
    walk.rot(fr, lambda t: (30 * math.sin(t * 2), 0, 0))
    walk.loc(fr, lambda t: (0, 0, 0.012 * s * max(0, -math.sin(t * 2))))

    sleep = Anim("sleep")  # sitting down, bill tucked into the back
    sleep.loc(body, lambda t: (0, 0, -L - 0.01 * s))
    sleep.rot(body, lambda t: (12, 0, 0))
    sleep.scl(body, lambda t: (1.04 + 0.02 * math.sin(t), 1, 0.96 + 0.025 * math.sin(t)))
    sleep.rot(head, lambda t: (0, 0, 155))
    sleep.loc(head, lambda t: (0, -0.08 * s, -0.04 * s))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.12))
    for f in feet:
        sleep.scl(f, lambda t: (1, 1, 0.3))

    fly = Anim("fly")  # long slow wingbeats
    fly.rot(body, lambda t: (10, 0, 0))
    fly.loc(body, lambda t: (0, 0, 0.05 * s + 0.01 * s * math.sin(t * 4)))
    fly.rot(head, lambda t: (-8, 0, 0))
    fly.rot(wl, lambda t: (-40 * math.sin(t * 4), 0, 85))
    fly.rot(wr, lambda t: (-40 * math.sin(t * 4), 0, -85))
    for f in feet:
        fly.rot(f, lambda t: (-80, 0, 0))
        fly.loc(f, lambda t: (0, -0.05 * s, 0.08 * s))

    animate([idle, walk, sleep, fly])


def build():
    gull(P)
