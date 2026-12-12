"""Sunsail gecko (invented): a bright green gecko with a fan-shaped sail crest that it glides on,
pinned at the base by a tiny brass rivet."""
import math
from kit import *


def build():
    green = mat("sgecko_green", hexc("#47d23c"), rough=0.4)
    belly = mat("sgecko_belly", hexc("#d8f27a"), rough=0.5)
    sail = mat("sgecko_sail", hexc("#ffb21f"), rough=0.4)
    rib = mat("sgecko_rib", hexc("#ff6a1a"), rough=0.4)
    glow = mat("sgecko_glow", hexc("#ffe27a"), rough=0.4, emit=0.8)
    brass = mat("sgecko_brass", hexc("#d9a441"), rough=0.3, metal=0.8)
    spot = mat("sgecko_spot", hexc("#2f9a3a"), rough=0.45)
    pad = mat("sgecko_pad", hexc("#c8f06a"), rough=0.5)
    mouth = mat("sgecko_mouth", hexc("#1e4a1e"), rough=0.5)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.03), root)
    blob("torso", green, body, loc=(0, 0, 0), size=(0.032, 0.06, 0.024))
    blob("belly", belly, body, loc=(0, 0.004, -0.009), size=(0.027, 0.052, 0.016))
    for i, (x, y) in enumerate(((0.018, 0.02), (-0.018, 0.0), (0.016, -0.03), (-0.014, -0.045))):
        blob("spot%d" % i, spot, body, loc=(x, y, 0.017), size=(0.006, 0.007, 0.004), segs=10)

    sailp = pivot("Sail", (0, -0.005, 0.02), body)
    blob("sail", sail, sailp, loc=(0, 0, 0.0), size=(0.003, 0.05, 0.048), segs=24)
    for k in range(7):  # ribs fanning out from the rivet
        a = -70 + k * (140 / 6)
        cyl("rib%d" % k, rib, sailp, loc=(0, 0, 0.0), r=0.0022, depth=0.05, rot=(a, 0, 0), verts=6)
        blob("ribtip%d" % k, glow, sailp, loc=(0, -0.05 * math.sin(math.radians(a)), 0.05 * math.cos(math.radians(a))),
             size=(0.004, 0.004, 0.004), segs=8)
    cyl("rivet", brass, sailp, loc=(-0.006, 0, 0.0), r=0.006, depth=0.012, rot=(0, 90, 0), verts=12)

    tail = pivot("Tail", (0, -0.055, -0.002), body)
    blob("tail_a", green, tail, loc=(0, -0.03, 0.0), size=(0.014, 0.035, 0.012))
    tail2 = pivot("Tail2", (0, -0.06, 0.0), tail)
    blob("tail_b", green, tail2, loc=(0, -0.025, 0.0), size=(0.008, 0.03, 0.008))
    torus("tail_curl", green, tail2, loc=(0.008, -0.058, 0.0), major=0.008, minor=0.004)

    head = pivot("Head", (0, 0.058, 0.006), body)
    blob("head", green, head, loc=(0, 0.018, 0.0), size=(0.03, 0.032, 0.02))
    blob("jaw", belly, head, loc=(0, 0.018, -0.008), size=(0.026, 0.028, 0.011))
    torus("smile", mouth, head, loc=(0, 0.032, -0.006), major=0.014, minor=0.0018, rot=(-70, 0, 0), scale=(1, 1, 0.5))
    for side, sx in SIDES:
        blob("eyebump_" + side, green, head, loc=(0.022 * sx, 0.018, 0.01), size=(0.013, 0.013, 0.012))
        eye("Eye_" + side, head, (0.026 * sx, 0.022, 0.012), r=0.011, look=(0.8 * sx, 1, 0))

    legs = {}
    for name, x, y in (("FL", 0.026, 0.035), ("FR", -0.026, 0.035), ("BL", 0.026, -0.035), ("BR", -0.026, -0.035)):
        sx = 1 if x > 0 else -1
        leg = pivot("Leg_" + name, (x, y, 0.02), root)
        cyl("limb_" + name, green, leg, r=0.0055, depth=0.02, rot=(0, 120 * sx, 0), verts=8)
        for k, a in enumerate((-40, -10, 20, 50)):
            r = math.radians(a + (0 if name[0] == "F" else 180) * 0 - 20 * sx)
            blob("toe_%s%d" % (name, k), pad, leg, loc=(0.017 * sx + 0.009 * math.sin(r) * sx, 0.009 * math.cos(r), -0.015),
                 size=(0.0035, 0.0035, 0.0025), segs=8)
        blob("foot_" + name, green, leg, loc=(0.017 * sx, 0.002, -0.015), size=(0.007, 0.007, 0.003), segs=10)
        legs[name] = leg
    band = pivot("Bandage", (0, 0, 0), legs["FR"])
    torus("bandage_wrap", bandage, band, loc=(-0.008, 0, -0.004), major=0.0075, minor=0.0035, rot=(0, -30, 0))

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.03 * math.sin(t * 2), 1, 1 + 0.04 * math.sin(t * 2)))
    idle.rot(head, lambda t: (6 * math.sin(t * 2), 0, 25 * math.sin(t) ** 3))
    idle.rot(sailp, lambda t: (0, 8 * math.sin(t * 2), 0))  # sail flutters in the breeze
    idle.scl(sailp, lambda t: (1, 1, 0.9 + 0.1 * math.sin(t)))
    idle.rot(tail2, lambda t: (0, 0, 20 * math.sin(t)))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # quick gecko skitter
    walk.rot(body, lambda t: (0, 0, 10 * math.sin(t * 4)))
    walk.rot(head, lambda t: (0, 0, -10 * math.sin(t * 4)))
    walk.rot(tail, lambda t: (0, 0, -18 * math.sin(t * 4)))
    walk.rot(tail2, lambda t: (0, 0, -22 * math.sin(t * 4 - 0.8)))
    walk.scl(sailp, lambda t: (1, 1, 0.6))
    for name, ph in (("FL", 0), ("BR", 0), ("FR", math.pi), ("BL", math.pi)):
        walk.rot(legs[name], lambda t, ph=ph: (0, 0, -40 * math.sin(t * 4 + ph)))
        walk.loc(legs[name], lambda t, ph=ph: (0, 0, 0.006 * max(0, math.sin(t * 4 + ph))))

    sleep = Anim("sleep")  # sail folded flat, curled around
    sleep.loc(body, lambda t: (0, 0, -0.008))
    sleep.scl(body, lambda t: (1.05 + 0.03 * math.sin(t), 1, 0.92 + 0.03 * math.sin(t)))
    sleep.scl(sailp, lambda t: (1, 0.8, 0.25))
    sleep.rot(head, lambda t: (-8, 0, 35))
    sleep.rot(tail, lambda t: (0, 0, 50))
    sleep.rot(tail2, lambda t: (0, 0, 70))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))

    fly = Anim("fly")  # gliding on its sail, legs spread like a kite
    fly.loc(body, lambda t: (0.004 * math.sin(t), 0, 0.08 + 0.01 * math.sin(t * 2)))
    fly.rot(body, lambda t: (-8 + 3 * math.sin(t * 2), 6 * math.sin(t), 0))
    fly.scl(sailp, lambda t: (1, 1.25, 1.35))
    fly.rot(sailp, lambda t: (0, 6 * math.sin(t * 4), 0))
    fly.rot(head, lambda t: (10, 0, 0))
    for name in legs:
        sx = 1 if name[1] == "L" else -1
        fly.loc(legs[name], lambda t: (0, 0, 0.08 + 0.01 * math.sin(t * 2)))
        fly.rot(legs[name], lambda t, sx=sx: (0, -30 * sx, 0))

    animate([idle, walk, sleep, fly])
