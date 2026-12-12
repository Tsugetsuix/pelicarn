"""Rainsnail: a soft lilac snail with a clear glass-like shell that fills with rainwater."""
import math
from kit import *


def glass(name, hx, alpha, rough=0.08, emit=0.0):
    """A see-through material (kit.mat has no alpha)."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*hexc(hx), 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Alpha"].default_value = alpha
    if emit:
        b.inputs["Emission Color"].default_value = (*hexc(hx), 1.0)
        b.inputs["Emission Strength"].default_value = emit
    try:
        m.surface_render_method = "BLENDED"
    except AttributeError:
        m.blend_method = "BLEND"
    return m


def build():
    skin = mat("rsnail_skin", hexc("#b9a6dc"), rough=0.5)
    belly = mat("rsnail_belly", hexc("#d9cdef"), rough=0.6)
    spots = mat("rsnail_spot", hexc("#8f78c2"), rough=0.5)
    shell = glass("rsnail_glass", "#e8f8ff", 0.28)
    rim = glass("rsnail_rim", "#bfe9ff", 0.55)
    water = glass("rsnail_water", "#4aa8f0", 0.75, rough=0.05, emit=0.15)
    drop = glass("rsnail_drop", "#7cc8ff", 0.8, rough=0.05)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.0), root)
    foot = pivot("Foot", (0, -0.01, 0.022), body)
    blob("foot", skin, foot, loc=(0, 0, 0), size=(0.036, 0.11, 0.022))
    blob("sole", belly, foot, loc=(0, 0, -0.01), size=(0.038, 0.1, 0.014))
    blob("tailtip", skin, foot, loc=(0, -0.1, -0.005), size=(0.02, 0.03, 0.012))
    for k, (x, y) in enumerate(((0.025, -0.06), (-0.026, -0.03), (0.028, 0.0), (-0.02, -0.085))):
        blob("spot%d" % k, spots, foot, loc=(x, y, 0.012), size=(0.008, 0.01, 0.005), segs=10)

    sh = pivot("Shell", (0, -0.03, 0.07), body, rot=(0, 0, 0))
    blob("shell", shell, sh, size=(0.045, 0.065, 0.065))
    torus("whorl1", rim, sh, loc=(0.0, 0.0, 0.0), major=0.05, minor=0.007, rot=(0, 90, 0), scale=(1.25, 1.25, 1))
    torus("whorl2", rim, sh, loc=(0.012, 0.005, 0.008), major=0.03, minor=0.006, rot=(0, 90, 0))
    torus("whorl3", rim, sh, loc=(0.02, 0.008, 0.012), major=0.014, minor=0.005, rot=(0, 90, 0))
    torus("whorl3r", rim, sh, loc=(-0.02, 0.008, 0.012), major=0.014, minor=0.005, rot=(0, 90, 0))
    wat = pivot("Water", (0, 0, -0.02), sh)
    blob("water", water, wat, loc=(0, 0, 0), size=(0.036, 0.052, 0.034))
    dp = pivot("Drop", (0, 0.03, 0.07), sh)
    blob("drop", drop, dp, size=(0.009, 0.009, 0.011), segs=12)
    cone("drop_tip", drop, dp, loc=(0, 0, 0.006), r1=0.0075, depth=0.014, verts=10)

    head = pivot("Head", (0, 0.085, 0.03), body)
    blob("face", skin, head, loc=(0, 0.01, 0.005), size=(0.032, 0.032, 0.028))
    blob("mouth", belly, head, loc=(0, 0.034, -0.012), size=(0.018, 0.008, 0.008))
    stalks = []
    for side, sx in SIDES:
        s = pivot("Stalk_" + side, (0.014 * sx, 0.015, 0.02), head, rot=(-25, 22 * sx, 0))
        cyl("stalk_" + side, skin, s, r=0.007, depth=0.045, verts=10)
        eye("Eye_" + side, s, (0, 0.002, 0.05), r=0.013, look=(0.3 * sx, 1, 0.3))
        stalks.append(s)
        t = pivot("Feeler_" + side, (0.018 * sx, 0.03, -0.005), head, rot=(-70, 40 * sx, 0))
        cyl("feeler_" + side, skin, t, r=0.004, depth=0.014, verts=8)

    band = pivot("Bandage", (0, 0, 0), stalks[0])
    cyl("bandage_wrap", bandage, band, loc=(0, 0, 0.015), r=0.0095, depth=0.014, verts=12)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    sl, sr = stalks

    idle = Anim("idle")  # water sloshes, eye stalks wave, a drop wobbles on top
    idle.scl(foot, lambda t: (1, 1 + 0.02 * math.sin(t * 2), 1))
    idle.rot(head, lambda t: (4 * math.sin(t * 2), 0, 12 * math.sin(t - 1.25) ** 3))
    idle.rot(sl, lambda t: (8 * math.sin(t * 2), 0, 6 * math.sin(t * 3)))
    idle.rot(sr, lambda t: (8 * math.sin(t * 2 + 1.3), 0, 6 * math.sin(t * 3 + 1)))
    idle.rot(wat, lambda t: (0, 8 * math.sin(t * 2), 0))
    idle.scl(dp, lambda t: (1 + 0.1 * math.sin(t * 4), 1 + 0.1 * math.sin(t * 4), 1 - 0.1 * math.sin(t * 4)))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # a slow wavy glide
    walk.scl(foot, lambda t: (1 - 0.04 * math.sin(t * 2), 1 + 0.08 * math.sin(t * 2), 1 - 0.05 * math.sin(t * 2)))
    walk.loc(head, lambda t: (0, 0.008 * math.sin(t * 2), 0))
    walk.loc(sh, lambda t: (0, 0.004 * math.sin(t * 2 - 1), 0.002 * math.sin(t * 4)))
    walk.rot(sh, lambda t: (0, 4 * math.sin(t * 2), 0))
    walk.rot(wat, lambda t: (10 * math.sin(t * 2), 0, 0))
    walk.rot(sl, lambda t: (10 * math.sin(t * 2), 0, 0))
    walk.rot(sr, lambda t: (10 * math.sin(t * 2 + 0.7), 0, 0))

    sleep = Anim("sleep")  # tucked into the shell
    sleep.scl(foot, lambda t: (0.85, 0.55, 0.8))
    sleep.loc(foot, lambda t: (0, -0.02, -0.004))
    sleep.loc(head, lambda t: (0, -0.06, -0.006))
    sleep.scl(head, lambda t: (0.75, 0.75, 0.75))
    sleep.loc(sh, lambda t: (0, 0.01, -0.012 + 0.002 * math.sin(t)))
    sleep.rot(sl, lambda t: (70, 0, 0))
    sleep.rot(sr, lambda t: (70, 0, 0))
    sleep.scl(sl, lambda t: (1, 1, 0.4))
    sleep.scl(sr, lambda t: (1, 1, 0.4))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))

    animate([idle, walk, sleep])
