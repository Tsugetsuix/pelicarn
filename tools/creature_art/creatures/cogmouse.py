"""Cogmouse (invented): a tiny mouse with shiny brass-coloured fur and big
round ears rimmed like little cogs. It lives inside old clocks; a tiny brass
wind-up key turns on its back. The bandage is on its pinched tail."""
import math
from kit import *


def gear(name, material, parent, loc, r, depth, teeth=8, rot=(0, 0, 0)):
    """A flat brass cog: a disc with box teeth round the rim (local +Z is the axle)."""
    g = pivot(name, loc, parent, rot=rot)
    cyl(name + "_disc", material, g, loc=(0, 0, -depth / 2), r=r, depth=depth, verts=16)
    for i in range(teeth):
        a = 2 * math.pi * i / teeth
        box(name + "_t%d" % i, material, g, loc=(math.cos(a) * r, math.sin(a) * r, 0),
            size=(r * 0.22, r * 0.18, depth * 0.5), rot=(0, 0, math.degrees(a)), bevel=0)
    return g


def build():
    fur = mat("cogmouse_fur", hexc("#d9a646"), rough=0.45, metal=0.35)
    belly = mat("cogmouse_belly", hexc("#f4dca0"), rough=0.6)
    brass = mat("cogmouse_brass", hexc("#c99230"), rough=0.3, metal=0.8)
    copper = mat("cogmouse_copper", hexc("#e58a5c"), rough=0.5, metal=0.3)
    pink = mat("cogmouse_pink", hexc("#f2a6a0"), rough=0.6)
    nose = mat("cogmouse_nose", hexc("#e86a7a"), rough=0.35)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.032), root)
    blob("torso", fur, body, loc=(0, -0.005, 0), size=(0.03, 0.042, 0.032))
    blob("belly", belly, body, loc=(0, 0.012, -0.008), size=(0.024, 0.03, 0.022))
    key = pivot("Key", (0, -0.01, 0.03), body, rot=(0, 0, 90))
    cyl("key_shaft", brass, key, loc=(0, 0, -0.004), r=0.003, depth=0.014, verts=8)
    for side, sx in SIDES:
        torus("key_loop_" + side, brass, key, loc=(0.009 * sx, 0, 0.012), major=0.006, minor=0.0022, rot=(90, 0, 0))

    tail = pivot("Tail", (0, -0.042, -0.012), body)
    tail2 = pivot("Tail2", (0, -0.035, 0.012), tail)
    cyl("tail_a", pink, tail, r=0.004, depth=0.04, rot=(110, 0, 0), verts=8)
    cyl("tail_b", pink, tail2, r=0.0035, depth=0.035, rot=(70, 0, 0), verts=8)
    gear("TailCog", brass, tail2, (0, -0.033, 0.013), 0.009, 0.004, teeth=6, rot=(0, 90, 0))
    band = pivot("Bandage", (0, 0, 0), tail)
    torus("bandage_wrap", bandage, band, loc=(0, -0.019, -0.007), major=0.0065, minor=0.003, rot=(110, 0, 0))

    head = pivot("Head", (0, 0.04, 0.012), body)
    blob("head", fur, head, size=(0.028, 0.03, 0.026))
    cone("snout", fur, head, loc=(0, 0.018, -0.004), r1=0.017, r2=0.005, depth=0.025, rot=(-95, 0, 0), scale=(1, 0.85, 1))
    blob("nose", nose, head, loc=(0, 0.044, -0.006), size=(0.005, 0.004, 0.004))
    ears = []
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.016 * sx, 0.02, 0.008), r=0.0085, look=(0.5 * sx, 1, 0))
        ear = pivot("Ear_" + side, (0.02 * sx, -0.004, 0.02), head, rot=(-10, 0, -25 * sx))
        cyl("ear_" + side, fur, ear, loc=(0, 0.0, 0.012), r=0.017, depth=0.004, rot=(90, 0, 0), verts=16)
        cyl("ear_in_" + side, copper, ear, loc=(0, 0.0005, 0.012), r=0.012, depth=0.0045, rot=(90, 0, 0), verts=16)
        for i in range(8):
            a = 2 * math.pi * i / 8
            box("ear_tooth%d_" % i + side, brass, ear, loc=(math.cos(a) * 0.017, -0.002, 0.012 + math.sin(a) * 0.017),
                size=(0.0035, 0.0022, 0.003), rot=(0, -math.degrees(a), 0), bevel=0)
        ears.append(ear)

    legs = {}
    for name, x, y in (("FL", 0.016, 0.022), ("FR", -0.016, 0.022), ("BL", 0.02, -0.02), ("BR", -0.02, -0.02)):
        leg = pivot("Leg_" + name, (x, y, 0.012), root)
        blob("paw_" + name, pink, leg, loc=(0, 0.006, -0.008), size=(0.007, 0.01, 0.005), segs=12)
        legs[name] = leg

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    el, er = ears
    cog = bpy.data.objects["TailCog"]

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.03 * math.sin(t * 2), 1, 1 + 0.03 * math.sin(t * 2)))
    idle.rot(head, lambda t: (8 * math.sin(t * 8) * max(0, math.sin(t)), 0, 25 * math.sin(t) ** 3))
    idle.rot(el, lambda t: (0, 0, 10 * max(0, math.sin(t * 3)) ** 6))
    idle.rot(er, lambda t: (0, 0, -10 * max(0, math.sin(t * 3 + 1)) ** 6))
    idle.rot(key, lambda t: (0, 0, math.degrees(t) / 2))  # ticking round slowly
    idle.rot(tail2, lambda t: (0, 0, 20 * math.sin(t * 2)))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # quick scurry
    walk.loc(body, lambda t: (0, 0, 0.004 * abs(math.sin(t * 6))))
    walk.rot(body, lambda t: (3 * math.sin(t * 6), 0, 0))
    walk.rot(key, lambda t: (0, 0, math.degrees(t)))
    walk.rot(tail, lambda t: (0, 0, 15 * math.sin(t * 3)))
    walk.rot(tail2, lambda t: (0, 0, 20 * math.sin(t * 3 - 1)))
    walk.rot(cog, lambda t: (0, 0, math.degrees(t) * 2))
    for name, ph in (("FL", 0), ("BR", 0), ("FR", math.pi), ("BL", math.pi)):
        walk.rot(legs[name], lambda t, ph=ph: (-40 * math.sin(t * 6 + ph), 0, 0))
        walk.loc(legs[name], lambda t, ph=ph: (0, 0, 0.004 * max(0, math.sin(t * 6 + ph))))

    sleep = Anim("sleep")  # curled into a little brass ball, tail wrapped round
    sleep.loc(body, lambda t: (0, 0, -0.006))
    sleep.scl(body, lambda t: (1.08 + 0.03 * math.sin(t), 0.92, 1.0 + 0.03 * math.sin(t)))
    sleep.rot(head, lambda t: (-28, 0, 0))
    sleep.loc(head, lambda t: (0, -0.01, -0.008))
    sleep.rot(el, lambda t: (30, 0, 0))
    sleep.rot(er, lambda t: (30, 0, 0))
    sleep.rot(tail, lambda t: (-20, 0, 110))
    sleep.rot(tail2, lambda t: (20, 0, 60))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for leg in legs.values():
        sleep.scl(leg, lambda t: (0.5, 0.5, 0.5))

    animate([idle, walk, sleep])
