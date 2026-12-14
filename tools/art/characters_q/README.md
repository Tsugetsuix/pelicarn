# People from the Quaternius packs (art round 7)

Romke chose on 2026-12-14 to rebuild the player and every NPC on Quaternius's free CC0
characters, after several rounds of our own sculpted faces looked bloated. This folder
builds `game/assets/characters/player/player.glb` and `npc/npc.glb` from those packs plus
our own hats and extras.

## Sources (CC0 1.0, Quaternius, quaternius.com, free "Standard" versions)

- Universal Base Characters (Superhero male and female bodies, hair, eyebrows)
- Modular Character Outfits - Fantasy (Peasant outfit)
- Universal Animation Library (42 clips on the same 65-bone rig)

The zips are in `D:\Projects\Pelicarn\_downloads` (itch.io can't be reached from the build
container). Unzip each into its own folder under `/tmp/qpk`:
`Universal_Base_Characters/`, `Modular_Character_Outfits_-_Fantasy/`,
`Universal_Animation_Library/`.

## Build

```
python3 -m venv /opt/tools/venv && /opt/tools/venv/bin/pip install bpy numpy
# our round 6 gear (hats, scarves, aprons...) is read from the old builds:
CHAR_OUT=/tmp/oldchars /opt/tools/venv/bin/python tools/art/characters/build.py player npc
/opt/tools/venv/bin/python tools/art/characters_q/build_q.py player npc   # about 3 minutes
cp /tmp/qout/player/player.glb game/assets/characters/player/   # or set CHAR_OUT
cp /tmp/qout/npc/npc.glb game/assets/characters/npc/
godot --headless --path game --import
```

Each model holds two rigs, `RigM` and `RigF`. `crew_look.gd` (`"body"` per look) and
`npc_look.gd` (from the head: A/C = RigM, B/D = RigF) show one, and
`character_anim.gd refresh_skeleton()` follows the shown skeleton (bone aliases in
`BONE_ALIAS`). Our clip names come from UAL clips (`CLIP_FROM`); a few arm poses
(carry, wave, cheer, clap, point, shrug, crossed arms, hands on hips, sitting on the
ground) are keyed on top in `POSES`.

Godot extracts the embedded textures next to each glb (`*_T_Peasant_*.png`); commit them
with the glb.

## Checks

- `tests/asset_check.gd` (characters budget 100000 triangles: each glb holds both rigs)
- `tests/smoke_people.gd`, `tests/crew_looks_sheet.gd -- check`
- shots: `tests/screenshot_characters.gd -- player|npcs <dir> <prefix>` in Forward+ (see CLAUDE.md)

## Hats over hair (2026-12-14)

Our hats were refitted from the old, smaller heads, so the new scalps and hair poked through
them. `fit_hats()` in `build_q.py` fixes that at build time, seen from the middle of the head:

- every hat grows (mostly evenly, `HAT_EVEN_PCT`, plus a smooth local bulge, `HAT_SPREAD`)
  until its cloth sits `HAT_CLEAR` outside the scalp (and, for the player's looks, outside
  the look's own hair). Parts more than `HAT_MAX_GROW` inside are hidden inner bits, left be.
- hair that still comes out through the cloth is pulled in under it, never into the scalp.
  `HAIR_SHOWS` keeps hair that is meant to show through a hat (Look3's bun).
- NPCs wear `Hair_LongHat` / `Hair_BaldHat` under any hat: copies of long and buzzed hair
  tucked under every hat (`npc_look.gd HAT_HAIR_COPY`).

Also: the UAL clips' finger curl is eased to `FINGER_CURL` (the women's gloved hands looked
like claws, the men made fists), and the women's hand skin is dropped under their gloves.

Check: `tests/screenshot_characters.gd -- hats <dir> <prefix>` (every NPC hat on both
bodies, long and short hair; `SHOT_GLB` renders another npc glb for a before/after).
