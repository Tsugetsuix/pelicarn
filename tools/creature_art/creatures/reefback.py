"""Reefback (invented, legendary): a turtle as big as a boat with a living coral reef growing on its shell."""
import math
from kit import *


def on_shell(radii, u, v, lift=0.0):
    """Point and outward rotation on the shell ellipsoid. u = around (deg, 0 = front), v = up from the rim (deg)."""
    a, b, c = radii
    uu, vv = math.radians(u), math.radians(v)
    x, y, z = a * math.sin(uu) * math.cos(vv), b * math.cos(uu) * math.cos(vv), c * math.sin(vv)
    nx, ny, nz = x / a ** 2, y / b ** 2, z / c ** 2
    ln = math.sqrt(nx * nx + ny * ny + nz * nz)
    nx, ny, nz = nx / ln, ny / ln, nz / ln
    tilt = math.degrees(math.acos(max(-1, min(1, nz))))
    yaw = math.degrees(math.atan2(nx, -ny))
    return (x + nx * lift, y + ny * lift, z + nz * lift), (tilt, 0, yaw)


def build():
    shell = mat("reef_shell", hexc("#3f6e6a"), rough=0.5)
    plate = mat("reef_plate", hexc("#558a7e"), rough=0.5)
    under = mat("reef_under", hexc("#e6d7a6"), rough=0.6)
    skin = mat("reef_skin", hexc("#6f8f7a"), rough=0.6)
    pale = mat("reef_pale", hexc("#d8e2c4"), rough=0.6)
    beakm = mat("reef_beak", hexc("#3a4a40"), rough=0.5)
    barn = mat("reef_barnacle", hexc("#efe8d6"), rough=0.7)
    pink = mat("reef_pink", hexc("#ff6f9a"), rough=0.5)
    coralo = mat("reef_orange", hexc("#ff8a3a"), rough=0.5)
    purple = mat("reef_purple", hexc("#9a5ae0"), rough=0.5)
    yellow = mat("reef_yellow", hexc("#ffd23a"), rough=0.5)
    weed = mat("reef_weed", hexc("#3fb85a"), rough=0.6)
    sand = mat("reef_sand", hexc("#f2e2b0"), rough=0.8)
    glow = mat("reef_glow", hexc("#7af0ff"), rough=0.3, emit=1.5)
    chain = mat("reef_chain", hexc("#5a4436"), rough=0.5, metal=0.6)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.55), root)
    radii = (1.5, 1.95, 0.75)
    blob("shell", shell, body, size=radii)
    blob("plastron", under, body, loc=(0, 0.05, -0.15), size=(1.3, 1.7, 0.42))
    for i, (u, v) in enumerate(((0, 30), (180, 30), (60, 25), (120, 25), (240, 25), (300, 25), (90, 10), (270, 10))):
        loc, rot = on_shell(radii, u, v)
        blob("plate%d" % i, plate, body, loc=loc, size=(0.38, 0.42, 0.05), rot=rot, segs=16)
    for i, (u, v) in enumerate(((20, 12), (200, 18), (140, 8), (320, 15), (75, 40), (260, 45))):
        loc, rot = on_shell(radii, u, v)
        blob("barnacle%d" % i, barn, body, loc=loc, size=(0.07, 0.07, 0.05), rot=rot, segs=10)

    reef = pivot("Reef", (0, 0, 0.0), body)
    sway = []

    def at(u, v, sink=0.04):
        loc, _ = on_shell(radii, u, v)
        return (loc[0], loc[1], loc[2] - sink)

    for i, (u, v) in enumerate(((30, 70), (200, 62), (120, 55), (300, 50))):
        loc, rot = on_shell(radii, u, v)
        blob("sand%d" % i, sand, reef, loc=loc, size=(0.55, 0.6, 0.06), rot=rot, segs=20)

    def branch_coral(name, m, base, h, k):
        p = pivot(name, base, reef)
        cyl(name + "_trunk", m, p, r=0.1, depth=h, verts=10)
        for j in range(k):
            a = j * 360 / k
            cyl("%s_b%d" % (name, j), m, p, loc=(0, 0, h * 0.45), r=0.07, depth=h * 0.6, rot=(38, 0, a), verts=8)
            d = h * 0.6
            blob("%s_t%d" % (name, j), m, p, loc=(d * math.sin(math.radians(38)) * math.sin(math.radians(a)),
                                                   -d * math.sin(math.radians(38)) * math.cos(math.radians(a)),
                                                   h * 0.45 + d * math.cos(math.radians(38))), size=(0.09, 0.09, 0.09), segs=10)
        blob(name + "_top", m, p, loc=(0, 0, h), size=(0.11, 0.11, 0.11), segs=10)
        sway.append(p)

    def brain_coral(name, m, base, r):
        p = pivot(name, base, reef)
        blob(name, m, p, size=(r, r, r * 0.7), segs=16)
        torus(name + "_ridge", m, p, loc=(0, 0, r * 0.35), major=r * 0.6, minor=r * 0.12)
        torus(name + "_ridge2", m, p, loc=(0, 0, r * 0.55), major=r * 0.3, minor=r * 0.1)

    def fan(name, m, base, h, a):
        p = pivot(name, base, reef, rot=(0, 0, a))
        blob(name, m, p, loc=(0, 0, h * 0.6), size=(0.05, h * 0.55, h * 0.5), segs=16)
        cyl(name + "_stem", m, p, r=0.05, depth=h * 0.3, verts=8)
        sway.append(p)

    def seaweed(name, base, h):
        p = pivot(name, base, reef)
        for j in range(3):
            cone("%s_%d" % (name, j), weed, p, loc=(0.1 * (j - 1), 0.05 * j, 0), r1=0.08, depth=h * (0.8 + 0.2 * j),
                 rot=(8 * (j - 1), 10 * (1 - j), 0), verts=6)
        sway.append(p)

    def star(name, m, u, v, r, a):
        loc, rot = on_shell(radii, u, v, lift=0.02)
        p = pivot(name, loc, reef, rot=rot)
        blob(name + "_c", m, p, size=(r * 0.35, r * 0.35, r * 0.15), segs=10)
        for j in range(5):
            cone("%s_%d" % (name, j), m, p, r1=r * 0.22, depth=r, rot=(90, 0, j * 72 + a), verts=6, scale=(1, 0.5, 1))

    branch_coral("Coral_pink", pink, at(40, 72), 0.9, 4)
    branch_coral("Coral_orange", coralo, at(215, 60), 0.75, 3)
    branch_coral("Coral_purple", purple, at(150, 48), 0.6, 3)
    brain_coral("Brain_yellow", yellow, at(330, 62), 0.34)
    brain_coral("Brain_pink", pink, at(100, 45), 0.26)
    brain_coral("Brain_orange", coralo, at(260, 42), 0.24)
    fan("Fan_purple", purple, at(300, 80), 1.0, 20)
    fan("Fan_orange", coralo, at(20, 45), 0.6, -30)
    seaweed("Weed_a", at(180, 40), 0.9)
    seaweed("Weed_b", at(70, 35), 0.7)
    seaweed("Weed_c", at(290, 32), 0.7)
    star("Star_a", coralo, 0, 55, 0.25, 15)
    star("Star_b", yellow, 235, 25, 0.2, 40)
    for i, (u, v) in enumerate(((120, 70), (250, 75), (10, 30))):
        loc, _ = on_shell(radii, u, v, lift=0.03)
        blob("pearl%d" % i, glow, reef, loc=loc, size=(0.07, 0.07, 0.07), segs=10)

    tail = pivot("Tail", (0, -1.9, -0.1), body)
    cone("tail", skin, tail, r1=0.15, depth=0.35, rot=(100, 0, 0), verts=10)

    head = pivot("Head", (0, 1.85, -0.05), body)
    head.scale = (1.25, 1.25, 1.25)
    cyl("neck", skin, head, loc=(0, -0.25, 0.0), r=0.32, depth=0.5, rot=(-80, 0, 0))
    blob("head", skin, head, loc=(0, 0.42, 0.12), size=(0.42, 0.5, 0.38))
    blob("beak", beakm, head, loc=(0, 0.86, 0.02), size=(0.17, 0.1, 0.12))
    for i, (x, y, z, r) in enumerate(((0, 0.5, 0.48, 0.13), (0.2, 0.25, 0.42, 0.11), (-0.2, 0.25, 0.42, 0.11),
                                      (0.3, 0.5, 0.25, 0.08), (-0.3, 0.5, 0.25, 0.08), (0, 0.18, 0.47, 0.12))):
        blob("hscale%d" % i, pale, head, loc=(x, y, z), size=(r, r, 0.035), segs=12)
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.3 * sx, 0.66, 0.22), r=0.12, look=(0.6 * sx, 1, 0))
        blob("brow_" + side, skin, head, loc=(0.28 * sx, 0.62, 0.35), size=(0.14, 0.1, 0.05), rot=(0, 15 * sx, 0))

    flips = {}
    for name, x, y, ln, w in (("FL", 1.25, 1.1, 1.05, 0.36), ("FR", -1.25, 1.1, 1.05, 0.36),
                              ("BL", 1.0, -1.45, 0.6, 0.28), ("BR", -1.0, -1.45, 0.6, 0.28)):
        sx = 1 if x > 0 else -1
        f = pivot("Flipper_" + name, (x, y, 0.22), root, rot=(0, 0, (-30 if name[0] == "F" else -140) * sx))
        blob("flipper_" + name, skin, f, loc=(ln * 0.85 * sx, 0, -0.05), size=(ln, w, 0.09))
        for k in range(3):
            blob("fscale_%s%d" % (name, k), pale, f, loc=((0.3 + 0.45 * k) * ln * sx, 0.3 * w, 0.03), size=(0.1 * ln, 0.22 * w, 0.02), segs=10)
        flips[name] = f
    band = pivot("Bandage", (0, 0, 0), flips["FL"])
    torus("bandage_wrap", bandage, band, loc=(0.55, 0, -0.05), major=0.3, minor=0.07, rot=(0, 90, 0), scale=(0.4, 1.15, 1))
    torus("chain_link", chain, band, loc=(0.7, 0.15, -0.12), major=0.12, minor=0.035, rot=(90, 0, 20), scale=(1, 1.5, 1))

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]

    idle = Anim("idle")  # slow, huge breaths; the reef stirs
    idle.scl(body, lambda t: (1 + 0.008 * math.sin(t), 1, 1 + 0.015 * math.sin(t)))
    idle.rot(head, lambda t: (5 + 4 * math.sin(t), 0, 14 * math.sin(t)))
    idle.rot(flips["FL"], lambda t: (0, -4 * math.sin(t * 2), 0))
    idle.rot(flips["FR"], lambda t: (0, 4 * math.sin(t * 2), 0))
    for i, p in enumerate(sway):
        idle.rot(p, lambda t, i=i: (6 * math.sin(t * 2 + i), 6 * math.cos(t * 2 + i * 1.7), 0))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # a slow, gliding swim stroke
    walk.loc(body, lambda t: (0, 0, 0.12 + 0.06 * math.sin(t)))
    walk.rot(body, lambda t: (-3 * math.sin(t), 2 * math.sin(t), 0))
    walk.rot(head, lambda t: (4 * math.sin(t + 1), 0, 0))
    walk.rot(flips["FL"], lambda t: (0, -25 * math.sin(t), -25 * math.cos(t)))
    walk.rot(flips["FR"], lambda t: (0, 25 * math.sin(t), 25 * math.cos(t)))
    walk.rot(flips["BL"], lambda t: (0, 0, 12 * math.sin(t)))
    walk.rot(flips["BR"], lambda t: (0, 0, -12 * math.sin(t)))
    walk.loc(flips["FL"], lambda t: (0, 0, 0.12 + 0.06 * math.sin(t)))
    walk.loc(flips["FR"], lambda t: (0, 0, 0.12 + 0.06 * math.sin(t)))
    walk.loc(flips["BL"], lambda t: (0, 0, 0.12 + 0.06 * math.sin(t)))
    walk.loc(flips["BR"], lambda t: (0, 0, 0.12 + 0.06 * math.sin(t)))
    for i, p in enumerate(sway):
        walk.rot(p, lambda t, i=i: (-10 + 5 * math.sin(t * 2 + i), 0, 0))

    sleep = Anim("sleep")
    sleep.loc(body, lambda t: (0, 0, -0.1))
    sleep.scl(body, lambda t: (1 + 0.006 * math.sin(t), 1, 1 + 0.012 * math.sin(t)))
    sleep.rot(head, lambda t: (-12, 0, 0))
    sleep.loc(head, lambda t: (0, -0.25, -0.12))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    sleep.rot(flips["FL"], lambda t: (0, 0, -15))
    sleep.rot(flips["FR"], lambda t: (0, 0, 15))
    for i, p in enumerate(sway):
        sleep.rot(p, lambda t, i=i: (3 * math.sin(t + i), 0, 0))

    animate([idle, walk, sleep])
