class_name SpeciesDB
extends RefCounted
## All species data in one place. Add a new species by adding an entry here.
##
## Each need has:
##   archive: what the archive says once the need is a confirmed entry.
##   clue:    what the player notes when finding the clue in the habitat.
##   known_at_start: true if the archive already knows it on the first rescue.

const SPECIES := {
	"puffin": {
		"name": "Atlantic puffin",
		"scene": "res://scenes/props/injured_puffin.tscn",
		"intro": "A small seabird with a bright, striped beak. Lives on grassy sea cliffs and dives for fish.",
		"needs": {
			"food": {
				"label": "Food",
				"archive": "Favourite food: sand eels. Feed it once a day.",
				"clue": "",
				"known_at_start": true,
			},
			"shelter": {
				"label": "Shelter",
				"archive": "Shelters in a dark burrow. Build it a burrow nook.",
				"clue": "Burrows dug into the grassy slope, lined with dry grass. Puffins shelter underground.",
				"known_at_start": false,
			},
			"bath": {
				"label": "Bathing",
				"archive": "Bathes in seawater to keep its feathers waterproof. Fill its basin with seawater.",
				"clue": "Puffins bob and splash in the sea by the rocks, keeping their feathers waterproof.",
				"known_at_start": false,
			},
			"bedtime": {
				"label": "Bedtime",
				"archive": "Settles down at dusk. Keep its space dim and quiet in the evening.",
				"clue": "At dusk the puffins all fly home to their burrows at once and go quiet.",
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
