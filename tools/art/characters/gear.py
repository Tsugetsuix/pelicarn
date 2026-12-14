"""Headgear, hair, scarf, satchel (player looks) and Old Maren's outfit."""
import math

import numpy as np

import head as H
import sdf as S
from grounded import (COAT_RINGS, LEG_X, SH_X, SIDES, TORSO_W, _fabric_paint, _leather_paint, _rb, _surface_y,
                      angle, boots, face, hand, part, prim, slab, sleeves, tilted_slab, torso_base, trousers)
from kit import blob, hexc, mat
from rig import along, by_z, smooth

CRAN = S.ellip((0, -0.014, 1.662), (0.079, 0.097, 0.086))
CRAN_C = np.array((0, -0.014, 1.662), np.float32)


def deg_for_normal(n):
    n = np.asarray(n, np.float64)
    n = n / np.linalg.norm(n)
    a = -math.degrees(math.atan2(math.hypot(n[0], n[1]), n[2]))
    c = -math.degrees(math.atan2(n[0], n[1]))
    return (a, 0.0, c)


def on_cran(d, out):
    """Point on the cranium ellipsoid in direction d, pushed out; and its normal."""
    d = np.asarray(d, np.float64)
    d = d / np.linalg.norm(d)
    r = np.array((0.079, 0.097, 0.086))
    q = CRAN_C + d * r
    n = (d / r)
    n = n / np.linalg.norm(n)
    return q + n * out, n


def hairline(front=1.68, side=1.6, back=1.56, ear_gap=True):
    def hl(P):
        az = np.arctan2(P[..., 0], P[..., 1] + 0.014)  # 0 = front
        c = np.cos(az)
        z = np.where(c > 0, side + (front - side) * c ** 1.4, side + (back - side) * (-c) ** 1.2)
        return z - P[..., 2]  # inside (negative) above the line
    return hl


def hair_mass(name, m, G, puff=0.0095, front=1.68, side=1.6, back=1.56, clumps=30, tris=2400, extra=None, part_x=0.025):
    shell = S.offset(CRAN, puff)
    hl = hairline(front, side, back)

    def f(P):
        d = shell(P)
        if extra is not None:
            d = S.smin(d, extra(P), 0.012)
        # Combed clumps radiating from a side parting.
        az = np.arctan2(P[..., 0] - part_x, P[..., 1] + 0.01)
        d = d + 0.0011 * np.sin(az * clumps + 2.5 * S.vnoise(P, 40.0, 21)) * S.smoothstep(1.76, 1.66, P[..., 2])
        d = d + 0.0004 * S.vnoise(P, 60.0, 22)
        return S.smax(d, hl(P), 0.008)
    part(name, m, f, (-0.115, -0.135, back - 0.03), (0.115, 0.12, 1.79), h=0.0022, tris=tris, weights="head", group=G,
         paint=_hair_paint)


def _hair_paint(co, n):
    # Darker roots low down / underneath, sunlit tips on top.
    k = 0.82 + 0.18 * smooth(1.6, 1.75, co.z)
    return (k, k * 0.98, k * 0.96)


def locks(name, m, G, pts_list, tris=600):
    """Strand locks: tapered capsule chains (x, y, z, r) with a groove texture."""
    fs = [S.chain(pts, k=0.004) for pts in pts_list]

    def f(P):
        d = fs[0](P)
        for g in fs[1:]:
            d = S.smin(d, g(P), 0.004)
        return d + 0.0006 * np.sin(P[..., 0] * 700 + 3 * S.vnoise(P, 60.0, 23))
    allp = np.array([p[:3] for pts in pts_list for p in pts])
    lo = allp.min(0) - 0.02
    hi = allp.max(0) + 0.02
    part(name, m, f, tuple(lo), tuple(hi), h=0.0016, tris=tris, weights="head", group=G, paint=_hair_paint)


# ---------------------------------------------------------------------------
# Player
# ---------------------------------------------------------------------------

# The player's face: adult, soft and a little androgynous (all four crew looks share it).
PLAYER_FACE = dict(fem=0.35, smile=1.5, jaw=0.96, cheek=1.06)


def player_body(p):
    face(p, **PLAYER_FACE)
    import grounded as G
    G.coat(p)
    sleeves(p)
    for s, sx in SIDES:
        hand(p, s, sx, p["glove"], cuff_m=p["leather"])
    trousers(p, bottom=0.3, under=0.88, top=0.94)
    boots(p)
    scarf(p)
    satchel(p)


def scarf(p):
    wrap1 = S.torus((0, -0.01, 1.468), 0.063, 0.024, deg=(-10, 0, 0), sy=0.95)
    wrap2 = S.torus((0, -0.004, 1.438), 0.072, 0.023, deg=(6, 0, 0), sy=0.92)
    knot = S.ellip((0.04, 0.072, 1.415), (0.03, 0.022, 0.028), deg=(0, 20, 0))
    end = S.rbox((0.05, 0.088, 1.35), (0.028, 0.008, 0.055), 0.007, deg=(-12, 8, -4))

    def knit(P):
        az = angle(P, -0.01)
        return 0.0005 * np.sin(az * 46) + 0.0003 * S.vnoise(P, 70.0, 31)

    def f(P):
        d = S.smin(wrap1(P), wrap2(P), 0.012)
        d = S.smin(d, knot(P), 0.01)
        d = S.smin(d, end(P), 0.008)
        return d + knit(P)
    scw = by_z([(1.4, "chest"), (1.47, "neck")])
    part("scarf", p["scarf"], f, (-0.12, -0.11, 1.28), (0.12, 0.13, 1.51), h=0.0025, tris=2000, weights=scw)
    st = S.inter(S.offset(end, 0.0016), slab(1.33, 1.345))
    part("scarf_stripe_front", p["scarf2"], st, (0.0, 0.05, 1.32), (0.1, 0.12, 1.36), h=0.0015, tris=200, weights="chest")
    # Tail down the back on the scarf bones.
    tail = S.union(S.rbox((0.055, -0.108, 1.385), (0.03, 0.008, 0.07), 0.007, deg=(-14, 0, 4)),
                   S.rbox((0.066, -0.131, 1.24), (0.029, 0.008, 0.08), 0.007, deg=(-4, 0, 4)), k=0.012)
    tail = S.displace(tail, lambda P: 0.0009 * np.sin(P[..., 0] * 300) + 0.0006 * S.vnoise(P, 70.0, 32))
    tw = along((0.05, -0.09, 1.45), (0.07, -0.135, 1.16), ["scarf_1", "scarf_2"], [0.48])
    part("scarf_tail", p["scarf"], tail, (-0.01, -0.17, 1.14), (0.12, -0.07, 1.47), h=0.0022, tris=900, weights=tw)
    for i, z0 in enumerate((1.23,)):
        st = S.inter(S.offset(tail, 0.0016), slab(z0, z0 + 0.016))
        part("scarf_tail_stripe_%d" % i, p["scarf2"], st, (-0.01, -0.17, z0 - 0.01), (0.12, -0.08, z0 + 0.03), h=0.0016,
             tris=200, weights="scarf_2")


def satchel(p):
    base = torso_base()
    c = np.array((0.0, 0.0, 1.21))
    dirv = np.array((-0.3, 0.0, -0.44))
    n = np.cross(dirv, (0, 1, 0))
    strap = S.inter(S.shell(S.offset(base, 0.005), 0.0075), tilted_slab(c, n, 0.0135))
    strap = S.inter(strap, lambda P: 0.985 - P[..., 2])  # keep above... (inside when z > 0.985)
    strap = S.inter(strap, lambda P: P[..., 2] - 1.52)
    part("strap", p["leather_dk"], strap, (-0.23, -0.17, 0.97), (0.23, 0.17, 1.53), h=0.0025, tris=1200, weights=TORSO_W,
         paint=_leather_paint)
    bag = S.rbox((-0.2, 0.0, 0.95), (0.026, 0.1, 0.072), 0.016, deg=(0, -6, 0))
    bag = S.displace(bag, lambda P: 0.0012 * S.vnoise(P, 30.0, 41))
    part("satchel", p["leather"], bag, (-0.26, -0.13, 0.86), (-0.15, 0.13, 1.04), h=0.0025, tris=900, weights="satchel",
         paint=_leather_paint)
    flap = S.inter(S.offset(bag, 0.0035), lambda P: np.maximum(0.975 - P[..., 2] - 0.4 * (P[..., 0] + 0.2), -0.0 - (-P[..., 0] - 0.21)))
    part("satchel_flap", p["leather_dk"], flap, (-0.27, -0.13, 0.9), (-0.15, 0.13, 1.04), h=0.0022, tris=600, weights="satchel")
    prim(blob("satchel_clasp", p["brass"], loc=(-0.232, 0.0, 0.952), size=(0.006, 0.013, 0.011), segs=10), "satchel")
    # A brass watch chain on the belt, front right.
    prim(blob("watch", p["brass"], loc=(0.11, 0.11, 0.975), size=(0.014, 0.006, 0.014), segs=12), "hips")


# ---------------------------------------------------------------------------
# Player headgear: Look0_Hat .. Look3_Hat (each brings its own hair)
# ---------------------------------------------------------------------------

def look0_hat(p, G="Look0_Hat"):
    """Aviator: leather helmet with seams, fleece trim, ear flaps, brass goggles."""
    cut_c = np.array((0, 0.095, 1.676))
    cut_n = np.array((0, -0.406, 0.914))
    above = lambda P: -S.plane(cut_c, cut_n)(P)  # noqa: E731
    shell = S.offset(CRAN, 0.0095)

    # The helmet comes down over the nape at the back.
    shell = S.offset(S.union(CRAN, S.ellip((0, -0.03, 1.588), (0.071, 0.074, 0.056)), k=0.03), 0.0095)
    back = lambda P: np.maximum(P[..., 1] + 0.035, 1.548 - P[..., 2])  # noqa: E731

    def cap(P):
        d = S.smax(shell(P), np.minimum(above(P), back(P)), 0.002)
        d = S.smax(d, 1.548 - P[..., 2], 0.006)
        # Panel seams: centre line + two side seams, plus stitch dots.
        az = np.arctan2(P[..., 0], P[..., 1] + 0.014)
        for a0 in (0.0, 1.15, -1.15):
            d = d + 0.0013 * np.exp(-((az - a0) * 0.085 / 0.0035) ** 2)
        return d + 0.0008 * S.vnoise(P, 50.0, 51)
    part("cap", p["cap"], cap, (-0.11, -0.13, 1.53), (0.11, 0.12, 1.775), h=0.0022, tris=2400, weights="head", group=G,
         paint=_leather_paint)
    trim = S.inter(S.offset(CRAN, 0.0165), tilted_slab(cut_c + cut_n * 0.004, cut_n, 0.0068), 0.004)
    trim = S.displace(trim, lambda P: 0.0008 * S.vnoise(P, 70.0, 52))
    part("cap_trim", p["fur"], trim, (-0.11, -0.13, 1.56), (0.11, 0.12, 1.72), h=0.002, tris=1000, weights="head", group=G)
    for s, sx in SIDES:
        fl = S.ellip((0.083 * sx, -0.013, 1.608), (0.016, 0.04, 0.058))
        fl = S.inter(fl, lambda P, sx=sx: 0.066 - P[..., 0] * sx)
        fl = S.union(fl, S.inter(S.offset(CRAN, 0.0095), lambda P, sx=sx: np.maximum(0.05 - P[..., 0] * sx, np.abs(P[..., 1] + 0.013) - 0.035)))
        fl = S.inter(fl, lambda P: np.maximum(1.555 - P[..., 2], P[..., 2] - 1.67))
        fl = S.displace(fl, lambda P: 0.0008 * S.vnoise(P, 50.0, 53))
        part("flap_" + s, p["cap"], fl, (min(0, sx * 0.11) - 0.01, -0.07, 1.54), (max(0, sx * 0.11) + 0.01, 0.05, 1.68),
             h=0.002, tris=700, weights="flap_" + s, group=G, paint=_leather_paint)
        fur = S.inter(S.offset(fl, 0.003), slab(1.55, 1.566))
        part("flap_fur_" + s, p["fur"], S.displace(fur, lambda P: 0.0007 * S.vnoise(P, 70.0, 54)),
             (min(0, sx * 0.11) - 0.01, -0.07, 1.54), (max(0, sx * 0.11) + 0.01, 0.05, 1.58), h=0.0016, tris=300,
             weights="flap_" + s, group=G)
    # Goggles resting on the helmet above the brow.
    gs = []
    for s, sx in SIDES:
        q, n = on_cran((0.36 * sx, 0.85, 0.5), 0.022)
        gs.append((s, sx, q, n))
        dg = deg_for_normal(n)
        rim = S.torus(tuple(q), 0.0205, 0.0058, deg=dg)
        cup = S.cyl(tuple(q - n * 0.008), 0.022, 0.01, deg=dg, round_=0.004)
        part("goggle_rim_" + s, p["brass"], S.union(rim, cup, k=0.003), tuple(q - 0.04), tuple(q + 0.04), h=0.0011, tris=900,
             weights="head", group=G)
        lens = S.inter(S.sphere(tuple(q - n * 0.03), 0.034), S.cyl(tuple(q), 0.017, 0.02, deg=dg))
        part("goggle_lens_" + s, p["glass"], lens, tuple(q - 0.04), tuple(q + 0.04), h=0.0014, tris=90, weights="head", group=G)
    mid = (gs[0][2] + gs[1][2]) * 0.5
    prim(blob("goggle_bridge", p["brass"], loc=tuple(mid + np.array((0, -0.004, 0.0))), size=(0.012, 0.006, 0.005), segs=8),
         "head", group=G)
    sc = np.array((0, -0.014, 1.705))
    strap = S.inter(S.shell(S.offset(CRAN, 0.0105), 0.0035), tilted_slab(sc, (0, -0.35, 1), 0.0075))
    strap = S.inter(strap, lambda P: P[..., 1] - 0.05)
    part("goggle_strap", p["leather_dk"], strap, (-0.11, -0.13, 1.6), (0.11, 0.08, 1.8), h=0.0018, tris=700, weights="head",
         group=G)
    # Hair: a soft fringe swept to one side under the helmet, and the nape.
    fringe_shell = S.offset(CRAN, 0.0072)

    def fringe(P):
        x, y, z = P[..., 0], P[..., 1], P[..., 2]
        zl = 1.657 + 0.16 * np.clip(x + 0.045, 0, 0.1) + 0.0045 * np.abs(np.sin(x * 105 + 0.6))
        d = S.smax(fringe_shell(P), zl - z, 0.003)
        d = S.smax(d, z - 1.7, 0.003)
        d = S.smax(d, np.maximum(np.abs(x) - 0.058, 0.025 - y), 0.006)
        return d + 0.0007 * np.sin((x - 0.35 * z) * 520) + 0.0004 * S.vnoise(P, 80.0, 56)
    part("look0_fringe", p["hair"], fringe, (-0.075, 0.0, 1.64), (0.075, 0.12, 1.71), h=0.0016, tris=900, weights="head",
         group=G, paint=_hair_paint)
    nape = S.inter(S.offset(CRAN, 0.007), lambda P: np.maximum(np.maximum(P[..., 2] - 1.61, 1.545 - P[..., 2]), P[..., 1] + 0.05))
    nape = S.displace(nape, lambda P: 0.0016 * np.sin(np.arctan2(P[..., 0], -P[..., 1]) * 34 + 2 * S.vnoise(P, 50.0, 55)))
    part("look0_nape", p["hair"], nape, (-0.1, -0.13, 1.53), (0.1, -0.02, 1.63), h=0.002, tris=600, weights="head", group=G,
         paint=_hair_paint)


def _front_y(x, z):
    return _surface_y(CRAN, x, z, -0.02, 0.15)


def look1_hat(p, G="Look1_Hat"):
    """Slouchy knit beanie with a bobble."""
    knit = mat("look1_knit", hexc("#2f5a9e"), rough=0.95)
    rib = mat("look1_knit_stripe", hexc("#efe8d8"), rough=0.95)
    hair_mass("look1_hair", p["hair"], G, front=1.66, side=1.595, back=1.55, tris=2200)
    dome = S.ellip((0, -0.03, 1.69), (0.089, 0.106, 0.098), deg=(-10, 0, 0))
    cut_c = np.array((0, 0.1, 1.668))
    cut_n = np.array((0, -0.3, 0.95))
    above = lambda P: -S.plane(cut_c, cut_n)(P)  # noqa: E731

    def f(P):
        d = S.smax(dome(P), above(P), 0.003)
        return d + 0.0006 * np.sin(P[..., 2] * 420) + 0.0003 * S.vnoise(P, 60.0, 61)
    part("look1_dome", knit, f, (-0.12, -0.15, 1.62), (0.12, 0.12, 1.8), h=0.0024, tris=1800, weights="head", group=G)
    cuff = S.inter(S.offset(dome, 0.006), tilted_slab(cut_c + cut_n * 0.016, cut_n, 0.016))
    cuff = S.displace(cuff, lambda P: 0.0016 * np.sin(np.arctan2(P[..., 0], P[..., 1] + 0.03) * 64))
    part("look1_cuff", knit, cuff, (-0.12, -0.15, 1.6), (0.12, 0.13, 1.74), h=0.0042, tris=1400, weights="head", group=G)
    stripe = S.inter(S.offset(dome, 0.0085), tilted_slab(cut_c + cut_n * 0.016, cut_n, 0.004))
    part("look1_stripe", rib, stripe, (-0.12, -0.15, 1.6), (0.12, 0.13, 1.74), h=0.0018, tris=800, weights="head", group=G)
    bob = S.displace(S.sphere((0, -0.06, 1.792), 0.028), lambda P: 0.003 * S.vnoise(P, 160.0, 62))
    part("look1_bobble", rib, bob, (-0.04, -0.1, 1.75), (0.04, -0.02, 1.83), h=0.0015, tris=600, weights="head", group=G)


def look2_hat(p, G="Look2_Hat"):
    """Wide-brim explorer hat with a pinched crown and a feather."""
    felt = mat("look2_felt", hexc("#c9a771"), rough=0.88)
    band = mat("look2_band", hexc("#553420"), rough=0.7)
    feather = mat("look2_feather", hexc("#d9553f"), rough=0.8)
    hair_mass("look2_hair", p["hair"], G, front=1.668, side=1.58, back=1.53, puff=0.011, tris=2200)
    cy = -0.012

    def brim(P):
        x, y, z = P[..., 0], P[..., 1] - cy, P[..., 2]
        r = np.sqrt(x * x + (y / 1.06) ** 2)
        zb = 1.715 - 0.18 * np.maximum(0.0, r - 0.1) ** 1.3 + 0.012 * (x / 0.15) ** 2
        return S.smax(np.abs(z - zb) - 0.0035, r - 0.155, 0.004)
    crown = S.lathe([(1.7, 0.088, 0.103), (1.76, 0.084, 0.098), (1.8, 0.077, 0.089), (1.818, 0.06, 0.072)], center=(0, cy))
    pinch = S.ellip((0, cy + 0.03, 1.835), (0.022, 0.06, 0.03))

    def f(P):
        d = S.smin(brim(P), S.smax(crown(P), -pinch(P), 0.01), 0.008)
        return d + 0.0006 * S.vnoise(P, 50.0, 71)
    part("look2_hat", felt, f, (-0.18, -0.19, 1.64), (0.18, 0.18, 1.84), h=0.0025, tris=2600, weights="head", group=G)
    b = S.inter(S.offset(crown, 0.003), slab(1.716, 1.738))
    part("look2_band", band, b, (-0.11, -0.13, 1.7), (0.11, 0.11, 1.75), h=0.0018, tris=700, weights="head", group=G)
    prim(_rb("look2_badge", p["brass"], (0.05, 0.075, 1.727), (0.008, 0.003, 0.008)), "head", group=G)
    fp = [(-0.085, -0.02, 1.73, 0.004), (-0.1, -0.06, 1.76, 0.009), (-0.11, -0.11, 1.8, 0.008), (-0.115, -0.15, 1.83, 0.002)]
    fe = S.displace(S.chain(fp, k=0.004), lambda P: 0.0008 * np.sin((P[..., 1] + P[..., 2]) * 600))
    fe = S.inter(fe, lambda P: np.abs(P[..., 0] + 0.1 + 0.15 * (P[..., 1] + 0.06)) - 0.003)
    part("look2_feather", feather, fe, (-0.14, -0.18, 1.71), (-0.06, 0.0, 1.85), h=0.0012, tris=500, weights="head", group=G)


def look3_hat(p, G="Look3_Hat"):
    """Knotted headscarf with a bun and brass hoop earrings."""
    cloth = mat("look3_scarf", hexc("#e8bf45"), rough=0.9)
    dots = mat("look3_dots", hexc("#fbf1d6"), rough=0.9)
    hair_mass("look3_hair", p["hair"], G, front=1.672, side=1.595, back=1.55, tris=2200)
    cut_c = np.array((0, 0.1, 1.675))
    cut_n = np.array((0, -0.2, 0.98))
    above = lambda P: -S.plane(cut_c, cut_n)(P)  # noqa: E731
    shell = S.offset(CRAN, 0.012)

    def f(P):
        d = S.smax(shell(P), above(P), 0.003)
        d = S.smax(d, P[..., 2] - 1.735 - 0.15 * np.maximum(0, -P[..., 1]), 0.01)
        az = np.arctan2(P[..., 0], P[..., 1])
        return d + 0.0018 * np.sin(az * 9 + 4 * S.vnoise(P, 20.0, 81)) * S.smoothstep(1.7, 1.66, P[..., 2])
    part("look3_band", cloth, f, (-0.12, -0.13, 1.58), (0.12, 0.12, 1.76), h=0.0022, tris=1800, weights="head", group=G)
    knot = S.union(S.ellip((0, -0.112, 1.665), (0.024, 0.018, 0.02)),
                   S.ellip((-0.028, -0.118, 1.68), (0.025, 0.01, 0.016), deg=(0, 30, 0)),
                   S.ellip((0.028, -0.118, 1.68), (0.025, 0.01, 0.016), deg=(0, -30, 0)),
                   S.ellip((-0.016, -0.118, 1.632), (0.011, 0.006, 0.026), deg=(0, -15, 0)),
                   S.ellip((0.018, -0.12, 1.628), (0.011, 0.006, 0.03), deg=(0, 18, 0)), k=0.008)
    part("look3_knot", cloth, knot, (-0.07, -0.15, 1.56), (0.07, -0.08, 1.71), h=0.0016, tris=900, weights="head", group=G)
    bun = S.displace(S.ellip((0, -0.06, 1.762), (0.04, 0.036, 0.034)),
                     lambda P: 0.0008 * np.sin(np.arctan2(P[..., 0], P[..., 1] + 0.06) * 10 + P[..., 2] * 90))
    part("look3_bun", p["hair"], bun, (-0.06, -0.11, 1.71), (0.06, -0.01, 1.81), h=0.0016, tris=900, weights="head", group=G)
    for i in range(12):
        a = 2 * math.pi * (i + 0.5) / 12
        el = 0.35 + 0.25 * (i % 2)
        d = (math.cos(a) * math.cos(el), math.sin(a) * math.cos(el), math.sin(el))
        q, n = on_cran(d, 0.0135)
        if q[2] < 1.69 - 0.1 * max(0, -q[1]) or q[2] > 1.73:
            continue
        prim(blob("look3_dot_%d" % i, dots, loc=tuple(q), size=(0.007, 0.007, 0.0045), rot=_rot_to(n), segs=6), "head", group=G)
    for s, sx in SIDES:
        hp = S.torus((0.08 * sx, -0.012, 1.566), 0.011, 0.0019, deg=(0, 90, 0))
        part("look3_hoop_" + s, p["brass"], hp, (0.08 * sx - 0.01, -0.03, 1.55), (0.08 * sx + 0.01, 0.006, 1.583), h=0.0009,
             tris=120, weights="head", group=G)


def _rot_to(n):
    """Euler degrees turning local +z onto normal n (for flat dots)."""
    import mathutils
    q = mathutils.Vector((0, 0, 1)).rotation_difference(mathutils.Vector(tuple(float(v) for v in n)))
    return tuple(math.degrees(a) for a in q.to_euler())


def torus(name, m, loc, major, minor, rot):
    from kit import torus as kt
    return kt(name, m, loc=loc, major=major, minor=minor, rot=rot)


# ---------------------------------------------------------------------------
# Old Maren, fisher
# ---------------------------------------------------------------------------

SWEATER_RINGS = [(0.86, 0.172, 0.132, 0.0), (0.93, 0.168, 0.126, 0.0), (1.0, 0.16, 0.118, 0.0), (1.07, 0.154, 0.113, 0.0),
                 (1.15, 0.156, 0.119, 0.004), (1.22, 0.158, 0.124, 0.01), (1.3, 0.157, 0.121, 0.008),
                 (1.37, 0.148, 0.108, 0.0), (1.42, 0.122, 0.09, -0.008), (1.455, 0.072, 0.066, -0.012),
                 (1.49, 0.058, 0.056, -0.012)]


def maren(p):
    face(p, fem=True, age=1.0, lid=-0.0018)
    m_apron = mat("apron", hexc("#6f6a38"), rough=0.6)
    m_rubber = mat("rubber_boot", hexc("#3b4a3a"), rough=0.4)
    base = torso_base(SWEATER_RINGS, SH_X * 0.96)

    def cables(P):
        az = angle(P)
        d = 0.0012 * np.sin(az * 40)  # rib
        for a0 in (0.62, 1.2, 1.94, 2.52, -0.62, -1.2, -1.94, -2.52):
            w = np.exp(-((az - a0) / 0.09) ** 2)
            tw = np.sin(P[..., 2] * 95 + np.sign(a0) * (az - a0) * 25)
            d = d - 0.0035 * w * (0.55 + 0.45 * tw)
        return d

    def sweater(P):
        d = base(P) + cables(P) + 0.0008 * S.vnoise(P, 60.0, 91)
        return d + 0.0025 * np.exp(-((P[..., 2] - 1.0) / 0.03) ** 2) * 0
    part("sweater", p["coat"], S.inter(sweater, lambda P: 0.86 - P[..., 2]), (-0.24, -0.17, 0.85), (0.24, 0.17, 1.5),
         h=0.0033, tris=4400, weights=TORSO_W, paint=_fabric_paint(0.05))
    hem = S.inter(S.offset(base, 0.004), slab(0.85, 0.9))
    hem = S.displace(hem, lambda P: 0.0008 * S.vnoise(P, 60.0, 94))
    part("sweater_hem", p["coat_dark"], hem, (-0.22, -0.16, 0.84), (0.22, 0.16, 0.91), h=0.0028, tris=1000, weights="hips")
    roll = S.torus((0, -0.012, 1.47), 0.064, 0.022, deg=(-6, 0, 0), sy=0.95)
    roll2 = S.torus((0, -0.012, 1.505), 0.058, 0.018, deg=(-6, 0, 0), sy=0.95)
    neck = S.displace(S.union(roll, roll2, k=0.01), lambda P: 0.0014 * np.sin(angle(P, -0.012) * 50))
    part("turtleneck", p["coat"], neck, (-0.1, -0.1, 1.43), (0.1, 0.08, 1.53), h=0.002, tris=1400,
         weights=by_z([(1.44, "chest"), (1.5, "neck")]))
    sleeves(p, cuff=True, m=p["coat"])
    for s, sx in SIDES:
        hand(p, s, sx, p["skin"])
    trousers(p, bottom=0.36, under=0.8)
    boots(p, shaft_top=0.43, m=m_rubber, rubber=True)
    # Oilskin bib apron: a bib over the chest + a skirt over the legs, as one shell.
    bib = S.inter(S.shell(S.offset(base, 0.006), 0.008),
                  lambda P: np.maximum(np.maximum(np.abs(P[..., 0]) - 0.088, 0.03 - P[..., 1]),
                                       np.maximum(0.98 - P[..., 2], P[..., 2] - 1.33)))
    skirt_rings = [(0.6, 0.205, 0.17), (0.75, 0.195, 0.158), (0.86, 0.186, 0.148), (0.95, 0.182, 0.143), (1.06, 0.174, 0.137)]
    skirt = S.inter(S.shell(S.lathe(skirt_rings), 0.008),
                    lambda P: np.maximum(np.maximum(np.abs(P[..., 0]) - (0.12 + 0.06 * S.smoothstep(1.0, 0.7, P[..., 2])),
                                                    0.0 - P[..., 1]),
                                         np.maximum(0.615 - P[..., 2], P[..., 2] - 1.03)))

    def apron(P):
        d = S.smin(bib(P), skirt(P), 0.02)
        fold = 0.0018 * np.sin(np.arctan2(P[..., 0], P[..., 1]) * 9 + 2 * S.vnoise(P, 10.0, 92)) * S.smoothstep(0.95, 0.7, P[..., 2])
        return d + fold + 0.0004 * S.vnoise(P, 50.0, 95)

    def aw(co):
        s = "L" if co.x < 0 else "R"
        k = smooth(0.88, 0.62, co.z) * 0.55 * smooth(0.0, 0.08, abs(co.x))
        b = TORSO_W(co)
        out = {kk: v * (1 - k) for kk, v in b.items()}
        out["thigh_" + s] = k
        return out
    part("apron", m_apron, apron, (-0.23, -0.01, 0.6), (0.23, 0.22, 1.35), h=0.0024, tris=3600, weights=aw,
         paint=lambda co, n: (0.92 + 0.08 * max(0.0, n.z), 0.92 + 0.08 * max(0.0, n.z), 0.9))
    c = np.array((0.0, 0.0, 1.3))
    nstrap = S.inter(S.shell(S.offset(base, 0.005), 0.0075),
                     lambda P: np.abs(np.abs(P[..., 0]) - 0.075 + 0.25 * (P[..., 2] - 1.34)) - 0.009)
    nstrap = S.inter(nstrap, lambda P: np.maximum(1.33 - P[..., 2], P[..., 2] - 1.5))
    part("apron_strap", m_apron, nstrap, (-0.14, -0.14, 1.32), (0.14, 0.16, 1.51), h=0.0022, tris=800, weights=TORSO_W)
    del c
    # Grey hair: temples + a low bun at the nape.
    hair_mass("maren_hair", p["hair"], "Body", front=1.69, side=1.6, back=1.55, puff=0.008, clumps=36, tris=1500, part_x=0.0)
    bun = S.displace(S.ellip((0, -0.105, 1.565), (0.04, 0.03, 0.03)),
                     lambda P: 0.0018 * np.sin(np.arctan2(P[..., 0], P[..., 2] - 1.565) * 12 + P[..., 1] * 200))
    part("maren_bun", p["hair"], bun, (-0.06, -0.15, 1.52), (0.06, -0.06, 1.61), h=0.0016, tris=700, weights="head",
         paint=_hair_paint)
    # Sou'wester: dome + long back brim, stitched rings.
    hat = p["hat"]
    dome = S.ellip((0, -0.016, 1.685), (0.092, 0.108, 0.088))
    domecut = lambda P: 1.665 - P[..., 2]  # noqa: E731

    def brim(P):
        x, y, z = P[..., 0], P[..., 1] + 0.016, P[..., 2]
        r = np.sqrt(x * x + y * y)
        az = np.arctan2(x, y)
        R = 0.15 + 0.045 * np.maximum(0, -np.cos(az)) - 0.025 * np.maximum(0, np.cos(az))
        zb = 1.672 - 0.32 * np.maximum(0, r - 0.09) - 0.004 * np.sin(r * 200)
        return S.smax(np.abs(z - zb) - 0.0035, r - R, 0.004)

    def f(P):
        d = S.smax(dome(P), -domecut(P) * -1 if False else domecut(P), 0.003)
        d = S.smin(d, brim(P), 0.01)
        az = np.arctan2(P[..., 0], P[..., 1] + 0.016)
        d = d + 0.0012 * np.exp(-((np.abs(az) - 0.0) * 0.09 / 0.003) ** 2) * (P[..., 2] > 1.69)
        return d + 0.0007 * S.vnoise(P, 40.0, 93)
    part("souwester", hat, f, (-0.2, -0.24, 1.58), (0.2, 0.18, 1.79), h=0.0025, tris=2600, weights="head",
         paint=lambda co, n: (0.95 + 0.05 * max(0.0, n.z),) * 3)
