class_name ForageDB
extends RefCounted
## Things to gather on the islands (Romke 2026-12-15: "some food items or
## medicine could be a gatherable object that respawns on a randomised timer
## with delayed starts, like plants or bushes, or throwing out a fishing line").
##
## Every island gets a handful of forage spots (ISLANDS). A spot is either
## "food" (goes into the ship's pantry as fresh food: patients fed fresh food
## heal faster, see Creature.FRESH_BONUS) or "medicine" (goes into Dr. Ada's
## medicine chest: the treatment table uses the right herb by itself, which
## calms the patient and adds to the bonus). After picking, a spot grows back
## after a random number of game hours (`regrow`); spots nobody has picked yet
## start staggered (`START_SPREAD`), so an island never ripens all at once.
##
## All numbers here are guesses until a playtest confirms them.

## One game hour is 50 real seconds (GameClock: a day is 20 minutes).

## Spots seen for the first time are ready from a random hour between 0 and
## this many game hours after the game began (so they ripen one by one).
const START_SPREAD := 30.0
## Share of never-picked spots that are ripe on the very first morning.
const START_READY := 0.5
## How many of each fresh food the pantry holds, and herbs in Ada's chest.
const PANTRY_CAP := 8
const MEDICINE_CAP := 6
## Fishing: seconds until a bite after casting (random in between), how long
## the bobber stays under (press E then), and catches before the fish move on.
const BITE_MIN := 3.0
const BITE_MAX := 8.0
const BITE_WINDOW := 1.6
const CATCHES := 3
## Chance a catch is a whole oily fish instead of sand eels.
const WHOLE_FISH_CHANCE := 0.3
## The line is reeled in if the angler walks further than this from the spot
## (about E's reach, so a bite seen is a bite you can reel in).
const LINE_RANGE := 2.6
## How far out from the shore the bobber lands (metres).
const CAST_OUT := 4.0

## kind -> what it is.
##   cat:    "food" or "medicine"
##   yields: [[value, min, max], ...]: what one picking gives (all of them)
##   regrow: [min, max] game hours until it is ready again
##   where:  "land" (meadow, woods...), "shore" (just above the waterline) or
##           "water" (fishing: a shore spot looking out over open water)
##   areas:  terrain area kinds it likes on generated islands (IslandTerrain.AREAS)
##   verb:   the prompt ("E: <verb>")
##   night:  only ready between 20:00 and 05:00 (flowers that open at night)
const KINDS := {
	"berry_bush": {"cat": "food", "yields": [["berries", 2, 3]], "regrow": [8.0, 20.0], "where": "land",
		"areas": ["meadow", "woods", "garden", "hollow", "hill"], "verb": "Pick berries", "look": "bush"},
	"greens": {"cat": "food", "yields": [["fresh_greens", 2, 3]], "regrow": [6.0, 16.0], "where": "land",
		"areas": ["meadow", "garden", "pond", "marsh", "hollow"], "verb": "Pick wild greens", "look": "greens"},
	"hazel": {"cat": "food", "yields": [["nuts", 2, 3]], "regrow": [14.0, 30.0], "where": "land",
		"areas": ["woods", "hollow", "hill", "rocks"], "verb": "Gather hazelnuts", "look": "hazel"},
	"grub_log": {"cat": "food", "yields": [["worms_grubs", 1, 2], ["insects", 1, 2]], "regrow": [8.0, 20.0], "where": "land",
		"areas": ["woods", "hollow", "marsh", "meadow"], "verb": "Roll the log over (grubs and bugs)", "look": "log"},
	"lichen_rock": {"cat": "food", "yields": [["lichen", 2, 3]], "regrow": [16.0, 36.0], "where": "land",
		"areas": ["rocks", "cliffs", "point", "peak", "hill"], "verb": "Scrape off rock lichen", "look": "lichen"},
	"moonflower": {"cat": "food", "yields": [["night_nectar", 1, 2]], "regrow": [20.0, 30.0], "where": "land",
		"areas": ["meadow", "woods", "garden", "marsh", "hollow"], "verb": "Collect night nectar", "look": "moonflower", "night": true},
	"cloud_moss": {"cat": "food", "yields": [["cloud_moss", 2, 3]], "regrow": [12.0, 28.0], "where": "land",
		"areas": [], "verb": "Gather cloud moss", "look": "cloud_moss"},
	"seaweed": {"cat": "food", "yields": [["sea_greens", 2, 3]], "regrow": [6.0, 14.0], "where": "shore",
		"areas": ["cove", "rocks", "harbour", "beach"], "verb": "Gather seaweed", "look": "seaweed"},
	"rock_pool": {"cat": "food", "yields": [["shellfish", 1, 3]], "regrow": [8.0, 18.0], "where": "shore",
		"areas": ["rocks", "cove", "beach"], "verb": "Search the rock pool (mussels and crabs)", "look": "pool"},
	"fishing": {"cat": "food", "yields": [["fish", 1, 1]], "regrow": [10.0, 22.0], "where": "water",
		"areas": ["cove", "harbour", "point", "beach", "rocks"], "verb": "Cast a line", "look": "fishing"},
	"comfrey": {"cat": "medicine", "yields": [["comfrey", 1, 2]], "regrow": [14.0, 30.0], "where": "land",
		"areas": ["meadow", "pond", "marsh", "woods", "garden"], "verb": "Pick comfrey", "look": "herb"},
	"marigold": {"cat": "medicine", "yields": [["marigold", 1, 2]], "regrow": [14.0, 30.0], "where": "land",
		"areas": ["meadow", "garden", "hill", "square", "cove"], "verb": "Pick marigold", "look": "herb"},
	"soapwort": {"cat": "medicine", "yields": [["soapwort", 1, 2]], "regrow": [14.0, 30.0], "where": "land",
		"areas": ["meadow", "town", "garden", "cliffs", "rocks", "hill"], "verb": "Pick soapwort", "look": "herb"},
	"thyme": {"cat": "medicine", "yields": [["thyme", 1, 2]], "regrow": [14.0, 30.0], "where": "land",
		"areas": ["rocks", "cliffs", "hill", "point", "peak", "meadow"], "verb": "Pick wild thyme", "look": "herb"},
}

## Medicine herbs: name, flower colour, what it helps (InjuryDB case ids) and
## a few words for the table ("Ada presses comfrey on the sore wing").
const MEDICINES := {
	"comfrey": {"name": "comfrey", "color": Color(0.55, 0.38, 0.85), "helps": ["hurt_wing", "hurt_leg", "stuck"],
		"use": "a comfrey poultice for the sore limb"},
	"marigold": {"name": "marigold", "color": Color(1.0, 0.6, 0.1), "helps": ["thorns", "tangled"],
		"use": "marigold salve on the cuts"},
	"soapwort": {"name": "soapwort", "color": Color(0.98, 0.62, 0.75), "helps": ["oiled"],
		"use": "soapwort suds for the oily feathers"},
	"thyme": {"name": "wild thyme", "color": Color(0.72, 0.6, 0.9), "helps": ["chilled"],
		"use": "a warm thyme rub"},
}

## What a medicine does at the treatment table (guesses): calm added to the
## patient (easier game) and extra recovery bonus on top of the game's.
const MEDICINE_CALM := 0.3
const MEDICINE_BONUS := 0.05

## island id -> forage kinds placed there (one spot each; a kind may repeat).
## Every island has a fishing spot and at least one herb; the starting sea
## (Puffin Isle, Bramble Isle, Gullrock, Saltmere) has every herb between them.
const ISLANDS := {
	"puffin_isle": ["fishing", "berry_bush", "greens", "comfrey", "marigold", "rock_pool", "seaweed"],
	"bramble_isle": ["berry_bush", "berry_bush", "hazel", "grub_log", "comfrey", "thyme", "fishing", "moonflower"],
	"shell_cay": ["rock_pool", "rock_pool", "seaweed", "fishing", "marigold", "greens"],
	"redrock": ["lichen_rock", "thyme", "grub_log", "soapwort", "fishing"],
	"frostbell": ["lichen_rock", "lichen_rock", "thyme", "berry_bush", "fishing"],
	"gullrock": ["fishing", "rock_pool", "seaweed", "lichen_rock", "soapwort", "thyme"],
	"saltmere": ["fishing", "greens", "berry_bush", "marigold", "soapwort", "seaweed"],
	"hollowwood": ["hazel", "hazel", "berry_bush", "grub_log", "comfrey", "moonflower", "fishing"],
	"reedmarsh": ["greens", "grub_log", "comfrey", "moonflower", "fishing", "seaweed"],
	"coral_isles": ["rock_pool", "seaweed", "fishing", "fishing", "marigold", "berry_bush"],
	"dune_spur": ["lichen_rock", "grub_log", "thyme", "soapwort", "fishing"],
	"eagle_crags": ["lichen_rock", "berry_bush", "thyme", "comfrey", "fishing"],
	"cloudreach": ["cloud_moss", "cloud_moss", "moonflower", "thyme", "comfrey"],
}


static func kind(k: String) -> Dictionary:
	return KINDS.get(k, {})


static func is_medicine(value: String) -> bool:
	return MEDICINES.has(value)


## The herb that helps this injury case ("" if none does).
static func medicine_for(injury: String) -> String:
	for m in MEDICINES:
		if injury in (MEDICINES[m].helps as Array):
			return m
	return ""


## "berries", "comfrey"... the plain name of what a spot gives.
static func value_name(value: String) -> String:
	if MEDICINES.has(value):
		return str(MEDICINES[value].name)
	var labels: Dictionary = load("res://scripts/ship/enclosure.gd").LABELS
	return str(labels.get(value, value.replace("_", " ")))


## Every food any forage spot gives (the pantry's "fresh" list).
static func forage_foods() -> Array:
	var out: Array = []
	for k in KINDS:
		if KINDS[k].cat != "food":
			continue
		for y in KINDS[k].yields:
			if y[0] not in out:
				out.append(y[0])
	if "whole_fish" not in out:
		out.append("whole_fish")
	return out
