"""Whistling cragling: a teapot-sized ball of rock-grey fluff with a long spout-like snout.
It whistles like a steam valve when the weather turns, so it wears a little brass valve on its crown."""
import math
from kit import *


def build():
    fluff = mat("crag_fluff", hexc("#8e8c8a"), rough=0.95)
    light = mat("crag_light", hexc("#bdbab4"), rough=0.95)
    dark = mat("crag_dark", hexc("#5f5d5c"), rough=0.9)
    snoutm = mat("crag_snout", hexc("#d8b9a8"), rough=0.7)
    nose = mat("crag_nose", hexc("#3a2c34"), rough=0.3)
    brass = mat("crag_brass", hexc("#d6a54a"), rough=0.3, metal=0.8)
    steam = mat("crag_steam", hexc("#ffffff"), rough=0.9, emit=0.3)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.1), root)
    blob("ball", fluff, body, size=(0.1, 0.1, 0.095))
    blob("belly", light, body, loc=(0, 0.04, -0.03), size=(0.07, 0.06, 0.06))
    # Tufts all over: a fluffy, slightly rocky silhouette.
    n = 26
    for i in range(n):
        z = 1 - 2 * (i + 0.5) / n
        if z < -0.35:
            continue
        r = math.sqrt(1 - z * z)
        th = i * 2.39996
        nx, ny = r * math.cos(th), r * math.sin(th)
        if ny > 0.6 and z < 0.6:  # keep the face clear
            continue
        blob("tuft%02d" % i, dark if i % 4 == 0 else fluff, body, loc=(0.095 * nx, 0.095 * ny, 0.09 * z),
             size=(0.032, 0.032, 0.028), segs=12)

    head = pivot("Head", (0, 0.07, 0.02), body)
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.04 * sx, 0.03, 0.03), r=0.019, look=(0.4 * sx, 1, 0))
        blob("ear_" + side, dark, head, loc=(0.075 * sx, -0.02, 0.06), size=(0.02, 0.012, 0.02), rot=(0, 30 * sx, 0))
    snout = pivot("Snout", (0, 0.04, -0.005), head)
    cone("snout", snoutm, snout, r1=0.026, r2=0.011, depth=0.09, rot=(-80, 0, 0), verts=12)
    blob("nose", nose, snout, loc=(0, 0.088, 0.017), size=(0.013, 0.01, 0.011), segs=12)

    valve = pivot("Valve", (0, -0.005, 0.098), body)
    cyl("valve_stem", brass, valve, r=0.012, depth=0.03, verts=10)
    torus("valve_wheel", brass, valve, loc=(0, 0, 0.034), major=0.018, minor=0.004)
    blob("valve_cap", brass, valve, loc=(0, 0, 0.034), size=(0.007, 0.007, 0.007), segs=10)
    puff = pivot("Steam", (0, 0, 0.05), valve)
    for k, (x, z, r) in enumerate(((0.0, 0.0, 0.012), (0.01, 0.02, 0.015), (-0.006, 0.042, 0.018))):
        blob("steam%d" % k, steam, puff, loc=(x, 0, z), size=(r, r, r), segs=12)

    legs = {}
    for name, x, y in (("FL", 0.05, 0.05), ("FR", -0.05, 0.05), ("BL", 0.05, -0.05), ("BR", -0.05, -0.05)):
        leg = pivot("Leg_" + name, (x, y, 0.025), root)
        blob("foot_" + name, dark, leg, loc=(0, 0.01, -0.012), size=(0.022, 0.028, 0.014), segs=16)
        legs[name] = leg

    band = pivot("Bandage", (0, 0, 0), legs["FL"])
    torus("bandage_wrap", bandage, band, loc=(0, 0.006, -0.006), major=0.022, minor=0.007, scale=(1, 1.25, 1))

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]

    idle = Anim("idle")  # breathing, sniffing and a puff of steam from the valve
    idle.scl(body, lambda t: (1 + 0.025 * math.sin(t * 2), 1 + 0.025 * math.sin(t * 2), 1 + 0.035 * math.sin(t * 2)))
    idle.rot(head, lambda t: (4 * math.sin(t * 2), 0, 20 * math.sin(t - 1.25) ** 3))
    idle.rot(snout, lambda t: (10 * math.sin(t * 6), 0, 5 * math.sin(t * 4)))
    idle.scl(puff, lambda t: tuple([0.2 + 1.0 * max(0, math.sin(t)) ** 2] * 3))
    idle.loc(puff, lambda t: (0, 0, 0.02 * max(0, math.sin(t))))
    idle.rot(valve, lambda t: (0, 0, 90 * math.sin(t)))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # a quick rolling scuttle
    walk.loc(body, lambda t: (0, 0, 0.01 * abs(math.sin(t * 4))))
    walk.rot(body, lambda t: (0, 8 * math.sin(t * 4), 0))
    walk.rot(snout, lambda t: (8 * math.sin(t * 8), 0, 0))
    walk.scl(puff, lambda t: (0.3, 0.3, 0.3))
    for name, ph in (("FL", 0), ("BR", 0), ("FR", math.pi), ("BL", math.pi)):
        walk.rot(legs[name], lambda t, ph=ph: (-40 * math.sin(t * 4 + ph), 0, 0))
        walk.loc(legs[name], lambda t, ph=ph: (0, 0.01 * math.cos(t * 4 + ph), 0.012 * max(0, math.sin(t * 4 + ph))))

    sleep = Anim("sleep")  # snout tucked under, a tiny wisp of steam
    sleep.loc(body, lambda t: (0, 0, -0.02))
    sleep.scl(body, lambda t: (1.06 + 0.03 * math.sin(t), 1.0, 0.92 + 0.03 * math.sin(t)))
    sleep.rot(head, lambda t: (-20, 0, 0))
    sleep.loc(head, lambda t: (0, -0.01, -0.01))
    sleep.rot(snout, lambda t: (55, 0, 0))
    sleep.scl(puff, lambda t: tuple([0.15 + 0.15 * max(0, math.sin(t))] * 3))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for name in legs:
        sleep.scl(legs[name], lambda t: (0.5, 0.5, 0.5))
        sleep.loc(legs[name], lambda t: (0, 0, 0.01))

    animate([idle, walk, sleep])
