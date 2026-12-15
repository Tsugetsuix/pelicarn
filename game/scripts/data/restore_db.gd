class_name RestoreDB
extends RefCounted
## Damaged habitat patches on every island, and the legendary creatures that
## come back once an island thrives (design: "Pelicarn legends and
## restoration.md"; runtime: scripts/world/restoration.gd).
##
## Each patch:
##   id      unique, saved (never rename once players have saves).
##   kind    "wreckage": pieces of junk to carry to the landing's salvage crate.
##           "trampled": bare holes to plant seedlings in (basket at the landing).
##           "blocked":  a trunk or rockfall to heave aside (press E repeatedly).
##   area    the terrain area it lies in on generated islands (IslandTerrain.AREAS).
##   at      fallback: metres from the island's centre (hand-built islands).
##   name    what the crew calls the place (short).
##   look    for "blocked": "log" or "rocks"; for "wreckage": which junk.
##
## Numbers are first guesses, to tune after a playtest.

## Pieces of wreckage per patch, holes per trampled patch, heaves to move a block.
const PIECES := 4
const HOLES := 4
const HEAVE_GOAL := 10.0
## A block slides back this many heaves per second when nobody pushes.
const HEAVE_DECAY := 0.6
## Supplies for every two pieces brought to the salvage crate.
const SUPPLY_PER_PIECES := 2
## Reputation for each mended patch, and extra when a whole island thrives.
const REP_PER_PATCH := 1
const REP_PER_ISLAND := 2

const JUNK := {
	"crate": "broken crate", "barrel": "old barrel", "rope": "tangle of rope",
	"sail": "torn sailcloth", "chain": "rusty chain", "plank": "splintered plank",
}

const SITES := {
	"puffin_isle": [
		{"id": "puffin_beach", "kind": "wreckage", "name": "the beach", "at": Vector2(18, 24), "look": ["crate", "rope", "plank", "barrel"]},
	],
	"bramble_isle": [
		{"id": "bramble_brook", "kind": "blocked", "name": "the pond", "at": Vector2(-14, -8), "look": "log"},
		{"id": "bramble_hedge", "kind": "trampled", "name": "the hedgerows", "at": Vector2(18, -4), "plant": "hawthorn"},
	],
	"shell_cay": [
		{"id": "shell_shore", "kind": "wreckage", "name": "the shell shore", "at": Vector2(26, 6), "look": ["sail", "rope", "crate", "plank"]},
	],
	"redrock": [
		{"id": "redrock_spring", "kind": "blocked", "name": "the spring", "at": Vector2(4, -16), "look": "rocks"},
	],
	"frostbell": [
		{"id": "frostbell_snow", "kind": "wreckage", "name": "the snowfield", "at": Vector2(-27, 0), "look": ["sail", "rope", "barrel", "chain"]},
	],
	"gullrock": [
		{"id": "gullrock_cove", "kind": "wreckage", "name": "Seal Cove", "area": "Seal Cove", "at": Vector2(-24, 10), "look": ["rope", "chain", "barrel", "plank"]},
		{"id": "gullrock_burn", "kind": "blocked", "name": "Otter Burn", "area": "Otter Burn", "at": Vector2(-12, -26), "look": "rocks"},
	],
	"saltmere": [
		{"id": "saltmere_bay", "kind": "wreckage", "name": "Sandy Bay", "area": "Sandy Bay", "at": Vector2(18, 18), "look": ["crate", "barrel", "rope", "sail"]},
		{"id": "saltmere_allot", "kind": "trampled", "name": "the allotments", "area": "Allotments", "at": Vector2(24, -14), "plant": "apple"},
	],
	"hollowwood": [
		{"id": "hollow_oaks", "kind": "wreckage", "name": "the Old Oak Wood", "area": "Old Oak Wood", "at": Vector2(-24, 10), "look": ["rope", "sail", "plank", "crate"]},
		{"id": "hollow_pond", "kind": "blocked", "name": "the woodland pond", "area": "Woodland Pond", "at": Vector2(24, -14), "look": "log"},
		{"id": "hollow_glade", "kind": "trampled", "name": "Sunny Glade", "area": "Sunny Glade", "at": Vector2(-12, -26), "plant": "oak"},
	],
	"reedmarsh": [
		{"id": "reed_pools", "kind": "blocked", "name": "Heron Pools", "area": "Heron Pools", "at": Vector2(-24, 10), "look": "log"},
		{"id": "reed_flats", "kind": "wreckage", "name": "the mudflats", "area": "Mudflats", "at": Vector2(24, -14), "look": ["chain", "rope", "barrel", "plank"]},
		{"id": "reed_meadow", "kind": "trampled", "name": "the dry meadow", "area": "Dry Meadow", "at": Vector2(-12, -26), "plant": "reed"},
	],
	"coral_isles": [
		{"id": "coral_beach", "kind": "wreckage", "name": "Turtle Beach", "area": "Turtle Beach", "at": Vector2(-24, 10), "look": ["chain", "crate", "sail", "barrel"]},
		{"id": "coral_grove", "kind": "trampled", "name": "the palm grove", "area": "Palm Grove", "at": Vector2(24, -14), "plant": "palm"},
	],
	"dune_spur": [
		{"id": "dune_oasis", "kind": "blocked", "name": "the oasis", "area": "Oasis", "at": Vector2(-12, -26), "look": "rocks"},
		{"id": "dune_flats", "kind": "trampled", "name": "the cactus flats", "area": "Cactus Flats", "at": Vector2(24, -14), "plant": "cactus"},
	],
	"eagle_crags": [
		{"id": "eagle_snow", "kind": "wreckage", "name": "the snowfield", "area": "Snowfield", "at": Vector2(-12, -26), "look": ["sail", "rope", "barrel", "crate"]},
		{"id": "eagle_pines", "kind": "trampled", "name": "the pine woods", "area": "Pine Woods", "at": Vector2(24, -14), "plant": "pine"},
	],
	"cloudreach": [
		{"id": "cloud_edge", "kind": "wreckage", "name": "the windy edge", "area": "Windy Edge", "at": Vector2(-24, 10), "look": ["sail", "rope", "plank", "crate"]},
		{"id": "cloud_garden", "kind": "trampled", "name": "the bell garden", "area": "Bell Garden", "at": Vector2(24, -14), "plant": "cloudbloom"},
		{"id": "cloud_pool", "kind": "blocked", "name": "the sky pool", "area": "Sky Pool", "at": Vector2(-12, -26), "look": "rocks"},
	],
}

## Seedlings by island (the basket at the landing hands these out).
## Bird hides (content plan after round 7, feature 2): once the patch is
## mended, a low screen made from its wreckage stands by it (BirdHide,
## scripts/world/bird_hide.gd). zone = the wildlife zone it looks out on
## (IslandsDB.ZONES), forage = the species the host sends to the scraps in
## front, dist = how far (m) from the zone's middle the screen stands.
const HIDES := {
	"puffin_beach": {"zone": "Beach", "forage": "herring_gull", "dist": 8.5},
}

const PLANT_NAMES := {
	"hawthorn": "hawthorn seedling", "apple": "apple sapling", "oak": "oak sapling", "reed": "reed cutting",
	"palm": "palm sprout", "cactus": "cactus cutting", "pine": "pine sapling", "cloudbloom": "cloudbloom sprout",
}

## Tools that free legendary creatures (upgrades with "kind": "tool").
const TOOLS := ["rigging_knife", "chain_cutters", "pry_bar"]

## The seven legendary creatures. `snag` is what holds it ("rope", "chain",
## "rock"), `tool` the upgrade needed to free it, `verb` the prompt, `signs`
## which three of its needs the signs on the island tell you about.
const LEGENDS := {
	"hollowhorn": {"island": "hollowwood", "snag": "rope", "tool": "rigging_knife", "verb": "Cut the rigging",
		"signs": ["food", "shelter", "bath"]},
	"mistwader": {"island": "reedmarsh", "snag": "chain", "tool": "chain_cutters", "verb": "Cut the mooring chain",
		"signs": ["food", "shelter", "bedtime"]},
	"reefback": {"island": "coral_isles", "snag": "chain", "tool": "chain_cutters", "verb": "Cut the anchor chain",
		"signs": ["food", "shelter", "bath"]},
	"sundial_tortoise": {"island": "dune_spur", "snag": "rock", "tool": "pry_bar", "verb": "Lever the rocks off",
		"signs": ["food", "shelter", "bedtime"]},
	"starmane": {"island": "eagle_crags", "snag": "rope", "tool": "rigging_knife", "verb": "Cut the balloon ropes",
		"signs": ["food", "shelter", "bedtime"]},
	"windloom_ray": {"island": "cloudreach", "snag": "rope", "tool": "rigging_knife", "verb": "Cut away the sail",
		"signs": ["food", "shelter", "bedtime"]},
	"dawn_heron": {"island": "cloudreach", "snag": "rock", "tool": "pry_bar", "verb": "Lever the branch up",
		"signs": ["food", "shelter", "bath"]},
}

## Signs found before the legend shows itself; snags that hold it; presses of
## E per snag.
const SIGNS_TO_REVEAL := 2
const SNAGS := 3
const CUTS_PER_SNAG := 3
## Calming: everyone within SCENE_RANGE of it must be within CALM_RANGE and
## quiet (brain.noise_of below QUIET_NOISE) for CALM_TIME seconds. Noise above
## LOUD_NOISE within LOUD_RANGE empties the ring at LOUD_DRAIN per second.
const SCENE_RANGE := 40.0
const CALM_RANGE := 8.0
const CALM_TIME := 6.0
const QUIET_NOISE := 0.55
const LOUD_NOISE := 0.8
const LOUD_RANGE := 16.0
const LOUD_DRAIN := 0.5


static func sites_of(island_id: String) -> Array:
	return SITES.get(island_id, [])


static func site(site_id: String) -> Dictionary:
	for island_id in SITES:
		for s in SITES[island_id]:
			if s.id == site_id:
				var out: Dictionary = (s as Dictionary).duplicate()
				out["island"] = island_id
				return out
	return {}


static func all_site_ids() -> Array:
	var out: Array = []
	for island_id in SITES:
		for s in SITES[island_id]:
			out.append(s.id)
	return out


static func legends_of(island_id: String) -> Array:
	return LEGENDS.keys().filter(func(id): return LEGENDS[id].island == island_id)


static func is_legend(species_id: String) -> bool:
	return LEGENDS.has(species_id)
