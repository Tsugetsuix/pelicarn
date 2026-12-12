"""Build the enclosure care-station props (wood + brass, ship-board look).

    /opt/tools/venv/bin/python tools/art/stations/build.py [id ...]

Writes game/assets/stations/<id>.glb (set STATION_OUT to change the folder).
Each prop: origin at the centre of its footprint, base on z = 0, front faces +Y
in Blender (= -Z in Godot, towards the enclosure's open side). Static props,
no animation. Used by game/scenes/ship/enclosure.tscn.
"""
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "creature_art"))
import kit  # noqa: E402
from kit import *  # noqa: E402,F401

OUT = os.environ.get("STATION_OUT") or os.path.join(HERE, "..", "..", "..", "game", "assets", "stations")


def torus(name, material, parent=None, loc=(0, 0, 0), major=0.1, minor=0.03, rot=(0, 0, 0), scale=(1, 1, 1), segs=14, rings=6):
    """Lighter torus than kit.torus (props repeat, keep triangles down)."""
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=segs, minor_segments=rings)
    return kit._finish(bpy.context.object, name, material, parent, loc, rot, scale)


def _lighten():
    """Fewer bevel segments on every rounded box."""
    for o in bpy.data.objects:
        for m in getattr(o, "modifiers", []):
            if m.type == "BEVEL":
                m.segments = 2


def P():
    return dict(
        wood=mat("wood_honey", hexc("#c98a4b"), rough=0.7),
        wood_dark=mat("wood_dark", hexc("#8a5a32"), rough=0.75),
        wood_light=mat("wood_light", hexc("#e0aa66"), rough=0.7),
        brass=mat("brass", hexc("#e0a83a"), rough=0.3, metal=0.85),
        copper=mat("copper", hexc("#c8693a"), rough=0.35, metal=0.8),
        teal=mat("paint_teal", hexc("#1f7480"), rough=0.55),
        red=mat("paint_red", hexc("#b8402e"), rough=0.55),
        rock=mat("rock", hexc("#8a90a0"), rough=0.85),
        rock_dark=mat("rock_dark", hexc("#646a7a"), rough=0.9),
        moss=mat("moss", hexc("#7aa84a"), rough=0.9),
        earth=mat("earth", hexc("#8a5d38"), rough=0.95),
        hole=mat("hole", hexc("#1d140e"), rough=1.0),
        cream=mat("cream", hexc("#f4e8cf"), rough=0.6),
    )


def fence(length, gate_end=False):
    p = P()
    n = max(2, int(round(length / 1.25)) + 1)
    xs = [-length / 2 + i * length / (n - 1) for i in range(n)]
    for i, x in enumerate(xs):
        tall = gate_end and i == n - 1
        h = 1.0 if tall else 0.72
        box("post_%d" % i, p["wood_dark"], None, loc=(x, 0, h / 2), size=(0.075, 0.075, h / 2), bevel=0.25)
        blob("cap_%d" % i, p["brass"], None, loc=(x, 0, h + 0.03), size=(0.07, 0.07, 0.055), segs=10)
        torus("collar_%d" % i, p["brass"], None, loc=(x, 0, h - 0.06), major=0.08, minor=0.018, segs=8, rings=4)
        if tall:
            # Gate post: a little brass lantern so the opening reads.
            blob("gate_lamp", mat("lamp_glow", hexc("#ffd38a"), emit=1.5), None, loc=(x, 0, h + 0.16), size=(0.07, 0.07, 0.09), segs=10)
            cone("gate_lamp_cap", p["brass"], None, loc=(x, 0, h + 0.24), r1=0.09, depth=0.08, verts=8)
    for j, z in enumerate((0.26, 0.56)):
        box("rail_%d" % j, p["wood"], None, loc=(0, 0, z), size=(length / 2, 0.04, 0.06), bevel=0.3)
        for i, x in enumerate(xs):
            blob("bolt_%d_%d" % (j, i), p["copper"], None, loc=(x, 0.045, z), size=(0.022, 0.012, 0.022), segs=6)
    box("kick", p["teal"], None, loc=(0, 0, 0.06), size=(length / 2, 0.05, 0.06), bevel=0.3)


def feeding_bowl():
    p = P()
    cyl("stand", p["wood_dark"], None, loc=(0, 0, 0), r=0.3, depth=0.06, verts=16)
    cone("bowl", p["brass"], None, loc=(0, 0, 0.05), r1=0.24, r2=0.4, depth=0.15, verts=20)
    torus("rim", p["brass"], None, loc=(0, 0, 0.2), major=0.39, minor=0.025)
    cyl("inside", mat("bowl_inside", hexc("#7a5a2a"), rough=0.4, metal=0.6), None, loc=(0, 0, 0.17), r=0.37, depth=0.02, verts=20)
    rnd = random.Random(3)
    food = [mat("kibble_a", hexc("#d9823a")), mat("kibble_b", hexc("#a8602c")), mat("kibble_c", hexc("#e8b860"))]
    for i in range(11):
        a = rnd.uniform(0, 2 * math.pi)
        r = rnd.uniform(0, 0.25)
        blob("food_%d" % i, food[i % 3], None, loc=(math.cos(a) * r, math.sin(a) * r, 0.2), size=(0.05, 0.04, 0.03), rot=(0, 0, rnd.uniform(0, 180)), segs=8)
    # Little name plate on the front.
    box("plate", p["copper"], None, loc=(0, 0.3, 0.05), size=(0.08, 0.01, 0.025), bevel=0.3)


def food_crate():
    p = P()
    box("crate", p["wood"], None, loc=(0, 0, 0.3), size=(0.45, 0.45, 0.3), bevel=0.06)
    for i, z in enumerate((0.12, 0.3, 0.48)):
        for side, sy in (("F", 1), ("B", -1)):
            box("slat_%s%d" % (side, i), p["wood_light"], None, loc=(0, 0.455 * sy, z), size=(0.43, 0.012, 0.07), bevel=0.3)
        for side, sx in (("L", 1), ("R", -1)):
            box("slat_%s%d" % (side, i), p["wood_light"], None, loc=(0.455 * sx, 0, z), size=(0.012, 0.43, 0.07), bevel=0.3)
    for cx in (-1, 1):
        for cy in (-1, 1):
            box("corner_%d_%d" % (cx, cy), p["brass"], None, loc=(0.44 * cx, 0.44 * cy, 0.3), size=(0.04, 0.04, 0.31), bevel=0.3)
    # Produce heaped on top.
    fish = mat("fish", hexc("#8fb4c8"), rough=0.35, metal=0.3)
    fish_b = mat("fish_belly", hexc("#e8eef0"), rough=0.4)
    for i, (x, y, r) in enumerate(((-0.15, 0.08, 30), (0.08, -0.12, -20), (0.18, 0.15, 70))):
        f = pivot("fish_%d" % i, (x, y, 0.64), None, rot=(0, 0, r))
        blob("fish_body_%d" % i, fish, f, size=(0.18, 0.06, 0.05), segs=10)
        blob("fish_belly_%d" % i, fish_b, f, loc=(0, 0, -0.02), size=(0.15, 0.045, 0.03), segs=8)
        cone("fish_tail_%d" % i, fish, f, loc=(-0.15, 0, 0), r1=0.06, depth=0.1, rot=(0, -90, 0), verts=6, scale=(0.4, 1, 1))
    apple = mat("apple", hexc("#d8432f"), rough=0.4)
    berry = mat("berry", hexc("#6a3a8a"), rough=0.4)
    green = mat("greens", hexc("#6fb84a"), rough=0.7)
    for i, (x, y) in enumerate(((0.25, -0.2), (-0.25, -0.2), (-0.2, 0.25))):
        blob("apple_%d" % i, apple, None, loc=(x, y, 0.66), size=(0.07, 0.07, 0.065), segs=10)
    for i, (x, y) in enumerate(((0.0, 0.25), (0.05, 0.3), (-0.03, 0.31))):
        blob("berry_%d" % i, berry, None, loc=(x, y, 0.64), size=(0.035, 0.035, 0.035), segs=8)
    for i, (x, y) in enumerate(((-0.28, 0.0), (0.3, -0.02))):
        blob("greens_%d" % i, green, None, loc=(x, y, 0.66), size=(0.12, 0.1, 0.07), segs=10)
    # Stencilled tag.
    box("tag", p["teal"], None, loc=(0, 0.47, 0.3), size=(0.16, 0.01, 0.06), bevel=0.3)


def basin():
    p = P()
    cyl("tub", p["wood"], None, loc=(0, 0, 0), r=0.7, depth=0.33, verts=24)
    torus("lip", p["wood_dark"], None, loc=(0, 0, 0.37), major=0.65, minor=0.065, scale=(1, 1, 1.0))
    cyl("floor", mat("tub_inside", hexc("#6e4526"), rough=0.8), None, loc=(0, 0, 0.33), r=0.62, depth=0.01, verts=24)
    for i, z in enumerate((0.07, 0.26)):
        torus("hoop_%d" % i, p["brass"], None, loc=(0, 0, z), major=0.705, minor=0.025)
    for i in range(12):
        a = i * math.tau / 12
        box("stave_%d" % i, p["wood_light"], None, loc=(math.cos(a) * 0.7, math.sin(a) * 0.7, 0.17), size=(0.012, 0.012, 0.16), rot=(0, 0, math.degrees(a)), bevel=0)
    # Brass tap and pipe on the side.
    cyl("pipe", p["copper"], None, loc=(-0.72, 0.0, 0), r=0.04, depth=0.62, verts=8)
    cyl("spout", p["copper"], None, loc=(-0.72, 0.0, 0.58), r=0.035, depth=0.2, rot=(0, 90, 0), verts=8)
    blob("valve", p["red"], None, loc=(-0.72, 0.0, 0.66), size=(0.07, 0.07, 0.015), segs=10)
    cyl("valve_stem", p["brass"], None, loc=(-0.72, 0.0, 0.6), r=0.012, depth=0.06, verts=6)


def nook_planks():
    p = P()
    for i, x in enumerate((-0.27, 0, 0.27)):
        box("plank_%d" % i, p["wood"] if i != 1 else p["wood_light"], None, loc=(x, 0, 0.13), size=(0.125, 0.38, 0.035), bevel=0.3)
    for i, y in enumerate((-0.3, 0.3)):
        box("runner_%d" % i, p["wood_dark"], None, loc=(0, y, 0.05), size=(0.4, 0.05, 0.05), bevel=0.3)
    for cx in (-1, 1):
        for cy in (-1, 1):
            blob("nail_%d_%d" % (cx, cy), p["brass"], None, loc=(0.27 * cx, 0.3 * cy, 0.17), size=(0.02, 0.02, 0.01), segs=6)
    # A little brass lever + sign to say "change the nook here".
    cyl("lever_base", p["brass"], None, loc=(0.2, 0.22, 0.16), r=0.06, depth=0.04, verts=10)
    cyl("lever", p["brass"], None, loc=(0.2, 0.22, 0.18), r=0.015, depth=0.28, rot=(-25, 0, 0), verts=6)
    blob("lever_knob", p["red"], None, loc=(0.2, 0.22 + 0.28 * math.sin(math.radians(25)), 0.18 + 0.28 * math.cos(math.radians(25))), size=(0.04, 0.04, 0.04), segs=8)
    box("sign_post", p["wood_dark"], None, loc=(-0.25, 0.3, 0.3), size=(0.02, 0.02, 0.16), bevel=0.3)
    box("sign", p["teal"], None, loc=(-0.25, 0.32, 0.45), size=(0.13, 0.015, 0.07), rot=(-10, 0, 0), bevel=0.3)


def burrow():
    p = P()
    blob("mound", p["earth"], None, loc=(0, -0.05, -0.05), size=(0.95, 0.9, 0.7), segs=16)
    blob("mound_top", mat("earth_light", hexc("#a5744a"), rough=0.95), None, loc=(0.15, -0.2, 0.42), size=(0.45, 0.4, 0.2), segs=12)
    # Entrance on the front side.
    blob("hole", p["hole"], None, loc=(0, 0.72, 0.18), size=(0.3, 0.2, 0.24), rot=(-20, 0, 0), segs=14)
    torus("hole_rim", mat("earth_dark", hexc("#6a4428"), rough=0.95), None, loc=(0, 0.75, 0.2), major=0.3, minor=0.06, rot=(70, 0, 0), scale=(1, 1, 0.85))
    for i, (x, y) in enumerate(((-0.4, 0.62), (0.45, 0.55), (0.6, -0.3), (-0.55, -0.4), (-0.2, 0.2))):
        z = 0.3 if i == 4 else 0.12
        cone("grass_%d" % i, p["moss"], None, loc=(x, y, z), r1=0.08, depth=0.2, verts=5)
        cone("grass_b%d" % i, p["moss"], None, loc=(x + 0.05, y, z), r1=0.05, depth=0.15, rot=(0, 20, 0), verts=5)
    for i, (x, y) in enumerate(((0.38, 0.82), (-0.42, 0.85), (0.2, 0.9))):
        blob("pebble_%d" % i, p["rock"], None, loc=(x, y, 0.03), size=(0.07, 0.06, 0.04), segs=8)


def leaf_pile():
    p = P()
    blob("heap", mat("leaf_base", hexc("#b86a28"), rough=0.95), None, loc=(0, 0, -0.05), size=(1.0, 1.0, 0.4), segs=14)
    cols = [mat("leaf_a", hexc("#e8892e"), rough=0.85), mat("leaf_b", hexc("#d8502a"), rough=0.85),
            mat("leaf_c", hexc("#f0c040"), rough=0.85), mat("leaf_d", hexc("#9a5a2a"), rough=0.85)]
    rnd = random.Random(7)
    for i in range(34):
        a = rnd.uniform(0, math.tau)
        r = math.sqrt(rnd.uniform(0.0, 0.85))
        h = -0.05 + 0.4 * math.sqrt(max(0.0, 1 - r * r))
        tilt = math.degrees(math.atan2(0.4 * r, math.sqrt(max(0.05, 1 - r * r))))
        blob("leaf_%d" % i, cols[i % 4], None, loc=(math.cos(a) * r, math.sin(a) * r, h + 0.02),
             size=(0.2, 0.1, 0.02), rot=(rnd.uniform(-20, 20), tilt * 0.8, math.degrees(a) + rnd.uniform(-40, 40)), segs=8)
        cone("stem_%d" % i, cols[3], None, loc=(math.cos(a) * r, math.sin(a) * r, h + 0.02), r1=0.012, depth=0.07, rot=(0, 90, math.degrees(a)), verts=4)
    for i in range(3):
        a = i * 2.1
        cyl("twig_%d" % i, p["wood_dark"], None, loc=(math.cos(a) * 0.4, math.sin(a) * 0.4, 0.2), r=0.015, depth=0.35, rot=(80, 0, math.degrees(a)), verts=5)


def lamp_post():
    p = P()
    cyl("base", p["wood_dark"], None, loc=(0, 0, 0), r=0.24, depth=0.08, verts=12)
    cyl("foot", p["brass"], None, loc=(0, 0, 0.08), r=0.16, depth=0.1, verts=12)
    cone("foot_flare", p["brass"], None, loc=(0, 0, 0.18), r1=0.12, r2=0.06, depth=0.16, verts=12)
    cyl("post", p["brass"], None, loc=(0, 0, 0.3), r=0.055, depth=1.8, verts=12)
    for i, z in enumerate((0.7, 1.4)):
        torus("band_%d" % i, p["copper"], None, loc=(0, 0, z), major=0.065, minor=0.022)
    # Gauge on the post: steampunk timer dial for the lamp schedule.
    gp = pivot("Gauge", (0, 0.07, 1.15), None)
    cyl("gauge", p["brass"], gp, loc=(0, 0, 0), r=0.11, depth=0.04, rot=(-90, 0, 0), verts=14)
    cyl("gauge_face", p["cream"], gp, loc=(0, 0.035, 0), r=0.09, depth=0.01, rot=(-90, 0, 0), verts=14)
    box("gauge_hand", p["red"], gp, loc=(0.02, 0.05, 0.03), size=(0.008, 0.004, 0.05), rot=(0, -35, 0), bevel=0)
    # Cage and globe.
    cyl("cup", p["brass"], None, loc=(0, 0, 2.03), r=0.16, depth=0.06, verts=12)
    blob("globe", mat("globe_glow", hexc("#ffd890"), rough=0.2, emit=2.5), None, loc=(0, 0, 2.3), size=(0.22, 0.22, 0.24), segs=14)
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4
        cyl("bar_%d" % i, p["brass"], None, loc=(math.cos(a) * 0.2, math.sin(a) * 0.2, 2.06), r=0.014, depth=0.5, verts=5)
    torus("cage_ring", p["brass"], None, loc=(0, 0, 2.3), major=0.225, minor=0.016)
    cone("roof", p["teal"], None, loc=(0, 0, 2.54), r1=0.28, r2=0.04, depth=0.18, verts=12)
    blob("finial", p["brass"], None, loc=(0, 0, 2.74), size=(0.05, 0.05, 0.05), segs=8)


def perch():
    p = P()
    cyl("base", p["wood_dark"], None, loc=(0, 0, 0), r=0.4, depth=0.1, verts=14)
    torus("base_ring", p["brass"], None, loc=(0, 0, 0.1), major=0.36, minor=0.025)
    cyl("trunk", p["wood"], None, loc=(0, 0, 0.1), r=0.1, depth=1.62, verts=10)
    for i, z in enumerate((0.45, 0.5, 0.55)):
        torus("rope_%d" % i, mat("rope", hexc("#d9b77a"), rough=0.95), None, loc=(0, 0, z), major=0.105, minor=0.02)
    br = pivot("Branch", (0, 0, 1.65), None)
    cyl("branch", p["wood"], br, loc=(-0.95, 0, 0), r=0.08, depth=1.9, rot=(0, 90, 0), verts=10)
    blob("joint", p["brass"], br, size=(0.13, 0.13, 0.1), segs=10)
    for side, sx in (("L", 1), ("R", -1)):
        cyl("end_" + side, p["brass"], br, loc=(0.95 * sx, 0, 0), r=0.09, depth=0.05, rot=(0, 90 * sx, 0), verts=10)
        for k in range(3):
            blob("leaf_%s%d" % (side, k), p["moss"], br, loc=(0.82 * sx, (k - 1) * 0.1, 0.12 + 0.04 * (k % 2)), size=(0.12, 0.07, 0.05), rot=(0, 0, 40 * (k - 1)), segs=8)
    cyl("low_branch", p["wood"], None, loc=(0, 0, 1.0), r=0.05, depth=0.5, rot=(0, -70, 0), verts=8)


def shell_tray():
    p = P()
    box("tray", p["wood_dark"], None, loc=(0, 0, 0.06), size=(0.8, 0.4, 0.06), bevel=0.3)
    for side, sy in (("F", 1), ("B", -1)):
        box("edge_" + side, p["wood"], None, loc=(0, 0.38 * sy, 0.15), size=(0.8, 0.03, 0.06), bevel=0.3)
    for side, sx in (("L", 1), ("R", -1)):
        box("edge_" + side, p["wood"], None, loc=(0.78 * sx, 0, 0.15), size=(0.03, 0.4, 0.06), bevel=0.3)
    for cx in (-1, 1):
        for cy in (-1, 1):
            box("corner_%d_%d" % (cx, cy), p["brass"], None, loc=(0.78 * cx, 0.38 * cy, 0.16), size=(0.04, 0.04, 0.07), bevel=0.3)
    box("sand", mat("sand", hexc("#ecd39a"), rough=1.0), None, loc=(0, 0, 0.13), size=(0.75, 0.35, 0.03), bevel=0.4)
    pink = mat("shell_pink", hexc("#f2b6a8"), rough=0.4)
    cream = p["cream"]
    orange = mat("shell_orange", hexc("#f0a060"), rough=0.4)
    # Spiral whelk.
    w = pivot("Whelk", (-0.48, 0, 0.17), None, rot=(-15, 0, 0))
    for k in range(4):
        blob("whelk_%d" % k, cream if k % 2 == 0 else pink, w, loc=(0, 0, 0.05 * k), size=(0.12 - 0.025 * k, 0.12 - 0.025 * k, 0.06), segs=10)
    cone("whelk_tip", pink, w, loc=(0, 0, 0.18), r1=0.04, depth=0.08, verts=8)
    blob("whelk_mouth", mat("shell_inner", hexc("#fbe0d0"), rough=0.3), w, loc=(0.05, 0.06, -0.02), size=(0.06, 0.04, 0.07), segs=8)
    # Scallop fan.
    s = pivot("Scallop", (0, 0.05, 0.16), None, rot=(-55, 0, 0), )
    for k in range(7):
        a = math.radians(-60 + 20 * k)
        box("rib_%d" % k, orange if k % 2 else pink, s, loc=(math.sin(a) * 0.13, 0, math.cos(a) * 0.13), size=(0.045, 0.018, 0.14), rot=(0, math.degrees(a), 0), bevel=0.5)
    blob("hinge", orange, s, loc=(0, 0, -0.01), size=(0.06, 0.02, 0.03), segs=8)
    # Big conch.
    c = pivot("Conch", (0.46, 0, 0.24), None, rot=(0, -70, 30))
    blob("conch_body", orange, c, size=(0.15, 0.14, 0.15), segs=12)
    cone("conch_spire", pink, c, loc=(0, 0, 0.08), r1=0.1, depth=0.16, verts=10)
    cone("conch_end", pink, c, loc=(0, 0, -0.08), r1=0.08, depth=0.16, rot=(180, 0, 0), verts=10)
    blob("conch_lip", mat("shell_inner", hexc("#fbe0d0"), rough=0.3), c, loc=(0, 0.1, 0), size=(0.09, 0.04, 0.12), segs=10)


def _rock(name, m, loc, size, rot=(0, 0, 0)):
    return box(name, m, None, loc=loc, size=size, rot=rot, bevel=0.45)


def ledge():
    p = P()
    _rock("base", p["rock_dark"], (0, 0, 0.35), (0.48, 0.6, 0.36), rot=(0, 0, 6))
    _rock("pillar", p["rock"], (0.05, -0.05, 0.95), (0.36, 0.55, 0.32), rot=(0, 0, -8))
    _rock("slab", p["rock"], (0, 0, 1.42), (0.92, 0.64, 0.14), rot=(0, 2, 4))
    _rock("step", p["rock_dark"], (0.6, 0.2, 0.16), (0.24, 0.26, 0.16), rot=(0, 0, 20))
    _rock("step2", p["rock"], (-0.55, -0.2, 0.12), (0.2, 0.22, 0.12), rot=(0, 0, -15))
    for i, (x, y) in enumerate(((-0.5, 0.2), (0.3, -0.3), (0.65, 0.35))):
        blob("moss_%d" % i, p["moss"], None, loc=(x, y, 1.56), size=(0.22, 0.18, 0.05), segs=10)
    blob("moss_low", p["moss"], None, loc=(0.6, 0.2, 0.32), size=(0.14, 0.12, 0.04), segs=8)


def den():
    p = P()
    _rock("wall_L", p["rock"], (-0.6, 0, 0.46), (0.26, 0.6, 0.46), rot=(0, -4, 5))
    _rock("wall_R", p["rock"], (0.6, 0, 0.46), (0.26, 0.6, 0.46), rot=(0, 4, -5))
    _rock("back", p["rock_dark"], (0, -0.5, 0.46), (0.45, 0.14, 0.46))
    _rock("roof", p["rock"], (0, 0.02, 1.02), (0.9, 0.66, 0.17), rot=(3, 0, 2))
    box("dark", p["hole"], None, loc=(0, -0.2, 0.42), size=(0.38, 0.3, 0.4), bevel=0.3)
    blob("bedding", mat("straw", hexc("#e3c06a"), rough=1.0), None, loc=(0, 0.05, 0.03), size=(0.32, 0.36, 0.06), segs=10)
    for i, (x, y) in enumerate(((-0.4, 0.1), (0.35, -0.2), (0.0, 0.35))):
        blob("moss_%d" % i, p["moss"], None, loc=(x, y, 1.18), size=(0.24, 0.18, 0.05), segs=10)
    _rock("pebble", p["rock_dark"], (0.85, 0.45, 0.1), (0.14, 0.12, 0.1), rot=(0, 0, 25))


BUILDERS = {
    "fence_10": lambda: fence(10.0),
    "fence_3": lambda: fence(3.0, gate_end=True),
    "feeding_bowl": feeding_bowl,
    "food_crate": food_crate,
    "basin": basin,
    "nook_planks": nook_planks,
    "burrow": burrow,
    "leaf_pile": leaf_pile,
    "lamp_post": lamp_post,
    "perch": perch,
    "shell_tray": shell_tray,
    "ledge": ledge,
    "den": den,
}


def main(ids):
    os.makedirs(OUT, exist_ok=True)
    for sid in ids or list(BUILDERS):
        kit.reset()
        BUILDERS[sid]()
        _lighten()
        kit.export(os.path.join(OUT, sid + ".glb"))
        tris = sum(sum(len(pl.vertices) - 2 for pl in o.evaluated_get(bpy.context.evaluated_depsgraph_get()).data.polygons)
                   for o in bpy.data.objects if o.type == "MESH")
        print("built", sid, "tris", tris)


if __name__ == "__main__":
    main(sys.argv[1:])
