"""Build the Pelicarn people in the grounded, friendly style (art round 5).

    /opt/tools/venv/bin/python -I tools/art/characters/build.py [player] [npc]

player -> game/assets/characters/player/player.glb
          Body + Look0_Hat..Look3_Hat (Aviator, Bobble, Explorer, Headscarf); same
          32 bones, clips and material names as before (+ `nose`, eye parts).
npc    -> game/assets/characters/npc/npc.glb
          Body + Head_* faces + Hair_* / Hat_* / extras, see npcs_grounded.py and
          game/scripts/art/npc_look.gd.

Modelled with signed-distance shapes (sdf.py, head.py, grounded.py, gear.py,
npcs_grounded.py), rigged with rig.py, animated with clips.py (hip/root offsets
retargeted to the longer legs, see LEG_SCALE), finished by finish.py (vertex
paint, baked AO, box UVs). Preview single parts quickly with preview.py.
Set CHAR_OUT to write somewhere else.
"""
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.append(os.path.join(HERE, "..", "..", "creature_art"))

import clips  # noqa: E402
import grounded  # noqa: E402
import rig  # noqa: E402

GAME = os.environ.get("CHAR_OUT") or os.path.join(HERE, "..", "..", "..", "game", "assets", "characters")
# The clips were authored for hips at 0.56 m; these legs put them at 0.93 m.
LEG_SCALE = grounded.HIP_Z / 0.56


def _retarget(cl):
    for c in cl:
        for b in ("hips", "root"):
            tr = c.tracks.get(b, [])
            new = []
            for kind, fn in tr:
                if kind == "loc":
                    new.append((kind, (lambda f: (lambda t: tuple(v * LEG_SCALE for v in f(t))))(fn)))
                else:
                    new.append((kind, fn))
            c.tracks[b] = new
    return cl


def model(cid):
    """Model the parts of `cid` (no rig). Returns True for NPC clips."""
    import gear
    if cid == "player":
        p = grounded.palette(False)
        gear.player_body(p)
        gear.look0_hat(p)
        gear.look1_hat(p)
        gear.look2_hat(p)
        gear.look3_hat(p)
        return False
    import npcs_grounded
    # The NPC file holds every variant (4 faces, 8 hair styles, 6 hats, 15 extras)
    # and one NPC shows about a third of it, so its parts get a smaller share.
    grounded.TRI_SCALE = float(os.environ.get("CHAR_TRI_SCALE_NPC", "0.34"))
    p = grounded.palette(True)
    npcs_grounded.build(p)
    return True


def build(cid):
    import finish
    rig.reset()
    grounded.PAINT.clear()
    grounded.COUNTS.clear()
    t = time.time()
    npc = model(cid)
    out = os.path.join(GAME, cid, cid + ".glb")
    top = sorted(grounded.COUNTS.items(), key=lambda kv: -kv[1])
    print("parts", sum(grounded.COUNTS.values()), top)
    print("modelled", cid, "in %.1fs" % (time.time() - t))
    finish.paint_parts(grounded.PAINT)
    grounded.grow_all()
    r = rig.Rig(grounded.skeleton())
    groups = r.bind()
    finish.apply_ao(groups)
    print("tris", {k: finish.tri_count([o]) for k, o in groups.items()})
    rig.bake_all(r, _retarget(clips.make_clips(npc)))
    os.makedirs(os.path.dirname(out), exist_ok=True)
    finish.export(out)
    print("built", cid, out, "in %.1fs" % (time.time() - t))


def preview_parts(what):
    """For preview.py: model some parts. Returns (target, distance, lens)."""
    import gear
    p = grounded.palette(what.startswith("npc"))
    if what == "face":
        grounded.face(p, **gear.PLAYER_FACE)
        gear.look0_hat(p, G="Body")
        return (0, 0, 1.6), 0.75, 85
    if what.startswith("look"):
        grounded.face(p, **gear.PLAYER_FACE)
        getattr(gear, what + "_hat")(p, G="Body")
        return (0, 0, 1.62), 0.85, 85
    if what == "player":
        gear.player_body(p)
        gear.look0_hat(p, G="Body")
        return (0, 0, 0.95), 4.2, 50
    import npcs_grounded
    return npcs_grounded.preview(p, what)


if __name__ == "__main__":
    for cid in sys.argv[1:] or ["player", "npc"]:
        build(cid)
