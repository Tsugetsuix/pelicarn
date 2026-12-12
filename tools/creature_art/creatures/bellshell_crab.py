"""Bellshell crab (invented): a shy little coral-red shore crab that wears an
old brass ship's bell as its shell. Eyes on stalks peek out under the rim,
two cream-tipped claws in front, and the bell gives a little ring when it's startled."""
import math
from kit import *


def build():
    brass = mat("bellshell_brass", hexc("#e2b04e"), rough=0.35, metal=0.6)
    verdigris = mat("bellshell_verdigris", hexc("#5aa890"), rough=0.7, metal=0.1)
    shell = mat("bellshell_red", hexc("#e8603c"), rough=0.5)
    pale = mat("bellshell_pale", hexc("#f6d6b4"), rough=0.6)
    dark = mat("bellshell_dark", hexc("#b23e26"), rough=0.5)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.035), root)
    blob("carapace", shell, body, loc=(0, 0.01, 0.0), size=(0.055, 0.045, 0.025))
    blob("underside", pale, body, loc=(0, 0.012, -0.012), size=(0.045, 0.038, 0.014))

    # The bell it lives in, worn like a dome over its back.
    bell = pivot("Bell", (0, -0.01, 0.01), body, rot=(-12, 0, 0))
    cone("bell_skirt", brass, bell, loc=(0, 0, -0.005), r1=0.068, r2=0.048, depth=0.06, verts=24)
    blob("bell_dome", brass, bell, loc=(0, 0, 0.055), size=(0.048, 0.048, 0.035), segs=24)
    torus("bell_lip", brass, bell, loc=(0, 0, -0.004), major=0.066, minor=0.007)
    torus("bell_band", brass, bell, loc=(0, 0, 0.04), major=0.051, minor=0.004)
    torus("bell_crown", brass, bell, loc=(0, 0, 0.096), major=0.014, minor=0.005, rot=(90, 0, 0))
    for i, (a, z) in enumerate(((40, 0.02), (160, 0.06), (250, 0.01))):  # sea-worn patches
        r = 0.06 if z < 0.03 else 0.04
        blob("verdigris%d" % i, verdigris, bell, loc=(math.cos(math.radians(a)) * r, math.sin(math.radians(a)) * r, z),
             size=(0.013, 0.013, 0.006), segs=10)

    head = pivot("Head", (0, 0.045, 0.005), body)
    blob("mouth", dark, head, loc=(0, 0.003, -0.006), size=(0.016, 0.006, 0.006), segs=10)
    stalks = []
    for side, sx in SIDES:
        st = pivot("Stalk_" + side, (0.017 * sx, 0.0, 0.0), head, rot=(-15, 0, 0))
        cyl("stalk_" + side, shell, st, r=0.0045, depth=0.03, verts=8)
        blob("eye_bump_" + side, shell, st, loc=(0, 0, 0.032), size=(0.012, 0.012, 0.012), segs=12)
        eye("Eye_" + side, st, (0, 0.006, 0.034), r=0.0105, look=(0.3 * sx, 1, 0.2))
        stalks.append(st)

    claws, pincers = [], []
    for side, sx in SIDES:
        c = pivot("Claw_" + side, (0.035 * sx, 0.045, -0.002), body, rot=(0, 0, -25 * sx))
        cyl("claw_arm_" + side, shell, c, r=0.007, depth=0.03, rot=(-80, 0, 0), verts=8)
        blob("claw_hand_" + side, shell, c, loc=(0, 0.04, 0.004), size=(0.018, 0.022, 0.014))
        cone("claw_fixed_" + side, pale, c, loc=(0, 0.056, 0.0), r1=0.008, depth=0.022, rot=(-90, 0, 0), scale=(1, 0.7, 1), verts=8)
        p = pivot("Pincer_" + side, (0, 0.052, 0.008), c)
        cone("claw_finger_" + side, pale, p, r1=0.007, depth=0.024, rot=(-80, 0, 0), scale=(1, 0.7, 1), verts=8)
        claws.append(c)
        pincers.append(p)
    band = pivot("Bandage", (0, 0, 0), claws[0])
    torus("bandage_wrap", bandage, band, loc=(0, 0.018, 0.002), major=0.0095, minor=0.0035, rot=(-80, 0, 0))

    legs = []
    for side, sx in SIDES:
        for i, y in enumerate((0.022, 0.0, -0.022)):
            lg = pivot("Leg_%s%d" % (side, i), (0.045 * sx, y, 0.0), body, rot=(0, 0, (30 - i * 38) * sx))
            cyl("leg_up_%s%d" % (side, i), shell, lg, r=0.0065, depth=0.05, rot=(0, 70 * sx, 0), verts=8)
            blob("knee_%s%d" % (side, i), shell, lg, loc=(0.047 * sx, 0, 0.017), size=(0.008, 0.008, 0.008), segs=10)
            cone("leg_tip_%s%d" % (side, i), dark, lg, loc=(0.047 * sx, 0, 0.017), r1=0.0065, depth=0.05,
                 rot=(0, 150 * sx, 0), verts=8)
            legs.append((lg, i, sx))

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    cl, cr = claws
    pl, pr = pincers
    sl, sr = stalks

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t * 2), 1, 1 + 0.02 * math.sin(t * 2)))
    idle.rot(sl, lambda t: (8 * math.sin(t * 2), 12 * math.sin(t), 0))
    idle.rot(sr, lambda t: (8 * math.sin(t * 2 + 1), 12 * math.sin(t), 0))
    idle.rot(pl, lambda t: (-25 * max(0, math.sin(t * 4)), 0, 0))  # snip snip
    idle.rot(pr, lambda t: (-25 * max(0, math.sin(t * 4 + 2)), 0, 0))
    idle.rot(cl, lambda t: (8 * math.sin(t * 2), 0, 0))
    idle.rot(cr, lambda t: (-8 * math.sin(t * 2), 0, 0))
    # a little startled ring of the bell, once per loop
    idle.rot(bell, lambda t: (0, 10 * math.sin(t * 12) * max(0, math.sin(t)) ** 8, 0))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # busy scuttle with a jingling bell
    walk.loc(body, lambda t: (0.008 * math.sin(t * 2), 0, 0.004 * abs(math.sin(t * 8))))
    walk.rot(body, lambda t: (0, 4 * math.sin(t * 4), 6 * math.sin(t * 2)))
    walk.rot(bell, lambda t: (0, 6 * math.sin(t * 8), 0))
    for lg, i, sx in legs:
        ph = (i % 2) * math.pi + (0 if sx > 0 else math.pi / 2)
        walk.rot(lg, lambda t, ph=ph: (0, 18 * max(0, math.sin(t * 8 + ph)) * 1, 22 * math.sin(t * 8 + ph)))
    walk.rot(cl, lambda t: (10 * math.sin(t * 4), 0, 0))
    walk.rot(cr, lambda t: (-10 * math.sin(t * 4), 0, 0))
    walk.rot(sl, lambda t: (6 * math.sin(t * 8), 0, 0))
    walk.rot(sr, lambda t: (6 * math.sin(t * 8 + 1), 0, 0))

    sleep = Anim("sleep")  # pulled right in under its bell
    sleep.loc(body, lambda t: (0, 0, -0.018))
    sleep.scl(body, lambda t: (1 + 0.02 * math.sin(t), 1, 1 + 0.02 * math.sin(t)))
    sleep.rot(bell, lambda t: (12, 0, 0))
    sleep.loc(head, lambda t: (0, -0.01, -0.004))
    sleep.rot(sl, lambda t: (-80, 0, 0))
    sleep.rot(sr, lambda t: (-80, 0, 0))
    sleep.rot(cl, lambda t: (0, 0, 35))
    sleep.rot(cr, lambda t: (0, 0, -35))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for lg, i, sx in legs:
        sleep.rot(lg, lambda t, sx=sx: (0, 25 * sx, 0))

    animate([idle, walk, sleep])
