class_name CreatureFamilies
extends RefCounted
## How wild (not yet rescued) creatures behave and how you catch them.
##
## Every species belongs to one of eight behaviour families. The shared brain
## (scripts/creatures/creature_brain.gd) reads the family's numbers below, so
## tuning a family changes every species in it. To give one species its own
## numbers, add it to SPECIES_TWEAKS (only the keys you list are changed).
##
## To add a family: add an entry to FAMILIES (copy the closest one), give it a
## "style" the brain knows (hop, run, hide, swim, climb, shell, fly), then map
## species to it in FAMILY_OF. tests/smoke_creatures.gd fails when a species
## in SpeciesDB.all_ids() has no family.

## Species id -> family id. Every species must be listed.
const FAMILY_OF := {
	# Hopper birds: flutter off in short hops. Crouch and creep up.
	"puffin": "hopper", "kittiwake": "hopper", "herring_gull": "hopper", "pigeon": "hopper",
	"chough": "hopper", "swift": "hopper", "gannet": "hopper", "red_footed_booby": "hopper",
	"bar_headed_goose": "hopper", "sparkfinch": "hopper", "brown_pelican": "hopper",
	"grey_heron": "hopper", "bittern": "hopper", "golden_eagle": "hopper",
	"cloudgrazer": "hopper", "driftbell": "hopper",
	# Burrowers: curl up or hunker down. Wait quietly, or lure with food.
	"hedgehog": "burrower", "badger": "burrower", "marmot": "burrower", "fennec": "burrower",
	"cragling": "burrower",
	# Runners: sprint off and circle back. Toss food and let them come.
	"fox_cub": "runner", "roe_fawn": "runner", "mountain_hare": "runner", "roadrunner": "runner",
	"camel_calf": "runner", "kitefox": "runner",
	# Swimmers: head for the water. Cut them off from the shore.
	"grey_seal": "swimmer", "otter": "swimmer", "eider": "swimmer", "green_turtle": "swimmer",
	"water_vole": "swimmer", "kettle_newt": "swimmer", "mallard": "swimmer",
	# Climbers: scramble up rocks. Bring a treat.
	"red_squirrel": "climber", "ibex_kid": "climber", "sunsail_gecko": "climber", "cogmouse": "climber",
	# Shell and crawl: hide in their shell. Just pick them up (they pinch).
	"hermit_crab": "shell", "bellshell_crab": "shell", "desert_tortoise": "shell",
	"pond_turtle": "shell", "rainsnail": "shell", "sandglass_beetle": "shell",
	# Night flyers: doze by day (easy), wary at night (stay still).
	"pipistrelle": "night", "tawny_owl": "night", "flying_fox": "night", "lanternwing": "night",
	"burrowing_owl": "night",
	# Legendary: need the lure satchel plus a clue; each has one trick.
	"hollowhorn": "legendary", "mistwader": "legendary", "reefback": "legendary",
	"sundial_tortoise": "legendary", "starmane": "legendary", "windloom_ray": "legendary",
	"dawn_heron": "legendary",
}

## Numbers per family. Speeds in m/s (player: walk 5, sprint 8.5, crouch ~2.3).
##   style: how it gets away (hop, run, hide, swim, climb, shell, fly).
##   wander_speed / flee_speed: ambling about / running away.
##   home_radius: stays this close to where it was found (m).
##   notice_radius: how far it hears a sprinting player (m). Walking is ~3/4
##     of it, standing still ~1/3, crouching ~1/8 (times crouch_mult).
##   crouch_mult: how much crouching still counts (1 = normal, 2 = crouching
##     barely helps).
##   alert_rate: how fast its alarm fills while it hears you (per second, at
##     point-blank range). Alarm drains by calm_rate per second. At 0.35 it
##     looks up ("?"), at 1.0 it runs or hides ("!").
##   stamina: seconds of fleeing before it is worn out (tired = easy catch).
##   tired_time: how long it stays worn out.
##   lure: how strongly tossed food draws it (0 = not at all, 1 = from 16 m).
##   step_height: highest ledge it walks up (m). Climbers go higher.
##   catch_anyway: true = can always be picked up (it just pinches).
##   hint: the goal line's catching tip; {crouch} {toss} {interact} show keys.
const FAMILIES := {
	"hopper": {
		"style": "hop", "wander_speed": 0.7, "flee_speed": 3.2, "home_radius": 14.0,
		"notice_radius": 9.0, "crouch_mult": 0.8, "alert_rate": 3.0, "calm_rate": 0.4,
		"stamina": 9.0, "tired_time": 7.0, "lure": 0.4, "step_height": 0.5, "catch_anyway": false,
		"hint": "The %s is skittish: crouch ({crouch}) and creep up slowly.",
		"slip": "The %s flutters out of your hands and hops away!",
		"dodge": "You lunge... the %s flaps off with a squawk. Try crouching ({crouch}).",
	},
	"burrower": {
		"style": "hide", "wander_speed": 0.55, "flee_speed": 2.2, "home_radius": 12.0,
		"notice_radius": 8.0, "crouch_mult": 1.0, "alert_rate": 2.6, "calm_rate": 0.3,
		"stamina": 6.0, "tired_time": 7.0, "lure": 1.0, "step_height": 0.45, "catch_anyway": false,
		"hint": "The %s hides when startled: stay still and quiet, or toss food ({toss}).",
		"slip": "The %s squirms free and bustles off, grumbling!",
		"dodge": "The %s curls into a prickly ball. Ouch! Wait quietly until it uncurls.",
	},
	"runner": {
		"style": "run", "wander_speed": 0.9, "flee_speed": 5.4, "home_radius": 18.0,
		"notice_radius": 13.0, "crouch_mult": 1.6, "alert_rate": 3.2, "calm_rate": 0.35,
		"stamina": 8.0, "tired_time": 7.0, "lure": 1.0, "step_height": 0.6, "catch_anyway": false,
		"hint": "The %s is too quick to chase: toss food ({toss}) and let it come to you.",
		"slip": "The %s twists free and bolts!",
		"dodge": "Whoosh! The %s darts away before you get close. Toss it some food ({toss}).",
	},
	"swimmer": {
		"style": "swim", "wander_speed": 0.6, "flee_speed": 2.6, "home_radius": 16.0,
		"notice_radius": 9.0, "crouch_mult": 1.0, "alert_rate": 2.8, "calm_rate": 0.35,
		"stamina": 9.0, "tired_time": 7.0, "lure": 0.5, "step_height": 0.5, "catch_anyway": false,
		"hint": "The %s heads for the water when scared: cut it off from the shore.",
		"slip": "The %s slithers out of your arms with a wet plop!",
		"dodge": "Splosh! The %s slips past you. Get between it and the water.",
	},
	"climber": {
		"style": "climb", "wander_speed": 0.75, "flee_speed": 3.6, "home_radius": 14.0,
		"notice_radius": 10.0, "crouch_mult": 1.2, "alert_rate": 3.0, "calm_rate": 0.35,
		"stamina": 8.0, "tired_time": 7.0, "lure": 1.0, "step_height": 2.6, "catch_anyway": false,
		"hint": "The %s scrambles up high when scared: toss a treat ({toss}) to bring it down.",
		"slip": "The %s scrambles up your arm and leaps away!",
		"dodge": "The %s scurries out of reach and scolds you from up high. Try a treat ({toss}).",
	},
	"shell": {
		"style": "shell", "wander_speed": 0.35, "flee_speed": 0.9, "home_radius": 8.0,
		"notice_radius": 6.0, "crouch_mult": 1.0, "alert_rate": 2.4, "calm_rate": 0.3,
		"stamina": 10.0, "tired_time": 5.0, "lure": 0.3, "step_height": 0.4, "catch_anyway": true,
		"hint": "The %s just hides in its shell: walk up and pick it up ({interact}). Mind the pinch!",
		"slip": "The %s tumbles out of your hands. Bonk!",
		"dodge": "",
	},
	"night": {
		"style": "fly", "wander_speed": 0.5, "flee_speed": 3.0, "home_radius": 12.0,
		"notice_radius": 12.0, "crouch_mult": 0.6, "alert_rate": 3.0, "calm_rate": 0.4,
		"stamina": 8.0, "tired_time": 7.0, "lure": 0.3, "step_height": 0.5, "catch_anyway": false,
		"hint": "The %s dozes by day: sneak up while it sleeps. At night, crouch ({crouch}) and keep still.",
		"slip": "The %s flutters out of your hands into the air!",
		"dodge": "The %s flits off into the dark. Crouch ({crouch}) and keep still.",
	},
	"legendary": {
		"style": "run", "wander_speed": 0.6, "flee_speed": 3.4, "home_radius": 20.0,
		"notice_radius": 14.0, "crouch_mult": 1.4, "alert_rate": 2.4, "calm_rate": 0.3,
		"stamina": 12.0, "tired_time": 6.0, "lure": 1.0, "step_height": 0.8, "catch_anyway": false,
		"needs_lure": true,
		"hint": "The %s won't let you near: bring the lure satchel, learn its clue, then toss food ({toss}).",
		"slip": "The %s shrugs you off with ancient dignity.",
		"dodge": "The %s regards you calmly... and is simply somewhere else. It needs the lure satchel and its clue.",
	},
}

## Each legendary's one special trick (see creature_brain.gd _do_trick):
##   blink: vanishes and reappears elsewhere nearby when startled.
##   glide: lifts into the air out of reach while alarmed.
##   dive: heads into the water like a swimmer.
##   shell: hunkers down in its shell; only food brings it out.
const LEGENDARY_TRICK := {
	"hollowhorn": "blink", "mistwader": "blink", "starmane": "blink",
	"windloom_ray": "glide", "dawn_heron": "glide",
	"reefback": "dive", "sundial_tortoise": "shell",
}

## Per-species changes to the family numbers (only the keys given).
const SPECIES_TWEAKS := {
	# The very first patient: a little more forgiving.
	"puffin": {"notice_radius": 8.0, "alert_rate": 2.6},
	"camel_calf": {"flee_speed": 4.6},
	"desert_tortoise": {"wander_speed": 0.25},
	"rainsnail": {"wander_speed": 0.15, "flee_speed": 0.3},
	"sandglass_beetle": {"wander_speed": 0.4},
}

## Used for a species missing from FAMILY_OF (the test catches those).
const DEFAULT_FAMILY := "hopper"


static func family_of(species_id: String) -> String:
	return FAMILY_OF.get(species_id, "")


## The family numbers for a species, with its own tweaks and legendary trick.
static func params(species_id: String) -> Dictionary:
	var fam := family_of(species_id)
	if fam == "":
		fam = DEFAULT_FAMILY
	var p: Dictionary = (FAMILIES[fam] as Dictionary).duplicate()
	p["family"] = fam
	var tweaks: Dictionary = SPECIES_TWEAKS.get(species_id, {})
	for k in tweaks:
		p[k] = tweaks[k]
	if fam == "legendary":
		var trick: String = LEGENDARY_TRICK.get(species_id, "blink")
		p["trick"] = trick
		if trick == "dive":
			p["style"] = "swim"
		elif trick == "shell":
			p["style"] = "hide"
	return p


## Species ids in SpeciesDB-like list `ids` that have no family (should be none).
static func unmapped(ids: Array) -> Array:
	return ids.filter(func(id: Variant) -> bool: return not FAMILY_OF.has(str(id)))


## Fills {crouch}, {toss}, {interact} (any action) with the bound key, as
## plain text (for the goal line and messages).
static func keys(text: String) -> String:
	var out := text
	var loop := Engine.get_main_loop() as SceneTree
	var settings: Node = loop.root.get_node_or_null("Settings") if loop else null
	for action in ["crouch", "toss", "interact", "sprint", "jump"]:
		var tag := "{%s}" % action
		if out.find(tag) < 0:
			continue
		var key: String = {"crouch": "C", "toss": "F", "interact": "E", "sprint": "Shift", "jump": "Space"}[action]
		if settings and settings.has_method("key_name") and InputMap.has_action(action):
			var named := str(settings.call("key_name", action))
			if named != "" and named != "?":
				key = named
		out = out.replace(tag, key)
	return out
