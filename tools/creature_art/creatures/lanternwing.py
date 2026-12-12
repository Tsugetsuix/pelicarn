"""Lanternwing moth (invented): a large, fluffy cream moth whose amber wings
glow like a ship's lantern, crossed by dark brass 'frame' bars, with glowing
eyespots on the hindwings, a softly glowing striped abdomen and big feathery antennae."""
import math
from kit import *


def build():
    fluff = mat("lanternwing_fluff", hexc("#efd8b0"), rough=0.9)
    fur = mat("lanternwing_fur", hexc("#9a6a3a"), rough=0.85)
    amber = mat("lanternwing_amber", hexc("#ff9418"), rough=0.5, emit=0.7)
    glow = mat("lanternwing_glow", hexc("#ffd25a"), rough=0.4, emit=2.0)
    frame = mat("lanternwing_frame", hexc("#6a4420"), rough=0.4, metal=0.6)
    brass = mat("lanternwing_brass", hexc("#d9a640"), rough=0.35, metal=0.7)
    leg = mat("lanternwing_leg", hexc("#7a5636"), rough=0.6)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.045), root)
    blob("thorax", fluff, body, size=(0.038, 0.04, 0.036))
    blob("collar", fluff, body, loc=(0, 0.025, 0.006), size=(0.03, 0.018, 0.028))
    abdomen = pivot("Abdomen", (0, -0.03, -0.004), body)
    for i in range(4):  # a little striped lantern of a tummy
        r = 0.026 - i * 0.004
        blob("abdomen%d" % i, glow if i % 2 else fur, abdomen, loc=(0, -0.012 - i * 0.016, -0.002 * i), size=(r, 0.012, r))
    cone("abdomen_tip", brass, abdomen, loc=(0, -0.066, -0.006), r1=0.012, depth=0.016, rot=(95, 0, 0), verts=10)

    head = pivot("Head", (0, 0.046, 0.006), body)
    blob("head", fluff, head, size=(0.028, 0.024, 0.026))
    antennae = []
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.019 * sx, 0.015, 0.004), r=0.013, look=(0.6 * sx, 1, 0))
        an = pivot("Antenna_" + side, (0.009 * sx, 0.01, 0.018), head, rot=(-35, 25 * sx, 0))
        cyl("antenna_" + side, frame, an, r=0.0016, depth=0.05, verts=6)
        for j in range(4):  # feathery side barbs
            z = 0.012 + j * 0.01
            w = 0.012 - j * 0.002
            box("barb%d_" % j + side, fur, an, loc=(0, 0, z), size=(w, 0.0015, 0.0035), rot=(0, 0, 0), bevel=0)
        antennae.append(an)

    wings = {}
    for side, sx in SIDES:
        fw = pivot("Wing_F" + side, (0.022 * sx, 0.008, 0.012), body)
        blob("forewing_" + side, amber, fw, loc=(0.078 * sx, -0.012, 0), size=(0.085, 0.05, 0.004), rot=(0, 0, -18 * sx))
        blob("forewing_edge_" + side, fur, fw, loc=(0.08 * sx, 0.016, 0.001), size=(0.08, 0.014, 0.0045), rot=(0, 0, -14 * sx))
        for j, (x, a) in enumerate(((0.05, -10), (0.095, -25))):  # lantern frame bars
            box("frame%d_" % j + side, frame, fw, loc=(x * sx, -0.016 - j * 0.008, 0.0), size=(0.003, 0.036, 0.005),
                rot=(0, 0, a * sx), bevel=0)
        bw = pivot("Wing_B" + side, (0.018 * sx, -0.015, 0.008), body)
        blob("hindwing_" + side, amber, bw, loc=(0.05 * sx, -0.036, -0.002), size=(0.055, 0.044, 0.004), rot=(0, 0, -35 * sx))
        blob("eyespot_" + side, glow, bw, loc=(0.05 * sx, -0.04, 0.0), size=(0.013, 0.013, 0.0045))
        torus("eyering_" + side, brass, bw, loc=(0.05 * sx, -0.04, 0.0), major=0.014, minor=0.0025)
        wings["F" + side] = fw
        wings["B" + side] = bw
    band = pivot("Bandage", (0, 0, 0), wings["FL"])
    torus("bandage_wrap", bandage, band, loc=(0.03, -0.01, 0), major=0.02, minor=0.004, rot=(0, 90, 0), scale=(0.45, 1.9, 1))

    legs = []
    for side, sx in SIDES:
        for i, y in enumerate((0.018, 0.0, -0.018)):
            lg = pivot("Leg_%s%d" % (side, i), (0.022 * sx, y, -0.02), body, rot=(0, 0, (25 - 25 * i) * sx))
            cyl("leg_%s%d" % (side, i), leg, lg, r=0.0025, depth=0.035, rot=(0, 125 * sx, 0), verts=6)
            legs.append((lg, i, sx))

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    al, ar = antennae
    FL, FR, BL, BR = wings["FL"], wings["FR"], wings["BL"], wings["BR"]

    def wing_pose(a, up, sweep=lambda t: 0.0, hind_lag=0.0):
        """up(t): degrees the wings are raised; sweep(t): degrees swept back."""
        a.rot(FL, lambda t: (0, -up(t), -sweep(t)))
        a.rot(FR, lambda t: (0, up(t), sweep(t)))
        a.rot(BL, lambda t: (0, -up(t - hind_lag), -sweep(t)))
        a.rot(BR, lambda t: (0, up(t - hind_lag), sweep(t)))

    idle = Anim("idle")  # resting with wings spread, slowly opening and closing them
    idle.scl(body, lambda t: (1 + 0.03 * math.sin(t * 2), 1, 1 + 0.03 * math.sin(t * 2)))
    wing_pose(idle, lambda t: 12 + 14 * math.sin(t) ** 2)
    idle.rot(al, lambda t: (8 * math.sin(t * 4), 0, 0))
    idle.rot(ar, lambda t: (8 * math.sin(t * 4 + 1.5), 0, 0))
    idle.rot(head, lambda t: (0, 0, 15 * math.sin(t) ** 3))
    idle.rot(abdomen, lambda t: (4 * math.sin(t * 2), 0, 0))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # a hovering flutter just above the ground
    walk.loc(body, lambda t: (0, 0, 0.03 + 0.01 * math.sin(t * 2)))
    walk.rot(body, lambda t: (6 * math.sin(t * 2), 0, 5 * math.sin(t)))
    wing_pose(walk, lambda t: 25 + 30 * math.sin(t * 6), hind_lag=0.25)
    walk.rot(al, lambda t: (-15, 0, 0))
    walk.rot(ar, lambda t: (-15, 0, 0))
    for lg, i, sx in legs:
        walk.rot(lg, lambda t, sx=sx: (0, -25 * sx, 0))

    sleep = Anim("sleep")  # wings folded back over its body like a little tent
    sleep.loc(body, lambda t: (0, 0, -0.008))
    sleep.scl(body, lambda t: (1 + 0.03 * math.sin(t), 1, 1 + 0.03 * math.sin(t)))
    wing_pose(sleep, lambda t: -18, sweep=lambda t: 62)
    sleep.rot(al, lambda t: (35, 0, 0))
    sleep.rot(ar, lambda t: (35, 0, 0))
    sleep.rot(head, lambda t: (-15, 0, 0))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))

    fly = Anim("fly")
    fly.loc(body, lambda t: (0, 0, 0.09 + 0.012 * math.sin(t * 4)))
    fly.rot(body, lambda t: (-15, 0, 0))
    wing_pose(fly, lambda t: 10 + 50 * math.sin(t * 8), hind_lag=0.3)
    fly.rot(abdomen, lambda t: (-10 + 5 * math.sin(t * 4), 0, 0))
    for lg, i, sx in legs:
        fly.rot(lg, lambda t, sx=sx: (0, -35 * sx, 0))

    animate([idle, walk, sleep, fly])
