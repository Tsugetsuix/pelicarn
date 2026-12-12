"""Animation clips shared by the player and the NPCs (same skeleton).

Rotations are world-axis degrees added to the base pose (see rig.py):
  legs/arms (point down): +x forward, arms: +y moves the LEFT arm outward,
  -y moves the RIGHT arm outward. Spine/head: -x leans forward. z = yaw.
Track functions get t in [0, 2pi) across the clip; one-shots use u = t / 2pi.

Clip lengths (frames at 24 fps) and loop flags are mirrored in
game/scripts/art/character_anim.gd (ONE_SHOTS).
"""
import math

from rig import Clip

S, C = math.sin, math.cos
TAU = 2 * math.pi
SIDES = (("L", -1), ("R", 1))


def sm(e0, e1, x):
    t = min(1.0, max(0.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def env(u, a, b, ramp=0.08):
    """1 between a and b (fraction of the clip), easing in/out over ramp."""
    return sm(a, a + ramp, u) * (1 - sm(b - ramp, b, u))


def pos(x):
    return max(0.0, x)


# ---------------------------------------------------------------------------
# Base pose: relaxed arms, hidden open mouth.
# ---------------------------------------------------------------------------

def base_pose():
    b = {}

    def r(bone, v):
        b.setdefault(bone, []).append(("rot", lambda t, v=v: v))

    def s(bone, v):
        b.setdefault(bone, []).append(("scl", lambda t, v=v: v))
    r("upper_arm_L", (3, 9, 0))
    r("upper_arm_R", (3, -9, 0))
    r("forearm_L", (12, 0, 0))
    r("forearm_R", (12, 0, 0))
    r("hand_L", (0, -6, 10))
    r("hand_R", (0, 6, -10))
    s("mouth_open", (0.25, 0.4, 0.05))
    return b


BASE = base_pose()


def clip(name, frames):
    return Clip(name, frames, base=BASE)


def bone(side, b):
    return b + "_" + side


# ---------------------------------------------------------------------------
# Building blocks
# ---------------------------------------------------------------------------

def gait(c, thigh, knee, arm, elbow, bob, lean, twist, scarf, phase=0.0, bounce=0.0, feet=True):
    """A walk/run style cycle. Left leg is furthest forward at t = pi/2."""
    for s, sx in SIDES:
        ph = phase + (0.0 if s == "L" else math.pi)
        c.rot(bone(s, "thigh"), lambda t, ph=ph: (thigh * S(t + ph) + 4, 0, 0))
        c.rot(bone(s, "shin"), lambda t, ph=ph: (-knee * pos(C(t + ph)) ** 1.3 - 6, 0, 0))
        if feet:
            def foot(t, ph=ph):
                th = thigh * S(t + ph) + 4
                sh = -knee * pos(C(t + ph)) ** 1.3 - 6
                flat = -(th + sh)
                stance = pos(-C(t + ph))  # 1 mid-stance
                toe = 14 * pos(S(t + ph)) ** 3 - 26 * pos(S(-(t + ph) - 0.5)) ** 3
                return (flat * (0.35 + 0.65 * stance) + toe, 0, 0)
            c.rot(bone(s, "foot"), foot)
        c.rot(bone(s, "upper_arm"), lambda t, ph=ph, sx=sx: (-arm * S(t + ph), 0, -4 * sx * S(t + ph)))
        c.rot(bone(s, "forearm"), lambda t, ph=ph: (elbow + elbow * 0.4 * pos(-S(t + ph)), 0, 0))
    c.loc("hips", lambda t: (0, 0, -bob * S(t) ** 2 + bounce * C(2 * t)))
    c.rot("hips", lambda t: (0, 2.5 * S(t), -twist * S(t)))
    c.rot("hips", lambda t: (lean * 0.25, 0, 0))
    c.rot("spine", lambda t: (lean * 0.45, -1.5 * S(t), twist * 0.6 * S(t)))
    c.rot("chest", lambda t: (lean * 0.45 + 1.5 * C(2 * t), 0, twist * 0.9 * S(t)))
    c.rot("head", lambda t: (-lean * 0.75 - 2 * C(2 * t), 2 * S(t), -twist * 0.5 * S(t)))
    for s, sx in SIDES:
        c.rot(bone(s, "thigh"), lambda t: (-lean * 0.25, 0, 0))
    # Secondary: scarf tail, coat tails, ear flaps, satchel trail behind.
    c.rot("scarf_1", lambda t: (-scarf - 6 * S(2 * t - 1.0), 6 * S(t - 0.8), 0))
    c.rot("scarf_2", lambda t: (-scarf * 0.6 - 9 * S(2 * t - 2.0), 8 * S(t - 1.6), 0))
    for s, sx in SIDES:
        ph = 0.0 if s == "L" else math.pi
        c.rot(bone(s, "tail"), lambda t, ph=ph: (-scarf * 0.5 - 6 * S(2 * t - 1.2) - 5 * pos(S(t + ph)), 0, 0))
        c.rot(bone(s, "flap"), lambda t, sx=sx: (0, -sx * (4 + scarf * 0.2) * (1 + S(2 * t - 1.3)), 0))
    c.rot("satchel", lambda t: (-scarf * 0.3 - 4 * S(2 * t - 1.0), 0, 6 * S(t - 0.6)))
    c.scl("mouth_open", lambda t: (1, 1, 1 + 3 * pos(scarf - 30) / 30))


def breathe(c, k=1.0, speed=2):
    c.rot("chest", lambda t: (1.6 * k * S(speed * t), 0, 0))
    c.rot("neck", lambda t: (-1.2 * k * S(speed * t), 0, 0))
    for s in ("L", "R"):
        c.loc(bone(s, "upper_arm"), lambda t: (0, 0, 0.004 * k * S(speed * t)))


def idle_secondary(c):
    c.rot("scarf_1", lambda t: (2 * S(t * 2), 2 * S(t), 0))
    c.rot("scarf_2", lambda t: (3 * S(t * 2 - 1), 3 * S(t - 1), 0))


def weight_shift(c, d=0.018):
    c.loc("hips", lambda t: (d * S(t), 0, -0.004 * (1 - C(2 * t))))
    c.rot("hips", lambda t: (0, 2.5 * S(t), 0))
    c.rot("spine", lambda t: (0, -3.5 * S(t), 0))
    for s in ("L", "R"):
        c.rot(bone(s, "thigh"), lambda t: (0, -2.5 * S(t) + math.degrees(d * S(t) / 0.48), 0))
        c.rot(bone(s, "foot"), lambda t: (0, 0, 0))
    # The leg that is not carrying weight relaxes a little.
    c.rot("thigh_L", lambda t: (3 * pos(-S(t)), 0, 0))
    c.rot("shin_L", lambda t: (-7 * pos(-S(t)), 0, 0))
    c.rot("thigh_R", lambda t: (3 * pos(S(t)), 0, 0))
    c.rot("shin_R", lambda t: (-7 * pos(S(t)), 0, 0))


def carry_arms(c, bob=0.0):
    for s, sx in SIDES:
        c.rot(bone(s, "upper_arm"), lambda t, sx=sx: (70 + bob * S(2 * t), 15 * sx, 0))
        c.rot(bone(s, "forearm"), lambda t: (4 + bob * 0.5 * S(2 * t + 0.5), 0, 0))
        c.rot(bone(s, "hand"), lambda t, sx=sx: (-10, 0, sx * 80))


def talk_mouth(c, speed=7, k=1.0):
    def m(t):
        v = pos(S(speed * t)) * (0.6 + 0.4 * S(3.1 * t + 1)) * k
        return (2.2 + 1.5 * v, 1.6, 0.3 + 15 * v)
    c.scl("mouth_open", m)
    c.scl("mouth", lambda t: (1 - 0.3 * pos(S(speed * t)), 1, 1))


def brows(c, fn):
    c.loc("brow_L", fn)
    c.loc("brow_R", fn)


# ---------------------------------------------------------------------------
# Clips
# ---------------------------------------------------------------------------

def make_clips(npc=False):
    clips = []

    # Idle: breathing, a slow weight shift, a small look around.
    c = clip("idle", 96)
    breathe(c)
    weight_shift(c)
    idle_secondary(c)
    c.rot("head", lambda t: (2 * S(2 * t + 0.5), 0, 7 * S(t) ** 3 + 1.5 * S(3 * t)))
    for s, sx in SIDES:
        c.rot(bone(s, "upper_arm"), lambda t, sx=sx: (1.5 * S(t + 0.4), -sx * 1.5 * S(2 * t), 0))
    clips.append(c)

    # Fidget: look left, look right, adjust the goggles / scratch the head.
    c = clip("idle_fidget", 120)
    breathe(c)
    idle_secondary(c)

    def fid_head(t):
        u = t / TAU
        yaw = 38 * env(u, 0.05, 0.32, 0.08) - 34 * env(u, 0.34, 0.58, 0.08)
        pitch = 8 * env(u, 0.6, 0.95, 0.1)
        tilt = -8 * env(u, 0.6, 0.95, 0.1)
        return (pitch + 2 * S(2 * t), tilt, yaw)
    c.rot("head", fid_head)
    c.rot("chest", lambda t: (0, 0, 10 * env(t / TAU, 0.05, 0.32) - 9 * env(t / TAU, 0.34, 0.58)))
    c.rot("upper_arm_R", lambda t: (75 * env(t / TAU, 0.6, 0.95, 0.12), -70 * env(t / TAU, 0.6, 0.95, 0.12), 0))
    c.rot("forearm_R", lambda t: (95 * env(t / TAU, 0.6, 0.95, 0.12) + 8 * env(t / TAU, 0.68, 0.9) * S(t * 14), 0, 0))
    brows(c, lambda t: (0, 0, 0.012 * env(t / TAU, 0.08, 0.3) + 0.008 * env(t / TAU, 0.36, 0.56)))
    c.rot("hips", lambda t: (0, 2 * S(t), 0))
    clips.append(c)

    # Walk: 1 s per cycle (two steps), about 1.05 m per cycle.
    c = clip("walk", 24)
    gait(c, thigh=26, knee=42, arm=24, elbow=14, bob=0.05, lean=-4, twist=8, scarf=14, bounce=0.008)
    clips.append(c)

    # Run: 0.625 s per cycle, about 1.9 m per cycle.
    c = clip("run", 15)
    gait(c, thigh=46, knee=95, arm=46, elbow=72, bob=0.0, lean=-22, twist=12, scarf=48, bounce=0.04)
    c.loc("hips", lambda t: (0, 0, -0.035))
    c.rot("upper_arm_L", lambda t: (0, -8, 0))
    c.rot("upper_arm_R", lambda t: (0, 8, 0))
    clips.append(c)

    # Sprint: 0.5 s per cycle, about 2.4 m per cycle, strong lean.
    c = clip("sprint", 12)
    gait(c, thigh=58, knee=110, arm=62, elbow=82, bob=0.0, lean=-32, twist=14, scarf=75, bounce=0.05)
    c.loc("hips", lambda t: (0, 0, -0.05))
    c.rot("upper_arm_L", lambda t: (0, -10, 0))
    c.rot("upper_arm_R", lambda t: (0, 10, 0))
    brows(c, lambda t: (0, 0, -0.008))
    clips.append(c)

    # Jump (rising): tucked leg, arms up, excited face. Loops as a pose.
    c = clip("jump_up", 24)
    c.rot("thigh_L", lambda t: (62, 0, 0))
    c.rot("shin_L", lambda t: (-90, 0, 0))
    c.rot("foot_L", lambda t: (20, 0, 0))
    c.rot("thigh_R", lambda t: (-12, 0, 0))
    c.rot("shin_R", lambda t: (-30, 0, 0))
    c.rot("foot_R", lambda t: (-25, 0, 0))
    c.rot("upper_arm_L", lambda t: (20, 110 + 4 * S(2 * t), 0))
    c.rot("upper_arm_R", lambda t: (20, -110 - 4 * S(2 * t), 0))
    c.rot("forearm_L", lambda t: (20, 0, 0))
    c.rot("forearm_R", lambda t: (20, 0, 0))
    c.rot("spine", lambda t: (6, 0, 0))
    c.rot("head", lambda t: (10, 0, 0))
    c.rot("scarf_1", lambda t: (25 + 4 * S(2 * t), 0, 0))
    c.rot("scarf_2", lambda t: (20 + 6 * S(2 * t - 1), 0, 0))
    for s, sx in SIDES:
        c.rot(bone(s, "tail"), lambda t: (15, 0, 0))
        c.rot(bone(s, "flap"), lambda t, sx=sx: (0, sx * 12, 0))
    c.scl("mouth_open", lambda t: (3.2, 1.8, 14))
    brows(c, lambda t: (0, 0, 0.016))
    clips.append(c)

    # Fall: arms windmill, legs paddle, scarf streams upward.
    c = clip("fall", 24)
    for s, sx in SIDES:
        ph = 0 if s == "L" else math.pi
        c.rot(bone(s, "upper_arm"), lambda t, sx=sx, ph=ph: (30 + 25 * S(2 * t + ph), -sx * (120 + 15 * C(2 * t + ph)), 0))
        c.rot(bone(s, "forearm"), lambda t, ph=ph: (30 + 15 * S(2 * t + ph + 1), 0, 0))
        c.rot(bone(s, "thigh"), lambda t, ph=ph: (25 + 20 * S(2 * t + ph), 0, 0))
        c.rot(bone(s, "shin"), lambda t, ph=ph: (-40 - 25 * C(2 * t + ph), 0, 0))
        c.rot(bone(s, "foot"), lambda t: (-20, 0, 0))
        c.rot(bone(s, "tail"), lambda t: (60 + 10 * S(4 * t), 0, 0))
        c.rot(bone(s, "flap"), lambda t, sx=sx: (0, sx * (40 + 10 * S(4 * t)), 0))
    c.rot("scarf_1", lambda t: (150 + 8 * S(4 * t), 10 * S(2 * t), 0))
    c.rot("scarf_2", lambda t: (20 + 10 * S(4 * t - 1), 0, 0))
    c.rot("spine", lambda t: (8, 0, 0))
    c.rot("head", lambda t: (-12, 0, 4 * S(2 * t)))
    c.scl("mouth_open", lambda t: (2.4, 1.8, 16))
    brows(c, lambda t: (0, 0, 0.02))
    clips.append(c)

    # Land: squash into the knees and spring back (one-shot, 0.42 s).
    c = clip("land", 10)

    def k(t):
        u = t / TAU
        return sm(0.0, 0.18, u) * (1 - sm(0.3, 1.0, u))
    c.loc("hips", lambda t: (0, -0.03 * k(t), -0.11 * k(t)))
    for s, sx in SIDES:
        c.rot(bone(s, "thigh"), lambda t: (46 * k(t), 0, 0))
        c.rot(bone(s, "shin"), lambda t: (-82 * k(t), 0, 0))
        c.rot(bone(s, "foot"), lambda t: (36 * k(t), 0, 0))
        c.rot(bone(s, "upper_arm"), lambda t, sx=sx: (25 * k(t), -sx * 30 * k(t), 0))
        c.rot(bone(s, "forearm"), lambda t: (20 * k(t), 0, 0))
        c.rot(bone(s, "tail"), lambda t: (30 * k(t), 0, 0))
        c.rot(bone(s, "flap"), lambda t, sx=sx: (0, -sx * 25 * k(t), 0))
    c.rot("spine", lambda t: (-18 * k(t), 0, 0))
    c.rot("head", lambda t: (14 * k(t), 0, 0))
    c.rot("scarf_1", lambda t: (35 * k(t), 0, 0))
    clips.append(c)

    # Carrying the basket.
    c = clip("carry_idle", 96)
    breathe(c)
    idle_secondary(c)
    carry_arms(c, bob=1.5)
    c.rot("spine", lambda t: (5, 0, 0))
    c.rot("head", lambda t: (-12 + 2 * S(2 * t), 0, 6 * S(t) ** 3))
    weight_shift(c, 0.012)
    clips.append(c)

    c = clip("carry_walk", 24)
    gait(c, thigh=26, knee=44, arm=0, elbow=0, bob=0.05, lean=3, twist=5, scarf=14, bounce=0.01)
    carry_arms(c, bob=4)
    c.rot("head", lambda t: (-8, 0, 0))
    clips.append(c)

    # Talk: nods, a hand that explains, mouth flapping.
    c = clip("talk", 72)
    breathe(c, 0.8)
    idle_secondary(c)
    c.rot("head", lambda t: (4 * S(4 * t) - 2, 3 * S(t), 9 * S(t) + 3 * S(3 * t)))
    c.rot("chest", lambda t: (0, 0, 5 * S(t)))
    c.rot("upper_arm_R", lambda t: (38 + 18 * S(2 * t), -18 - 10 * S(2 * t), 0))
    c.rot("forearm_R", lambda t: (55 + 15 * S(2 * t + 1) + 6 * S(6 * t), 0, 0))
    c.rot("hand_R", lambda t: (0, 0, -40 + 25 * S(2 * t + 1)))
    c.rot("upper_arm_L", lambda t: (14 + 24 * env(t / TAU, 0.45, 0.85), 10 * env(t / TAU, 0.45, 0.85), 0))
    c.rot("forearm_L", lambda t: (20 + 45 * env(t / TAU, 0.45, 0.85), 0, 0))
    talk_mouth(c)
    brows(c, lambda t: (0, 0, 0.01 * pos(S(2 * t))))
    clips.append(c)

    # Talk 2: both hands open, a shrug in the middle.
    c = clip("talk2", 72)
    breathe(c, 0.8)
    c.rot("head", lambda t: (3 * S(5 * t), -6 * env(t / TAU, 0.4, 0.7), -7 * S(t)))

    def shrug(t):
        return env(t / TAU, 0.4, 0.72, 0.1)
    for s, sx in SIDES:
        c.rot(bone(s, "upper_arm"), lambda t, sx=sx: (28 + 8 * S(2 * t + sx), -sx * (14 + 20 * shrug(t)), 0))
        c.rot(bone(s, "forearm"), lambda t: (62 + 10 * S(2 * t + 1), 0, 0))
        c.rot(bone(s, "hand"), lambda t, sx=sx: (0, 0, sx * (30 + 40 * shrug(t))))
        c.loc(bone(s, "upper_arm"), lambda t: (0, 0, 0.03 * shrug(t)))
    talk_mouth(c, speed=6)
    brows(c, lambda t: (0, 0, 0.016 * shrug(t)))
    clips.append(c)

    # Wave hello.
    c = clip("wave", 24)
    breathe(c)
    c.rot("upper_arm_R", lambda t: (20, -150, 0))
    c.rot("forearm_R", lambda t: (0, 22 * S(2 * t), 0))
    c.rot("hand_R", lambda t: (0, 15 * S(2 * t - 0.6), 0))
    c.rot("head", lambda t: (4, -8, 0))
    c.rot("chest", lambda t: (0, -4, 0))
    c.scl("mouth", lambda t: (1.35, 1, 1.4))
    c.scl("mouth_open", lambda t: (2.4, 1.4, 6))
    brows(c, lambda t: (0, 0, 0.012))
    clips.append(c)

    # Pick something up (one-shot, 0.75 s).
    c = clip("pickup", 18)

    def bend(t):
        u = t / TAU
        return sm(0.0, 0.4, u) * (1 - sm(0.55, 1.0, u))
    c.loc("hips", lambda t: (0, -0.06 * bend(t), -0.16 * bend(t)))
    for s, sx in SIDES:
        c.rot(bone(s, "thigh"), lambda t: (60 * bend(t), 0, 0))
        c.rot(bone(s, "shin"), lambda t: (-95 * bend(t), 0, 0))
        c.rot(bone(s, "foot"), lambda t: (35 * bend(t), 0, 0))
        c.rot(bone(s, "upper_arm"), lambda t, sx=sx: (70 * bend(t), sx * 10 * bend(t), 0))
    c.rot("spine", lambda t: (-28 * bend(t), 0, 0))
    c.rot("chest", lambda t: (-12 * bend(t), 0, 0))
    c.rot("head", lambda t: (-10 * bend(t), 0, 0))
    clips.append(c)

    # Swimming: treading water (upright) and a doggy-paddle stroke (prone).
    c = clip("swim_idle", 48)
    c.loc("root", lambda t: (0, 0, 0.025 * S(2 * t)))
    for s, sx in SIDES:
        ph = 0 if s == "L" else math.pi
        c.rot(bone(s, "thigh"), lambda t, ph=ph: (32 + 26 * S(t + ph), 0, 0))
        c.rot(bone(s, "shin"), lambda t, ph=ph: (-55 - 30 * C(t + ph), 0, 0))
        c.rot(bone(s, "foot"), lambda t: (-30, 0, 0))
        c.rot(bone(s, "upper_arm"), lambda t, sx=sx: (20, -sx * 62, -sx * 28 * S(2 * t)))
        c.rot(bone(s, "forearm"), lambda t, sx=sx: (25 + 10 * S(2 * t), 0, 0))
        c.rot(bone(s, "hand"), lambda t, sx=sx: (0, 0, sx * 35 * C(2 * t)))
        c.rot(bone(s, "tail"), lambda t: (55 + 8 * S(2 * t), 0, 0))
        c.rot(bone(s, "flap"), lambda t, sx=sx: (0, sx * 10, 0))
    c.rot("spine", lambda t: (2 * S(2 * t), 0, 0))
    c.rot("head", lambda t: (6 + 3 * S(2 * t + 1), 0, 8 * S(t)))
    c.rot("scarf_1", lambda t: (-80 + 8 * S(2 * t), 0, 12 * S(t)))
    c.rot("scarf_2", lambda t: (-10 + 10 * S(2 * t - 1), 0, 0))
    c.rot("satchel", lambda t: (-30, 0, 0))
    c.scl("mouth", lambda t: (0.8, 1, 0.8))
    brows(c, lambda t: (0, 0, 0.006))
    clips.append(c)

    c = clip("swim", 30)
    c.loc("hips", lambda t: (0, -0.1, 0.36 + 0.02 * S(2 * t)))
    c.rot("hips", lambda t: (-72, 0, 6 * S(t)))
    c.rot("spine", lambda t: (-4, 0, -4 * S(t)))
    c.rot("chest", lambda t: (6, 0, -5 * S(t)))
    c.rot("head", lambda t: (52, 0, 6 * S(t)))
    for s, sx in SIDES:
        ph = 0 if s == "L" else math.pi
        # Paddle: reach forward-up, pull down and back under the body.
        c.rot(bone(s, "upper_arm"), lambda t, sx=sx, ph=ph: (120 + 45 * S(t + ph), -sx * (14 + 10 * C(t + ph)), 0))
        c.rot(bone(s, "forearm"), lambda t, ph=ph: (35 + 35 * pos(-S(t + ph)), 0, 0))
        c.rot(bone(s, "hand"), lambda t: (-25, 0, 0))
        c.rot(bone(s, "thigh"), lambda t, ph=ph: (-6 + 18 * S(2 * t + ph), 0, 0))
        c.rot(bone(s, "shin"), lambda t, ph=ph: (-22 - 18 * S(2 * t + ph + 1), 0, 0))
        c.rot(bone(s, "foot"), lambda t: (-40, 0, 0))
        c.rot(bone(s, "tail"), lambda t: (-5, 0, 0))
        c.rot(bone(s, "flap"), lambda t, sx=sx: (0, sx * 8 * S(2 * t), 0))
    c.rot("scarf_1", lambda t: (-20 + 6 * S(2 * t), 0, 10 * S(t)))
    c.rot("scarf_2", lambda t: (-10 + 10 * S(2 * t - 1), 0, 0))
    c.rot("satchel", lambda t: (60, 0, 0))
    talk_mouth(c, speed=2, k=0.35)
    clips.append(c)

    # Sitting (bench / hammock edge).
    c = clip("sit", 96)
    breathe(c)
    idle_secondary(c)
    c.loc("hips", lambda t: (0, -0.06, -0.12))
    for s, sx in SIDES:
        c.rot(bone(s, "thigh"), lambda t, sx=sx: (88, -sx * 5, 0))
        c.rot(bone(s, "shin"), lambda t, sx=sx: (-85 + 5 * S(t + sx), 0, 0))
        c.rot(bone(s, "foot"), lambda t: (-3, 0, 0))
        c.rot(bone(s, "upper_arm"), lambda t, sx=sx: (28, sx * 4, 0))
        c.rot(bone(s, "forearm"), lambda t: (38, 0, 0))
        c.rot(bone(s, "tail"), lambda t: (-70, 0, 0))
    c.rot("spine", lambda t: (-4, 0, 0))
    c.rot("head", lambda t: (2 * S(2 * t), 0, 10 * S(t) ** 3))
    clips.append(c)

    # Sleeping on the back, breathing slowly, eyes shut.
    c = clip("sleep", 96)
    c.rot("root", lambda t: (90, 0, 0))
    c.loc("root", lambda t: (0, 0, 0.24))
    c.rot("chest", lambda t: (2.5 * S(t), 0, 0))
    c.rot("head", lambda t: (-8 + 2 * S(t - 0.5), 0, 22))
    for s, sx in SIDES:
        c.rot(bone(s, "upper_arm"), lambda t, sx=sx: (20, -sx * 12, 0))
        c.rot(bone(s, "forearm"), lambda t: (60, 0, 0))
        c.rot(bone(s, "thigh"), lambda t, sx=sx: (8, -sx * 4, 0))
        c.rot(bone(s, "shin"), lambda t: (-10, 0, 0))
        c.rot(bone(s, "tail"), lambda t: (40, 0, 0))
        c.scl(bone(s, "eye"), lambda t: (1.1, 1, 0.08))
    c.rot("scarf_1", lambda t: (60, 0, 0))
    c.scl("mouth", lambda t: (0.6, 1, 0.6))
    c.scl("mouth_open", lambda t: (1.6 + 0.4 * S(t), 1.2, 3 + 2 * S(t)))
    clips.append(c)

    # --- NPC idles ----------------------------------------------------------
    c = clip("idle_look", 144)
    breathe(c)
    weight_shift(c, 0.012)

    def look(t):
        u = t / TAU
        return (3 * S(2 * t) + 6 * env(u, 0.55, 0.75), 4 * env(u, 0.1, 0.35),
                30 * env(u, 0.1, 0.35, 0.07) - 26 * env(u, 0.4, 0.62, 0.07))
    c.rot("head", look)
    c.rot("chest", lambda t: (0, 0, 8 * env(t / TAU, 0.1, 0.35) - 7 * env(t / TAU, 0.4, 0.62)))
    for s, sx in SIDES:
        c.rot(bone(s, "upper_arm"), lambda t, sx=sx: (-6, sx * 4, 0))
        c.rot(bone(s, "forearm"), lambda t: (-6, 0, 0))
    clips.append(c)

    c = clip("idle_hips", 96)
    breathe(c)
    weight_shift(c, 0.02)
    for s, sx in SIDES:
        c.rot(bone(s, "upper_arm"), lambda t, sx=sx: (-12, -sx * 38, 0))
        c.rot(bone(s, "forearm"), lambda t, sx=sx: (8, sx * 112, 0))
        c.rot(bone(s, "hand"), lambda t, sx=sx: (0, sx * 20, 0))
    c.rot("head", lambda t: (4 + 2 * S(2 * t), 5 * S(t), 10 * S(t) ** 3))
    c.rot("chest", lambda t: (4, 0, 0))
    clips.append(c)

    c = clip("idle_crossed", 96)
    breathe(c)
    weight_shift(c, 0.015)
    for s, sx in SIDES:
        c.rot(bone(s, "upper_arm"), lambda t, sx=sx: (34, sx * 8, 0))
        c.rot(bone(s, "forearm"), lambda t, sx=sx: (88, 0, sx * 62))
        c.rot(bone(s, "hand"), lambda t: (0, 0, 0))
    c.loc("upper_arm_L", lambda t: (0, 0.02, 0))
    c.loc("upper_arm_R", lambda t: (0, 0.0, 0))
    c.rot("head", lambda t: (6 + 2 * S(2 * t), -6, 8 * S(t)))
    c.rot("spine", lambda t: (3, 0, 0))
    clips.append(c)

    # Tending a task: hammering / scrubbing at something at waist height.
    c = clip("idle_tend", 48)
    breathe(c, 0.6)
    c.loc("hips", lambda t: (0, -0.02, -0.03))
    for s in ("L", "R"):
        c.rot(bone(s, "thigh"), lambda t: (14, 0, 0))
        c.rot(bone(s, "shin"), lambda t: (-22, 0, 0))
        c.rot(bone(s, "foot"), lambda t: (8, 0, 0))

    def hit(t):
        # quick down-stroke, slow lift
        ph = (t / TAU * 2) % 1.0
        return 1 - sm(0.0, 0.7, ph) if ph < 0.7 else sm(0.7, 1.0, ph)
    c.rot("spine", lambda t: (-12, 0, 6))
    c.rot("chest", lambda t: (-10 + 3 * hit(t), 0, 6))
    c.rot("head", lambda t: (-22 + 2 * hit(t), 0, -6))
    c.rot("upper_arm_R", lambda t: (35 + 45 * (1 - hit(t)), -10, 0))
    c.rot("forearm_R", lambda t: (60 + 40 * (1 - hit(t)), 0, 0))
    c.rot("hand_R", lambda t: (30 * hit(t), 0, -60))
    c.rot("upper_arm_L", lambda t: (48, 12, 0))
    c.rot("forearm_L", lambda t: (52, 0, 0))
    c.rot("hand_L", lambda t: (0, 0, 70))
    c.scl("mouth", lambda t: (0.7, 1, 1))
    brows(c, lambda t: (0, 0, -0.006))
    clips.append(c)

    if not npc:
        return clips
    return [c for c in clips if c.name not in ("jump_up", "fall", "land", "sprint", "swim", "swim_idle", "carry_idle", "carry_walk")]
