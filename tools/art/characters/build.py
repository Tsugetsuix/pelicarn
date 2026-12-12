"""Build the Pelicarn character models (player rescuer + generic NPC).

    /opt/tools/venv/bin/python tools/art/characters/build.py [player] [npc]

Writes game/assets/characters/<id>/<id>.glb (set CHAR_OUT to change the folder).
Uses the rigid-part helpers in tools/creature_art/kit.py: every body part hangs
from a pivot empty and animations rotate the pivots (no skinning).

Conventions: 1 unit = 1 m, feet on z = 0, faces +Y in Blender (= -Z in Godot).
Player animations: idle, walk, run, carry_idle, carry, talk, jump.
NPC animations: idle, talk, walk.

The NPC model holds every variation at once; game/scripts/art/npc_look.gd picks
one hair style / hat / extras per person and tints the materials named
npc_coat, npc_hat, npc_skin, npc_hair.
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "creature_art"))
import kit  # noqa: E402
from kit import *  # noqa: E402,F401

OUT = os.environ.get("CHAR_OUT") or os.path.join(HERE, "..", "..", "..", "game", "assets", "characters")

S = math.sin


def _palette(npc):
    p = {}
    p["skin"] = mat("npc_skin" if npc else "skin", hexc("#f2c29b"), rough=0.75)
    p["cheek"] = mat("cheek", hexc("#f08f80"), rough=0.8)
    p["mouth"] = mat("mouth", hexc("#5a2a26"), rough=0.6)
    p["hair"] = mat("npc_hair" if npc else "hair", hexc("#7a4426"), rough=0.7)
    p["coat"] = mat("npc_coat" if npc else "coat", hexc("#1f7480") if not npc else hexc("#4d6799"), rough=0.75)
    p["coat_dark"] = mat("coat_trim", hexc("#2a2430"), rough=0.7)
    p["shirt"] = mat("shirt", hexc("#f3e6c8"), rough=0.85)
    p["trousers"] = mat("trousers", hexc("#5b4a3c"), rough=0.8)
    p["boot"] = mat("boot", hexc("#4a2d1c"), rough=0.55)
    p["sole"] = mat("sole", hexc("#2a1d14"), rough=0.8)
    p["leather"] = mat("leather", hexc("#9a5a2c"), rough=0.6)
    p["brass"] = mat("brass", hexc("#e0a83a"), rough=0.3, metal=0.85)
    p["glass"] = mat("goggle_glass", hexc("#6fd6e4"), rough=0.1, metal=0.2, emit=0.15)
    p["scarf"] = mat("scarf", hexc("#d8432f"), rough=0.85)
    p["scarf2"] = mat("scarf_stripe", hexc("#f4d35e"), rough=0.85)
    p["hat"] = mat("npc_hat", hexc("#8a5a3a"), rough=0.7) if npc else mat("cap", hexc("#8a4f2c"), rough=0.65)
    p["fur"] = mat("fleece", hexc("#f6ead2"), rough=0.95)
    return p


def _body(p, npc):
    """Shared chunky body. Returns dict of pivots."""
    root = pivot("Root")
    hips = pivot("Hips", (0, 0, 0.56), root)
    body = pivot("Body", (0, 0, 0), hips)
    # Torso: a soft pear shape.
    blob("torso", p["coat"], body, loc=(0, 0, 0.27), size=(0.27, 0.22, 0.3), segs=20)
    blob("shirt_front", p["shirt"], body, loc=(0, 0.13, 0.38), size=(0.12, 0.1, 0.16), segs=14)
    # Coat buttons.
    for i, z in enumerate((0.3, 0.2, 0.1)):
        blob("button_%d" % i, p["brass"], body, loc=(0.06, 0.205, z), size=(0.022, 0.014, 0.022), segs=8)
    torus("belt", p["leather"], body, loc=(0, 0, 0.06), major=0.25, minor=0.03, scale=(1.0, 0.84, 1.0))
    box("buckle", p["brass"], body, loc=(0, 0.215, 0.06), size=(0.05, 0.015, 0.035), bevel=0.2)
    if npc:
        # Long coat skirt down to the knees.
        cone("coat_skirt", p["coat"], body, loc=(0, -0.01, -0.3), r1=0.3, r2=0.24, depth=0.36, verts=16, scale=(1, 0.86, 1))
        cyl("coat_hem", p["coat_dark"], body, loc=(0, -0.01, -0.31), r=0.305, depth=0.035, verts=16, scale=(1, 0.87, 1))
    else:
        cone("jacket_hem", p["coat"], body, loc=(0, 0, -0.1), r1=0.27, r2=0.25, depth=0.12, verts=16, scale=(1, 0.86, 1))

    neck = pivot("Neck", (0, 0, 0.52), body)
    head = pivot("Head", (0, 0, 0.06), neck)
    blob("head", p["skin"], head, loc=(0, 0, 0.22), size=(0.27, 0.25, 0.26), segs=20)
    for side, sx in SIDES:
        blob("ear_" + side, p["skin"], head, loc=(0.262 * sx, -0.01, 0.2), size=(0.04, 0.05, 0.06), segs=10)
    eyes = []
    for side, sx in SIDES:
        eyes.append(eye("Eye_" + side, head, (0.095 * sx, 0.225, 0.22), r=0.045, look=(0.25 * sx, 1, 0.1)))
        blob("cheek_" + side, p["cheek"], head, loc=(0.16 * sx, 0.19, 0.14), size=(0.05, 0.02, 0.035), segs=10)
        # Eyebrows.
        box("brow_" + side, p["hair"], head, loc=(0.095 * sx, 0.235, 0.29), size=(0.04, 0.012, 0.012), rot=(0, -12 * sx, 0), bevel=0.4)
    blob("nose", p["skin"], head, loc=(0, 0.255, 0.17), size=(0.035, 0.03, 0.03), segs=10)
    mouth = pivot("Mouth", (0, 0.236, 0.105), head)
    blob("mouth", p["mouth"], mouth, size=(0.04, 0.012, 0.018), segs=10)

    arms = []
    for side, sx in SIDES:
        a = pivot("Arm_" + side, (0.27 * sx, 0, 0.44), body, rot=(0, -10 * sx, 0))
        blob("shoulder_" + side, p["coat"], a, loc=(0, 0, -0.02), size=(0.085, 0.085, 0.085), segs=12)
        cyl("sleeve_" + side, p["coat"], a, loc=(0, 0, -0.33), r=0.07, depth=0.32, verts=12)
        torus("cuff_" + side, p["coat_dark"] if npc else p["leather"], a, loc=(0, 0, -0.31), major=0.07, minor=0.02)
        hand = pivot("Hand_" + side, (0, 0, -0.37), a)
        blob("hand_" + side, p["skin"] if npc else p["leather"], hand, size=(0.07, 0.065, 0.075), segs=12)
        blob("thumb_" + side, p["skin"] if npc else p["leather"], hand, loc=(-0.035 * sx, 0.045, 0.01), size=(0.025, 0.025, 0.035), segs=8)
        arms.append(a)

    legs = []
    for side, sx in SIDES:
        l = pivot("Leg_" + side, (0.12 * sx, 0, 0), hips)
        cyl("leg_" + side, p["trousers"], l, loc=(0, 0, -0.44), r=0.085, depth=0.44, verts=12)
        cyl("boot_" + side, p["boot"], l, loc=(0, 0.0, -0.5), r=0.095, depth=0.2, verts=12)
        torus("boot_cuff_" + side, p["boot"], l, loc=(0, 0, -0.3), major=0.095, minor=0.025)
        box("toe_" + side, p["boot"], l, loc=(0, 0.075, -0.49), size=(0.09, 0.12, 0.065), bevel=0.6)
        box("sole_" + side, p["sole"], l, loc=(0, 0.04, -0.548), size=(0.1, 0.16, 0.014), bevel=0.4)
        legs.append(l)
    return dict(root=root, hips=hips, body=body, neck=neck, head=head, mouth=mouth, eyes=eyes, arms=arms, legs=legs)


def _player_gear(p, r):
    head, body = r["head"], r["body"]
    # Aviator cap with fleece trim and ear flaps.
    blob("cap", p["hat"], head, loc=(0, -0.03, 0.36), size=(0.285, 0.285, 0.19), segs=20)
    torus("cap_trim", p["fur"], head, loc=(0, -0.01, 0.335), major=0.268, minor=0.024, rot=(-5, 0, 0), scale=(1, 1.02, 1))
    for side, sx in SIDES:
        flap = pivot("Flap_" + side, (0.255 * sx, -0.02, 0.27), head)
        blob("flap_" + side, p["hat"], flap, loc=(0.01 * sx, 0, -0.09), size=(0.05, 0.1, 0.12), segs=12)
        blob("flap_fur_" + side, p["fur"], flap, loc=(0.0, 0, -0.18), size=(0.045, 0.08, 0.035), segs=10)
    blob("hair_back", p["hair"], head, loc=(0, -0.1, 0.19), size=(0.255, 0.19, 0.17), segs=16)
    # Hair fringe peeking out.
    for i, (x, rz) in enumerate(((-0.12, 20), (-0.04, 0), (0.06, -15))):
        cone("fringe_%d" % i, p["hair"], head, loc=(x, 0.215, 0.34), r1=0.055, depth=0.08, rot=(165, rz, 0), verts=8)
    # Goggles pushed up on the cap.
    g = pivot("Goggles", (0, 0.19, 0.44), head, rot=(-35, 0, 0))
    for side, sx in SIDES:
        torus("goggle_rim_" + side, p["brass"], g, loc=(0.085 * sx, 0.03, 0), major=0.065, minor=0.022, rot=(90, 0, 0))
        blob("goggle_lens_" + side, p["glass"], g, loc=(0.085 * sx, 0.035, 0), size=(0.055, 0.02, 0.055), segs=12)
    box("goggle_bridge", p["brass"], g, loc=(0, 0.03, 0), size=(0.03, 0.015, 0.015), bevel=0.3)
    # Scarf with a flapping tail.
    torus("scarf", p["scarf"], r["neck"], loc=(0, 0, 0.0), major=0.17, minor=0.07, scale=(1, 0.95, 0.9))
    torus("scarf_stripe", p["scarf2"], r["neck"], loc=(0, 0, 0.0), major=0.17, minor=0.073, scale=(1, 0.95, 0.25))
    tail = pivot("ScarfTail", (-0.1, -0.15, -0.02), r["neck"], rot=(15, 0, 10))
    box("scarf_tail", p["scarf"], tail, loc=(0, -0.02, -0.16), size=(0.06, 0.025, 0.16), bevel=0.5)
    box("scarf_tail_stripe", p["scarf2"], tail, loc=(0, -0.02, -0.25), size=(0.062, 0.027, 0.03), bevel=0.4)
    # Satchel strap (right shoulder to left hip) and bag.
    torus("satchel_strap", p["leather"], body, loc=(0, 0, 0.27), major=0.29, minor=0.022, rot=(0, 42, 0), scale=(1, 0.82, 1))
    bag = pivot("Satchel", (-0.27, 0.02, 0.06), body, rot=(0, 0, -8))
    box("satchel", p["leather"], bag, loc=(-0.04, 0, 0), size=(0.06, 0.15, 0.12), bevel=0.4)
    box("satchel_flap", mat("satchel_flap", hexc("#7a4220"), rough=0.6), bag, loc=(-0.1, 0, 0.05), size=(0.012, 0.15, 0.08), bevel=0.4)
    blob("satchel_clasp", p["brass"], bag, loc=(-0.11, 0, 0.0), size=(0.012, 0.025, 0.02), segs=8)
    # Little brass pocket watch chain on the belt.
    torus("watch_chain", p["brass"], body, loc=(0.14, 0.18, 0.04), major=0.05, minor=0.008, rot=(90, 0, 20))
    return tail


def _npc_gear(p, r):
    head, body = r["head"], r["body"]
    hair = p["hair"]
    # Hair styles: each a pivot npc_look.gd turns on or off.
    h0 = pivot("Hair_0", (0, 0, 0), head)  # short neat
    blob("hair0_top", hair, h0, loc=(0, -0.03, 0.31), size=(0.275, 0.27, 0.19), segs=16)
    blob("hair0_back", hair, h0, loc=(0, -0.08, 0.2), size=(0.265, 0.2, 0.2), segs=16)
    cone("hair0_quiff", hair, h0, loc=(0.03, 0.17, 0.4), r1=0.08, depth=0.12, rot=(-60, 0, -10), verts=8)
    h1 = pivot("Hair_1", (0, 0, 0), head)  # bun
    blob("hair1_top", hair, h1, loc=(0, -0.03, 0.3), size=(0.28, 0.275, 0.2), segs=16)
    blob("hair1_back", hair, h1, loc=(0, -0.09, 0.2), size=(0.265, 0.2, 0.2), segs=16)
    blob("hair1_bun", hair, h1, loc=(0, -0.2, 0.42), size=(0.1, 0.1, 0.1), segs=12)
    h2 = pivot("Hair_2", (0, 0, 0), head)  # long braid
    blob("hair2_top", hair, h2, loc=(0, -0.03, 0.31), size=(0.28, 0.27, 0.19), segs=16)
    blob("hair2_back", hair, h2, loc=(0, -0.1, 0.13), size=(0.27, 0.2, 0.25), segs=16)
    for i in range(3):
        blob("hair2_braid_%d" % i, hair, h2, loc=(0, -0.24 - 0.01 * i, 0.02 - 0.09 * i), size=(0.055, 0.055, 0.06), segs=10)
    h3 = pivot("Hair_3", (0, 0, 0), head)  # bald with tufts
    for side, sx in SIDES:
        blob("hair3_tuft_" + side, hair, h3, loc=(0.22 * sx, -0.06, 0.24), size=(0.07, 0.12, 0.09), segs=12)
    blob("hair3_back", hair, h3, loc=(0, -0.17, 0.2), size=(0.17, 0.1, 0.1), segs=12)

    # Hats (tinted by hat_color): wide brim and a peaked cap.
    hb = pivot("Hat_Brim", (0, 0, 0), head)
    cyl("hatb_brim", p["hat"], hb, loc=(0, -0.01, 0.37), r=0.42, depth=0.035, verts=20)
    cone("hatb_crown", p["hat"], hb, loc=(0, -0.01, 0.37), r1=0.25, r2=0.21, depth=0.2, verts=16)
    torus("hatb_band", p["coat_dark"], hb, loc=(0, -0.01, 0.42), major=0.235, minor=0.025)
    hc = pivot("Hat_Cap", (0, 0, 0), head)
    blob("hatc_dome", p["hat"], hc, loc=(0, -0.02, 0.34), size=(0.29, 0.29, 0.18), segs=16)
    blob("hatc_peak", p["hat"], hc, loc=(0, 0.24, 0.36), size=(0.2, 0.12, 0.025), rot=(-12, 0, 0), segs=14)
    blob("hatc_button", p["brass"], hc, loc=(0, -0.02, 0.52), size=(0.035, 0.035, 0.02), segs=8)

    # Extras.
    ap = pivot("Apron", (0, 0, 0), body)
    apm = mat("apron", hexc("#efe4cc"), rough=0.9)
    box("apron", apm, ap, loc=(0, 0.215, -0.11), size=(0.17, 0.02, 0.2), rot=(-9, 0, 0), bevel=0.25)
    box("apron_bib", apm, ap, loc=(0, 0.2, 0.2), size=(0.11, 0.02, 0.13), rot=(10, 0, 0), bevel=0.25)
    box("apron_pocket", mat("apron_pocket", hexc("#d9c9a8"), rough=0.9), ap, loc=(0, 0.24, -0.16), size=(0.09, 0.012, 0.05), rot=(-9, 0, 0), bevel=0.3)
    br = pivot("Beard", (0, 0, 0), head)
    blob("beard", hair, br, loc=(0, 0.16, 0.06), size=(0.2, 0.12, 0.13), segs=14)
    blob("moustache", hair, br, loc=(0, 0.245, 0.13), size=(0.09, 0.03, 0.03), segs=10)
    gl = pivot("Glasses", (0, 0.27, 0.22), head)
    for side, sx in SIDES:
        torus("glass_rim_" + side, p["brass"], gl, loc=(0.095 * sx, 0, 0), major=0.055, minor=0.01, rot=(90, 0, 0))
        cyl("glass_arm_" + side, p["brass"], gl, loc=(0.15 * sx, -0.01, 0), r=0.008, depth=0.2, rot=(90, 0, 0), verts=6)
    box("glass_bridge", p["brass"], gl, loc=(0, 0, 0), size=(0.04, 0.008, 0.008), bevel=0.3)
    # Neckerchief so even plain NPCs have a colour accent.
    torus("collar", p["coat_dark"], r["neck"], loc=(0, 0, 0.0), major=0.16, minor=0.05, scale=(1, 0.95, 0.8))


def _anims(r, extra_player=True, scarf=None):
    body, head, hips, neck = r["body"], r["head"], r["hips"], r["neck"]
    al, ar = r["arms"]
    ll, lr = r["legs"]
    eyes = r["eyes"]
    mouth = r["mouth"]
    clips = []

    def blink(a, at=4.2):
        for e in eyes:
            a.scl(e, lambda t: (1, 1, 0.12 if abs(t - at) < 0.22 else 1))

    idle = Anim("idle")
    idle.scl(body, lambda t: (1 + 0.015 * S(t), 1 + 0.015 * S(t), 1 + 0.02 * S(t)))
    idle.rot(head, lambda t: (3 * S(t * 2), 0, 12 * S(t) ** 3))
    idle.rot(al, lambda t: (3 * S(t), -3 * S(t), 0))
    idle.rot(ar, lambda t: (3 * S(t), 3 * S(t), 0))
    blink(idle)
    if scarf:
        idle.rot(scarf, lambda t: (6 * S(t * 2), 0, 4 * S(t)))
    clips.append(idle)

    walk = Anim("walk")
    walk.loc(hips, lambda t: (0, 0, 0.035 * abs(S(t * 2))))
    walk.rot(body, lambda t: (4, 0, 7 * S(t * 2)))
    walk.rot(head, lambda t: (-3 + 3 * S(t * 4), 0, -5 * S(t * 2)))
    walk.rot(ll, lambda t: (32 * S(t * 2), 0, 0))
    walk.rot(lr, lambda t: (-32 * S(t * 2), 0, 0))
    walk.rot(al, lambda t: (-30 * S(t * 2), 0, 0))
    walk.rot(ar, lambda t: (30 * S(t * 2), 0, 0))
    blink(walk, 2.0)
    if scarf:
        walk.rot(scarf, lambda t: (25 + 10 * S(t * 4), 0, 6 * S(t * 2)))
    clips.append(walk)

    talk = Anim("talk")
    talk.rot(head, lambda t: (5 * S(t * 4), 0, 10 * S(t)))
    talk.rot(body, lambda t: (0, 0, 4 * S(t)))
    talk.scl(mouth, lambda t: (1, 1, 1 + 1.4 * max(0.0, S(t * 6))))
    talk.rot(ar, lambda t: (50 + 20 * S(t * 2), 30 + 15 * S(t * 2), 0))
    talk.rot(al, lambda t: (15 + 35 * max(0.0, S(t + 1.0)), -10 - 25 * max(0.0, S(t + 1.0)), 0))
    blink(talk, 3.1)
    clips.append(talk)

    if extra_player:
        run = Anim("run")
        run.loc(hips, lambda t: (0, 0, 0.06 * abs(S(t * 2))))
        run.rot(body, lambda t: (14, 0, 9 * S(t * 2)))
        run.rot(head, lambda t: (-10 + 4 * S(t * 4), 0, -6 * S(t * 2)))
        run.rot(ll, lambda t: (52 * S(t * 2), 0, 0))
        run.rot(lr, lambda t: (-52 * S(t * 2), 0, 0))
        run.rot(al, lambda t: (-55 * S(t * 2), 0, 8))
        run.rot(ar, lambda t: (55 * S(t * 2), 0, -8))
        if scarf:
            run.rot(scarf, lambda t: (70 + 12 * S(t * 6), 0, 8 * S(t * 2)))
        clips.append(run)

        hold = lambda t: (78, 0, 0)  # noqa: E731
        for name, moving in (("carry_idle", False), ("carry", True)):
            c = Anim(name)
            c.rot(al, lambda t: (78 + (4 * S(t * 4) if moving else 2 * S(t)), 0, -14))
            c.rot(ar, lambda t: (78 + (4 * S(t * 4) if moving else 2 * S(t)), 0, 14))
            if moving:
                c.loc(hips, lambda t: (0, 0, 0.03 * abs(S(t * 2))))
                c.rot(body, lambda t: (-4, 0, 4 * S(t * 2)))
                c.rot(ll, lambda t: (28 * S(t * 2), 0, 0))
                c.rot(lr, lambda t: (-28 * S(t * 2), 0, 0))
                if scarf:
                    c.rot(scarf, lambda t: (25 + 10 * S(t * 4), 0, 0))
            else:
                c.scl(body, lambda t: (1, 1, 1 + 0.015 * S(t)))
                c.rot(body, lambda t: (-4, 0, 0))
                c.rot(head, lambda t: (8 + 2 * S(t * 2), 0, 0))
            blink(c)
            clips.append(c)
        del hold

        jump = Anim("jump")
        jump.rot(ll, lambda t: (40, 0, 0))
        jump.rot(lr, lambda t: (-15, 0, 0))
        jump.loc(ll, lambda t: (0, 0, 0.08))
        jump.rot(al, lambda t: (-15, -60 + 6 * S(t * 4), 0))
        jump.rot(ar, lambda t: (-15, 60 - 6 * S(t * 4), 0))
        jump.rot(head, lambda t: (-8, 0, 0))
        jump.scl(mouth, lambda t: (0.8, 1, 2.2))
        if scarf:
            jump.rot(scarf, lambda t: (-40 + 8 * S(t * 4), 0, 0))
        clips.append(jump)
    animate(clips)


def build_player():
    p = _palette(False)
    r = _body(p, False)
    tail = _player_gear(p, r)
    _anims(r, True, tail)


def build_npc():
    p = _palette(True)
    r = _body(p, True)
    _npc_gear(p, r)
    _anims(r, False)


BUILDERS = {"player": build_player, "npc": build_npc}


def main(ids):
    for cid in ids or list(BUILDERS):
        kit.reset()
        BUILDERS[cid]()
        d = os.path.join(OUT, cid)
        os.makedirs(d, exist_ok=True)
        kit.export(os.path.join(d, cid + ".glb"))
        print("built", cid)


if __name__ == "__main__":
    main(sys.argv[1:])
