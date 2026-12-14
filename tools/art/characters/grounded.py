"""Grounded-style Pelicarn people (round 5: player and NPC bodies, faces in head.py).

Adult proportions (~7 heads, 1.75 m), modelled with signed-distance shapes
(sdf.py) so faces, hands and clothes get real form: cheekbones, fingers,
seams, folds, layered garments. Same 32-bone skeleton and bone names as
the earlier chibi models, so clips.py and character_anim.gd work.
Built by build.py (player: gear.py, NPCs: npcs_grounded.py).

Coordinates: metres, z up, the character faces +Y, its LEFT is -X ("_L").
"""
import math
import os

import numpy as np
from mathutils import Vector

import head as H
import sdf as S
from kit import blob, hexc, mat, torus  # noqa: F401
from rig import add, along, by_z, smooth

SIDES = (("L", -1), ("R", 1))

HIP_Z = 0.93
SH_X = 0.185
SH_Z = 1.415
ELBOW_Z = 1.13
WRIST_Z = 0.885
HAND_END = 0.72
LEG_X = 0.092
KNEE_Z = 0.5
ANKLE_Z = 0.085

# Paint callbacks registered per part: name -> fn(co: Vector, n: Vector) -> (r, g, b)
PAINT = {}
COUNTS = {}


# ---------------------------------------------------------------------------
# Skeleton (same names / parents as people.skeleton)
# ---------------------------------------------------------------------------

# Heads are modelled at 7 heads tall, then grown a little (about 6.7 heads): a
# friendlier read without going chibi. Everything above the collar scales about
# the neck, blending in over GROW_FROM..GROW_TO (parts and bones alike).
HEAD_GROW = 1.07
GROW_PIVOT = Vector((0.0, -0.012, 1.47))
GROW_FROM, GROW_TO = 1.44, 1.52


def grow(v):
    v = Vector(v)
    k = 1.0 + (HEAD_GROW - 1.0) * smooth(GROW_FROM, GROW_TO, v.z)
    return GROW_PIVOT + (v - GROW_PIVOT) * k


def grow_all():
    """Apply grow() to every registered part (call after painting, before binding)."""
    import bpy
    from rig import _parts
    for obj, _g, _w in _parts:
        if obj.type != "MESH":
            continue
        mw = obj.matrix_world.copy()
        inv = mw.inverted()
        me = obj.data
        for v in me.vertices:
            w = mw @ v.co
            if w.z > GROW_FROM - 0.01:
                v.co = inv @ grow(w)
        me.update()
    del bpy


def skeleton():
    return [(n, par, tuple(grow(h)), tuple(grow(t))) for n, par, h, t in _skeleton()]


def _skeleton():
    B = []
    B.append(("root", None, (0, 0, 0), (0, 0, 0.2)))
    B.append(("hips", "root", (0, 0, HIP_Z), (0, 0, 1.03)))
    B.append(("spine", "hips", (0, 0, 1.03), (0, 0, 1.2)))
    B.append(("chest", "spine", (0, 0, 1.2), (0, 0, 1.43)))
    B.append(("neck", "chest", (0, -0.012, 1.43), (0, -0.01, 1.52)))
    B.append(("head", "neck", (0, -0.01, 1.52), (0, -0.01, 1.76)))
    for s, sx in SIDES:
        e = Vector((H.EYE_X * sx, H.EYE_Y, H.EYE_Z))
        B.append(("eye_" + s, "head", e, e + Vector((0, 0.03, 0))))
        b = Vector((0.03 * sx, 0.085, H.BROW_Z + 0.004))
        B.append(("brow_" + s, "head", b, b + Vector((0, 0.03, 0))))
        B.append(("flap_" + s, "head", (0.085 * sx, -0.012, 1.64), (0.085 * sx, -0.012, 1.56)))
        B.append(("upper_arm_" + s, "chest", (SH_X * sx, -0.01, SH_Z), (SH_X * sx, -0.01, ELBOW_Z)))
        B.append(("forearm_" + s, "upper_arm_" + s, (SH_X * sx, -0.01, ELBOW_Z), (SH_X * sx, -0.01, WRIST_Z)))
        B.append(("hand_" + s, "forearm_" + s, (SH_X * sx, -0.01, WRIST_Z), (SH_X * sx, -0.01, HAND_END)))
        B.append(("thigh_" + s, "hips", (LEG_X * sx, 0, HIP_Z), (LEG_X * sx, 0, KNEE_Z)))
        B.append(("shin_" + s, "thigh_" + s, (LEG_X * sx, 0, KNEE_Z), (LEG_X * sx, 0, ANKLE_Z)))
        B.append(("foot_" + s, "shin_" + s, (LEG_X * sx, 0, ANKLE_Z), (LEG_X * sx, 0.13, ANKLE_Z)))
        B.append(("tail_" + s, "hips", (0.085 * sx, -0.14, 0.98), (0.085 * sx, -0.15, 0.78)))
    B.append(("mouth", "head", H.MOUTH, Vector(H.MOUTH) + Vector((0, 0.03, 0))))
    B.append(("mouth_open", "head", H.MOUTH, Vector(H.MOUTH) + Vector((0, 0.03, 0))))
    B.append(("scarf_1", "chest", (0.05, -0.09, 1.45), (0.06, -0.125, 1.31)))
    B.append(("scarf_2", "scarf_1", (0.06, -0.125, 1.31), (0.07, -0.135, 1.16)))
    B.append(("satchel", "hips", (-0.215, 0.0, 1.06), (-0.215, 0.0, 0.9)))
    B.append(("hat", "head", (0, 0, 1.76), (0, 0, 1.9)))
    return B


# ---------------------------------------------------------------------------
# Part helper
# ---------------------------------------------------------------------------

# Triangle budget scale (style test target ~15-20k for body + one hat). Faces and
# hands keep more of their budget, they carry the "grounded" read.
TRI_SCALE = float(os.environ.get("CHAR_TRI_SCALE", "0.45"))
TRI_KEEP = ("hand_", "shawl", "jumper", "kerchief")  # thin neck pieces tear when decimated hard
TRI_FULL = ("head", "brow_", "lash_", "lipline", "Head_")
TRI_FLOOR = 400


def part(name, m, f, lo, hi, h, tris, weights, group="Body", paint=None, smooth_iter=2):
    k = 1.0 if name.startswith(TRI_FULL) else 0.55 if name.startswith(TRI_KEEP) else TRI_SCALE
    t = max(int(tris * k), min(tris, TRI_FLOOR))  # thin parts tear when decimated too far
    ob = S.mesh(name, m, f, lo, hi, h=h, tris=t, smooth_iter=smooth_iter)
    COUNTS[name] = sum(len(pp.vertices) - 2 for pp in ob.data.polygons)
    if paint:
        PAINT[ob.name] = paint
    add(ob, weights, group)
    return ob


def prim(ob, weights, group="Body", paint=None, subdiv=0):
    """A kit primitive. kit adds a subdivision level by default; the grounded
    parts don't need it (small, smooth-shaded), so it is dropped unless asked."""
    for m in list(ob.modifiers):
        if m.type == "SUBSURF":
            if subdiv:
                m.levels = m.render_levels = subdiv
            else:
                ob.modifiers.remove(m)
    mul = 4 ** subdiv
    COUNTS[ob.name] = mul * sum(len(pp.vertices) - 2 for pp in ob.data.polygons)
    if paint:
        PAINT[ob.name] = paint
    add(ob, weights, group)
    return ob


def slab(z0, z1):
    """Inside between heights z0 and z1."""
    return lambda P: np.maximum(z0 - P[..., 2], P[..., 2] - z1)


def tilted_slab(c, n, half):
    pl = S.plane(c, n)
    return lambda P: np.abs(pl(P)) - half


def angle(P, cy=0.0):
    return np.arctan2(P[..., 1] - cy, P[..., 0])


# ---------------------------------------------------------------------------
# Palette
# ---------------------------------------------------------------------------

def palette(npc=False):
    p = {}
    p["skin"] = mat("npc_skin" if npc else "skin", hexc("#dca58c"), rough=0.82)
    p["nose"] = mat("npc_nose" if npc else "nose", hexc("#d48b6d"), rough=0.8)
    p["mouth"] = mat("mouth", hexc("#5a2424"), rough=0.6)
    p["eye_white"] = mat("eye_white", hexc("#f2ece2"), rough=0.35)
    p["eye"] = mat("eye_dark", hexc("#4a2c17"), rough=0.2)
    p["pupil"] = mat("eye_pupil", hexc("#1c120c"), rough=0.08)
    p["shine"] = mat("eye_glint", hexc("#ffffff"), rough=0.05, emit=0.6)
    p["lash"] = mat("lash", hexc("#3a2318"), rough=0.7)
    p["hair"] = mat("npc_hair" if npc else "hair", hexc("#6b3c22"), rough=0.55)
    p["coat"] = mat("npc_coat" if npc else "coat", hexc("#4b6379") if npc else hexc("#2c6f74"), rough=0.85)
    p["coat_dark"] = mat("npc_trim" if npc else "coat_trim", hexc("#2e3442") if npc else hexc("#1d4a4e"), rough=0.8)
    p["shirt"] = mat("shirt", hexc("#e8dcc0"), rough=0.9)
    p["trousers"] = mat("npc_trousers" if npc else "trousers", hexc("#6a5644"), rough=0.88)
    p["boot"] = mat("boot", hexc("#5b3822"), rough=0.5)
    p["sole"] = mat("sole", hexc("#2e221b"), rough=0.85)
    p["leather"] = mat("leather", hexc("#94582d"), rough=0.55)
    p["leather_dk"] = mat("leather_dark", hexc("#5e3519"), rough=0.6)
    p["glove"] = mat("glove", hexc("#a86a38"), rough=0.6)
    p["brass"] = mat("brass", hexc("#d9a548"), rough=0.3, metal=0.85)
    p["glass"] = mat("goggle_glass", hexc("#86c9cf"), rough=0.06, metal=0.1)
    p["scarf"] = mat("npc_scarf" if npc else "scarf", hexc("#c8452f"), rough=0.92)
    p["scarf2"] = mat("scarf_stripe", hexc("#e8c45a"), rough=0.92)
    p["cap"] = mat("cap", hexc("#7c4a2a"), rough=0.55)
    p["fur"] = mat("fleece", hexc("#e8dcc4"), rough=0.97)
    return p


# ---------------------------------------------------------------------------
# Shared bits: head, eyes, brows, mouth, hands
# ---------------------------------------------------------------------------

HEAD_W = by_z([(1.44, "chest"), (1.49, "neck"), (1.535, "head")])


def face(p, fem=0.0, age=0.0, brow_col=None, name="head", group="Body", brow_k=1.0, small=False, **kw):
    """Head (skin + `nose` material on the nose), eyes, lashes, brows, mouth.

    kw go to head.skull (jaw, nose, cheek, smile, width)."""
    tris = kw.pop("tris", 8000)
    f = H.skull(fem, age, **kw)
    ob = part(name, p["skin"], f, *H.HEAD_BOX, h=0.0021, tris=tris,
              weights=HEAD_W, group=group, paint=_skin_paint(age, fem, kw.get("smile", 1.0)))
    # Round 6b: no separate nose material any more. Its colour edge showed as a
    # patch around the nose; the blush in skin_paint gives the warm tip instead.
    for s, sx in SIDES:
        c = (H.EYE_X * sx, H.EYE_Y, H.EYE_Z)
        prim(blob("eyeball_" + s, p["eye_white"], loc=c, size=(H.EYE_R,) * 3, segs=12 if small else 16), "eye_" + s, group=group)
        # Iris + pupil as flattened discs on the front of the ball, a catchlight up and out.
        fy = H.EYE_Y + H.EYE_R
        prim(blob("iris_" + s, p["eye"], loc=(c[0] + 0.0008 * sx, fy - 0.0021, c[2]),
                  size=(H.IRIS_R, 0.0028, H.IRIS_R), segs=12 if small else 20), "eye_" + s, group=group)
        prim(blob("pupil_" + s, p["pupil"], loc=(c[0] + 0.0008 * sx, fy - 0.0004, c[2]),
                  size=(0.0038, 0.0012, 0.0038), segs=10), "eye_" + s, group=group)
        prim(blob("shine_" + s, p["shine"], loc=(c[0] + 0.0026 * sx - 0.0012, fy - 0.0001, c[2] + 0.0026),
                  size=(0.0017, 0.0008, 0.0017), segs=8), "eye_" + s, group=group)
        # Lashes: a thin dark stroke riding the upper lid edge, flicked out at the corner.
        pts = []
        rr = H.EYE_R + 0.0021 + 0.0004 * age
        for i in range(7):
            u = -0.0115 + 0.0255 * i / 6
            v = H.lid_up(u, age) + 0.0002
            yy = (rr * rr - u * u - v * v) ** 0.5
            pts.append((c[0] + u * sx, c[1] + yy + 0.0003, c[2] + v + 0.0004 * (i / 6) ** 3,
                        0.0008 + 0.0008 * (i / 6) ** 1.5))
        lo = (min(q[0] for q in pts) - 0.003, min(q[1] for q in pts) - 0.003, min(q[2] for q in pts) - 0.003)
        hi = (max(q[0] for q in pts) + 0.003, max(q[1] for q in pts) + 0.003, max(q[2] for q in pts) + 0.003)
        part("lash_" + s, p["lash"], S.chain(pts, k=0.0008), lo, hi, h=0.00045, tris=120 if small else 160, weights="head", group=group,
             smooth_iter=1)
        # Brows: soft, gently arched, the inner end rounded and a touch raised (kind).
        hf = f
        bp = []
        for i in range(8):
            u = i / 7
            x = sx * (0.0105 + 0.043 * u)
            z = H.BROW_Z + 0.0068 + 0.0048 * np.sin(np.pi * min(1.0, u * 1.1)) - 0.0085 * u * u + 0.0006 * (1 - u)
            y = _surface_y(hf, x, z, 0.0, 0.12) - 0.0011
            # Round 6: a crisp tapered stroke (thick inner end, fine tail) instead of a fuzzy caterpillar.
            r = (0.0026 * (1 - 0.62 * u) + 0.0009) * brow_k
            bp.append((x, y, z, r))
        bf = S.chain(bp, k=0.0025)
        bf2 = S.inter(bf, lambda P, hf=hf: hf(P) - 0.0022)  # flattened against the skin
        part("brow_" + s, brow_col or p["hair"], bf2, (min(0.0, sx * 0.062) - 0.006, 0.04, 1.628),
             (max(0.0, sx * 0.062) + 0.006, 0.1, 1.66), h=0.0008, tris=220 if small else 280, weights="brow_" + s, group=group,
             smooth_iter=1)
    # Round 6: the parting of the lips as a thin dark stroke (reads as a mouth at
    # game distance; vertex paint is too coarse for it). Weighted to the `mouth`
    # bone, which the talk clips squeeze.
    sm = 10.0 * kw.get("smile", 1.0)
    lp = []
    for i in range(9):
        x = (-0.0232 + 0.0464 * i / 8) * H.MOUTH_SCALE
        z = H.MOUTH[2] + 0.0005 + sm * x * x
        y = _surface_y(f, x, z, 0.04, 0.13) - 0.0009
        e = abs(i - 4) / 4.0
        lp.append((x, y, z, 0.0011 * (1 - 0.5 * e * e)))
    part("lipline", p["mouth"], S.chain(lp, k=0.0006), (-0.03, 0.06, 1.52), (0.03, 0.11, 1.55), h=0.00045,
         tris=140 if small else 200, weights="mouth", group=group, smooth_iter=1)
    m = Vector(H.MOUTH)
    prim(blob("mouth_open", p["mouth"], loc=(0, m.y - 0.016, m.z), size=(0.017, 0.009, 0.01), segs=12), "mouth_open",
         group=group)
    return ob


def _nose_split(ob, nose_mat, size, age):
    """Faces on the nose get the `nose` material (same mesh: no seam, just colour)."""
    me = ob.data
    me.materials.append(nose_mat)
    idx = len(me.materials) - 1
    C = np.array([pp.center[:] for pp in me.polygons], np.float32)
    mw = np.array(ob.matrix_world, np.float32)
    C = C @ mw[:3, :3].T + mw[:3, 3]
    nf = H.nose_sdf(size * 1.0, age)
    d = nf(C)
    sel = (d < 0.0012) & (C[:, 1] > 0.086) & (C[:, 2] > 1.556)
    for i in np.nonzero(sel)[0]:
        me.polygons[int(i)].material_index = idx


def _skin_paint(age, fem=0.0, smile=1.0):
    def fn(co, n):
        r, g, b = H.skin_paint(co, fem, smile)
        if age > 0:
            # Weathered: a little darker around the eyes and the jaw.
            for sx in (-1, 1):
                d = ((co.x - H.EYE_X * sx) / 0.03) ** 2 + ((co.z - H.EYE_Z + 0.006) / 0.02) ** 2
                q = max(0.0, 1 - d) * age * (1.0 if co.y > 0.04 else 0.0)
                r, g, b = r * (1 - 0.08 * q), g * (1 - 0.12 * q), b * (1 - 0.1 * q)
        return (r, g, b)
    return fn


def hand(p, s, sx, m, cuff_m=None, tris=1000):
    """A relaxed hand hanging down, palm facing the body, fingers slightly curled."""
    x = SH_X * sx
    parts = []
    palm = S.rbox((x, -0.006, 0.838), (0.0125, 0.038, 0.046), 0.011, deg=(0, -4 * sx, 0))
    back = S.ellip((x + 0.003 * sx, -0.006, 0.84), (0.012, 0.037, 0.045))
    fingers = []
    for i, (yo, ln) in enumerate(((0.026, 0.068), (0.008, 0.076), (-0.01, 0.071), (-0.027, 0.057))):
        y = -0.006 + yo
        z0 = 0.794
        r0 = 0.0079 - 0.0005 * (i == 3)
        k1 = (x - 0.002 * sx, y, z0 - ln * 0.45)
        k2 = (x - 0.009 * sx, y - 0.002 * sx * 0, z0 - ln * 0.8)
        tip = (x - 0.017 * sx, y, z0 - ln * 0.98)
        fingers.append(S.chain([(x, y, z0, r0), (*k1, r0 * 0.93), (*k2, r0 * 0.85), (*tip, r0 * 0.75)], k=0.002))
        parts.append(S.sphere((x + 0.004 * sx, y, z0 + 0.004), 0.0088))
    thumb = S.chain([(x - 0.004 * sx, 0.022, 0.866, 0.0115), (x - 0.009 * sx, 0.04, 0.836, 0.0098),
                     (x - 0.014 * sx, 0.05, 0.812, 0.0085), (x - 0.019 * sx, 0.053, 0.792, 0.0075)], k=0.003)
    wrist = S.capsule((x, -0.008, 0.9), (x, -0.007, 0.87), 0.031, 0.03)

    def f(P):
        d = S.smin(palm(P), back(P), 0.01)
        for q in parts:
            d = S.smin(d, q(P), 0.006)
        fd = fingers[0](P)
        for g in fingers[1:]:
            fd = np.minimum(fd, g(P))
        d = S.smin(d, fd, 0.005)
        d = S.smin(d, thumb(P), 0.008)
        d = S.smin(d, wrist(P), 0.012)
        return d
    hw = along((x, 0, WRIST_Z + 0.02), (x, 0, 0.84), ["forearm_" + s, "hand_" + s], [0.35])
    part("hand_" + s, m, f, (x - 0.05, -0.06, 0.69), (x + 0.05, 0.075, 0.915), h=0.0013, tris=tris, weights=hw)
    if cuff_m:
        cuff = S.sub(S.cyl((x, -0.008, 0.895), 0.041, 0.017, round_=0.006), S.cyl((x, -0.008, 0.895), 0.032, 0.03))
        cuff = S.displace(cuff, lambda P: 0.0012 * S.vnoise(P, 160.0, 3))
        part("glove_cuff_" + s, cuff_m, cuff, (x - 0.05, -0.06, 0.87), (x + 0.05, 0.05, 0.92), h=0.0018, tris=400,
             weights="forearm_" + s)


# ---------------------------------------------------------------------------
# Clothes
# ---------------------------------------------------------------------------

COAT_RINGS = [(0.83, 0.176, 0.134, 0.0), (0.9, 0.168, 0.124, 0.0), (0.97, 0.158, 0.114, 0.0), (1.05, 0.148, 0.104, 0.0),
              (1.13, 0.152, 0.107, 0.003), (1.22, 0.161, 0.113, 0.006), (1.31, 0.165, 0.115, 0.004),
              (1.38, 0.158, 0.107, -0.002), (1.43, 0.128, 0.09, -0.008), (1.462, 0.074, 0.067, -0.012),
              (1.49, 0.06, 0.058, -0.012)]
TORSO_W = by_z([(0.98, "hips"), (1.12, "spine"), (1.28, "chest")])


def torso_base(rings=COAT_RINGS, sh=SH_X):
    body = S.lathe(rings)
    traps = [S.capsule((0.045 * sx, -0.018, 1.468), (sh * 0.86 * sx, -0.012, 1.43), 0.036) for sx in (-1, 1)]
    shoulders = [S.ellip((sh * 0.93 * sx, -0.01, 1.402), (0.052, 0.06, 0.05)) for sx in (-1, 1)]

    def f(P):
        d = body(P)
        for t in traps:
            d = S.smin(d, t(P), 0.03)
        for q in shoulders:
            d = S.smin(d, q(P), 0.04)
        return d
    return f


def v_wedge(z0=1.3, slope=2.3, y0=0.02):
    """Front V opening: inside when above the V line and in front."""
    k = math.sqrt(1 + slope * slope)
    return lambda P: np.maximum((z0 + slope * np.abs(P[..., 0]) - P[..., 2]) / k, y0 - P[..., 1])


def drape(z_top, z_bot, amp=0.0035, n=9, seed=1):
    def fn(P):
        th = angle(P)
        k = S.smoothstep(z_top, z_bot, P[..., 2])
        return amp * k * np.sin(n * th + 1.6 * S.vnoise(P, 9.0, seed))
    return fn


def cloth_noise(amp=0.0012, freq=22.0, seed=0):
    return lambda P: amp * S.vnoise(P * np.array([1.0, 1.0, 0.5], np.float32), freq, seed)


def groove(axis_fn, width=0.0035, depth=0.0016):
    """A seam: axis_fn(P) = signed distance to the seam line (on the surface)."""
    return lambda P: depth * np.exp(-(axis_fn(P) / width) ** 2)


def coat(p, long_tails=True):
    base = torso_base()
    wedge = v_wedge()
    folds = [drape(1.0, 0.86, 0.0028, 7, 1), cloth_noise(0.0004, 18.0, 2)]
    # Belt compression above the belt, side + back seams, the front panel edge.
    seams = [
        groove(lambda P: P[..., 0] - 0.152 * np.sign(P[..., 0]) * (P[..., 1] < 0.03), 0.004, 0.0012),
        groove(lambda P: P[..., 0] + 100 * (P[..., 1] > -0.05), 0.003, 0.0012),
    ]

    def panel(P):
        # Right front panel overlaps the left one: a small step at x = 0.022.
        front = S.smoothstep(0.02, 0.06, P[..., 1])
        low = S.smoothstep(1.32, 1.28, P[..., 2])
        return -0.003 * S.smoothstep(0.016, 0.026, P[..., 0]) * front * low

    def f(P):
        d = S.smax(base(P), -wedge(P), 0.004)
        for g in folds + seams:
            d = d + g(P)
        d = d + panel(P)
        # Waist pinch where the belt goes.
        d = d + 0.003 * np.exp(-((P[..., 2] - 1.0) / 0.02) ** 2)
        return S.smax(d, 0.836 - P[..., 2], 0.002)
    part("coat", p["coat"], f, (-0.24, -0.17, 0.82), (0.24, 0.17, 1.5), h=0.0032, tris=6000, weights=TORSO_W,
         paint=_fabric_paint(0.06))
    # Shirt in the V.
    shirt = S.inter(S.offset(base, -0.008), S.offset(wedge, -0.004))
    shirt = S.displace(shirt, cloth_noise(0.0008, 40.0, 5))
    part("shirt", p["shirt"], shirt, (-0.1, -0.02, 1.27), (0.1, 0.16, 1.5), h=0.003, tris=500, weights=TORSO_W)
    # Lapels: a trim layer along the opening.
    k = math.sqrt(1 + 2.3 ** 2)
    band = lambda P: (1.3 + 2.3 * np.abs(P[..., 0]) - P[..., 2]) / k - 0.024  # noqa: E731
    lapel = S.inter(S.inter(S.offset(base, 0.0035), band), lambda P: np.maximum(0.03 - P[..., 1], 1.2 - P[..., 2]))
    lapel = S.sub(lapel, wedge, 0.002)
    part("lapels", p["coat_dark"], lapel, (-0.16, 0.0, 1.2), (0.16, 0.17, 1.5), h=0.0025, tris=800, weights=TORSO_W)
    # Hem band and belt.
    hem = S.inter(S.offset(base, 0.0028), slab(0.83, 0.85))
    part("coat_hem", p["coat_dark"], S.displace(hem, drape(0.9, 0.83, 0.0032, 9, 1)), (-0.22, -0.16, 0.82), (0.22, 0.16, 0.86),
         h=0.0026, tris=1400, weights="hips")
    belt = S.inter(S.offset(base, 0.0045), slab(0.985, 1.015))
    part("belt", p["leather"], belt, (-0.2, -0.15, 0.97), (0.2, 0.15, 1.03), h=0.0025, tris=700, weights="hips",
         paint=_leather_paint)
    prim(_rb("buckle", p["brass"], (0.0, 0.112, 1.0), (0.019, 0.004, 0.016)), "hips")
    # Brass buttons on the right panel.
    for i, z in enumerate((1.25, 1.17, 1.09, 0.93)):
        y = _surface_y(base, 0.045, z) + 0.002
        prim(blob("button_%d" % i, p["brass"], loc=(0.045, y, z), size=(0.0075, 0.004, 0.0075), segs=8), TORSO_W)
    if long_tails:
        for s, sx in SIDES:
            tail_rings = [(0.66, 0.205, 0.162), (0.78, 0.19, 0.148), (0.9, 0.174, 0.133)]
            tl = S.shell(S.offset(S.lathe(tail_rings), 0.003), 0.009)
            back_only = lambda P: P[..., 1] + 0.02  # noqa: E731
            t = S.inter(S.inter(tl, back_only, 0.01), lambda P, sx=sx: 0.006 - P[..., 0] * sx, 0.008)
            t = S.displace(t, drape(0.88, 0.7, 0.0042, 5, 4 + int(sx)))
            t = S.inter(t, slab(0.705, 0.9), 0.012)
            tw = lambda co, s=s: {"hips": 1 - smooth(0.92, 0.7, co.z), "tail_" + s: smooth(0.92, 0.7, co.z)}  # noqa: E731
            part("coat_tail_" + s, p["coat"], t, (min(0, sx * 0.21) - 0.01, -0.18, 0.69), (max(0, sx * 0.21) + 0.01, 0.0, 0.87),
                 h=0.0024, tris=1400, weights=tw, paint=_fabric_paint(0.06))


def _rb(name, m, c, half):
    from kit import box
    o = box(name, m, loc=c, size=tuple(2 * v for v in half), bevel=0.4)
    return o


def _surface_y(f, x, z, y0=0.0, y1=0.25):
    """March along +Y at (x, z) to find the front surface of f."""
    ys = np.linspace(y1, y0, 400, dtype=np.float32)
    P = np.stack([np.full_like(ys, x), ys, np.full_like(ys, z)], axis=-1)
    d = f(P)
    i = int(np.argmax(d < 0))
    return float(ys[i])


def sleeves(p, cuff=True, rolled=False, m=None):
    m = m or p["coat"]
    for s, sx in SIDES:
        x = SH_X * sx
        sl = S.chain([(x * 0.97, -0.01, 1.405, 0.05), (x, -0.013, ELBOW_Z, 0.042), (x, -0.007, 0.905, 0.037)], k=0.02)
        capf = S.ellip((x * 0.95, -0.01, 1.402), (0.055, 0.061, 0.055))

        def bunch(P, x=x):
            dz = P[..., 2] - ELBOW_Z
            ring = np.sin(dz * 150 + 2.0 * S.vnoise(P, 30.0, 7))
            return 0.0024 * ring * np.exp(-(dz / 0.07) ** 2)

        def f(P, sl=sl, capf=capf, bunch=bunch):
            d = S.smin(sl(P), capf(P), 0.02)
            d = d + bunch(P) + 0.0009 * S.vnoise(P, 30.0, 8)
            return d
        sw = along((x, 0, SH_Z), (x, 0, WRIST_Z), ["upper_arm_" + s, "forearm_" + s], [0.54])
        zbot = 0.9 if not rolled else 1.02
        ff = S.inter(f, lambda P, zbot=zbot: zbot - P[..., 2])
        part("sleeve_" + s, m, ff, (x - 0.08, -0.09, zbot - 0.01), (x + 0.08, 0.07, 1.48), h=0.0032, tris=1400,
             weights=sw, paint=_fabric_paint(0.05))
        if cuff:
            c = S.inter(S.offset(f, 0.004), slab(zbot, zbot + 0.04))
            part("cuff_" + s, p["coat_dark"], c, (x - 0.06, -0.06, zbot - 0.01), (x + 0.06, 0.05, zbot + 0.05), h=0.0022,
                 tris=500, weights="forearm_" + s)


def trousers(p, m=None, bottom=0.3, cuffs=False, under=1.0, top=1.03):
    """top: cut the waist off under a coat (round 6: the seat poked through the coat's back)."""
    m = m or p["trousers"]
    seat = S.ellip((0, -0.012, 0.95), (0.158 * under, 0.118 * under, 0.105))
    legs = [S.chain([(LEG_X * sx, 0.0, 0.95, 0.088 * under), (LEG_X * sx * 1.01, 0.006, KNEE_Z, 0.058),
                     (LEG_X * sx, -0.004, 0.22, 0.054), (LEG_X * sx, 0.0, 0.1, 0.056)], k=0.02) for sx in (-1, 1)]

    def knee_wr(P):
        dz = P[..., 2] - KNEE_Z
        return 0.0006 * np.sin(dz * 90 + 2 * S.vnoise(P, 25.0, 9)) * np.exp(-(dz / 0.05) ** 2) * (P[..., 1] < 0.0)

    def f(P):
        d = S.smin(seat(P), np.minimum(legs[0](P), legs[1](P)), 0.03)
        d = d + knee_wr(P) + 0.001 * S.vnoise(P * np.array([1, 1, 0.4], np.float32), 25.0, 10)
        # Inner-leg seam + side seam grooves.
        ax = np.abs(np.abs(P[..., 0]) - LEG_X)
        d = d + 0.0012 * np.exp(-((P[..., 1] + 0.0) / 0.004) ** 2) * (ax > 0.04) * (P[..., 2] < 0.85)
        return d
    ff = S.inter(f, lambda P: np.maximum(bottom - P[..., 2], P[..., 2] - top))

    def w(co):
        s = "L" if co.x < 0 else "R"
        x = LEG_X * (-1 if co.x < 0 else 1)
        lw = along((x, 0, HIP_Z), (x, 0, ANKLE_Z), ["thigh_" + s, "shin_" + s], [(HIP_Z - KNEE_Z) / (HIP_Z - ANKLE_Z)])(co)
        k = smooth(0.985, 0.88, co.z) * smooth(0.0, 0.05, abs(co.x))
        out = {b: v * k for b, v in lw.items()}
        out["hips"] = out.get("hips", 0) + (1 - k)
        return out
    part("trousers", m, ff, (-0.2, -0.15, bottom - 0.01), (0.2, 0.14, top + 0.01), h=0.0036, tris=2600, weights=w,
         paint=_fabric_paint(0.05))
    if cuffs:
        for s, sx in SIDES:
            c = S.inter(S.offset(legs[0 if sx < 0 else 1], 0.007), slab(bottom, bottom + 0.045))
            c = S.displace(c, lambda P: 0.0015 * np.sin(angle(P, 0) * 8))
            part("trouser_cuff_" + s, m, c, (LEG_X * sx - 0.08, -0.08, bottom - 0.01), (LEG_X * sx + 0.08, 0.08, bottom + 0.06),
                 h=0.0025, tris=500, weights="shin_" + s)


def boots(p, shaft_top=0.37, m=None, rubber=False):
    m = m or p["boot"]
    for s, sx in SIDES:
        x = LEG_X * sx
        shaft = S.chain([(x, -0.006, shaft_top, 0.06 if not rubber else 0.066), (x, -0.004, 0.13, 0.052)], k=0.0)
        foot = S.rbox((x, 0.04, 0.052), (0.046, 0.108, 0.042), 0.03)
        toe = S.ellip((x, 0.118, 0.048), (0.047, 0.05, 0.043))
        heel = S.ellip((x, -0.04, 0.06), (0.046, 0.045, 0.055))

        def f(P, shaft=shaft, foot=foot, toe=toe, heel=heel):
            d = S.smin(shaft(P), foot(P), 0.035)
            d = S.smin(d, toe(P), 0.02)
            d = S.smin(d, heel(P), 0.02)
            # Ankle creases.
            dz = P[..., 2] - 0.13
            d = d + 0.0008 * np.sin(dz * 110 + 1.5 * S.vnoise(P, 30.0, 11)) * np.exp(-(dz / 0.035) ** 2)
            return d
        body = S.inter(f, lambda P: 0.02 - P[..., 2])

        def w(co, s=s):
            k = smooth(-0.02, 0.05, co.y) * smooth(0.16, 0.08, co.z)
            return {"shin_" + s: 1 - k, "foot_" + s: k}
        part("boot_" + s, m, body, (x - 0.07, -0.1, 0.015), (x + 0.07, 0.18, shaft_top + 0.07), h=0.003, tris=1500,
             weights=w, paint=_leather_paint if not rubber else None)
        sole = S.inter(S.offset(f, 0.004), slab(-0.001, 0.024))
        part("sole_" + s, p["sole"], sole, (x - 0.07, -0.1, -0.005), (x + 0.07, 0.18, 0.03), h=0.0025, tris=500,
             weights=lambda co, s=s: {"foot_" + s: smooth(-0.02, 0.05, co.y), "shin_" + s: 1 - smooth(-0.02, 0.05, co.y)})
        if rubber:
            rim = S.torus((x, -0.006, shaft_top - 0.004), 0.066, 0.009)
            part("boot_rim_" + s, m, rim, (x - 0.09, -0.09, shaft_top - 0.03), (x + 0.09, 0.09, shaft_top + 0.02), h=0.002,
                 tris=500, weights="shin_" + s)
        if not rubber:
            cuff = S.inter(S.offset(shaft, 0.006), slab(shaft_top - 0.045, shaft_top + 0.004))
            cuff = S.displace(cuff, lambda P: 0.0012 * S.vnoise(P, 60.0, 12))
            part("boot_cuff_" + s, p["leather_dk"], cuff, (x - 0.08, -0.08, shaft_top - 0.06), (x + 0.08, 0.07, shaft_top + 0.02),
                 h=0.0022, tris=500, weights="shin_" + s)
            for i, z in enumerate((0.24,)):
                st = S.inter(S.offset(shaft, 0.0035), tilted_slab((x, 0, z), (0, -0.25, 1), 0.008))
                part("boot_strap_%s%d" % (s, i), p["leather_dk"], st, (x - 0.08, -0.08, z - 0.04), (x + 0.08, 0.08, z + 0.04),
                     h=0.0022, tris=300, weights="shin_" + s)
                y = _surface_y(shaft, x + 0.035 * sx, z) + 0.003
                prim(_rb("boot_buckle_%s%d" % (s, i), p["brass"], (x + 0.042 * sx, y - 0.02, z), (0.005, 0.009, 0.009)), "shin_" + s)


def _fabric_paint(k):
    """Slightly darker low down (dust) and in deep areas (AO adds the rest)."""
    def fn(co, n):
        d = 1.0 - k * smooth(0.95, 0.75, co.z) * 0.5
        top = 1.0 + 0.0 * n.z
        return (d * top, d * top, d * top)
    return fn


def _leather_paint(co, n):
    # Worn lighter on upward / forward-facing edges.
    w = max(0.0, n.y) * 0.08 + max(0.0, n.z) * 0.05
    return (min(1.0, 0.9 + w), min(1.0, 0.9 + w * 0.9), min(1.0, 0.9 + w * 0.7))
