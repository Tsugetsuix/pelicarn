"""Caribbean hermit crab: red-orange land crab with one big purple claw, tucked into a borrowed spiral shell."""
import math
from kit import *


def build():
    shellm = mat("hcrab_shell", hexc("#f5c79a"), rough=0.45)
    stripe = mat("hcrab_stripe", hexc("#c9603a"), rough=0.45)
    inner = mat("hcrab_inner", hexc("#f7a6a0"), rough=0.4)
    red = mat("hcrab_red", hexc("#e2502a"), rough=0.5)
    purple = mat("hcrab_purple", hexc("#7a3fc8"), rough=0.4)
    dark = mat("hcrab_dark", hexc("#3a2030"), rough=0.5)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.04), root)

    shell = pivot("Shell", (0, -0.02, 0.01), body)
    blob("whorl1", shellm, shell, loc=(0, -0.005, 0.0), size=(0.045, 0.05, 0.042))
    blob("whorl2", shellm, shell, loc=(0.008, -0.04, 0.028), size=(0.032, 0.034, 0.03))
    blob("whorl3", shellm, shell, loc=(0.013, -0.06, 0.05), size=(0.02, 0.021, 0.02))
    cone("spire", shellm, shell, loc=(0.015, -0.068, 0.062), r1=0.012, depth=0.022, rot=(25, 0, 0), verts=10)
    torus("band1", stripe, shell, loc=(0, -0.01, 0.0), major=0.042, minor=0.0045, rot=(70, 0, 0), scale=(1.05, 1.1, 1))
    torus("band2", stripe, shell, loc=(0.008, -0.04, 0.028), major=0.03, minor=0.004, rot=(60, 0, 0))
    torus("band3", stripe, shell, loc=(0.013, -0.06, 0.05), major=0.019, minor=0.003, rot=(50, 0, 0))
    blob("mouth", inner, shell, loc=(0, 0.035, -0.002), size=(0.032, 0.012, 0.032))

    front = pivot("Front", (0, 0.035, 0.0), body)
    blob("thorax", red, front, loc=(0, 0.0, 0.0), size=(0.028, 0.024, 0.022))
    head = pivot("Head", (0, 0.015, 0.012), front)
    stalks = []
    for side, sx in SIDES:
        s = pivot("Stalk_" + side, (0.01 * sx, 0.0, 0.004), head, rot=(-15, 12 * sx, 0))
        cyl("stalk_" + side, red, s, r=0.0035, depth=0.03, verts=8)
        eye("Eye_" + side, s, (0, 0.002, 0.034), r=0.0085, look=(0.4 * sx, 1, 0))
        cyl("antenna_" + side, red, head, loc=(0.004 * sx, 0.01, 0.0), r=0.0012, depth=0.05, rot=(-55, 25 * sx, 0), verts=4)
        stalks.append(s)

    claws = {}
    # Big purple claw on the left, small one on the right.
    for side, sx, k in (("L", 1, 1.0), ("R", -1, 0.6)):
        c = pivot("Claw_" + side, (0.02 * sx, 0.012, -0.006), front, rot=(0, 0, -20 * sx))
        cyl("arm_" + side, red, c, r=0.006 * k + 0.002, depth=0.025, rot=(-80, 0, 0))
        blob("palm_" + side, purple, c, loc=(0.0, 0.03 * k + 0.008, 0.002), size=(0.022 * k, 0.022 * k, 0.017 * k))
        cone("finger_" + side, purple, c, loc=(0.004 * sx, 0.045 * k + 0.008, 0.0), r1=0.009 * k, depth=0.02 * k, rot=(-90, 0, 10 * sx), verts=8)
        for d in range(3):
            blob("bump_%s%d" % (side, d), dark, c, loc=(0.012 * k * sx, 0.024 * k + 0.008 * d * k, 0.012 * k), size=(0.003, 0.003, 0.003), segs=8)
        claws[side] = c

    legs = {}
    for side, sx in SIDES:
        for i, y in enumerate((0.0, -0.016)):
            name = "%s%d" % (side, i)
            l = pivot("Leg_" + name, (0.022 * sx, y, -0.002), front, rot=(0, 0, (-25 + 35 * i) * sx))
            cyl("upper_" + name, red, l, r=0.0045, depth=0.035, rot=(0, 70 * sx, 0), verts=8)
            cyl("lower_" + name, red, l, loc=(0.033 * sx, 0, 0.012), r=0.0038, depth=0.042, rot=(0, 160 * sx, 0), verts=8)
            cone("tip_" + name, dark, l, loc=(0.047 * sx, 0, -0.027), r1=0.0035, depth=0.012, rot=(0, 160 * sx, 0), verts=6)
            legs[name] = l
    band = pivot("Bandage", (0, 0, 0), legs["R0"])
    torus("bandage_wrap", bandage, band, loc=(-0.037, 0, 0.0), major=0.0065, minor=0.0035, rot=(0, -70, 0))

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]

    idle = Anim("idle")
    idle.scl(body, lambda t: (1, 1, 1 + 0.02 * math.sin(t * 2)))
    idle.rot(stalks[0], lambda t: (8 * math.sin(t * 2), 0, 15 * math.sin(t)))
    idle.rot(stalks[1], lambda t: (8 * math.sin(t * 2 + 1), 0, 15 * math.sin(t + 0.5)))
    idle.rot(claws["R"], lambda t: (12 * max(0, math.sin(t * 4)), 0, 0))  # little claw picks at food
    idle.rot(claws["L"], lambda t: (4 * math.sin(t * 2), 0, 0))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # quick scuttle, shell rocking
    walk.loc(body, lambda t: (0, 0, 0.003 * abs(math.sin(t * 6))))
    walk.rot(shell, lambda t: (0, 6 * math.sin(t * 3), 3 * math.sin(t * 3)))
    walk.rot(front, lambda t: (0, 0, 4 * math.sin(t * 3)))
    for name, l in legs.items():
        ph = (0 if name in ("L0", "R1") else math.pi)
        walk.rot(l, lambda t, ph=ph: (0, 0, 25 * math.sin(t * 6 + ph)))
        walk.loc(l, lambda t, ph=ph: (0, 0, 0.004 * max(0, math.sin(t * 6 + ph))))

    sleep = Anim("sleep")  # pulled back into the shell, big claw closing the door
    sleep.loc(body, lambda t: (0, 0, -0.012))
    sleep.scl(shell, lambda t: (1, 1, 1 + 0.015 * math.sin(t)))
    sleep.loc(front, lambda t: (0, -0.02, -0.005))
    sleep.scl(front, lambda t: (0.85, 0.85, 0.85))
    for s in stalks:
        sleep.rot(s, lambda t: (35, 0, 0))
    sleep.rot(claws["L"], lambda t: (0, 0, -25))
    sleep.loc(claws["L"], lambda t: (-0.015, 0.0, 0.004))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for l in legs.values():
        sleep.scl(l, lambda t: (0.7, 0.7, 0.7))

    animate([idle, walk, sleep])
