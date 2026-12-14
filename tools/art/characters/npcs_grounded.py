"""The shared NPC model in the grounded, friendly style (art round 5).

Every variant is its own mesh (a node in Godot) skinned to the shared armature,
so game/scripts/art/npc_look.gd can switch them on and off.

Mesh names (= Godot node names under Armature/Skeleton3D):
  Body                          jacket, shirt, trousers, boots, hands (always on)
  Head_A Head_B Head_C Head_D   faces: man, woman, old man, old woman (one shown)
  Hair_Short Hair_Bun Hair_Braid Hair_Bald Hair_Curly Hair_Pony Hair_Long Hair_Bob
  Hat_Brim Hat_Cap Hat_Top Hat_Beanie Hat_Bandana Hat_Souwester
  Beard Moustache Glasses Pipe Flower Apron Scarf Bag ToolBelt LongCoat Vest Hammer
  Jumper Kerchief Shawl         (round 6: neck options that fill the jacket's V)
Tinted materials: npc_coat npc_trim npc_trousers npc_skin npc_nose npc_hair
  npc_hat npc_scarf npc_accent (brows use npc_hair, so they go grey with the hair).
"""
import math

import numpy as np

import head as H
import sdf as S
from gear import CRAN, hair_mass, _rot_to
from grounded import (COAT_RINGS, SH_X, SIDES, TORSO_W, _fabric_paint, _leather_paint, _rb, _surface_y, angle, boots,
                      coat, face, hand, part, prim, slab, sleeves, tilted_slab, torso_base, trousers)
from kit import blob, hexc, mat
from rig import along, by_z, smooth

HEADS = {
    # name: face() keywords
    "Head_A": dict(fem=0.1, jaw=1.06, nose=1.08, cheek=1.0, width=1.02, smile=1.1),
    "Head_B": dict(fem=1.0, nose=0.92, cheek=1.06, smile=1.25),
    "Head_C": dict(fem=0.0, age=1.0, jaw=1.04, nose=1.14, cheek=0.96, smile=1.0),
    "Head_D": dict(fem=0.9, age=0.9, nose=1.04, cheek=1.0, smile=1.15),
}
NECK_W = by_z([(1.40, "chest"), (1.5, "neck"), (1.56, "head")])


def npc_palette(p):
    p["hat"] = mat("npc_hat", hexc("#8a5a2b"), rough=0.75)
    p["accent"] = mat("npc_accent", hexc("#d9534f"), rough=0.8)
    p["apron"] = mat("apron", hexc("#e9e2d0"), rough=0.9)
    p["wood"] = mat("wood", hexc("#8a5a34"), rough=0.7)
    p["iron"] = mat("iron", hexc("#6c7076"), rough=0.4, metal=0.6)
    p["petal"] = mat("flower", hexc("#f0e6f0"), rough=0.7)
    p["petal_c"] = mat("flower_centre", hexc("#f2c14e"), rough=0.7)
    p["glasses"] = mat("glasses", hexc("#b8893a"), rough=0.35, metal=0.7)
    p["white"] = mat("cloth_white", hexc("#f1ece0"), rough=0.95)
    return p


# ---------------------------------------------------------------------------
# Body and faces
# ---------------------------------------------------------------------------

def body(p):
    coat(p, long_tails=False)
    sleeves(p, cuff=True)
    for s, sx in SIDES:
        hand(p, s, sx, p["skin"], tris=820)
    trousers(p, bottom=0.3, under=0.84, top=0.94)
    boots(p, shaft_top=0.3)


def heads(p):
    for name, kw in HEADS.items():
        face(p, name=name, group=name, tris=2700, small=True, **kw)


# ---------------------------------------------------------------------------
# Hair
# ---------------------------------------------------------------------------

def _hp(co, n):
    k = 0.84 + 0.16 * smooth(1.6, 1.75, co.z)
    return (k, k * 0.98, k * 0.96)


def hairs(p):
    m = p["hair"]
    hair_mass("Hair_Short", m, "Hair_Short", front=1.676, side=1.6, back=1.56, tris=2200,
              extra=S.ellip((0.02, 0.055, 1.716), (0.04, 0.03, 0.012), deg=(-15, 0, 0)))
    hair_mass("Hair_Bun", m, "Hair_Bun", front=1.684, side=1.6, back=1.56, tris=2000, clumps=40, part_x=0.0)
    bun = S.displace(S.ellip((0, -0.108, 1.628), (0.038, 0.032, 0.034)),
                     lambda P: 0.0009 * np.sin(np.arctan2(P[..., 0], P[..., 2] - 1.628) * 10 + P[..., 1] * 150))
    part("bun", m, bun, (-0.06, -0.16, 1.58), (0.06, -0.06, 1.68), h=0.0018, tris=900, weights="head", group="Hair_Bun",
         paint=_hp)
    tie = S.torus((0, -0.083, 1.628), 0.03, 0.005, deg=(90, 0, 0))
    part("bun_tie", p["accent"], tie, (-0.05, -0.1, 1.59), (0.05, -0.07, 1.67), h=0.0014, tris=300, weights="head",
         group="Hair_Bun")
    # Braid: one plait down the back.
    hair_mass("Hair_Braid", m, "Hair_Braid", front=1.684, side=1.6, back=1.56, tris=2000, clumps=40, part_x=0.0)
    beads = []
    for i in range(8):
        t = i / 7
        z = 1.6 - 0.24 * t
        y = -0.1 - 0.03 * math.sin(t * 2.2)
        x = 0.006 * (1 if i % 2 else -1)
        beads.append(S.ellip((x, y, z), (0.02 - 0.006 * t, 0.017 - 0.004 * t, 0.024 - 0.004 * t), deg=(0, 22 * (1 if i % 2 else -1), 0)))
    braid = S.union(*beads, k=0.006)
    part("braid", m, braid, (-0.05, -0.16, 1.32), (0.05, -0.05, 1.65), h=0.0022, tris=900,
         weights=by_z([(1.4, "chest"), (1.5, "neck"), (1.58, "head")]), group="Hair_Braid", paint=_hp)
    part("braid_tie", p["accent"], S.torus((0, -0.122, 1.375), 0.014, 0.004), (-0.03, -0.15, 1.36), (0.03, -0.09, 1.39),
         h=0.0012, tris=200, weights="chest", group="Hair_Braid")
    # Bald: a horseshoe of hair round the back and sides.
    shell = S.offset(CRAN, 0.006)

    def bald(P):
        d = S.smax(shell(P), np.maximum(P[..., 2] - 1.635 - 0.02 * np.maximum(0, -P[..., 1] / 0.1), 1.56 - P[..., 2]), 0.008)
        d = S.smax(d, P[..., 1] - 0.03, 0.01)
        return d + 0.0007 * np.sin(np.arctan2(P[..., 0], P[..., 1]) * 40)
    part("Hair_Bald", m, bald, (-0.11, -0.13, 1.54), (0.11, 0.06, 1.68), h=0.002, tris=1400, weights="head",
         group="Hair_Bald", paint=_hp)
    # Curly: a fuller mass of lumps.
    cur = S.offset(CRAN, 0.016)
    hl_c = lambda P: (1.6 + 0.085 * np.clip(np.cos(np.arctan2(P[..., 0], P[..., 1] + 0.014)), 0, 1) ** 1.4) - P[..., 2]  # noqa: E731

    def curly(P):
        d = cur(P) - 0.0065 * (S.vnoise(P, 55.0, 71) + 0.5)
        return S.smax(d, hl_c(P), 0.01)
    part("Hair_Curly", m, curly, (-0.13, -0.15, 1.54), (0.13, 0.12, 1.8), h=0.0024, tris=2800, weights="head",
         group="Hair_Curly", paint=_hp)
    # Pony: hair pulled back into a tail.
    hair_mass("Hair_Pony", m, "Hair_Pony", front=1.688, side=1.6, back=1.56, tris=2000, clumps=44, part_x=0.0)
    pony = S.chain([(0, -0.1, 1.655, 0.018), (0, -0.13, 1.6, 0.021), (0, -0.14, 1.52, 0.017), (0, -0.13, 1.44, 0.006)], k=0.01)
    pony = S.displace(pony, lambda P: 0.0008 * np.sin(np.arctan2(P[..., 0], P[..., 1] + 0.13) * 12))
    part("pony", m, pony, (-0.05, -0.18, 1.42), (0.05, -0.07, 1.68), h=0.0018, tris=900,
         weights=by_z([(1.45, "neck"), (1.6, "head")]), group="Hair_Pony", paint=_hp)
    part("pony_tie", p["accent"], S.torus((0, -0.105, 1.645), 0.019, 0.005, deg=(65, 0, 0)), (-0.04, -0.13, 1.62),
         (0.04, -0.08, 1.67), h=0.0012, tris=200, weights="head", group="Hair_Pony")
    # Long: hair falling to the shoulders.
    back = S.ellip((0, -0.06, 1.53), (0.085, 0.06, 0.12))
    hair_mass("Hair_Long", m, "Hair_Long", front=1.684, side=1.56, back=1.48, puff=0.011, tris=2600, part_x=0.012,
              extra=S.inter(back, lambda P: P[..., 1] + 0.005 - 0.0 * P[..., 2]))
    # Bob: chin length all round with a soft fringe.
    bobx = S.inter(S.ellip((0, -0.01, 1.62), (0.098, 0.112, 0.105)), lambda P: P[..., 1] - 0.045)
    hair_mass("Hair_Bob", m, "Hair_Bob", front=1.672, side=1.555, back=1.54, puff=0.012, tris=2600, part_x=0.0, extra=bobx)


# ---------------------------------------------------------------------------
# Hats
# ---------------------------------------------------------------------------

def hats(p):
    hat, band = p["hat"], p["coat_dark"]
    cy = -0.012

    def brim_f(r0, R, z0, droop, w=1.0):
        def f(P):
            x, y, z = P[..., 0], (P[..., 1] - cy) / 1.06, P[..., 2]
            r = np.sqrt(x * x + y * y)
            zb = z0 - droop * np.maximum(0.0, r - r0) ** 1.4
            return S.smax(np.abs(z - zb) - 0.0035 * w, r - R, 0.004)
        return f
    # Brim: a soft felt hat.
    crown = S.lathe([(1.7, 0.094, 0.108), (1.77, 0.088, 0.1), (1.81, 0.078, 0.09), (1.826, 0.06, 0.07)], center=(0, cy))
    pinch = S.ellip((0, cy + 0.035, 1.84), (0.024, 0.065, 0.03))
    br = brim_f(0.1, 0.168, 1.712, 0.2)

    def brim_hat(P):
        return S.smin(br(P), S.smax(crown(P), -pinch(P), 0.01), 0.008) + 0.0004 * S.vnoise(P, 40.0, 81)
    part("hat_brim", hat, brim_hat, (-0.19, -0.2, 1.64), (0.19, 0.19, 1.85), h=0.0026, tris=2400, weights="head",
         group="Hat_Brim")
    part("hat_brim_band", band, S.inter(S.offset(crown, 0.003), slab(1.716, 1.738)), (-0.12, -0.13, 1.7), (0.12, 0.11, 1.75),
         h=0.002, tris=600, weights="head", group="Hat_Brim")
    # Cap: a peaked harbour / flat cap.
    dome = S.ellip((0, 0.0, 1.715), (0.1, 0.112, 0.06), deg=(-6, 0, 0))
    cut = lambda P: 1.692 - P[..., 2] + 0.12 * P[..., 1]  # noqa: E731
    peak = S.inter(S.ellip((0, 0.1, 1.695), (0.072, 0.055, 0.006), deg=(14, 0, 0)), lambda P: 0.075 - P[..., 1])

    def cap(P):
        d = S.smax(dome(P), cut(P), 0.006)
        return S.smin(d, peak(P), 0.006) + 0.0004 * S.vnoise(P, 40.0, 82)
    part("hat_cap", hat, cap, (-0.12, -0.13, 1.66), (0.12, 0.17, 1.79), h=0.0022, tris=2000, weights="head",
         group="Hat_Cap")
    part("hat_cap_band", band, S.inter(S.offset(dome, 0.0025), tilted_slab((0, 0, 1.7), (0, -0.12, 1), 0.007)),
         (-0.12, -0.13, 1.68), (0.12, 0.1, 1.73), h=0.0018, tris=600, weights="head", group="Hat_Cap")
    prim(blob("hat_cap_button", p["brass"], loc=(0, 0.004, 1.773), size=(0.008, 0.008, 0.004), segs=8), "head",
         group="Hat_Cap")
    # Top: a short stovepipe with a band and goggles.
    top = S.lathe([(1.7, 0.09, 0.103), (1.75, 0.088, 0.1), (1.81, 0.091, 0.103), (1.835, 0.091, 0.103)], center=(0, cy))
    tbrim = brim_f(0.1, 0.135, 1.71, -0.25, 1.1)
    part("hat_top", hat, lambda P: S.smin(top(P), tbrim(P), 0.006), (-0.16, -0.17, 1.66), (0.16, 0.16, 1.87), h=0.0026,
         tris=1800, weights="head", group="Hat_Top")
    part("hat_top_band", band, S.inter(S.offset(top, 0.0025), slab(1.705, 1.73)), (-0.11, -0.13, 1.69), (0.11, 0.11, 1.74),
         h=0.002, tris=500, weights="head", group="Hat_Top")
    for s, sx in SIDES:
        c = (0.036 * sx, 0.085, 1.745)
        part("hat_top_goggle_" + s, p["brass"], S.torus(c, 0.016, 0.0045, deg=(-80, 0, 0)), (c[0] - 0.025, 0.06, 1.72),
             (c[0] + 0.025, 0.11, 1.77), h=0.0012, tris=300, weights="head", group="Hat_Top")
        part("hat_top_lens_" + s, p["glass"], S.cyl(c, 0.013, 0.003, deg=(-80, 0, 0)), (c[0] - 0.02, 0.07, 1.725),
             (c[0] + 0.02, 0.1, 1.765), h=0.0012, tris=120, weights="head", group="Hat_Top")
    # Beanie: knit, with a turned-up cuff and a pom.
    dome2 = S.ellip((0, -0.022, 1.69), (0.092, 0.108, 0.094), deg=(-8, 0, 0))
    cut_c = np.array((0, 0.1, 1.668))
    cut_n = np.array((0, -0.3, 0.95))
    above = lambda P: -S.plane(cut_c, cut_n)(P)  # noqa: E731
    part("hat_beanie", hat, lambda P: S.smax(dome2(P), above(P), 0.004) + 0.0006 * np.sin(P[..., 2] * 420),
         (-0.12, -0.15, 1.62), (0.12, 0.12, 1.8), h=0.0024, tris=1800, weights="head", group="Hat_Beanie")
    cuff = S.inter(S.offset(dome2, 0.006), tilted_slab(cut_c + cut_n * 0.016, cut_n, 0.015), 0.004)
    cuff = S.displace(cuff, lambda P: 0.0012 * np.sin(np.arctan2(P[..., 0], P[..., 1] + 0.022) * 60))
    part("hat_beanie_cuff", hat, cuff, (-0.12, -0.15, 1.6), (0.12, 0.13, 1.74), h=0.003, tris=1200, weights="head",
         group="Hat_Beanie")
    pom = S.displace(S.sphere((0, -0.04, 1.79), 0.024), lambda P: 0.0022 * S.vnoise(P, 120.0, 83))
    part("hat_beanie_pom", p["white"], pom, (-0.035, -0.075, 1.76), (0.035, -0.005, 1.82), h=0.0016, tris=500,
         weights="head", group="Hat_Beanie")
    # Bandana: a cloth tied over the head, knot and tails at the back.
    shell = S.offset(CRAN, 0.0165)
    bc = np.array((0, 0.1, 1.676))
    bn = np.array((0, -0.25, 0.97))
    ab = lambda P: -S.plane(bc, bn)(P)  # noqa: E731

    def bandana(P):
        d = S.smax(shell(P), ab(P), 0.004)
        d = S.smax(d, 1.6 - P[..., 2] - 0.05 * np.maximum(0, P[..., 1]), 0.006)
        return d + 0.0012 * np.sin(np.arctan2(P[..., 0], P[..., 1]) * 7 + 3 * S.vnoise(P, 18.0, 84)) * S.smoothstep(1.72, 1.64, P[..., 2])
    part("hat_bandana", hat, bandana, (-0.12, -0.13, 1.58), (0.12, 0.12, 1.79), h=0.0022, tris=2000, weights="head",
         group="Hat_Bandana")
    knot = S.union(S.ellip((0, -0.112, 1.625), (0.018, 0.014, 0.016)),
                   S.ellip((-0.014, -0.118, 1.59), (0.01, 0.005, 0.026), deg=(0, -18, 0)),
                   S.ellip((0.016, -0.118, 1.587), (0.01, 0.005, 0.03), deg=(0, 22, 0)), k=0.006)
    part("hat_bandana_knot", hat, knot, (-0.05, -0.14, 1.55), (0.05, -0.09, 1.65), h=0.0015, tris=600, weights="head",
         group="Hat_Bandana")
    # Sou'wester: oilskin dome with a long back brim (fisherfolk).
    dome3 = S.ellip((0, -0.016, 1.685), (0.094, 0.11, 0.09))

    def sbrim(P):
        x, y, z = P[..., 0], P[..., 1] + 0.016, P[..., 2]
        r = np.sqrt(x * x + y * y)
        az = np.arctan2(x, y)
        R = 0.15 + 0.045 * np.maximum(0, -np.cos(az)) - 0.025 * np.maximum(0, np.cos(az))
        zb = 1.674 - 0.32 * np.maximum(0, r - 0.09)
        return S.smax(np.abs(z - zb) - 0.0035, r - R, 0.004)

    def souw(P):
        d = S.smax(dome3(P), 1.667 - P[..., 2], 0.003)
        d = S.smin(d, sbrim(P), 0.01)
        az = np.arctan2(P[..., 0], P[..., 1] + 0.016)
        return d + 0.0011 * np.exp(-((np.abs(az) * 0.09) / 0.003) ** 2) * (P[..., 2] > 1.69)
    part("hat_souwester", hat, souw, (-0.2, -0.24, 1.58), (0.2, 0.18, 1.79), h=0.0026, tris=2400, weights="head",
         group="Hat_Souwester")


# ---------------------------------------------------------------------------
# Extras
# ---------------------------------------------------------------------------

def face_extras(p):
    sk = H.skull(0.0, 0.0, jaw=1.06, nose=1.08)
    m = p["hair"]
    zmax = lambda P: 1.548 + 0.9 * np.abs(P[..., 0])  # noqa: E731
    mouth_hole = S.ellip((0, 0.09, 1.532), (0.021, 0.03, 0.0105))

    def beard(P):
        d = S.offset(sk, 0.0075 + 0.004 * S.smoothstep(1.56, 1.5, P[..., 2]))(P)
        d = S.smax(d, P[..., 2] - np.minimum(zmax(P), 1.605), 0.005)
        d = S.smax(d, -0.035 - P[..., 1] + 0.0 * P[..., 2], 0.01)
        d = S.smax(d, 1.47 - P[..., 2], 0.01)
        d = S.smax(d, -mouth_hole(P), 0.004)
        return d + 0.0009 * np.sin(P[..., 0] * 260 + 2 * S.vnoise(P, 50.0, 91)) + 0.0006 * S.vnoise(P, 90.0, 92)
    part("Beard", m, beard, (-0.1, -0.06, 1.46), (0.1, 0.14, 1.62), h=0.0022, tris=2400, weights=by_z([(1.48, "neck"), (1.53, "head")]),
         group="Beard", paint=_hp)
    mo = S.union(S.ellip((-0.016, 0.1, 1.548), (0.018, 0.008, 0.0065), deg=(0, -18, 0)),
                 S.ellip((0.016, 0.1, 1.548), (0.018, 0.008, 0.0065), deg=(0, 18, 0)), k=0.006)
    mo = S.displace(mo, lambda P: 0.0005 * np.sin(P[..., 0] * 400))
    part("moustache", m, mo, (-0.045, 0.08, 1.53), (0.045, 0.115, 1.565), h=0.0012, tris=700, weights="head",
         group="Moustache")
    # Glasses: round brass rims.
    g = p["glasses"]
    rims = []
    for sx in (-1, 1):
        c = (H.EYE_X * sx, 0.098, H.EYE_Z)
        rims.append(S.torus(c, 0.0158, 0.0012, deg=(90, 0, 0)))
        rims.append(S.capsule((0.049 * sx, 0.096, H.EYE_Z + 0.003), (0.077 * sx, 0.0, 1.618), 0.0011))
    rims.append(S.capsule((-0.0175, 0.1, H.EYE_Z + 0.003), (0.0175, 0.1, H.EYE_Z + 0.003), 0.0011))
    part("glasses", g, S.union(*rims), (-0.085, -0.01, 1.59), (0.085, 0.11, 1.64), h=0.0006, tris=1200, weights="head",
         group="Glasses")
    lens = S.union(*[S.cyl((H.EYE_X * sx, 0.098, H.EYE_Z), 0.0152, 0.0005, deg=(90, 0, 0)) for sx in (-1, 1)])
    part("glasses_lens", p["glass"], lens, (-0.055, 0.09, 1.59), (0.055, 0.106, 1.635), h=0.0008, tris=150,
         weights="head", group="Glasses")
    # Pipe from the mouth corner.
    pipe = S.union(S.capsule((0.012, 0.094, 1.531), (0.036, 0.13, 1.518), 0.003),
                   S.sub(S.cyl((0.04, 0.136, 1.528), 0.0085, 0.012, round_=0.002), S.cyl((0.04, 0.136, 1.534), 0.006, 0.01)),
                   k=0.002)
    part("pipe", p["wood"], pipe, (0.0, 0.085, 1.5), (0.06, 0.15, 1.545), h=0.0009, tris=400, weights="head",
         group="Pipe")


def body_extras(p):
    base = torso_base()
    # Flower on the left lapel.
    y = _surface_y(base, -0.075, 1.33) + 0.004
    pet = []
    for i in range(5):
        a = 2 * math.pi * i / 5
        pet.append(S.ellip((-0.075 + 0.009 * math.cos(a), y + 0.003, 1.33 + 0.009 * math.sin(a)), (0.0075, 0.003, 0.0075)))
    part("flower", p["petal"], S.union(*pet, k=0.002), (-0.1, y - 0.01, 1.31), (-0.05, y + 0.015, 1.35), h=0.0009,
         tris=300, weights="chest", group="Flower")
    prim(blob("flower_c", p["petal_c"], loc=(-0.075, y + 0.006, 1.33), size=(0.0045, 0.003, 0.0045), segs=8), "chest",
         group="Flower")
    # Scarf: a wrap and a hanging end.
    wrap1 = S.torus((0, -0.01, 1.468), 0.063, 0.022, deg=(-10, 0, 0), sy=0.95)
    wrap2 = S.torus((0, -0.004, 1.44), 0.072, 0.021, deg=(6, 0, 0), sy=0.92)
    end = S.rbox((-0.045, 0.092, 1.36), (0.026, 0.008, 0.06), 0.007, deg=(-12, -6, 4))

    def scarf(P):
        d = S.smin(S.smin(wrap1(P), wrap2(P), 0.012), end(P), 0.01)
        return d + 0.0005 * np.sin(angle(P, -0.01) * 40)
    part("scarf", p["scarf"], scarf, (-0.12, -0.11, 1.28), (0.12, 0.13, 1.51), h=0.0025, tris=2000,
         weights=by_z([(1.4, "chest"), (1.47, "neck")]), group="Scarf")
    # Bag: a satchel on a strap.
    c = np.array((0.0, 0.0, 1.21))
    n = np.cross(np.array((-0.3, 0.0, -0.44)), (0, 1, 0))
    strap = S.inter(S.shell(S.offset(base, 0.005), 0.0075), tilted_slab(c, n, 0.0125))
    strap = S.inter(strap, lambda P: np.maximum(0.985 - P[..., 2], P[..., 2] - 1.52))
    part("bag_strap", p["leather_dk"], strap, (-0.23, -0.17, 0.97), (0.23, 0.17, 1.53), h=0.0025, tris=1200,
         weights=TORSO_W, group="Bag")
    bag = S.rbox((-0.205, 0.0, 0.95), (0.028, 0.1, 0.075), 0.017, deg=(0, -6, 0))
    part("bag", p["leather"], bag, (-0.26, -0.13, 0.86), (-0.15, 0.13, 1.04), h=0.0028, tris=900, weights="satchel",
         group="Bag", paint=_leather_paint)
    flap = S.inter(S.offset(bag, 0.0035), lambda P: 0.975 - P[..., 2] - 0.4 * (P[..., 0] + 0.2))
    part("bag_flap", p["leather_dk"], flap, (-0.27, -0.13, 0.9), (-0.15, 0.13, 1.04), h=0.0024, tris=600,
         weights="satchel", group="Bag")
    # Tool belt: a wide belt with pouches and a spanner.
    belt = S.inter(S.offset(base, 0.009), slab(0.95, 0.99))
    part("toolbelt", p["leather_dk"], belt, (-0.21, -0.16, 0.94), (0.21, 0.16, 1.0), h=0.0026, tris=900, weights="hips",
         group="ToolBelt")
    for i, (x, yy) in enumerate(((0.14, 0.07), (-0.12, 0.08))):
        yb = _surface_y(base, x, 0.93) + 0.012
        pouch = S.rbox((x, yb, 0.925), (0.03, 0.014, 0.04), 0.01)
        part("pouch_%d" % i, p["leather"], pouch, (x - 0.05, yb - 0.03, 0.87), (x + 0.05, yb + 0.03, 0.98), h=0.002,
             tris=400, weights="hips", group="ToolBelt", paint=_leather_paint)
    sp = S.union(S.capsule((0.17, 0.06, 0.96), (0.175, 0.07, 0.86), 0.0045), S.torus((0.175, 0.07, 0.85), 0.009, 0.003,
                                                                                 deg=(90, 0, 0)))
    part("spanner", p["iron"], sp, (0.15, 0.04, 0.83), (0.2, 0.1, 0.98), h=0.0012, tris=300, weights="hips",
         group="ToolBelt")
    # Apron: bib + skirt (cooks, gardeners, net menders).
    sbase = torso_base(COAT_RINGS)
    bib = S.inter(S.shell(S.offset(sbase, 0.007), 0.007),
                  lambda P: np.maximum(np.maximum(np.abs(P[..., 0]) - 0.09, 0.03 - P[..., 1]),
                                       np.maximum(0.98 - P[..., 2], P[..., 2] - 1.32)))
    skirt_rings = [(0.55, 0.205, 0.17), (0.7, 0.196, 0.16), (0.86, 0.188, 0.15), (0.95, 0.184, 0.146), (1.06, 0.176, 0.14)]
    skirt = S.inter(S.shell(S.lathe(skirt_rings), 0.007),
                    lambda P: np.maximum(np.maximum(np.abs(P[..., 0]) - (0.12 + 0.05 * S.smoothstep(1.0, 0.7, P[..., 2])),
                                                    0.0 - P[..., 1]),
                                         np.maximum(0.57 - P[..., 2], P[..., 2] - 1.03)))

    def apron(P):
        d = S.smin(bib(P), skirt(P), 0.02)
        return d + 0.0016 * np.sin(np.arctan2(P[..., 0], P[..., 1]) * 9 + 2 * S.vnoise(P, 10.0, 93)) * S.smoothstep(0.95, 0.7, P[..., 2])

    def aw(co):
        s = "L" if co.x < 0 else "R"
        k = smooth(0.9, 0.6, co.z) * 0.5 * smooth(0.0, 0.08, abs(co.x))
        b = TORSO_W(co)
        out = {kk: v * (1 - k) for kk, v in b.items()}
        out["thigh_" + s] = k
        return out
    part("apron", p["apron"], apron, (-0.23, -0.01, 0.55), (0.23, 0.22, 1.34), h=0.0026, tris=3000, weights=aw, group="Apron")
    nstrap = S.inter(S.shell(S.offset(sbase, 0.005), 0.008),
                     lambda P: np.abs(np.abs(P[..., 0]) - 0.075 + 0.25 * (P[..., 2] - 1.33)) - 0.008)
    nstrap = S.inter(nstrap, lambda P: np.maximum(1.32 - P[..., 2], P[..., 2] - 1.5))
    part("apron_strap", p["apron"], nstrap, (-0.14, -0.14, 1.31), (0.14, 0.16, 1.51), h=0.0024, tris=600,
         weights=TORSO_W, group="Apron")
    # Long coat: a skirt from the waist to below the knee, open at the front.
    lc_rings = [(0.5, 0.215, 0.18, 0.0), (0.68, 0.198, 0.164, 0.0), (0.85, 0.182, 0.144, 0.0), (0.95, 0.172, 0.132, 0.0),
                (1.02, 0.164, 0.122, 0.0)]
    lc = S.shell(S.offset(S.lathe(lc_rings), 0.002), 0.014)

    def longcoat(P):
        x, y, z = P[..., 0], P[..., 1], P[..., 2]
        gap = 0.012 + 0.11 * np.clip(0.95 - z, 0, 1)
        d = S.smax(lc(P), -np.maximum(np.abs(x) - gap, 0.04 - y), 0.006)
        d = S.smax(d, 0.52 - z, 0.01)
        d = S.smax(d, z - 1.0, 0.01)
        return d + 0.003 * np.sin(np.arctan2(x, y) * 7 + 1.5 * S.vnoise(P, 6.0, 94)) * S.smoothstep(0.92, 0.6, z)

    def lw(co):
        s = "L" if co.x < 0 else "R"
        k = smooth(0.92, 0.55, co.z) * 0.6
        return {"hips": 1 - k, "thigh_" + s: k}
    part("longcoat", p["coat"], longcoat, (-0.25, -0.21, 0.5), (0.25, 0.21, 1.03), h=0.004, tris=3400, weights=lw,
         group="LongCoat", paint=_fabric_paint(0.06))
    # Vest: a waistcoat over the jacket front, in the trim colour.
    wedge_k = math.sqrt(1 + 2.0 ** 2)

    def vest(P):
        d = S.shell(S.offset(base, 0.0055), 0.006)(P)
        d = S.smax(d, np.maximum(0.96 - P[..., 2], P[..., 2] - 1.4), 0.004)
        d = S.smax(d, -((1.22 + 2.0 * np.abs(P[..., 0]) - P[..., 2]) / wedge_k), 0.004)  # V neck
        d = S.smax(d, -P[..., 1] - 0.02, 0.01)  # front only
        return d
    part("vest", p["accent"], vest, (-0.22, -0.04, 0.95), (0.22, 0.17, 1.41), h=0.0026, tris=1800, weights=TORSO_W,
         group="Vest", paint=_fabric_paint(0.04))
    for i, z in enumerate((1.17, 1.1, 1.03)):
        yb = _surface_y(base, 0.012, z) + 0.0085
        prim(blob("vest_button_%d" % i, p["brass"], loc=(0.012, yb, z), size=(0.006, 0.003, 0.006), segs=8), TORSO_W,
             group="Vest")
    neck_extras(p, base)
    # Hammer, held in the right hand.
    x = SH_X - 0.004
    hm = S.capsule((x, -0.04, 0.80), (x, 0.17, 0.775), 0.0085)
    part("hammer_handle", p["wood"], hm, (x - 0.02, -0.06, 0.75), (x + 0.02, 0.19, 0.82), h=0.0016, tris=300,
         weights="hand_R", group="Hammer")
    hh = S.rbox((x, 0.17, 0.79), (0.012, 0.014, 0.042), 0.004)
    part("hammer_head", p["iron"], hh, (x - 0.02, 0.15, 0.74), (x + 0.02, 0.19, 0.84), h=0.0014, tris=200,
         weights="hand_R", group="Hammer")


def neck_extras(p, base):
    """Round 6: three ways to fill the jacket's V, so people stop looking uniformed.

    Jumper    a knitted roll neck + a ribbed front in the accent colour (hides the shirt)
    Kerchief  a knotted neckerchief with two points hanging over the shirt (accent)
    Shawl     a knitted capelet over the shoulders, pointed at the front (scarf colour)"""
    wedge = lambda P: np.maximum((1.3 + 2.3 * np.abs(P[..., 0]) - P[..., 2]) / math.sqrt(1 + 2.3 ** 2), 0.02 - P[..., 1])  # noqa: E731
    neck_w = by_z([(1.42, "chest"), (1.49, "neck")])
    # Jumper: a ribbed panel filling the V, plus a thick roll around the neck.
    fill = S.inter(S.offset(base, -0.002), S.offset(wedge, 0.004))
    rib = lambda P: 0.0005 * np.sin(P[..., 0] * 260.0)  # noqa: E731
    roll = S.union(S.torus((0, -0.006, 1.476), 0.066, 0.021, deg=(-10, 0, 0), sy=0.95),
                   S.torus((0, -0.008, 1.506), 0.06, 0.017, deg=(-10, 0, 0), sy=0.95), k=0.01)

    def jumper(P):
        d = S.smin(S.displace(fill, rib)(P), roll(P), 0.012)
        return d + 0.0008 * np.sin(angle(P, -0.008) * 46) * S.smoothstep(1.45, 1.47, P[..., 2])
    part("jumper", p["accent"], jumper, (-0.12, -0.1, 1.27), (0.12, 0.16, 1.53), h=0.0022, tris=2200,
         weights=neck_w, group="Jumper", paint=_fabric_paint(0.04))
    # Kerchief: a band round the neck, a knot at the throat, two points below it.
    shirt_y = lambda z: _surface_y(base, 0.0, z) - 0.008  # noqa: E731
    band = S.torus((0, -0.004, 1.468), 0.064, 0.011, deg=(-14, 0, 0), sy=0.95)
    knot = S.ellip((0.0, shirt_y(1.43) + 0.017, 1.434), (0.018, 0.012, 0.015))
    pts = [S.rbox((sx * 0.016, shirt_y(1.39) + 0.013, 1.39), (0.018, 0.0055, 0.04), 0.0035, deg=(-14, 0, sx * 22))
           for sx in (-1, 1)]

    def kerchief(P):
        d = S.smin(band(P), knot(P), 0.008)
        for q in pts:
            d = S.smin(d, q(P), 0.006)
        tip = P[..., 2] - (1.35 + 0.5 * np.abs(P[..., 0]))  # cut the points into triangles
        d = S.smax(d, np.where(P[..., 2] < 1.41, -tip, -1.0), 0.002)
        return d + 0.0006 * np.sin(angle(P, 0.0) * 30)
    part("kerchief", p["accent"], kerchief, (-0.1, -0.09, 1.33), (0.1, 0.1, 1.49), h=0.0016, tris=1400,
         weights=neck_w, group="Kerchief")
    # Shawl: a knitted capelet over the shoulders, pointed at the front.
    def edge(P):
        # Lower edge: 1.34 at the sides and back, a point down to 1.24 at the front.
        front = S.smoothstep(-0.02, 0.06, P[..., 1])
        return 1.34 - 0.1 * front * np.maximum(0.0, 1.0 - np.abs(P[..., 0]) / 0.1)
    sh = S.inter(S.shell(S.offset(base, 0.0075), 0.0056), lambda P: np.maximum(edge(P) - P[..., 2], P[..., 2] - 1.49))

    def shawl(P):
        # Soft vertical folds where it hangs, a knit ridge along the edge.
        k = S.smoothstep(1.43, 1.33, P[..., 2])
        return sh(P) + 0.0012 * k * np.sin(angle(P, -0.01) * 16) + 0.0008 * np.exp(-((P[..., 2] - edge(P) - 0.004) / 0.004) ** 2)
    def shw(co):
        # Over the shoulder points it follows the upper arm a little (arms poke through otherwise).
        k = 0.45 * smooth(0.12, 0.2, abs(co.x))
        out = {kk: v * (1 - k) for kk, v in TORSO_W(co).items()}
        out["upper_arm_" + ("L" if co.x < 0 else "R")] = k
        return out
    part("shawl", p["scarf"], shawl, (-0.27, -0.17, 1.2), (0.27, 0.16, 1.52), h=0.0018, tris=5000,
         weights=shw, group="Shawl", paint=_fabric_paint(0.04))


def build(p):
    npc_palette(p)
    body(p)
    heads(p)
    hairs(p)
    hats(p)
    face_extras(p)
    body_extras(p)


def preview(p, what):
    """preview.py hook: npc_heads / npc_hair / npc_hats / npc_body."""
    import rig
    npc_palette(p)
    if what == "npc_heads":
        heads(p)
        groups = list(HEADS)
    elif what == "npc_hair":
        hairs(p)
        groups = ["Hair_Short", "Hair_Bun", "Hair_Braid", "Hair_Bald", "Hair_Curly", "Hair_Pony", "Hair_Long", "Hair_Bob"]
    elif what == "npc_hats":
        hats(p)
        groups = ["Hat_Brim", "Hat_Cap", "Hat_Top", "Hat_Beanie", "Hat_Bandana", "Hat_Souwester"]
    elif what == "npc_extras":
        face_extras(p)
        groups = ["Beard", "Moustache", "Glasses", "Pipe"]
    elif what.startswith("npc_wear:"):
        # npc_wear:Jumper,Bag  -> body + Head_A + only those extras (close up on the chest).
        import bpy
        keep = set(what.split(":", 1)[1].split(",")) | {"Body", "Head_A"}
        body(p)
        face(p, name="Head_A", group="Head_A", tris=2500, small=True, **HEADS["Head_A"])
        body_extras(p)
        for obj, g, _w in list(rig._parts):
            if g not in keep:
                obj.hide_render = True
        del bpy
        return (0, 0, 1.36), 1.5, 60
    else:
        body(p)
        body_extras(p)
        return (0, 0, 0.95), 4.2, 50
    # Spread the groups out along x.
    for obj, g, _w in rig._parts:
        if g in groups:
            obj.location.x += 0.24 * (groups.index(g) - (len(groups) - 1) / 2)
    return (0, 0, 1.62), 1.1 + 0.18 * len(groups), 85
