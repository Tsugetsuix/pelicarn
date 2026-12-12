"""Kitefox: a slim sky fox with soft gliding folds from wrist to ankle and a long steering tail."""
import math
from kit import *


def build():
    gold = mat("kfox_gold", hexc("#e8803a"), rough=0.8)
    cream = mat("kfox_cream", hexc("#fbf0dc"), rough=0.85)
    dark = mat("kfox_dark", hexc("#4a3a40"), rough=0.7)
    sail = mat("kfox_sail", hexc("#8fc8ee"), rough=0.6)
    sailedge = mat("kfox_sail_edge", hexc("#d8eefc"), rough=0.6)
    nose = mat("kfox_nose", hexc("#2a2024"), rough=0.3)
    pink = mat("kfox_pink", hexc("#f2b2a0"), rough=0.7)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.2), root)
    blob("torso", gold, body, size=(0.07, 0.17, 0.075))
    blob("chest", cream, body, loc=(0, 0.09, -0.015), size=(0.055, 0.07, 0.06))
    blob("belly", cream, body, loc=(0, -0.01, -0.03), size=(0.05, 0.12, 0.045))

    gliders = []
    for side, sx in SIDES:
        g = pivot("Glider_" + side, (0.055 * sx, 0.0, -0.01), body)
        blob("sail_" + side, sail, g, loc=(0.0, 0, -0.04), size=(0.008, 0.13, 0.045))
        blob("sail_edge_" + side, sailedge, g, loc=(0.0, 0, -0.08), size=(0.009, 0.12, 0.012))
        gliders.append(g)

    tail = pivot("Tail", (0, -0.16, 0.03), body, rot=(-110, 0, 0))
    blob("tail", gold, tail, loc=(0, 0, 0.1), size=(0.04, 0.04, 0.11))
    blob("tail_tip", cream, tail, loc=(0, 0, 0.21), size=(0.035, 0.035, 0.045))

    head = pivot("Head", (0, 0.17, 0.07), body)
    blob("skull", gold, head, loc=(0, 0.0, 0.02), size=(0.065, 0.06, 0.058))
    blob("cheeks", cream, head, loc=(0, 0.025, -0.01), size=(0.06, 0.045, 0.035))
    cone("snout", cream, head, loc=(0, 0.04, 0.0), r1=0.03, r2=0.01, depth=0.07, rot=(-95, 0, 0), scale=(1, 0.8, 1), verts=12)
    blob("nose", nose, head, loc=(0, 0.108, 0.003), size=(0.012, 0.009, 0.009), segs=12)
    ears = []
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.036 * sx, 0.05, 0.035), r=0.019, look=(0.5 * sx, 1, 0))
        ear = pivot("Ear_" + side, (0.035 * sx, -0.01, 0.06), head, rot=(-10, 20 * sx, 0))
        cone("ear_" + side, gold, ear, r1=0.032, r2=0.004, depth=0.08, scale=(1, 0.45, 1), verts=10)
        cone("ear_in_" + side, pink, ear, loc=(0, 0.006, 0.005), r1=0.022, r2=0.003, depth=0.06, scale=(1, 0.3, 1), verts=10)
        cone("ear_tip_" + side, dark, ear, loc=(0, 0, 0.06), r1=0.011, r2=0.002, depth=0.022, scale=(1, 0.45, 1), verts=8)
        ears.append(ear)

    legs = {}
    for name, x, y in (("FL", 0.04, 0.12), ("FR", -0.04, 0.12), ("BL", 0.042, -0.12), ("BR", -0.042, -0.12)):
        leg = pivot("Leg_" + name, (x, y, 0.17), root)
        cyl("leg_" + name, gold, leg, loc=(0, 0, -0.14), r=0.015, depth=0.14, verts=10)
        blob("sock_" + name, dark, leg, loc=(0, 0.008, -0.155), size=(0.018, 0.025, 0.016), segs=14)
        legs[name] = leg

    band = pivot("Bandage", (0, 0, 0), legs["FL"])
    cyl("bandage_wrap", bandage, band, loc=(0, 0, -0.1), r=0.021, depth=0.04, verts=12)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    el, er = ears
    gl, gr = gliders

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t * 2), 1, 1 + 0.02 * math.sin(t * 2)))
    idle.rot(head, lambda t: (5 * math.sin(t * 2), 0, 25 * math.sin(t - 1.25) ** 3))
    idle.rot(el, lambda t: (0, 0, 10 * math.sin(t * 3)))
    idle.rot(er, lambda t: (0, 0, -10 * math.sin(t * 3 + 1)))
    idle.rot(tail, lambda t: (6 * math.sin(t * 2), 20 * math.sin(t), 0))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # light trot
    walk.loc(body, lambda t: (0, 0, 0.01 * abs(math.sin(t * 2))))
    walk.rot(head, lambda t: (3 * math.sin(t * 4), 0, 0))
    walk.rot(tail, lambda t: (8 * math.sin(t * 4), 12 * math.sin(t * 2), 0))
    for name, ph in (("FL", 0), ("BR", 0), ("FR", math.pi), ("BL", math.pi)):
        walk.rot(legs[name], lambda t, ph=ph: (-32 * math.sin(t * 2 + ph), 0, 0))
        walk.loc(legs[name], lambda t, ph=ph: (0, 0, 0.02 * max(0, math.sin(t * 2 + ph))))

    sleep = Anim("sleep")  # curled up, tail wrapped over the nose
    sleep.loc(body, lambda t: (0, 0, -0.13))
    sleep.rot(body, lambda t: (0, 0, 20))
    sleep.scl(body, lambda t: (1.1 + 0.025 * math.sin(t), 0.85, 1.0 + 0.025 * math.sin(t)))
    sleep.rot(head, lambda t: (-15, 0, -60))
    sleep.loc(head, lambda t: (0.04, -0.06, -0.04))
    sleep.rot(tail, lambda t: (20, 0, -100))
    sleep.rot(el, lambda t: (-50, 0, 0))
    sleep.rot(er, lambda t: (-50, 0, 0))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for name in legs:
        f = name[0] == "F"
        sleep.loc(legs[name], lambda t: (0, 0, -0.13))
        sleep.rot(legs[name], lambda t, f=f: (-90 if f else 90, 0, 0))
        sleep.scl(legs[name], lambda t: (1, 1, 0.5))

    fly = Anim("fly")  # legs spread wide, gliding folds stretched like a kite
    fly.loc(body, lambda t: (0, 0, 0.08 + 0.02 * math.sin(t)))
    fly.rot(body, lambda t: (0, 8 * math.sin(t), 0))
    fly.rot(gl, lambda t: (0, -88, 0))
    fly.rot(gr, lambda t: (0, 88, 0))
    fly.scl(gl, lambda t: (1, 1.1, 2.6 + 0.2 * math.sin(t * 2)))
    fly.scl(gr, lambda t: (1, 1.1, 2.6 + 0.2 * math.sin(t * 2)))
    for name in legs:
        sx = 1 if name[1] == "L" else -1
        f = name[0] == "F"
        fly.rot(legs[name], lambda t, sx=sx, f=f: (-25 if f else 25, -80 * sx, 0))
        fly.loc(legs[name], lambda t: (0, 0, 0.08 + 0.02 * math.sin(t)))
    fly.rot(tail, lambda t: (-20, 15 * math.sin(t), 0))
    fly.rot(el, lambda t: (-40, 0, 0))
    fly.rot(er, lambda t: (-40, 0, 0))

    animate([idle, walk, sleep, fly])
