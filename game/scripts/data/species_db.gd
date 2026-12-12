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
	"brown_pelican": {
		"name": "Brown pelican",
		"scene": "res://scenes/props/injured_brown_pelican.tscn",
		"intro": "A big seabird with a stretchy throat pouch. Dives for fish. The crew are always glad to see one.",
		"rarity": "common",
		"needs": {
			"food": {
				"label": "Food", "setting": "food", "value": "whole_fish",
				"archive": "Favourite food: small oily fish. Feed it once a day.",
				"clue": "Pelicans dive bill-first into the shoals, then tip the water out of their pouches.",
				"known_at_start": true,
			},
			"shelter": {
				"label": "Shelter", "setting": "nook", "value": "high_branch",
				"archive": "Roosts on high branches. Give it a high branch.",
				"clue": "Pelicans perched in a row on the mangrove tops, wings half open to dry.",
				"known_at_start": false,
			},
			"bath": {
				"label": "Bathing", "setting": "basin", "value": "sea",
				"archive": "Bathes in seawater. Fill its basin with seawater.",
				"clue": "Pelicans dip and splash in the lagoon, then shake their heads hard.",
				"known_at_start": false,
			},
			"bedtime": {
				"label": "Bedtime", "setting": "lamp", "value": "dusk",
				"archive": "Settles at dusk. Keep its space dim in the evening.",
				"clue": "At dusk the pelicans glide in low lines to the mangroves and settle for the night.",
				"known_at_start": false,
			},
		},
	},
	"hermit_crab": {
		"name": "Caribbean hermit crab",
		"scene": "res://scenes/props/injured_hermit_crab.tscn",
		"intro": "A land crab with one big purple claw. Carries a borrowed shell and swaps it for a bigger one as it grows.",
		"rarity": "common",
		"needs": {
			"food": {
				"label": "Food", "setting": "food", "value": "berries",
				"archive": "Favourite food: fallen fruit. Feed it once a day.",
				"clue": "Hermit crabs crowd round a fallen mango under the palms.",
				"known_at_start": true,
			},
			"shelter": {
				"label": "Shelter", "setting": "nook", "value": "spare_shells",
				"archive": "Needs a bigger shell to move into. Give it a tray of spare shells.",
				"clue": "A line of crabs waiting by an empty shell, each trying it on in turn.",
				"known_at_start": false,
			},
			"bath": {
				"label": "Bathing", "setting": "basin", "value": "sea",
				"archive": "Dips in seawater to keep its gills damp. Fill its basin with seawater.",
				"clue": "Crabs wander down to the tideline and sit in the shallow wash of the waves.",
				"known_at_start": false,
			},
			"bedtime": {
				"label": "Bedtime", "setting": "lamp", "value": "day",
				"archive": "Comes out at night. Keep its space dark and quiet from 06:00 to 18:00.",
				"clue": "After dark, from 20:00, the whole beach clicks and rustles with crabs.",
				"known_at_start": false,
			},
		},
	},
	"fennec": {
		"name": "Fennec fox",
		"scene": "res://scenes/props/injured_fennec.tscn",
		"intro": "A tiny desert fox with enormous ears that help it stay cool and hear insects under the sand.",
		"rarity": "common",
		"needs": {
			"food": {
				"label": "Food", "setting": "food", "value": "insects",
				"archive": "Favourite food: beetles and crickets. Feed it once a day.",
				"clue": "Little dug-out pits in the sand where something hunted for beetles in the night.",
				"known_at_start": true,
			},
			"shelter": {
				"label": "Shelter", "setting": "nook", "value": "burrow",
				"archive": "Sleeps in a cool burrow by day. Build it a burrow nook.",
				"clue": "A sandy burrow under a bush, with several entrances and tiny prints at each one.",
				"known_at_start": false,
			},
			"bath": {
				"label": "Bathing", "setting": "basin", "value": "dust_bath",
				"archive": "Cleans its fur by rolling in sand. Give it a dust bath.",
				"clue": "Rolled patches in the soft sand near the burrows, with a few pale hairs.",
				"known_at_start": false,
			},
			"bedtime": {
				"label": "Bedtime", "setting": "lamp", "value": "day",
				"archive": "Sleeps through the hot day. Keep its space dark from 06:00 to 18:00.",
				"clue": "The dunes are still all day. After dark, from 19:00, little foxes trot out to hunt.",
				"known_at_start": false,
			},
		},
	},
	"desert_tortoise": {
		"name": "Desert tortoise",
		"scene": "res://scenes/props/injured_desert_tortoise.tscn",
		"intro": "A slow, high-domed tortoise that digs burrows to escape the heat. Can go a long time without water.",
		"rarity": "uncommon",
		"needs": {
			"food": {
				"label": "Food", "setting": "food", "value": "fresh_greens",
				"archive": "Favourite food: grasses, wildflowers and cactus pads. Feed it once a day.",
				"clue": "Wildflowers bitten off neatly at the same low height along the gully.",
				"known_at_start": false,
			},
			"shelter": {
				"label": "Shelter", "setting": "nook", "value": "burrow",
				"archive": "Digs a burrow to escape the heat. Build it a burrow nook.",
				"clue": "Half-moon shaped holes dug under the bushes, just the shape of a tortoise shell.",
				"known_at_start": false,
			},
			"water": {
				"label": "Water", "setting": "basin", "value": "shallow_dish",
				"archive": "Soaks and drinks in shallow water after rain. Give it a shallow water dish.",
				"clue": "After rain, tortoises sit in shallow puddles in the rock, drinking for a long time.",
				"known_at_start": false,
			},
			"bedtime": {
				"label": "Bedtime", "setting": "lamp", "value": "early_nights",
				"archive": "Goes to bed early. Keep its space dim from 16:00 to 08:00.",
				"clue": "By 16:00 the tortoises have all crawled back into their burrows.",
				"known_at_start": false,
			},
		},
	},
	"burrowing_owl": {
		"name": "Burrowing owl",
		"scene": "res://scenes/props/injured_burrowing_owl.tscn",
		"intro": "A small, long-legged owl that lives in burrows in open, dry ground.",
		"rarity": "common",
		"needs": {
			"food": {
				"label": "Food", "setting": "food", "value": "insects",
				"archive": "Favourite food: beetles and grasshoppers. Feed it once a day.",
				"clue": "Shiny beetle wing cases scattered round a burrow entrance.",
				"known_at_start": true,
			},
			"shelter": {
				"label": "Shelter", "setting": "nook", "value": "burrow",
				"archive": "Lives underground in an old burrow. Build it a burrow nook.",
				"clue": "An owl peeping out of an old burrow in the flat ground, then ducking back in.",
				"known_at_start": false,
			},
			"bath": {
				"label": "Bathing", "setting": "basin", "value": "dust_bath",
				"archive": "Cleans its feathers in dust. Give it a dust bath.",
				"clue": "Small dusty scrapes beside the burrows, scattered with tiny feathers.",
				"known_at_start": false,
			},
			"bedtime": {
				"label": "Bedtime", "setting": "lamp", "value": "shade_at_noon",
				"archive": "Busy at dawn and dusk. Keep its space quiet from 11:00 to 16:00 and after midnight.",
				"clue": "The owls hunt at dawn and dusk. In the midday heat, from 11:00 to 16:00, they stay inside.",
				"known_at_start": false,
			},
		},
	},
	"marmot": {
		"name": "Alpine marmot",
		"scene": "res://scenes/props/injured_marmot.tscn",
		"intro": "A plump, sociable ground squirrel of mountain meadows. Families whistle to warn each other.",
		"rarity": "common",
		"needs": {
			"food": {
				"label": "Food", "setting": "food", "value": "fresh_greens",
				"archive": "Favourite food: fresh grasses and meadow flowers. Feed it once a day.",
				"clue": "Marmots sit up in the meadow, munching flower heads held in their front paws.",
				"known_at_start": true,
			},
			"shelter": {
				"label": "Shelter", "setting": "nook", "value": "burrow",
				"archive": "Lives in a burrow. Build it a burrow nook.",
				"clue": "Round burrow holes among the boulders, with fresh soil and dry grass at the doorways.",
				"known_at_start": false,
			},
			"water": {
				"label": "Water", "setting": "basin", "value": "shallow_dish",
				"archive": "Drinks from snowmelt pools. Give it a shallow water dish.",
				"clue": "Marmots lapping at a clear little pool of snowmelt beside the path.",
				"known_at_start": false,
			},
			"bedtime": {
				"label": "Bedtime", "setting": "lamp", "value": "early_nights",
				"archive": "Goes to bed early. Keep its space dim from 16:00 to 08:00.",
				"clue": "By 16:00 the meadow is empty. The marmots have all gone underground.",
				"known_at_start": false,
			},
		},
	},
	"chough": {
		"name": "Alpine chough",
		"scene": "res://scenes/props/injured_chough.tscn",
		"intro": "A glossy black crow with a yellow beak and red legs. Plays on mountain winds in noisy flocks.",
		"rarity": "common",
		"needs": {
			"food": {
				"label": "Food", "setting": "food", "value": "insects",
				"archive": "Favourite food: insects and berries. Feed it once a day.",
				"clue": "Choughs probe the meadow turf for grubs and beetles.",
				"known_at_start": true,
			},
			"shelter": {
				"label": "Shelter", "setting": "nook", "value": "rock_ledge",
				"archive": "Roosts on cliff ledges. Give it a high rock ledge.",
				"clue": "A cliff face streaked white where the choughs roost on its ledges and in its cracks.",
				"known_at_start": false,
			},
			"bath": {
				"label": "Bathing", "setting": "basin", "value": "fresh",
				"archive": "Bathes in fresh water. Fill its basin with fresh water.",
				"clue": "Choughs splash in a snowmelt puddle by the hut, one at a time.",
				"known_at_start": false,
			},
			"bedtime": {
				"label": "Bedtime", "setting": "lamp", "value": "dusk",
				"archive": "Settles at dusk. Keep its space dim in the evening.",
				"clue": "At dusk the flock tumbles down into the crags with a last burst of calls.",
				"known_at_start": false,
			},
		},
	},
	"cragling": {
		"name": "Whistling cragling",
		"scene": "res://scenes/props/injured_cragling.tscn",
		"intro": "A round, fluffy, rock-grey creature the size of a teapot, with a long snout. Whistles like a steam valve when the weather turns.",
		"rarity": "rare",
		"needs": {
			"food": {
				"label": "Food", "setting": "food", "value": "lichen",
				"archive": "Eats rock lichen. Leave it a dish of lichen each day.",
				"clue": "Bare, scraped patches on the boulders where the orange lichen has been nibbled off.",
				"known_at_start": false,
			},
			"shelter": {
				"label": "Shelter", "setting": "nook", "value": "rock_den",
				"archive": "Lives in narrow cracks in the rock. Give it a rocky den.",
				"clue": "Deep cracks in the boulders, the edges worn smooth and fluffy with grey hair.",
				"known_at_start": false,
			},
			"bath": {
				"label": "Bathing", "setting": "basin", "value": "snow_bank",
				"archive": "Cleans its fur by rolling in fresh snow. Give it a snow bank.",
				"clue": "Little rolling marks in the fresh snow, with grey fluff left behind.",
				"known_at_start": false,
			},
			"bedtime": {
				"label": "Bedtime", "setting": "lamp", "value": "early_nights",
				"archive": "Goes to bed early. Keep its space dim from 16:00 to 08:00.",
				"clue": "The whistling stops by 16:00, when the sun leaves the scree and the rocks cool.",
				"known_at_start": false,
			},
		},
	},
}


static func get_species(id: String) -> Dictionary:
	if SPECIES.has(id):
		return SPECIES[id]
	return SpeciesCatalogue.SPECIES.get(id, {})


## Every species in the game: the hand-tuned ones here, then the catalogue.
static func all_ids() -> Array:
	var ids: Array = SPECIES.keys()
	for id in SpeciesCatalogue.SPECIES:
		if id not in ids:
			ids.append(id)
	return ids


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
