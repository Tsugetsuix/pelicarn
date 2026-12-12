class_name SpeciesDB
extends RefCounted
## All species data in one place. Add a new species by adding an entry here.
##
## Each need has:
##   setting / value: the enclosure setting that meets it (see enclosure.gd).
##   archive: what the archive says once the need is a confirmed entry.
##   clue:    what the player notes when finding the clue in the habitat.
##   known_at_start: true if the archive already knows it on the first rescue.

const SPECIES := {
	"puffin": {
		"name": "Atlantic puffin",
		"rarity": "common",
		"scene": "res://scenes/props/injured_puffin.tscn",
		"intro": "A small seabird with a bright, striped beak. Lives on grassy sea cliffs and dives for fish.",
		"needs": {
			"food": {
				"label": "Food", "setting": "food", "value": "fish",
				"archive": "Favourite food: sand eels. Feed it once a day.",
				"clue": "",
				"known_at_start": true,
			},
			"shelter": {
				"label": "Shelter", "setting": "nook", "value": "burrow",
				"archive": "Shelters in a dark burrow. Build it a burrow nook.",
				"clue": "Burrows dug into the grassy slope, lined with dry grass. Puffins shelter underground.",
				"known_at_start": false,
			},
			"bath": {
				"label": "Bathing", "setting": "basin", "value": "sea",
				"archive": "Bathes in seawater to keep its feathers waterproof. Fill its basin with seawater.",
				"clue": "Puffins bob and splash in the sea by the rocks, keeping their feathers waterproof.",
				"known_at_start": false,
			},
			"bedtime": {
				"label": "Bedtime", "setting": "lamp", "value": "dusk",
				"archive": "Settles down at dusk. Dim the lamp at dusk.",
				"clue": "At dusk the puffins all fly home to their burrows at once and go quiet.",
				"known_at_start": false,
			},
		},
	},
	"hedgehog": {
		"name": "European hedgehog",
		"rarity": "uncommon",
		"scene": "res://scenes/props/injured_hedgehog.tscn",
		"intro": "A small, spiny mammal of hedges and woodland edges. Only one record: a sighting on Bramble Isle.",
		"needs": {
			"food": {
				"label": "Food", "setting": "food", "value": "insects",
				"archive": "Eats beetles and worms. Feed it once a day.",
				"clue": "Beetle shells and snuffle marks all around the rotten log. Something has been feasting here.",
				"known_at_start": false,
			},
			"shelter": {
				"label": "Shelter", "setting": "nook", "value": "leaves",
				"archive": "Nests in piles of dry leaves. Give it a leaf pile.",
				"clue": "Flattened, still-warm leaf piles under the bushes. Something small sleeps in here.",
				"known_at_start": false,
			},
			"water": {
				"label": "Water", "setting": "basin", "value": "fresh",
				"archive": "Drinks fresh water. Fill its basin with fresh water.",
				"clue": "Tiny tracks lead down to the edge of the pond and back.",
				"known_at_start": false,
			},
			"bedtime": {
				"label": "Bedtime", "setting": "lamp", "value": "day",
				"archive": "Sleeps by day and wakes at night. Dim the lamp by day.",
				"clue": "In the dark, a hedgehog snuffles past, hunting beetles. They sleep all day and come out at night.",
				"known_at_start": false,
			},
		},
	},
}


static func get_species(id: String) -> Dictionary:
	return SPECIES.get(id, {})


static func need_ids(id: String) -> Array:
	return get_species(id).get("needs", {}).keys()


static func need(id: String, need_id: String) -> Dictionary:
	return get_species(id).get("needs", {}).get(need_id, {})


## The need that a given enclosure setting covers for this species ("" if none).
static func need_for_setting(id: String, setting: String) -> String:
	for need_id in need_ids(id):
		if need(id, need_id).get("setting", "") == setting:
			return need_id
	return ""
