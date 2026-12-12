"""Windloom ray (legendary): a sky manta as wide as a small ship, its wings patterned like woven cloth,
trailing glowing threads; it glides on high winds and sings at dawn."""
import math
from kit import *


def build():
    top = mat("wray_top", hexc("#3f5fae"), rough=0.6)
    top2 = mat("wray_top2", hexc("#5f86d6"), rough=0.6)
    weave_a = mat("wray_weave_a", hexc("#ffb840"), rough=0.6)
    weave_b = mat("wray_weave_b", hexc("#e8507a"), rough=0.6)
    belly = mat("wray_belly", hexc("#f4f1ff"), rough=0.7)
    glow = mat("wray_glow", hexc("#ffe9a8"), rough=0.4, emit=2.0)
    brass = mat("wray_brass", hexc("#dcae52"), rough=0.3, metal=0.8)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.32), root)
    blob("back", top, body, loc=(0, 0, 0.04), size=(0.52, 0.75, 0.22))
    blob("belly", belly, body, loc=(0, 0.02, -0.04), size=(0.48, 0.7, 0.15))
    blob("ridge", top2, body, loc=(0, -0.05, 0.2), size=(0.16, 0.5, 0.08))

    wings = []
    for side, sx in SIDES:
        w = pivot("Wing_" + side, (0.4 * sx, 0.05, 0.0), body)
        blob("wing_" + side, top, w, loc=(0.55 * sx, -0.05, 0.0), size=(0.65, 0.5, 0.1), rot=(0, 0, -12 * sx))
        blob("wing_under_" + side, belly, w, loc=(0.52 * sx, -0.05, -0.025), size=(0.6, 0.46, 0.08), rot=(0, 0, -12 * sx))
        # Woven bands across the wing: alternating warm stripes.
        for k in range(4):
            m = weave_a if k % 2 == 0 else weave_b
            blob("weave_%s%d" % (side, k), m, w, loc=((0.25 + 0.2 * k) * sx, -0.05 - 0.03 * k, 0.07 - 0.03 * k),
                 size=(0.065, 0.42 - 0.07 * k, 0.04), rot=(0, 0, -12 * sx))
        tip = pivot("WingTip_" + side, (1.15 * sx, -0.2, 0.0), w)
        cone("wingtip_" + side, top, tip, r1=0.22, r2=0.0, depth=0.75, rot=(0, 90 * sx, -35 * sx), scale=(0.3, 1, 1), verts=12)
        cone("wingtip_glow_" + side, glow, tip, loc=(0.0, -0.02, -0.0), r1=0.05, r2=0.0, depth=0.85, rot=(0, 90 * sx, -38 * sx), verts=8)
        wings.append((w, tip))

    head = pivot("Head", (0, 0.68, 0.0), body)
    blob("snout", top, head, loc=(0, 0.05, 0.04), size=(0.32, 0.2, 0.17))
    blob("chin", belly, head, loc=(0, 0.08, -0.04), size=(0.25, 0.13, 0.07))
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.21 * sx, 0.14, 0.12), r=0.085, look=(0.5 * sx, 1, 0.2))
        lobe = pivot("Lobe_" + side, (0.26 * sx, 0.18, 0.0), head)
        blob("lobe_" + side, top2, lobe, loc=(0, 0.1, 0.0), size=(0.06, 0.14, 0.04), rot=(0, 0, 10 * sx))
        blob("lobe_curl_" + side, top2, lobe, loc=(-0.02 * sx, 0.22, 0.03), size=(0.05, 0.05, 0.05))
    blob("smile", top2, head, loc=(0, 0.22, -0.01), size=(0.16, 0.03, 0.02))

    tail = pivot("Tail", (0, -0.72, 0.0), body)
    cone("tail_a", top, tail, r1=0.08, r2=0.04, depth=0.6, rot=(90, 0, 0), verts=10)
    torus("tail_ring", brass, tail, loc=(0, -0.3, 0.0), major=0.065, minor=0.018, rot=(90, 0, 0))
    tail2 = pivot("Tail2", (0, -0.6, 0.0), tail)
    cone("tail_b", top, tail2, r1=0.04, r2=0.008, depth=0.6, rot=(90, 0, 0), verts=8)
    for side, sx in SIDES:
        cone("streamer_" + side, glow, tail2, loc=(0.02 * sx, 0, 0), r1=0.015, r2=0.0, depth=0.8, rot=(90, 0, 12 * sx), verts=6)

    band = pivot("Bandage", (0, 0, 0), wings[0][0])
    box("bandage_wrap", bandage, band, loc=(0.75, -0.08, 0.0), size=(0.08, 0.42, 0.075), rot=(0, 0, -12), bevel=0.5)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    (wl, tl), (wr, tr) = wings
    lobes = [o for o in bpy.data.objects if o.name.startswith("Lobe_") and o.type == "EMPTY"]

    def flap(anim, amp, speed, base=0.0):
        anim.rot(wl, lambda t: (0, -(base + amp * math.sin(t * speed)), 0))
        anim.rot(wr, lambda t: (0, base + amp * math.sin(t * speed), 0))
        anim.rot(tl, lambda t: (0, -(base * 0.5 + amp * 0.8 * math.sin(t * speed - 1.0)), 0))
        anim.rot(tr, lambda t: (0, base * 0.5 + amp * 0.8 * math.sin(t * speed - 1.0), 0))

    idle = Anim("idle")  # hovering low, wings rippling
    idle.loc(body, lambda t: (0, 0, 0.04 * math.sin(t)))
    idle.rot(body, lambda t: (2 * math.sin(t), 0, 0))
    flap(idle, 8, 1)
    idle.rot(head, lambda t: (0, 0, 6 * math.sin(t - 1.25) ** 3))
    idle.rot(tail, lambda t: (4 * math.sin(t), 0, 8 * math.sin(t)))
    idle.rot(tail2, lambda t: (0, 0, 14 * math.sin(t - 0.8)))
    for i, lb in enumerate(lobes):
        idle.rot(lb, lambda t, i=i: (10 * math.sin(t * 2 + i), 0, 0))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.12 if abs(t - 4.2) < 0.3 else 1))

    walk = Anim("walk")  # a slow swimming glide through the air
    walk.loc(body, lambda t: (0, 0, 0.12 + 0.06 * math.sin(t * 2 - 0.6)))
    walk.rot(body, lambda t: (-4 * math.cos(t * 2), 0, 0))
    flap(walk, 18, 2)
    walk.rot(tail, lambda t: (6 * math.sin(t * 2), 0, 6 * math.sin(t)))
    walk.rot(tail2, lambda t: (10 * math.sin(t * 2 - 1), 0, 10 * math.sin(t - 0.8)))

    sleep = Anim("sleep")  # settled on the ground, wings draped flat
    sleep.loc(body, lambda t: (0, 0, -0.2 + 0.008 * math.sin(t)))
    flap(sleep, 0, 1, base=-10)
    sleep.rot(tail, lambda t: (0, 0, 30))
    sleep.rot(tail2, lambda t: (0, 0, 40))
    for lb in lobes:
        sleep.rot(lb, lambda t: (-20, 0, 0))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))

    fly = Anim("fly")  # high, wide, majestic wingbeats
    fly.loc(body, lambda t: (0, 0, 0.6 + 0.12 * math.sin(t * 2 - 0.8)))
    fly.rot(body, lambda t: (-6 * math.cos(t * 2), 0, 0))
    flap(fly, 28, 2)
    fly.rot(tail, lambda t: (8 * math.sin(t * 2), 0, 0))
    fly.rot(tail2, lambda t: (14 * math.sin(t * 2 - 1), 0, 0))
    for i, lb in enumerate(lobes):
        fly.rot(lb, lambda t, i=i: (15 * math.sin(t * 2 + i), 0, 0))

    animate([idle, walk, sleep, fly])
