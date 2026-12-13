"""Concept model of the Pelicarn airship (concept art only, not a game asset).

Idea: the whole ship reads as one pelican. Hull = body (warm planks below,
cream "feather" boards above), a thick neck rising to the head room whose eye
is a lit round window, the long beak over the bow with the pouch below as the
cargo hold / ramp, fan-wings of canvas on brass ribs with dark wingtips, tail
feathers as fins, and a cream canvas gasbag above with leather straps.

build_ship() returns the root empty. Units: metres, +Y = bow, +Z = up.
"""
import math
import random

import bpy
import bmesh
from mathutils import Vector

import kit

DECK = 0.0
_rng = random.Random(7)

# --- materials ----------------------------------------------------------------


def _wood(name, c1, c2, scale=1.6, rough=0.7):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    tc = nt.nodes.new("ShaderNodeTexCoord")
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.wave_type = "BANDS"
    wave.bands_direction = "Z"
    wave.inputs["Scale"].default_value = scale
    wave.inputs["Distortion"].default_value = 1.5
    wave.inputs["Detail"].default_value = 3
    nt.links.new(tc.outputs["Object"], wave.inputs["Vector"])
    nz = nt.nodes.new("ShaderNodeTexNoise")
    nz.inputs["Scale"].default_value = 3.0
    nt.links.new(tc.outputs["Object"], nz.inputs["Vector"])
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "FLOAT"
    mix.inputs[0].default_value = 0.35
    nt.links.new(wave.outputs["Fac"], mix.inputs[2])
    nt.links.new(nz.outputs["Fac"], mix.inputs[3])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.25
    ramp.color_ramp.elements[0].color = (*c1, 1)
    ramp.color_ramp.elements[1].position = 0.8
    ramp.color_ramp.elements[1].color = (*c2, 1)
    nt.links.new(mix.outputs[0], ramp.inputs[0])
    nt.links.new(ramp.outputs[0], b.inputs["Base Color"])
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.25
    nt.links.new(wave.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], b.inputs["Normal"])
    b.inputs["Roughness"].default_value = rough
    return m


def mats():
    return {
        "hull": _wood("c_hull", (0.30, 0.13, 0.05), (0.55, 0.28, 0.11), scale=2.2),
        "deck": _wood("c_deck", (0.42, 0.24, 0.11), (0.66, 0.44, 0.24), scale=1.2),
        "feather": kit.noise_mat("c_feather", (0.78, 0.70, 0.58), (0.90, 0.84, 0.72), scale=6, rough=0.55, bump=0.08),
        "feather_dark": kit.noise_mat("c_feather_dark", (0.10, 0.10, 0.11), (0.20, 0.19, 0.19), scale=6, rough=0.6, bump=0.05),
        "canvas": kit.noise_mat("c_canvas", (0.84, 0.70, 0.48), (0.90, 0.79, 0.58), scale=14, rough=0.75, bump=0.04),
        "canvas2": kit.noise_mat("c_canvas2", (0.76, 0.60, 0.40), (0.84, 0.69, 0.48), scale=14, rough=0.75, bump=0.04),
        "brass": kit.mat("c_brass", (0.78, 0.52, 0.22), rough=0.32, metal=1.0),
        "copper": kit.mat("c_copper", (0.70, 0.33, 0.18), rough=0.38, metal=1.0),
        "iron": kit.mat("c_iron", (0.10, 0.10, 0.11), rough=0.5, metal=0.7),
        "leather": kit.noise_mat("c_leather", (0.22, 0.10, 0.05), (0.34, 0.17, 0.08), scale=10, rough=0.6, bump=0.05),
        "beak": kit.noise_mat("c_beak", (0.88, 0.55, 0.20), (0.96, 0.70, 0.32), scale=5, rough=0.45, bump=0.05),
        "beak_tip": kit.mat("c_beak_tip", (0.80, 0.26, 0.10), rough=0.4),
        "pouch": kit.noise_mat("c_pouch", (0.78, 0.38, 0.22), (0.88, 0.50, 0.30), scale=4, rough=0.55, bump=0.12),
        "teal": kit.noise_mat("c_teal", (0.05, 0.22, 0.24), (0.09, 0.31, 0.32), scale=8, rough=0.55, bump=0.04),
        "roof": kit.noise_mat("c_roof", (0.10, 0.20, 0.24), (0.16, 0.30, 0.33), scale=12, rough=0.6, bump=0.15),
        "window": kit.mat("c_window", (0.9, 0.6, 0.3), rough=0.2, emit=(1.0, 0.62, 0.28), emit_strength=6.0),
        "glass": kit.mat("c_glass", (0.55, 0.75, 0.78), rough=0.08, alpha=0.35),
        "rope": kit.mat("c_rope", (0.28, 0.20, 0.12), rough=0.9),
        "bulb": kit.mat("c_bulb", (1, 0.8, 0.5), emit=(1.0, 0.72, 0.38), emit_strength=12.0),
        "leaf": kit.noise_mat("c_leaf", (0.12, 0.30, 0.08), (0.26, 0.45, 0.12), scale=9, rough=0.7, bump=0.2),
        "red": kit.mat("c_red", (0.62, 0.12, 0.07), rough=0.55),
        "eye": kit.mat("c_eye", (0.02, 0.02, 0.03), rough=0.05),
    }


# --- geometry helpers ------------------------------------------------------------


def loft(name, centers, rx, rz_top, rz_bot=None, n=28, exp=2.0, cap=True, mat_fn=None, ms=None):
    """Tube through points in the YZ plane. Each section is a superellipse
    (half-widths rx[i], up rz_top[i], down rz_bot[i]). mat_fn(face_center, normal) -> material index."""
    rz_bot = rz_bot or rz_top
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    rings = []
    for i, c in enumerate(centers):
        c = Vector(c)
        if i == 0:
            tan = Vector(centers[1]) - c
        elif i == len(centers) - 1:
            tan = c - Vector(centers[i - 1])
        else:
            tan = Vector(centers[i + 1]) - Vector(centers[i - 1])
        tan.normalize()
        side = Vector((1, 0, 0))
        up = tan.cross(side)
        if up.z < 0:
            up = -up
        ring = []
        for k in range(n):
            a = 2 * math.pi * k / n
            ca, sa = math.cos(a), math.sin(a)
            x = math.copysign(abs(ca) ** (2.0 / exp), ca) * rx[i]
            r_up = rz_top[i] if sa >= 0 else rz_bot[i]
            z = math.copysign(abs(sa) ** (2.0 / exp), sa) * r_up
            ring.append(bm.verts.new(c + side * x + up * z))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(n):
            a, b = rings[i][k], rings[i][(k + 1) % n]
            c2, d = rings[i + 1][(k + 1) % n], rings[i + 1][k]
            bm.faces.new((a, b, c2, d))
    if cap:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if mat_fn:
        for f in bm.faces:
            f.material_index = mat_fn(f.calc_center_median(), f.normal)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    kit.link(ob)
    for m in ms or []:
        me.materials.append(m)
    kit.smooth(ob, 50)
    return ob


def tube(name, a, b, r, m, verts=10):
    a, b = Vector(a), Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=d.length, location=(a + b) / 2)
    o = bpy.context.active_object
    o.name = name
    o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    kit.assign(o, m)
    return o


def box(name, loc, size, m, rot=(0, 0, 0), bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    if bevel:
        mod = o.modifiers.new("b", "BEVEL")
        mod.width = bevel
        mod.segments = 2
    kit.assign(o, m)
    return o


def ball(name, loc, scale, m, segs=24):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=segs // 2, radius=1, location=loc)
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    kit.assign(o, m)
    kit.smooth(o, 80)
    return o


def ring_obj(name, loc, normal, r, thick, m):
    bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=thick, major_segments=24, minor_segments=8, location=loc)
    o = bpy.context.active_object
    o.name = name
    o.rotation_euler = Vector(normal).to_track_quat("Z", "Y").to_euler()
    kit.assign(o, m)
    return o


def disc(name, loc, normal, r, m, depth=0.1):
    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=r, depth=depth, location=loc)
    o = bpy.context.active_object
    o.name = name
    o.rotation_euler = Vector(normal).to_track_quat("Z", "Y").to_euler()
    kit.assign(o, m)
    return o


def catenary(name, a, b, sag, r, m, segs=12, beads=None, bead_m=None):
    a, b = Vector(a), Vector(b)
    pts = []
    for i in range(segs + 1):
        t = i / segs
        p = a.lerp(b, t)
        p.z -= sag * 4 * t * (1 - t)
        pts.append(p)
    objs = [tube(f"{name}_{i}", pts[i], pts[i + 1], r, m, 6) for i in range(segs)]
    if beads:
        for i in range(1, beads):
            t = i / beads
            p = a.lerp(b, t)
            p.z -= sag * 4 * t * (1 - t) + 0.25
            objs.append(ball(f"{name}_b{i}", p, (0.18, 0.18, 0.22), bead_m, 8))
    return objs


# --- the ship ----------------------------------------------------------------------

HULL_Y0, HULL_Y1 = -32.0, 27.0


def _hull_profile(t):
    """t 0 = stern (tail), 1 = bow (breast). Returns half-width, depth below deck, sheer."""
    # Breast is full and round, tail tapers.
    w = 9.0 * (math.sin(math.pi * min(1.0, t * 0.92 + 0.04)) ** 0.55)
    w *= 0.55 + 0.45 * min(1.0, t * 2.2)
    d = 8.5 * (math.sin(math.pi * min(1.0, t * 0.9 + 0.07)) ** 0.7) * (0.45 + 0.55 * t)
    sheer = 0.9 * (1 - t) ** 3 + 1.4 * t ** 4
    return max(w, 0.4), max(d, 0.5), sheer


def hull_x(y, z):
    """Half-width of the hull surface at (y, z) (approx, for placing portholes)."""
    t = (y - HULL_Y0) / (HULL_Y1 - HULL_Y0)
    w, d, sheer = _hull_profile(t)
    s = min(1.0, max(0.0, (DECK + sheer - z) / d))
    a = math.asin(s)
    return math.cos(a) ** (2.0 / 2.4) * w


def build_ship(night=False, wings_open=True, detail=True, rigging=True):
    M = mats()
    root = bpy.data.objects.new("PelicarnConcept", None)
    kit.link(root)
    parts = []

    # Hull ------------------------------------------------------------------
    N = 46
    cs, rx, rt, rb = [], [], [], []
    for i in range(N):
        t = i / (N - 1)
        y = HULL_Y0 + (HULL_Y1 - HULL_Y0) * t
        w, d, sheer = _hull_profile(t)
        cs.append((0, y, DECK + sheer))
        rx.append(w)
        rt.append(0.6)
        rb.append(d)

    def hull_mat(c, nrm):
        if nrm.z > 0.75:
            return 2  # deck
        if c.z > DECK - 2.6:
            return 1  # feather boards
        return 0

    hull = loft("Hull", cs, rx, rt, rb, n=40, exp=2.4, mat_fn=hull_mat, ms=[M["hull"], M["feather"], M["deck"]])
    parts.append(hull)
    # brass rub strake and rail
    for side in (-1, 1):
        prev = None
        prev_r = None
        for i in range(2, N - 2):
            t = i / (N - 1)
            y = HULL_Y0 + (HULL_Y1 - HULL_Y0) * t
            w, d, sheer = _hull_profile(t)
            p = Vector((side * hull_x(y, DECK - 2.6) * 1.01, y, DECK - 2.6))
            pr = Vector((side * w * 0.98, y, DECK + sheer + 1.15))
            if prev is not None:
                parts.append(tube("Strake", prev, p, 0.16, M["brass"], 8))
                parts.append(tube("Rail", prev_r, pr, 0.09, M["brass"], 8))
                if i % 2 == 0:
                    parts.append(tube("Stanchion", pr, pr - Vector((0, 0, 1.15)), 0.05, M["brass"], 6))
            prev, prev_r = p, pr

    # Portholes along both sides
    for side in (-1, 1):
        for y in [-22, -17, -12, -7, -2, 3, 8, 13, 18]:
            z = DECK - 1.5
            x = hull_x(y, z) * side
            nrm = Vector((side, 0, 0.15)).normalized()
            p = Vector((x, y, z)) + nrm * 0.05
            parts.append(ring_obj("PortRim", p, nrm, 0.55, 0.12, M["brass"]))
            parts.append(disc("PortGlass", p - nrm * 0.03, nrm, 0.5, M["window"] if night or _rng.random() < 0.6 else M["glass"]))
        for y in [-14, -4, 6]:
            z = DECK - 4.3
            x = hull_x(y, z) * side
            nrm = Vector((side, 0, -0.2)).normalized()
            p = Vector((x, y, z)) + nrm * 0.05
            parts.append(ring_obj("PortRimLow", p, nrm, 0.45, 0.1, M["brass"]))
            parts.append(disc("PortGlassLow", p - nrm * 0.03, nrm, 0.4, M["window"]))

    # Neck and head ------------------------------------------------------------
    neck_pts = [(0, 19, DECK + 0.5), (0, 22.5, DECK + 4), (0, 24, DECK + 8), (0, 24.5, DECK + 11.5), (0, 26, DECK + 14)]
    neck = loft("Neck", neck_pts, [5.6, 4.8, 4.0, 3.7, 3.8], [5.6, 4.6, 3.8, 3.6, 3.8], n=28, exp=2.0,
                ms=[M["feather"]])
    parts.append(neck)
    head = ball("Head", (0, 27.5, DECK + 16.0), (4.4, 6.2, 4.2), M["feather"], 32)
    parts.append(head)
    # crest feathers (a little tuft, friendly)
    for k in range(5):
        a = (k - 2) * 0.22
        f = ball("Crest", (math.sin(a) * 0.8, 23.8 - k * 0.2, DECK + 19.8 + 0.25 * (2 - abs(k - 2))), (0.35, 2.2, 0.45), M["feather"], 12)
        f.rotation_euler = (math.radians(35 + abs(k - 2) * 6), 0, a)
        parts.append(f)
    # eyes = round windows of the head room
    for side in (-1, 1):
        nrm = Vector((side, 0.35, 0.15)).normalized()
        p = Vector((side * 3.95, 30.0, DECK + 16.9))
        parts.append(ring_obj("EyeRim", p, nrm, 1.05, 0.22, M["brass"]))
        parts.append(disc("EyeGlass", p - nrm * 0.05, nrm, 1.0, M["window"] if night else M["eye"]))
        # a soft brass brow plate gives it a calm, kind look
        brow = ball("Brow", p + Vector((side * 0.1, -0.2, 1.25)), (0.5, 1.6, 0.28), M["brass"], 12)
        brow.rotation_euler = (0, side * math.radians(-12), side * math.radians(18))
        parts.append(brow)
        # pane cross
        parts.append(tube("EyeBar", p + Vector((0, 0, 0.95)), p - Vector((0, 0, 0.95)), 0.06, M["brass"], 6))

    # Beak (upper mandible) and pouch ---------------------------------------
    bk = []
    bx, bt, bb = [], [], []
    NB = 22
    for i in range(NB):
        t = i / (NB - 1)
        y = 30.5 + t * 24.0
        z = DECK + 15.6 - t * 4.2 - 1.4 * t * t
        bk.append((0, y, z))
        bx.append(2.7 * (1 - t) ** 0.6 + 0.55)
        bt.append(0.9 * (1 - t) + 0.3)
        bb.append(0.6 * (1 - t) + 0.25)

    def beak_mat(c, n):
        return 1 if c.y > 52.0 else 0

    parts.append(loft("Beak", bk, bx, bt, bb, n=24, exp=2.6, mat_fn=beak_mat, ms=[M["beak"], M["beak_tip"]]))
    # hook at the tip
    hook = ball("BeakHook", (0, 54.6, bk[-1][2] - 0.55), (0.55, 0.9, 0.75), M["beak_tip"], 16)
    parts.append(hook)
    # brass ridge along the top of the beak
    for i in range(0, NB - 3, 3):
        a = Vector(bk[i]) + Vector((0, 0, bt[i] * 0.95))
        b = Vector(bk[i + 3]) + Vector((0, 0, bt[i + 3] * 0.95))
        parts.append(tube("BeakRidge", a, b, 0.12, M["brass"], 6))
    # pouch: a deep leather bag slung under the beak = cargo hold and ramp
    pc, px, pt, pb = [], [], [], []
    NP = 18
    for i in range(NP):
        t = i / (NP - 1)
        y = 30.5 + t * 21.0
        topz = DECK + 15.0 - t * 4.0 - 1.1 * t * t
        depth = 6.2 * math.sin(math.pi * min(1.0, t * 0.95 + 0.05)) ** 0.8 * (1.0 - 0.35 * t) + 0.3
        pc.append((0, y, topz - 0.4))
        px.append(2.2 * (1 - t) ** 0.5 + 0.4)
        pt.append(0.3)
        pb.append(depth)
    parts.append(loft("Pouch", pc, px, pt, pb, n=24, exp=2.0, ms=[M["pouch"]]))
    # stitched seams on the pouch (leather straps)
    for i in range(2, NP - 2, 3):
        t = i / (NP - 1)
        c = Vector(pc[i])
        pts = []
        for k in range(9):
            a = math.pi * (k / 8)
            pts.append(c + Vector((math.cos(a) * px[i] * 1.03, 0, -math.sin(a) * pb[i] * 1.02)))
        for k in range(8):
            parts.append(tube("PouchSeam", pts[k], pts[k + 1], 0.09, M["leather"], 6))
    # cargo hatch with a warm light in the pouch (the beak ramp)
    hatch = disc("PouchHatch", (2.35, 38, DECK + 9.0), (1, 0, 0), 1.3, M["window"] if night else M["leather"], 0.15)
    parts.append(hatch)

    # Envelope -------------------------------------------------------------------
    ENV_Z = DECK + 27.0
    EL0, EL1 = -34.0, 26.0
    ec, er = [], []
    NE = 40
    for i in range(NE):
        t = i / (NE - 1)
        y = EL0 + (EL1 - EL0) * t
        # blunt nose, long tapering tail
        r = 11.5 * (math.sin(math.pi * t) ** 0.62) * (0.62 + 0.38 * math.sin(math.pi * min(1, t * 0.8 + 0.2)))
        ec.append((0, y, ENV_Z))
        er.append(max(r, 0.4))

    gores = 24

    def env_mat(c, n):
        ang = math.atan2(c.z - ENV_Z, c.x)
        k = int(((ang + math.pi) / (2 * math.pi)) * gores) % gores
        return k % 2

    env = loft("Envelope", ec, er, er, er, n=gores * 2, exp=2.0, mat_fn=env_mat, ms=[M["canvas"], M["canvas2"]])
    parts.append(env)
    # leather straps around the envelope
    for t in (0.2, 0.36, 0.52, 0.68, 0.84):
        i = int(t * (NE - 1))
        parts.append(ring_obj("EnvStrap", (0, ec[i][1], ENV_Z), (0, 1, 0), er[i] * 1.01, 0.22, M["leather"]))
    # load line along each side
    for side in (-1, 1):
        prev = None
        for i in range(3, NE - 3):
            a = math.radians(-28)
            p = Vector((side * er[i] * math.cos(a) * 1.01, ec[i][1], ENV_Z + er[i] * math.sin(a)))
            if prev is not None:
                parts.append(tube("LoadLine", prev, p, 0.2, M["brass"], 6))
            prev = p
    # nose cap
    parts.append(ball("NoseCap", (0, EL1 - 0.3, ENV_Z), (1.6, 0.7, 1.6), M["brass"], 16))
    # tail feathers (fins) on the envelope
    for ang, sc in ((90, 1.0), (-90, 0.7), (0, 0.9), (180, 0.9)):
        a = math.radians(ang)
        for k in range(3):
            off = (k - 1) * 0.22
            dirv = Vector((math.cos(a + off), 0, math.sin(a + off)))
            base = Vector((0, EL0 + 7.0, ENV_Z)) + dirv * 3.0
            f = ball("TailFeather", base + dirv * 3.0 * sc + Vector((0, -5.0, 0)), (0.25, 7.0 * sc, 2.6 * sc), M["feather"], 16)
            f.rotation_euler.y = math.pi / 2 - (a + off)
            parts.append(f)
            tip = ball("TailTip", base + dirv * 3.4 * sc + Vector((0, -10.5, 0)), (0.27, 2.4 * sc, 1.9 * sc), M["feather_dark"], 12)
            tip.rotation_euler.y = math.pi / 2 - (a + off)
            parts.append(tip)

    # masts and rigging ------------------------------------------------------------
    for y in (-14.0, 9.0):
        i = min(range(NE), key=lambda j: abs(ec[j][1] - y))
        top = Vector((0, y, ENV_Z - er[i] * 0.98))
        parts.append(tube("Mast", (0, y, DECK + 0.3), top, 0.4, M["hull"], 12))
        parts.append(ring_obj("MastBand", (0, y, DECK + 6), (0, 0, 1), 0.45, 0.08, M["brass"]))
    for side in ((-1, 1) if rigging else ()):
        for y in (-26, -18, -10, -2, 6, 14, 20):
            t = (y - HULL_Y0) / (HULL_Y1 - HULL_Y0)
            w, d, sheer = _hull_profile(t)
            i = min(range(NE), key=lambda j: abs(ec[j][1] - y))
            a = math.radians(-38)
            top = Vector((side * er[i] * math.cos(a) * 1.0, y, ENV_Z + er[i] * math.sin(a)))
            parts.append(tube("Shroud", (side * w * 0.95, y, DECK + sheer + 1.1), top, 0.06, M["rope"], 5))

    # Deck buildings ------------------------------------------------------------------
    # aft cabin (galley + quarters)
    parts.append(box("AftCabin", (0, -20, DECK + 2.3), (9.5, 9.0, 4.2), M["teal"], bevel=0.15))
    roof = box("AftRoof", (0, -20, DECK + 4.9), (10.6, 10.0, 0.5), M["roof"], bevel=0.1)
    parts.append(roof)
    for sx in (-1, 1):
        r = box("AftRoofSlope", (sx * 2.7, -20, DECK + 5.6), (5.8, 10.2, 0.35), M["roof"], rot=(0, sx * math.radians(-22), 0))
        parts.append(r)
    for y in (-23, -20, -17):
        for sx in (-1, 1):
            parts.append(box("AftWin", (sx * 4.78, y, DECK + 2.6), (0.08, 1.2, 1.4), M["window"]))
    parts.append(tube("Chimney", (2.5, -22, DECK + 5), (2.5, -22, DECK + 8.5), 0.35, M["copper"], 12))
    parts.append(ring_obj("ChimneyCap", (2.5, -22, DECK + 8.5), (0, 0, 1), 0.45, 0.12, M["brass"]))
    # midship pens: a greenhouse pavilion (the rescue centre)
    GX, GY0, GY1 = 6.2, -9.0, 7.0
    for y in [GY0 + k * 2.0 for k in range(int((GY1 - GY0) / 2.0) + 1)]:
        pts = []
        for k in range(13):
            a = math.pi * k / 12
            pts.append(Vector((math.cos(a) * GX * 0.5 * 1.0 * 2 / 2, y, DECK + 0.6 + math.sin(a) * 4.2)))
        for k in range(12):
            parts.append(tube("GHRib", pts[k], pts[k + 1], 0.09, M["brass"], 6))
    gh = loft("GHGlass", [(0, GY0, DECK + 0.6), (0, GY1, DECK + 0.6)], [GX * 0.5] * 2, [4.2] * 2, [0.01] * 2, n=24, exp=2.0, cap=False, ms=[M["glass"]])
    parts.append(gh)
    parts.append(box("GHBase", (0, (GY0 + GY1) / 2, DECK + 0.35), (GX + 0.4, GY1 - GY0 + 0.4, 0.7), M["hull"], bevel=0.08))
    # plants inside the greenhouse and in planters on deck
    for k in range(14):
        p = Vector((_rng.uniform(-2.2, 2.2), _rng.uniform(GY0 + 0.6, GY1 - 0.6), DECK + 1.2 + _rng.uniform(0, 0.6)))
        s = _rng.uniform(0.6, 1.2)
        parts.append(ball("Plant", p, (s, s, s * 0.9), M["leaf"], 10))
    # forward deckhouse = base of the neck: workshop with round door
    parts.append(box("FwdHouse", (0, 15.5, DECK + 1.9), (8.0, 5.0, 3.4), M["teal"], bevel=0.12))
    for sx in (-1, 1):
        parts.append(box("FwdWin", (sx * 4.02, 15.5, DECK + 2.1), (0.08, 1.6, 1.2), M["window"]))
    # helm on a raised quarterdeck
    parts.append(box("Quarterdeck", (0, -28.0, DECK + 1.6), (7.0, 4.0, 0.4), M["deck"], bevel=0.05))
    helm = ring_obj("Helm", (0, -27.0, DECK + 3.3), (0, 1, 0), 1.0, 0.1, M["hull"])
    parts.append(helm)
    for k in range(8):
        a = k * math.pi / 4
        parts.append(tube("HelmSpoke", (0, -27.0, DECK + 3.3), (math.cos(a) * 1.3, -27.0, DECK + 3.3 + math.sin(a) * 1.3), 0.05, M["hull"], 5))
    parts.append(ball("HelmHub", (0, -27.0, DECK + 3.3), (0.22, 0.22, 0.22), M["brass"], 10))

    if detail:
        # crates, barrels, lanterns
        for k in range(10):
            p = (_rng.choice([-1, 1]) * _rng.uniform(4.0, 6.0), _rng.uniform(-12, 12), DECK + 1.0)
            if abs(p[1] - 0) < 9 and abs(p[0]) < 4.5:
                continue
            s = _rng.uniform(0.7, 1.1)
            if _rng.random() < 0.5:
                parts.append(box("Crate", (p[0], p[1], DECK + 0.4 + s / 2), (s, s, s), M["deck"], rot=(0, 0, _rng.uniform(0, 1)), bevel=0.04))
            else:
                bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.45 * s, depth=1.1 * s, location=(p[0], p[1], DECK + 0.4 + 0.55 * s))
                o = bpy.context.active_object
                kit.assign(o, M["hull"])
                parts.append(o)
        # string lights between masts and cabins
        parts += catenary("Lights1", (0, -14, DECK + 9), (0, 9, DECK + 9), 1.6, 0.03, M["rope"], 16, beads=22, bead_m=M["bulb"])
        parts += catenary("Lights2", (0, 9, DECK + 9), (0, 15.5, DECK + 3.8), 0.7, 0.03, M["rope"], 8, beads=8, bead_m=M["bulb"])
        parts += catenary("Lights3", (0, -14, DECK + 9), (0, -20, DECK + 5.6), 0.7, 0.03, M["rope"], 8, beads=8, bead_m=M["bulb"])
        for p in ((4.5, -27, DECK + 2), (-4.5, -27, DECK + 2), (5.5, 12, DECK + 1.5), (-5.5, 12, DECK + 1.5)):
            parts.append(tube("LampPost", p, (p[0], p[1], p[2] + 2.2), 0.06, M["iron"], 6))
            parts.append(ball("Lamp", (p[0], p[1], p[2] + 2.45), (0.3, 0.3, 0.4), M["bulb"], 10))
        # flag on the forward mast top and pennant at stern
        f = box("Flag", (0, -14 - 1.6, ENV_Z + 13.5), (0.05, 3.0, 1.8), M["red"])
        parts.append(tube("FlagPole", (0, -14, ENV_Z + 10.5), (0, -14, ENV_Z + 14.5), 0.08, M["brass"], 6))
        parts.append(f)

    # Wings: canvas fans on brass ribs, dark tips like a pelican's primaries ---------
    for side in (-1, 1):
        root_p = Vector((side * 8.4, 4.0, DECK + 0.2))
        n_ribs = 8
        span = 24.0 if wings_open else 9.0
        tips = []
        for k in range(n_ribs):
            f = k / (n_ribs - 1)
            sweep = math.radians(-8 - f * 62)  # rotate back
            lift = math.radians(24 - f * 10) if wings_open else math.radians(60)
            length = span * (1.0 - 0.18 * f) * (1.0 if k else 0.92)
            d = Vector((side * math.cos(sweep) * math.cos(lift), math.sin(sweep) * math.cos(lift), math.sin(lift)))
            tips.append(root_p + d * length)
        for k in range(n_ribs):
            parts.append(tube("WingRib", root_p, tips[k], 0.16 if k == 0 else 0.1, M["brass"], 8))
        me = bpy.data.meshes.new("Wing")
        bm = bmesh.new()
        r = bm.verts.new(root_p)
        for k in range(n_ribs - 1):
            a, b = tips[k], tips[k + 1]
            # inner panel (cream) and outer scalloped panel (dark tip)
            mid_a = root_p.lerp(a, 0.68)
            mid_b = root_p.lerp(b, 0.68)
            scallop = (a + b) / 2 + (root_p - (a + b) / 2).normalized() * 1.6
            va, vb = bm.verts.new(mid_a), bm.verts.new(mid_b)
            f1 = bm.faces.new((r, va, vb))
            f1.material_index = 0
            ta, tb, ts = bm.verts.new(a), bm.verts.new(b), bm.verts.new(scallop)
            f2 = bm.faces.new((va, ta, ts, tb, vb))
            f2.material_index = 1
        bm.to_mesh(me)
        bm.free()
        w = bpy.data.objects.new("WingCanvas", me)
        kit.link(w)
        me.materials.append(M["feather"])
        me.materials.append(M["feather_dark"])
        sol = w.modifiers.new("s", "SOLIDIFY")
        sol.thickness = 0.12
        parts.append(w)
        # wing root housing
        parts.append(ball("WingRoot", root_p, (1.4, 2.2, 1.4), M["brass"], 16))

    # Engines at the stern: brass nacelles with propellers --------------------------
    for side in (-1, 1):
        c = Vector((side * 6.8, -31.5, DECK - 2.0))
        parts.append(tube("Strut", (side * 3.0, -29.5, DECK - 1.0), c, 0.25, M["iron"], 8))
        nac = loft("Nacelle", [c + Vector((0, 3.2, 0)), c + Vector((0, 1.0, 0)), c + Vector((0, -1.8, 0)), c + Vector((0, -2.8, 0))],
                   [0.5, 1.3, 1.2, 0.5], [0.5, 1.3, 1.2, 0.5], n=20, ms=[M["copper"]])
        parts.append(nac)
        hub = c + Vector((0, -3.0, 0))
        for k in range(4):
            a = k * math.pi / 2 + 0.4
            bl = ball("Blade", hub + Vector((math.cos(a) * 1.7, 0, math.sin(a) * 1.7)), (0.35, 0.08, 1.7), M["hull"], 10)
            bl.rotation_euler = (0, -a + math.pi / 2, 0)
            bl.rotation_euler.y = math.pi / 2 - a
            parts.append(bl)
        parts.append(ball("Spinner", hub, (0.45, 0.6, 0.45), M["brass"], 12))
    # tail rudder like tail feathers on the hull
    for k in range(5):
        a = math.radians(-30 + k * 15)
        f = ball("HullTail", (math.sin(a) * 2.2, -34.0, DECK + 0.6 + math.cos(a) * 0.3), (0.9, 4.2, 0.25), M["feather"], 12)
        f.rotation_euler = (math.radians(-8), 0, a)
        parts.append(f)

    for p in parts:
        if p.parent is None:
            p.parent = root
    return root


if __name__ == "__main__":
    import sys
    kit.reset()
    s = build_ship(night="night" in sys.argv)
    kit.sky_world(sun_elev=14, strength=0.7)
    kit.sun(elev=16, azim=-50, energy=3.5)
    kit.camera((-95, 70, 22), (0, 4, 10), lens=32)
    kit.render("ship_test", 1280, 720, samples=24)
