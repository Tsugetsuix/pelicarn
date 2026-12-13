# Creature art

Every creature model in `game/assets/creatures/<id>/<id>.glb` is built by a
Python script in `creatures/<id>.py`, using Blender's Python module (`bpy`).
They are original models made for Pelicarn, not downloaded, so there are no
outside licences to track. (If a downloaded model is ever used, note its
source and licence in `game/assets/creatures/LICENSES.md`.)

Style: bright, chunky, rounded shapes, flat colours, big glossy eyes.
Parts hang from "pivot" empties and animations move those pivots, so there is
no skinning and every model stays small.

Every model has the animations `idle`, `walk` and `sleep` (2-second loops),
plus `fly` for birds and other fliers, and a node named `Bandage` the game
hides once the creature has healed. `clips.py` then adds the behaviour clips
the loose-creature AI (`creature_brain.gd`) plays: `hide` and `eat` for every
creature, `hop` for hop / fly style species (hopper and night families) and
`swim` for swim style species. Its family lists copy
`game/scripts/data/creature_families.gd`; keep them in step (a new creature
also needs an entry in `PLAN`, its body plan). Feet rest at height 0 and the creature
faces -Z in Godot.

## Rebuild a model (cloud container or any PC with Python 3.13)

    pip install bpy                     # Blender as a Python module
    python tools/creature_art/build.py puffin hedgehog   # or: all

Then open the Godot project (or run `godot --headless --path game --import`)
so Godot picks up the new `.glb` files.

## Look at a model

    xvfb-run -a godot --path game --resolution 600x450 \
        --script res://tests/creature_preview.gd -- puffin sleep 200

saves `/tmp/shots/puffin_sleep.png`; `tests/creature_closeup.gd` does the
same for a creature placed in the real game world.

## How the game uses them

`game/scenes/props/injured_<id>.tscn` instances the model under `Animal/Model`.
`scripts/creatures/creature.gd` plays `sleep` during the species' sleeping
hours (from its bedtime need, see `SLEEP_HOURS`), `idle` otherwise, `walk`
when it is ready for release, and `fly` (or `walk` for walkers) when released.

## Fewer draw calls on export

Before export, `kit.merge_parts()` joins the meshes that hang from the same
pivot and share a material (spines, toes, feathers) into one mesh. The look
and the animations don't change (pivots stay; see-through parts stay apart),
but each creature costs about half the draw calls (average 43 -> 24). The build
prints "merged N meshes into M". Set `CREATURE_NO_MERGE=1` to skip it, e.g. to
render a before/after comparison. `tests/asset_check.gd` checks the budgets.

## Check all models

    godot --headless --path game --script res://tests/creature_models_check.gd

loads every model and checks for `idle`, `walk`, `sleep` and `Bandage`;
`tests/creature_clips_check.gd` checks the behaviour clips per style, and
`tests/creature_clips_sheet.gd` (with `xvfb-run -a`) draws a pose sheet of them.
All 56 catalogue creatures have a model; only puffin and hedgehog are in the
game so far (the others need a species entry and an injured_<id>.tscn scene,
copying injured_puffin.tscn).
