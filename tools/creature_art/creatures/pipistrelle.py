"""Common pipistrelle: a tiny fluffy brown bat with a dark face, big round
ears and dark membrane wings, folded at its sides on the ground and spread wide in flight."""
import math
from kit import *


def build():
    fur = mat("pip_fur", hexc("#7e5434"), rough=0.8)
    belly = mat("pip_belly", hexc("#a87e58"), rough=0.8)
    skin = mat("pip_skin", hexc("#4a3430"), rough=0.6)
    membrane = mat("pip_membrane", hexc("#5e423a"), rough=0.6)
    pink = mat("pip_pink", hexc("#c98a7e"), rough=0.6)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.035), root)
    blob("torso", fur, body, size=(0.03, 0.038, 0.03))
    blob("belly", belly, body, loc=(0, 0.01, -0.01), size=(0.024, 0.03, 0.021))
    tail = pivot("Tail", (0, -0.035, -0.005), body)
    cone("tail_membrane", membrane, tail, r1=0.025, depth=0.035, rot=(95, 0, 0), scale=(1, 0.15, 1), verts=8)

    head = pivot("Head", (0, 0.036, 0.012), body)
    blob("head", fur, head, size=(0.026, 0.024, 0.023))
    blob("face", skin, head, loc=(0, 0.017, -0.004), size=(0.015, 0.012, 0.012))
    blob("nose", pink, head, loc=(0, 0.028, -0.002), size=(0.005, 0.003, 0.003), segs=10)
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.013 * sx, 0.019, 0.006), r=0.0075, look=(0.5 * sx, 1, 0))
        ear = pivot("Ear_" + side, (0.014 * sx, 0.0, 0.016), head, rot=(0, 20 * sx, 0))
        blob("ear_" + side, skin, ear, loc=(0, 0, 0.014), size=(0.012, 0.004, 0.017))
        blob("ear_in_" + side, pink, ear, loc=(0, 0.003, 0.013), size=(0.008, 0.002, 0.012))

    # Wings are built spread out sideways (flying shape); the ground poses fold them.
    wings, hands = [], []
    for side, sx in SIDES:
        w = pivot("Wing_" + side, (0.022 * sx, 0.01, 0.01), body)
        cyl("arm_" + side, skin, w, r=0.0035, depth=0.06, rot=(0, 90 * sx, 0), verts=6)
        blob("membrane_in_" + side, membrane, w, loc=(0.032 * sx, -0.022, 0), size=(0.034, 0.03, 0.003), segs=16)
        h = pivot("Hand_" + side, (0.06 * sx, 0, 0), w)
        blob("membrane_out_" + side, membrane, h, loc=(0.035 * sx, -0.02, 0), size=(0.04, 0.028, 0.003), rot=(0, 0, -15 * sx), segs=16)
        for j, a in enumerate((10, -20, -50)):
            cyl("finger%d_" % j + side, skin, h, r=0.002, depth=0.07 - j * 0.012, rot=(0, 90 * sx, a * sx), verts=6)
        blob("thumb_" + side, skin, h, loc=(0, 0.003, 0.0), size=(0.005, 0.005, 0.005), segs=8)
        wings.append(w)
        hands.append(h)
    band = pivot("Bandage", (0, 0, 0), wings[0])
    torus("bandage_wrap", bandage, band, loc=(0.03, -0.006, 0), major=0.007, minor=0.0035, rot=(0, 90, 0), scale=(1, 1.4, 1))

    feet = []
    for side, sx in SIDES:
        f = pivot("Foot_" + side, (0.015 * sx, -0.03, 0.01), root)
        blob("foot_" + side, skin, f, size=(0.006, 0.008, 0.004), segs=10)
        feet.append(f)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    wl, wr = wings
    hl, hr = hands
    el = bpy.data.objects["Ear_L"]
    er = bpy.data.objects["Ear_R"]

    def folded(a, crawl=lambda t: 0.0, k=1.0):
        """Wings drawn in along the sides: arm swung back and down, hand folded in."""
        a.rot(wl, lambda t: (0, 72 * k, crawl(t)))
        a.rot(wr, lambda t: (0, -72 * k, -crawl(t)))
        a.scl(wl, lambda t: (0.35, 0.9, 1))
        a.scl(wr, lambda t: (0.35, 0.9, 1))
        a.scl(hl, lambda t: (0.3, 0.3, 0.3))
        a.scl(hr, lambda t: (0.3, 0.3, 0.3))

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.03 * math.sin(t * 2), 1, 1 + 0.03 * math.sin(t * 2)))
    idle.rot(head, lambda t: (8 * math.sin(t), 0, 25 * math.sin(t) ** 3))
    idle.rot(el, lambda t: (0, 12 * max(0, math.sin(t * 3)) ** 6, 0))
    idle.rot(er, lambda t: (0, -12 * max(0, math.sin(t * 3 + 1)) ** 6, 0))
    folded(idle)
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # crawling on its wrists
    walk.loc(body, lambda t: (0, 0, 0.004 * abs(math.sin(t * 2))))
    walk.rot(body, lambda t: (0, 8 * math.sin(t * 2), 6 * math.sin(t * 2)))
    folded(walk, crawl=lambda t: 25 * math.sin(t * 2))
    walk.rot(head, lambda t: (4 * math.sin(t * 4), 0, -6 * math.sin(t * 2)))

    sleep = Anim("sleep")  # wrapped up in its own wings like a little parcel
    sleep.scl(body, lambda t: (1 + 0.03 * math.sin(t), 1, 1 + 0.03 * math.sin(t)))
    sleep.loc(body, lambda t: (0, 0, -0.004))
    sleep.rot(head, lambda t: (-25, 0, 0))
    sleep.loc(head, lambda t: (0, -0.006, -0.004))
    folded(sleep, k=0.8)
    sleep.rot(el, lambda t: (-30, 0, 0))
    sleep.rot(er, lambda t: (-30, 0, 0))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))

    fly = Anim("fly")  # fluttery, quick wingbeats with a bendy hand
    fly.loc(body, lambda t: (0, 0, 0.07 + 0.01 * math.sin(t * 8)))
    fly.rot(wl, lambda t: (0, -45 * math.sin(t * 8), 0))
    fly.rot(wr, lambda t: (0, 45 * math.sin(t * 8), 0))
    fly.rot(hl, lambda t: (0, -30 * math.sin(t * 8 - 0.8), 0))
    fly.rot(hr, lambda t: (0, 30 * math.sin(t * 8 - 0.8), 0))
    fly.rot(tail, lambda t: (-10 * math.sin(t * 8), 0, 0))
    for f in feet:
        fly.loc(f, lambda t: (0, 0, 0.07))

    animate([idle, walk, sleep, fly])
