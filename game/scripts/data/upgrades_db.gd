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
	{"id": "steam_boiler", "name": "Steam boiler", "supplies": 8, "reputation": 6,
		"text": "Drives the propellers through the windless Stillwater into the Sunspill Sea."},
	{"id": "brass_plating", "name": "Brass hull plating", "supplies": 10, "reputation": 10,
		"text": "Protects the hull through the drifting ice of the Ice Gate into the Frostcrown Sea."},
	{"id": "storm_sails", "name": "Storm sails and bigger gasbag", "supplies": 12, "reputation": 15,
		"text": "Climbs through the Cloudwall storm front up to the Skyreach."},
	# Ship rooms (built on an aft deck behind the workshop and galley).
	{"id": "enclosure_3", "name": "Third enclosure", "supplies": 6, "reputation": 4,
		"text": "A third pen at the front of the deck, by the helm. Three patients at once."},
	{"id": "sick_bay", "name": "Sick bay", "supplies": 5, "reputation": 3,
		"text": "A cabin with a treatment table. Dr. Ada the vet joins the crew: every patient in care heals faster, and she has a daily job."},
	{"id": "map_room", "name": "Map room", "supplies": 5, "reputation": 5,
		"text": "A cabin full of charts. Juno the cartographer joins: the world map shows which islands still hide species you haven't found."},
	# Tools for the rescue team, by the size of the creature.
	{"id": "binoculars", "name": "Binoculars", "supplies": 3, "reputation": 1, "kind": "tool",
		"text": "Spot injured creatures from far away: a marker floats above each one on the island you're on."},
	{"id": "carry_crate", "name": "Carry crate", "supplies": 3, "reputation": 1, "kind": "tool",
		"text": "A padded crate for medium-sized creatures like gulls, ducks and fox cubs."},
	{"id": "rescue_cart", "name": "Rescue cart", "supplies": 6, "reputation": 6, "kind": "tool",
		"text": "A cart with a stretcher for large creatures like seal pups, turtles and eagles."},
	{"id": "lure_satchel", "name": "Lure satchel", "supplies": 9, "reputation": 12, "kind": "tool",
		"text": "Favourite treats and a soft halter, to coax the huge legendary creatures to follow you aboard."},
	# Tools that free legendary creatures caught in old wreckage (RestoreDB.LEGENDS).
	{"id": "rigging_knife", "name": "Rigging knife", "supplies": 4, "reputation": 6, "kind": "tool",
		"text": "A hooked blade for old rigging, ropes and sailcloth. Some legends are tangled up in them."},
	{"id": "chain_cutters", "name": "Chain cutters", "supplies": 5, "reputation": 8, "kind": "tool",
		"text": "Long-handled cutters that bite through rusty mooring and anchor chains."},
	{"id": "pry_bar", "name": "Pry bar", "supplies": 6, "reputation": 10, "kind": "tool",
		"text": "A heavy brass bar to lever up fallen rocks and branches without hurting what's underneath."},
]

## Which tool a creature of each size needs to be carried aboard.
const CARRY_TOOL := {"medium": "carry_crate", "large": "rescue_cart", "huge": "lure_satchel"}

## Honours: titles the crew earns with reputation.
const RANKS := [
	[0, "Deckhand"], [5, "Carer"], [15, "Warden"], [30, "Ranger"], [50, "Sky Keeper"], [80, "Legend of the Pelicarn"],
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
		"type": "fetch", "from": "maren", "needs": "galley", "reward": 2, "title": "Fetch fresh fish",
		"offer": ["Ah, a helping hand! I'm out of fresh fish for the crew's supper.", "Old Maren on Puffin Isle always keeps a bucket for me. Could you fetch it?"],
		"waiting": "Any luck with Maren's fish bucket?",
		"handover": ["For Bo? Of course. Here's a bucket of this morning's catch.", "Tell him the big one's for the cat."],
		"done": ["Lovely, fresh as anything! Take these supplies, and thank you."],
		"after": "Supper's sorted. See you tomorrow!",
	},
	"ada": {
		"type": "fetch", "from": "gullrock_guide", "needs": "sick_bay", "reward": 3, "title": "Fetch seaweed salve",
		"offer": ["Hello! I'm Ada. Patients heal faster with a bit of proper medicine.", "Agnes, the lighthouse keeper on Gullrock Skerries, brews a seaweed salve for me. Could you collect today's jar?"],
		"waiting": "Any luck with Agnes's salve?",
		"handover": ["Ada's salve? Here, fresh this morning. Mind, it smells like low tide."],
		"done": ["Perfect, that's the stuff. Here's something for the supply stores."],
		"after": "All stocked up. The patients are in good hands.",
	},
	"juno": {
		"type": "fetch", "from": "saltmere_guide", "needs": "map_room", "reward": 3, "title": "Collect sailors' sightings",
		"offer": ["Ah, a runner! I'm Juno. Every chart needs news from sailors.", "Tam the harbourmaster in Saltmere keeps a log of what the boats have seen. Would you bring me today's page?"],
		"waiting": "Tam's log page, have you got it?",
		"handover": ["For Juno? Here's today's page. Three gull sightings and a very confused seal."],
		"done": ["Wonderful, I'll mark these on the charts. Supplies for you."],
		"after": "The charts are up to date. Come back tomorrow.",
	},
}


static func rank_for(reputation: int) -> String:
	var title: String = RANKS[0][1]
	for r in RANKS:
		if reputation >= r[0]:
			title = r[1]
	return title


static func next_rank(reputation: int) -> Array:
	for r in RANKS:
		if reputation < r[0]:
			return r
	return []


static func upgrade(id: String) -> Dictionary:
	for u in UPGRADES:
		if u.id == id:
			return u
	return {}
