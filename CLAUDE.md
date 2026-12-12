# Notes for AI assistants working on Pelicarn

- Romke is the solo developer, has no coding or Godot experience, and relies fully on AI. Explain what to click in the Godot editor in plain steps; avoid jargon.
- Engine: Godot 4.8 stable, GDScript, Forward Plus renderer. Project lives in `game/`. The editor binary is in `godot/` and is not committed.
- Read `Pelicarn plan status.md` and `Pelicarn first playable.md` before building. Keep plan files updated when decisions change; never delete Romke's files.
- Single player first, but co-op-ready: keep input reading in one function per actor, keep one authority for shared state (e.g. the `GameClock` autoload), and avoid logic that assumes exactly one player where it is cheap to avoid.
- Placeholder art uses CSG primitives and simple materials. Real art comes later (bright, chunky stylized 3D with warm steampunk materials).
- Validate changes headless before handing over: `godot --headless --path game --import`, then run a short smoke script.
- Separate from Romke's graveyard incremental game; don't mix them.

## Layout

- `scenes/world/test_island.tscn`: main scene; island, sea, Pelicarn placeholder, sun, HUD.
- `scenes/player/player.tscn` + `scripts/player/player.gd`: third-person controller with first-person toggle (V).
- `scripts/world/game_clock.gd`: autoload `GameClock`; day counter and time of day, signals `hour_changed`, `day_started`.
- `scripts/world/day_night.gd`: moves the sun and tints the sky from `GameClock`.
- `scripts/world/hud.gd`: clock label.
