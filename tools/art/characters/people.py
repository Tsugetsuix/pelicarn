"""Meshes for the Pelicarn people: one shared skinned body + player gear + NPC variants.

All coordinates are world space in metres, z up, the character faces +Y.
The character's left side is -X ("_L" bones), right side +X ("_R").
"""
import math

import bpy  # noqa: I001  (bpy first: it provides bmesh)
import bmesh
from mathutils import Vector

from kit import SIDES, blob, box, cone, cyl, hexc, mat, torus  # noqa: F401
from rig import (add, along, bend_points, by_z, ellipsoid_rings, lathe, limb,
                 mix, place, rigid, smooth, tube)

# ---------------------------------------------------------------------------
# Skeleton
# ---------------------------------------------------------------------------

HIP_Z = 0.56
HEAD_C = Vector((0.0, 0.0, 1.34))   # head centre
HEAD_R = Vector((0.27, 0.25, 0.26))  # head radii
SH_X = 0.25                          # shoulder x
SH_Z = 0.965
LEG_X = 0.115
CAP_TILT = 20
CAP_CUT = (0.0, 0.0, 1.43)


def skeleton():
    B = []
    B.append(("root", None, (0, 0, 0), (0, 0, 0.2)))
    B.append(("hips", "root", (0, 0, HIP_Z), (0, 0, 0.68)))
    B.append(("spine", "hips", (0, 0, 0.68), (0, 0, 0.86)))
    B.append(("chest", "spine", (0, 0, 0.86), (0, 0, 1.05)))
    B.append(("neck", "chest", (0, 0, 1.05), (0, 0, 1.12)))
    B.append(("head", "neck", (0, 0, 1.12), (0, 0, 1.5)))
    for s, sx in (("L", -1), ("R", 1)):
        ex, ez = eye_pos(sx)
        B.append(("eye_" + s, "head", ex, ex + Vector((0, 0.06, 0))))
        bp = face_point(0.095 * sx, 1.445, 0.0)
        B.append(("brow_" + s, "head", bp, bp + Vector((0, 0.06, 0))))
        B.append(("flap_" + s, "head", (0.25 * sx, -0.02, 1.42), (0.25 * sx, -0.02, 1.28)))
        B.append(("upper_arm_" + s, "chest", (SH_X * sx, 0, SH_Z), (SH_X * sx, 0, 0.8)))
        B.append(("forearm_" + s, "upper_arm_" + s, (SH_X * sx, 0, 0.8), (SH_X * sx, 0, 0.625)))
        B.append(("hand_" + s, "forearm_" + s, (SH_X * sx, 0, 0.625), (SH_X * sx, 0, 0.53)))
        B.append(("thigh_" + s, "hips", (LEG_X * sx, 0, HIP_Z), (LEG_X * sx, 0, 0.31)))
        B.append(("shin_" + s, "thigh_" + s, (LEG_X * sx, 0, 0.31), (LEG_X * sx, 0, 0.085)))
        B.append(("foot_" + s, "shin_" + s, (LEG_X * sx, 0, 0.085), (LEG_X * sx, 0.14, 0.085)))
        B.append(("tail_" + s, "hips", (0.1 * sx, -0.19, 0.6), (0.1 * sx, -0.2, 0.4)))
    mp = face_point(0.0, 1.245, 0.0)
    B.append(("mouth", "head", mp, mp + Vector((0, 0.06, 0))))
    B.append(("mouth_open", "head", mp, mp + Vector((0, 0.06, 0))))
    B.append(("scarf_1", "chest", (0.07, -0.16, 1.04), (0.08, -0.18, 0.9)))
    B.append(("scarf_2", "scarf_1", (0.08, -0.18, 0.9), (0.09, -0.19, 0.75)))
    B.append(("satchel", "hips", (-0.27, 0.0, 0.72), (-0.27, 0.0, 0.55)))
    B.append(("hat", "head", (0, 0, 1.55), (0, 0, 1.7)))
    return B


# ---------------------------------------------------------------------------
# Face placement helpers
# ---------------------------------------------------------------------------

def face_point(x, z, out=0.0):
    """Point on the front of the head ellipsoid at (x, z), pushed out by `out`."""
    dx = x / HEAD_R.x
    dz = (z - HEAD_C.z) / HEAD_R.z
    k = max(0.0, 1 - dx * dx - dz * dz)
    y = HEAD_R.y * math.sqrt(k)
    p = Vector((x, y, z))
    n = Vector((x / HEAD_R.x ** 2, y / HEAD_R.y ** 2, (z - HEAD_C.z) / HEAD_R.z ** 2)).normalized()
    return p + n * out


def face_normal(x, z):
    p = face_point(x, z)
    return Vector((p.x / HEAD_R.x ** 2, p.y / HEAD_R.y ** 2, (p.z - HEAD_C.z) / HEAD_R.z ** 2)).normalized()


def face_rot(x, z):
    """Euler degrees that turn a +Y-facing feature to sit flat on the face."""
    n = face_normal(x, z)
    yaw = -math.degrees(math.atan2(n.x, n.y))
    pitch = math.degrees(math.asin(max(-1, min(1, n.z))))
    return (pitch, 0, yaw)


def eye_pos(sx):
    return face_point(0.1 * sx, 1.355, -0.012), None


def cut_below(obj, co, no):
    """Delete the part of obj (after applying its transform) on the -no side of a plane."""
    bpy.context.view_layer.objects.active = obj
    for o in bpy.context.selected_objects:
        o.select_set(False)
    obj.select_set(True)
    for m in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    bmesh.ops.bisect_plane(bm, geom=geom, plane_co=co, plane_no=no, clear_inner=True)
    bm.to_mesh(obj.data)
    bm.free()
    return obj


# ---------------------------------------------------------------------------
# Palette
# ---------------------------------------------------------------------------

def palette(npc):
    p = {}
    p["skin"] = mat("npc_skin" if npc else "skin", hexc("#f3c7a1"), rough=0.7)
    p["blush"] = mat("blush", hexc("#f2917f"), rough=0.8)
    p["nose"] = mat("npc_nose" if npc else "nose", hexc("#eba985"), rough=0.7)
    p["mouth"] = mat("mouth", hexc("#6b2a2a"), rough=0.6)
    p["tongue"] = mat("tongue", hexc("#e0676a"), rough=0.6)
    p["eye"] = mat("eye_dark", hexc("#2b1d1b"), rough=0.12)
    p["glint"] = mat("eye_glint", hexc("#ffffff"), rough=0.3, emit=0.6)
    p["hair"] = mat("npc_hair" if npc else "hair", hexc("#7a4426"), rough=0.6)
    p["coat"] = mat("npc_coat" if npc else "coat", hexc("#4d6799") if npc else hexc("#23808a"), rough=0.75)
    p["coat_dark"] = mat("npc_trim" if npc else "coat_trim", hexc("#2e3442") if npc else hexc("#16545c"), rough=0.7)
    p["shirt"] = mat("shirt", hexc("#f5ead0"), rough=0.85)
    p["trousers"] = mat("npc_trousers" if npc else "trousers", hexc("#6d5643"), rough=0.8)
    p["boot"] = mat("boot", hexc("#5a3520"), rough=0.5)
    p["sole"] = mat("sole", hexc("#2c1e16"), rough=0.8)
    p["leather"] = mat("leather", hexc("#a4612e"), rough=0.55)
    p["leather_dk"] = mat("leather_dark", hexc("#6e3c1c"), rough=0.6)
    p["glove"] = mat("glove", hexc("#b8743c"), rough=0.6)
    p["brass"] = mat("brass", hexc("#e8b04a"), rough=0.28, metal=0.85)
    p["glass"] = mat("goggle_glass", hexc("#7fe0ee"), rough=0.08, metal=0.1, emit=0.25)
    p["scarf"] = mat("npc_scarf" if npc else "scarf", hexc("#df4a32"), rough=0.85)
    p["scarf2"] = mat("scarf_stripe", hexc("#f6d35b"), rough=0.85)
    p["cap"] = mat("cap", hexc("#9a5630"), rough=0.6)
    p["hat"] = mat("npc_hat", hexc("#8a5a3a"), rough=0.7)
    p["fur"] = mat("fleece", hexc("#efdcb8"), rough=0.95)
    p["white"] = mat("cloth_white", hexc("#f1e8d6"), rough=0.9)
    p["flower"] = mat("flower", hexc("#ff8fb1"), rough=0.6)
    p["flower_c"] = mat("flower_centre", hexc("#ffd45c"), rough=0.6)
    p["leaf"] = mat("leaf", hexc("#5fae4c"), rough=0.7)
    p["iron"] = mat("iron", hexc("#5d6570"), rough=0.4, metal=0.6)
    p["wood"] = mat("wood", hexc("#b8824d"), rough=0.7)
    return p


# ---------------------------------------------------------------------------
# Body
# ---------------------------------------------------------------------------

TORSO = [
    (0.455, 0.262, 0.228, 0.0), (0.48, 0.285, 0.245, 0.0), (0.54, 0.284, 0.247, 0.006), (0.62, 0.274, 0.243, 0.012),
    (0.72, 0.258, 0.228, 0.01), (0.82, 0.24, 0.205, 0.004), (0.9, 0.222, 0.19, 0.0), (0.96, 0.2, 0.176, 0.0),
    (1.01, 0.168, 0.152, 0.0), (1.05, 0.125, 0.112, 0.0), (1.08, 0.07, 0.065, 0.0),
]


def torso_at(z, angle, out=0.0):
    """Point on the torso surface at height z, angle around (0 = +X)."""
    for r0, r1 in zip(TORSO, TORSO[1:]):
        if r0[0] <= z <= r1[0]:
            k = (z - r0[0]) / (r1[0] - r0[0])
            rx = r0[1] + (r1[1] - r0[1]) * k
            ry = r0[2] + (r1[2] - r0[2]) * k
            dy = r0[3] + (r1[3] - r0[3]) * k
            return Vector(((rx + out) * math.cos(angle), dy + (ry + out) * math.sin(angle), z))
    return Vector((0, 0, z))


TORSO_W = by_z([(0.64, "hips"), (0.74, "spine"), (0.9, "chest")])


def head_w(co):
    return {"head": 1.0}


def body(p, npc):
    """The shared body: head + face, torso, arms, legs, boots."""
    # --- Head ------------------------------------------------------------
    rings = ellipsoid_rings(HEAD_C.z - HEAD_R.z, HEAD_C.z + HEAD_R.z, HEAD_R.x, HEAD_R.y, n=16, power=0.92)
    # Fuller cheeks: widen the lower half a little.
    rings = [(z, rx * (1 + 0.05 * math.exp(-((z - 1.25) / 0.06) ** 2)), ry, dy) for z, rx, ry, dy in rings]
    add(lathe("head", p["skin"], rings, segs=26), "head")
    add(limb("neck", p["skin"], (0, -0.01, 1.02), (0, -0.01, 1.16), 0.075, 0.075, n=3, segs=10),
        by_z([(1.06, "chest"), (1.14, "head")]))
    for s, sx in (("L", -1), ("R", 1)):
        # Eyes: tall glossy ovals with two glints.
        ep = face_point(0.1 * sx, 1.355, -0.004)
        add(place(blob("eye_" + s, p["eye"], size=(0.041, 0.02, 0.056), segs=16), ep, face_rot(0.1 * sx, 1.355)), "eye_" + s)
        g1 = face_point(0.1 * sx + 0.016, 1.375, 0.012)
        add(place(blob("glint_" + s, p["glint"], size=(0.014, 0.008, 0.016), segs=10), g1, face_rot(0.1 * sx, 1.37)), "eye_" + s)
        g2 = face_point(0.1 * sx - 0.014, 1.33, 0.012)
        add(place(blob("glint2_" + s, p["glint"], size=(0.007, 0.005, 0.007), segs=8), g2), "eye_" + s)
        # Brows.
        pts = []
        for i in range(5):
            u = i / 4
            x = sx * (0.06 + 0.075 * u)
            z = 1.44 + 0.012 * math.sin(math.pi * u) - 0.006 * u
            q = face_point(x, z, 0.006)
            pts.append((q.x, q.y, q.z, 0.011 * (1 - 0.35 * abs(u - 0.4))))
        add(tube("brow_" + s, p["hair"], pts, segs=8, flat=0.6), "brow_" + s)
        # Blush + ears.
        add(place(blob("blush_" + s, p["blush"], size=(0.05, 0.012, 0.03), segs=12),
                  face_point(0.165 * sx, 1.265, -0.004), face_rot(0.165 * sx, 1.265)), "head")
        add(place(blob("ear_" + s, p["skin"], size=(0.035, 0.05, 0.06), segs=12), (0.265 * sx, -0.01, 1.33)), "head")
    add(place(blob("nose", p["nose"], size=(0.034, 0.03, 0.027), segs=12), face_point(0, 1.3, -0.005)), "head")
    # Mouth: a small smile; mouth_open scales up the open mouth for talking.
    pts = []
    for i in range(7):
        u = i / 6 * 2 - 1
        q = face_point(0.042 * u, 1.245 + 0.014 * u * u, 0.002)
        pts.append((q.x, q.y, q.z, 0.0085))
    add(tube("smile", p["mouth"], pts, segs=8), "mouth")
    mp = face_point(0, 1.232, -0.008)
    add(place(blob("mouth_open", p["mouth"], size=(0.04, 0.018, 0.032), segs=14), mp, face_rot(0, 1.232)), "mouth_open")
    add(place(blob("tongue", p["tongue"], size=(0.026, 0.012, 0.014), segs=10), mp + Vector((0, 0.008, -0.016))), "mouth_open")

    # --- Torso -------------------------------------------------------------
    torso = TORSO
    add(lathe("torso", p["coat"], torso, segs=24), TORSO_W)
    # Seat (trousers) under the jacket.
    add(lathe("seat", p["trousers"], ellipsoid_rings(0.4, 0.66, 0.215, 0.18, n=8), segs=20),
        _seat_w)
    # Hem band.
    add(place(torus("hem", p["coat_dark"], major=0.272, minor=0.02), (0, 0, 0.462), scale=(1, 0.87, 1)), "hips")

    # --- Arms ----------------------------------------------------------------
    for s, sx in (("L", -1), ("R", 1)):
        x = SH_X * sx
        add(place(blob("shoulder_" + s, p["coat"], size=(0.078, 0.078, 0.078), segs=14), (x, 0, SH_Z)), "upper_arm_" + s)
        add(limb("sleeve_" + s, p["coat"], (x, 0, SH_Z), (x, 0, 0.655), 0.07, 0.06, n=10, segs=12),
            along((x, 0, SH_Z), (x, 0, 0.655), ["upper_arm_" + s, "forearm_" + s], [0.56]))
        add(place(torus("cuff_" + s, p["coat_dark"], major=0.064, minor=0.019), (x, 0, 0.665)), "forearm_" + s)
        hand_m = p["skin"] if npc else p["glove"]
        hand(s, sx, x, hand_m)

    # --- Legs & boots ------------------------------------------------------
    for s, sx in (("L", -1), ("R", 1)):
        x = LEG_X * sx
        add(limb("leg_" + s, p["trousers"], (x, 0, 0.6), (x, 0, 0.19), 0.098, 0.082, n=10, segs=12),
            along((x, 0, 0.6), (x, 0, 0.19), ["thigh_" + s, "shin_" + s], [0.7]))
        boot(s, sx, x, p)


def _seat_w(co):
    # Hips, sliding into each thigh low down so the seat follows the legs.
    k = smooth(0.56, 0.44, co.z) * 0.8
    side = "thigh_L" if co.x < 0 else "thigh_R"
    ks = k * smooth(0.0, 0.08, abs(co.x))
    return {"hips": 1 - ks, side: ks}


def hand(s, sx, x, m):
    hb = "hand_" + s
    add(place(blob("palm_" + s, m, size=(0.056, 0.048, 0.066), segs=14), (x + 0.004 * sx, 0.005, 0.575)), hb)
    add(place(blob("fingers_" + s, m, size=(0.05, 0.044, 0.04), segs=12), (x + 0.008 * sx, 0.012, 0.53)), hb)
    add(place(blob("thumb_" + s, m, size=(0.024, 0.024, 0.038), segs=10), (x - 0.03 * sx, 0.04, 0.585), (20, 0, 25 * sx)), hb)


def boot(s, sx, x, p):
    def w(co):
        k = smooth(-0.01, 0.05, co.y) * smooth(0.16, 0.08, co.z)
        return {"shin_" + s: 1 - k, "foot_" + s: k}
    add(lathe("boot_" + s, p["boot"], [(0.05, 0.085, 0.09), (0.12, 0.09, 0.09), (0.2, 0.094, 0.094), (0.25, 0.1, 0.1), (0.26, 0.09, 0.09)],
              segs=14, center=(x, -0.005)), w)
    add(place(blob("toe_" + s, p["boot"], size=(0.09, 0.12, 0.07), segs=16), (x, 0.065, 0.065)), w)
    add(place(box("sole_" + s, p["sole"], size=(0.093, 0.16, 0.018), bevel=0.5), (x, 0.035, 0.02)), "foot_" + s)
    add(place(torus("bootcuff_" + s, p["leather_dk"], major=0.1, minor=0.024), (x, -0.005, 0.25)), "shin_" + s)
    add(place(blob("lace_" + s, p["leather"], size=(0.03, 0.02, 0.035), segs=8), (x, 0.08, 0.15), (30, 0, 0)), "shin_" + s)


# ---------------------------------------------------------------------------
# Player gear
# ---------------------------------------------------------------------------

def player_gear(p):
    """Body gear shared by every crew look, then the four looks' headgear."""
    look0_hat(p)
    look1_hat(p)
    look2_hat(p)
    look3_hat(p)
    _player_body_gear(p)


def look0_hat(p, G="Look0_Hat"):
    """Look 0 (the original rescuer): aviator cap, goggles, ear flaps."""
    # Aviator cap: a dome cut on a tilted plane (high at the brow, low at the nape).
    capc = Vector((0, -0.02, 1.38))
    capr = Vector((0.288, 0.282, 0.27))
    cap = place(blob("cap", p["cap"], size=tuple(capr), segs=24), capc)
    tilt = math.radians(CAP_TILT)
    no = Vector((0, -math.sin(tilt), math.cos(tilt)))
    cut_below(cap, CAP_CUT, no)
    add(cap, "head", G)
    # Fleece trim along the cut edge.
    add(place(torus("cap_trim", p["fur"], major=0.276, minor=0.026), Vector(CAP_CUT) + Vector((0, -0.02, 0.0)),
              (CAP_TILT, 0, 0), (1.03, 1.0, 1.0)), "head", G)
    # A centre seam over the crown.
    pts = []
    for k in range(11):
        th = math.radians(-35 + 150 * k / 10)
        d = Vector((0, math.cos(th), math.sin(th)))
        q = capc + Vector((0, d.y * capr.y, d.z * capr.z)) * 1.01
        if (q - Vector(CAP_CUT)).dot(no) > 0.02:
            pts.append((q.x, q.y, q.z, 0.007))
    add(tube("cap_seam", p["leather_dk"], pts, segs=6), "head", G)

    def on_cap(d, out=0.0):
        d = Vector(d).normalized()
        q = capc + Vector((d.x * capr.x, d.y * capr.y, d.z * capr.z))
        n = Vector((d.x / capr.x, d.y / capr.y, d.z / capr.z)).normalized()
        return q + n * out, n
    # Goggles resting on the cap above the brow.
    strap = []
    for k in range(21):
        ph = math.radians(-105 + 210 * k / 20)
        d = Vector((math.sin(ph), math.cos(ph) * 0.8, 0.62 * math.cos(ph) + 0.42))
        q, n = on_cap(d, 0.012)
        strap.append((q.x, q.y, q.z, 0.017))
    add(tube("goggle_strap", p["leather_dk"], strap, segs=6, flat=0.45), "head", G)
    for s, sx in (("L", -1), ("R", 1)):
        q, n = on_cap((0.3 * sx, 0.8, 0.62 * 0.95 + 0.42), 0.03)
        el = math.degrees(math.asin(n.z))
        yaw = -math.degrees(math.atan2(n.x, n.y))
        add(place(torus("goggle_rim_" + s, p["brass"], major=0.058, minor=0.021), q, (-(90 - el), 0, yaw)), "head", G)
        add(place(blob("goggle_lens_" + s, p["glass"], size=(0.048, 0.048, 0.022), segs=14), q, (-(90 - el), 0, yaw)), "head", G)
    q, n = on_cap((0, 0.8, 0.62 + 0.42), 0.03)
    add(place(box("goggle_bridge", p["brass"], size=(0.03, 0.012, 0.012), bevel=0.4), q), "head", G)
    # Ear flaps on their own bones so they bounce.
    for s, sx in (("L", -1), ("R", 1)):
        add(place(blob("flap_" + s, p["cap"], size=(0.05, 0.1, 0.12), segs=14), (0.262 * sx, -0.02, 1.33)), "flap_" + s, G)
        add(place(blob("flap_fur_" + s, p["fur"], size=(0.045, 0.085, 0.035), segs=10), (0.262 * sx, -0.02, 1.225)), "flap_" + s, G)
    # Hair: fringe tufts under the cap and a little at the nape.
    for i, (x, rz, ln) in enumerate(((-0.13, 26, 0.09), (-0.055, 8, 0.11), (0.03, -6, 0.1), (0.11, -22, 0.085))):
        q = face_point(x, 1.545, -0.02)
        add(place(cone("fringe_%d" % i, p["hair"], r1=0.045, depth=ln, verts=10, scale=(1, 0.55, 1)), q, (-162, rz, 0)), "head", G)
    add(place(blob("nape", p["hair"], size=(0.2, 0.1, 0.09), segs=14), (0, -0.19, 1.27)), "head", G)


def _fringe(p, G, z=1.5, tufts=((-0.13, 26, 0.09), (-0.055, 8, 0.11), (0.03, -6, 0.1), (0.11, -22, 0.085))):
    for i, (x, rz, ln) in enumerate(tufts):
        q = face_point(x, z, -0.02)
        add(place(cone("%s_fringe_%d" % (G, i), p["hair"], r1=0.045, depth=ln, verts=10, scale=(1, 0.55, 1)), q, (-162, rz, 0)), "head", G)


def look1_hat(p, G="Look1_Hat"):
    """Look 1: a slouchy knit beanie with a big bobble (tall, round silhouette)."""
    from npcs import carve, hair_shell
    knit = mat("look1_knit", hexc("#2f5fb0"), rough=0.95)
    rib = mat("look1_knit_stripe", hexc("#f4efe2"), rough=0.95)
    add(hair_shell("look1_hair", p["hair"], hairline=1.5, back=1.16, sideburn=1.26), "head", G)
    _fringe(p, G, 1.47, ((-0.12, 22, 0.075), (-0.04, 6, 0.09), (0.05, -8, 0.085), (0.12, -24, 0.07)))
    # Slouchy dome, pulled a little to the back.
    dome = place(blob("look1_dome", knit, size=(0.305, 0.3, 0.3), segs=24), (0, -0.04, 1.47), (-12, 0, 0))
    carve(dome, lambda co: co.z < 1.46 or (co.y > 0.05 and co.z < 1.49))
    add(dome, "head", G)
    # Ribbed fold-up cuff with a white stripe.
    add(place(torus("look1_cuff", knit, major=0.282, minor=0.05), (0, -0.015, 1.47), (8, 0, 0), (1.03, 1.0, 1.15)), "head", G)
    add(place(torus("look1_stripe", rib, major=0.288, minor=0.05), (0, -0.015, 1.47), (8, 0, 0), (1.031, 1.0, 0.35)), "head", G)
    # Ribs: little vertical ridges round the cuff.
    for i in range(18):
        a = 2 * math.pi * i / 18
        c = Vector((math.cos(a) * 0.318 * 1.03, -0.015 + math.sin(a) * 0.318, 1.47 + 0.044 * math.sin(a)))
        add(place(box("look1_rib_%d" % i, knit, size=(0.012, 0.012, 0.05), bevel=0.5), c, (8, 0, math.degrees(a) + 90)), "head", G)
    # A chunky bobble on top.
    add(place(blob("look1_bobble", rib, size=(0.115, 0.115, 0.11), segs=16), (0, -0.09, 1.82)), "head", G)
    for i in range(6):
        a = 2 * math.pi * i / 6
        add(place(blob("look1_bobble_tuft_%d" % i, rib, size=(0.05, 0.05, 0.05), segs=8),
                  (0.085 * math.cos(a), -0.09 + 0.085 * math.sin(a), 1.84 + 0.02 * math.sin(3 * a))), "head", G)


def look2_hat(p, G="Look2_Hat"):
    """Look 2: a wide-brim explorer hat with a pinched crown (wide, flat silhouette)."""
    from npcs import hair_shell
    felt = mat("look2_felt", hexc("#d3b27a"), rough=0.85)
    band = mat("look2_band", hexc("#5a3620"), rough=0.7)
    add(hair_shell("look2_hair", p["hair"], hairline=1.5, back=1.12, sideburn=1.2, puff=1.03), "head", G)
    # Ginger puffs sticking out under the brim at the sides.
    for s, sx in (("L", -1), ("R", 1)):
        add(place(blob("look2_puff_" + s, p["hair"], size=(0.08, 0.11, 0.1), segs=12), (0.25 * sx, -0.08, 1.36)), "head", G)
    add(place(blob("look2_back", p["hair"], size=(0.22, 0.1, 0.12), segs=14), (0, -0.2, 1.28)), "head", G)
    # Brim: a wide flat disc with a rolled edge.
    add(place(cyl("look2_brim", felt, r=0.5, depth=0.024, verts=32), (0, -0.02, 1.53), (-3, 0, 0), (1, 0.94, 1)), "head", G)
    add(place(torus("look2_brim_edge", felt, major=0.495, minor=0.02), (0, -0.02, 1.545), (-3, 0, 0), (1, 0.94, 1)), "head", G)
    # Crown with a pinched top.
    add(lathe("look2_crown", felt, [(1.54, 0.25, 0.235), (1.64, 0.24, 0.225), (1.74, 0.215, 0.2), (1.79, 0.17, 0.12), (1.8, 0.1, 0.05)],
              segs=24, center=(0, -0.03)), "head", G)
    add(place(blob("look2_pinch", band, size=(0.13, 0.025, 0.02), segs=10), (0, -0.03, 1.79)), "head", G)
    add(place(torus("look2_band", band, major=0.248, minor=0.03), (0, -0.03, 1.585), scale=(1, 0.95, 1.0)), "head", G)
    add(place(box("look2_badge", p["brass"], size=(0.04, 0.012, 0.04), bevel=0.4), (0.12, 0.2, 1.59), (0, 0, -30)), "head", G)
    # A long feather on the band.
    pts = []
    for i in range(7):
        u = i / 6
        pts.append((-0.22 - 0.03 * u, -0.06 - 0.22 * u, 1.6 + 0.2 * u - 0.05 * u * u, 0.03 * math.sin(math.pi * (0.15 + 0.8 * u))))
    add(tube("look2_feather", mat("look2_feather", hexc("#e8553f"), rough=0.8), pts, segs=8, flat=0.25), "head", G)


def look3_hat(p, G="Look3_Hat"):
    """Look 3: a knotted headscarf with a big hair bun on top and hoop earrings."""
    from npcs import carve, hair_shell
    cloth = mat("look3_scarf", hexc("#f2c84b"), rough=0.9)
    dots = mat("look3_dots", hexc("#fff6dc"), rough=0.9)
    add(hair_shell("look3_hair", p["hair"], hairline=1.5, back=1.15, sideburn=1.27), "head", G)
    band = place(blob("look3_band", cloth, size=(0.302, 0.292, 0.25), segs=24), (0, -0.02, 1.42))
    carve(band, lambda co: co.z < 1.45 + 0.12 * max(0.0, -co.y) or (co.y > 0.0 and co.z < 1.48) or co.z > 1.62)
    add(band, "head", G)
    add(place(torus("look3_hem", cloth, major=0.283, minor=0.03), (0, -0.02, 1.475), (6, 0, 0), (1.04, 1.0, 1.0)), "head", G)
    for i in range(10):
        a = 2 * math.pi * (i + 0.5) / 10
        d = Vector((math.cos(a) * 0.9, math.sin(a) * 0.9, 0.42 + 0.25 * (i % 2)))
        d.normalize()
        c = Vector((0, -0.02, 1.42)) + Vector((d.x * 0.302, d.y * 0.292, d.z * 0.25))
        if c.z < 1.49 or c.z > 1.6:
            continue
        add(place(blob("look3_dot_%d" % i, dots, size=(0.025, 0.025, 0.025), segs=8), c), "head", G)
    # Knot and two tails at the back of the head.
    add(place(blob("look3_knot", cloth, size=(0.08, 0.065, 0.065), segs=12), (0, -0.29, 1.5)), "head", G)
    for s, sx in (("L", -1), ("R", 1)):
        add(place(blob("look3_loop_" + s, cloth, size=(0.07, 0.03, 0.05), segs=10), (0.075 * sx, -0.3, 1.53), (0, 0, -25 * sx)), "head", G)
        add(place(blob("look3_tail_" + s, cloth, size=(0.055, 0.024, 0.15), segs=10), (0.07 * sx, -0.32, 1.38), (14, 0, 24 * sx)), "head", G)
    # Big bun poking out of the top.
    add(place(blob("look3_bun", p["hair"], size=(0.13, 0.125, 0.12), segs=16), (0, -0.07, 1.72)), "head", G)
    add(place(torus("look3_bun_wrap", cloth, major=0.11, minor=0.026), (0, -0.07, 1.65)), "head", G)
    # Brass hoop earrings.
    for s, sx in (("L", -1), ("R", 1)):
        add(place(torus("look3_hoop_" + s, p["brass"], major=0.03, minor=0.008), (0.272 * sx, 0.0, 1.25), (0, 90, 0)), "head", G)


def _player_body_gear(p):
    # Scarf: a chunky ring with stripes and a tail that flaps.
    scw = by_z([(1.05, "chest"), (1.12, "neck")])
    add(place(torus("scarf", p["scarf"], major=0.155, minor=0.062), (0, 0, 1.06), (8, 0, 0), (1.05, 1.0, 1.0)), scw)
    add(place(torus("scarf_top", p["scarf"], major=0.13, minor=0.052), (0, -0.005, 1.12), (-7, 4, 0), (1.05, 1.0, 1.0)), scw)
    add(place(torus("scarf_stripe", p["scarf2"], major=0.157, minor=0.063), (0, 0, 1.06), (8, 0, 0), (1.05, 1.0, 0.16)), scw)
    add(place(blob("scarf_knot", p["scarf"], size=(0.07, 0.06, 0.06), segs=12), (0.1, -0.14, 1.05)), "chest")
    tail_pts = []
    for i in range(9):
        u = i / 8
        tail_pts.append((0.075 + 0.02 * u, -0.17 - 0.035 * u, 1.04 - 0.3 * u, 0.055 - 0.008 * u))
    add(tube("scarf_tail", p["scarf"], tail_pts, segs=10, flat=0.3, turn=True),
        along((0.075, -0.17, 1.04), (0.095, -0.2, 0.74), ["scarf_1", "scarf_2"], [0.5]))
    for k, u in enumerate((0.55, 0.85)):
        c = Vector((0.075 + 0.02 * u, -0.17 - 0.035 * u, 1.04 - 0.3 * u))
        add(tube("scarf_tail_stripe_%d" % k, p["scarf2"], [(c.x, c.y, c.z + 0.015, 0.058), (c.x, c.y, c.z - 0.015, 0.058)], segs=10, flat=0.34, turn=True),
            "scarf_2" if u > 0.5 else "scarf_1")

    # Jacket details: shirt V, lapels, buttons, belt, coat tails.
    add(place(blob("shirt_v", p["shirt"], size=(0.08, 0.04, 0.09), segs=14), (0, 0.16, 0.975)), "chest")
    add(place(torus("collar", p["coat_dark"], major=0.13, minor=0.035), (0, 0.0, 1.035), (10, 0, 0), (1.1, 1.05, 1.0)), "chest")
    for s_, sx in (("L", -1), ("R", 1)):
        add(place(box("pocket_" + s_, p["coat_dark"], size=(0.06, 0.012, 0.045), bevel=0.5), (0.15 * sx, 0.236, 0.53), (0, 0, -18 * sx)), "hips")
        add(place(box("pocket_flap_" + s_, p["coat_dark"], size=(0.065, 0.016, 0.016), bevel=0.5), (0.15 * sx, 0.24, 0.57), (0, 0, -18 * sx)), "hips")
    for i, (z, y) in enumerate(((0.86, 0.2), (0.76, 0.213), (0.66, 0.224))):
        add(place(blob("button_%d" % i, p["brass"], size=(0.019, 0.012, 0.019), segs=8), (0.05, y, z)), TORSO_W)
    belt_w = by_z([(0.6, "hips"), (0.7, "spine")])
    add(place(torus("belt", p["leather"], major=0.27, minor=0.028), (0, 0.006, 0.6), scale=(1.02, 0.9, 1.0)), "hips")
    add(place(box("buckle", p["brass"], size=(0.04, 0.012, 0.035), bevel=0.3), (0, 0.255, 0.6)), "hips")
    del belt_w
    for s, sx in (("L", -1), ("R", 1)):
        pts = [(0.1 * sx, -0.2, 0.6, 0.08), (0.105 * sx, -0.215, 0.5, 0.08), (0.11 * sx, -0.225, 0.4, 0.07), (0.11 * sx, -0.225, 0.37, 0.045)]
        add(tube("coat_tail_" + s, p["coat"], pts, segs=10, flat=0.25, turn=True),
            mix(rigid("hips"), rigid("tail_" + s), lambda co: smooth(0.6, 0.52, co.z)))
    # Satchel strap (right shoulder -> left hip) and bag.
    strap = []
    for i in range(33):
        a = 2 * math.pi * i / 32
        z = 0.8 + 0.17 * math.cos(a)  # high over the right shoulder, low at the left hip
        strap.append((*torso_at(z, a, 0.012), 0.02))
    add(tube("strap", p["leather_dk"], strap, segs=6, flat=0.4, caps=False), TORSO_W)
    add(place(box("satchel", p["leather"], size=(0.05, 0.13, 0.1), bevel=0.45), (-0.31, 0.0, 0.62)), "satchel")
    add(place(box("satchel_flap", p["leather_dk"], size=(0.012, 0.132, 0.065), bevel=0.45), (-0.36, 0.0, 0.66)), "satchel")
    add(place(blob("satchel_clasp", p["brass"], size=(0.012, 0.022, 0.018), segs=8), (-0.372, 0.0, 0.62)), "satchel")
    # A pocket watch chain.
    add(place(torus("watch_chain", p["brass"], major=0.05, minor=0.007), (0.12, 0.245, 0.55), (80, 0, 18)), "hips")
