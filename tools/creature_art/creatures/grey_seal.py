"""Grey seal pup: a chubby silver-grey pup with dark speckles, huge dark eyes,
a whiskery muzzle, front flippers and a pair of tail flippers. Galumphs along
on its belly."""
import math
from kit import *


def build():
    grey = mat("seal_grey", hexc("#7d838f"), rough=0.45)
    belly = mat("seal_belly", hexc("#bfc3ca"), rough=0.6)
    speck = mat("seal_speck", hexc("#3c404a"), rough=0.5)
    dark = mat("seal_dark", hexc("#5a5f6a"), rough=0.45)
    nose = mat("seal_nose", hexc("#24222a"), rough=0.3)
    whisk = mat("seal_whisker", hexc("#f6f4ee"), rough=0.6)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.16), root)
    blob("torso", grey, body, loc=(0, 0, 0), size=(0.17, 0.3, 0.16))
    blob("belly", belly, body, loc=(0, 0.02, -0.05), size=(0.15, 0.27, 0.115))
    specks = ((0.09, 0.12, 0.1), (-0.07, 0.05, 0.13), (0.03, -0.08, 0.15), (-0.12, -0.12, 0.07), (0.13, -0.03, 0.07),
              (-0.03, 0.15, 0.12), (0.08, -0.18, 0.09), (-0.09, -0.2, 0.06), (0.0, -0.02, 0.16), (0.12, 0.1, 0.04))
    for i, (x, y, z) in enumerate(specks):
        blob("speck%d" % i, speck, body, loc=(x, y, z), size=(0.022, 0.026, 0.016), segs=10)

    hind = pivot("Hind", (0, -0.27, -0.06), body)
    blob("hind", grey, hind, loc=(0, -0.06, 0.0), size=(0.09, 0.11, 0.07))
    for side, sx in SIDES:
        f = pivot("Flipper_B" + side, (0.03 * sx, -0.15, -0.02), hind, rot=(0, 0, 18 * sx))
        cone("flipper_b_" + side, dark, f, r1=0.05, r2=0.06, depth=0.1, rot=(95, 0, 0), scale=(1, 0.25, 1), verts=10)

    head = pivot("Head", (0, 0.25, 0.1), body)
    blob("head", grey, head, size=(0.13, 0.12, 0.115))
    snout = pivot("Snout", (0, 0.1, -0.025), head)
    blob("muzzle", belly, snout, loc=(0, 0.0, 0), size=(0.075, 0.055, 0.05))
    blob("nose", nose, snout, loc=(0, 0.05, 0.02), size=(0.024, 0.012, 0.014))
    for side, sx in SIDES:
        blob("pad_" + side, belly, snout, loc=(0.03 * sx, 0.035, -0.005), size=(0.03, 0.025, 0.025))
        for j in range(3):
            blob("whisk%d_" % j + side, whisk, snout, loc=(0.062 * sx, 0.04, -0.0 - 0.012 * j), size=(0.035, 0.0025, 0.0025),
                 rot=(0, (j - 1) * 12 * sx, -15 * sx), segs=8)
        eye("Eye_" + side, head, (0.062 * sx, 0.085, 0.035), r=0.04, look=(0.4 * sx, 1, 0))

    flippers = []
    for side, sx in SIDES:
        f = pivot("Flipper_F" + side, (0.13 * sx, 0.13, -0.08), body, rot=(0, 0, -30 * sx))
        blob("flipper_f_" + side, dark, f, loc=(0.03 * sx, -0.04, -0.03), size=(0.04, 0.07, 0.016), rot=(10, -30 * sx, 0))
        flippers.append(f)
    band = pivot("Bandage", (0, 0, 0), flippers[0])
    torus("bandage_wrap", bandage, band, loc=(0.03, -0.035, -0.03), major=0.03, minor=0.009, rot=(80, -30, 0), scale=(1.4, 0.75, 1))

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    fl, fr = flippers
    bl = bpy.data.objects["Flipper_BL"]
    br = bpy.data.objects["Flipper_BR"]

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t), 1, 1 + 0.03 * math.sin(t)))
    idle.rot(head, lambda t: (-8 + 8 * math.sin(t), 0, 22 * math.sin(t) ** 3))
    idle.rot(hind, lambda t: (-10 + 12 * max(0, math.sin(t * 2)), 0, 0))  # tail flippers lift and wave
    idle.rot(bl, lambda t: (0, 15 * math.sin(t * 4), 0))
    idle.rot(br, lambda t: (0, -15 * math.sin(t * 4), 0))
    idle.rot(fl, lambda t: (0, 0, 10 * math.sin(t * 2)))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # galumphing caterpillar wave
    walk.rot(body, lambda t: (6 * math.sin(t * 2), 0, 0))
    walk.loc(body, lambda t: (0, 0.02 * math.sin(t * 2), 0.02 * max(0, math.sin(t * 2))))
    walk.scl(body, lambda t: (1, 1 + 0.05 * math.sin(t * 2 + 1.5), 1 - 0.03 * math.sin(t * 2 + 1.5)))
    walk.rot(head, lambda t: (-8 * math.sin(t * 2), 0, 0))
    walk.rot(hind, lambda t: (-15 * math.sin(t * 2 - 1.2), 0, 0))
    walk.rot(fl, lambda t: (-30 * math.sin(t * 2), 0, 0))
    walk.rot(fr, lambda t: (-30 * math.sin(t * 2), 0, 0))

    sleep = Anim("sleep")  # flopped on its side, flipper on tummy
    sleep.rot(body, lambda t: (0, -35, 0))
    sleep.loc(body, lambda t: (0.03, 0, -0.03))
    sleep.scl(body, lambda t: (1 + 0.03 * math.sin(t), 1, 1 + 0.03 * math.sin(t)))
    sleep.rot(head, lambda t: (-12, 15, 0))
    sleep.rot(fr, lambda t: (0, 0, 50))
    sleep.rot(hind, lambda t: (8, 0, 10))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))

    animate([idle, walk, sleep])
