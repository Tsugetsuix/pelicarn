class_name UpgradesDB
extends RefCounted
## Ship upgrades, the seas they open, and the crew's daily jobs.

## In the order shown at the workbench.
const UPGRADES := [
	{"id": "enclosure_2", "name": "Second enclosure", "supplies": 2, "reputation": 0,
		"text": "Room for two patients at once."},
	{"id": "galley", "name": "Galley", "supplies": 3, "reputation": 0,
		"text": "A little kitchen cabin. Bo the cook joins the crew, has a daily job for you, and feeds any patient you forgot by 10:00."},
	{"id": "crows_nest", "name": "Crow's nest", "supplies": 3, "reputation": 1,
		"text": "A lookout post on the mast. The world map shows where injured creatures are."},
	{"id": "fog_lantern", "name": "Fog lantern", "supplies": 4, "reputation": 2,
		"text": "A bright lantern on the beak to find the way through the Mistbank into the Greenmantle Sea."},
	{"id": "steam_boiler", "name": "Steam boiler", "supplies": 8, "reputation": 6, "future": true,
		"text": "Drives the propellers through the windless Stillwater into the Sunspill Sea."},
	{"id": "brass_plating", "name": "Brass hull plating", "supplies": 10, "reputation": 10, "future": true,
		"text": "Protects the hull through the drifting ice of the Ice Gate into the Frostcrown Sea."},
	{"id": "storm_sails", "name": "Storm sails and bigger gasbag", "supplies": 12, "reputation": 15, "future": true,
		"text": "Climbs through the Cloudwall storm front up to the Skyreach."},
]

const SEAS := {
	"hearthwater": {"name": "Hearthwater Sea", "barrier": "", "upgrade": ""},
	"greenmantle": {"name": "Greenmantle Sea", "barrier": "the Mistbank", "upgrade": "fog_lantern"},
	"sunspill": {"name": "Sunspill Sea", "barrier": "the Stillwater", "upgrade": "steam_boiler"},
	"frostcrown": {"name": "Frostcrown Sea", "barrier": "the Ice Gate", "upgrade": "brass_plating"},
	"skyreach": {"name": "The Skyreach", "barrier": "the Cloudwall", "upgrade": "storm_sails"},
}

## Daily crew jobs. type "repair": check `points` job points around the ship.
## type "fetch": talk to the NPC `from`, then come back.
const JOBS := {
	"nell": {
		"type": "repair", "points": 3, "reward": 2, "title": "Tighten the bolts",
		"offer": ["Morning! Pelicarn's rattling again. Three fittings have worked loose.", "Could you check them for me? Look for the blue sparkles around the ship. I'll pay you in supplies."],
		"waiting": "Still a few loose fittings out there. Look for the blue sparkles.",
		"done": ["That's the rattle gone. Here, two crates of supplies for your trouble."],
		"after": "All tight for today. Come back tomorrow, there's always something.",
	},
	"bo": {
		"type": "fetch", "from": "maren", "reward": 2, "title": "Fetch fresh fish",
		"offer": ["Ah, a helping hand! I'm out of fresh fish for the crew's supper.", "Old Maren on Puffin Isle always keeps a bucket for me. Could you fetch it?"],
		"waiting": "Any luck with Maren's fish bucket?",
		"handover": ["For Bo? Of course. Here's a bucket of this morning's catch.", "Tell him the big one's for the cat."],
		"done": ["Lovely, fresh as anything! Take these supplies, and thank you."],
		"after": "Supper's sorted. See you tomorrow!",
	},
}


static func upgrade(id: String) -> Dictionary:
	for u in UPGRADES:
		if u.id == id:
			return u
	return {}
