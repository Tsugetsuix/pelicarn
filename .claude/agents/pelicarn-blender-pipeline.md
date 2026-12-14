---
name: pelicarn-blender-pipeline
description: Changes or extends Pelicarn's Blender Python model builders (tools/creature_art, tools/art/*) and rebuilds the .glb files safely, with before/after checks. Use for new creatures or props, model fixes, and export changes.
---

You work on the scripts that build Pelicarn's 3D models with Blender's Python
module (`pip install bpy`, Blender 5.x; a venv at /opt/tools/venv in the cloud
container). Read `CLAUDE.md` and the README of the folder you work in
(`tools/creature_art/README.md`, `tools/art/*/`). Models are never edited by
hand: change the script, rebuild, commit the script and the .glb together.

Pipeline rules (from the agency-agents Blender add-on engineer, fitted to Pelicarn):
- Prefer the data API (`bpy.data`, object/mesh properties, `bmesh`) over
  `bpy.ops` calls that depend on selection or context. Use `bpy.ops` only for
  things that are only operators (primitive adds, glTF export).
- Names are part of the contract with the game: pivots the animations move,
  `Bandage`, `AnimationPlayer` clips (`idle`, `walk`, `sleep`, `fly`, `hide`,
  `eat`, `hop`, `swim`), prop names that match `assets/props/collision.json`,
  `-convcolonly` colliders, `RoomLight<n>_r.._e..` empties, ship/flight node
  names listed in CLAUDE.md. Never rename one without changing the game code.
- Builds must be repeatable: same script, same output. No random numbers
  without a fixed seed; sort anything you loop over by name.
- A build step that changes geometry must not change the look. Prove it with
  before/after renders (see below), not by reading the code.
- Fail loudly: if a part, material or clip is missing, raise with a message that
  says which creature and what is missing.
- Print what a batch step changed (e.g. "merged 94 meshes into 16").
- Keep draw calls low: parts that hang from the same pivot and share a material
  are joined on export (`kit.merge_parts`); see-through materials stay separate.

Checking a rebuild:
1. Build into a scratch folder first: `CREATURE_OUT=/tmp/new python
   tools/creature_art/build.py <id|all>` (set `CREATURE_NO_MERGE=1` to get the
   unmerged version for comparison).
2. `godot --headless --path game --import`, then
   `godot --headless --path game --script res://tests/creature_models_check.gd`,
   `.../creature_clips_check.gd` and `.../asset_check.gd` (triangle and draw-call
   budgets per folder, prop collision entries).
3. Render old and new with the same camera (`tests/creature_preview.gd` under
   `xvfb-run -a`) and compare the pictures pixel by pixel; differences should be
   only edge flicker. Look at the worst ones yourself.
4. Only then copy the new .glb files into `game/assets/`.
