"""Biscuit, the ship's cat: a chunky ginger tabby with a white chest and socks
and a little teal neckerchief. Animations: idle (tail swish, ear flick, blink),
walk, sleep (curled up, tail round the nose)."""
import math
from kit import *


def build():
    ginger = mat("cat_ginger", hexc("#f08a3c"), rough=0.75)
    stripe = mat("cat_stripe", hexc("#c85f22"), rough=0.75)
    cream = mat("cat_cream", hexc("#fff3e0"), rough=0.8)
    pink = mat("cat_pink", hexc("#f59aa6"), rough=0.6)
    scarf = mat("cat_scarf", hexc("#2f9fb0"), rough=0.7)
    brass = mat("cat_brass", hexc("#e0b24a"), rough=0.3, metal=0.7)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.17), root)
    blob("torso", ginger, body, loc=(0, -0.02, 0), size=(0.1, 0.17, 0.095), segs=16)
    blob("chest", cream, body, loc=(0, 0.1, -0.02), size=(0.075, 0.07, 0.07), segs=12)
    for i, y in enumerate((-0.12, -0.05, 0.02)):
        blob("stripe_%d" % i, stripe, body, loc=(0, y, 0.062), size=(0.085, 0.022, 0.04), segs=12)
    # Neckerchief.
    torus("scarf_ring", scarf, body, loc=(0, 0.12, 0.05), major=0.06, minor=0.016, rot=(70, 0, 0))
    cone("scarf_tip", scarf, body, loc=(0, 0.16, 0.01), r1=0.035, depth=0.05, rot=(160, 0, 0), verts=3, scale=(1.3, 0.5, 1))
    blob("tag", brass, body, loc=(0, 0.17, 0.0), size=(0.012, 0.006, 0.012), segs=8)

    head = pivot("Head", (0, 0.15, 0.1), body)
    blob("skull", ginger, head, loc=(0, 0, 0.02), size=(0.085, 0.075, 0.072), segs=16)
    blob("muzzle", cream, head, loc=(0, 0.06, -0.005), size=(0.045, 0.03, 0.03), segs=12)
    blob("nose", pink, head, loc=(0, 0.088, 0.012), size=(0.011, 0.008, 0.007), segs=8)
    blob("brow_stripe", stripe, head, loc=(0, 0.035, 0.075), size=(0.03, 0.03, 0.012), segs=8)
    for side, sx in SIDES:
        ear = pivot("Ear_" + side, (0.05 * sx, -0.005, 0.07), head, rot=(0, -18 * sx, 0))
        cone("ear_" + side, ginger, ear, r1=0.032, depth=0.06, verts=8, scale=(1, 0.6, 1))
        cone("ear_in_" + side, pink, ear, loc=(0, 0.006, 0.004), r1=0.02, depth=0.04, verts=8, scale=(1, 0.4, 1))
        eye("Eye_" + side, head, (0.034 * sx, 0.062, 0.03), r=0.016, look=(0.35 * sx, 1, 0))
        for k in (-1, 1):
            cyl("whisker_%s_%d" % (side, k), cream, head, loc=(0.03 * sx, 0.07, 0.0 + k * 0.006), r=0.0025, depth=0.07,
                rot=(0, 90 * sx, 8 * k), verts=4)

    legs = []
    for name, x, y in (("FL", 0.055, 0.1), ("FR", -0.055, 0.1), ("BL", 0.055, -0.12), ("BR", -0.055, -0.12)):
        leg = pivot("Leg_" + name, (x, y, 0.13), root)
        cyl("leg_" + name, ginger, leg, loc=(0, 0, -0.12), r=0.03, depth=0.11, verts=10)
        blob("paw_" + name, cream, leg, loc=(0, 0.012, -0.12), size=(0.03, 0.036, 0.022), segs=10)
        legs.append(leg)

    tail = pivot("Tail", (0, -0.18, 0.04), body, rot=(-35, 0, 0))
    t1 = pivot("Tail2", (0, -0.1, 0), tail, rot=(-35, 0, 0))
    cone("tail_a", ginger, tail, r1=0.024, r2=0.02, depth=0.11, rot=(90, 0, 0), verts=10)
    cone("tail_b", ginger, t1, r1=0.02, r2=0.016, depth=0.1, rot=(90, 0, 0), verts=10)
    blob("tail_tip", stripe, t1, loc=(0, -0.105, 0), size=(0.02, 0.025, 0.02), segs=8)

    # Kept so the cat works with the creature conventions (hidden by the game).
    band = pivot("Bandage", (0, 0, 0), body)
    band.scale = (0.001, 0.001, 0.001)
    blob("bandage_dummy", cream, band, size=(0.01, 0.01, 0.01), segs=6)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    ears = [o for o in bpy.data.objects if o.name.startswith("Ear_") and o.type == "EMPTY"]
    fl, fr, bl, br = legs

    idle = Anim("idle")
    idle.scl(body, lambda t: (1, 1, 1 + 0.02 * math.sin(t)))
    idle.rot(head, lambda t: (3 * math.sin(t), 0, 18 * math.sin(t) ** 3))
    idle.rot(tail, lambda t: (0, 0, 28 * math.sin(t)))
    idle.rot(t1, lambda t: (0, 0, 30 * math.sin(t - 0.8)))
    idle.rot(ears[0], lambda t: (0, 0, 25 if abs(t - 2.0) < 0.2 else 0))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.4) < 0.22 else 1))

    walk = Anim("walk")
    walk.loc(body, lambda t: (0, 0, 0.008 * abs(math.sin(t * 2))))
    walk.rot(body, lambda t: (0, 3 * math.sin(t * 2), 0))
    walk.rot(head, lambda t: (-3 + 3 * math.sin(t * 4), 0, -4 * math.sin(t * 2)))
    walk.rot(fl, lambda t: (28 * math.sin(t * 2), 0, 0))
    walk.rot(br, lambda t: (28 * math.sin(t * 2), 0, 0))
    walk.rot(fr, lambda t: (-28 * math.sin(t * 2), 0, 0))
    walk.rot(bl, lambda t: (-28 * math.sin(t * 2), 0, 0))
    walk.rot(tail, lambda t: (25, 0, 10 * math.sin(t * 2)))
    walk.rot(t1, lambda t: (20, 0, 14 * math.sin(t * 2 - 0.8)))

    sleep = Anim("sleep")
    # A loaf: legs tucked under, chin down on the paws, tail wrapped round.
    sleep.loc(body, lambda t: (0, 0, -0.085))
    sleep.scl(body, lambda t: (1.1 + 0.02 * math.sin(t), 1.0, 0.95 + 0.03 * math.sin(t)))
    sleep.rot(head, lambda t: (-22, 0, 25))
    sleep.loc(head, lambda t: (0, -0.01, -0.05))
    for leg in legs:
        sleep.scl(leg, lambda t: (1, 1, 0.45))
    sleep.rot(tail, lambda t: (30, 0, 95))
    sleep.rot(t1, lambda t: (0, 0, 75 + 4 * math.sin(t)))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for ear in ears:
        sleep.rot(ear, lambda t: (0, 0, 0))

    animate([idle, walk, sleep])
