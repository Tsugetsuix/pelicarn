# Pelicarn scenery props

Built by `tools/art/props/build.py` (Blender scripts, one module per family in
`tools/art/props/families/`). Edit the script and rebuild; don't edit the .glb.

How to use: instance `res://assets/props/<name>.glb` (each is one MeshInstance3D,
no collision, no animation). Scale 1 = the size below, in metres. The origin is the
**base centre**: put it on the ground surface (on the generated islands the ground top
is y = 1.5; the old CSG placeholders started at y = 0 inside the ground). The front
(signs, tent door, boat bow, house door) faces -Z in Godot. Rotate freely around Y
and vary scale 0.8-1.2 for variety. Rocks and lumps sink a little below 0 on purpose
so they sit into slopes.

Collision: add a StaticBody3D with the suggested simple shape (centred at half its
height above the origin), or none for small decoration the player walks through.

Size = width (x) x depth (z) x height (y) in metres; tris = triangle count.
Exceptions to 'base on the ground': `jetty_section` (deck top at +0.2, pilings reach
3 m below), `boardwalk` (deck at +0.35, posts reach 0.8 below), `floating_rock`
(origin at its bottom tip, place in mid-air), `cloud_lump_*` (origin under the cloud),
`lily_pads*` (put the origin on the water surface).

## Placeholder -> prop (scale 1, origin on ground top, i.e. placeholder p + (0, 1.5, 0))

| placeholder | prop |
|---|---|
| island_terrain `_tree(p, s)` | `tree_round_a` at scale s (or `tree_round_b`, `tree_oak_big` at s*0.8) |
| island_terrain `_house(p, i)` | `house_a` / `house_b` / `house_c` (i % 3), door facing the island centre |
| island_terrain `_crate(p)` | `crate` |
| island_terrain `_reeds(p, 9)` / `_reeds(p, 6)` | `reed_bed` / `cattails` + `reeds_clump` |
| island_terrain `_palm(p)`, shell_cay `_palm` | `palm_a` / `palm_b` |
| island_terrain `_crystal(p, i)` | `crystal_cluster_a` (+ `crystal_cluster_b` around it) |
| cliffs edge column (r3.6, h~7-11 + white top) | `cliff_column` / `cliff_column_tall` / `sea_stack` |
| cliffs habitat column (r1.5, h3) | `nesting_rock`; habitat pond oval -> `tide_pool` |
| harbour basin (r1.6, h0.8) | `water_basin` |
| woodland leaf mound oval | `clue_leaf_pile` |
| reef coral ovals | `coral_brain`, `coral_branch`, `coral_tubes`, `coral_fan` |
| expedition `_mesa(p, h, w)` | `mesa_large` (h 8.5, r 4.6) scaled by (w/4.6, h/8.5, w/4.6); `mesa_small` |
| expedition `_pine(p)` | `pine_snow` (alpine) / `tree_pine` (no snow) |
| expedition `_cactus(p)` | `cactus_tall` |
| peaks edge cone (r9, h~15-22) | `peak_snowy` (scale y to taste) |
| alpine glacier column | `ice_shard`; peaks habitat snow oval -> `snow_mound` |
| sky white cloud oval (6 x 2.2 x 4) | `cloud_lump_small` (x1.1) / `cloud_lump_large` |
| test_island Rock1-3 (CSG boxes) | `rock_large_a`, `rock_medium_a`, `rock_large_b` |
| test_island Cliff (r9, h10, grassy top) | `cliff_block_grassy` at scale 1.5 x 1.25 x 1.5 |
| bramble_isle TreeN | `tree_round_b`; BushN -> `bush_a`/`bush_b`/`bush_berry`; RottenLog -> `log`; LeafPile -> `clue_leaf_pile` (x0.7); Hive -> `beehive` |
| gather_spot Wood logs | `supply_planks` or `supply_crates` |
| shell_cay shore rocks | `beach_rock` (scale up 2-3x for the big shore boulders) |


## generic

| prop | size w x d x h (m) | tris | theme | collision |
|---|---|---|---|---|
| `tree_round_a` | 8.2 x 8.6 x 9.0 | 1176 | generic/woodland | cylinder r0.5 h5 (trunk only) |
| `tree_round_b` | 6.5 x 6.0 x 9.1 | 1416 | generic/woodland | cylinder r0.45 h5 (trunk only) |
| `tree_round_c` | 4.3 x 4.2 x 5.2 | 1096 | generic/woodland | cylinder r0.3 h3 (trunk only) |
| `bush_a` | 2.5 x 2.7 x 1.4 | 480 | generic | none (walk-through) or sphere r1.1 |
| `bush_b` | 2.5 x 2.5 x 1.5 | 320 | generic | none |
| `bush_berry` | 2.2 x 2.3 x 1.4 | 640 | generic/woodland | none |
| `grass_tuft_a` | 0.4 x 0.4 x 0.5 | 36 | generic | none |
| `grass_tuft_b` | 0.7 x 0.4 x 0.8 | 48 | generic | none |
| `flowers_a` | 0.5 x 0.5 x 0.4 | 260 | generic | none |
| `flowers_b` | 0.5 x 0.5 x 0.4 | 260 | generic | none |
| `mushroom_red` | 0.5 x 0.6 x 0.5 | 200 | generic/woodland | none |
| `mushroom_cluster` | 0.5 x 0.4 x 0.4 | 300 | generic/woodland | none |
| `rock_small_a` | 0.7 x 0.6 x 0.4 | 80 | generic | none |
| `rock_small_b` | 1.0 x 0.5 x 0.4 | 160 | generic | none |
| `rock_medium_a` | 2.4 x 2.5 x 1.4 | 160 | generic | box 2.2 x 1.5 x 1.8 |
| `rock_medium_b` | 2.6 x 3.0 x 1.1 | 240 | generic | box 2.0 x 1.3 x 2.0 |
| `rock_large_a` | 4.9 x 3.9 x 2.4 | 320 | generic | box 3.6 x 2.3 x 3.0 |
| `rock_large_b` | 4.1 x 4.4 x 2.6 | 240 | generic | cylinder r1.7 h2.8 |
| `log` | 4.1 x 1.0 x 1.0 | 540 | generic/woodland | box 4.0 x 0.9 x 0.9 (or capsule r0.45 along X) |
| `stump` | 1.6 x 1.6 x 0.8 | 428 | generic/woodland | cylinder r0.55 h0.8 |
| `fence_section` | 2.2 x 0.2 x 1.2 | 140 | generic | box 2.2 x 1.1 x 0.2 |
| `fence_post` | 0.2 x 0.2 x 1.3 | 26 | generic | cylinder r0.1 h1.2 |
| `signpost` | 2.1 x 0.2 x 1.9 | 116 | generic | cylinder r0.1 h2 |
| `bridge_small` | 1.7 x 4.4 x 1.5 | 868 | generic | walkable: trimesh, or 3 boxes along the arch |
| `campfire` | 1.4 x 1.4 x 0.7 | 336 | generic | cylinder r0.6 h0.3 |
| `tent` | 3.4 x 3.5 x 2.0 | 172 | generic | box 2.6 x 1.7 x 3.0 |
| `supply_planks` | 1.0 x 1.8 x 0.6 | 528 | gather | box 0.9 x 0.6 x 1.8 |
| `supply_crates` | 2.6 x 1.0 x 1.5 | 652 | gather/harbour | box 2.4 x 1.2 x 1.0 |

## woodland

| prop | size w x d x h (m) | tris | theme | collision |
|---|---|---|---|---|
| `tree_oak_big` | 11.2 x 12.1 x 9.9 | 1464 | woodland | cylinder r0.9 h4 (trunk only) |
| `tree_birch` | 4.1 x 3.5 x 9.0 | 728 | woodland/marsh | cylinder r0.3 h4 |
| `tree_pine` | 4.8 x 4.8 x 9.4 | 80 | woodland/cliffs | cylinder r0.45 h4 |
| `fern` | 2.2 x 2.1 x 0.8 | 300 | woodland | none |
| `beehive` | 0.9 x 0.9 x 1.0 | 296 | woodland | box 0.9 x 1.0 x 0.9 |

## clues

| prop | size w x d x h (m) | tris | theme | collision |
|---|---|---|---|---|
| `clue_feather` | 0.9 x 0.6 x 0.1 | 180 | clue (cliffs/harbour/any bird) | none |
| `clue_footprints_paw` | 0.4 x 1.7 x 0.0 | 648 | clue (mammals) | none (flat decal-like, 3 cm) |
| `clue_footprints_bird` | 0.3 x 1.9 x 0.0 | 336 | clue (birds) | none (flat decal-like, 3 cm) |
| `clue_nest` | 1.4 x 1.5 x 0.2 | 444 | clue (birds) | none |
| `clue_burrow` | 1.7 x 1.5 x 0.4 | 212 | clue (burrowers) | none |
| `clue_leaf_pile` | 2.5 x 2.1 x 0.4 | 384 | clue (woodland) | none |
| `clue_shell_trail` | 0.7 x 2.4 x 0.1 | 600 | clue (reef/shore) | none |
| `clue_fish_scraps` | 0.9 x 0.6 x 0.1 | 192 | clue (seabirds/otters) | none |

## cliffs

| prop | size w x d x h (m) | tris | theme | collision |
|---|---|---|---|---|
| `cliff_column` | 7.9 x 7.4 x 9.4 | 640 | cliffs | cylinder r3.2 h9 (or trimesh) |
| `cliff_column_tall` | 8.1 x 8.5 x 14.7 | 752 | cliffs | cylinder r3.6 h14 |
| `sea_stack` | 5.4 x 5.7 x 11.4 | 644 | cliffs (in shallow sea) | cylinder r2.0 h11 |
| `cliff_block_grassy` | 12.8 x 13.4 x 8.3 | 584 | cliffs/test island | cylinder r6 h8 (walkable top: trimesh) |
| `nesting_rock` | 3.4 x 3.1 x 3.2 | 80 | cliffs | cylinder r1.4 h3 |
| `tide_pool` | 6.8 x 5.7 x 0.5 | 304 | cliffs/reef | none (rim rocks are knee-high) |
| `sea_thrift` | 0.8 x 0.8 x 0.5 | 188 | cliffs | none |

## harbour

| prop | size w x d x h (m) | tris | theme | collision |
|---|---|---|---|---|
| `house_a` | 6.0 x 6.4 x 8.5 | 1534 | harbour | box 5.4 x 5.4 x 8 (walls only) |
| `house_b` | 6.0 x 6.4 x 8.5 | 1534 | harbour | box 5.4 x 5.4 x 8 |
| `house_c` | 6.0 x 6.4 x 6.2 | 1134 | harbour | box 5.4 x 5.4 x 5.5 (one storey) |
| `lighthouse` | 5.2 x 5.2 x 14.4 | 1074 | harbour/cliffs | cylinder r2.1 h11 |
| `jetty_section` | 2.7 x 4.0 x 0.6 | 832 | harbour | walkable box 2.4 x 0.2 x 4.0 at deck (top z 0.2); tile along Z every 4 m |
| `crate` | 0.9 x 0.9 x 0.9 | 176 | harbour/gather | box 0.9 x 0.9 x 0.9 (same as _crate) |
| `barrel` | 0.9 x 0.9 x 1.0 | 410 | harbour | cylinder r0.42 h1.0 |
| `barrel_group` | 1.7 x 1.8 x 1.0 | 1230 | harbour | box 1.8 x 1.0 x 1.9 |
| `lamp_post` | 0.5 x 0.6 x 3.9 | 238 | harbour | cylinder r0.15 h3.9 |
| `fishing_net` | 2.9 x 0.9 x 2.0 | 1564 | harbour | box 2.8 x 2.2 x 0.4 |
| `rowboat` | 1.5 x 3.5 x 0.8 | 768 | harbour/reef/marsh | box 1.5 x 0.8 x 3.4 |
| `mooring_post` | 0.6 x 0.6 x 0.7 | 212 | harbour | cylinder r0.25 h0.7 |
| `lobster_pot` | 1.0 x 1.0 x 0.5 | 352 | harbour | none (or box 0.8 x 0.5 x 1.0) |
| `water_basin` | 3.4 x 3.5 x 0.8 | 528 | harbour | cylinder r1.6 h0.8 |

## marsh

| prop | size w x d x h (m) | tris | theme | collision |
|---|---|---|---|---|
| `reeds_clump` | 1.3 x 1.3 x 2.3 | 64 | marsh | none |
| `cattails` | 1.1 x 1.2 x 2.6 | 256 | marsh | none |
| `reed_bed` | 3.9 x 3.6 x 3.0 | 336 | marsh (replaces _reeds(p, 9)) | none |
| `lily_pads` | 2.1 x 2.0 x 0.2 | 480 | marsh (on water surface) | none |
| `lily_pads_small` | 1.4 x 1.0 x 0.0 | 144 | marsh (on water surface) | none |
| `willow` | 6.2 x 6.5 x 6.8 | 796 | marsh | cylinder r0.6 h3 (trunk only) |
| `marsh_tussock` | 1.2 x 1.1 x 0.9 | 120 | marsh | none |
| `boardwalk` | 1.2 x 3.0 x 0.4 | 520 | marsh | walkable box 1.3 x 0.1 x 3.0 at z 0.3; tile along Z every 3 m |

## reef

| prop | size w x d x h (m) | tris | theme | collision |
|---|---|---|---|---|
| `palm_a` | 8.1 x 7.2 x 8.5 | 684 | reef/shell cay | cylinder r0.4 h7 (trunk only) |
| `palm_b` | 7.6 x 7.3 x 6.7 | 604 | reef | cylinder r0.4 h5 (trunk leans; or none) |
| `coral_branch` | 1.5 x 1.5 x 1.6 | 296 | reef (shallows/shore) | none |
| `coral_brain` | 2.4 x 2.3 x 0.9 | 768 | reef | cylinder r1.1 h0.9 |
| `coral_fan` | 1.9 x 0.1 x 1.7 | 216 | reef | none |
| `coral_tubes` | 1.2 x 1.2 x 1.2 | 392 | reef | none |
| `shell_conch` | 0.9 x 0.6 x 0.6 | 596 | reef | none |
| `shell_scallop` | 0.4 x 0.5 x 0.1 | 184 | reef | none |
| `starfish` | 0.5 x 0.5 x 0.1 | 120 | reef | none |
| `beach_rock` | 3.4 x 2.6 x 1.5 | 280 | reef/shell cay | box 3.0 x 1.6 x 2.4 |
| `driftwood` | 3.1 x 0.8 x 0.8 | 76 | reef/cliffs/harbour | none (or box 3 x 0.4 x 0.5) |

## badlands

| prop | size w x d x h (m) | tris | theme | collision |
|---|---|---|---|---|
| `mesa_large` | 10.6 x 10.3 x 8.5 | 260 | badlands (edge landmark) | cylinder r4.4 h8.5 (or trimesh) |
| `mesa_small` | 6.1 x 6.1 x 4.8 | 260 | badlands | cylinder r2.6 h4.8 |
| `hoodoo` | 2.6 x 2.5 x 6.3 | 480 | badlands | cylinder r1.1 h6 |
| `rock_arch` | 10.0 x 3.2 x 7.1 | 656 | badlands | 2 cylinders r1.4 h4.5 at x=+-3.4 + box 9 x 2.4 x 2 at y 5.2 |
| `cactus_tall` | 2.7 x 1.1 x 5.2 | 648 | badlands (replaces _cactus) | cylinder r0.55 h5 |
| `cactus_round` | 1.0 x 1.0 x 0.9 | 580 | badlands | cylinder r0.5 h0.8 |
| `cactus_pads` | 1.4 x 0.8 x 2.0 | 460 | badlands | cylinder r0.5 h1.6 |
| `dry_shrub` | 1.0 x 1.2 x 0.9 | 212 | badlands | none |
| `tumbleweed` | 1.0 x 1.0 x 1.0 | 540 | badlands | none |
| `bones` | 2.0 x 0.9 x 0.5 | 352 | badlands (clue-ish dressing) | none |

## peaks

| prop | size w x d x h (m) | tris | theme | collision |
|---|---|---|---|---|
| `peak_snowy` | 17.9 x 17.6 x 15.1 | 140 | peaks (edge landmark) | cone/cylinder r7 h14 (or trimesh) |
| `rock_snowy_a` | 2.3 x 1.9 x 1.7 | 160 | peaks | box 2.2 x 1.5 x 1.8 |
| `rock_snowy_b` | 4.6 x 3.5 x 2.9 | 180 | peaks | box 3.8 x 2.7 x 3.0 |
| `pine_snow` | 4.6 x 4.6 x 8.4 | 150 | peaks (replaces _pine) | cylinder r0.45 h4 (trunk only) |
| `pine_snow_small` | 2.7 x 2.7 x 5.0 | 150 | peaks | cylinder r0.3 h2.5 |
| `ice_chunk` | 2.1 x 1.6 x 1.7 | 60 | peaks | box 2.0 x 1.5 x 1.8 |
| `ice_shard` | 4.6 x 4.0 x 6.1 | 48 | peaks (glacier edge) | cylinder r1.9 h5 |
| `snow_mound` | 5.9 x 3.9 x 0.9 | 480 | peaks (habitat snow drift) | none or box 5 x 1 x 3.5 |
| `alpine_flowers` | 0.8 x 0.7 x 0.3 | 252 | peaks | none |

## sky

| prop | size w x d x h (m) | tris | theme | collision |
|---|---|---|---|---|
| `crystal_cluster_a` | 4.3 x 3.0 x 5.4 | 136 | sky (edge landmark, replaces _crystal) | cylinder r0.9 h5 |
| `crystal_cluster_b` | 1.9 x 1.4 x 2.0 | 106 | sky | cylinder r0.4 h2 |
| `floating_rock` | 4.0 x 3.8 x 4.3 | 310 | sky (in mid-air) | cylinder r1.9 h1 at the top, z 2.4-3.4 (walkable) or none |
| `cloud_lump_large` | 12.4 x 8.8 x 4.4 | 960 | sky (under/around island) | none |
| `cloud_lump_small` | 5.3 x 3.6 x 2.3 | 240 | sky | none |
| `sky_flower` | 0.7 x 0.6 x 2.1 | 328 | sky | none |
| `sky_puffball` | 0.8 x 0.6 x 1.5 | 344 | sky | none |
| `sky_bells` | 0.8 x 0.8 x 1.2 | 188 | sky | none |
