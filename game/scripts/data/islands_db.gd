class_name IslandsDB
extends RefCounted
## Islands that are built from data by scripts/world/wild_island.gd.
## (Puffin Isle, Bramble Isle, Shell Cay, Redrock Basin and Frostbell Ridge
## are built by hand or by their own scripts.)
##
## Each island: name, sea, position (island centre; the ship's anchor is 80 m
## towards +z), theme (look of the land, see island_terrain.gd), guide
## (the local who gives hints), supplies (daily gathering spot) and the
## species that live there (catalogue ids, up to 8).

const ISLANDS := {
	"gullrock": {
		"name": "Gullrock Skerries", "sea": "hearthwater", "position": Vector3(-330, 0, 330),
		"theme": "cliffs",
		"description": "Hearthwater Sea. Wave-beaten stacks full of seabirds, with seals on the rocks below.",
		"guide": {"name": "Agnes, lighthouse keeper", "coat": "2f4f6f", "hat": "d8d8d8",
			"intro": "Welcome to the skerries! I keep the light and count the birds. Something always needs a hand out here."},
		"supplies": "Washed-up rope",
		"species": ["eider", "kittiwake", "gannet", "grey_seal", "otter", "bellshell_crab"],
	},
	"saltmere": {
		"name": "Saltmere Harbour", "sea": "hearthwater", "position": Vector3(300, 0, 640),
		"theme": "harbour",
		"description": "Hearthwater Sea. A busy little harbour town. Gulls on the roofs, pigeons on the square.",
		"guide": {"name": "Tam, harbourmaster", "coat": "7a2f2f", "hat": "1f2a44",
			"intro": "Ahoy! Folk here are always finding critters in odd places. Have a look round the quay, the roofs and the old clock tower."},
		"supplies": "Spare crates",
		"species": ["herring_gull", "pigeon", "fox_cub", "pipistrelle", "swift", "cogmouse"],
	},
	"hollowwood": {
		"name": "Hollowwood", "sea": "greenmantle", "position": Vector3(-420, 0, -900),
		"theme": "woodland",
		"description": "Greenmantle Sea. An old oak wood. Woodcutters say something huge walks there at dusk.",
		"guide": {"name": "Bram, woodcutter", "coat": "4f6b2f", "hat": "8a5a2b",
			"intro": "Mind the roots! This wood is older than anyone remembers. I'll tell you what I've seen."},
		"supplies": "Fallen branches",
		"species": ["red_squirrel", "tawny_owl", "badger", "roe_fawn", "lanternwing", "hollowhorn"],
	},
	"reedmarsh": {
		"name": "Reedmarsh Flats", "sea": "greenmantle", "position": Vector3(400, 0, -950),
		"theme": "marsh",
		"description": "Greenmantle Sea. Reeds, pools and mist. Listen for the booming in the reeds.",
		"guide": {"name": "Wynn, reed cutter", "coat": "5d6b3a", "hat": "c9b26b",
			"intro": "Careful, the ground's soft. The marsh is full of life if you're quiet and patient."},
		"supplies": "Cut reeds",
		"species": ["mallard", "grey_heron", "water_vole", "bittern", "pond_turtle", "kettle_newt", "mistwader"],
	},
	"coral_isles": {
		"name": "Coral Isles", "sea": "sunspill", "position": Vector3(1000, 0, -200),
		"theme": "reef",
		"description": "Sunspill Sea. Warm reefs and palm groves. Turtles nest on the beaches.",
		"guide": {"name": "Mele, reef diver", "coat": "1f8a8a", "hat": "f2c14e",
			"intro": "Hello! The reef is generous, but storms wash all sorts up. Let me tell you what's been seen lately."},
		"supplies": "Driftwood planks",
		"species": ["green_turtle", "red_footed_booby", "flying_fox", "sunsail_gecko", "reefback"],
	},
	"dune_spur": {
		"name": "Dune Spur", "sea": "sunspill", "position": Vector3(1000, 0, 520),
		"theme": "badlands",
		"description": "Sunspill Sea. Dunes and red rock past the basin. Hot by day, alive at night.",
		"guide": {"name": "Zahra, caravan scout", "coat": "b5652e", "hat": "efe3c2",
			"intro": "Drink some water first! Out here the animals hide from the heat. Look early or late."},
		"supplies": "Old caravan boards",
		"species": ["roadrunner", "camel_calf", "sandglass_beetle", "sundial_tortoise"],
	},
	"eagle_crags": {
		"name": "Eagle Crags", "sea": "frostcrown", "position": Vector3(-1000, 0, -320),
		"theme": "peaks",
		"description": "Frostcrown Sea. Sheer crags above the snowfields. Eagles circle the summit.",
		"guide": {"name": "Sigrun, mountain guide", "coat": "3b5a7a", "hat": "d94f4f",
			"intro": "Cold, isn't it? Stay on the path. The crags have some shy residents, and one that might be a legend."},
		"supplies": "Pine logs",
		"species": ["ibex_kid", "golden_eagle", "mountain_hare", "starmane"],
	},
	"cloudreach": {
		"name": "Cloudreach Isles", "sea": "skyreach", "position": Vector3(-700, 170, 560),
		"theme": "sky",
		"description": "The Skyreach. Floating islands high above the seas, wrapped in cloud.",
		"guide": {"name": "Ilo, sky shepherd", "coat": "6b5fa8", "hat": "f5f0ff",
			"intro": "You made it through the Cloudwall! Up here the wind does strange things. So do the creatures."},
		"supplies": "Windfall cloudwood",
		"species": ["bar_headed_goose", "cloudgrazer", "driftbell", "sparkfinch", "kitefox", "rainsnail", "windloom_ray", "dawn_heron"],
	},
}

## Sea order for the world map.
const SEA_ORDER := ["hearthwater", "greenmantle", "sunspill", "frostcrown", "skyreach"]

## Species of the hand-built islands (the ones above list their own).
const HAND_ISLANDS := {
	"puffin_isle": ["puffin"], "bramble_isle": ["hedgehog"], "shell_cay": ["brown_pelican", "hermit_crab"],
	"redrock": ["fennec", "desert_tortoise", "burrowing_owl"], "frostbell": ["marmot", "chough", "cragling"],
}


static func species_of_island(island_id: String) -> Array:
	if ISLANDS.has(island_id):
		return ISLANDS[island_id].species
	return HAND_ISLANDS.get(island_id, [])
