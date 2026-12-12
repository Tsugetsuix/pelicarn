"""European hedgehog: a round brown pincushion with a pointy, sniffy face."""
import math
from kit import *


def build():
    spine = mat("hedgehog_spine", hexc("#6b4a2e"), rough=0.8)
    tip = mat("hedgehog_spine_tip", hexc("#e8d6b4"), rough=0.8)
    skin = mat("hedgehog_skin", hexc("#c99e74"), rough=0.85)
    belly = mat("hedgehog_belly", hexc("#e2c49e"), rough=0.9)
    nose = mat("hedgehog_nose", hexc("#2a2024"), rough=0.3)
    pink = mat("hedgehog_pink", hexc("#e7a08f"), rough=0.7)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.075), root)
    blob("belly", belly, body, loc=(0, 0.01, -0.01), size=(0.085, 0.11, 0.06))
    blob("coat", spine, body, loc=(0, -0.012, 0.012), size=(0.1, 0.125, 0.085))
    # Chunky spines: short cones scattered over the upper back (golden spiral),
    # leaning backwards like a real hedgehog's.
    n = 110
    for i in range(n):
        z = 1 - (i + 0.5) / n
        if z < 0.12:
            continue
        r = math.sqrt(1 - z * z)
        th = i * 2.39996
        nx, ny, nz = r * math.cos(th), r * math.sin(th), z
        if ny > 0.55 and nz < 0.75:  # keep the face clear
            continue
        px, py, pz = 0.094 * nx, -0.012 + 0.118 * ny, 0.012 + 0.078 * nz
        # point outwards, swept back
        dx, dy, dz = nx, ny - 0.9, nz + 0.1
        ln = math.sqrt(dx * dx + dy * dy + dz * dz)
        dx, dy, dz = dx / ln, dy / ln, dz / ln
        tilt = math.degrees(math.acos(max(-1, min(1, dz))))
        yaw = math.degrees(math.atan2(dx, -dy))
        cone("spine%03d" % i, tip if i % 3 == 0 else spine, body, loc=(px, py, pz), r1=0.015, r2=0.002, depth=0.042,
             rot=(tilt, 0, yaw), verts=6, smooth=False)

    head = pivot("Head", (0, 0.095, 0.0), body)
    blob("face", skin, head, loc=(0, 0.02, 0.0), size=(0.058, 0.06, 0.05))
    snout = pivot("Snout", (0, 0.06, -0.008), head)
    cone("snout", skin, snout, r1=0.034, r2=0.012, depth=0.055, rot=(-90, 0, 0), scale=(1, 0.85, 1))
    blob("nose", nose, snout, loc=(0, 0.056, 0), size=(0.013, 0.011, 0.011))
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.032 * sx, 0.06, 0.018), r=0.013, look=(0.5 * sx, 1, 0))
        blob("ear_" + side, pink, head, loc=(0.042 * sx, 0.015, 0.04), size=(0.016, 0.008, 0.016), rot=(0, 25 * sx, 0))

    legs = {}
    for name, x, y in (("FL", 0.05, 0.06), ("FR", -0.05, 0.06), ("BL", 0.055, -0.06), ("BR", -0.055, -0.06)):
        leg = pivot("Leg_" + name, (x, y, 0.03), root)
        blob("paw_" + name, skin, leg, loc=(0, 0.01, -0.02), size=(0.02, 0.026, 0.014))
        legs[name] = leg

    band = pivot("Bandage", (0, 0, 0), legs["FL"])
    torus("bandage_wrap", bandage, band, loc=(0, 0.006, -0.012), major=0.021, minor=0.007, scale=(1, 1.2, 1))

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.015 * math.sin(t * 2), 1, 1 + 0.02 * math.sin(t * 2)))
    idle.rot(head, lambda t: (6 * math.sin(t), 0, 18 * math.sin(t)))
    idle.rot(snout, lambda t: (8 * math.sin(t * 8), 0, 4 * math.sin(t * 6)))  # sniff sniff
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 2.0) < 0.25 else 1))

    walk = Anim("walk")
    walk.loc(body, lambda t: (0, 0, 0.006 * abs(math.sin(t * 4))))
    walk.rot(body, lambda t: (0, 4 * math.sin(t * 4), 0))
    walk.rot(head, lambda t: (4 * math.sin(t * 4), 0, 6 * math.sin(t * 2)))
    walk.rot(snout, lambda t: (6 * math.sin(t * 8), 0, 0))
    for name, ph in (("FL", 0), ("BR", 0), ("FR", math.pi), ("BL", math.pi)):
        walk.rot(legs[name], lambda t, ph=ph: (-35 * math.sin(t * 4 + ph), 0, 0))
        walk.loc(legs[name], lambda t, ph=ph: (0, 0, 0.012 * max(0, math.sin(t * 4 + ph))))

    sleep = Anim("sleep")  # curled up into a spiky ball, breathing slowly
    sleep.rot(body, lambda t: (-22, 0, 0))
    sleep.loc(body, lambda t: (0, -0.01, 0.01))
    sleep.scl(body, lambda t: (1.04 + 0.025 * math.sin(t), 0.85, 1.12 + 0.025 * math.sin(t)))
    sleep.rot(head, lambda t: (-65, 0, 0))
    sleep.loc(head, lambda t: (0, -0.045, -0.03))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for name in legs:
        sleep.loc(legs[name], lambda t, n=name: (0, -0.03 if n[0] == "F" else 0.03, 0.02))
        sleep.scl(legs[name], lambda t: (0.3, 0.3, 0.3))

    animate([idle, walk, sleep])
