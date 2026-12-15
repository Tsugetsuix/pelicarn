class_name InjuryDB
extends RefCounted
## Injury and sickness cases (Romke, 2026-12-13: "there should be a gimmick for
## each injury or sickness case we encounter").
##
## Every hurt (not healthy) creature gets one case. The case decides:
##   1. the short first-aid moment in the field before you can carry it
##      (field_aid.gd + field_aid_ui.gd), and
##   2. which game it gets at the treatment table (treatment_ui.gd).
## It also shows on the animal without words (field_aid.gd builds the cue).
##
## To add a case: an entry in CASES (copy the closest one). A new field game
## needs a branch in field_aid_ui.gd; a new table game one in treatment_ui.gd.
## Numbers marked "guess" wait for a playtest.

## id -> case.
##   name:      short name for the notebook and messages.
##   goal:      how the goal line describes it ("A puffin <goal>").
##   spotted:   the message when someone first sees it (%s = animal).
##   verb:      the prompt for the first-aid moment (%s = animal).
##   done:      message after the first aid (%s = animal).
##   hint:      the catching tip while it is still loose (%s = animal).
##   field:     field game id (see field_aid_ui.gd).
##   table:     treatment table game at intake (bandage, thorns, medicine, wash).
##   check_up:  treatment table game at the mid-recovery check-up.
##   table_title: title of the intake game at the table.
##   cue:       what you see on the animal (loops, droop, limp, thorns, smear,
##              shiver, mud); see field_aid.gd.
##   cue_until: "aid" = the cue goes once the first aid is done (the line is
##              cut, it is dug out); "table" = it stays until the intake
##              treatment at the table.
##   families:  behaviour families (creature_families.gd) it can happen to.
##   sizes:     creature sizes it can happen to.
##   weight:    how common it is among the cases that fit (relative).
##   brain:     changes to the family's numbers while it is loose (numbers
##              multiply, true/false replace). "pinned" = it can't run away,
##              it struggles on the spot (cornered) when scared.
const CASES := {
	"tangled": {
		"name": "Tangled in fishing line", "goal": "tangled in fishing line",
		"spotted": "That %s is caught in fishing line!",
		"verb": "Free the %s from the fishing line",
		"done": "Snip, snip... the %s is free of the line!",
		"hint": "The %s is caught in fishing line and can't get away. Go and help it ({interact}).",
		"field": "untangle", "table": "thorns", "check_up": "medicine",
		"table_title": "Pick out the last bits of line",
		"cue": "loops", "cue_until": "aid",
		"families": ["hopper", "swimmer", "shell", "night", "legendary"],
		"sizes": ["small", "medium", "large"], "weight": 3.0,
		"brain": {"pinned": true},
	},
	"hurt_wing": {
		"name": "Hurt wing", "goal": "with a hurt wing",
		"spotted": "That %s has a hurt wing!",
		"verb": "Fold the %s's wing against its body",
		"done": "Wing folded and held snug. Into the basket with the %s, gently.",
		"hint": "",
		"field": "splint", "table": "bandage", "check_up": "medicine",
		"table_title": "Wrap the wing",
		"cue": "droop", "cue_until": "table",
		"families": ["hopper", "night", "legendary"],
		"sizes": ["small", "medium", "large", "huge"], "weight": 3.0,
		# guess: a hurt wing makes it a slower runner.
		"brain": {"flee_speed": 0.75},
	},
	"hurt_leg": {
		"name": "Hurt leg", "goal": "with a hurt leg",
		"spotted": "That %s is limping!",
		"verb": "Splint the %s's leg",
		"done": "A twig splint, tied snug. Into the basket with the %s, gently.",
		"hint": "",
		"field": "splint", "table": "bandage", "check_up": "medicine",
		"table_title": "Wrap the leg",
		"cue": "limp", "cue_until": "table",
		"families": ["runner", "climber", "burrower", "swimmer", "legendary"],
		"sizes": ["small", "medium", "large", "huge"], "weight": 3.0,
		# guess: limping runs slower and tires sooner.
		"brain": {"flee_speed": 0.7, "stamina": 0.7},
	},
	"thorns": {
		"name": "Full of thorns", "goal": "full of thorns",
		"spotted": "That %s is full of thorns!",
		"verb": "Calm the %s so it lets you near",
		"done": "The %s breathes with you and settles in the basket.",
		"hint": "",
		"field": "soothe", "table": "thorns", "check_up": "bandage",
		"table_title": "Pull the thorns",
		"cue": "thorns", "cue_until": "table",
		"families": ["burrower", "runner", "climber", "hopper"],
		"sizes": ["small", "medium", "large"], "weight": 2.0,
		"brain": {},
	},
	"oiled": {
		"name": "Oiled", "goal": "covered in oil",
		"spotted": "That %s is covered in oil!",
		"verb": "Wrap the %s in a towel",
		"done": "Wrapped up snug in the towel. The %s stops struggling.",
		"hint": "",
		"field": "towel", "table": "wash", "check_up": "medicine",
		"table_title": "Wash off the oil",
		"cue": "smear", "cue_until": "table",
		"families": ["hopper", "swimmer", "shell", "legendary"],
		"sizes": ["small", "medium", "large", "huge"], "weight": 2.0,
		# guess: oil weighs it down, so it tires sooner.
		"brain": {"stamina": 0.7},
	},
	"chilled": {
		"name": "Sick and chilled", "goal": "shivering with a chill",
		"spotted": "That %s is shivering!",
		"verb": "Warm the %s up in a blanket",
		"done": "The %s stops shivering in the warm blanket.",
		"hint": "",
		"field": "warm", "table": "medicine", "check_up": "wash",
		"table_title": "Give the medicine",
		"cue": "shiver", "cue_until": "table",
		"families": ["hopper", "burrower", "runner", "swimmer", "climber", "shell", "night", "legendary"],
		"sizes": ["small", "medium", "large", "huge"], "weight": 1.5,
		# guess: a sick animal has little strength to run.
		"brain": {"stamina": 0.6, "flee_speed": 0.85},
	},
	"stuck": {
		"name": "Stuck", "goal": "stuck in the mud",
		"spotted": "That %s is stuck in the mud!",
		"verb": "Lever the %s out",
		"done": "Heave... out it comes! The %s is free.",
		"hint": "The %s is stuck fast and can't get away. Lever it out ({interact}).",
		"field": "lever", "table": "bandage", "check_up": "wash",
		"table_title": "Wrap the scrapes",
		"cue": "mud", "cue_until": "aid",
		"families": ["burrower", "runner", "swimmer", "shell", "climber", "legendary"],
		"sizes": ["small", "medium", "large", "huge"], "weight": 2.0,
		"brain": {"pinned": true},
	},
}

## The very first patient of a species always has this case, so the guided
## first rescue (a puffin) is the same for everyone.
const FIRST_CASE := {"puffin": "hurt_wing"}

## Seconds a field game lasts once its clock starts (guess).
const FIELD_DURATION := 10.0
## Give up waiting for a field result after this long (a player who left).
## The game waits up to 20 s for a first input, then runs 10 s.
const FIELD_TIMEOUT := 45.0
## A helper must stay this close to the animal.
const HELP_RANGE := 3.2
## A helper makes the field game this much easier (0..1 ease).
const HELP_EASE := 0.4
## How much a small animal still wriggles after the first aid:
## a clumsy try (score 0) to a perfect one (score 1). guess
const WRIGGLE_CLUMSY := 0.45
const WRIGGLE_GOOD := 0.05
## How much calmer (0..1) a good first aid makes it at the treatment table,
## and how much less calm a clumsy one (score 0.5 = no change). guess
const TABLE_CALM_FROM_AID := 0.3


static func has_case(id: String) -> bool:
	return CASES.has(id)


static func get_case(id: String) -> Dictionary:
	return CASES.get(id, {})


static func all_ids() -> Array:
	return CASES.keys()


## The field game for a case ("" if none).
static func field_game(id: String) -> String:
	return str(get_case(id).get("field", ""))


## Which game the treatment table plays: "intake" -> the case's table game,
## "mid" -> its check-up game. Old patients without a case get one from
## their species (the way it worked before cases).
static func table_game(id: String, due: String, species_id: String) -> String:
	var c := get_case(id)
	if not c.is_empty():
		return str(c.table if due == "intake" else c.check_up)
	var games := ["bandage", "thorns", "medicine"]
	var first := absi(hash(species_id)) % games.size()
	return games[first] if due == "intake" else games[(first + 1) % games.size()]


## The title the treatment table shows for this case and game ("" = default).
static func table_title(id: String, due: String) -> String:
	if due != "intake":
		return ""
	return str(get_case(id).get("table_title", ""))


## Cases that can happen to this species (by its family and size).
static func cases_for(species_id: String) -> Array:
	var family := str(CreatureFamilies.FAMILY_OF.get(species_id, ""))
	var size := str(SpeciesDB.get_species(species_id).get("size", "small"))
	var out: Array = []
	for id in CASES:
		var c: Dictionary = CASES[id]
		if family in c.families and size in c.sizes:
			out.append(id)
	return out


## Picks a case for a new patient. Same seed, same case (deterministic).
static func pick(species_id: String, seed_value: int, first_of_species: bool = false) -> String:
	if first_of_species and FIRST_CASE.has(species_id):
		return str(FIRST_CASE[species_id])
	var options := cases_for(species_id)
	if options.is_empty():
		return "chilled"
	var total := 0.0
	for id in options:
		total += float(CASES[id].weight)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var roll := rng.randf() * total
	for id in options:
		roll -= float(CASES[id].weight)
		if roll <= 0.0:
			return str(id)
	return str(options[-1])


## The family's brain numbers changed for this case (see "brain" above).
## Once the first aid is done a pinned animal is free again.
static func brain_mods(id: String, aided: bool) -> Dictionary:
	var mods: Dictionary = get_case(id).get("brain", {}).duplicate()
	if aided:
		mods.erase("pinned")
	return mods


## True while the cue should show on the animal.
static func cue_visible(id: String, aided: bool, treatments: int) -> bool:
	var c := get_case(id)
	if c.is_empty():
		return false
	if str(c.get("cue_until", "aid")) == "aid":
		return not aided
	return treatments == 0


## Wriggle (0..1) of a small animal lifted right after a first aid that scored `score`.
static func wriggle_after(score: float) -> float:
	return lerpf(WRIGGLE_CLUMSY, WRIGGLE_GOOD, clampf(score, 0.0, 1.0))
