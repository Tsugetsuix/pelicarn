"""Brown pelican: grey-brown seabird with a white neck, yellow crown and a huge bill with a stretchy pouch."""
import math
from kit import *


def build():
    body_m = mat("pelican_body", hexc("#6b5f52"), rough=0.75)
    silver = mat("pelican_silver", hexc("#8a857c"), rough=0.7)
    dark = mat("pelican_dark", hexc("#3a332e"), rough=0.6)
    white = mat("pelican_white", hexc("#f4f0e6"), rough=0.7)
    crown = mat("pelican_crown", hexc("#f5dc8a"), rough=0.6)
    nape = mat("pelican_nape", hexc("#7a3f2a"), rough=0.7)
    billm = mat("pelican_bill", hexc("#c9b3a2"), rough=0.5)
    tip = mat("pelican_tip", hexc("#f0a040"), rough=0.5)
    pouch = mat("pelican_pouch", hexc("#5c6a5a"), rough=0.6)
    feetm = mat("pelican_feet", hexc("#2e2b2c"), rough=0.6)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    feet = []
    for side, sx in SIDES:
        f = pivot("Foot_" + side, (0.06 * sx, 0.0, 0.07), root)
        cyl("leg_" + side, feetm, f, loc=(0, 0, -0.065), r=0.016, depth=0.07)
        blob("foot_" + side, feetm, f, loc=(0, 0.04, -0.062), size=(0.045, 0.05, 0.008))
        feet.append(f)

    body = pivot("Body", (0, 0, 0.21), root)
    blob("torso", body_m, body, loc=(0, -0.02, 0), size=(0.14, 0.2, 0.14), rot=(-20, 0, 0))
    blob("belly", dark, body, loc=(0, 0.03, -0.05), size=(0.11, 0.13, 0.09))
    tail = pivot("Tail", (0, -0.2, -0.04), body)
    cone("tail", dark, tail, r1=0.05, depth=0.08, rot=(115, 0, 0), scale=(1.4, 0.5, 1))

    wings = []
    for side, sx in SIDES:
        w = pivot("Wing_" + side, (0.12 * sx, 0.07, 0.05), body)
        blob("wing_" + side, silver, w, loc=(0, -0.13, -0.01), size=(0.03, 0.17, 0.08), rot=(-18, 0, 0))
        blob("primaries_" + side, dark, w, loc=(0, -0.26, -0.045), size=(0.022, 0.05, 0.03), rot=(-18, 0, 0))
        wings.append(w)
    band = pivot("Bandage", (0, 0, 0), wings[0])
    torus("bandage_wrap", bandage, band, loc=(0.005, -0.12, -0.01), major=0.045, minor=0.011, rot=(0, 90, 0), scale=(1, 1.4, 1.5))

    neck = pivot("Neck", (0, 0.15, 0.06), body)
    blob("neck", white, neck, loc=(0, 0.0, 0.08), size=(0.05, 0.05, 0.11), rot=(-10, 0, 0))
    blob("nape", nape, neck, loc=(0, -0.022, 0.09), size=(0.035, 0.035, 0.09), rot=(-10, 0, 0))
    head = pivot("Head", (0, 0.02, 0.19), neck)
    blob("head", white, head, loc=(0, 0.0, 0), size=(0.06, 0.07, 0.058))
    blob("crown", crown, head, loc=(0, -0.005, 0.028), size=(0.052, 0.06, 0.036))
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.045 * sx, 0.03, 0.01), r=0.019, look=(0.5 * sx, 1, 0))
    beak = pivot("Beak", (0, 0.05, -0.008), head)
    box("bill", billm, beak, loc=(0, 0.12, 0.0), size=(0.024, 0.13, 0.011), rot=(-6, 0, 0), bevel=0.01)
    blob("hook", tip, beak, loc=(0, 0.25, -0.012), size=(0.018, 0.016, 0.014))
    pch = pivot("Pouch", (0, 0.03, -0.012), beak)
    blob("pouch", pouch, pch, loc=(0, 0.08, -0.02), size=(0.022, 0.1, 0.03), rot=(-6, 0, 0))

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    wl, wr = wings
    fl, fr = feet

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t), 1, 1 + 0.025 * math.sin(t)))
    idle.rot(head, lambda t: (5 * math.sin(t * 2), 0, 25 * math.sin(t) ** 3))
    idle.scl(pch, lambda t: (1, 1, 1 + 0.4 * max(0, math.sin(t * 2)) ** 4))  # pouch wobble
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # heavy waddle
    walk.rot(body, lambda t: (0, 10 * math.sin(t * 2), 0))
    walk.loc(body, lambda t: (0, 0, 0.012 * abs(math.sin(t * 2))))
    walk.rot(neck, lambda t: (4 * math.sin(t * 4), 0, 0))
    walk.rot(fl, lambda t: (-30 * math.sin(t * 2), 0, 0))
    walk.loc(fl, lambda t: (0, 0, 0.018 * max(0, math.sin(t * 2))))
    walk.rot(fr, lambda t: (30 * math.sin(t * 2), 0, 0))
    walk.loc(fr, lambda t: (0, 0, 0.018 * max(0, -math.sin(t * 2))))
    walk.rot(wl, lambda t: (0, -8 - 6 * math.sin(t * 2), 0))
    walk.rot(wr, lambda t: (0, 8 - 6 * math.sin(t * 2), 0))

    sleep = Anim("sleep")  # sitting, bill laid along the back
    sleep.loc(body, lambda t: (0, 0, -0.07))
    sleep.scl(body, lambda t: (1.04 + 0.02 * math.sin(t), 1, 0.96 + 0.02 * math.sin(t)))
    sleep.rot(neck, lambda t: (40, 0, 0))
    sleep.loc(neck, lambda t: (0, -0.06, -0.05))
    sleep.rot(head, lambda t: (-30, 0, 170))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    sleep.loc(fl, lambda t: (0, 0, 0.0))

    fly = Anim("fly")  # big glides with slow beats
    fly.rot(body, lambda t: (-5, 0, 0))
    fly.loc(body, lambda t: (0, 0, 0.12 + 0.02 * math.sin(t * 2)))
    fly.rot(neck, lambda t: (-55, 0, 0))
    fly.loc(neck, lambda t: (0, -0.03, -0.06))
    fly.rot(head, lambda t: (55, 0, 0))
    fly.rot(wl, lambda t: (-5 - 30 * math.sin(t * 2), 0, 85))
    fly.rot(wr, lambda t: (-5 - 30 * math.sin(t * 2), 0, -85))
    fly.rot(fl, lambda t: (-80, 0, 0))
    fly.rot(fr, lambda t: (-80, 0, 0))
    fly.loc(fl, lambda t: (0, -0.08, 0.12))
    fly.loc(fr, lambda t: (0, -0.08, 0.12))

    animate([idle, walk, sleep, fly])
