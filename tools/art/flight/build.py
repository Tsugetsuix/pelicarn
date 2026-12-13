"""Build the flight props (winch, davit, hook, glider umbrella, salvage crate, ice shards).

    /opt/tools/venv/bin/python -I tools/art/flight/build.py [name ...]

Writes game/assets/flight/<name>.glb (set FLIGHT_OUT to change the folder).
1 unit = 1 m. Positions below are written in GODOT coordinates of the node that
the model replaces (G(x, y, z) converts to Blender), so the numbers can be
compared with the placeholder code directly:

  winch          Stand, Drum, Crank          Winch/Model (scripts/ship/winch.gd);
                                             Drum origin (0, 1.1, 0), spins about x
  davit          Post, Arm, Pulley, Drum,    WinchLine/Davit (scripts/ship/winch_line.gd);
                 Crank                       origin = the rope's top, deck at y -2.2
  hook           Hook                        WinchLine/RopeEnd; origin = rope end
  umbrella       Handle, Boiler, Canopy      Player/Visual/Umbrella (scripts/player/glider.gd);
                 (Canopy: Cloth, Stripe,     Canopy origin (0, 2.75, -0.05), spins about y
                 Rim, Finial)
  salvage_crate  Box, Rope, Balloon          Sky/Salvage/Crate<n> (scripts/world/sky.gd)
  ice_shards     Shards                      one shard cluster ~1 m tall, used as a
                                             MultiMesh by scripts/art/flight_art.gd

scripts/art/flight_art.gd swaps the named nodes in over the placeholders.
Material names say what they are (wood, brass, metal, cloth, rope) for LookToonify.
"""
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "creature_art"))
import bpy  # noqa: E402
import bmesh  # noqa: E402
import kit  # noqa: E402
from kit import blob, box, cone, cyl, hexc, mat  # noqa: E402

OUT = os.environ.get("FLIGHT_OUT") or os.path.join(HERE, "..", "..", "..", "game", "assets", "flight")

_n = [0]


def nm(base):
    _n[0] += 1
    return "%s_%d" % (base, _n[0])


def G(x, y, z):
    """Godot position -> Blender position."""
    return (x, -z, y)


def P():
    return dict(
        wood=mat("wood_honey", hexc("#d29454"), rough=0.7),
        wood_dark=mat("wood_dark", hexc("#7e4a2a"), rough=0.75),
        wood_light=mat("wood_light", hexc("#e0a868"), rough=0.7),
        brass=mat("brass", hexc("#e7b54a"), rough=0.32, metal=0.85),
        copper=mat("copper", hexc("#cf6f3e"), rough=0.38, metal=0.8),
        iron=mat("metal_iron", hexc("#3b3a40"), rough=0.5, metal=0.6),
        red=mat("paint_red", hexc("#d6493d"), rough=0.6),
        teal=mat("paint_teal", hexc("#2c8f8c"), rough=0.55),
        cream=mat("paint_cream", hexc("#f5ead0"), rough=0.8),
        rope=mat("rope", hexc("#c9b183"), rough=0.95),
        rope_dark=mat("rope_dark", hexc("#a88d5e"), rough=0.95),
        canvas=mat("cloth_canvas", hexc("#f3e4c2"), rough=0.9),
        cloth_red=mat("cloth_red", hexc("#d6493d"), rough=0.85),
        cloth_teal=mat("cloth_teal", hexc("#2c8f8c"), rough=0.85),
        cloth_coral=mat("cloth_coral", hexc("#ef7a5a"), rough=0.85),
        patch_blue=mat("cloth_patch_blue", hexc("#5a86c8"), rough=0.9),
        patch_yellow=mat("cloth_patch_yellow", hexc("#f2c34e"), rough=0.9),
        glass=mat("glass_gauge", hexc("#f5ead0"), rough=0.5),
        black=mat("paint_black", hexc("#2a2230"), rough=0.6),
    )


# --- Shapes (all positions in Blender space) ----------------------------------

def rod(name, m, a, b, r=0.02, verts=8):
    """A cylinder from point a to point b."""
    ax, ay, az = a
    bx, by, bz = b
    dx, dy, dz = bx - ax, by - ay, bz - az
    ln = math.sqrt(dx * dx + dy * dy + dz * dz)
    pitch = math.degrees(math.acos(max(-1, min(1, dz / ln))))
    yaw = math.degrees(math.atan2(dy, dx)) - 90
    o = cyl(name, m, None, loc=(0, 0, 0), r=r, depth=ln, verts=verts)
    o.rotation_mode = "XYZ"
    o.rotation_euler = (math.radians(-pitch), 0, math.radians(yaw))
    o.location = a
    return o


def path(name, m, pts, r=0.02, verts=8):
    for i in range(len(pts) - 1):
        rod(nm(name), m, pts[i], pts[i + 1], r=r, verts=verts)
        if 0 < i:
            blob(nm(name + "_j"), m, None, loc=pts[i], size=(r, r, r), segs=verts)


def tor(name, m, loc=(0, 0, 0), major=0.1, minor=0.02, rot=(0, 0, 0), scale=(1, 1, 1), segs=16, rings=6):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=segs, minor_segments=rings)
    return kit._finish(bpy.context.object, name, m, None, loc, rot, scale)


def xcyl(name, m, x0, x1, y, z, r, verts=16):
    """Cylinder along Blender x from x0 to x1."""
    return rod(name, m, (x0, y, z), (x1, y, z), r=r, verts=verts)


def ycyl(name, m, x, y0, y1, z, r, verts=16):
    return rod(name, m, (x, y0, z), (x, y1, z), r=r, verts=verts)


# --- Grouping --------------------------------------------------------------------

def _objs():
    return set(o.name for o in bpy.data.objects)


def part(node_name, fn, pivot=(0, 0, 0), parent=None):
    """Build fn() and join what it made into one mesh `node_name`, origin at pivot (Blender)."""
    before = _objs()
    fn()
    new = [bpy.data.objects[n] for n in _objs() - before]
    meshes = [o for o in new if o.type == "MESH"]
    for o in meshes:
        for mod in o.modifiers:
            if mod.type == "BEVEL":
                mod.segments = 2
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
    obj.name = node_name
    obj.data.name = node_name
    if parent is not None:
        obj.parent = parent
        obj.matrix_parent_inverse = parent.matrix_world.inverted()
    return obj


def empty(name, loc):
    e = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(e)
    e.location = loc
    bpy.context.view_layer.update()
    return e


def _lighten():
    for o in bpy.data.objects:
        for m in getattr(o, "modifiers", []):
            if m.type == "BEVEL":
                m.segments = 2


# --- Winch (starboard salvage winch) -------------------------------------------------
# Collider 1.2 x 1.4 x 1.2 (base at 0). Drum centre (0, 1.1, 0), axis x; crank at x -0.65.

def winch():
    p = P()
    hub = G(0, 1.1, 0)

    def stand():
        box("plinth", p["wood_dark"], None, loc=(0, 0, 0.08), size=(0.58, 0.52, 0.08), bevel=0.25)
        box("plinth_top", p["wood"], None, loc=(0, 0, 0.19), size=(0.52, 0.46, 0.035), bevel=0.3)
        for i in range(4):
            box(nm("plank_line"), p["wood_dark"], None, loc=(-0.39 + i * 0.26, 0, 0.226), size=(0.006, 0.45, 0.004), bevel=0)
        for cx in (-1, 1):
            for cy in (-1, 1):
                blob(nm("bolt"), p["brass"], None, loc=(0.5 * cx, 0.44 * cy, 0.17), size=(0.035, 0.035, 0.025), segs=8)
        # Two iron A-frame cheeks with brass bearings.
        for sx in (-0.47, 0.47):
            rod(nm("leg"), p["iron"], (sx, 0.38, 0.22), (sx, 0.0, 1.1), r=0.045, verts=8)
            rod(nm("leg"), p["iron"], (sx, -0.38, 0.22), (sx, 0.0, 1.1), r=0.045, verts=8)
            rod(nm("brace"), p["iron"], (sx, 0.24, 0.55), (sx, -0.24, 0.55), r=0.03, verts=8)
            xcyl(nm("bearing"), p["brass"], sx - 0.05, sx + 0.05, 0, 1.1, 0.12, verts=16)
            blob(nm("bearing_cap"), p["brass"], None, loc=(sx + (0.06 if sx > 0 else -0.06), 0, 1.1), size=(0.03, 0.07, 0.07), segs=10)
            for cy in (-1, 1):
                box(nm("foot"), p["brass"], None, loc=(sx, 0.38 * cy, 0.235), size=(0.07, 0.06, 0.018), bevel=0.3)
        # Steam assist: a little copper boiler with a gauge facing the deck.
        cyl("boiler", p["copper"], None, loc=(0.18, -0.3, 0.22), r=0.12, depth=0.34, verts=14)
        for z in (0.28, 0.5):
            tor(nm("boiler_hoop"), p["brass"], loc=(0.18, -0.3, z), major=0.122, minor=0.014, segs=14, rings=4)
        blob("boiler_dome", p["brass"], None, loc=(0.18, -0.3, 0.56), size=(0.12, 0.12, 0.07), segs=12)
        cyl("chimney", p["brass"], None, loc=(0.18, -0.3, 0.6), r=0.025, depth=0.14, verts=8)
        ycyl("gauge", p["brass"], 0.18, -0.42, -0.47, 0.42, 0.055, verts=14)
        ycyl("gauge_face", p["glass"], 0.18, -0.47, -0.475, 0.42, 0.045, verts=14)
        rod("gauge_needle", p["red"], (0.18, -0.478, 0.42), (0.21, -0.478, 0.45), r=0.006, verts=4)
        path("steam_pipe", p["brass"], [(0.18, -0.18, 0.45), (0.18, -0.05, 0.45), (0.38, -0.05, 0.7), (0.4, 0, 0.95)], r=0.022)
        # Brass name plate on the front.
        box("plate", p["brass"], None, loc=(-0.2, -0.535, 0.1), size=(0.16, 0.008, 0.045), bevel=0.3)
        # Ratchet pawl by the gear.
        rod("pawl", p["iron"], (0.55, 0.2, 0.75), (0.55, 0.05, 0.86), r=0.022, verts=6)

    def drum():
        # Wooden barrel with brass flanges, a rope coil and a big cog on the +x side.
        xcyl("barrel", p["wood"], -0.4, 0.4, 0, 1.1, 0.28, verts=18)
        for i in range(9):
            tor(nm("coil"), p["rope"] if i % 2 == 0 else p["rope_dark"], loc=(-0.32 + i * 0.08, 0, 1.1),
                major=0.3, minor=0.04, rot=(0, 90, 0), segs=18, rings=6)
        for x in (-0.42, 0.42):
            xcyl(nm("flange"), p["brass"], x - 0.025, x + 0.025, 0, 1.1, 0.4, verts=20)
            for k in range(6):
                a = k * math.tau / 6
                blob(nm("rivet"), p["copper"], None, loc=(x + (0.03 if x > 0 else -0.03), math.cos(a) * 0.33, 1.1 + math.sin(a) * 0.33),
                     size=(0.02, 0.025, 0.025), segs=6)
        # Painted stripe so you see it turn.
        box("stripe", p["red"], None, loc=(-0.45, 0, 1.1 + 0.22), size=(0.008, 0.04, 0.14), bevel=0)
        xcyl("cog", p["brass"], 0.52, 0.58, 0, 1.1, 0.3, verts=24)
        xcyl("cog_hub", p["copper"], 0.5, 0.6, 0, 1.1, 0.08, verts=12)
        for k in range(16):
            a = k * math.tau / 16
            box(nm("tooth"), p["brass"], None, loc=(0.55, math.cos(a) * 0.33, 1.1 + math.sin(a) * 0.33),
                size=(0.03, 0.035, 0.035), rot=(math.degrees(a), 0, 0), bevel=0.2)
        xcyl("axle", p["iron"], -0.6, 0.62, 0, 1.1, 0.04, verts=10)

    def crank():
        cx = -0.65
        xcyl("crank_hub", p["brass"], cx + 0.03, cx - 0.03, 0, 1.1, 0.07, verts=12)
        box("crank_arm", p["iron"], None, loc=(cx, 0, 1.1 + 0.16), size=(0.025, 0.04, 0.2), bevel=0.3)
        xcyl("crank_pin", p["brass"], cx, cx - 0.08, 0, 1.36, 0.022, verts=8)
        xcyl("crank_grip", p["wood_dark"], cx - 0.08, cx - 0.26, 0, 1.36, 0.04, verts=10)
        blob("crank_knob", p["brass"], None, loc=(cx - 0.27, 0, 1.36), size=(0.035, 0.045, 0.045), segs=10)

    part("Stand", stand)
    part("Drum", drum, pivot=hub)
    part("Crank", crank, pivot=G(-0.65, 1.1, 0))


# --- Davit (port winch line) -----------------------------------------------------------
# Origin = rope top. Post at (3.6, *, 0) on the deck (deck top y -2.2), arm out to the
# pulley at (0, 0.1, 0). Drum at (3.6, -1.3, 0) axis z; crank at z +0.38.

def davit():
    p = P()

    def post():
        cyl("flange", p["brass"], None, loc=G(3.6, -2.2, 0), r=0.34, depth=0.06, verts=18)
        for k in range(6):
            a = k * math.tau / 6
            blob(nm("bolt"), p["copper"], None, loc=(3.6 + math.cos(a) * 0.27, math.sin(a) * 0.27, -2.13), size=(0.03, 0.03, 0.02), segs=6)
        cyl("mast", p["wood"], None, loc=G(3.6, -2.15, 0), r=0.15, depth=2.5, verts=14)
        for y in (-1.95, -0.75, 0.15):
            cyl(nm("band"), p["iron"], None, loc=G(3.6, y, 0), r=0.16, depth=0.07, verts=14)
        cyl("cap", p["brass"], None, loc=G(3.6, 0.35, 0), r=0.18, depth=0.08, verts=14)
        blob("cap_dome", p["brass"], None, loc=G(3.6, 0.43, 0), size=(0.13, 0.13, 0.08), segs=12)
        # Two short iron knees down to the deck.
        for dz in (-0.35, 0.35):
            rod(nm("knee"), p["iron"], G(3.6, -1.6, 0), G(3.6, -2.18, dz), r=0.035, verts=8)
            box(nm("knee_foot"), p["brass"], None, loc=G(3.6, -2.18, dz), size=(0.07, 0.07, 0.015), bevel=0.3)

    def arm():
        # Goose-neck boom: up from the post head, then out over the rail.
        pts = [G(3.6, 0.3, 0), G(3.35, 0.68, 0), G(2.8, 0.82, 0), G(1.4, 0.72, 0), G(0.4, 0.62, 0), G(0.1, 0.55, 0)]
        path("boom", p["wood_dark"], pts, r=0.1, verts=10)
        for gx, gy in ((3.35, 0.68), (2.2, 0.79), (1.0, 0.69)):
            ycyl(nm("strap"), p["iron"], gx, -0.11, 0.11, gy, 0.11, verts=10)
        rod("brace", p["iron"], G(3.6, -0.55, 0), G(2.1, 0.76, 0), r=0.045, verts=8)
        blob("brace_pin", p["brass"], None, loc=G(2.1, 0.76, 0), size=(0.06, 0.06, 0.06), segs=8)
        blob("tip_cap", p["brass"], None, loc=G(0.08, 0.55, 0), size=(0.11, 0.11, 0.11), segs=10)
        rod("hanger", p["iron"], G(0.08, 0.5, 0), G(0.0, 0.26, 0), r=0.03, verts=6)
        # The line from the drum up the post and along the boom.
        path("line", p["rope"], [G(3.6, -1.1, -0.22), G(3.6, 0.52, -0.2), G(3.3, 0.86, -0.13),
                                 G(1.4, 0.83, -0.12), G(0.15, 0.68, -0.12), G(0.0, 0.28, -0.1)], r=0.028, verts=6)

    def pulley():
        # Sheave block: two brass cheeks round a wheel (axis = Godot z).
        for dz in (-0.07, 0.07):
            box(nm("cheek"), p["brass"], None, loc=G(0, 0.1, dz), size=(0.17, 0.02, 0.2), bevel=0.4)
        tor("sheave", p["iron"], loc=G(0, 0.1, 0), major=0.13, minor=0.035, rot=(90, 0, 0), segs=16, rings=6)
        ycyl("pin", p["copper"], 0, -0.1, 0.1, 0.1, 0.035, verts=10)
        blob("swivel", p["brass"], None, loc=G(0, 0.3, 0), size=(0.05, 0.05, 0.05), segs=8)

    def drum():
        ycyl("barrel", p["wood_light"], 3.6, -0.3, 0.3, -1.3, 0.22, verts=16)
        for i in range(6):
            tor(nm("coil"), p["rope"] if i % 2 else p["rope_dark"], loc=(3.6, -0.22 + i * 0.088, -1.3), major=0.23,
                minor=0.04, rot=(90, 0, 0), segs=16, rings=6)
        for y in (-0.32, 0.32):
            ycyl(nm("flange"), p["brass"], 3.6, y - 0.02, y + 0.02, -1.3, 0.31, verts=18)
        box("stripe", p["red"], None, loc=(3.6 + 0.24, 0.345, -1.3), size=(0.05, 0.004, 0.02), bevel=0)

    def crank():
        ycyl("hub", p["brass"], 3.6, -0.36, -0.42, -1.3, 0.06, verts=10)
        box("arm", p["iron"], None, loc=(3.6, -0.4, -1.3 + 0.15), size=(0.035, 0.022, 0.18), bevel=0.3)
        ycyl("grip", p["wood_dark"], 3.6, -0.42, -0.6, -1.12, 0.035, verts=10)
        blob("knob", p["brass"], None, loc=(3.6, -0.61, -1.12), size=(0.04, 0.03, 0.04), segs=8)

    part("Post", post, pivot=G(3.6, -0.95, 0))
    part("Arm", arm, pivot=G(1.75, 0.28, 0))
    part("Pulley", pulley, pivot=G(0, 0.1, 0))
    part("Drum", drum, pivot=G(3.6, -1.3, 0))
    part("Crank", crank, pivot=G(3.6, -1.3, 0.38))


# --- Hook (end of the winch line) --------------------------------------------------------

def hook():
    p = P()

    def build():
        tor("eye", p["iron"], loc=G(0, 0.55, 0), major=0.07, minor=0.022, rot=(90, 0, 0), segs=12, rings=5)
        blob("ball", p["brass"], None, loc=G(0, 0.3, 0), size=(0.17, 0.17, 0.16), segs=16)
        tor("ball_band", p["copper"], loc=G(0, 0.3, 0), major=0.17, minor=0.02, segs=18, rings=4)
        # Wooden T-grip to hold on to while hauled up.
        xcyl("grip", p["wood"], -0.42, 0.42, 0, 0.3, 0.045, verts=10)
        for x in (-0.44, 0.44):
            blob(nm("grip_cap"), p["brass"], None, loc=(x, 0, 0.3), size=(0.05, 0.05, 0.05), segs=8)
        cyl("swivel", p["iron"], None, loc=G(0, 0.0, 0), r=0.05, depth=0.13, verts=10)
        cyl("shank", p["iron"], None, loc=G(0, -0.42, 0), r=0.04, depth=0.43, verts=10)
        # The J: an arc round (0.13, -0.55).
        cx, cz, r = 0.13, -0.55, 0.13
        pts = []
        for k in range(9):
            a = math.radians(180 + k * 25)
            pts.append((cx + math.cos(a) * r, 0, cz + math.sin(a) * r))
        path("bend", p["iron"], [(0, 0, -0.42)] + pts, r=0.04, verts=8)
        tip = pts[-1]
        cone("tip", p["iron"], None, loc=tip, r1=0.04, r2=0.008, depth=0.1, rot=(0, 20, 0), verts=8)
    part("Hook", build)


# --- Glider umbrella -----------------------------------------------------------------------
# In the player's Visual space. Handle around y 1.1..2.6, boiler near y 2.2, canopy at
# (0, 2.75, -0.05), radius ~1.25 (spins about its y).

def umbrella():
    p = P()
    z0 = -0.05
    top = G(0, 2.75, z0)

    def handle():
        rod("shaft", p["brass"], G(0, 1.32, z0), G(0, 2.78, z0), r=0.026, verts=10)
        cyl("grip", p["wood_dark"], None, loc=G(0, 1.12, z0), r=0.042, depth=0.3, verts=10)
        for y in (1.12, 1.42):
            cyl(nm("ferrule"), p["brass"], None, loc=G(0, y - 0.015, z0), r=0.048, depth=0.03, verts=10)
        # Crook at the bottom.
        pts = []
        for k in range(8):
            a = math.radians(180 - k * 26)
            pts.append(G(0.09 + math.cos(a) * 0.09, 1.12 - math.sin(a) * 0.09 + 0.0, z0))
        path("crook", p["wood_dark"], pts, r=0.036, verts=8)
        cyl("runner", p["brass"], None, loc=G(0, 2.5, z0), r=0.045, depth=0.07, verts=10)
        # Stretchers from the runner up to the ribs.
        for k in range(8):
            a = k * math.tau / 8
            rod(nm("stretcher"), p["brass"], G(0, 2.54, z0),
                G(math.cos(a) * 0.62, 2.68, z0 + math.sin(a) * 0.62), r=0.009, verts=5)

    def boiler():
        cyl("tank", p["copper"], None, loc=G(0, 2.06, z0), r=0.1, depth=0.26, verts=14)
        blob("dome_lo", p["brass"], None, loc=G(0, 2.06, z0), size=(0.1, 0.1, 0.04), segs=12)
        blob("dome_hi", p["brass"], None, loc=G(0, 2.32, z0), size=(0.1, 0.1, 0.05), segs=12)
        for y in (2.11, 2.27):
            tor(nm("hoop"), p["brass"], loc=G(0, y, z0), major=0.102, minor=0.012, segs=14, rings=4)
        # Gauge facing forward (-z in Godot) and a little chimney.
        rod("gauge", p["brass"], G(0, 2.19, z0 - 0.09), G(0, 2.19, z0 - 0.13), r=0.04, verts=12)
        rod("gauge_face", p["glass"], G(0, 2.19, z0 - 0.13), G(0, 2.19, z0 - 0.135), r=0.032, verts=12)
        rod("needle", p["red"], G(0, 2.19, z0 - 0.137), G(0.02, 2.21, z0 - 0.137), r=0.005, verts=4)
        rod("chimney", p["brass"], G(0.05, 2.34, z0), G(0.05, 2.42, z0), r=0.018, verts=8)
        blob("chimney_cap", p["copper"], None, loc=G(0.05, 2.43, z0), size=(0.028, 0.028, 0.015), segs=8)
        rod("valve", p["brass"], G(-0.1, 2.2, z0), G(-0.15, 2.2, z0), r=0.014, verts=6)
        tor("valve_wheel", p["red"], loc=G(-0.15, 2.2, z0), major=0.03, minor=0.008, rot=(0, 90, 0), segs=10, rings=4)

    canopy = empty("Canopy", top)
    R = 1.25
    N = 8
    SUB = 4
    zt = 0.3          # apex above the canopy origin
    rings = [(0.07, 0.28), (0.45, 0.17), (0.75, 0.02), (1.0, -0.24)]   # (radius frac, height)

    def dome(name_mats, r_scale=1.0, lift=0.0, ring_ids=(0, 1, 2, 3)):
        me = bpy.data.meshes.new("dome")
        obj = bpy.data.objects.new(nm("dome"), me)
        bpy.context.scene.collection.objects.link(obj)
        for m in name_mats:
            me.materials.append(m)
        bm = bmesh.new()
        ox, oy, oz = top
        apex = bm.verts.new((ox, oy, oz + zt + lift))
        cols = N * SUB
        grid = []
        for ri in ring_ids:
            fr, h = rings[ri]
            row = []
            for c in range(cols):
                a = c * math.tau / cols
                f = (c % SUB) / SUB
                sag = math.sin(math.pi * f) * fr
                rr = R * fr * r_scale * (1.0 - 0.07 * sag)
                zz = h + 0.06 * sag * fr
                row.append(bm.verts.new((ox + math.cos(a) * rr, oy + math.sin(a) * rr, oz + zz + lift)))
            grid.append(row)
        for c in range(cols):
            panel = (c // SUB) % len(name_mats)
            if ring_ids[0] == 0:
                f = bm.faces.new((apex, grid[0][c], grid[0][(c + 1) % cols]))
                f.material_index = panel
            for k in range(len(grid) - 1):
                f = bm.faces.new((grid[k][c], grid[k + 1][c], grid[k + 1][(c + 1) % cols], grid[k][(c + 1) % cols]))
                f.material_index = panel
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        for pg in me.polygons:
            pg.use_smooth = True
        sol = obj.modifiers.new("thick", "SOLIDIFY")
        sol.thickness = 0.02
        return obj

    part("Cloth", lambda: dome([p["canvas"], p["cloth_red"]]), pivot=top, parent=canopy)
    # A teal band across the panels, just proud of the cloth.
    part("Stripe", lambda: dome([p["cloth_teal"]], r_scale=1.008, lift=0.012, ring_ids=(1, 2)), pivot=top, parent=canopy)

    def rim():
        ox, oy, oz = top
        for k in range(N):
            a = k * math.tau / N
            pts = []
            for fr, h in rings:
                pts.append((ox + math.cos(a) * R * fr * 1.01, oy + math.sin(a) * R * fr * 1.01, oz + h - 0.02))
            tip = (ox + math.cos(a) * R * 1.06, oy + math.sin(a) * R * 1.06, oz - 0.3)
            path(nm("rib"), p["brass"], pts + [tip], r=0.014, verts=6)
            blob(nm("tip"), p["brass"], None, loc=tip, size=(0.035, 0.035, 0.045), segs=8)
        tor("collar", p["brass"], loc=(ox, oy, oz + 0.25), major=0.1, minor=0.025, segs=12, rings=5)

    part("Rim", rim, pivot=top, parent=canopy)

    def finial():
        ox, oy, oz = top
        cyl("stem", p["brass"], None, loc=(ox, oy, oz + zt), r=0.03, depth=0.08, verts=8)
        blob("bulb", p["brass"], None, loc=(ox, oy, oz + zt + 0.12), size=(0.06, 0.06, 0.07), segs=10)
        cone("spike", p["copper"], None, loc=(ox, oy, oz + zt + 0.17), r1=0.025, r2=0.0, depth=0.12, verts=8)

    part("Finial", finial, pivot=top, parent=canopy)
    part("Handle", handle, pivot=G(0, 1.85, z0))
    part("Boiler", boiler, pivot=G(0, 2.2, z0))


# --- Salvage crate on a patched balloon ------------------------------------------------------
# Box 1.6 x 1.2 x 1.2 centred at the origin; balloon centre (0, 3.6, 0), radius ~1.3.

def salvage_crate():
    p = P()

    def crate():
        box("core", p["wood"], None, loc=(0, 0, 0), size=(0.78, 0.58, 0.58), bevel=0.06)
        # Planks proud of the core on the long sides and top.
        for i in range(3):
            z = -0.38 + i * 0.38
            for sy in (-1, 1):
                box(nm("plank"), p["wood_light"] if i % 2 else p["wood"], None, loc=(0, sy * 0.6, z), size=(0.72, 0.02, 0.16), bevel=0.3)
            for sx in (-1, 1):
                box(nm("plank"), p["wood_light"] if i % 2 else p["wood"], None, loc=(sx * 0.8, 0, z), size=(0.02, 0.52, 0.16), bevel=0.3)
        for i in range(3):
            box(nm("lid"), p["wood_light"] if i % 2 else p["wood"], None, loc=(-0.5 + i * 0.5, 0, 0.6), size=(0.22, 0.54, 0.02), bevel=0.3)
        # Dark corner posts and rims.
        for sx in (-1, 1):
            for sy in (-1, 1):
                box(nm("post"), p["wood_dark"], None, loc=(sx * 0.79, sy * 0.59, 0), size=(0.05, 0.05, 0.62), bevel=0.3)
                for sz in (-1, 1):
                    box(nm("bracket"), p["iron"], None, loc=(sx * 0.8, sy * 0.6, sz * 0.6), size=(0.075, 0.075, 0.075), bevel=0.3)
        for sz in (-1, 1):
            for sy in (-1, 1):
                box(nm("rim"), p["wood_dark"], None, loc=(0, sy * 0.6, sz * 0.58), size=(0.76, 0.04, 0.045), bevel=0.3)
        # A red painted band with a cream mark on the front and back.
        for sy in (-1, 1):
            box(nm("band"), p["red"], None, loc=(0, sy * 0.625, 0), size=(0.3, 0.008, 0.12), bevel=0)
            box(nm("mark"), p["cream"], None, loc=(0, sy * 0.633, 0), size=(0.08, 0.004, 0.08), bevel=0, rot=(0, 45, 0))
        # Rope handles on the short ends.
        for sx in (-1, 1):
            tor(nm("handle"), p["rope"], loc=(sx * 0.84, 0, 0.18), major=0.12, minor=0.025, rot=(0, 90, 0), segs=12, rings=5)

    def ropes():
        ring = (0, 0, 1.8)
        for sx in (-1, 1):
            for sy in (-1, 1):
                rod(nm("sling"), p["rope"], (sx * 0.74, sy * 0.54, 0.6), ring, r=0.022, verts=6)
        tor("ring", p["brass"], loc=ring, major=0.08, minor=0.02, segs=12, rings=5)
        rod("line", p["rope"], ring, (0, 0, 2.26), r=0.026, verts=6)

    def balloon():
        c = (0, 0, 3.6)
        me = bpy.data.meshes.new("env")
        obj = bpy.data.objects.new("envelope", me)
        bpy.context.scene.collection.objects.link(obj)
        for m in (p["cloth_coral"], p["canvas"]):
            me.materials.append(m)
        bm = bmesh.new()
        seg, rings = 16, 12
        rows = []
        for i in range(rings + 1):
            t = i / rings            # 0 top .. 1 bottom
            th = t * math.pi
            r = math.sin(th) * 1.3
            z = math.cos(th) * 1.25
            if t > 0.5:              # teardrop: narrower towards the mouth
                r *= 1.0 - (t - 0.5) * 0.9
                z -= (t - 0.5) * 0.5
            row = []
            for j in range(seg):
                a = j * math.tau / seg
                row.append(bm.verts.new((c[0] + math.cos(a) * r, c[1] + math.sin(a) * r, c[2] + z)))
            rows.append(row)
        for i in range(rings):
            for j in range(seg):
                f = bm.faces.new((rows[i][j], rows[i + 1][j], rows[i + 1][(j + 1) % seg], rows[i][(j + 1) % seg]))
                f.material_index = (j // 2) % 2
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.001)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        for pg in me.polygons:
            pg.use_smooth = True
        # Two sewn-on patches.
        box("patch_a", p["patch_blue"], None, loc=(0.92, -0.86, 3.85), size=(0.2, 0.02, 0.18), rot=(10, 0, 47), bevel=0.3)
        box("patch_b", p["patch_yellow"], None, loc=(-1.1, 0.55, 3.3), size=(0.02, 0.16, 0.15), rot=(0, -12, 25), bevel=0.3)
        # Mouth collar, a top vent cap and a load band of rope.
        tor("collar", p["brass"], loc=(0, 0, 2.33), major=0.2, minor=0.035, segs=14, rings=5)
        cyl("vent", p["brass"], None, loc=(0, 0, 4.82), r=0.16, depth=0.06, verts=12)
        blob("vent_knob", p["copper"], None, loc=(0, 0, 4.9), size=(0.06, 0.06, 0.05), segs=8)
        tor("belt", p["rope_dark"], loc=(0, 0, 3.15), major=1.12, minor=0.03, segs=24, rings=5)

    part("Box", crate)
    part("Rope", ropes, pivot=(0, 0, 1.6))
    part("Balloon", balloon, pivot=(0, 0, 3.6))


# --- Ice shard cluster (Ice Gate barrier) ----------------------------------------------------

def ice_shards():
    m = mat("ice", hexc("#bfe6f5"), rough=0.2)
    rnd = random.Random(7)

    def build():
        specs = [(0, 0, 1.0, 0.24, 0), (0.22, 0.1, 0.62, 0.15, 18), (-0.2, 0.12, 0.72, 0.16, -16),
                 (0.08, -0.22, 0.5, 0.13, 14), (-0.12, -0.18, 0.42, 0.12, -20), (0.3, -0.12, 0.34, 0.1, 26)]
        for x, y, h, r, tilt in specs:
            o = cone(nm("shard"), m, None, loc=(x, y, -0.05), r1=r, r2=r * 0.15, depth=h, verts=5,
                     rot=(rnd.uniform(-8, 8), tilt, rnd.uniform(0, 70)), smooth=False)
            for v in o.data.vertices:
                v.co.x *= 1.0 + rnd.uniform(-0.15, 0.15)
                v.co.y *= 1.0 + rnd.uniform(-0.15, 0.15)
    part("Shards", build)


PROPS = {"winch": winch, "davit": davit, "hook": hook, "umbrella": umbrella, "salvage_crate": salvage_crate,
         "ice_shards": ice_shards}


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
        tris = 0
        for o in bpy.data.objects:
            if o.type == "MESH":
                tris += sum(len(pg.vertices) - 2 for pg in o.data.polygons)
        export(os.path.join(OUT, name + ".glb"))
        parts = sorted(o.name for o in bpy.data.objects)
        print("built %-14s %6d tris  nodes %s" % (name, tris, ", ".join(parts)))


if __name__ == "__main__":
    main(sys.argv[1:])
