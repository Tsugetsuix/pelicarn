"""Grounded-but-friendly head (round 5): skull, face, ears, lids, nose region.

Adult proportions (about 6.8 heads tall): chin z 1.50, crown z 1.745, eyes z 1.613.
Face looks along +Y. All SDF shapes come from sdf.py.

Round 5 direction: soft rounded forms (big smooth blends, no hard jaw planes),
slightly larger warm eyes with real lids (the upper lid rests over the top of
the iris, the lower lid touches its bottom: calm, not startled), a gentle smile
at rest (mouth corners lifted, cheek apples), and an `age` that adds wrinkles,
jowls, heavier lids and thinner lips for elders.
"""
import numpy as np

import sdf as S

EYE_Z = 1.613
EYE_X = 0.0328
EYE_Y = 0.0688
EYE_R = 0.0135
IRIS_R = 0.0074
BROW_Z = 1.639
MOUTH = (0.0, 0.094, 1.534)
HEAD_TOP = 1.745
CHIN_Z = 1.50
# Lid lines over each eye: height above the eye centre at u = outward offset.
LID_UP = 0.0044
LID_LOW = -0.0071


def lid_up(u, age=0.0):
    return LID_UP - 0.0012 * age - 20.0 * u * u - (0.05 + 0.05 * age) * u


def lid_low(u, age=0.0):
    return LID_LOW + 9.0 * u * u + 0.07 * u - 0.0004 * age


def bend(f, k):
    """Curve a shape upward at both ends (z += k x^2): a smile."""
    def g(P):
        Q = P.copy()
        Q[..., 2] = P[..., 2] - k * P[..., 0] ** 2
        return f(Q)
    return g


def nose_sdf(size=1.0, age=0.0, tip=1.0):
    s = size
    return S.union(
        S.capsule((0, 0.083, 1.628), (0, 0.0955 + 0.002 * s, 1.582), 0.0058 * s, 0.0085 * s),
        S.ellip((0, 0.0955 + 0.002 * s, 1.5745), (0.011 * s * tip, 0.0098 * s, 0.0098 * s * (1 + 0.08 * age))),
        S.ellip((-0.0118 * s, 0.0905, 1.5685), (0.0078 * s, 0.0074 * s, 0.0068 * s)),
        S.ellip((0.0118 * s, 0.0905, 1.5685), (0.0078 * s, 0.0074 * s, 0.0068 * s)),
        k=0.007)


def skull(fem=0.0, age=0.0, jaw=1.0, nose=1.0, cheek=1.0, smile=1.0, width=1.0):
    """The head + neck as one SDF.

    fem 0..1 softens the jaw and neck; age 0..1 adds wrinkles, jowls and hollows;
    jaw / nose / cheek / width scale those features (NPC variety); smile lifts the
    mouth corners and cheeks."""
    w = (1.0 - 0.03 * fem) * width
    jw = (1.0 - 0.13 * fem) * jaw
    cran = S.ellip((0, -0.014, 1.662), (0.079 * w, 0.097, 0.086))
    occ = S.ellip((0, -0.045, 1.655), (0.07 * w, 0.068, 0.08))
    face = S.ellip((0, 0.018, 1.594), (0.067 * w, 0.071, 0.079))
    muzzle = S.ellip((0, 0.05, 1.55), (0.037, 0.036, 0.031))
    fat = S.union(S.ellip((-0.037 * w, 0.034, 1.562), (0.034 * cheek, 0.034, 0.034)),
                  S.ellip((0.037 * w, 0.034, 1.562), (0.034 * cheek, 0.034, 0.034)))
    jl = S.capsule((-0.054 * w, -0.008, 1.585), (-0.027 * jw, 0.055, 1.52), 0.019, 0.016 * jw)
    jr = S.capsule((0.054 * w, -0.008, 1.585), (0.027 * jw, 0.055, 1.52), 0.019, 0.016 * jw)
    chin = S.ellip((0, 0.063, 1.516), (0.025 * jw, 0.021, 0.019))
    # Cheek apples: round, a little high and forward (they lift when smiling).
    ap = 0.0025 * smile
    cheeks = S.union(S.ellip((-0.038 * w, 0.062, 1.583 + ap), (0.024 * cheek, 0.019, 0.018)),
                     S.ellip((0.038 * w, 0.062, 1.583 + ap), (0.024 * cheek, 0.019, 0.018)))
    brow = S.union(S.capsule((-0.047, 0.069, BROW_Z), (-0.012, 0.074, BROW_Z + 0.002), 0.0088 - 0.0012 * fem),
                   S.capsule((0.047, 0.069, BROW_Z), (0.012, 0.074, BROW_Z + 0.002), 0.0088 - 0.0012 * fem), k=0.012)
    sockets = S.union(S.ellip((-EYE_X, 0.093, EYE_Z), (0.0205, 0.02, 0.0142)),
                      S.ellip((EYE_X, 0.093, EYE_Z), (0.0205, 0.02, 0.0142)))
    nose_f = nose_sdf(nose, age)
    lip_k = 1.0 - 0.25 * age + 0.1 * fem
    sm = 7.5 * smile
    upper_lip = bend(S.ellip((0, 0.0832, 1.5405), (0.0198, 0.0092, 0.0056 * lip_k)), sm)
    lower_lip = bend(S.ellip((0, 0.0808, 1.5278), (0.0172, 0.0094, 0.0066 * lip_k)), sm * 0.8)
    slit = bend(S.ellip((0, 0.092, 1.5345), (0.0192, 0.0085, 0.0008)), sm)
    corners = S.union(S.sphere((-0.0205, 0.0835, 1.5352 + 0.003 * smile), 0.0026),
                      S.sphere((0.0205, 0.0835, 1.5352 + 0.003 * smile), 0.0026))
    ears = []
    for sx in (-1, 1):
        e = S.ellip((0.077 * sx * w, -0.014, 1.607), (0.0095, 0.02, 0.03 * (1 + 0.12 * age)), deg=(0, 0, -12 * sx))
        bowl = S.ellip((0.083 * sx * w, -0.01, 1.609), (0.006, 0.014, 0.021), deg=(0, 0, -12 * sx))
        ears.append(S.sub(e, bowl, 0.003))
    neck = S.capsule((0, -0.016, 1.40), (0, -0.012, 1.56), 0.051 - 0.006 * fem, 0.046 - 0.004 * fem)

    def lids(P, d):
        for sx in (-1, 1):
            c = np.array((EYE_X * sx, EYE_Y, EYE_Z), np.float32)
            Q = P - c
            u = Q[..., 0] * sx
            v = Q[..., 2]
            r = np.linalg.norm(Q, axis=-1)
            front = Q[..., 1] > -0.004
            up = np.where(front, lid_up(u, age) - v, 1.0)  # < 0 above the lid line
            low = np.where(front, v - lid_low(u, age), 1.0)  # < 0 below the lower lid line
            ball_u = r - (EYE_R + 0.0019 + 0.0004 * age)
            ball_l = r - (EYE_R + 0.0013)
            d = S.smin(d, np.maximum(ball_u, up), 0.0022)
            d = S.smin(d, np.maximum(ball_l, low), 0.0018)
        return d

    def f(P):
        d = S.smin(cran(P), occ(P), 0.022)
        d = S.smin(d, face(P), 0.034)
        d = S.smin(d, muzzle(P), 0.024)
        d = S.smin(d, fat(P), 0.04)
        d = S.smin(d, jl(P), 0.026)
        d = S.smin(d, jr(P), 0.026)
        d = S.smin(d, chin(P), 0.018)
        d = S.smin(d, cheeks(P), 0.028)
        d = S.smin(d, brow(P), 0.02)
        d = S.smax(d, -sockets(P), 0.013)
        d = lids(P, d)
        d = S.smin(d, nose_f(P), 0.009)
        d = S.smin(d, upper_lip(P), 0.006)
        d = S.smin(d, lower_lip(P), 0.006)
        d = S.smax(d, -slit(P), 0.0018)
        d = S.smax(d, -corners(P), 0.0035)
        for e in ears:
            d = S.smin(d, e(P), 0.004)
        d = S.smin(d, neck(P), 0.024)
        if age > 0:
            d = d + age * wrinkles(P)
        return d
    return f


def wrinkles(P):
    """Displacement for an old face (positive = pushed in)."""
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    ax = np.abs(x)
    front = S.smoothstep(0.05, 0.075, y)
    out = np.zeros_like(x)
    # Forehead lines: three soft horizontal grooves, a little wavy.
    zz = z - 1.668 - 0.004 * np.cos(x * 50)
    for z0 in (0.0, 0.0115, 0.023):
        out += 0.0011 * np.exp(-((zz - z0) / 0.0019) ** 2) * front * (ax < 0.045)
    for sx in (-1, 1):
        # Nasolabial folds: from the nose wing down past the mouth corner.
        a = np.array((0.017 * sx, 1.568))
        b = np.array((0.029 * sx, 1.522))
        ab = b - a
        t = np.clip(((x - a[0]) * ab[0] + (z - a[1]) * ab[1]) / float(ab @ ab), 0, 1)
        dd = np.hypot(x - (a[0] + t * ab[0]), z - (a[1] + t * ab[1]))
        out += 0.0019 * np.exp(-(dd / 0.0028) ** 2) * front
        # Crow's feet: three short rays from the outer eye corner.
        ex = abs((EYE_X + 0.016) * sx)
        for k in (-1, 0, 1):
            dz = z - (EYE_Z - 0.001 + 0.004 * k + 0.25 * k * (ax - ex))
            m = S.smoothstep(ex - 0.002, ex + 0.003, ax) * S.smoothstep(ex + 0.02, ex + 0.012, ax)
            out += 0.0008 * np.exp(-(dz / 0.0011) ** 2) * m * (y > 0.03) * (x * sx > 0)
        # Under-eye bags: a soft bulge with a crease under it.
        dzb = z - (EYE_Z - 0.0135)
        m2 = np.exp(-(((x - EYE_X * sx) / 0.013) ** 2)) * front
        out += -0.0012 * np.exp(-((dzb + 0.002) / 0.003) ** 2) * m2 + 0.0008 * np.exp(-((dzb - 0.0035) / 0.0015) ** 2) * m2
        # Jowls: a little sag beside the chin, hollow above.
        jw = np.exp(-(((x - 0.033 * sx) / 0.012) ** 2 + ((z - 1.517) / 0.012) ** 2 + ((y - 0.05) / 0.02) ** 2))
        hol = np.exp(-(((x - 0.047 * sx) / 0.012) ** 2 + ((z - 1.56) / 0.014) ** 2 + ((y - 0.05) / 0.02) ** 2))
        out += -0.0028 * jw + 0.0018 * hol
    # Neck cords.
    nk = np.exp(-(((ax - 0.022) / 0.006) ** 2)) * S.smoothstep(1.5, 1.46, z) * S.smoothstep(1.41, 1.44, z) * (y > 0.0)
    out += -0.0014 * nk
    return out


HEAD_BOX = ((-0.1, -0.13, 1.38), (0.1, 0.14, 1.77))


def skin_paint(co, fem=0.0):
    """Vertex tint multiplier on the skin (lips, cheeks, lid creases). co: Vector."""
    x, y, z = co.x, co.y, co.z
    r = g = b = 1.0
    # Lips: rosy, following the smile curve.
    zc = 1.534 + 7.5 * x * x
    lip = max(0.0, 1 - ((x / 0.0215) ** 2 + ((z - zc) / 0.0118) ** 2)) * (1.0 if y > 0.078 else 0.0)
    lip = min(1.0, lip * 1.6)
    r, g, b = r * (1 - 0.06 * lip), g * (1 - 0.26 * lip), b * (1 - 0.22 * lip)
    # Warm cheeks (a soft blush) and nose tip.
    for cx, cz, cy, k, rad in ((-0.04, 1.58, 0.05, 0.13 + 0.05 * fem, 0.026), (0.04, 1.58, 0.05, 0.13 + 0.05 * fem, 0.026),
                                (0.0, 1.572, 0.1, 0.09, 0.014)):
        q = max(0.0, 1 - ((x - cx) ** 2 + (z - cz) ** 2) / rad ** 2) * (1.0 if y > cy - 0.02 else 0.0)
        q = q * q * (3 - 2 * q)
        g *= 1 - k * q
        b *= 1 - k * 1.15 * q
    # Upper-lid crease + a soft liner along the lash line (reads as lashes).
    for sx in (-1, 1):
        u = (x - EYE_X * sx) * sx
        dx = u / 0.017
        dz = (z - (EYE_Z + 0.0085)) / 0.0045
        q = max(0.0, 1 - dx * dx - dz * dz) * (1.0 if y > 0.07 else 0.0)
        r, g, b = r * (1 - 0.1 * q), g * (1 - 0.14 * q), b * (1 - 0.12 * q)
        dl = (z - (EYE_Z + lid_up(u))) / 0.0026
        q = max(0.0, 1 - dx * dx * 1.3 - dl * dl) * (1.0 if y > 0.076 else 0.0)
        r, g, b = r * (1 - 0.35 * q), g * (1 - 0.42 * q), b * (1 - 0.42 * q)
    return (r, g, b)
