"""Desert tortoise: a slow, high-domed tortoise with chunky plated shell and elephant-like legs."""
import math
from kit import *


def on_shell(name, material, parent, center, radii, u, v, size, lift=0.0):
    """Flattened blob on an ellipsoid surface. u = around (deg, 0 = front), v = up from the rim (deg)."""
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
    shell = mat("dtort_shell", hexc("#5e4426"), rough=0.6)
    plate = mat("dtort_plate", hexc("#8a6232"), rough=0.6)
    centre = mat("dtort_centre", hexc("#c49250"), rough=0.6)
    skin = mat("dtort_skin", hexc("#a68d6c"), rough=0.8)
    scale_m = mat("dtort_scale", hexc("#8a7254"), rough=0.8)
    beakm = mat("dtort_beak", hexc("#4a3d33"), rough=0.5)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.055), root)
    radii = (0.12, 0.15, 0.115)
    blob("shell", shell, body, loc=(0, 0, 0), size=radii)
    blob("rim", plate, body, loc=(0, 0, 0.005), size=(0.125, 0.155, 0.03))
    blob("plastron", centre, body, loc=(0, 0, -0.012), size=(0.11, 0.14, 0.02))
    n = 0
    for v, us, sz in ((88, (0,), 0.05), (55, (0, 180, 60, 120, 240, 300), 0.042), (25, tuple(range(0, 360, 36)), 0.034)):
        for u in us:
            on_shell("plate%02d" % n, plate, body, (0, 0, 0), radii, u, v, (sz, sz, 0.012))
            on_shell("pcentre%02d" % n, centre, body, (0, 0, 0), radii, u, v, (sz * 0.45, sz * 0.45, 0.006), lift=0.008)
            n += 1
    tail = pivot("Tail", (0, -0.14, 0.0), body)
    cone("tail", skin, tail, r1=0.012, depth=0.03, rot=(105, 0, 0), verts=8)

    head = pivot("Head", (0, 0.13, 0.0), body)
    head.scale = (1.3, 1.3, 1.3)
    cyl("neck", skin, head, loc=(0, -0.02, 0.0), r=0.026, depth=0.05, rot=(-75, 0, 0))
    blob("head", skin, head, loc=(0, 0.045, 0.012), size=(0.035, 0.045, 0.032))
    blob("beak", beakm, head, loc=(0, 0.082, 0.0), size=(0.016, 0.01, 0.012))
    blob("headscale", scale_m, head, loc=(0, 0.045, 0.036), size=(0.022, 0.026, 0.01))
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.027 * sx, 0.065, 0.02), r=0.012, look=(0.6 * sx, 1, 0))

    legs = {}
    for name, x, y in (("FL", 0.085, 0.085), ("FR", -0.085, 0.085), ("BL", 0.085, -0.085), ("BR", -0.085, -0.085)):
        leg = pivot("Leg_" + name, (x, y, 0.06), root)
        cyl("limb_" + name, skin, leg, loc=(0, 0, -0.06), r=0.03, depth=0.06, scale=(1, 0.8 if name[0] == "F" else 1, 1))
        blob("foot_" + name, skin, leg, loc=(0, 0.004, -0.055), size=(0.034, 0.032, 0.012))
        for k in range(3):
            blob("lscale_%s%d" % (name, k), scale_m, leg, loc=(0.02 * (k - 1), 0.024, -0.035 + 0.012 * (k % 2)),
                 size=(0.009, 0.006, 0.008), segs=8)
        legs[name] = leg
    band = pivot("Bandage", (0, 0, 0), legs["FL"])
    torus("bandage_wrap", bandage, band, loc=(0, 0, -0.03), major=0.031, minor=0.007, scale=(1, 0.85, 1))

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]

    idle = Anim("idle")
    idle.scl(body, lambda t: (1, 1, 1 + 0.012 * math.sin(t * 2)))
    idle.rot(head, lambda t: (8 + 6 * math.sin(t), 0, 22 * math.sin(t)))
    idle.loc(head, lambda t: (0, 0.01 * math.sin(t * 2), 0))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # slow plod
    walk.loc(body, lambda t: (0, 0, 0.005 * abs(math.sin(t * 2))))
    walk.rot(body, lambda t: (0, 3 * math.sin(t * 2), 3 * math.sin(t * 2)))
    walk.rot(head, lambda t: (4 * math.sin(t * 4), 0, 5 * math.sin(t * 2)))
    for name, ph in (("FL", 0), ("BR", 0), ("FR", math.pi), ("BL", math.pi)):
        walk.rot(legs[name], lambda t, ph=ph: (-25 * math.sin(t * 2 + ph), 0, 0))
        walk.loc(legs[name], lambda t, ph=ph: (0, 0, 0.01 * max(0, math.sin(t * 2 + ph))))

    sleep = Anim("sleep")  # tucked in, shell on the ground
    sleep.loc(body, lambda t: (0, 0, -0.03))
    sleep.scl(body, lambda t: (1, 1, 1 + 0.01 * math.sin(t)))
    sleep.loc(head, lambda t: (0, -0.06, -0.01))
    sleep.rot(head, lambda t: (-10, 0, 0))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for name in legs:
        sleep.loc(legs[name], lambda t, n=name: (-0.01 if n[1] == "L" else 0.01, -0.01 if n[0] == "F" else 0.01, 0.01))
        sleep.scl(legs[name], lambda t: (1, 1, 0.55))

    animate([idle, walk, sleep])
