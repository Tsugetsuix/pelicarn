"""Kettle newt (invented): a plump orange newt from warm springs, with a little brass valve on its back
that puffs a wisp of steam."""
import math
from kit import *


def build():
    orange = mat("knewt_orange", hexc("#ff7a2e"), rough=0.4)
    spot = mat("knewt_spot", hexc("#c9441e"), rough=0.45)
    belly = mat("knewt_belly", hexc("#ffd24a"), rough=0.5)
    glow = mat("knewt_glow", hexc("#ffb347"), rough=0.4, emit=1.2)
    brass = mat("knewt_brass", hexc("#d9a441"), rough=0.3, metal=0.8)
    steam = mat("knewt_steam", hexc("#f4f8ff"), rough=0.9, emit=0.5)
    mouth = mat("knewt_mouth", hexc("#7a2a1a"), rough=0.5)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.04), root)
    blob("torso", orange, body, loc=(0, 0, 0.0), size=(0.05, 0.08, 0.04))
    blob("belly", belly, body, loc=(0, 0.005, -0.014), size=(0.044, 0.07, 0.026))
    for i, (x, y) in enumerate(((0.025, 0.03), (-0.028, 0.01), (0.03, -0.03), (-0.02, -0.045), (0.0, -0.06), (0.012, 0.05))):
        blob("spot%d" % i, spot, body, loc=(x, y, 0.032 - 0.12 * abs(x)), size=(0.008, 0.008, 0.004), segs=10)
    # Little brass valve with a glowing window, puffing steam.
    cyl("valve_base", brass, body, loc=(0, -0.01, 0.034), r=0.012, depth=0.01)
    cyl("valve_stem", brass, body, loc=(0, -0.01, 0.04), r=0.005, depth=0.014)
    torus("valve_wheel", brass, body, loc=(0, -0.01, 0.054), major=0.01, minor=0.0025)
    blob("valve_glow", glow, body, loc=(0, 0.002, 0.038), size=(0.005, 0.004, 0.005), segs=10)
    steam_p = pivot("Steam", (0, -0.01, 0.058), body)
    puffs = []
    for i in range(3):
        p = pivot("Puff%d" % i, (0.004 * (i % 2 * 2 - 1), -0.004 * i, 0.002 + 0.019 * i), steam_p)
        blob("puff%d" % i, steam, p, size=(0.009 + 0.004 * i, 0.009 + 0.004 * i, 0.008 + 0.003 * i), segs=12)
        puffs.append(p)

    tail = pivot("Tail", (0, -0.075, 0.0), body)
    blob("tail_a", orange, tail, loc=(0, -0.035, 0.0), size=(0.022, 0.045, 0.025))
    tail2 = pivot("Tail2", (0, -0.07, 0.0), tail)
    blob("tail_b", orange, tail2, loc=(0, -0.03, 0.0), size=(0.012, 0.04, 0.02))
    blob("tail_fin", spot, tail2, loc=(0, -0.03, 0.012), size=(0.004, 0.035, 0.012))

    head = pivot("Head", (0, 0.075, 0.008), body)
    blob("head", orange, head, loc=(0, 0.02, 0.0), size=(0.045, 0.042, 0.03))
    blob("chin", belly, head, loc=(0, 0.024, -0.012), size=(0.038, 0.034, 0.016))
    torus("smile", mouth, head, loc=(0, 0.045, -0.006), major=0.02, minor=0.0022, rot=(-70, 0, 0), scale=(1, 1, 0.5))
    for side, sx in SIDES:
        blob("eyebump_" + side, orange, head, loc=(0.025 * sx, 0.026, 0.02), size=(0.013, 0.013, 0.012))
        eye("Eye_" + side, head, (0.028 * sx, 0.032, 0.024), r=0.011, look=(0.5 * sx, 1, 0.3))

    legs = {}
    for name, x, y in (("FL", 0.045, 0.045), ("FR", -0.045, 0.045), ("BL", 0.045, -0.045), ("BR", -0.045, -0.045)):
        sx = 1 if x > 0 else -1
        leg = pivot("Leg_" + name, (x, y, 0.025), root)
        cyl("limb_" + name, orange, leg, loc=(0, 0, 0), r=0.008, depth=0.02, rot=(0, 120 * sx, 0))
        for k, a in enumerate((-30, 0, 30)):
            cone("toe_%s%d" % (name, k), orange, leg, loc=(0.016 * sx, 0, -0.012), r1=0.0045, depth=0.014,
                 rot=(-90, 0, a - 40 * sx), verts=6)
        legs[name] = leg
    band = pivot("Bandage", (0, 0, 0), legs["BL"])
    torus("bandage_wrap", bandage, band, loc=(0.008, 0, -0.005), major=0.0095, minor=0.0042, rot=(0, 30, 0))

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]

    def puff(anim, k):
        for i, p in enumerate(puffs):
            anim.loc(p, lambda t, i=i: (0.004 * math.sin(t * k + i), 0, 0.01 * math.sin(t * k + i * 2)))
            anim.scl(p, lambda t, i=i: (1 + 0.25 * math.sin(t * k + i * 2),) * 3)

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.04 * math.sin(t * 2), 1, 1 + 0.05 * math.sin(t * 2)))
    idle.rot(head, lambda t: (5 * math.sin(t * 2), 0, 22 * math.sin(t) ** 3))
    idle.rot(tail, lambda t: (0, 0, 12 * math.sin(t)))
    idle.rot(tail2, lambda t: (0, 0, 18 * math.sin(t - 0.8)))
    puff(idle, 2)
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # side-to-side newt wiggle
    walk.rot(body, lambda t: (0, 0, 12 * math.sin(t * 2)))
    walk.rot(head, lambda t: (0, 0, -14 * math.sin(t * 2)))
    walk.rot(tail, lambda t: (0, 0, -22 * math.sin(t * 2)))
    walk.rot(tail2, lambda t: (0, 0, -30 * math.sin(t * 2 - 0.8)))
    for name, ph in (("FL", 0), ("BR", 0), ("FR", math.pi), ("BL", math.pi)):
        walk.rot(legs[name], lambda t, ph=ph: (0, 0, -40 * math.sin(t * 2 + ph)))
        walk.loc(legs[name], lambda t, ph=ph: (0, 0, 0.008 * max(0, math.sin(t * 2 + ph))))
    puff(walk, 4)

    sleep = Anim("sleep")  # flat and curled, steam reduced to a little wisp
    sleep.loc(body, lambda t: (0, 0, -0.01))
    sleep.scl(body, lambda t: (1.06 + 0.03 * math.sin(t), 1, 0.92 + 0.03 * math.sin(t)))
    sleep.rot(head, lambda t: (-8, 0, 30))
    sleep.rot(tail, lambda t: (0, 0, 50))
    sleep.rot(tail2, lambda t: (0, 0, 60))
    sleep.scl(steam_p, lambda t: (0.6 + 0.1 * math.sin(t),) * 3)
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))

    animate([idle, walk, sleep])
