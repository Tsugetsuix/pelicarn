# Notes for AI assistants working on Pelicarn

- Romke is the solo developer, has no coding or Godot experience, and relies fully on AI. Explain what to click in the Godot editor in plain steps; avoid jargon.
- Engine: Godot 4.8 stable, GDScript, Forward Plus renderer. Project lives in `game/`. The editor binary is in `godot/` and is not committed.
- Read `Pelicarn plan status.md` and `Pelicarn first playable.md` before building. Keep plan files updated when decisions change; never delete Romke's files.
- Single player first, but co-op-ready: keep input reading in one function per actor, keep one authority for shared state (e.g. the `GameClock` autoload), and avoid logic that assumes exactly one player where it is cheap to avoid.
- Placeholder art uses CSG primitives and simple materials. Real art comes later (bright, chunky stylized 3D with warm steampunk materials).
- Validate changes headless before handing over: `godot --headless --path game --import`, then `godot --headless --path game --script res://tests/smoke_full_rescue.gd` (plays a full rescue and prints what happens; extend it when adding features).
- Separate from Romke's graveyard incremental game; don't mix them.

## Layout

- `scenes/world/test_island.tscn`: main scene; island, sea, Pelicarn placeholder, sun, HUD.
- `scenes/player/player.tscn` + `scripts/player/player.gd`: third-person controller with first-person toggle (V).
- `scripts/world/game_clock.gd`: autoload `GameClock`; day counter and time of day, signals `hour_changed`, `day_started`.
- `scripts/world/day_night.gd`: moves the sun and tints the sky from `GameClock`.
- `scripts/world/hud.gd`: clock, prompt, location, messages, dialogue box, archive screen (Tab); UI is built in code.
- `scenes/ship/pelicarn_ship.tscn` + `scripts/ship/pelicarn_ship.gd`: walkable ship slice (beak ramp, head room, deck); the `Aboard` box (checked geometrically, not with physics signals) tracks players aboard, signals `player_boarded`, `player_left`.
- `scripts/interaction/carryable.gd`: `Carryable` (StaticBody3D); anything in group `interactable` with `get_prompt()`, `can_interact(player)`, `interact(player)` can be used with E.
- `scenes/props/injured_puffin.tscn`: placeholder puffin in a basket (a Carryable).
- Player scene root in `test_island.tscn` is rotated 180°; player code uses global rotations for that reason.
- Autoloads: `GameClock`, `Events` (`notify`, `say`, `ui_open`), `Archive` (per species: registered, notes, entries, rescues), `SaveGame` (autosave each in-game hour and on close to `user://pelicarn_save.json`; loaded by the world root after its first frame; F9 = new game). New saved state must be added to `save()` and `load_into()`.
- `scripts/world/goals.gd`: `Goals.current(tree)` gives the goal line shown at the top of the screen. Keep it in step with new gameplay.
- Seeing the game: `tests/screenshot.gd` renders a PNG with `xvfb-run` (falls back to OpenGL/llvmpipe in a container, so colours look brighter than on Windows). Use it to check layouts visually; Romke can't easily describe visual bugs.
- Autoload names can't be used in scripts that a `--script` test compiles directly (or in classes those depend on, e.g. `Goals`, `Creature`); tests load such scripts with `load()` at runtime.
- `scripts/data/species_db.gd`: all species and their needs (archive text, clue text, known at start). Add species here.
- `scripts/creatures/creature.gd`: `Creature` extends `Carryable`; states WILD, IN_CARE, READY; daily care scoring at midnight, release, passing away.
- `scripts/ship/enclosure.gd` + `scripts/interaction/station.gd`: enclosure settings and the stations that change them (also the hammock, kind `sleep`).
- `scripts/world/clue_spot.gd` / `scenes/world/clue_spot.tscn`: habitat clues, optional active hours.
- `scripts/npc/npc.gd` (generic talker, lines in the inspector) and `scripts/npc/archivist.gd`.
- `scripts/world/creature_spawner.gd`: new creature at a marker each 07:00 when none exists.
- Interactables: group `interactable` with `get_prompt()`, `can_interact(player)`, `interact(player)`; optional `usable_while_carrying()`.
