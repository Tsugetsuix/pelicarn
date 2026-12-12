"""Sundial tortoise (legendary): a cart-sized desert tortoise whose shell is a living sundial,
with a tall brass-edged gnomon fin and hour ridges radiating round the dome."""
import math
from kit import *


def build():
    shell = mat("sdt_shell", hexc("#d99a5b"), rough=0.75)
    plate = mat("sdt_plate", hexc("#b8723f"), rough=0.75)
    ridge = mat("sdt_ridge", hexc("#f2cf8e"), rough=0.7)
    brass = mat("sdt_brass", hexc("#e0b04e"), rough=0.3, metal=0.8)
    skin = mat("sdt_skin", hexc("#9fa070"), rough=0.85)
    skin_dark = mat("sdt_skin_dark", hexc("#7c7d55"), rough=0.85)
    belly = mat("sdt_belly", hexc("#e8d2a0"), rough=0.85)
    claw = mat("sdt_claw", hexc("#4a4038"), rough=0.5)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.32), root)
    blob("plastron", belly, body, loc=(0, 0, -0.04), size=(0.55, 0.68, 0.12))
    sh = pivot("Shell", (0, 0, 0.02), body)
    blob("dome", shell, sh, loc=(0, 0, 0.05), size=(0.6, 0.72, 0.5))
    torus("rim", plate, sh, loc=(0, 0, -0.03), major=0.62, minor=0.07, scale=(1, 1.17, 0.8))
    # Hour ridges radiating from the top, each ending in a brass hour stud.
    for k in range(12):
        a = k * math.pi / 6
        cx, cy = math.cos(a), math.sin(a)
        r_mid = 0.38
        z_mid = 0.05 + 0.5 * math.sqrt(max(0, 1 - (r_mid / 0.62) ** 2)) - 0.02
        box("ridge%02d" % k, ridge, sh, loc=(cx * r_mid, cy * r_mid * 1.15, z_mid), size=(0.2, 0.022, 0.03),
            rot=(0, 38, math.degrees(a)), bevel=0.4)
        rr = 0.56
        zz = 0.05 + 0.5 * math.sqrt(max(0, 1 - (rr / 0.62) ** 2)) - 0.0
        blob("stud%02d" % k, brass, sh, loc=(cx * rr, cy * rr * 1.15, zz), size=(0.035, 0.035, 0.03), segs=12)
    for k, (x, y) in enumerate(((0.0, 0.3), (0.0, -0.3), (0.28, 0.0), (-0.28, 0.0))):
        blob("scute%d" % k, plate, sh, loc=(x, y, 0.48 if k < 2 else 0.47), size=(0.12, 0.12, 0.05), segs=16)
    # The gnomon: a tall triangular fin along the spine, trimmed in brass.
    gn = pivot("Gnomon", (0, -0.05, 0.5), sh)
    box("gnomon", shell, gn, loc=(0, 0, 0.0), size=(0.035, 0.3, 0.3), rot=(45, 0, 0), bevel=0.15)
    box("gnomon_edge", brass, gn, loc=(0, 0, 0.0), size=(0.045, 0.305, 0.022), rot=(45, 0, 0), bevel=0.4)
    blob("gnomon_tip", brass, gn, loc=(0, 0.0, 0.42), size=(0.045, 0.045, 0.045), segs=12)
    blob("dial_plate", brass, sh, loc=(0, 0.0, 0.53), size=(0.16, 0.16, 0.02), segs=24)

    neck = pivot("Neck", (0, 0.62, 0.02), body, rot=(-15, 0, 0))
    cyl("neck", skin, neck, loc=(0, -0.1, 0.0), r=0.14, depth=0.4, rot=(-75, 0, 0), verts=16)
    head = pivot("Head", (0, 0.32, 0.12), neck, rot=(15, 0, 0))
    blob("skull", skin, head, loc=(0, 0.05, 0.05), size=(0.2, 0.22, 0.18))
    blob("beak", skin_dark, head, loc=(0, 0.23, 0.0), size=(0.11, 0.07, 0.08))
    blob("jaw", belly, head, loc=(0, 0.13, -0.05), size=(0.12, 0.1, 0.05))
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.125 * sx, 0.17, 0.1), r=0.058, look=(0.5 * sx, 1, 0))
        blob("brow_" + side, skin_dark, head, loc=(0.115 * sx, 0.16, 0.175), size=(0.07, 0.04, 0.025), rot=(0, -15 * sx, 0))
        blob("cheekspot_" + side, skin_dark, head, loc=(0.15 * sx, 0.04, 0.03), size=(0.03, 0.03, 0.03))

    legs = {}
    for name, x, y in (("FL", 0.38, 0.38), ("FR", -0.38, 0.38), ("BL", 0.4, -0.4), ("BR", -0.4, -0.4)):
        sx = 1 if x > 0 else -1
        leg = pivot("Leg_" + name, (x, y, 0.28), root)
        cyl("leg_" + name, skin, leg, loc=(0, 0, -0.28), r=0.12, depth=0.28, verts=16)
        blob("foot_" + name, skin_dark, leg, loc=(0, 0.02, -0.25), size=(0.14, 0.15, 0.05))
        for k in range(3):
            blob("claw_%s%d" % (name, k), claw, leg, loc=((k - 1) * 0.07, 0.15, -0.26), size=(0.025, 0.035, 0.022), segs=10)
        legs[name] = leg
    tail = pivot("Tail", (0, -0.6, 0.0), body)
    cone("tail", skin, tail, r1=0.06, depth=0.15, rot=(110, 0, 0), verts=12)

    band = pivot("Bandage", (0, 0, 0), legs["FL"])
    cyl("bandage_wrap", bandage, band, loc=(0, 0, -0.16), r=0.13, depth=0.08, verts=16)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]

    idle = Anim("idle")
    idle.scl(sh, lambda t: (1 + 0.01 * math.sin(t), 1 + 0.01 * math.sin(t), 1 + 0.015 * math.sin(t)))
    idle.rot(neck, lambda t: (4 * math.sin(t), 0, 12 * math.sin(t - 1.25) ** 3))
    idle.rot(head, lambda t: (5 * math.sin(t * 2), 0, 10 * math.sin(t - 1.25) ** 3))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.12 if abs(t - 4.2) < 0.35 else 1))

    walk = Anim("walk")  # slow, heavy plod
    walk.loc(body, lambda t: (0, 0, 0.02 * abs(math.sin(t * 2))))
    walk.rot(body, lambda t: (0, 3 * math.sin(t * 2), 2 * math.sin(t * 2)))
    walk.rot(neck, lambda t: (4 * math.sin(t * 4), 0, -4 * math.sin(t * 2)))
    walk.rot(tail, lambda t: (0, 0, 10 * math.sin(t * 2)))
    for name, ph in (("FL", 0), ("BR", 0), ("FR", math.pi), ("BL", math.pi)):
        walk.rot(legs[name], lambda t, ph=ph: (-20 * math.sin(t * 2 + ph), 0, 0))
        walk.loc(legs[name], lambda t, ph=ph: (0, 0, 0.04 * max(0, math.sin(t * 2 + ph))))

    sleep = Anim("sleep")  # head and legs drawn into the shell, resting on the plastron
    sleep.loc(body, lambda t: (0, 0, -0.18 + 0.006 * math.sin(t)))
    sleep.rot(neck, lambda t: (10, 0, 0))
    sleep.loc(neck, lambda t: (0, -0.2, -0.04))
    sleep.scl(neck, lambda t: (0.85, 0.85, 0.85))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for name in legs:
        sleep.loc(legs[name], lambda t: (0, 0, -0.18))
        sleep.scl(legs[name], lambda t: (1, 1, 0.35))
    sleep.scl(tail, lambda t: (0.4, 0.4, 0.4))

    animate([idle, walk, sleep])
