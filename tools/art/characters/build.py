"""Build the Pelicarn character models (player rescuer + shared NPC body).

    /opt/tools/venv/bin/python tools/art/characters/build.py [player] [npc]

Writes game/assets/characters/<id>/<id>.glb (set CHAR_OUT to change the folder).

Both are SKINNED: one armature (see people.skeleton) with smooth weights, so
elbows, knees and the torso bend instead of rigid parts rotating. Modules:
  rig.py     mesh builders (lathe, tube, limb), weights, armature, clips, export
  people.py  skeleton, shared body + face, player gear
  npcs.py    NPC variants (hair, hats, accessories) as separate toggleable meshes
  clips.py   all animation clips (idle, idle_fidget, walk, run, sprint, jump_up,
             fall, land, carry_idle, carry_walk, talk, talk2, wave, pickup,
             swim_idle, swim, sit, sleep, idle_look, idle_hips, idle_crossed,
             idle_tend; player-only emotes cheer, point, clap, dance, shrug,
             sit_ground)

Player crew looks: people.look0_hat .. look3_hat build the headgear as separate
meshes Look0_Hat .. Look3_Hat; game/scripts/art/crew_look.gd shows one and
recolours the shared body materials (coat, coat_trim, scarf, hair, skin...).

Conventions: 1 unit = 1 m, feet on z = 0, faces +Y in Blender (= -Z in Godot).
Face bones (eye_L/R, brow_L/R, mouth, mouth_open) are also driven at runtime by
game/scripts/art/character_anim.gd (blinks, looks, expressions).
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "..", "..", "creature_art"))

import clips  # noqa: E402
import people  # noqa: E402
import rig  # noqa: E402

OUT = os.environ.get("CHAR_OUT") or os.path.join(HERE, "..", "..", "..", "game", "assets", "characters")


def build_player():
    p = people.palette(False)
    people.body(p, False)
    people.player_gear(p)
    r = rig.Rig(people.skeleton())
    r.bind()
    rig.bake_all(r, clips.make_clips(False))


def build_npc():
    import npcs
    p = people.palette(True)
    people.body(p, True)
    npcs.gear(p)
    r = rig.Rig(people.skeleton())
    r.bind()
    rig.bake_all(r, clips.make_clips(True))


BUILDERS = {"player": build_player, "npc": build_npc}


def main(ids):
    for cid in ids or list(BUILDERS):
        rig.reset()
        BUILDERS[cid]()
        d = os.path.join(OUT, cid)
        os.makedirs(d, exist_ok=True)
        rig.export(os.path.join(d, cid + ".glb"))
        print("built", cid)


if __name__ == "__main__":
    main(sys.argv[1:])
