"""Burrowing owl: a small round owl on long legs, spotted brown with a pale face and yellow eyes."""
import math
from kit import *


def build():
    brown = mat("bowl_brown", hexc("#86593a"), rough=0.75)
    dark = mat("bowl_dark", hexc("#5c3a20"), rough=0.75)
    cream = mat("bowl_cream", hexc("#f3e4c4"), rough=0.8)
    spot = mat("bowl_spot", hexc("#fbf6ea"), rough=0.8)
    iris = mat("bowl_iris", hexc("#ffcf2e"), rough=0.35)
    beak = mat("bowl_beak", hexc("#d9cf9c"), rough=0.5)
    leg = mat("bowl_leg", hexc("#b9ab8a"), rough=0.7)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.145), root)
    blob("torso", brown, body, size=(0.072, 0.068, 0.085))
    blob("belly", cream, body, loc=(0, 0.026, -0.008), size=(0.06, 0.052, 0.072))
    for i, (x, z) in enumerate(((-0.025, 0.02), (0.02, -0.005), (-0.012, -0.035), (0.028, -0.04), (0.0, 0.0))):
        blob("bar%d" % i, dark, body, loc=(x, 0.073, z), size=(0.012, 0.004, 0.005))
    cone("tail", dark, body, loc=(0, -0.06, -0.04), r1=0.03, depth=0.05, rot=(120, 0, 0), scale=(1.4, 0.6, 1), verts=10)

    head = pivot("Head", (0, 0.008, 0.088), body)
    blob("skull", brown, head, loc=(0, 0, 0.02), size=(0.074, 0.066, 0.06))
    blob("face", cream, head, loc=(0, 0.032, 0.012), size=(0.064, 0.04, 0.05))
    for i, (x, z) in enumerate(((0.03, 0.06), (-0.03, 0.058), (0.0, 0.072), (0.05, 0.04), (-0.05, 0.042))):
        blob("hspot%d" % i, spot, head, loc=(x, -0.005, z), size=(0.008, 0.008, 0.006), segs=10)
    for side, sx in SIDES:
        ep = eye("Eye_" + side, head, (0.027 * sx, 0.066, 0.02), r=0.015, look=(0.2 * sx, 1, 0))
        blob("iris_" + side, iris, ep, loc=(0, -0.008, 0), size=(0.022, 0.012, 0.022), segs=16)
        blob("brow_" + side, spot, head, loc=(0.03 * sx, 0.06, 0.045), size=(0.022, 0.008, 0.007), rot=(0, -12 * sx, 0))
    blob("chin", spot, head, loc=(0, 0.06, -0.018), size=(0.03, 0.01, 0.01))
    cone("beak", beak, head, loc=(0, 0.064, 0.005), r1=0.011, depth=0.024, rot=(-125, 0, 0), verts=10)

    wings = []
    for side, sx in SIDES:
        w = pivot("Wing_" + side, (0.058 * sx, -0.01, 0.045), body)
        blob("wing_" + side, brown, w, loc=(0.004 * sx, -0.008, -0.05), size=(0.014, 0.046, 0.062), rot=(15, 0, 0))
        for j, (y, z) in enumerate(((0.0, -0.03), (-0.02, -0.06), (0.015, -0.07))):
            blob("wspot_%s%d" % (side, j), spot, w, loc=(0.015 * sx, y, z), size=(0.004, 0.008, 0.008), segs=10)
        wings.append(w)

    legs = []
    for side, sx in SIDES:
        l = pivot("Leg_" + side, (0.028 * sx, 0.005, 0.08), root)
        cyl("shin_" + side, leg, l, loc=(0, 0, -0.072), r=0.008, depth=0.075, verts=10)
        for k, a in enumerate((-30, 0, 30)):
            cone("toe_%s%d" % (side, k), leg, l, loc=(0, 0.002, -0.074), r1=0.006, r2=0.003, depth=0.026,
                 rot=(-88, 0, a), verts=8)
        legs.append(l)
    band = pivot("Bandage", (0, 0, 0), legs[0])
    cyl("bandage_wrap", bandage, band, loc=(0, 0, -0.045), r=0.013, depth=0.022, verts=12)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    wl, wr = wings
    ll, lr = legs

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t), 1 + 0.02 * math.sin(t), 1 + 0.03 * math.sin(t)))
    idle.loc(body, lambda t: (0, 0, -0.012 * max(0, math.sin(t * 3)) ** 2))  # the burrowing-owl bob
    idle.rot(head, lambda t: (0, 0, 60 * math.sin(t - 1.25) ** 3))  # owl head swivel
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 3.6) < 0.25 else 1))

    walk = Anim("walk")
    walk.loc(body, lambda t: (0, 0, 0.01 * abs(math.sin(t * 2))))
    walk.rot(body, lambda t: (6, 8 * math.sin(t * 2), 0))
    walk.rot(head, lambda t: (-6, -8 * math.sin(t * 2), 0))
    walk.rot(ll, lambda t: (-35 * math.sin(t * 2), 0, 0))
    walk.loc(ll, lambda t: (0, 0, 0.015 * max(0, math.sin(t * 2))))
    walk.rot(lr, lambda t: (35 * math.sin(t * 2), 0, 0))
    walk.loc(lr, lambda t: (0, 0, 0.015 * max(0, -math.sin(t * 2))))
    walk.rot(wl, lambda t: (0, -10, 0))
    walk.rot(wr, lambda t: (0, 10, 0))

    sleep = Anim("sleep")  # fluffed up and squatting, head sunk in
    sleep.loc(body, lambda t: (0, 0, -0.05))
    sleep.scl(body, lambda t: (1.1 + 0.02 * math.sin(t), 1.08, 0.95 + 0.025 * math.sin(t)))
    sleep.loc(head, lambda t: (0, 0, -0.02))
    sleep.rot(head, lambda t: (14, 0, 0))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for l in legs:
        sleep.scl(l, lambda t: (1, 1, 0.35))
        sleep.loc(l, lambda t: (0, 0, -0.048))

    fly = Anim("fly")
    fly.rot(body, lambda t: (-50, 0, 0))
    fly.loc(body, lambda t: (0, 0, 0.05 + 0.012 * math.sin(t * 4)))
    fly.rot(head, lambda t: (45, 0, 0))
    fly.rot(wl, lambda t: (-15, -85 - 50 * math.sin(t * 4), 0))
    fly.rot(wr, lambda t: (-15, 85 + 50 * math.sin(t * 4), 0))
    fly.rot(ll, lambda t: (-60, 0, 0))
    fly.rot(lr, lambda t: (-60, 0, 0))
    fly.loc(ll, lambda t: (0, -0.03, 0.06))
    fly.loc(lr, lambda t: (0, -0.03, 0.06))

    animate([idle, walk, sleep, fly])
