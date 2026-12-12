"""Driftbell: a see-through, bell-shaped sky jelly that floats on warm air, trailing silky threads."""
import math
from kit import *


def glass(name, hx, alpha, rough=0.15, emit=0.0):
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
    bell_m = glass("dbell_bell", "#f3b8ea", 0.45, emit=0.15)
    inner = mat("dbell_core", hexc("#ffd6f2"), rough=0.4, emit=0.8)
    rim_m = mat("dbell_rim", hexc("#c9a7ff"), rough=0.35, emit=0.6)
    thread_m = mat("dbell_thread", hexc("#fff0fb"), rough=0.5, emit=0.3)
    bead = mat("dbell_bead", hexc("#ffe28a"), rough=0.3, emit=1.5)
    blush = mat("dbell_blush", hexc("#ff8fb8"), rough=0.6)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.24), root)
    bell = pivot("Head", (0, 0, 0), body)
    blob("dome", bell_m, bell, loc=(0, 0, 0.0), size=(0.11, 0.11, 0.1))
    blob("core", inner, bell, loc=(0, 0, 0.01), size=(0.05, 0.05, 0.055))
    torus("rim", rim_m, bell, loc=(0, 0, -0.015), major=0.1, minor=0.016, scale=(1, 1, 0.8))
    for k in range(8):  # scalloped rim lobes
        a = k * math.pi / 4
        blob("lobe%d" % k, bell_m, bell, loc=(0.105 * math.cos(a), 0.105 * math.sin(a), -0.03),
             size=(0.03, 0.03, 0.02), segs=12)
    for side, sx in SIDES:
        eye("Eye_" + side, bell, (0.04 * sx, 0.09, 0.03), r=0.017, look=(0.3 * sx, 1, 0))
        blob("blush_" + side, blush, bell, loc=(0.065 * sx, 0.08, 0.0), size=(0.014, 0.006, 0.008), rot=(0, 0, -40 * sx))
    blob("mouth", rim_m, bell, loc=(0, 0.103, 0.005), size=(0.008, 0.004, 0.004), segs=10)

    threads = []
    for k in range(6):
        a = k * math.pi / 3 + math.pi / 6
        th = pivot("Thread%d" % k, (0.06 * math.cos(a), 0.06 * math.sin(a), -0.03), body)
        cyl("thread%d_a" % k, thread_m, th, loc=(0, 0, -0.1), r=0.004, depth=0.1, verts=6)
        tl = pivot("ThreadTip%d" % k, (0, 0, -0.1), th)
        cyl("thread%d_b" % k, thread_m, tl, loc=(0, 0, -0.09), r=0.003, depth=0.09, verts=6)
        blob("bead%d" % k, bead, tl, loc=(0, 0, -0.095), size=(0.008, 0.008, 0.008), segs=10)
        threads.append((th, tl, k))

    band = pivot("Bandage", (0, 0, 0), threads[1][0])
    cyl("bandage_wrap", bandage, band, loc=(0, 0, -0.05), r=0.01, depth=0.03, verts=10)

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]

    def sway(anim, amp, speed=2):
        for th, tl, k in threads:
            anim.rot(th, lambda t, k=k: (amp * math.sin(t * speed + k), amp * math.cos(t * speed + k * 1.3), 0))
            anim.rot(tl, lambda t, k=k: (amp * 1.3 * math.sin(t * speed + k - 0.8), amp * math.cos(t * speed + k * 1.3 - 0.8), 0))

    idle = Anim("idle")  # hovering, gently pulsing
    idle.loc(body, lambda t: (0, 0, 0.012 * math.sin(t)))
    idle.scl(bell, lambda t: (1 + 0.05 * math.sin(t * 2), 1 + 0.05 * math.sin(t * 2), 1 - 0.05 * math.sin(t * 2)))
    idle.rot(bell, lambda t: (0, 4 * math.sin(t), 15 * math.sin(t - 1.25) ** 3))
    sway(idle, 6)
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # pulse-and-drift
    walk.loc(body, lambda t: (0, 0.01 * math.sin(t * 2), 0.02 + 0.02 * math.sin(t * 2)))
    walk.rot(body, lambda t: (-8, 0, 0))
    walk.scl(bell, lambda t: (1 - 0.1 * math.sin(t * 2), 1 - 0.1 * math.sin(t * 2), 1 + 0.08 * math.sin(t * 2)))
    sway(walk, 12)
    for th, tl, k in threads:
        walk.rot(th, lambda t, k=k: (14 + 10 * math.sin(t * 2 + k * 0.3), 0, 0))

    sleep = Anim("sleep")  # sunk low, threads coiled beneath
    sleep.loc(body, lambda t: (0, 0, -0.13 + 0.006 * math.sin(t)))
    sleep.scl(bell, lambda t: (1.08 + 0.02 * math.sin(t), 1.08 + 0.02 * math.sin(t), 0.9))
    for th, tl, k in threads:
        sleep.rot(th, lambda t, k=k: (60 * math.sin(k * 1.0472), -60 * math.cos(k * 1.0472), 0))
        sleep.rot(tl, lambda t: (0, 0, 0))
        sleep.scl(th, lambda t: (1, 1, 0.5))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))

    fly = Anim("fly")  # rising on warm air
    fly.loc(body, lambda t: (0, 0, 0.18 + 0.04 * math.sin(t * 2)))
    fly.scl(bell, lambda t: (1 - 0.12 * math.sin(t * 2), 1 - 0.12 * math.sin(t * 2), 1 + 0.1 * math.sin(t * 2)))
    sway(fly, 16)

    animate([idle, walk, sleep, fly])
