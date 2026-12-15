class_name PenHabitatsDB
extends RefCounted
## How a ship pen is dressed for its patient (scripts/ship/pen_dressing.gd).
## Looks only: every machine works it out from the patient's species and the
## pen's synced settings. All numbers and colours are guesses until a
## playtest says otherwise.
##
## Ground cover: which habitat a species comes from, in this order:
##   1. SPECIES_GROUND (a direct pick for one species),
##   2. the species' catalogue `region` (REGION_GROUND),
##   3. the first island it lives on: a hand-built island (HAND_ISLAND_GROUND)
##      or a generated island's theme (THEME_GROUND),
##   4. "straw".
## Then NOOK_GROUND can swap it: animals that nest in grass (burrow, ground
## nest) get turf even when their region is rocky shore, snow or town.
## An empty pen gets EMPTY_GROUND (fresh straw, laid out ready).

const SPECIES_GROUND := {
	"hermit_crab": "sand",
	"bellshell_crab": "sand",
	"pond_turtle": "moss",
}

const REGION_GROUND := {
	"northern_cliffs": "shingle",
	"harbour_town": "cobbles",
	"woodland_isle": "leaf_litter",
	"reed_marsh": "moss",
	"reef_isles": "sand",
	"badlands": "dust",
	"high_peaks": "snow",
	"sky_islands": "cloud",
}

const HAND_ISLAND_GROUND := {
	"puffin_isle": "turf",
	"bramble_isle": "leaf_litter",
	"shell_cay": "sand",
	"redrock": "dust",
	"frostbell": "snow",
}

const THEME_GROUND := {
	"cliffs": "shingle", "harbour": "cobbles", "woodland": "leaf_litter", "marsh": "moss",
	"reef": "sand", "badlands": "dust", "peaks": "snow", "sky": "cloud",
}

## Nook need -> {ground it would get: ground it gets instead}.
const NOOK_GROUND := {
	"burrow": {"shingle": "turf", "snow": "turf", "cobbles": "turf"},
	"ground_nest": {"shingle": "turf", "snow": "turf", "cobbles": "turf"},
}

const EMPTY_GROUND := "straw"

## Patch looks: a flat, uneven patch laid on the pen's wooden floor.
##   base / edge: colour in the middle and at the rim (vertex colours),
##   bits: small pieces scattered on it, one MultiMesh (pebble, leaf, straw,
##         lump, sett, crumb, or "" for none),
##   colors: the bits' colours (picked at random),
##   density: bits per square metre (capped by MAX_BITS),
##   size: bit size range in metres (longest side).
const PATCHES := {
	"turf": {"base": "426d2a", "edge": "5a5a30", "bits": "", "colors": [], "density": 0.0, "size": Vector2(0.1, 0.2)},
	"shingle": {"base": "45484b", "edge": "3c3a37", "bits": "pebble", "colors": ["7a7d80", "5c5f62", "8a857c", "4a4d50", "6d675d"], "density": 40.0, "size": Vector2(0.08, 0.2)},
	"sand": {"base": "dcc596", "edge": "c4ab7e", "bits": "crumb", "colors": ["efe0bb", "c9b083", "f4ecd8"], "density": 10.0, "size": Vector2(0.04, 0.09)},
	"leaf_litter": {"base": "4f321b", "edge": "42301c", "bits": "leaf", "colors": ["b5652a", "d09a3a", "8a4a22", "a2803a", "c4462a", "7a6a2a"], "density": 30.0, "size": Vector2(0.14, 0.26)},
	"moss": {"base": "45622e", "edge": "56502f", "bits": "lump", "colors": ["6e8a3c", "58783a", "88a04a"], "density": 8.0, "size": Vector2(0.14, 0.3)},
	"dust": {"base": "c08552", "edge": "a8703f", "bits": "crumb", "colors": ["9c5a32", "d49a62", "7f4a2c"], "density": 12.0, "size": Vector2(0.05, 0.12)},
	"snow": {"base": "e8eef2", "edge": "c9d3da", "bits": "lump", "colors": ["f5f8fa", "dfe7ee", "ffffff"], "density": 6.0, "size": Vector2(0.18, 0.4)},
	"cobbles": {"base": "6f685e", "edge": "5e574e", "bits": "sett", "colors": ["9e978c", "847c70", "a9a397", "6f685e"], "density": 14.0, "size": Vector2(0.22, 0.3)},
	"cloud": {"base": "d9d4e6", "edge": "b9b3cc", "bits": "lump", "colors": ["eeeaf6", "cfc7e3", "f6f0ff"], "density": 7.0, "size": Vector2(0.16, 0.34)},
	"straw": {"base": "a8863e", "edge": "8f7034", "bits": "straw", "colors": ["c49a40", "a88638", "d2ad58", "947430"], "density": 34.0, "size": Vector2(0.22, 0.4)},
	# Nook beds and basin surrounds.
	"earth": {"base": "5e4128", "edge": "6f5a3a", "bits": "crumb", "colors": ["7a5634", "4a3220", "8a6440"], "density": 22.0, "size": Vector2(0.04, 0.1)},
	"leaves": {"base": "6a4426", "edge": "5e3e22", "bits": "leaf", "colors": ["c4732e", "d9a541", "9a4f24", "b98a3e", "c4462a"], "density": 60.0, "size": Vector2(0.14, 0.24)},
	"down": {"base": "d8cfbf", "edge": "b8a98e", "bits": "lump", "colors": ["f2ede4", "e0d8ca", "c9bfae"], "density": 14.0, "size": Vector2(0.08, 0.16)},
	"grit": {"base": "8a8276", "edge": "7a7368", "bits": "pebble", "colors": ["a19a8e", "6f6a62", "8c857a"], "density": 30.0, "size": Vector2(0.05, 0.12)},
	"bark": {"base": "6a4e34", "edge": "5c432c", "bits": "straw", "colors": ["8a6440", "5a3f28", "a07a50"], "density": 24.0, "size": Vector2(0.08, 0.16)},
	"wet_pebbles": {"base": "3a4043", "edge": "4a4d50", "bits": "pebble", "colors": ["6c7378", "4c5256", "8a8f90", "3f4447"], "density": 40.0, "size": Vector2(0.06, 0.14)},
	"mud": {"base": "4a3424", "edge": "5c4430", "bits": "lump", "colors": ["3e2b1d", "56402c"], "density": 6.0, "size": Vector2(0.16, 0.32)},
	"pebbles": {"base": "9a9488", "edge": "8a8478", "bits": "pebble", "colors": ["b0aaa0", "8f8a80", "c4beb2"], "density": 10.0, "size": Vector2(0.06, 0.12)},
	"sand_bed": {"base": "d6bd8a", "edge": "c4ab7e", "bits": "crumb", "colors": ["efe0bb", "c9b083"], "density": 12.0, "size": Vector2(0.04, 0.08)},
	"dust_bed": {"base": "c9945c", "edge": "b07a44", "bits": "crumb", "colors": ["dcae78", "a8703f"], "density": 16.0, "size": Vector2(0.03, 0.07)},
}

## The most bits one patch gets (one MultiMesh, cheap either way).
const MAX_BITS := 700

## The habitat's ground patch: centre (pen-local x, z), half sizes, and how
## ragged its rim is. It covers the back two thirds of the floor; the doorway
## lane stays bare wood. Empty pens get the smaller straw bed.
const GROUND_PATCH := {"at": Vector2(0.2, 1.1), "half": Vector2(4.5, 3.5), "ragged": 0.28}
const EMPTY_PATCH := {"at": Vector2(1.4, 2.2), "half": Vector2(2.6, 2.0), "ragged": 0.24}

## Per ground: the patch look, its low plants (prop, how many, scale) and the
## clutter along the walls ([prop or built-in, wall spot, scale, yaw degrees]).
## "sprigs": [prop, how many, scale range]: tiny copies all over the patch in
## one MultiMesh (kept below LOW in the middle, a little taller by the walls).
## Built-ins: boulder, slab, rock_cluster, kelp, bale, feathers, twigs. Spots: WALL_SPOTS.
const GROUNDS := {
	"turf": {"patch": "turf", "tufts": [["grass_tuft_a", 5, 0.55], ["sea_thrift", 5, 0.6]],
		"sprigs": [["grass_tuft_a", 220, Vector2(0.12, 0.3)], ["grass_tuft_b", 60, Vector2(0.1, 0.22)]],
		"clutter": [["boulder", 1, 0.55, 0.0], ["feathers", 3, 1.0, 20.0], ["rock_small_a", 4, 0.7, 40.0], ["driftwood", 0, 0.45, 90.0]]},
	"shingle": {"patch": "shingle", "tufts": [["sea_thrift", 2, 0.45]],
		"clutter": [["driftwood", 0, 0.55, 88.0], ["rock_cluster", 1, 0.6, 0.0], ["kelp", 2, 1.1, 10.0], ["slab", 3, 0.8, 30.0], ["shell_scallop", 4, 0.8, 0.0], ["rock_cluster", 5, 0.45, 60.0], ["kelp", 6, 0.9, 70.0]]},
	"sand": {"patch": "sand", "tufts": [["grass_tuft_b", 3, 0.4]],
		"sprigs": [["grass_tuft_b", 18, Vector2(0.15, 0.35)]],
		"clutter": [["driftwood", 0, 0.5, 92.0], ["starfish", 2, 0.8, 15.0], ["shell_conch", 3, 0.7, 50.0], ["shell_scallop", 1, 0.8, 0.0], ["beach_rock", 5, 0.16, 20.0]]},
	"leaf_litter": {"patch": "leaf_litter", "tufts": [["fern", 3, 0.28], ["grass_tuft_a", 3, 0.5]],
		"sprigs": [["grass_tuft_a", 25, Vector2(0.1, 0.2)]],
		"clutter": [["log", 0, 0.36, 90.0], ["mushroom_cluster", 1, 0.7, 0.0], ["twigs", 2, 1.0, 30.0], ["boulder", 3, 0.45, 10.0], ["mushroom_red", 4, 0.55, 0.0]]},
	"moss": {"patch": "moss", "tufts": [["marsh_tussock", 3, 0.4], ["grass_tuft_b", 3, 0.5]],
		"sprigs": [["grass_tuft_b", 60, Vector2(0.12, 0.3)]],
		"clutter": [["log", 0, 0.34, 90.0], ["boulder", 1, 0.5, 0.0], ["feathers", 2, 1.0, 0.0], ["mushroom_cluster", 3, 0.6, 0.0]]},
	"dust": {"patch": "dust", "tufts": [["dry_shrub", 3, 0.35]],
		"clutter": [["boulder", 0, 0.6, 0.0], ["slab", 1, 0.8, 40.0], ["twigs", 2, 1.0, 0.0], ["rock_small_b", 3, 0.55, 70.0], ["bones", 4, 0.3, 30.0]]},
	"snow": {"patch": "snow", "tufts": [["alpine_flowers", 3, 0.5]],
		"clutter": [["rock_snowy_a", 0, 0.2, 0.0], ["boulder", 1, 0.55, 0.0], ["ice_chunk", 2, 0.15, 30.0], ["boulder", 3, 0.4, 50.0]]},
	"cobbles": {"patch": "cobbles", "tufts": [["grass_tuft_a", 3, 0.4]],
		"sprigs": [["grass_tuft_a", 30, Vector2(0.1, 0.16)]],
		"clutter": [["bale", 1, 1.0, 0.0], ["crate", 0, 0.38, 10.0], ["feathers", 2, 1.0, 0.0], ["rock_small_a", 4, 0.5, 0.0]]},
	"cloud": {"patch": "cloud", "tufts": [["sky_puffball", 3, 0.25], ["sky_flower", 2, 0.25]],
		"clutter": [["boulder", 0, 0.5, 0.0], ["feathers", 2, 1.0, 0.0], ["crystal_cluster_b", 1, 0.18, 0.0]]},
	"straw": {"patch": "straw", "banks": false, "tufts": [["grass_tuft_a", 2, 0.45]],
		"clutter": [["bale", 1, 1.0, 0.0], ["boulder", 3, 0.4, 0.0], ["rock_small_a", 4, 0.5, 30.0]]},
}

## Spots along the glass, away from the stations and the doorway (pen-local
## x, z). 0 runs along the left wall (long things lie along it).
const WALL_SPOTS := [Vector2(-4.2, 0.0), Vector2(4.3, -0.5), Vector2(0.4, 4.0),
	Vector2(-1.5, 3.95), Vector2(-4.7, -4.6), Vector2(4.65, -4.65), Vector2(4.75, 1.3)]

## Low banks along the glass (centre x, z; half sizes; height in m): the
## ground rises into hummocks against the walls, so the pen has a shape and
## not just a floor. Walk-through (no collision), never above WALK_MAX.
## Grounds with "banks": false (the empty pen's straw) stay flat.
const BANKS := [
	[Vector2(-0.3, 4.8), Vector2(2.0, 0.55), 0.34],
	[Vector2(-4.95, 0.0), Vector2(0.5, 1.6), 0.3],
	[Vector2(4.95, -0.4), Vector2(0.48, 1.35), 0.28],
]

## Nook corner, by the pen's nook setting: a bed under it (patch look and
## radius) and pieces around it ([prop or built-in, offset from the nook prop
## (x, z), scale, yaw]). Built-ins: turf_mound, boulder, rock_stack, slab,
## leaf_heap, twigs, feathers, kelp, bale.
const NOOK_DRESS := {
	"none": {"bed": "straw", "r": 0.9, "pieces": []},
	"burrow": {"bed": "earth", "r": 1.35, "pieces": [["turf_mound", Vector2(-1.45, 0.55), 0.75, 30.0], ["grass_tuft_a", Vector2(-1.7, 1.0), 0.6, 0.0], ["grass_tuft_b", Vector2(1.2, -0.9), 0.5, 0.0]]},
	"leaves": {"bed": "leaves", "r": 1.45, "pieces": [["leaf_heap", Vector2(-1.45, 0.6), 0.5, 20.0], ["twigs", Vector2(1.25, -0.9), 1.0, 0.0]]},
	"tall_cover": {"bed": "straw", "r": 1.3, "pieces": [["reeds_clump", Vector2(-1.4, 1.0), 0.45, 0.0], ["marsh_tussock", Vector2(-1.55, 0.2), 0.5, 0.0], ["fern", Vector2(1.25, -0.85), 0.25, 0.0]]},
	"ground_nest": {"bed": "down", "r": 1.2, "pieces": [["clue_nest", Vector2(-1.4, 0.6), 0.5, 0.0], ["feathers", Vector2(1.2, -0.9), 1.0, 0.0], ["grass_tuft_a", Vector2(-1.75, 1.05), 0.55, 0.0]]},
	"rock_den": {"bed": "grit", "r": 1.35, "pieces": [["rock_stack", Vector2(-1.45, 0.6), 0.55, 0.0], ["boulder", Vector2(1.25, -0.85), 0.5, 0.0]]},
	"basking_rock": {"bed": "sand_bed", "r": 1.35, "pieces": [["slab", Vector2(-1.45, 0.55), 0.85, 20.0], ["boulder", Vector2(1.25, -0.9), 0.45, 0.0]]},
	"boiler_nook": {"bed": "straw", "r": 1.1, "pieces": [["crate", Vector2(-1.45, 0.7), 0.34, 15.0], ["bale", Vector2(1.2, -0.9), 0.7, 0.0]]},
	"rock_ledge": {"bed": "grit", "r": 1.3, "pieces": [["rock_stack", Vector2(-1.45, 0.6), 0.5, 40.0], ["feathers", Vector2(1.2, -0.9), 1.0, 0.0]]},
	"roof_eaves": {"bed": "straw", "r": 1.2, "pieces": [["supply_planks", Vector2(-1.45, 0.55), 0.4, 90.0], ["feathers", Vector2(1.2, -0.9), 1.0, 0.0]]},
	"sand_haulout": {"bed": "sand_bed", "r": 1.5, "pieces": [["slab", Vector2(-1.5, 0.55), 0.95, 10.0], ["kelp", Vector2(1.2, -0.95), 1.0, 0.0]]},
	"high_branch": {"bed": "bark", "r": 1.2, "pieces": [["stump", Vector2(-1.5, 0.65), 0.38, 0.0], ["twigs", Vector2(1.2, -0.9), 1.0, 0.0]]},
	"tree_hollow": {"bed": "leaves", "r": 1.25, "pieces": [["stump", Vector2(-1.5, 0.65), 0.4, 50.0], ["mushroom_cluster", Vector2(1.2, -0.9), 0.6, 0.0]]},
	"cloud_canopy": {"bed": "cloud", "r": 1.3, "pieces": [["sky_puffball", Vector2(-1.5, 0.7), 0.3, 0.0], ["sky_bells", Vector2(1.2, -0.9), 0.3, 0.0]]},
	"spare_shells": {"bed": "sand_bed", "r": 1.3, "pieces": [["shell_conch", Vector2(-1.4, 0.6), 0.8, 30.0], ["shell_scallop", Vector2(1.2, -0.9), 0.9, 0.0], ["starfish", Vector2(-1.7, 1.0), 0.7, 0.0]]},
}

## Basin surroundings, by the basin setting: a ring bed under the basin
## (patch look, radius) and pieces on its wall side ([prop or built-in,
## offset from the basin (x, z), scale, yaw]). "lily_pads_small" floats on
## the water. Built-ins: kelp, boulder, snow_lump, puddle.
const BASIN_DRESS := {
	"empty": {"bed": "", "r": 0.0, "pieces": []},
	"sea": {"bed": "wet_pebbles", "r": 1.3, "pieces": [["kelp", Vector2(-1.15, 0.3), 1.0, 70.0], ["starfish", Vector2(0.25, 1.15), 0.6, 0.0], ["shell_scallop", Vector2(-1.05, -0.7), 0.7, 30.0]]},
	"pool_sea": {"bed": "wet_pebbles", "r": 1.45, "pieces": [["kelp", Vector2(-1.2, 0.3), 1.2, 70.0], ["kelp", Vector2(0.9, 0.95), 1.0, 10.0], ["boulder", Vector2(-1.15, -0.7), 0.4, 0.0]]},
	"fresh": {"bed": "moss", "r": 1.3, "pieces": [["reeds_clump", Vector2(-1.2, 0.35), 0.35, 0.0], ["cattails", Vector2(0.25, 1.2), 0.28, 0.0], ["lily_pads_small", Vector2(0.15, -0.1), 0.32, 30.0]]},
	"shallow_dish": {"bed": "pebbles", "r": 1.15, "pieces": [["grass_tuft_a", Vector2(-1.1, 0.3), 0.5, 0.0]]},
	"snow_bank": {"bed": "snow", "r": 1.4, "pieces": [["snow_lump", Vector2(-1.3, 0.3), 0.8, 0.0], ["snow_lump", Vector2(0.3, 1.3), 0.7, 0.0], ["ice_chunk", Vector2(-1.05, -0.75), 0.14, 30.0]]},
	"dust_bath": {"bed": "dust_bed", "r": 1.35, "pieces": [["dry_shrub", Vector2(-1.2, 0.35), 0.35, 0.0], ["rock_small_b", Vector2(0.3, 1.2), 0.45, 30.0]]},
	"mud_wallow": {"bed": "mud", "r": 1.45, "pieces": [["puddle", Vector2(-1.1, 0.4), 1.0, 0.0], ["marsh_tussock", Vector2(0.3, 1.2), 0.4, 0.0], ["puddle", Vector2(0.95, 0.75), 0.7, 0.0]]},
	"mist_spray": {"bed": "moss", "r": 1.3, "pieces": [["fern", Vector2(-1.3, 0.35), 0.28, 0.0], ["mushroom_cluster", Vector2(0.3, 1.2), 0.6, 0.0]]},
}

## Pieces taller than this (m) must stand away from where people and the
## patient walk (pen_dressing.gd `is_clear`); flatter ones go anywhere.
const LOW := 0.09
## Highest any piece may be where a player walks (everything outside the
## station corners and wall spots).
const WALK_MAX := 0.4


## The ground cover for a species ("" = empty pen).
static func ground_for(species_id: String) -> String:
	if species_id == "":
		return EMPTY_GROUND
	var g := ""
	if SPECIES_GROUND.has(species_id):
		g = SPECIES_GROUND[species_id]
	else:
		var s: Dictionary = SpeciesDB.get_species(species_id)
		g = REGION_GROUND.get(str(s.get("region", "")), "")
		if g == "":
			for island_id in IslandsDB.islands_of(species_id):
				if HAND_ISLAND_GROUND.has(island_id):
					g = HAND_ISLAND_GROUND[island_id]
				elif IslandsDB.ISLANDS.has(island_id):
					g = THEME_GROUND.get(str(IslandsDB.ISLANDS[island_id].get("theme", "")), "")
				if g != "":
					break
		var nook := str(SpeciesDB.need(species_id, SpeciesDB.need_for_setting(species_id, "nook")).get("value", ""))
		g = str(NOOK_GROUND.get(nook, {}).get(g, g))
	return g if GROUNDS.has(g) else EMPTY_GROUND
