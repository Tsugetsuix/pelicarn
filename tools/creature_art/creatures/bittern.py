"""Eurasian bittern: stocky, streaky golden-brown heron that points its beak at the sky to hide."""
import math
from kit import *


def build():
    gold = mat("bittern_gold", hexc("#c4964f"), rough=0.75)
    buff = mat("bittern_buff", hexc("#dfba7c"), rough=0.75)
    streak = mat("bittern_streak", hexc("#5a3a22"), rough=0.7)
    cap = mat("bittern_cap", hexc("#2a2220"), rough=0.6)
    beakm = mat("bittern_beak", hexc("#d9c25a"), rough=0.45)
    leg = mat("bittern_leg", hexc("#9fbf5a"), rough=0.6)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    legs = []
    for side, sx in SIDES:
        l = pivot("Leg_" + side, (0.045 * sx, 0.0, 0.17), root)
        cyl("shin_" + side, leg, l, loc=(0, 0, -0.165), r=0.013, depth=0.17)
        for i, a in enumerate((-30, 0, 30)):
            cone("toe_%s%d" % (side, i), leg, l, loc=(0, 0, -0.165), r1=0.008, depth=0.06, rot=(-90, 0, a), verts=8)
        legs.append(l)

    body = pivot("Body", (0, 0, 0.27), root)
    blob("torso", gold, body, loc=(0, -0.01, 0), size=(0.1, 0.14, 0.11), rot=(-10, 0, 0))
    blob("breast", buff, body, loc=(0, 0.07, 0.0), size=(0.075, 0.06, 0.09))
    # Streaks: dark dashes scattered over the back and breast.
    for i in range(18):
        a = i * 2.4
        x = 0.085 * math.cos(a)
        z = -0.03 + 0.08 * ((i * 0.37) % 1.0)
        y = -0.08 + 0.15 * ((i * 0.61) % 1.0)
        if abs(x) < 0.03 and y < 0:
            z += 0.07
        blob("streak%02d" % i, streak, body, loc=(x, y, z), size=(0.009, 0.022, 0.006), rot=(0, 0, 10 * math.sin(a)))
    tail = pivot("Tail", (0, -0.13, -0.03), body)
    cone("tail", gold, tail, r1=0.035, depth=0.05, rot=(110, 0, 0), scale=(1.4, 0.5, 1))

    wings = []
    for side, sx in SIDES:
        w = pivot("Wing_" + side, (0.085 * sx, 0.06, 0.03), body)
        blob("wing_" + side, gold, w, loc=(0, -0.08, -0.01), size=(0.025, 0.11, 0.06), rot=(-10, 0, 0))
        for j in range(3):
            blob("wbar_%s%d" % (side, j), streak, w, loc=(0.02 * sx, -0.04 - 0.045 * j, -0.01), size=(0.008, 0.008, 0.045), rot=(-10, 0, 0))
        wings.append(w)
    band = pivot("Bandage", (0, 0, 0), wings[0])
    torus("bandage_wrap", bandage, band, loc=(0, -0.08, -0.01), major=0.035, minor=0.009, rot=(0, 90, 0), scale=(1, 1.5, 1.3))

    neck = pivot("Neck", (0, 0.1, 0.06), body)
    blob("neck", buff, neck, loc=(0, 0.0, 0.05), size=(0.05, 0.05, 0.075))
    for i in range(4):
        blob("nstreak%d" % i, streak, neck, loc=(0.012 * (i % 2 * 2 - 1), 0.045, 0.02 + 0.025 * i), size=(0.006, 0.006, 0.018))
    head = pivot("Head", (0, 0.015, 0.12), neck)
    blob("head", gold, head, loc=(0, 0.01, 0), size=(0.045, 0.05, 0.045))
    blob("cap", cap, head, loc=(0, -0.005, 0.025), size=(0.04, 0.045, 0.025))
    for side, sx in SIDES:
        blob("moustache_" + side, streak, head, loc=(0.03 * sx, 0.035, -0.022), size=(0.008, 0.02, 0.006), rot=(30, 0, 0))
        eye("Eye_" + side, head, (0.033 * sx, 0.03, 0.01), r=0.015, look=(0.5 * sx, 1, 0))
    beak = pivot("Beak", (0, 0.045, -0.005), head)
    cone("beak", beakm, beak, r1=0.017, depth=0.095, rot=(-90, 0, 0), scale=(0.85, 1, 1))

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    wl, wr = wings
    ll, lr = legs

    def sky(t):  # 0..1: how far into the "beak to the sky" hiding pose
        return max(0.0, math.sin(t)) ** 2

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t * 2), 1, 1 + 0.025 * math.sin(t * 2)))
    idle.rot(neck, lambda t: (-20 * sky(t), 0, 0))
    idle.loc(neck, lambda t: (0, 0, 0.03 * sky(t)))
    idle.rot(head, lambda t: (75 * sky(t), 0, 20 * math.sin(t * 2) * (1 - sky(t))))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.6) < 0.25 else 1))

    walk = Anim("walk")  # crouched creep
    walk.loc(body, lambda t: (0, 0, -0.02 + 0.008 * abs(math.sin(t * 2))))
    walk.rot(body, lambda t: (5, 5 * math.sin(t * 2), 0))
    walk.loc(neck, lambda t: (0, 0.02 * math.sin(t * 4), -0.02))
    walk.rot(ll, lambda t: (-30 * math.sin(t * 2), 0, 0))
    walk.loc(ll, lambda t: (0, 0, 0.02 * max(0, math.sin(t * 2))))
    walk.rot(lr, lambda t: (30 * math.sin(t * 2), 0, 0))
    walk.loc(lr, lambda t: (0, 0, 0.02 * max(0, -math.sin(t * 2))))

    sleep = Anim("sleep")
    sleep.loc(body, lambda t: (0, 0, -0.1 + 0.004 * math.sin(t)))
    sleep.scl(body, lambda t: (1.06 + 0.02 * math.sin(t), 1, 0.97 + 0.02 * math.sin(t)))
    sleep.rot(neck, lambda t: (20, 0, 0))
    sleep.loc(neck, lambda t: (0, -0.04, -0.08))
    sleep.rot(head, lambda t: (-30, 0, 0))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for l in legs:
        sleep.loc(l, lambda t: (0, 0, 0.05))
        sleep.scl(l, lambda t: (1, 1, 0.3))

    fly = Anim("fly")
    fly.loc(body, lambda t: (0, 0, 0.08 + 0.015 * math.sin(t * 3)))
    fly.rot(neck, lambda t: (-40, 0, 0))
    fly.loc(neck, lambda t: (0, -0.02, -0.04))
    fly.rot(head, lambda t: (40, 0, 0))
    fly.rot(wl, lambda t: (-10 - 40 * math.sin(t * 3), 0, 85))
    fly.rot(wr, lambda t: (-10 - 40 * math.sin(t * 3), 0, -85))
    fly.rot(ll, lambda t: (-85, 0, 0))
    fly.rot(lr, lambda t: (-85, 0, 0))
    fly.loc(ll, lambda t: (0, -0.06, 0.1))
    fly.loc(lr, lambda t: (0, -0.06, 0.1))

    animate([idle, walk, sleep, fly])
