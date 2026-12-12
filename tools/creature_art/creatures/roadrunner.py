"""Greater roadrunner: streaky, crested ground cuckoo with a long tail, long beak and X-shaped feet."""
import math
from kit import *


def build():
    brown = mat("rr_brown", hexc("#6e5a44"), rough=0.7)
    cream = mat("rr_cream", hexc("#efe2c2"), rough=0.75)
    dark = mat("rr_dark", hexc("#2f2a2a"), rough=0.6)
    spot = mat("rr_spot", hexc("#f4eedf"), rough=0.7)
    blue = mat("rr_blue", hexc("#4a8fe0"), rough=0.4)
    orange = mat("rr_orange", hexc("#ff7a2a"), rough=0.45)
    beakm = mat("rr_beak", hexc("#3a3638"), rough=0.45)
    legm = mat("rr_leg", hexc("#8a9ab0"), rough=0.6)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    legs = []
    for side, sx in SIDES:
        l = pivot("Leg_" + side, (0.03 * sx, 0.0, 0.11), root)
        cyl("shin_" + side, legm, l, loc=(0, 0, -0.105), r=0.009, depth=0.11)
        for i, (a, ln) in enumerate(((-25, 0.04), (25, 0.04), (-155, 0.032), (155, 0.032))):  # X-shaped feet
            cone("toe_%s%d" % (side, i), legm, l, loc=(0, 0, -0.105), r1=0.006, depth=ln, rot=(-90, 0, a), verts=8)
        legs.append(l)
    band = pivot("Bandage", (0, 0, 0), legs[0])
    torus("bandage_wrap", bandage, band, loc=(0, 0, -0.06), major=0.013, minor=0.006)

    body = pivot("Body", (0, 0, 0.15), root)
    blob("torso", brown, body, loc=(0, -0.01, 0), size=(0.065, 0.11, 0.065), rot=(-12, 0, 0))
    blob("belly", cream, body, loc=(0, 0.04, -0.015), size=(0.052, 0.06, 0.05))
    for i in range(12):
        a = i * 2.4
        blob("spot%02d" % i, spot, body, loc=(0.058 * math.cos(a), -0.06 + 0.1 * ((i * 0.37) % 1), 0.02 + 0.035 * math.sin(a) ** 2),
             size=(0.006, 0.012, 0.005), rot=(0, 0, 0))
    tail = pivot("Tail", (0, -0.1, 0.01), body)
    for i, a in enumerate((-8, 0, 8)):
        box("tail%d" % i, dark if i == 1 else brown, tail, loc=(0.012 * (i - 1), -0.09, 0.04), size=(0.016, 0.1, 0.006),
            rot=(-25, 0, a), bevel=0.005)
    blob("tailtip", spot, tail, loc=(0, -0.18, 0.085), size=(0.03, 0.012, 0.005), rot=(-25, 0, 0))

    wings = []
    for side, sx in SIDES:
        w = pivot("Wing_" + side, (0.055 * sx, 0.04, 0.02), body)
        blob("wing_" + side, brown, w, loc=(0, -0.06, -0.0), size=(0.016, 0.08, 0.038), rot=(-12, 0, 0))
        blob("wingbar_" + side, spot, w, loc=(0.012 * sx, -0.05, 0.005), size=(0.006, 0.05, 0.006))
        wings.append(w)

    neck = pivot("Neck", (0, 0.07, 0.04), body)
    blob("neck", brown, neck, loc=(0, 0.0, 0.025), size=(0.035, 0.035, 0.045))
    head = pivot("Head", (0, 0.015, 0.07), neck)
    blob("head", brown, head, loc=(0, 0.0, 0), size=(0.043, 0.05, 0.042))
    blob("throat", cream, head, loc=(0, 0.02, -0.02), size=(0.03, 0.03, 0.02))
    for i in range(5):  # shaggy crest
        cone("crest%d" % i, dark, head, loc=(0, -0.01 - 0.008 * i, 0.03), r1=0.012, depth=0.05 - 0.004 * i,
             rot=(-25 + 18 * i, 0, 0), verts=6)
    for side, sx in SIDES:
        blob("skin_blue_" + side, blue, head, loc=(0.033 * sx, -0.0, 0.012), size=(0.012, 0.012, 0.01))
        blob("skin_orange_" + side, orange, head, loc=(0.032 * sx, -0.018, 0.008), size=(0.01, 0.012, 0.009))
        eye("Eye_" + side, head, (0.032 * sx, 0.022, 0.012), r=0.014, look=(0.5 * sx, 1, 0))
    beak = pivot("Beak", (0, 0.04, -0.002), head)
    cone("beak", beakm, beak, r1=0.013, depth=0.08, rot=(-95, 0, 0), scale=(0.85, 1, 1))

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    wl, wr = wings
    ll, lr = legs

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t * 2), 1, 1 + 0.025 * math.sin(t * 2)))
    idle.rot(head, lambda t: (5 * math.sin(t * 2), 0, 30 * math.sin(t) ** 3))
    idle.rot(tail, lambda t: (12 * math.sin(t * 2), 0, 0))  # tail pumping
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # a fast run: body low and forward, tail out flat
    walk.rot(body, lambda t: (-12, 0, 0))
    walk.loc(body, lambda t: (0, 0, -0.015 + 0.015 * abs(math.sin(t * 4))))
    walk.rot(tail, lambda t: (-20 + 5 * math.sin(t * 8), 0, 0))
    walk.rot(neck, lambda t: (10, 0, 0))
    walk.rot(head, lambda t: (5, 0, 0))
    walk.rot(ll, lambda t: (-45 * math.sin(t * 4), 0, 0))
    walk.loc(ll, lambda t: (0, 0, 0.025 * max(0, math.sin(t * 4))))
    walk.rot(lr, lambda t: (45 * math.sin(t * 4), 0, 0))
    walk.loc(lr, lambda t: (0, 0, 0.025 * max(0, -math.sin(t * 4))))
    walk.rot(wl, lambda t: (0, -15, 0))
    walk.rot(wr, lambda t: (0, 15, 0))

    sleep = Anim("sleep")  # fluffed up and sitting, head sunk in
    sleep.loc(body, lambda t: (0, 0, -0.08))
    sleep.scl(body, lambda t: (1.12 + 0.025 * math.sin(t), 1.05, 1.05 + 0.025 * math.sin(t)))
    sleep.rot(neck, lambda t: (20, 0, 0))
    sleep.loc(neck, lambda t: (0, -0.02, -0.04))
    sleep.rot(head, lambda t: (-15, 0, 0))
    sleep.rot(tail, lambda t: (-15, 0, 0))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for l in legs:
        sleep.loc(l, lambda t: (0, 0, 0.04))
        sleep.scl(l, lambda t: (1, 1, 0.3))

    fly = Anim("fly")  # short flappy glide
    fly.loc(body, lambda t: (0, 0, 0.08 + 0.01 * math.sin(t * 6)))
    fly.rot(tail, lambda t: (-25, 0, 0))
    fly.rot(wl, lambda t: (-10 - 40 * math.sin(t * 6), 0, 85))
    fly.rot(wr, lambda t: (-10 - 40 * math.sin(t * 6), 0, -85))
    fly.rot(ll, lambda t: (-70, 0, 0))
    fly.rot(lr, lambda t: (-70, 0, 0))
    fly.loc(ll, lambda t: (0, -0.03, 0.06))
    fly.loc(lr, lambda t: (0, -0.03, 0.06))

    animate([idle, walk, sleep, fly])
