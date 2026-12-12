"""Mountain hare: a snowy-white hare part-way through its coat change, with brown patches and black ear tips."""
import math
from kit import *


def build():
    white = mat("mhare_white", hexc("#f6f4f0"), rough=0.9)
    brown = mat("mhare_brown", hexc("#86684f"), rough=0.9)
    grey = mat("mhare_grey", hexc("#d4ccc4"), rough=0.9)
    black = mat("mhare_black", hexc("#26232a"), rough=0.7)
    pink = mat("mhare_pink", hexc("#efb0a4"), rough=0.7)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.11), root, rot=(8, 0, 0))
    blob("torso", white, body, size=(0.09, 0.14, 0.09))
    blob("saddle", brown, body, loc=(0, -0.01, 0.05), size=(0.07, 0.09, 0.045))
    blob("haunch_L", white, body, loc=(0.05, -0.07, -0.02), size=(0.05, 0.07, 0.07))
    blob("haunch_R", white, body, loc=(-0.05, -0.07, -0.02), size=(0.05, 0.07, 0.07))
    blob("tail", white, body, loc=(0, -0.14, 0.02), size=(0.03, 0.025, 0.03))

    head = pivot("Head", (0, 0.11, 0.08), body, rot=(-8, 0, 0))
    blob("skull", white, head, loc=(0, 0.01, 0.02), size=(0.06, 0.07, 0.058))
    blob("brow", brown, head, loc=(0, 0.0, 0.055), size=(0.04, 0.05, 0.022))
    blob("muzzle", grey, head, loc=(0, 0.065, 0.0), size=(0.035, 0.03, 0.03))
    blob("nose", pink, head, loc=(0, 0.093, 0.012), size=(0.01, 0.006, 0.007))
    ears = []
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.043 * sx, 0.045, 0.03), r=0.019, look=(0.6 * sx, 1, 0))
        ear = pivot("Ear_" + side, (0.022 * sx, -0.02, 0.06), head, rot=(-20, 15 * sx, 0))
        blob("ear_" + side, white, ear, loc=(0, 0, 0.065), size=(0.02, 0.011, 0.07))
        blob("ear_in_" + side, pink, ear, loc=(0, 0.008, 0.06), size=(0.013, 0.005, 0.05))
        blob("ear_tip_" + side, black, ear, loc=(0, 0, 0.122), size=(0.015, 0.009, 0.018))
        ears.append(ear)

    legs = {}
    for name, x, y in (("FL", 0.035, 0.09), ("FR", -0.035, 0.09)):
        leg = pivot("Leg_" + name, (x, y, 0.06), root)
        cyl("arm_" + name, white, leg, loc=(0, 0, -0.055), r=0.014, depth=0.06, verts=10)
        blob("paw_" + name, white, leg, loc=(0, 0.01, -0.052), size=(0.017, 0.024, 0.01))
        legs[name] = leg
    for name, x in (("BL", 0.06), ("BR", -0.06)):
        leg = pivot("Leg_" + name, (x, -0.06, 0.04), root)
        blob("foot_" + name, white, leg, loc=(0, 0.03, -0.03), size=(0.022, 0.065, 0.012))
        legs[name] = leg

    band = pivot("Bandage", (0, 0, 0), legs["FL"])
    torus("bandage_wrap", bandage, band, loc=(0, 0, -0.03), major=0.017, minor=0.007, scale=(1, 1.1, 1))

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    el, er = ears

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t * 2), 1, 1 + 0.025 * math.sin(t * 2)))
    idle.rot(head, lambda t: (4 * math.sin(t * 8) * max(0, math.sin(t)), 0, 20 * math.sin(t - 1.25) ** 3))
    idle.rot(el, lambda t: (10 * math.sin(t * 2), 0, 0))
    idle.rot(er, lambda t: (10 * math.sin(t * 2 + 1.0), 0, -15 * max(0, math.sin(t * 3))))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # big springy hops
    walk.loc(root, lambda t: (0, 0, 0.07 * max(0, math.sin(t * 2))))
    walk.rot(body, lambda t: (-12 * math.cos(t * 2), 0, 0))
    walk.rot(head, lambda t: (10 * math.cos(t * 2), 0, 0))
    walk.rot(el, lambda t: (-25 - 15 * math.sin(t * 2), 0, 0))
    walk.rot(er, lambda t: (-25 - 15 * math.sin(t * 2), 0, 0))
    walk.rot(legs["BL"], lambda t: (60 * max(0, math.sin(t * 2)), 0, 0))
    walk.rot(legs["BR"], lambda t: (60 * max(0, math.sin(t * 2)), 0, 0))
    walk.rot(legs["FL"], lambda t: (-50 * max(0, math.sin(t * 2)), 0, 0))
    walk.rot(legs["FR"], lambda t: (-50 * max(0, math.sin(t * 2)), 0, 0))

    sleep = Anim("sleep")  # crouched in a form, ears flat along the back
    sleep.loc(body, lambda t: (0, 0, -0.03))
    sleep.rot(body, lambda t: (-8, 0, 0))
    sleep.scl(body, lambda t: (1.06 + 0.025 * math.sin(t), 1, 0.9 + 0.025 * math.sin(t)))
    sleep.loc(head, lambda t: (0, -0.01, -0.03))
    sleep.rot(el, lambda t: (-75, -10, 0))
    sleep.rot(er, lambda t: (-75, 10, 0))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    sleep.scl(legs["FL"], lambda t: (1, 1, 0.4))
    sleep.scl(legs["FR"], lambda t: (1, 1, 0.4))
    sleep.loc(legs["FL"], lambda t: (0, 0, -0.03))
    sleep.loc(legs["FR"], lambda t: (0, 0, -0.03))

    animate([idle, walk, sleep])
