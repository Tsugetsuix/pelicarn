"""Behaviour clips for the loose-creature AI (game/scripts/creatures/creature_brain.gd).

build.py calls add(cid) after a creature's own build(), so every model gets:
  hide  (loop, all)  tense hunker / curl / pull into shell, quick shallow
                     breaths, a little tremble and one eye-peek per loop.
  eat   (loop, all)  peck / nibble / graze at the ground in front, 1 s cycle.
  hop   (loop)       two-footed hop cycle (4 hops per 2 s loop, ~0.9 m/s) for
                     the hopper and night-flyer families. The game moves the
                     whole creature up and down (hop_y), so Root stays put and
                     only squash, legs, wings and tail move here.
  swim  (loop)       paddling, body low, tail sway, for the swimmer family
                     (plus the reefback, which dives).
"fly" already exists for every hop / fly style species (made per creature).

Each creature has a body plan (PLAN) that picks how the clips are made. The
clips are built from the rig's pivot names (Body, Head, Neck, Leg_*, Foot_*,
Wing_*, Tail, Ear_*, Eye_* ...) and its size, and some reuse the creature's
own poses: "hide" for shelled / curling creatures starts from its sleep pose,
and wing flicks in "hop" use a part of its fly pose (so every rig's own wing
hinge is respected). The creature scripts themselves are not changed.

Family lists mirror game/scripts/data/creature_families.gd; keep them in step.
"""

import math

import bpy
from mathutils import Vector

import kit
from kit import Anim

TAU = 2 * math.pi

# Behaviour families (copied from creature_families.gd FAMILY_OF).
HOPPERS = {"puffin", "kittiwake", "herring_gull", "pigeon", "chough", "swift", "gannet",
           "red_footed_booby", "bar_headed_goose", "sparkfinch", "brown_pelican", "grey_heron",
           "bittern", "golden_eagle", "cloudgrazer", "driftbell"}
NIGHT = {"pipistrelle", "tawny_owl", "flying_fox", "lanternwing", "burrowing_owl"}
SWIMMERS = {"grey_seal", "otter", "eider", "green_turtle", "water_vole", "kettle_newt", "mallard",
            "reefback"}  # reefback: legendary "dive" trick = swim style

HOP = HOPPERS | NIGHT  # brain: style hop or fly moves in hops (hop_y)
SWIM = SWIMMERS

PLAN = {
    # birds
    **{k: "bird" for k in ("puffin", "kittiwake", "herring_gull", "pigeon", "chough", "swift", "gannet",
                           "red_footed_booby", "bar_headed_goose", "sparkfinch", "brown_pelican",
                           "grey_heron", "bittern", "golden_eagle", "eider", "mallard", "roadrunner",
                           "tawny_owl", "burrowing_owl", "dawn_heron", "mistwader")},
    # four-legged walkers (mammals, lizards, newts, legendary beasts)
    **{k: "quad" for k in ("badger", "marmot", "fennec", "fox_cub", "roe_fawn", "mountain_hare",
                           "ibex_kid", "camel_calf", "cloudgrazer", "kitefox", "cogmouse",
                           "red_squirrel", "water_vole", "otter", "cragling", "hollowhorn",
                           "starmane", "kettle_newt", "sunsail_gecko")},
    "hedgehog": "ball",
    "desert_tortoise": "shell", "pond_turtle": "shell", "sundial_tortoise": "shell",
    "green_turtle": "shell", "reefback": "shell",
    "hermit_crab": "crab", "bellshell_crab": "crab",
    "rainsnail": "snail",
    "sandglass_beetle": "beetle",
    "lanternwing": "moth",
    "pipistrelle": "bat", "flying_fox": "bat",
    "driftbell": "jelly",
    "windloom_ray": "ray",
    "grey_seal": "seal",
}

# Hide starts from the creature's own sleep pose (already a tucked/curled pose).
HIDE_FROM_SLEEP = {"ball", "crab", "snail", "beetle", "moth", "bat", "jelly", "ray"}
HIDE_FROM_SLEEP_IDS = {"desert_tortoise", "sundial_tortoise"}


# --- Helpers --------------------------------------------------------------------

def bump(t, at, width):
    """Smooth 0..1 bump centred on t=at (wraps around the loop)."""
    d = abs(((t - at + math.pi) % TAU) - math.pi)
    if d >= width:
        return 0.0
    x = d / width
    return 0.5 + 0.5 * math.cos(math.pi * x)


def hop_phase(t, hops=4, air=0.64):
    """(in_air 0..1, landing squash 0..1) for `hops` hops per loop."""
    u = (t / TAU * hops) % 1.0
    if u < air:
        return math.sin(math.pi * u / air), 0.0
    return 0.0, math.sin(math.pi * (u - air) / (1 - air))


def clip_mean(name, obj):
    """Average offset an existing clip gives obj: {kind: tuple} (rot in degrees)."""
    out = {}
    for c in kit._clips:
        if c.name != name:
            continue
        for o, kind, fn in c.tracks:
            if o != obj:
                continue
            vals = [fn(TAU * f / 48) for f in range(48)]
            mean = tuple(sum(v[i] for v in vals) / len(vals) for i in range(3))
            if kind == "scale":
                prev = out.get(kind, (1, 1, 1))
                out[kind] = tuple(a * b for a, b in zip(prev, mean))
            else:
                prev = out.get(kind, (0, 0, 0))
                out[kind] = tuple(a + b for a, b in zip(prev, mean))
    return out


def copy_tracks(dst, name, objs, scale=1.0):
    """Copy the motion of clip `name` for objs into Anim dst (rot/loc scaled)."""
    objs = set(objs)
    for c in kit._clips:
        if c.name != name or c is dst:
            continue
        for o, kind, fn in c.tracks:
            if o not in objs:
                continue
            if kind == "scale":
                dst.scl(o, fn)
            elif kind == "location":
                dst.loc(o, lambda t, fn=fn: tuple(v * scale for v in fn(t)))
            else:
                dst.rot(o, lambda t, fn=fn: tuple(v * scale for v in fn(t)))


def hold_pose(dst, name, objs, k=1.0):
    """Add k times the average pose of clip `name` to objs (constant)."""
    for o in objs:
        m = clip_mean(name, o)
        if "location" in m:
            v = tuple(x * k for x in m["location"])
            dst.loc(o, lambda t, v=v: v)
        if "rotation_euler" in m:
            v = tuple(x * k for x in m["rotation_euler"])
            dst.rot(o, lambda t, v=v: v)
        if "scale" in m:
            v = tuple(1 + (x - 1) * k for x in m["scale"])
            dst.scl(o, lambda t, v=v: v)


class Rig:
    """Finds the usual parts by pivot name."""

    def __init__(self):
        self.all = [o for o in bpy.data.objects if o.type == "EMPTY"]
        p = {o.name: o for o in self.all}
        self.p = p
        self.root = p["Root"]
        self.body = p.get("Body")
        self.head = p.get("Head")
        self.necks = [p[n] for n in ("Neck", "Neck2") if n in p]
        self.snout = p.get("Snout")
        self.beak = p.get("Beak")
        self.tails = [p[n] for n in ("Tail", "Tail2") if n in p]
        self.crest = p.get("Crest")

        def pre(*names):
            return [o for o in self.all if any(o.name.startswith(n) for n in names)]

        self.eyes = pre("Eye_")
        self.ears = pre("Ear_")
        self.legs = pre("Leg_", "Foot_")
        self.wings = [o for o in pre("Wing_") if not o.name.startswith("WingTip")]
        self.flippers = pre("Flipper_")
        self.claws = pre("Claw_")
        self.stalks = pre("Stalk_")
        self.feelers = pre("Antenna_", "Feeler_")
        self.arms = pre("Arm_")
        self.threads = [o for o in self.all if o.name.startswith("Thread") and not o.name.startswith("ThreadTip")]
        self.lobes = pre("Lobe_")
        self.bh = self.body.location.z if self.body else 0.1
        root_legs = [l for l in self.legs + self.flippers if l.parent == self.root]
        self.root_legs = root_legs
        self.hip = min((l.location.z for l in root_legs), default=self.bh * 0.5)
        # Size: distance from body to head, a good "how big is it" yardstick.
        self.size = max(0.05, self.bh, abs(self.head.location.y) if self.head else 0.1)

    @staticmethod
    def sx(o):
        return 1 if o.location.x > 0 else -1

    @staticmethod
    def front(o):
        return o.location.y > 0


def _basis(o, extra):
    """Local matrix of o with extra {obj: (dloc, drot_deg)} added (rest pose otherwise)."""
    from mathutils import Euler, Matrix
    dl, dr = extra.get(o, ((0, 0, 0), (0, 0, 0)))
    loc = Vector(o.location) + Vector(dl)
    rot = Euler([r + math.radians(d) for r, d in zip(o.rotation_euler, dr)], "XYZ")
    return Matrix.Translation(loc) @ rot.to_matrix().to_4x4() @ Matrix.Diagonal((*o.scale, 1.0))


def world(o, extra):
    """World matrix of o in the rest pose plus `extra` (no depsgraph, NLA untouched)."""
    m = _basis(o, extra)
    p = o.parent
    while p is not None:
        m = _basis(p, extra) @ m
        p = p.parent
    return m


def head_state(rig, extra):
    m = world(rig.head, extra)
    fwd = m.to_3x3() @ Vector((0, 1, 0))
    return m.translation.z, math.degrees(math.asin(max(-1, min(1, fwd.z / max(1e-6, fwd.length)))))


def solve_reach(rig, body_pitch, body_drop, reach, elev):
    """Neck pitch (deg, split over the necks) that brings the head pivot down to
    `reach` x its rest height, then head pitch so it faces `elev` deg (down < 0)."""
    base = {rig.body: ((0, 0, -body_drop), (body_pitch, 0, 0))}
    rest_z = world(rig.head, {}).translation.z
    target = rest_z * reach
    neck = 0.0
    if rig.necks:
        best = None
        for step in range(0, 66):
            n = -2.0 * step
            ex = dict(base)
            for nk in rig.necks:
                ex[nk] = ((0, 0, 0), (n / len(rig.necks), 0, 0))
            z, _ = head_state(rig, ex)
            if best is None or abs(z - target) < best[0]:
                best = (abs(z - target), n)
            if z <= target:
                break
        neck = best[1]
        for nk in rig.necks:
            base[nk] = ((0, 0, 0), (neck / len(rig.necks), 0, 0))
    best = None
    for step in range(0, 91):
        h = 60 - 2.0 * step
        ex = dict(base)
        ex[rig.head] = ((0, 0, 0), (h, 0, 0))
        _, e = head_state(rig, ex)
        if best is None or abs(e - elev) < best[0]:
            best = (abs(e - elev), h)
    return neck, best[1]


def eye_peek(a, rig, at=3.6, base=0.35):
    """Eyes mostly narrowed, opening wide once per loop."""
    for e in rig.eyes:
        a.scl(e, lambda t: (1, 1, base + (1 - base) * bump(t, at, 0.55)))


def head_peek_turn(a, obj, at=3.6, deg=14):
    """A quick look to one side while the eyes are open."""
    a.rot(obj, lambda t: (4 * bump(t, at, 0.7), 0, deg * math.sin(2 * (t - at)) * bump(t, at, 0.9)))


def tense_breath(a, obj, amt=0.012):
    a.scl(obj, lambda t: (1 + amt * math.sin(t * 6), 1, 1 + amt * 1.2 * math.sin(t * 6)))


def tremble(a, obj, deg=1.0):
    a.rot(obj, lambda t: (0, deg * math.sin(t * 12), deg * 0.6 * math.sin(t * 9 + 1)))


def chain_pitch(a, rig, total, body_part=0.0, neck_part=0.6):
    """Pitch the head chain so the head ends up at `total(t)` degrees (negative = nose down).
    body_part: degrees the body tips; necks share neck_part of the rest; head the remainder."""
    rest = lambda t: total(t) - body_part
    if rig.necks:
        n = len(rig.necks)
        for nk in rig.necks:
            a.rot(nk, lambda t, n=n: (rest(t) * neck_part / n, 0, 0))
        a.rot(rig.head, lambda t: (rest(t) * (1 - neck_part), 0, 0))
    else:
        a.rot(rig.head, lambda t: (rest(t), 0, 0))


# --- hide ---------------------------------------------------------------------------

def hide_clip(cid, plan, rig):
    a = Anim("hide")
    a.STEP = 1
    b = rig.body
    if plan in HIDE_FROM_SLEEP or cid in HIDE_FROM_SLEEP_IDS:
        movers = [o for o in rig.all if o not in rig.eyes]
        hold_pose(a, "sleep", movers)
        # Pulled in a little tighter than when asleep.
        a.loc(b, lambda t: (0, 0, -0.06 * rig.bh))
        tense_breath(a, b, 0.015)
        tremble(a, b, 0.8)
        eye_peek(a, rig)
        if plan in ("crab", "snail") or plan == "shell" or cid in HIDE_FROM_SLEEP_IDS:
            # the head / eye stalks edge out to look, then pull back in
            peeker = rig.p.get("Front") or (rig.necks[0] if rig.necks else rig.head)
            if peeker is not None:
                back = clip_mean("sleep", peeker).get("location", (0, 0, 0))
                a.loc(peeker, lambda t: tuple(-v * 0.45 * bump(t, 3.6, 0.8) for v in back))
            for s in rig.stalks + rig.feelers:
                r = clip_mean("sleep", s).get("rotation_euler", (0, 0, 0))
                a.rot(s, lambda t, r=r: tuple(-v * 0.5 * bump(t, 3.6, 0.8) for v in r))
        elif plan == "ball":
            a.loc(rig.head, lambda t: (0, 0.012 * bump(t, 3.6, 0.8), 0.006 * bump(t, 3.6, 0.8)))
            a.scl(b, lambda t: (0.97, 1.03, 0.97))  # wound tight
        elif plan in ("bat", "moth"):
            a.rot(rig.head, lambda t: (20 * bump(t, 3.6, 0.8), 0, 0))
        return a

    if plan == "bird":
        drop = 0.55 * rig.hip + 0.06 * rig.bh
        a.loc(b, lambda t: (0, 0, -drop))
        a.scl(b, lambda t: (1.1, 1.04, 0.9))  # fluffed up
        tense_breath(a, b, 0.018)
        tremble(a, b, 0.7)
        for l in rig.root_legs:
            a.loc(l, lambda t: (0, 0, -drop * 0.9))
        if rig.necks:  # neck folded back into the shoulders, head held low
            fold = [45, 35][: len(rig.necks)]
            for nk, f in zip(rig.necks, fold):
                a.rot(nk, lambda t, f=f: (f, 0, 0))
                a.scl(nk, lambda t: (1, 1, 0.75))
            a.rot(rig.head, lambda t: (-sum(fold) + 5, 0, 0))
        else:
            hy, hz = rig.head.location.y, rig.head.location.z
            a.loc(rig.head, lambda t: (0, -0.25 * hy, -0.4 * abs(hz)))
            a.rot(rig.head, lambda t: (-12, 0, 0))
        head_peek_turn(a, rig.head)
        for w in rig.wings:  # pressed tight
            a.loc(w, lambda t, w=w: (-0.1 * w.location.x, 0, 0))
        for tl in rig.tails:
            a.rot(tl, lambda t: (10, 0, 0))
        if rig.crest:
            a.rot(rig.crest, lambda t: (40, 0, 0))
        eye_peek(a, rig)
        return a

    if plan == "shell":
        drop = 0.3 * rig.bh
        a.loc(b, lambda t: (0, 0, -drop))
        tense_breath(a, b, 0.008)
        hy = rig.head.location.y
        target = rig.necks[0] if rig.necks else rig.head
        ty = target.location.y
        a.loc(target, lambda t: (0, -ty * (0.7 - 0.25 * bump(t, 3.6, 0.8)), -0.15 * rig.bh))
        a.scl(target, lambda t: (0.75, 0.75, 0.75))
        for l in rig.legs + rig.flippers:
            dz = -drop if l.parent == rig.root else 0
            a.loc(l, lambda t, l=l, dz=dz: (-0.3 * l.location.x, -0.3 * l.location.y, dz * 0.8))
            a.scl(l, lambda t: (0.6, 0.6, 0.6))
        for tl in rig.tails:
            a.scl(tl, lambda t: (0.4, 0.4, 0.4))
        eye_peek(a, rig)
        return a

    if plan == "seal":
        a.loc(b, lambda t: (0, 0, -0.25 * rig.bh))
        a.scl(b, lambda t: (1.08, 1.02, 0.86))
        tense_breath(a, b, 0.015)
        tremble(a, b, 0.6)
        a.rot(rig.head, lambda t: (-28, 0, 0))
        a.loc(rig.head, lambda t: (0, -0.03, -0.04))
        head_peek_turn(a, rig.head, deg=10)
        for f in rig.flippers:
            if f.parent == b:
                a.loc(f, lambda t, f=f: (-0.25 * f.location.x, 0, 0.02))
        hind = rig.p.get("Hind")
        if hind:
            a.rot(hind, lambda t: (10, 0, 0))
        eye_peek(a, rig)
        return a

    # quad: belly to the ground, head low, ears flat, tail tucked.
    drop = min(0.55 * rig.hip, 0.6 * rig.bh)
    a.loc(b, lambda t: (0, 0, -drop))
    a.rot(b, lambda t: (-4, 0, 0))
    a.scl(b, lambda t: (1.07, 0.95, 0.88))
    tense_breath(a, b, 0.015)
    tremble(a, b, 0.9)
    for l in rig.legs:
        if l.parent == rig.root:
            a.loc(l, lambda t, l=l: (0, -0.12 * l.location.y, -drop * 0.92))
        else:
            a.rot(l, lambda t: (30, 0, 0))
    for arm in rig.arms:
        a.rot(arm, lambda t: (35, 0, 0))
    if rig.necks:
        for nk in rig.necks:
            a.rot(nk, lambda t: (-28 / len(rig.necks), 0, 0))
        a.rot(rig.head, lambda t: (10, 0, 0))
    else:
        hy, hz = rig.head.location.y, rig.head.location.z
        a.loc(rig.head, lambda t: (0, -0.15 * hy, -0.3 * abs(hz)))
        a.rot(rig.head, lambda t: (-12, 0, 0))
    head_peek_turn(a, rig.head)
    for e in rig.ears:
        a.rot(e, lambda t, e=e: (50, 0, 0))
    for i, tl in enumerate(rig.tails):  # +X drops a backward-pointing tail
        a.rot(tl, lambda t, i=i: (30 if i == 0 else 20, 0, 0))
    if rig.snout:
        a.rot(rig.snout, lambda t: (5 * math.sin(t * 10), 0, 0))
    eye_peek(a, rig)
    return a


# --- eat ----------------------------------------------------------------------------

def eat_clip(cid, plan, rig):
    a = Anim("eat")
    a.STEP = 2
    b = rig.body
    peck = lambda t: max(0.0, math.sin(t * 2)) ** 3          # one bite per second
    chew = lambda t: math.sin(t * 8)                          # quick nibbles
    blink = lambda t: (1, 1, 0.15 if abs(t - 5.2) < 0.2 else 1)
    for e in rig.eyes:
        a.scl(e, blink)

    if plan == "bird":
        hy, hz = rig.head.location.y, abs(rig.head.location.z)
        upright = hz / max(0.001, abs(hy) + hz)
        drop = 0.04 * rig.bh
        if rig.necks:
            bp = -30 if rig.hip > 0.25 else -15
            neck, head = solve_reach(rig, bp, drop, 0.3, -60)
            for nk in rig.necks:
                a.rot(nk, lambda t, n=neck / len(rig.necks): (n - 8 * peck(t) + 6 * max(0.0, -math.sin(t * 2)), 0, 0))
            a.rot(rig.head, lambda t: (head - 12 * peck(t), 0, 0))
        else:
            # Upright birds (head above the body) tip the whole body; the head
            # only nods, sliding forward so the face stays clear of the chest.
            bp = -12 - 30 * upright
            _, head = solve_reach(rig, bp, drop, 1.0, -40)
            a.rot(rig.head, lambda t: (head - 15 * peck(t) + 8 * max(0.0, -math.sin(t * 2)), 0, 0))
            a.loc(rig.head, lambda t: (0, 0.35 * hz * upright + 0.1 * hz * peck(t), -0.1 * hz * peck(t)))
        a.rot(b, lambda t: (bp - 6 * peck(t), 0, 0))
        a.loc(b, lambda t: (0, 0, -drop))
        if rig.beak:  # swallow: a tiny toss when lifting
            a.rot(rig.beak, lambda t: (4 * max(0.0, -math.sin(t * 2)), 0, 0))
        for tl in rig.tails:
            a.rot(tl, lambda t: (12 + 4 * peck(t), 0, 0))
        for w in rig.wings:
            m = clip_mean("fly", w).get("rotation_euler", (0, 0, 0))
            a.rot(w, lambda t, m=m: tuple(v * 0.04 * peck(t) for v in m))
        return a

    if plan == "quad":
        bp = -8 if rig.necks else -5
        drop = 0.06 * rig.bh
        a.rot(b, lambda t: (bp, 0, 0))
        a.loc(b, lambda t: (0, 0, -drop))
        antlers = any(o.name.startswith("Antler_") for o in rig.all)
        neck, head = solve_reach(rig, bp, drop, 0.55 if antlers else 0.3, -35 if antlers else -50)
        for nk in rig.necks:
            a.rot(nk, lambda t, n=neck / len(rig.necks): (n - 4 * peck(t), 0, 0))
        a.rot(rig.head, lambda t: (head - 8 * peck(t) + 3 * chew(t), 0, 0))
        if not rig.necks:
            hz = abs(rig.head.location.z)
            a.loc(rig.head, lambda t: (0, 0.05 * rig.head.location.y, -0.3 * hz))
        if rig.snout:
            a.rot(rig.snout, lambda t: (8 * chew(t), 0, 3 * math.sin(t * 6)))
        for e in rig.ears:
            a.rot(e, lambda t, e=e: (-12 * bump(t, 2.0, 0.4) * (1 if Rig.sx(e) > 0 else 0)
                                    - 12 * bump(t, 4.6, 0.4) * (1 if Rig.sx(e) < 0 else 0), 0, 0))
        if rig.tails:
            a.rot(rig.tails[0], lambda t: (0, 0, 14 * math.sin(t)))
        for arm in rig.arms:  # squirrels hold the food up
            a.rot(arm, lambda t: (-55 + 8 * chew(t), 0, 0))
        return a

    if plan == "seal":
        a.rot(rig.head, lambda t: (-30 - 18 * peck(t), 0, 6 * math.sin(t)))
        a.loc(rig.head, lambda t: (0, 0.01, -0.02 - 0.02 * peck(t)))
        a.rot(b, lambda t: (-4 - 2 * peck(t), 0, 0))
        if rig.snout:
            a.rot(rig.snout, lambda t: (6 * chew(t), 0, 0))
        hind = rig.p.get("Hind")
        if hind:
            a.rot(hind, lambda t: (-10 + 8 * math.sin(t * 2), 0, 0))
        return a

    if plan in ("shell", "ball"):
        target = rig.necks[0] if rig.necks else rig.head
        ty = target.location.y
        a.loc(target, lambda t: (0, 0.12 * ty, -0.05 * rig.bh))
        chain_pitch(a, rig, lambda t: -22 - 14 * peck(t) + 3 * chew(t), body_part=-3, neck_part=0.5)
        a.rot(b, lambda t: (-3, 0, 0))
        if rig.snout:
            a.rot(rig.snout, lambda t: (10 * chew(t), 0, 4 * math.sin(t * 6)))
        return a

    if plan == "crab":
        for i, c in enumerate(rig.claws):
            ph = i * math.pi
            a.rot(c, lambda t, ph=ph: (28 * max(0.0, math.sin(t * 2 + ph)) ** 2, 0, 0))
        for i, s in enumerate(rig.stalks):
            a.rot(s, lambda t, i=i: (6 * math.sin(t * 2 + i), 0, 10 * math.sin(t + i)))
        front = rig.p.get("Front")
        if front:
            a.rot(front, lambda t: (-6, 0, 0))
        a.rot(b, lambda t: (-4, 0, 0))
        return a

    if plan == "snail":
        a.loc(rig.head, lambda t: (0, 0.006 + 0.004 * math.sin(t * 2), -0.006))
        a.rot(rig.head, lambda t: (-18 - 8 * peck(t), 0, 0))
        a.scl(rig.head, lambda t: (1, 1 + 0.05 * peck(t), 1))
        for i, f in enumerate(rig.feelers):
            a.rot(f, lambda t, i=i: (-20 + 6 * math.sin(t * 4 + i), 0, 0))
        for i, s in enumerate(rig.stalks):
            a.rot(s, lambda t, i=i: (8 * math.sin(t * 2 + i), 0, 0))
        return a

    if plan in ("beetle", "moth", "bat"):
        a.rot(b, lambda t: (-6, 0, 0))
        a.rot(rig.head, lambda t: (-25 - 10 * peck(t) + 3 * chew(t), 0, 0))
        for i, f in enumerate(rig.feelers):
            a.rot(f, lambda t, i=i: (-15 + 10 * math.sin(t * 4 + i * 1.5), 0, 0))
        if rig.snout:
            a.rot(rig.snout, lambda t: (8 * chew(t), 0, 0))
        if plan == "moth":
            copy_tracks(a, "idle", rig.wings, 0.7)  # slow wing fanning while it sips
        if plan == "bat":
            hold_pose(a, "idle", rig.wings)  # wings folded as when standing
        return a

    if plan == "jelly":
        a.loc(b, lambda t: (0, 0, -0.08 + 0.01 * math.sin(t * 2)))
        a.rot(b, lambda t: (-12, 0, 0))
        a.scl(rig.head, lambda t: (1 + 0.06 * math.sin(t * 2), 1 + 0.06 * math.sin(t * 2), 1 - 0.06 * math.sin(t * 2)))
        for k, th in enumerate(rig.threads):
            a.rot(th, lambda t, k=k: (25 * math.sin(t * 2 + k), 12 * math.cos(t * 2 + k), 0))
        return a

    if plan == "ray":
        a.loc(b, lambda t: (0, 0, -0.15 * rig.bh / 0.32))
        a.rot(b, lambda t: (-6 - 3 * peck(t), 0, 0))
        for lb in rig.lobes:
            a.rot(lb, lambda t: (-30 + 20 * math.sin(t * 2), 0, 0))
        copy_tracks(a, "idle", rig.wings, 0.6)
        return a

    raise ValueError(plan)


# --- hop ----------------------------------------------------------------------------

def hop_clip(cid, plan, rig):
    a = Anim("hop")
    a.STEP = 1
    b = rig.body
    air = lambda t: hop_phase(t)[0]
    land = lambda t: hop_phase(t)[1]
    a.scl(b, lambda t: (1 + 0.07 * land(t) - 0.03 * air(t), 1 + 0.04 * air(t), 1 - 0.14 * land(t) + 0.08 * air(t)))

    if plan == "jelly":  # bell pulses: squeeze to spring up, threads trail
        a.scl(rig.head, lambda t: (1 - 0.15 * air(t) + 0.1 * land(t), 1 - 0.15 * air(t) + 0.1 * land(t),
                                   1 + 0.15 * air(t) - 0.1 * land(t)))
        for k, th in enumerate(rig.threads):
            a.rot(th, lambda t, k=k: (25 * air(t) * (1 if k % 2 else -1), 10 * math.sin(t * 4 + k), 0))
        return a

    if plan == "quad":  # bound: front reaches, back kicks, ears flop
        a.rot(b, lambda t: (6 * air(t) - 4 * land(t), 0, 0))
        for l in rig.legs:
            f = 1 if Rig.front(l) else -1
            a.rot(l, lambda t, f=f: (f * 40 * air(t) - f * 8 * land(t), 0, 0))
        for e in rig.ears:
            a.rot(e, lambda t: (30 * air(t), 0, 0))
        for tl in rig.tails:
            a.rot(tl, lambda t: (20 * air(t), 0, 0))
        return a

    # birds, bats, moth: lean in, feet trail back, wings flick open
    a.rot(b, lambda t: (-10 * air(t) + 3 * land(t), 0, 0))
    for l in rig.legs:
        if l.parent == rig.root or plan != "moth":
            a.rot(l, lambda t: (-35 * air(t) + 12 * land(t), 0, 0))
    a.rot(rig.head, lambda t: (6 * air(t) - 10 * land(t), 0, 0))
    k = 0.6 if plan in ("bat", "moth") else 0.4
    for w in rig.wings:
        m = clip_mean("fly", w).get("rotation_euler", (0, 0, 0))
        a.rot(w, lambda t, m=m: tuple(v * k * air(t) ** 0.7 for v in m))
        if plan == "bat":  # folded on landing (as in idle), opening in the air
            r = clip_mean("idle", w)
            ri = r.get("rotation_euler", (0, 0, 0))
            a.rot(w, lambda t, ri=ri: tuple(v * (1 - air(t) ** 0.7) for v in ri))
            if "location" in r:
                li = r["location"]
                a.loc(w, lambda t, li=li: tuple(v * (1 - air(t) ** 0.7) for v in li))
    for tl in rig.tails:
        a.rot(tl, lambda t: (14 * air(t) - 6 * land(t), 0, 0))
    for f in rig.feelers:
        a.rot(f, lambda t: (-20 * air(t), 0, 0))
    return a


# --- swim ---------------------------------------------------------------------------

def swim_clip(cid, plan, rig):
    a = Anim("swim")
    a.STEP = 2
    b = rig.body
    for e in rig.eyes:
        a.scl(e, lambda t: (1, 1, 0.15 if abs(t - 2.2) < 0.2 else 1))

    if plan == "bird":  # duck: sits low, feet paddle under, head bobs
        drop = 0.45 * rig.bh
        a.loc(b, lambda t: (0, 0, -drop + 0.004 * math.sin(t * 4)))
        a.rot(b, lambda t: (3, 2 * math.sin(t * 2), 0))
        for l in rig.root_legs:
            s = 0 if Rig.sx(l) > 0 else math.pi
            a.loc(l, lambda t: (0, 0, -drop))
            a.rot(l, lambda t, s=s: (-30 + 40 * math.sin(t * 4 + s), 0, 0))
        target = rig.necks[0] if rig.necks else rig.head
        a.loc(target, lambda t: (0, 0.012 * math.sin(t * 4), 0))
        a.rot(rig.head, lambda t: (-4 * math.sin(t * 4), 0, 6 * math.sin(t)))
        for tl in rig.tails:
            a.rot(tl, lambda t: (8, 0, 14 * math.sin(t * 4)))
        return a

    if plan == "seal":
        a.loc(b, lambda t: (0, 0, -0.4 * rig.bh))
        a.rot(b, lambda t: (6 * math.sin(t * 2), 0, 3 * math.sin(t * 2 + 1)))
        a.rot(rig.head, lambda t: (12 - 6 * math.sin(t * 2), 0, 0))
        hind = rig.p.get("Hind")
        if hind:
            a.rot(hind, lambda t: (-8, 0, 28 * math.sin(t * 2 - 1)))
        for f in rig.flippers:
            if f.parent == b:
                a.loc(f, lambda t, f=f: (-0.2 * f.location.x, 0, 0.01))
                a.rot(f, lambda t: (-25, 0, 0))
            else:  # tail flippers spread and fan
                a.rot(f, lambda t, f=f: (0, 0, Rig.sx(f) * (12 + 8 * math.sin(t * 2))))
        return a

    if plan == "shell":  # sea turtle stroke: big front sweeps, back flippers steer
        a.loc(b, lambda t: (0, 0, -0.2 * rig.bh + 0.02 * rig.bh * math.sin(t * 2)))
        a.rot(b, lambda t: (4 * math.sin(t * 2), 0, 2 * math.sin(t)))
        a.rot(rig.head, lambda t: (8 - 4 * math.sin(t * 2 + 1), 0, 0))
        for f in rig.flippers:
            sx = Rig.sx(f)
            if Rig.front(f):
                a.rot(f, lambda t, sx=sx: (0, -sx * 38 * math.sin(t * 2), -sx * 40 * math.cos(t * 2)))
            else:
                a.rot(f, lambda t, sx=sx: (8 * math.sin(t * 2), 0, sx * 18 * math.sin(t * 2 + 1)))
        for tl in rig.tails:
            a.rot(tl, lambda t: (0, 0, 8 * math.sin(t * 2)))
        return a

    # quad swimmers (otter, vole, newt): body low, legs paddle, tail sways
    drop = 0.5 * rig.bh
    otter = len(rig.necks) > 0  # long-bodied: undulates up and down
    a.loc(b, lambda t: (0, 0, -drop + 0.005 * math.sin(t * 4)))
    if otter:
        a.rot(b, lambda t: (5 * math.sin(t * 2), 0, 0))
    else:
        a.rot(b, lambda t: (0, 0, 6 * math.sin(t * 2)))
    target = rig.necks[0] if rig.necks else rig.head
    a.rot(target, lambda t: (14, 0, -4 * math.sin(t * 2)))
    for l in rig.legs:
        if l.parent == rig.root:
            a.loc(l, lambda t: (0, 0, -drop))
        f = Rig.front(l)
        s = 0 if (Rig.sx(l) > 0) == f else math.pi  # diagonal pairs
        if otter and f:
            a.rot(l, lambda t: (-55, 0, 0))  # front paws tucked
        else:
            a.rot(l, lambda t, s=s: (-15 + 45 * math.sin(t * 4 + s), 0, 0))
    for i, tl in enumerate(rig.tails):
        if otter:
            a.rot(tl, lambda t, i=i: (14 * math.sin(t * 2 - 1 - i), 0, 0))
        else:
            a.rot(tl, lambda t, i=i: (0, 0, 22 * math.sin(t * 2 - 0.8 - i * 0.9)))
    return a


def add(cid):
    """Add the behaviour clips for creature `cid` (after its own build())."""
    plan = PLAN.get(cid)
    if plan is None:
        raise KeyError("clips.py: no body plan for " + cid)
    rig = Rig()
    new = [hide_clip(cid, plan, rig), eat_clip(cid, plan, rig)]
    if cid in HOP:
        new.append(hop_clip(cid, plan, rig))
    if cid in SWIM:
        new.append(swim_clip(cid, plan, rig))
    kit.animate(new)
