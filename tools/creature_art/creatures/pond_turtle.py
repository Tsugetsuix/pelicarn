"""European pond turtle: a small dark turtle freckled with yellow dots."""
import math
from kit import *


def on_shell(name, material, parent, center, radii, u, v, size):
    """Put a flattened blob on an ellipsoid surface. u = around (deg, 0 = front), v = up from the rim (deg)."""
    a, b, c = radii
    uu, vv = math.radians(u), math.radians(v)
    x, y, z = a * math.sin(uu) * math.cos(vv), b * math.cos(uu) * math.cos(vv), c * math.sin(vv)
    nx, ny, nz = x / a ** 2, y / b ** 2, z / c ** 2
    ln = math.sqrt(nx * nx + ny * ny + nz * nz)
    nx, ny, nz = nx / ln, ny / ln, nz / ln
    tilt = math.degrees(math.acos(max(-1, min(1, nz))))
    yaw = math.degrees(math.atan2(nx, -ny))
    return blob(name, material, parent, loc=(center[0] + x, center[1] + y, center[2] + z), size=size, rot=(tilt, 0, yaw), segs=12)


def build():
    shell = mat("pturtle_shell", hexc("#2f3a2e"), rough=0.45)
    skin = mat("pturtle_skin", hexc("#353b33"), rough=0.6)
    dot = mat("pturtle_dot", hexc("#f2cf3a"), rough=0.5)
    under = mat("pturtle_under", hexc("#d8b65a"), rough=0.6)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.035), root)
    radii = (0.075, 0.095, 0.05)
    blob("shell", shell, body, loc=(0, 0, 0), size=radii)
    blob("plastron", under, body, loc=(0, 0, -0.008), size=(0.07, 0.088, 0.018))
    for i in range(26):
        u = i * 137.5
        v = 10 + 68 * ((i * 0.7549 + 0.3) % 1.0)
        on_shell("freckle%02d" % i, dot, body, (0, 0, 0), radii, u, v, (0.005, 0.005, 0.0025))
    tail = pivot("Tail", (0, -0.085, -0.005), body)
    cone("tail", skin, tail, r1=0.01, depth=0.035, rot=(100, 0, 0), verts=8)

    head = pivot("Head", (0, 0.085, 0.0), body)
    cyl("neck", skin, head, loc=(0, -0.01, 0), r=0.018, depth=0.035, rot=(-80, 0, 0))
    blob("head", skin, head, loc=(0, 0.035, 0.008), size=(0.028, 0.034, 0.025))
    for i, (x, y, z) in enumerate(((0.012, 0.045, 0.024), (-0.012, 0.045, 0.024), (0, 0.032, 0.029), (0.02, 0.025, 0.018),
                                   (-0.02, 0.025, 0.018), (0.006, 0.055, 0.02), (-0.006, 0.055, 0.02))):
        blob("hdot%d" % i, dot, head, loc=(x, y, z), size=(0.004, 0.004, 0.003), segs=10)
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.019 * sx, 0.05, 0.014), r=0.01, look=(0.6 * sx, 1, 0))

    legs = {}
    for name, x, y in (("FL", 0.06, 0.055), ("FR", -0.06, 0.055), ("BL", 0.06, -0.055), ("BR", -0.06, -0.055)):
        leg = pivot("Leg_" + name, (x, y, 0.025), root)
        sx = 1 if x > 0 else -1
        blob("leg_" + name, skin, leg, loc=(0.012 * sx, 0.006, -0.014), size=(0.018, 0.02, 0.012), rot=(0, 0, 20 * sx))
        for k in range(3):
            blob("dotl_%s%d" % (name, k), dot, leg, loc=(0.016 * sx + 0.006 * k * sx, 0.0 + 0.008 * k, -0.004), size=(0.0035, 0.0035, 0.0025), segs=8)
        legs[name] = leg
    band = pivot("Bandage", (0, 0, 0), legs["FL"])
    torus("bandage_wrap", bandage, band, loc=(0.016, 0.006, -0.013), major=0.013, minor=0.005, rot=(0, 90, 0))

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]

    idle = Anim("idle")
    idle.scl(body, lambda t: (1, 1, 1 + 0.02 * math.sin(t * 2)))
    idle.rot(head, lambda t: (8 + 6 * math.sin(t), 0, 25 * math.sin(t)))
    idle.loc(head, lambda t: (0, 0.008 * math.sin(t * 2), 0))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # slow paddling plod
    walk.loc(body, lambda t: (0, 0, 0.004 * abs(math.sin(t * 2))))
    walk.rot(body, lambda t: (0, 3 * math.sin(t * 2), 4 * math.sin(t * 2)))
    walk.rot(head, lambda t: (5, 0, 6 * math.sin(t * 2)))
    for name, ph in (("FL", 0), ("BR", 0), ("FR", math.pi), ("BL", math.pi)):
        walk.rot(legs[name], lambda t, ph=ph: (-35 * math.sin(t * 2 + ph), 0, 0))
        walk.loc(legs[name], lambda t, ph=ph: (0, 0, 0.008 * max(0, math.sin(t * 2 + ph))))

    sleep = Anim("sleep")  # head and legs pulled into the shell
    sleep.loc(body, lambda t: (0, 0, -0.012))
    sleep.scl(body, lambda t: (1, 1, 1 + 0.015 * math.sin(t)))
    sleep.loc(head, lambda t: (0, -0.04, -0.004))
    sleep.scl(head, lambda t: (0.85, 0.85, 0.85))
    sleep.rot(tail, lambda t: (0, 0, 40))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for name in legs:
        sleep.loc(legs[name], lambda t, n=name: (-0.012 if n[1] == "L" else 0.012, -0.01 if n[0] == "F" else 0.01, 0))
        sleep.scl(legs[name], lambda t: (0.7, 0.7, 0.7))

    animate([idle, walk, sleep])
