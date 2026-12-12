"""Sandglass beetle: a glossy beetle whose clear, hourglass-shaped shell holds a pinch of red sand
that trickles from end to end. Brass rims (it keeps time, after all)."""
import math
from kit import *


def glass(name, hx, alpha, rough=0.08):
    """A see-through material (kit.mat has no alpha)."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*hexc(hx), 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Alpha"].default_value = alpha
    try:
        m.surface_render_method = "BLENDED"
    except AttributeError:
        m.blend_method = "BLEND"
    return m


def build():
    shell = mat("sgb_shell", hexc("#2b2440"), rough=0.2, metal=0.3)
    body_m = mat("sgb_body", hexc("#3b3256"), rough=0.25)
    brass = mat("sgb_brass", hexc("#d9a74a"), rough=0.3, metal=0.8)
    sand = mat("sgb_sand", hexc("#e0553a"), rough=0.9)
    clear = glass("sgb_glass", "#dff4ff", 0.3)
    leg_m = mat("sgb_leg", hexc("#4a3f68"), rough=0.35)
    bandage = mat("bandage", hexc("#fffdf6"), rough=0.9)

    root = pivot("Root")
    body = pivot("Body", (0, 0, 0.045), root)
    blob("underside", body_m, body, loc=(0, -0.01, -0.008), size=(0.05, 0.075, 0.022))
    blob("thorax", shell, body, loc=(0, 0.05, 0.01), size=(0.04, 0.025, 0.028))

    sh = pivot("Shell", (0, -0.01, 0.015), body)
    # Two clear bulbs (front and back) pinched at the waist.
    for k, y in enumerate((0.032, -0.042)):
        blob("bulb%d" % k, clear, sh, loc=(0, y, 0.006), size=(0.047, 0.042, 0.038))
    torus("rim", brass, sh, loc=(0, -0.005, -0.006), major=0.05, minor=0.005, scale=(1, 1.65, 1))
    torus("waist", brass, sh, loc=(0, -0.005, 0.006), major=0.018, minor=0.005, rot=(90, 0, 0), scale=(1.6, 1, 1.2))
    blob("cap_front", brass, sh, loc=(0, 0.072, 0.008), size=(0.012, 0.006, 0.012), segs=12)
    blob("cap_back", brass, sh, loc=(0, -0.082, 0.008), size=(0.012, 0.006, 0.012), segs=12)
    sand_back = pivot("Sand_back", (0, -0.045, -0.004), sh)
    blob("sand_back", sand, sand_back, loc=(0, 0, 0.0), size=(0.038, 0.032, 0.024))
    sand_front = pivot("Sand_front", (0, 0.034, -0.004), sh)
    blob("sand_front", sand, sand_front, loc=(0, 0, 0.0), size=(0.034, 0.03, 0.014))
    cyl("sand_stream", sand, sh, loc=(0, -0.005, 0.0), r=0.003, depth=0.02, rot=(0, 0, 0), verts=8)

    head = pivot("Head", (0, 0.075, 0.01), body)
    blob("skull", shell, head, loc=(0, 0.014, 0.004), size=(0.036, 0.03, 0.028))
    for side, sx in SIDES:
        eye("Eye_" + side, head, (0.021 * sx, 0.034, 0.014), r=0.013, look=(0.5 * sx, 1, 0))
        cone("mandible_" + side, brass, head, loc=(0.012 * sx, 0.032, -0.012), r1=0.004, r2=0.001, depth=0.016,
             rot=(-90, 0, 25 * sx), verts=8)
    ants = []
    for side, sx in SIDES:
        a = pivot("Antenna_" + side, (0.012 * sx, 0.02, 0.018), head, rot=(-45, -25 * sx, 0))
        cyl("antenna_" + side, leg_m, a, r=0.0025, depth=0.04, verts=6)
        blob("antenna_tip_" + side, brass, a, loc=(0, 0, 0.042), size=(0.005, 0.005, 0.005), segs=10)
        ants.append(a)

    legs = {}
    for name, sx, y, a in (("FL", 1, 0.035, 30), ("ML", 1, -0.005, 0), ("BL", 1, -0.045, -30),
                           ("FR", -1, 0.035, 30), ("MR", -1, -0.005, 0), ("BR", -1, -0.045, -30)):
        leg = pivot("Leg_" + name, (0.04 * sx, y, -0.005), body, rot=(0, 0, a * sx))
        cyl("thigh_" + name, leg_m, leg, r=0.005, depth=0.03, rot=(0, 75 * sx, 0), verts=8)
        cyl("shin_" + name, leg_m, leg, loc=(0.029 * sx, 0, 0.008), r=0.004, depth=0.05, rot=(0, 160 * sx, 0), verts=8)
        legs[name] = leg

    band = pivot("Bandage", (0, 0, 0), legs["FL"])
    torus("bandage_wrap", bandage, band, loc=(0.03, 0, -0.004), major=0.0075, minor=0.003, rot=(0, 160, 0))

    eyes = [o for o in bpy.data.objects if o.name.startswith("Eye_") and o.type == "EMPTY"]
    al, ar = ants
    tri_a = ("FL", "MR", "BL")

    idle = Anim("idle")  # sand trickles to and fro, antennae twitch
    idle.scl(body, lambda t: (1 + 0.02 * math.sin(t * 2), 1, 1 + 0.02 * math.sin(t * 2)))
    idle.scl(sand_back, lambda t: (1, 1, 0.75 + 0.25 * math.cos(t)))
    idle.scl(sand_front, lambda t: (1, 1, 0.75 - 0.25 * math.cos(t)))
    idle.rot(head, lambda t: (4 * math.sin(t * 2), 0, 12 * math.sin(t - 1.25) ** 3))
    idle.rot(al, lambda t: (10 * math.sin(t * 4), 0, 0))
    idle.rot(ar, lambda t: (10 * math.sin(t * 4 + 1.5), 0, 0))
    for e in eyes:
        idle.scl(e, lambda t: (1, 1, 0.15 if abs(t - 4.2) < 0.25 else 1))

    walk = Anim("walk")  # tripod scuttle
    walk.loc(body, lambda t: (0, 0, 0.003 * abs(math.sin(t * 6))))
    walk.rot(body, lambda t: (0, 3 * math.sin(t * 6), 0))
    walk.rot(al, lambda t: (12 * math.sin(t * 6), 0, 0))
    walk.rot(ar, lambda t: (12 * math.sin(t * 6 + 1), 0, 0))
    for name, leg in legs.items():
        ph = 0 if name in tri_a else math.pi
        sx = 1 if name[1] == "L" else -1
        walk.rot(leg, lambda t, ph=ph, sx=sx: (0, -12 * sx * max(0, math.sin(t * 6 + ph)), 25 * sx * math.cos(t * 6 + ph)))

    sleep = Anim("sleep")  # settled flat, legs and antennae tucked
    sleep.loc(body, lambda t: (0, 0, -0.018))
    sleep.scl(body, lambda t: (1.02 + 0.015 * math.sin(t), 1, 0.98 + 0.015 * math.sin(t)))
    sleep.rot(head, lambda t: (12, 0, 0))
    sleep.rot(al, lambda t: (60, 0, 0))
    sleep.rot(ar, lambda t: (60, 0, 0))
    for e in eyes:
        sleep.scl(e, lambda t: (1, 1, 0.1))
    for name, leg in legs.items():
        sx = 1 if name[1] == "L" else -1
        sleep.rot(leg, lambda t, sx=sx: (0, -40 * sx, 0))
        sleep.scl(leg, lambda t: (0.8, 0.8, 0.8))

    animate([idle, walk, sleep])
