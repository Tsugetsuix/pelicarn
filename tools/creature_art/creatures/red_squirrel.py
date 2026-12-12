"""Red squirrel: small rusty-red squirrel sitting up on its haunches, with
tufted ears, a cream belly and a huge bushy tail curled up its back."""
import math
from kit import *


def build():
    red = mat("squirrel_red", hexc("#c8562a"), rough=0.75)
    dark = mat("squirrel_dark", hexc("#a2421f"), rough=0.75)
    cream = mat("squirrel_cream", hexc("#f6e6cc"), rough=0.8)
    nose = mat("squirrel_nose", hexc("#3a2626"), rough=0.3)
    nut = mat("squirrel_nut", hexc("#8a5a2a"), rough=0.6)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.07), root, rot=(-30, 0, 0))  # sitting up
    blob("torso", red, body, loc=(0, 0, 0.0), size=(0.05, 0.055, 0.07))
    blob("belly", cream, body, loc=(0, 0.024, 0.0), size=(0.038, 0.04, 0.058))

    # Bushy tail: a chain of fluffy balls curling up the back.
    tail = pivot("Tail", (0, -0.05, -0.04), body, rot=(30, 0, 0))
    tail2 = pivot("Tail2", (0, -0.045, 0.06), tail)
    blob("tail_a", red, tail, loc=(0, -0.03, 0.02), size=(0.04, 0.04, 0.05))
    blob("tail_b", dark, tail2, loc=(0, 0, 0.03), size=(0.048, 0.045, 0.06))
    blob("tail_c", red, tail2, loc=(0, 0.02, 0.1), size=(0.05, 0.045, 0.05))
    blob("tail_d", dark, tail2, loc=(0, 0.045, 0.125), size=(0.035, 0.035, 0.03))

    head = pivot("Head", (0, 0.02, 0.075), body, rot=(30, 0, 0))
    blob("head", red, head, size=(0.048, 0.048, 0.044))
    blob("cheeks", cream, head, loc=(0, 0.025, -0.014), size=(0.034, 0.03, 0.022))
    blob("nose", nose, head, loc=(0, 0.052, -0.002), size=(0.008, 0.006, 0.006))
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.026 * sx, 0.034, 0.012), r=0.014, look=(0.5 * sx, 1, 0))
        ear = pivot("Ear_" + side, (0.024 * sx, -0.008, 0.035), head, rot=(0, 12 * sx, 0))
        cone("ear_" + side, red, ear, r1=0.014, depth=0.035, scale=(1, 0.6, 1), verts=8)
        cone("tuft_" + side, dark, ear, loc=(0, 0, 0.025), r1=0.008, depth=0.028, verts=6)

    arms = []
    for side, sx in SIDES:
        a = pivot("Arm_" + side, (0.03 * sx, 0.035, 0.025), body)
        blob("arm_" + side, red, a, loc=(0, 0.01, -0.02), size=(0.012, 0.014, 0.028), rot=(-30, 0, 0))
        blob("hand_" + side, cream, a, loc=(0, 0.022, -0.042), size=(0.01, 0.01, 0.009))
        arms.append(a)
    blob("hazelnut", nut, arms[0], loc=(-0.03, 0.028, -0.045), size=(0.014, 0.014, 0.016))
    band = pivot("Bandage", (0, 0, 0), arms[1])
    torus("bandage_wrap", bandage, band, loc=(0, 0.012, -0.024), major=0.014, minor=0.0045, rot=(-30, 0, 0))

    legs = []
    for side, sx in SIDES:
        l = pivot("Leg_" + side, (0.035 * sx, 0.0, 0.025), root)
        blob("thigh_" + side, red, l, size=(0.022, 0.035, 0.026))
        blob("foot_" + side, red, l, loc=(0.004 * sx, 0.03, -0.02), size=(0.013, 0.03, 0.007))
        legs.append(l)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    al, ar = arms
    ll, lr = legs

    idle = Anim("idle")  # nibbling the nut, tail flicks
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t * 2), 1, 1 + 0.02 * math.sin(t * 2)))
    idle.rot(head, lambda t: (6 * math.sin(t * 8) * max(0, math.sin(t)), 0, 30 * min(0, math.sin(t)) ** 3))
    idle.rot(al, lambda t: (-12 * max(0, math.sin(t)), 0, 0))
    idle.rot(ar, lambda t: (-12 * max(0, math.sin(t)), 0, 0))
    idle.rot(tail2, lambda t: (10 * math.sin(t * 4) ** 8, 0, 6 * math.sin(t * 2)))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # bounding hops, front down
    walk.rot(body, lambda t: (35 + 15 * math.sin(t * 4), 0, 0))
    walk.loc(root, lambda t: (0, 0, 0.04 * max(0, math.sin(t * 4))))
    walk.rot(head, lambda t: (-30 - 10 * math.sin(t * 4), 0, 0))
    walk.rot(al, lambda t: (20 + 30 * math.sin(t * 4), 0, 0))
    walk.rot(ar, lambda t: (20 + 30 * math.sin(t * 4), 0, 0))
    walk.rot(ll, lambda t: (-35 * math.sin(t * 4), 0, 0))
    walk.rot(lr, lambda t: (-35 * math.sin(t * 4), 0, 0))
    walk.rot(tail, lambda t: (-30 + 20 * math.sin(t * 4 + 1), 0, 0))

    sleep = Anim("sleep")  # curled up under its tail like a blanket
    sleep.rot(body, lambda t: (35, 0, 0))
    sleep.loc(body, lambda t: (0, 0, -0.02))
    sleep.scl(body, lambda t: (1.05 + 0.025 * math.sin(t), 1, 0.95 + 0.025 * math.sin(t)))
    sleep.rot(head, lambda t: (-30, 0, 0))
    sleep.loc(head, lambda t: (0, 0.0, -0.02))
    sleep.rot(tail, lambda t: (-20, 0, 0))
    sleep.rot(tail2, lambda t: (-80, 0, 0))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))

    animate([idle, walk, sleep])
