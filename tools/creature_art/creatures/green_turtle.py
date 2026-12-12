"""Green sea turtle: a big, gentle sea turtle with a smooth patterned shell and broad flippers."""
import math
from kit import *


def on_shell(name, material, parent, center, radii, u, v, size, lift=0.0):
    a, b, c = radii
    uu, vv = math.radians(u), math.radians(v)
    x, y, z = a * math.sin(uu) * math.cos(vv), b * math.cos(uu) * math.cos(vv), c * math.sin(vv)
    nx, ny, nz = x / a ** 2, y / b ** 2, z / c ** 2
    ln = math.sqrt(nx * nx + ny * ny + nz * nz)
    nx, ny, nz = nx / ln, ny / ln, nz / ln
    tilt = math.degrees(math.acos(max(-1, min(1, nz))))
    yaw = math.degrees(math.atan2(nx, -ny))
    loc = (center[0] + x + nx * lift, center[1] + y + ny * lift, center[2] + z + nz * lift)
    return blob(name, material, parent, loc=loc, size=size, rot=(tilt, 0, yaw), segs=16)


def build():
    shell = mat("gturtle_shell", hexc("#5e4a2e"), rough=0.4)
    plate = mat("gturtle_plate", hexc("#6e5230"), rough=0.4)
    amber = mat("gturtle_amber", hexc("#8f6a36"), rough=0.4)
    under = mat("gturtle_under", hexc("#efe2b0"), rough=0.6)
    skin = mat("gturtle_skin", hexc("#5f7a5c"), rough=0.6)
    pale = mat("gturtle_pale", hexc("#e2e6c8"), rough=0.6)
    beakm = mat("gturtle_beak", hexc("#3e4a3c"), rough=0.5)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.13), root)
    radii = (0.36, 0.46, 0.15)
    blob("shell", shell, body, loc=(0, 0, 0), size=radii)
    blob("plastron", under, body, loc=(0, 0.01, -0.035), size=(0.31, 0.4, 0.09))
    n = 0
    for v, us, sz in ((86, (0,), 0.13), (52, (0, 180, 55, 125, 235, 305), 0.12), (20, tuple(range(15, 360, 30)), 0.07)):
        for u in us:
            on_shell("plate%02d" % n, plate, body, (0, 0, 0), radii, u, v, (sz * 1.15, sz * 1.25, 0.02))
            on_shell("amber%02d" % n, amber, body, (0, 0, 0), radii, u, v, (sz * 0.35, sz * 0.4, 0.01), lift=0.012)
            n += 1
    tail = pivot("Tail", (0, -0.43, -0.03), body)
    cone("tail", skin, tail, r1=0.035, depth=0.08, rot=(100, 0, 0), verts=10)

    head = pivot("Head", (0, 0.42, 0.0), body)
    head.scale = (1.3, 1.3, 1.3)
    cyl("neck", skin, head, loc=(0, -0.06, 0.0), r=0.075, depth=0.12, rot=(-80, 0, 0))
    blob("head", skin, head, loc=(0, 0.1, 0.03), size=(0.095, 0.12, 0.085))
    blob("beak", beakm, head, loc=(0, 0.21, 0.005), size=(0.04, 0.025, 0.03))
    for i, (x, y, z, r) in enumerate(((0, 0.12, 0.11, 0.035), (0.045, 0.06, 0.095, 0.03), (-0.045, 0.06, 0.095, 0.03),
                                      (0.07, 0.12, 0.05, 0.022), (-0.07, 0.12, 0.05, 0.022), (0, 0.04, 0.11, 0.03))):
        blob("hscale%d" % i, pale, head, loc=(x, y, z), size=(r, r, 0.01), segs=12)
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.068 * sx, 0.155, 0.045), r=0.03, look=(0.6 * sx, 1, 0))

    flips = {}
    for name, x, y, ln, w in (("FL", 0.3, 0.26, 0.32, 0.1), ("FR", -0.3, 0.26, 0.32, 0.1),
                              ("BL", 0.24, -0.34, 0.15, 0.07), ("BR", -0.24, -0.34, 0.15, 0.07)):
        sx = 1 if x > 0 else -1
        f = pivot("Flipper_" + name, (x, y, 0.05), root, rot=(0, 0, (-30 if name[0] == "F" else -140) * sx))
        blob("flipper_" + name, skin, f, loc=(ln * 0.9 * sx, 0, -0.02), size=(ln, w, 0.025))
        for k in range(3):
            blob("fscale_%s%d" % (name, k), pale, f, loc=((0.3 + 0.45 * k) * ln * sx, 0.3 * w, -0.0), size=(0.12 * ln, 0.25 * w, 0.006), segs=10)
        flips[name] = f
    band = pivot("Bandage", (0, 0, 0), flips["FL"])
    torus("bandage_wrap", bandage, band, loc=(0.2, 0, -0.02), major=0.085, minor=0.02, rot=(0, 90, 0), scale=(0.5, 1.1, 1))

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.01 * math.sin(t), 1, 1 + 0.02 * math.sin(t)))
    idle.rot(head, lambda t: (6 + 5 * math.sin(t), 0, 18 * math.sin(t)))
    idle.rot(flips["FL"], lambda t: (0, -6 * math.sin(t * 2), 0))
    idle.rot(flips["FR"], lambda t: (0, 6 * math.sin(t * 2), 0))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # beach crawl: both front flippers heave together; also reads as a swim stroke
    walk.loc(body, lambda t: (0, 0.02 * math.sin(t * 2), 0.03 * max(0, math.sin(t * 2))))
    walk.rot(body, lambda t: (-4 * math.sin(t * 2), 0, 0))
    walk.rot(head, lambda t: (6 * math.sin(t * 2 + 1), 0, 0))
    walk.rot(flips["FL"], lambda t: (0, -20 * math.sin(t * 2), -30 * math.cos(t * 2)))
    walk.rot(flips["FR"], lambda t: (0, 20 * math.sin(t * 2), 30 * math.cos(t * 2)))
    walk.rot(flips["BL"], lambda t: (0, 0, 15 * math.sin(t * 2)))
    walk.rot(flips["BR"], lambda t: (0, 0, -15 * math.sin(t * 2)))

    sleep = Anim("sleep")
    sleep.loc(body, lambda t: (0, 0, -0.03))
    sleep.scl(body, lambda t: (1 + 0.008 * math.sin(t), 1, 1 + 0.015 * math.sin(t)))
    sleep.rot(head, lambda t: (-12, 0, 0))
    sleep.loc(head, lambda t: (0, -0.04, -0.03))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    sleep.rot(flips["FL"], lambda t: (0, 0, -20))
    sleep.rot(flips["FR"], lambda t: (0, 0, 20))

    animate([idle, walk, sleep])
