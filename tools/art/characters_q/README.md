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
