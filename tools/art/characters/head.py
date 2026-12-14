"""Grounded-but-friendly head (round 5): skull, face, ears, lids, nose region.

Adult proportions (about 6.8 heads tall): chin z 1.50, crown z 1.745, eyes z 1.613.
Face looks along +Y. All SDF shapes come from sdf.py.

Round 5 direction: soft rounded forms (big smooth blends, no hard jaw planes),
slightly larger warm eyes with real lids (the upper lid rests over the top of
the iris, the lower lid touches its bottom: calm, not startled), a gentle smile
at rest (mouth corners lifted, cheek apples), and an `age` that adds wrinkles,
jowls, heavier lids and thinner lips for elders.
"""
import os

import numpy as np

import sdf as S

# Face style (round 6b): how big the eyes are and how small the nose, against
# the grounded adult head. CHAR_FACE picks one when building (default below).
FACE_STYLES = {
    "grounded": {"eye": 1.0, "nose": 1.0, "mouth": 1.0, "lid": 1.0},
    "cosy": {"eye": 1.2, "nose": 0.85, "mouth": 1.12, "lid": 1.45},
    "storybook": {"eye": 1.38, "nose": 0.72, "mouth": 0.95, "lid": 1.6},
}
FACE_STYLE = os.environ.get("CHAR_FACE", "cosy")
_FS = FACE_STYLES[FACE_STYLE]
EYE_SCALE = _FS["eye"]
NOSE_SCALE = _FS["nose"]
MOUTH_SCALE = _FS["mouth"]
LID_OPEN = _FS["lid"]  # >1 lifts the upper lid: awake, not sleepy

EYE_Z = 1.613 + 0.002 * (EYE_SCALE - 1.0)
EYE_X = 0.0335 * (1.0 + 0.35 * (EYE_SCALE - 1.0))
EYE_R = 0.0158 * EYE_SCALE
EYE_Y = 0.0672 - 0.7 * (EYE_R - 0.0158)
IRIS_R = 0.0097 * EYE_SCALE
BROW_Z = 1.641
MOUTH = (0.0, 0.094, 1.534)
HEAD_TOP = 1.745
CHIN_Z = 1.50
# Lid lines over each eye: height above the eye centre at u = outward offset.
LID_UP = 0.0047 * EYE_SCALE * LID_OPEN
LID_LOW = -0.0080 * EYE_SCALE


def lid_up(u, age=0.0):
    return LID_UP - 0.0012 * age - 17.0 / EYE_SCALE * u * u - (0.05 + 0.05 * age) * u


def lid_low(u, age=0.0):
    return LID_LOW + 8.0 / EYE_SCALE * u * u + 0.06 * u - 0.0004 * age


def bend(f, k):
    """Curve a shape upward at both ends (z += k x^2): a smile."""
    def g(P):
        Q = P.copy()
        Q[..., 2] = P[..., 2] - k * P[..., 0] ** 2
        return f(Q)
    return g


def nose_sdf(size=1.0, age=0.0, tip=1.0):
    """Bridge from between the brows, a defined ball tip and two nostril wings.

    Round 6: bigger and crisper than round 5 so it reads at game distance."""
    s = size
    ty = 0.0962 + 0.003 * s
    return S.union(
        S.capsule((0, 0.079, 1.628), (0, ty - 0.004, 1.587), 0.0072 * s, 0.0086 * s),
        S.ellip((0, ty, 1.5765), (0.0102 * s * tip, 0.0098 * s, 0.0094 * s * (1 + 0.08 * age))),
        S.ellip((-0.0122 * s, 0.0918, 1.5705), (0.007 * s, 0.0074 * s, 0.0064 * s), deg=(0, 0, 18)),
        S.ellip((0.0122 * s, 0.0918, 1.5705), (0.007 * s, 0.0074 * s, 0.0064 * s), deg=(0, 0, -18)),
        k=0.0075)


def skull(fem=0.0, age=0.0, jaw=1.0, nose=1.0, cheek=1.0, smile=1.0, width=1.0):
    """The head + neck as one SDF.

    fem 0..1 softens the jaw and neck; age 0..1 adds wrinkles, jowls and hollows;
    jaw / nose / cheek / width scale those features (NPC variety); smile lifts the
    mouth corners and cheeks."""
    w = (1.0 - 0.03 * fem) * width
    jw = (1.0 - 0.13 * fem) * jaw
    cran = S.ellip((0, -0.014, 1.662), (0.079 * w, 0.097, 0.086))
    occ = S.ellip((0, -0.045, 1.655), (0.07 * w, 0.068, 0.08))
    face = S.ellip((0, 0.018, 1.602), (0.066 * w, 0.07, 0.074))
    muzzle = S.ellip((0, 0.052, 1.55), (0.036, 0.036, 0.03))
    fat = S.union(S.ellip((-0.037 * w, 0.04, 1.572), (0.034 * cheek, 0.033, 0.03)),
                  S.ellip((0.037 * w, 0.04, 1.572), (0.034 * cheek, 0.033, 0.03)))
    # Cheekbones: a clear plane under the outer eye (gives the face structure).
    zyg = S.union(S.ellip((-0.049 * w, 0.044, 1.6), (0.02, 0.024, 0.014), deg=(0, 0, 20)),
                  S.ellip((0.049 * w, 0.044, 1.6), (0.02, 0.024, 0.014), deg=(0, 0, -20)))
    jl = S.capsule((-0.054 * w, -0.012, 1.59), (-0.027 * jw, 0.054, 1.527), 0.018, 0.016 * jw)
    jr = S.capsule((0.054 * w, -0.012, 1.59), (0.027 * jw, 0.054, 1.527), 0.018, 0.016 * jw)
    chin = S.ellip((0, 0.064, 1.524), (0.024 * jw, 0.021, 0.017))
    # Cheek apples: round, a little high and forward (they lift when smiling).
    ap = 0.0025 * smile
    cheeks = S.union(S.ellip((-0.037 * w, 0.065, 1.585 + ap), (0.022 * cheek, 0.019, 0.017)),
                     S.ellip((0.037 * w, 0.065, 1.585 + ap), (0.022 * cheek, 0.019, 0.017)))
    brow = S.union(S.capsule((-0.049, 0.068, BROW_Z - 0.001), (-0.011, 0.077, BROW_Z + 0.002), 0.0095 - 0.0015 * fem),
                   S.capsule((0.049, 0.068, BROW_Z - 0.001), (0.011, 0.077, BROW_Z + 0.002), 0.0095 - 0.0015 * fem), k=0.01)
    E = EYE_SCALE
    sockets = S.union(S.ellip((-EYE_X, 0.092, EYE_Z + 0.001), (0.0225 * E, 0.021, 0.0158 * E)),
                      S.ellip((EYE_X, 0.092, EYE_Z + 0.001), (0.0225 * E, 0.021, 0.0158 * E)))
    nose_f = nose_sdf(nose * NOSE_SCALE, age)
    lip_k = 1.0 - 0.25 * age + 0.1 * fem
    sm = 10.0 * smile
    M = MOUTH_SCALE
    upper_lip = bend(S.union(S.ellip((-0.0068 * M, 0.0836, 1.5408), (0.0146 * M, 0.0074, 0.0050 * lip_k), deg=(0, 6, 0)),
                             S.ellip((0.0068 * M, 0.0836, 1.5408), (0.0146 * M, 0.0074, 0.0050 * lip_k), deg=(0, -6, 0)), k=0.003), sm)
    lower_lip = bend(S.ellip((0, 0.0806, 1.5274), (0.0182 * M, 0.0082, 0.0062 * lip_k)), sm * 0.8)
    slit = bend(S.ellip((0, 0.0925, 1.5345), (0.0215 * M, 0.0092, 0.0009)), sm)
    corners = S.union(S.sphere((-0.0226 * M, 0.0835, 1.5352 + 0.0035 * smile), 0.0028),
                      S.sphere((0.0226 * M, 0.0835, 1.5352 + 0.0035 * smile), 0.0028))
    nostrils = S.union(S.ellip((-0.0072, 0.0975, 1.5655), (0.0026, 0.0034, 0.0016)),
                       S.ellip((0.0072, 0.0975, 1.5655), (0.0026, 0.0034, 0.0016)))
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
        d = S.smin(d, fat(P), 0.038)
        d = S.smin(d, zyg(P), 0.03)
        d = S.smin(d, jl(P), 0.026)
        d = S.smin(d, jr(P), 0.026)
        d = S.smin(d, chin(P), 0.02)
        d = S.smin(d, cheeks(P), 0.028)
        d = S.smin(d, brow(P), 0.02)
        d = S.smax(d, -sockets(P), 0.016)
        d = lids(P, d)
        d = S.smin(d, nose_f(P), 0.008)
        d = S.smax(d, -nostrils(P), 0.003)
        d = S.smin(d, upper_lip(P), 0.0045)
        d = S.smin(d, lower_lip(P), 0.005)
        d = S.smax(d, -slit(P), 0.0014)
        d = S.smax(d, -corners(P), 0.003)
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


def skin_paint(co, fem=0.0, smile=1.0):
    """Vertex tint multiplier on the skin (lips, cheeks, lid creases). co: Vector."""
    x, y, z = co.x, co.y, co.z
    r = g = b = 1.0
    # Lips: rosy, following the smile curve.
    sm = 10.0 * smile  # follow the shaped mouth (head.skull bends it the same way)
    zc = 1.534 + sm * x * x
    lip = max(0.0, 1 - ((x / (0.0238 * MOUTH_SCALE)) ** 2 + ((z - zc) / 0.0125) ** 2)) * (1.0 if y > 0.08 else 0.0)
    lip = min(1.0, lip * 1.8)
    r, g, b = r * (1 - 0.1 * lip), g * (1 - 0.32 * lip), b * (1 - 0.26 * lip)
    # Round 6: a clear mouth line (the parting of the lips), fading out past the corners.
    zl = 1.5345 + sm * x * x
    ln = np.exp(-((z - zl) / 0.0011) ** 2) * max(0.0, 1 - (abs(x) / (0.0245 * MOUTH_SCALE)) ** 4) * (1.0 if y > 0.084 else 0.0)
    r, g, b = r * (1 - 0.55 * ln), g * (1 - 0.62 * ln), b * (1 - 0.6 * ln)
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
