"""Build the hands-on care props (wood + brass, ship-board look).

    /opt/tools/venv/bin/python -I tools/art/care/build.py [name ...]

Writes game/assets/care/<name>.glb (set CARE_OUT to change the folder).
Conventions as the other props: 1 unit = 1 m, base centre at the origin, front
faces +Y in Blender (= -Z in Godot). Static meshes, no animation.

Every prop is one `Body` mesh plus, where gameplay moves or tints a part, a
separate named node (origin at its pivot):
  bucket       Fill     water column, origin on the bucket floor: scale y = level
                        (0..1); the tub tapers, so for a part-full bucket also
                        scale x and z by 0.8 + 0.2 * level
  food_bowl    Bowl, Food (generic heap, tint it) and Food_<food id> (one per
               enclosure food option; show the one that matches, hide the rest)
  lamp_dial    Needle   origin at the dial centre, points up; rotate around z
  towel        Towel    folded striped towel for the treatment table top
Material names say what they are (wood, brass, cloth, water ...) so LookToonify
picks the right toon look.
"""
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "creature_art"))
import bpy  # noqa: E402
import kit  # noqa: E402
from kit import blob, box, cone, cyl, hexc, mat  # noqa: E402

OUT = os.environ.get("CARE_OUT") or os.path.join(HERE, "..", "..", "..", "game", "assets", "care")

FOODS = ["fish", "insects", "berries", "whole_fish", "fresh_greens", "lichen", "shellfish", "sea_greens",
         "scraps", "grain", "nuts", "worms_grubs", "small_prey", "milk_bottle", "night_nectar", "cloud_moss",
         "sky_plankton"]
NOOKS = ["burrow", "leaves", "high_branch", "spare_shells", "rock_ledge", "rock_den", "tree_hollow",
         "tall_cover", "ground_nest", "sand_haulout", "roof_eaves", "basking_rock", "boiler_nook", "cloud_canopy"]

_n = [0]


def nm(base):
    _n[0] += 1
    return "%s_%d" % (base, _n[0])


def P():
    return dict(
        wood=mat("wood_honey", hexc("#c98a4b"), rough=0.7),
        wood_dark=mat("wood_dark", hexc("#8a5a32"), rough=0.75),
        wood_light=mat("wood_light", hexc("#e0aa66"), rough=0.7),
        brass=mat("brass", hexc("#e0a83a"), rough=0.3, metal=0.85),
        copper=mat("copper", hexc("#c8693a"), rough=0.35, metal=0.8),
        iron=mat("metal_iron", hexc("#4a4f58"), rough=0.5, metal=0.6),
        teal=mat("paint_teal", hexc("#1f7480"), rough=0.55),
        red=mat("paint_red", hexc("#b8402e"), rough=0.55),
        cream=mat("cloth_cream", hexc("#f4e8cf"), rough=0.8),
        rope=mat("rope", hexc("#c9a46a"), rough=0.9),
        paper=mat("paper_tag", hexc("#efe2c2"), rough=0.9),
        straw=mat("straw_bristles", hexc("#d9a845"), rough=0.9),
        water=mat("water", hexc("#3f8fcf"), rough=0.12),
        rock=mat("rock", hexc("#8a90a0"), rough=0.85),
        rock_warm=mat("rock_warm", hexc("#a68c74"), rough=0.85),
        earth=mat("earth", hexc("#7a5234"), rough=0.95),
        hole=mat("hole", hexc("#1d140e"), rough=1.0),
        moss=mat("moss", hexc("#7aa84a"), rough=0.9),
        leaf=mat("leaf_orange", hexc("#d9832a"), rough=0.85),
        leaf2=mat("leaf_red", hexc("#b8532a"), rough=0.85),
        leaf3=mat("leaf_yellow", hexc("#e2b23c"), rough=0.85),
        green=mat("leaf_green", hexc("#5a9e3c"), rough=0.85),
        green_d=mat("leaf_green_dark", hexc("#3d7a35"), rough=0.85),
        shell=mat("shell_cream", hexc("#f2dcc4"), rough=0.5),
        shell_pink=mat("shell_pink", hexc("#f2b6a8"), rough=0.5),
        sand=mat("sand", hexc("#ecd39a"), rough=1.0),
        dung=mat("droppings", hexc("#6b4a2c"), rough=0.95),
        dung_d=mat("droppings_dark", hexc("#4e3420"), rough=0.95),
        white=mat("cloth_white", hexc("#f7f3ea"), rough=0.85),
    )


# --- Shapes ------------------------------------------------------------------

def tor(name, m, loc=(0, 0, 0), major=0.1, minor=0.02, rot=(0, 0, 0), scale=(1, 1, 1), segs=16, rings=6):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=segs, minor_segments=rings)
    return kit._finish(bpy.context.object, name, m, None, loc, rot, scale)


def rod(name, m, a, b, r=0.02, verts=8):
    """A cylinder from point a to point b."""
    ax, ay, az = a
    bx, by, bz = b
    dx, dy, dz = bx - ax, by - ay, bz - az
    ln = math.sqrt(dx * dx + dy * dy + dz * dz)
    pitch = math.degrees(math.acos(max(-1, min(1, dz / ln))))
    yaw = math.degrees(math.atan2(dy, dx)) - 90
    o = cyl(name, m, None, loc=(0, 0, 0), r=r, depth=ln, verts=verts)
    o.rotation_mode = "XYZ"  # X tilt first, then Z yaw
    o.rotation_euler = (math.radians(-pitch), 0, math.radians(yaw))
    o.location = a
    return o


def rock(name, m, loc, size, seed=0, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=1.0)
    o = bpy.context.object
    rnd = random.Random(seed)
    for v in o.data.vertices:
        v.co *= 1.0 + rnd.uniform(-0.12, 0.12)
        if v.co.z < -0.55:
            v.co.z = -0.55
    o = kit._finish(o, name, m, None, loc, rot, size, smooth=False)
    return o


def hollow(obj, thick=0.014):
    """Open the top of a cone/cylinder (drop the highest cap) and give it wall thickness."""
    import bmesh
    me = obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    top = max(v.co.z for v in bm.verts)
    caps = [f for f in bm.faces if all(abs(v.co.z - top) < 1e-5 for v in f.verts)]
    bmesh.ops.delete(bm, geom=caps, context="FACES")
    bm.to_mesh(me)
    bm.free()
    m = obj.modifiers.new("wall", "SOLIDIFY")
    m.thickness = thick
    m.offset = -1
    return obj


def leaf_blade(name, m, loc, length=0.12, width=0.05, rot=(0, 0, 0)):
    return blob(name, m, None, loc=loc, size=(width, length, 0.008), rot=rot, segs=8)


# --- Grouping ----------------------------------------------------------------

def _objs():
    return set(o.name for o in bpy.data.objects)


def part(node_name, fn, pivot=(0, 0, 0)):
    """Build fn() and join what it made into one mesh `node_name`, origin at pivot."""
    before = _objs()
    fn()
    new = [bpy.data.objects[n] for n in _objs() - before]
    _join(new, node_name, pivot)


def _join(objs, name, pivot):
    meshes = [o for o in objs if o.type == "MESH"]
    if not meshes:
        return None
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.convert(target="MESH")
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for v in obj.data.vertices:
        v.co.x -= pivot[0]
        v.co.y -= pivot[1]
        v.co.z -= pivot[2]
    obj.location = pivot
    obj.name = name
    obj.data.name = name
    obj["care_part"] = 1
    return obj


def finish_body():
    """Join every mesh that isn't already a named part into `Body`."""
    rest = [o for o in bpy.data.objects if o.type == "MESH" and "care_part" not in o]
    _join(rest, "Body", (0, 0, 0))
    for o in [o for o in bpy.data.objects if o.type != "MESH"]:
        bpy.data.objects.remove(o)


def _lighten():
    for o in bpy.data.objects:
        for m in getattr(o, "modifiers", []):
            if m.type == "BEVEL":
                m.segments = 2


# --- Props -------------------------------------------------------------------
# Sizes follow the code placeholders (care_source.gd, care_item.gd,
# treatment_table.gd, enclosure.gd) so the colliders still fit.

def pump():
    """0.8 x 0.8 base, ~1.4 tall. Spout, taps and lever face front (-Z in Godot)."""
    p = P()
    box("base", p["wood_dark"], None, loc=(0, 0, 0.06), size=(0.4, 0.4, 0.06), bevel=0.25)
    box("base_top", p["wood"], None, loc=(0, 0, 0.14), size=(0.32, 0.32, 0.03), bevel=0.3)
    for cx in (-1, 1):
        for cy in (-1, 1):
            blob(nm("bolt"), p["brass"], None, loc=(0.34 * cx, 0.34 * cy, 0.125), size=(0.03, 0.03, 0.02), segs=8)
    cyl("barrel", p["brass"], None, loc=(0, 0, 0.17), r=0.17, depth=0.9, verts=18)
    for z in (0.24, 0.6, 1.0):
        tor(nm("hoop"), p["copper"], loc=(0, 0, z), major=0.175, minor=0.022)
    cone("cap", p["brass"], None, loc=(0, 0, 1.07), r1=0.19, r2=0.1, depth=0.1, verts=18)
    blob("knob", p["copper"], None, loc=(0, 0, 1.19), size=(0.06, 0.06, 0.05), segs=10)
    # Spout curving forward over the bucket spot.
    rod("spout", p["brass"], (0, 0.12, 0.88), (0, 0.38, 0.88), r=0.055, verts=12)
    cone("spout_mouth", p["brass"], None, loc=(0, 0.4, 0.9), r1=0.065, r2=0.075, depth=0.12, rot=(180, 0, 0), verts=12)
    tor("spout_ring", p["copper"], loc=(0, 0.26, 0.88), major=0.062, minor=0.014, rot=(90, 0, 0))
    # Lever: a pivot block on top, handle swinging back and up.
    box("lever_block", p["copper"], None, loc=(0, -0.06, 1.17), size=(0.04, 0.08, 0.05), bevel=0.3)
    rod("lever", p["wood_dark"], (0, 0.08, 1.15), (0, -0.42, 1.42), r=0.03)
    blob("lever_grip", p["wood"], None, loc=(0, -0.44, 1.43), size=(0.045, 0.07, 0.045), segs=10)
    # Four coloured tap wheels (fresh, sea, mud, dust): many kinds of water.
    cols = ["#87d9ef", "#19619b", "#6b4a2e", "#d59950"]
    for i, hx in enumerate(cols):
        a = math.radians(-60 + i * 40)
        x, y = math.sin(a) * 0.19, math.cos(a) * 0.19
        rod(nm("tap_stem"), p["brass"], (x * 0.9, y * 0.9, 0.62), (x * 1.25, y * 1.25, 0.62), r=0.018, verts=6)
        tm = mat("paint_tap_%d" % i, hexc(hx), rough=0.5)
        o = tor(nm("tap_wheel"), tm, loc=(x * 1.3, y * 1.3, 0.62), major=0.045, minor=0.014, segs=10, rings=5)
        o.rotation_euler = (math.radians(90), 0, -a)
        blob(nm("tap_hub"), p["brass"], None, loc=(x * 1.3, y * 1.3, 0.62), size=(0.018, 0.018, 0.018), segs=6)
    # Drip tray under the spout.
    cyl("tray", p["iron"], None, loc=(0, 0.42, 0.15), r=0.12, depth=0.03, verts=14)


def broom_rack():
    """0.9 wide, 0.3 deep, 1.5 tall wall rack with two brooms hanging in front."""
    p = P()
    for x in (-0.4, 0.4):
        box(nm("post"), p["wood_dark"], None, loc=(x, -0.04, 0.72), size=(0.045, 0.045, 0.72), bevel=0.25)
        box(nm("foot"), p["wood_dark"], None, loc=(x, 0.0, 0.03), size=(0.06, 0.15, 0.03), bevel=0.3)
        blob(nm("cap"), p["brass"], None, loc=(x, -0.04, 1.47), size=(0.05, 0.05, 0.035), segs=10)
    box("top_bar", p["wood"], None, loc=(0, -0.04, 1.3), size=(0.45, 0.05, 0.06), bevel=0.3)
    box("low_bar", p["wood"], None, loc=(0, -0.04, 0.32), size=(0.45, 0.04, 0.04), bevel=0.3)
    box("sign", p["teal"], None, loc=(0, 0.015, 1.3), size=(0.16, 0.01, 0.04), bevel=0.3)
    for x in (-0.15, 0.15):
        rod(nm("peg"), p["brass"], (x, -0.0, 1.3), (x, 0.12, 1.32), r=0.015, verts=6)
        # Broom hanging head-down from the peg by its loop.
        tor(nm("loop"), p["rope"], loc=(x, 0.1, 1.27), major=0.03, minor=0.008, rot=(0, 90, 0), segs=10, rings=4)
        cyl(nm("stick"), p["wood_light"], None, loc=(x, 0.1, 0.3), r=0.022, depth=0.95, verts=8)
        tor(nm("band"), p["brass"], loc=(x, 0.1, 0.32), major=0.03, minor=0.01, segs=10, rings=4)
        cone(nm("bristles"), p["straw"], None, loc=(x, 0.1, 0.03), r1=0.12, r2=0.045, depth=0.28, verts=10,
             scale=(1, 0.45, 1))
        tor(nm("tie"), p["red"], loc=(x, 0.1, 0.22), major=0.065, minor=0.01, scale=(1, 0.5, 1), segs=10, rings=4)


def _kit_crate(p, w=0.275, d=0.225, h=0.11):
    """The little wooden crate every nook kit sits in (0.55 x 0.45 x 0.22)."""
    box(nm("crate"), p["wood"], None, loc=(0, 0, h), size=(w, d, h), bevel=0.15)
    box(nm("crate_inner"), p["wood_dark"], None, loc=(0, 0, h * 2 - 0.005), size=(w - 0.03, d - 0.03, 0.01), bevel=0)
    for sx in (-1, 1):
        box(nm("slat"), p["wood_light"], None, loc=(0, sy_ := sx * (d + 0.005), h), size=(w * 0.98, 0.01, 0.03), bevel=0.3)
    for cx in (-1, 1):
        for cy in (-1, 1):
            box(nm("corner"), p["brass"], None, loc=(cx * (w - 0.01), cy * (d - 0.01), h * 2 - 0.02), size=(0.025, 0.025, 0.025), bevel=0.3)
    box(nm("tag"), p["paper"], None, loc=(w * 0.5, -(d + 0.012), h * 1.1), size=(0.06, 0.004, 0.035), bevel=0.2)


def nook_kit(kind):
    """A nook kit: crate (0.55 x 0.45, 0.22 tall) with what the nook is made of on top (up to ~0.42)."""
    p = P()
    _kit_crate(p)
    top = 0.22
    rnd = random.Random(hash(kind) & 0xffff)
    if kind == "burrow":
        blob("mound", p["earth"], None, loc=(0, 0, top), size=(0.24, 0.2, 0.15), segs=16)
        blob("hole", p["hole"], None, loc=(0, 0.13, top + 0.05), size=(0.08, 0.06, 0.07), segs=12)
        for i in range(4):
            blob(nm("clod"), p["moss"], None, loc=(rnd.uniform(-0.18, 0.18), rnd.uniform(-0.15, 0.05), top + 0.12), size=(0.05, 0.04, 0.02), segs=8)
    elif kind == "leaves":
        for i in range(16):
            m = [p["leaf"], p["leaf2"], p["leaf3"]][i % 3]
            a = rnd.uniform(0, math.tau)
            r = rnd.uniform(0, 0.16)
            leaf_blade(nm("leaf"), m, (math.cos(a) * r, math.sin(a) * r * 0.8, top + 0.02 + 0.13 * (1 - r / 0.18) * rnd.uniform(0.6, 1.0)),
                       length=0.09, width=0.05, rot=(rnd.uniform(-25, 25), rnd.uniform(-25, 25), rnd.uniform(0, 360)))
    elif kind == "high_branch":
        rod("branch", p["wood_dark"], (-0.32, -0.05, top + 0.04), (0.3, 0.05, top + 0.08), r=0.035)
        rod("fork", p["wood_dark"], (0.05, 0.0, top + 0.06), (0.2, -0.12, top + 0.2), r=0.022)
        rod("fork2", p["wood_dark"], (-0.12, -0.02, top + 0.05), (-0.22, 0.1, top + 0.18), r=0.018)
        for i in range(5):
            leaf_blade(nm("leaf"), p["green"], (rnd.uniform(-0.25, 0.25), rnd.uniform(-0.1, 0.1), top + 0.14 + rnd.uniform(0, 0.06)),
                       length=0.07, width=0.035, rot=(0, 0, rnd.uniform(0, 360)))
        tor("tie", p["rope"], loc=(0, 0, top + 0.06), major=0.05, minor=0.01, rot=(0, 90, 0), segs=10, rings=4)
    elif kind == "spare_shells":
        blob("sand", p["sand"], None, loc=(0, 0, top), size=(0.22, 0.17, 0.04), segs=14)
        for i in range(5):
            x, y = rnd.uniform(-0.15, 0.15), rnd.uniform(-0.1, 0.1)
            m = p["shell"] if i % 2 else p["shell_pink"]
            for k in range(3):
                blob(nm("whelk"), m, None, loc=(x, y, top + 0.04 + 0.035 * k), size=(0.06 - 0.016 * k, 0.06 - 0.016 * k, 0.03), segs=10)
    elif kind == "rock_ledge":
        for i, z in enumerate((0.0, 0.06, 0.12)):
            box(nm("slab"), p["rock"], None, loc=(0.02 * i, -0.02 * i, top + z + 0.03), size=(0.24 - 0.04 * i, 0.18 - 0.03 * i, 0.028), rot=(0, 0, 6 * i), bevel=0.4)
    elif kind == "rock_den":
        rock("rock_l", p["rock"], (-0.15, 0, top + 0.08), (0.1, 0.14, 0.12), seed=1)
        rock("rock_r", p["rock"], (0.15, 0, top + 0.08), (0.1, 0.14, 0.12), seed=2)
        rock("rock_top", p["rock"], (0, 0, top + 0.2), (0.24, 0.15, 0.06), seed=3)
        blob("den_dark", p["hole"], None, loc=(0, 0.02, top + 0.06), size=(0.06, 0.1, 0.06), segs=10)
    elif kind == "tree_hollow":
        o = cyl("log", p["wood_dark"], None, loc=(-0.24, 0, top + 0.13), r=0.12, depth=0.48, verts=12, rot=(0, 90, 0))
        cyl("hollow", p["hole"], None, loc=(0.245, 0, top + 0.13), r=0.085, depth=0.005, verts=12, rot=(0, 90, 0))
        tor("ring", p["wood_light"], loc=(0.242, 0, top + 0.13), major=0.1, minor=0.015, rot=(0, 90, 0), segs=12, rings=4)
        blob("moss", p["moss"], None, loc=(0, 0, top + 0.24), size=(0.15, 0.07, 0.025), segs=10)
    elif kind == "tall_cover":
        for i in range(14):
            x, y = rnd.uniform(-0.2, 0.2), rnd.uniform(-0.15, 0.15)
            h = rnd.uniform(0.22, 0.38)
            cone(nm("blade"), [p["green"], p["green_d"], p["moss"]][i % 3], None, loc=(x, y, top), r1=0.025, depth=h, verts=4,
                 rot=(rnd.uniform(-15, 15), rnd.uniform(-15, 15), 0), smooth=False)
    elif kind == "ground_nest":
        tor("nest", p["straw"], loc=(0, 0, top + 0.05), major=0.15, minor=0.06, scale=(1, 0.85, 0.8), segs=14, rings=6)
        blob("nest_bed", p["rope"], None, loc=(0, 0, top + 0.03), size=(0.14, 0.12, 0.03), segs=12)
        for i in range(10):
            a = rnd.uniform(0, math.tau)
            rod(nm("twig"), p["wood_dark"], (math.cos(a) * 0.12, math.sin(a) * 0.1, top + 0.08),
                (math.cos(a + 0.9) * 0.2, math.sin(a + 0.9) * 0.16, top + 0.06 + rnd.uniform(0, 0.05)), r=0.007, verts=4)
        blob("feather", p["white"], None, loc=(0.05, 0.02, top + 0.07), size=(0.05, 0.015, 0.008), rot=(0, 0, 30), segs=8)
    elif kind == "sand_haulout":
        blob("sack", p["cream"], None, loc=(0, 0, top + 0.08), size=(0.2, 0.15, 0.11), segs=14)
        cone("sack_neck", p["cream"], None, loc=(0.12, 0, top + 0.12), r1=0.06, r2=0.03, depth=0.12, rot=(0, 60, 0), verts=10)
        tor("sack_tie", p["rope"], loc=(0.19, 0, top + 0.16), major=0.03, minor=0.01, rot=(0, 60, 0), segs=10, rings=4)
        blob("spill", p["sand"], None, loc=(-0.12, 0.08, top + 0.01), size=(0.12, 0.08, 0.03), segs=10)
    elif kind == "roof_eaves":
        for side in (-1, 1):
            box(nm("roof"), p["red"], None, loc=(side * 0.1, 0, top + 0.12), size=(0.12, 0.2, 0.015), rot=(0, side * 35, 0), bevel=0.4)
        box("ridge", p["wood_dark"], None, loc=(0, 0, top + 0.2), size=(0.02, 0.21, 0.02), bevel=0.3)
        for y in (-0.16, 0.16):
            box(nm("gable"), p["wood"], None, loc=(0, y, top + 0.07), size=(0.14, 0.01, 0.07), bevel=0.2)
    elif kind == "basking_rock":
        rock("rock", p["rock_warm"], (0, 0, top + 0.06), (0.22, 0.17, 0.11), seed=7)
        blob("sun_spot", p["leaf3"], None, loc=(0.03, -0.02, top + 0.15), size=(0.06, 0.05, 0.01), segs=10)
    elif kind == "boiler_nook":
        cyl("boiler", p["copper"], None, loc=(0, 0, top), r=0.13, depth=0.18, verts=14)
        blob("dome", p["copper"], None, loc=(0, 0, top + 0.18), size=(0.13, 0.13, 0.06), segs=14)
        tor("boiler_band", p["brass"], loc=(0, 0, top + 0.08), major=0.133, minor=0.012, segs=14, rings=4)
        cyl("gauge", p["brass"], None, loc=(0, 0.13, top + 0.12), r=0.04, depth=0.02, rot=(-90, 0, 0), verts=10)
        cyl("gauge_face", p["cream"], None, loc=(0, 0.15, top + 0.12), r=0.032, depth=0.004, rot=(-90, 0, 0), verts=10)
        rod("pipe", p["brass"], (0.1, 0, top + 0.2), (0.22, 0, top + 0.3), r=0.018, verts=6)
        blob("blanket", p["red"], None, loc=(-0.15, 0.05, top + 0.03), size=(0.1, 0.12, 0.03), segs=10)
    elif kind == "cloud_canopy":
        for i, (x, y, s) in enumerate(((0, 0, 0.13), (0.13, 0.04, 0.09), (-0.13, -0.02, 0.1), (0.03, 0.1, 0.08))):
            blob(nm("puff"), p["white"], None, loc=(x, y, top + 0.1 + (0.04 if i == 0 else 0)), size=(s, s, s * 0.8), segs=12)
        for x in (-0.2, 0.2):
            rod(nm("hoop_rod"), p["brass"], (x, 0, top), (x, 0, top + 0.1), r=0.01, verts=6)


def pantry():
    """0.9 x 0.9, 0.7 tall food crate with the lid propped open and food showing."""
    p = P()
    box("crate", p["wood"], None, loc=(0, 0, 0.3), size=(0.45, 0.45, 0.3), bevel=0.06)
    for z in (0.12, 0.48):
        for sy in (-1, 1):
            box(nm("slat"), p["wood_light"], None, loc=(0, sy * 0.455, z), size=(0.44, 0.012, 0.05), bevel=0.3)
        for sx in (-1, 1):
            box(nm("slat"), p["wood_light"], None, loc=(sx * 0.455, 0, z), size=(0.012, 0.44, 0.05), bevel=0.3)
    for cx in (-1, 1):
        for cy in (-1, 1):
            box(nm("corner"), p["brass"], None, loc=(cx * 0.44, cy * 0.44, 0.3), size=(0.025, 0.025, 0.3), bevel=0.3)
    box("inside", p["wood_dark"], None, loc=(0, 0, 0.59), size=(0.41, 0.41, 0.01), bevel=0)
    # Lid propped open towards the back.
    box("lid", p["wood"], None, loc=(0, -0.52, 0.78), size=(0.46, 0.03, 0.2), rot=(-20, 0, 0), bevel=0.3)
    box("lid_band", p["brass"], None, loc=(0, -0.495, 0.86), size=(0.465, 0.034, 0.02), rot=(-20, 0, 0), bevel=0.3)
    box("label", p["teal"], None, loc=(0, 0.47, 0.3), size=(0.2, 0.01, 0.07), bevel=0.3)
    box("label_text", p["cream"], None, loc=(0, 0.48, 0.3), size=(0.14, 0.004, 0.018), bevel=0.2)
    # Food: sacks, fish, apples, berries, greens.
    blob("sack", p["cream"], None, loc=(-0.2, -0.15, 0.68), size=(0.16, 0.14, 0.14), segs=14)
    tor("sack_tie", p["rope"], loc=(-0.2, -0.15, 0.8), major=0.04, minor=0.012, segs=10, rings=4)
    blob("grain", mat("food_grain", hexc("#e6c873"), rough=0.9), None, loc=(-0.2, -0.15, 0.82), size=(0.05, 0.05, 0.02), segs=10)
    fish = mat("food_fish", hexc("#a9bccb"), rough=0.4)
    for i, (x, y) in enumerate(((0.12, -0.18), (0.22, -0.08))):
        blob(nm("fish"), fish, None, loc=(x, y, 0.64), size=(0.05, 0.16, 0.04), rot=(0, 0, 25 + i * 15), segs=12)
        cone(nm("tail"), fish, None, loc=(x - 0.05 - i * 0.02, y - 0.14, 0.64), r1=0.04, depth=0.06, rot=(90, 0, 25 + i * 15), verts=6, scale=(1, 0.3, 1))
    berry = mat("food_berries", hexc("#b8264f"), rough=0.5)
    for i in range(7):
        blob(nm("berry"), berry, None, loc=(0.18 + 0.05 * math.cos(i), 0.2 + 0.05 * math.sin(i * 1.7), 0.63 + 0.02 * (i % 2)), size=(0.035, 0.035, 0.035), segs=8)
    for i, (x, y) in enumerate(((-0.25, 0.2), (-0.1, 0.25), (-0.05, 0.08))):
        leaf_blade(nm("greens"), p["green"], (x, y, 0.64), length=0.1, width=0.06, rot=(10, 15, i * 60))
    apple = mat("food_apple", hexc("#d8452e"), rough=0.5)
    for i, (x, y) in enumerate(((0.05, 0.05), (0.0, 0.2))):
        blob(nm("apple"), apple, None, loc=(x, y, 0.66), size=(0.065, 0.065, 0.06), segs=10)


def nook_store():
    """1.6 wide, 0.6 deep, 1.4 tall open shelf (Nell's store) with kits on two shelves."""
    p = P()
    for x in (-0.78, 0.78):
        box(nm("side"), p["wood_dark"], None, loc=(x, 0, 0.7), size=(0.035, 0.3, 0.7), bevel=0.3)
        for y in (-0.27, 0.27):
            blob(nm("cap"), p["brass"], None, loc=(x, y, 1.41), size=(0.04, 0.04, 0.025), segs=8)
    for z in (0.08, 0.5, 1.1):
        box(nm("shelf"), p["wood"], None, loc=(0, 0, z), size=(0.76, 0.3, 0.03), bevel=0.3)
        box(nm("lip"), p["brass"], None, loc=(0, 0.3, z + 0.03), size=(0.74, 0.008, 0.012), bevel=0.3)
    box("top", p["wood_dark"], None, loc=(0, 0, 1.38), size=(0.8, 0.31, 0.025), bevel=0.3)
    box("sign", p["teal"], None, loc=(0, 0.3, 1.25), size=(0.3, 0.01, 0.07), bevel=0.3)
    box("sign_text", p["cream"], None, loc=(0, 0.312, 1.25), size=(0.22, 0.003, 0.02), bevel=0.2)
    # Mini kits: little crates with coloured contents.
    tones = [p["leaf"], p["rock"], p["shell"], p["earth"], p["green"], p["straw"], p["white"], p["copper"]]
    for i in range(8):
        row = i // 4
        x = -0.55 + (i % 4) * 0.37
        z = 0.53 if row == 0 else 1.13
        box(nm("kit"), p["wood_light"], None, loc=(x, 0.02, z + 0.07), size=(0.14, 0.12, 0.07), bevel=0.2)
        blob(nm("kit_fill"), tones[i], None, loc=(x, 0.02, z + 0.15), size=(0.11, 0.09, 0.06), segs=10)
    # Floor: a coil of rope and a stack of straw.
    tor("rope_coil", p["rope"], loc=(-0.45, 0.02, 0.15), major=0.13, minor=0.035, segs=14, rings=5)
    box("straw_bale", p["straw"], None, loc=(0.35, 0, 0.23), size=(0.25, 0.18, 0.12), bevel=0.25)
    tor("bale_band", p["rope"], loc=(0.35, 0, 0.23), major=0.17, minor=0.008, rot=(0, 90, 0), scale=(0.75, 1.1, 1), segs=12, rings=4)


def bucket():
    """Wooden bucket (r 0.2 top, 0.15 bottom, 0.36 tall) with a brass hoop handle.
    `Fill` is the water column, origin on the bucket floor (scale y for the level)."""
    p = P()
    hollow(cone("tub", p["wood"], None, loc=(0, 0, 0), r1=0.16, r2=0.205, depth=0.36, verts=18), 0.016)
    cyl("floor", p["wood_dark"], None, loc=(0, 0, 0.02), r=0.145, depth=0.01, verts=18)
    for z, r in ((0.06, 0.168), (0.3, 0.198)):
        tor(nm("hoop"), p["brass"], loc=(0, 0, z), major=r, minor=0.012, segs=18, rings=4)
    tor("rim", p["wood_dark"], loc=(0, 0, 0.36), major=0.2, minor=0.014, segs=18, rings=4)
    for sx in (-1, 1):
        blob(nm("ear"), p["brass"], None, loc=(sx * 0.205, 0, 0.32), size=(0.02, 0.03, 0.03), segs=8)
    tor("handle", p["iron"], loc=(0, 0, 0.32), major=0.205, minor=0.011, rot=(90, 0, 0), scale=(1, 1, 0.9), segs=20, rings=4)
    # Remove the lower half of the handle ring: a quick boolean-free trick, squash it upward instead.
    h = bpy.data.objects["handle"]
    for v in h.data.vertices:
        if v.co.y < 0:
            v.co.y *= 0.05
    part("Fill", lambda: cone("water", p["water"], None, loc=(0, 0, 0.02), r1=0.145, r2=0.183, depth=0.31, verts=18),
         pivot=(0, 0, 0.02))


def broom():
    """A broom lying on the ground along z (1.3 long), bristles at +Z in Godot (-Y here), like the placeholder."""
    p = P()
    # Placeholder: stick from z -0.75 to 0.45 (Godot), bristles centred at z 0.55. Godot +Z = Blender -Y.
    rod("stick", p["wood_light"], (0, 0.75, 0.06), (0, -0.42, 0.06), r=0.025)
    blob("stick_end", p["brass"], None, loc=(0, 0.76, 0.06), size=(0.03, 0.02, 0.03), segs=8)
    tor("hang_loop", p["rope"], loc=(0, 0.79, 0.06), major=0.03, minor=0.008, rot=(0, 90, 0), segs=10, rings=4)
    tor("band", p["brass"], loc=(0, -0.42, 0.06), major=0.04, minor=0.012, rot=(90, 0, 0), segs=10, rings=4)
    cone("head", p["straw"], None, loc=(0, -0.42, 0.06), r1=0.05, r2=0.17, depth=0.3, rot=(90, 0, 0), verts=12, scale=(1, 0.42, 1))
    o = bpy.data.objects["head"]
    o.scale = (1, 1, 1)
    for v in o.data.vertices:
        v.co.y *= 0.42
    tor("tie", p["red"], loc=(0, -0.5, 0.06), major=0.08, minor=0.01, rot=(90, 0, 0), scale=(1, 0.45, 1), segs=12, rings=4)


def _food(food, p, top, s=1.0):
    """What one food looks like as a heap in a bowl (centred, base at `top`)."""
    rnd = random.Random(sum(map(ord, food)))
    def M(name, hx, rough=0.6, metal=0.0, emit=0.0):
        return mat("food_" + name, hexc(hx), rough=rough, metal=metal, emit=emit)
    def spot(r=0.12):
        a = rnd.uniform(0, math.tau)
        d = math.sqrt(rnd.uniform(0, 1)) * r * s
        return math.cos(a) * d, math.sin(a) * d
    if food == "fish":
        m = M("eel", "#b9c7d1", 0.35)
        for i in range(7):
            x, y = spot(0.1)
            blob(nm("eel"), m, None, loc=(x, y, top + 0.02 * s + 0.015 * (i % 3) * s), size=(0.014 * s, 0.07 * s, 0.012 * s), rot=(0, 0, rnd.uniform(0, 180)), segs=8)
    elif food == "whole_fish":
        m = M("whole_fish", "#8fa7bb", 0.35)
        b = M("fish_belly", "#e3e8ea", 0.4)
        for i, (x, ang) in enumerate(((-0.05, 15), (0.06, -20))):
            blob(nm("fish"), m, None, loc=(x * s, 0, top + 0.04 * s + 0.03 * i * s), size=(0.045 * s, 0.13 * s, 0.035 * s), rot=(0, 0, ang), segs=12)
            blob(nm("belly"), b, None, loc=(x * s, 0, top + 0.028 * s + 0.03 * i * s), size=(0.035 * s, 0.1 * s, 0.02 * s), rot=(0, 0, ang), segs=10)
    elif food == "insects":
        m = M("insects", "#4a3826", 0.7)
        w = M("worm", "#c27a6a", 0.6)
        blob("heap", M("soil", "#6b4b30", 0.95), None, loc=(0, 0, top), size=(0.14 * s, 0.14 * s, 0.04 * s), segs=12)
        for i in range(8):
            x, y = spot(0.1)
            blob(nm("beetle"), m, None, loc=(x, y, top + 0.035 * s), size=(0.02 * s, 0.028 * s, 0.015 * s), rot=(0, 0, rnd.uniform(0, 180)), segs=8)
        for i in range(2):
            x, y = spot(0.08)
            tor(nm("worm"), w, loc=(x, y, top + 0.04 * s), major=0.03 * s, minor=0.008 * s, segs=10, rings=4)
    elif food == "worms_grubs":
        w = M("worm", "#d0857a", 0.6)
        g = M("grub", "#efe1c4", 0.6)
        sn = M("snail", "#a87a4a", 0.5)
        blob("heap", M("soil", "#6b4b30", 0.95), None, loc=(0, 0, top), size=(0.14 * s, 0.14 * s, 0.04 * s), segs=12)
        for i in range(4):
            x, y = spot(0.09)
            tor(nm("worm"), w, loc=(x, y, top + 0.04 * s), major=0.03 * s, minor=0.009 * s, rot=(rnd.uniform(-20, 20), 0, 0), segs=10, rings=4)
        for i in range(3):
            x, y = spot(0.1)
            blob(nm("grub"), g, None, loc=(x, y, top + 0.04 * s), size=(0.018 * s, 0.03 * s, 0.016 * s), rot=(0, 0, rnd.uniform(0, 180)), segs=8)
        tor("snail", sn, loc=(0.05 * s, -0.05 * s, top + 0.06 * s), major=0.022 * s, minor=0.013 * s, rot=(90, 0, 30), segs=10, rings=5)
    elif food == "berries":
        cols = [M("berries", "#b8264f", 0.45), M("berry_blue", "#3a4f9a", 0.45), M("berry_red", "#d8452e", 0.45)]
        for i in range(14):
            x, y = spot(0.11)
            blob(nm("berry"), cols[i % 3], None, loc=(x, y, top + 0.03 * s + 0.03 * s * (1 - math.hypot(x, y) / (0.12 * s))), size=(0.026 * s,) * 3, segs=8)
        leaf_blade("leaf", M("leaf_green", "#5a9e3c", 0.8), (0.04 * s, 0.03 * s, top + 0.07 * s), 0.05 * s, 0.025 * s, rot=(0, 0, 40))
    elif food in ("fresh_greens", "sea_greens", "lichen"):
        hx = {"fresh_greens": ["#6cbf45", "#4f9a3e"], "sea_greens": ["#2f7a4a", "#3f8f5a"], "lichen": ["#b5bd8a", "#9aa874"]}[food]
        ms = [M(food, hx[0], 0.8), M(food + "_dark", hx[1], 0.8)]
        for i in range(10):
            x, y = spot(0.08)
            if food == "lichen":
                rock(nm("crust"), ms[i % 2], (x, y, top + 0.02 * s), (0.04 * s, 0.035 * s, 0.02 * s), seed=i)
            elif food == "sea_greens":
                blob(nm("weed"), ms[i % 2], None, loc=(x, y, top + 0.03 * s), size=(0.015 * s, 0.07 * s, 0.01 * s), rot=(rnd.uniform(-30, 30), 0, rnd.uniform(0, 180)), segs=8)
            else:
                leaf_blade(nm("leaf"), ms[i % 2], (x, y, top + 0.035 * s), 0.06 * s, 0.035 * s, rot=(rnd.uniform(-35, 35), rnd.uniform(-35, 35), rnd.uniform(0, 360)))
    elif food == "shellfish":
        mus = M("mussel", "#2f3550", 0.35)
        crab = M("crab", "#d8643a", 0.5)
        for i in range(6):
            x, y = spot(0.1)
            blob(nm("mussel"), mus, None, loc=(x, y, top + 0.02 * s), size=(0.02 * s, 0.04 * s, 0.015 * s), rot=(0, 0, rnd.uniform(0, 180)), segs=8)
        blob("crab", crab, None, loc=(0, 0, top + 0.035 * s), size=(0.045 * s, 0.035 * s, 0.02 * s), segs=10)
        for sx in (-1, 1):
            blob(nm("claw"), crab, None, loc=(sx * 0.045 * s, 0.03 * s, top + 0.035 * s), size=(0.015 * s, 0.02 * s, 0.012 * s), segs=6)
    elif food == "scraps":
        cols = [M("scrap_crust", "#c9954f", 0.8), M("scrap_peel", "#d8b04a", 0.7), M("scrap_fish", "#a9bccb", 0.5)]
        for i in range(7):
            x, y = spot(0.1)
            box(nm("scrap"), cols[i % 3], None, loc=(x, y, top + 0.02 * s), size=(0.025 * s, 0.03 * s, 0.015 * s), rot=(rnd.uniform(-20, 20), 0, rnd.uniform(0, 180)), bevel=0.4)
    elif food == "grain":
        blob("heap", M("grain", "#e6c873", 0.9), None, loc=(0, 0, top), size=(0.13 * s, 0.13 * s, 0.06 * s), segs=14)
        seed_m = M("seed_dark", "#8a6a3a", 0.8)
        for i in range(8):
            x, y = spot(0.08)
            blob(nm("seed"), seed_m, None, loc=(x, y, top + 0.05 * s), size=(0.01 * s, 0.016 * s, 0.008 * s), rot=(0, 0, rnd.uniform(0, 180)), segs=6)
    elif food == "nuts":
        nut = M("nut", "#9a6a35", 0.6)
        cap = M("nut_cap", "#6a4a28", 0.9)
        for i in range(7):
            x, y = spot(0.1)
            z = top + 0.03 * s + 0.015 * s * (i % 2)
            blob(nm("acorn"), nut, None, loc=(x, y, z), size=(0.026 * s, 0.026 * s, 0.033 * s), segs=8)
            blob(nm("acorn_cap"), cap, None, loc=(x, y, z + 0.022 * s), size=(0.029 * s, 0.029 * s, 0.014 * s), segs=8)
    elif food == "small_prey":
        # A paper parcel tied with string (the vet wraps these).
        paper = M("parcel_paper", "#c8a477", 0.9)
        box("parcel", paper, None, loc=(0, 0, top + 0.035 * s), size=(0.08 * s, 0.06 * s, 0.035 * s), bevel=0.3)
        tor("string_a", mat("rope", hexc("#c9a46a"), rough=0.9), loc=(0, 0, top + 0.035 * s), major=0.07 * s, minor=0.005 * s, rot=(90, 0, 0), scale=(1.15, 1, 0.6), segs=12, rings=4)
        tor("string_b", mat("rope", hexc("#c9a46a"), rough=0.9), loc=(0, 0, top + 0.035 * s), major=0.06 * s, minor=0.005 * s, rot=(90, 0, 90), scale=(1.1, 1, 0.65), segs=12, rings=4)
    elif food == "milk_bottle":
        glass = M("milk", "#f6f3ea", 0.3)
        cyl("bottle", glass, None, loc=(0, 0, top), r=0.04 * s, depth=0.11 * s, verts=12)
        cone("bottle_neck", glass, None, loc=(0, 0, top + 0.11 * s), r1=0.04 * s, r2=0.022 * s, depth=0.03 * s, verts=12)
        cone("teat", M("teat", "#d98a6a", 0.6), None, loc=(0, 0, top + 0.14 * s), r1=0.022 * s, r2=0.008 * s, depth=0.04 * s, verts=10)
        tor("bottle_band", mat("brass", hexc("#e0a83a"), rough=0.3, metal=0.85), loc=(0, 0, top + 0.1 * s), major=0.041 * s, minor=0.006 * s, segs=12, rings=4)
    elif food == "night_nectar":
        jar = M("nectar", "#8a4fd0", 0.3)
        cyl("jar", jar, None, loc=(0, 0, top), r=0.045 * s, depth=0.07 * s, verts=12)
        cyl("jar_lid", mat("brass", hexc("#e0a83a"), rough=0.3, metal=0.85), None, loc=(0, 0, top + 0.07 * s), r=0.048 * s, depth=0.015 * s, verts=12)
        petal = M("night_petal", "#e0d4ff", 0.6)
        for i in range(5):
            a = i * math.tau / 5
            blob(nm("petal"), petal, None, loc=(0.08 * s + math.cos(a) * 0.02 * s, math.sin(a) * 0.02 * s, top + 0.015 * s), size=(0.02 * s, 0.01 * s, 0.006 * s), rot=(0, 0, math.degrees(a)), segs=6)
    elif food == "cloud_moss":
        m = [M("cloud_moss", "#dfe7ef", 0.9), M("cloud_moss_silver", "#b9c8d6", 0.7)]
        for i in range(6):
            x, y = spot(0.08)
            blob(nm("moss"), m[i % 2], None, loc=(x, y, top + 0.035 * s), size=(0.045 * s, 0.045 * s, 0.03 * s), segs=10)
    elif food == "sky_plankton":
        jelly = M("plankton_jelly", "#a6dcf0", 0.4)
        dots = M("plankton", "#6ec8ff", 0.4, emit=0.6)
        blob("jelly", jelly, None, loc=(0, 0, top), size=(0.13 * s, 0.13 * s, 0.045 * s), segs=14)
        for i in range(10):
            x, y = spot(0.09)
            blob(nm("speck"), dots, None, loc=(x, y, top + 0.04 * s), size=(0.012 * s,) * 3, segs=6)


def food_bowl():
    """Bowl (r 0.22 top, 0.17 bottom, 0.1 tall) as carried from the pantry.
    Nodes: Bowl, Food (generic heap, tint it), Food_<id> (one per food option)."""
    p = P()
    part("Bowl", lambda: (
        hollow(cone("bowl", p["wood"], None, loc=(0, 0, 0), r1=0.15, r2=0.22, depth=0.1, verts=18), 0.018),
        cyl("bowl_in", p["wood_dark"], None, loc=(0, 0, 0.015), r=0.14, depth=0.01, verts=18),
        tor("bowl_rim", p["brass"], loc=(0, 0, 0.1), major=0.215, minor=0.014, segs=18, rings=4),
        tor("bowl_foot", p["wood_dark"], loc=(0, 0, 0.01), major=0.15, minor=0.012, segs=16, rings=4),
    ))
    part("Food", lambda: blob("heap", mat("food_tint", hexc("#ffffff"), rough=0.8), None, loc=(0, 0, 0.05), size=(0.17, 0.17, 0.07), segs=16),
         pivot=(0, 0, 0.04))
    for f in FOODS:
        part("Food_" + f, lambda f=f: _food(f, p, 0.04, 1.3), pivot=(0, 0, 0.04))


def droppings():
    """Three small dark lumps (~0.3 across) like the pen placeholder; a bit of straw."""
    p = P()
    for i, (x, y, r) in enumerate(((0, 0, 0.075), (0.12, -0.08, 0.06), (-0.1, -0.1, 0.05))):
        blob(nm("lump"), p["dung"] if i != 1 else p["dung_d"], None, loc=(x, y, r * 0.45), size=(r, r * 0.9, r * 0.6), segs=10)
        blob(nm("lump_top"), p["dung_d"], None, loc=(x + 0.01, y, r * 0.85), size=(r * 0.55, r * 0.5, r * 0.4), segs=8)
    for i in range(3):
        rod(nm("straw"), p["straw"], (0.05 * i - 0.08, 0.08, 0.008), (0.05 * i + 0.02, 0.14, 0.01), r=0.005, verts=4)


def lamp_dial():
    """Brass dial (r 0.2) on a back plate; origin at the back centre, face towards -Z (Godot).
    `Needle` sits at the face centre, pointing up; turn it around its own z."""
    p = P()
    cyl("back", p["wood_dark"], None, loc=(0, 0, 0), r=0.22, depth=0.03, rot=(-90, 0, 0), verts=24)
    cyl("rim", p["brass"], None, loc=(0, 0.03, 0), r=0.205, depth=0.03, rot=(-90, 0, 0), verts=24)
    cyl("face", p["cream"], None, loc=(0, 0.055, 0), r=0.18, depth=0.006, rot=(-90, 0, 0), verts=24)
    tor("bezel", p["brass"], loc=(0, 0.06, 0), major=0.19, minor=0.014, rot=(90, 0, 0), segs=24, rings=5)
    # Seven tick marks over 270 degrees, sun at the top, moons by the ends.
    for i in range(7):
        a = math.radians(-135 + 45 * i)
        x, z = math.sin(a) * 0.145, math.cos(a) * 0.145
        box(nm("tick"), p["wood_dark"], None, loc=(x, 0.062, z), size=(0.008, 0.004, 0.022), rot=(0, math.degrees(a), 0), bevel=0)
    blob("sun", mat("paint_sun", hexc("#f2b33a"), rough=0.5), None, loc=(0, 0.062, 0.09), size=(0.025, 0.004, 0.025), segs=10)
    blob("moon", mat("paint_moon", hexc("#3d4f8a"), rough=0.5), None, loc=(0, 0.062, -0.09), size=(0.025, 0.004, 0.025), segs=10)
    for sx in (-1, 1):
        blob(nm("rivet"), p["copper"], None, loc=(sx * 0.2, 0.02, 0.0), size=(0.015, 0.012, 0.015), segs=6)
    # The needle: origin at the face centre; points up (Godot +Y).
    part("Needle", lambda: (
        box("needle_bar", p["red"], None, loc=(0, 0.072, 0.065), size=(0.012, 0.005, 0.075), bevel=0.3),
        cone("needle_tip", p["red"], None, loc=(0, 0.072, 0.135), r1=0.02, depth=0.035, verts=4, scale=(1, 0.25, 1), smooth=False),
        blob("needle_hub", p["brass"], None, loc=(0, 0.075, 0), size=(0.022, 0.01, 0.022), segs=10),
    ), pivot=(0, 0.072, 0))


def treatment_table():
    """Folding table 1.0 x 1.6, top at 0.85 (towel separate: towel.glb)."""
    p = P()
    box("top", p["wood"], None, loc=(0, 0, 0.81), size=(0.5, 0.8, 0.04), bevel=0.3)
    box("apron_l", p["wood_dark"], None, loc=(0.46, 0, 0.73), size=(0.02, 0.74, 0.05), bevel=0.3)
    box("apron_r", p["wood_dark"], None, loc=(-0.46, 0, 0.73), size=(0.02, 0.74, 0.05), bevel=0.3)
    for x in (-0.42, 0.42):
        for y in (-0.72, 0.72):
            box(nm("leg"), p["wood_dark"], None, loc=(x, y, 0.39), size=(0.035, 0.035, 0.39), bevel=0.3)
            cyl(nm("foot"), p["brass"], None, loc=(x, y, 0), r=0.04, depth=0.03, verts=10)
    for y in (-0.72, 0.72):
        box(nm("stretcher"), p["wood"], None, loc=(0, y, 0.2), size=(0.42, 0.02, 0.025), bevel=0.3)
    box("shelf", p["wood_light"], None, loc=(0, 0, 0.22), size=(0.4, 0.68, 0.015), bevel=0.3)
    for cx in (-1, 1):
        for cy in (-1, 1):
            box(nm("corner"), p["brass"], None, loc=(cx * 0.49, cy * 0.79, 0.81), size=(0.02, 0.02, 0.045), bevel=0.3)
    # Vet things on the shelf: a tin, a bandage roll and two bottles.
    cyl("tin", p["red"], None, loc=(-0.2, 0.3, 0.235), r=0.08, depth=0.1, verts=14)
    box("tin_cross", p["cream"], None, loc=(-0.2, 0.3, 0.338), size=(0.05, 0.015, 0.004), bevel=0)
    box("tin_cross2", p["cream"], None, loc=(-0.2, 0.3, 0.338), size=(0.015, 0.05, 0.004), bevel=0)
    cyl("roll", p["white"], None, loc=(0.15, -0.3, 0.27), r=0.045, depth=0.09, rot=(0, 90, 0), verts=12)
    for i, hx in enumerate(("#3f8f5a", "#8a4f2a")):
        bm = mat("glass_bottle_%d" % i, hexc(hx), rough=0.3)
        cyl(nm("bottle"), bm, None, loc=(0.15 + 0.1 * i, 0.25, 0.235), r=0.03, depth=0.11, verts=10)
        cyl(nm("cork"), p["wood_light"], None, loc=(0.15 + 0.1 * i, 0.25, 0.345), r=0.015, depth=0.025, verts=8)


def towel():
    """Folded towel pad, 0.8 x 1.1, 0.05 thick (Godot x, z), origin at its base. Node `Towel`."""
    p = P()
    teal_cloth = mat("cloth_towel", hexc("#8cc2b4"), rough=0.9)
    stripe = mat("cloth_stripe", hexc("#f4e8cf"), rough=0.9)
    part("Towel", lambda: (
        box("towel", teal_cloth, None, loc=(0, 0, 0.025), size=(0.4, 0.55, 0.025), bevel=0.5),
        box("stripe_a", stripe, None, loc=(0, 0.45, 0.026), size=(0.402, 0.03, 0.026), bevel=0.5),
        box("stripe_b", stripe, None, loc=(0, -0.45, 0.026), size=(0.402, 0.03, 0.026), bevel=0.5),
        box("fold", teal_cloth, None, loc=(0, -0.4, 0.06), size=(0.39, 0.12, 0.012), bevel=0.5),
    ))


PROPS = {
    "pump": pump, "broom_rack": broom_rack, "nook_store": nook_store, "pantry": pantry, "bucket": bucket,
    "broom": broom, "food_bowl": food_bowl, "droppings": droppings, "lamp_dial": lamp_dial,
    "treatment_table": treatment_table, "towel": towel,
}
for _k in NOOKS:
    PROPS["nook_kit_" + _k] = (lambda k: (lambda: nook_kit(k)))(_k)


def export(path):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_apply=True, export_animations=False,
                              export_yup=True, export_lights=False, export_cameras=False)


def main(names):
    os.makedirs(OUT, exist_ok=True)
    for name in names or list(PROPS):
        kit.reset()
        _n[0] = 0
        PROPS[name]()
        _lighten()
        finish_body()
        tris = 0
        for o in bpy.data.objects:
            if o.type == "MESH":
                tris += sum(len(pg.vertices) - 2 for pg in o.data.polygons)
        export(os.path.join(OUT, name + ".glb"))
        parts = sorted(o.name for o in bpy.data.objects)
        print("built %-26s nodes %s" % (name, ", ".join(parts) if len(parts) < 6 else "%d" % len(parts)))


if __name__ == "__main__":
    main(sys.argv[1:])
