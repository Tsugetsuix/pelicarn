class_name CreatureNatures
extends RefCounted
## Personalities ("natures") of creatures, and how wild groups get along.
##
## Every creature (patients and healthy wildlife) has one nature, rolled by
## the host when it appears and kept in the save and in co-op records
## (`creature.nature`). Legendary creatures have none: they are one of a kind
## already. A nature changes three things, and is shown only by behaviour,
## never by a popup:
##   wild:  numbers on top of the behaviour family (creature_families.gd), e.g.
##          a shy one hears you from further, a greedy one comes for treats.
##   care:  what helps it heal best in its pen (`care_mult`), e.g. a playful
##          one wants company, a grumpy one wants a swept pen. Gentle: about
##          -15% to +20% of the night's recovery, never a fail.
##   pen:   how it acts in its pen (care_mood.gd `_nature_idle`): a shy one
##          shrinks away when you come close, a greedy one begs, and so on.
## The pen's record (empty-handed E on its nook or basin) names the nature.
##
## To add a nature: an entry in NATURES (copy the closest), a case in
## care_mult(), a case in care_mood.gd `_nature_idle()` and, if it has its own
## wish, an icon in care_icons.gd and a bubble in care_mood.gd `_issues()`.

## Each nature:
##   word:    what the pen's record calls it.
##   seems:   one line for the pen's record (how to spot it, what it likes).
##   weight:  how common it is (relative).
##   wild:    multipliers on the family numbers (any key of FAMILIES).
##   social:  multipliers on how often it starts each group activity
##            ("join" scales all of them).
##   ease:    treatment table: added to how calm it lies (-0.3..+0.3).
##   wriggle: added to how much it squirms when picked up in the wild.
const NATURES := {
	"shy": {
		"word": "Shy", "weight": 1.0,
		"seems": "Shy: it shrinks away when you come close. A snug, right nook helps it most.",
		"wild": {"notice_radius": 1.3, "calm_rate": 0.8},
		"social": {"join": 0.4},
		"ease": -0.1, "wriggle": 0.1,
	},
	"greedy": {
		"word": "Greedy", "weight": 1.0,
		"seems": "Greedy: it begs whenever you're near. A tossed treat in its pen ({toss}) makes its day.",
		"wild": {"lure": 1.6, "notice_radius": 0.9},
		"social": {"squabble": 1.5},
		"ease": 0.0, "wriggle": 0.0,
	},
	"playful": {
		"word": "Playful", "weight": 1.0,
		"seems": "Playful: it bounces about when someone's near. Keep it company for a while each day.",
		"wild": {"stamina": 0.8, "wander_speed": 1.2},
		"social": {"play": 3.0, "join": 1.4},
		"ease": -0.05, "wriggle": 0.15,
	},
	"sleepy": {
		"word": "Sleepy", "weight": 1.0,
		"seems": "Sleepy: it nods off all the time. Getting its lamp right matters most.",
		"wild": {"alert_rate": 0.75, "flee_speed": 0.85},
		"social": {"groom": 1.5, "join": 0.7},
		"ease": 0.15, "wriggle": -0.1,
	},
	"grumpy": {
		"word": "Grumpy", "weight": 0.8,
		"seems": "Grumpy: it turns its back on you. It can't stand a messy pen, so keep it swept.",
		"wild": {"calm_rate": 1.4, "alert_rate": 1.1},
		"social": {"squabble": 3.0, "groom": 0.4, "play": 0.5},
		"ease": -0.15, "wriggle": 0.25,
	},
	"brave": {
		"word": "Curious", "weight": 0.9,
		"seems": "Curious: it watches everything you do and comes over for a look. Easy on the treatment table.",
		"wild": {"notice_radius": 0.75, "alert_rate": 0.85},
		"social": {"squabble": 1.3, "play": 1.3},
		"ease": 0.25, "wriggle": 0.0,
	},
}

## Care: seconds of company (a player within COMPANY_RANGE m of its pen spot)
## a playful patient wants each day.
const COMPANY_GOAL := 30.0
const COMPANY_RANGE := 4.0
## Wishes in the bubble show from this hour (so mornings aren't a to-do list).
const WISH_FROM_HOUR := 9.0

## How often wild groups do things together (per check, per pair) and what
## each family likes to do. Group activities:
##   groom:    two sit face to face and nuzzle (preening, grooming).
##   play:     a chase in little circles, swapping who chases.
##   squabble: they puff up and hop at each other; one gives way and scurries off.
##   huddle:   at bedtime they go to sleep snuggled up next to each other.
##   flock:    when one takes fright, its group mates nearby flee with it.
const SOCIAL := {
	"hopper": {"groom": 1.0, "squabble": 0.8, "play": 0.3, "huddle": true, "flock": true},
	"burrower": {"groom": 1.0, "squabble": 0.6, "play": 0.6, "huddle": true, "flock": false},
	"runner": {"play": 1.2, "squabble": 0.5, "groom": 0.5, "huddle": true, "flock": true},
	"swimmer": {"play": 1.0, "groom": 0.8, "squabble": 0.3, "huddle": true, "flock": true},
	"climber": {"play": 1.2, "squabble": 0.8, "groom": 0.4, "huddle": false, "flock": false},
	"shell": {"squabble": 0.4, "huddle": false, "flock": false},
	"night": {"groom": 0.8, "squabble": 0.3, "huddle": true, "flock": true},
	"legendary": {"huddle": false, "flock": false},
}
const ACTIVITIES := ["groom", "play", "squabble"]


## A nature for a new creature ("" for legendaries). `rng` may be null.
static func pick(species_id: String, rng: RandomNumberGenerator = null) -> String:
	if CreatureFamilies.family_of(species_id) == "legendary":
		return ""
	var total := 0.0
	for k in NATURES:
		total += float(NATURES[k].weight)
	var roll := (rng.randf() if rng else randf()) * total
	for k in NATURES:
		roll -= float(NATURES[k].weight)
		if roll <= 0.0:
			return k
	return "shy"


static func word(nature: String) -> String:
	return str(NATURES.get(nature, {}).get("word", ""))


## One line for the pen's record ("" when it has no nature).
static func seems(nature: String) -> String:
	return CreatureFamilies.keys(str(NATURES.get(nature, {}).get("seems", "")))


## Changes a creature's family numbers (CreatureFamilies.params) for its nature.
static func apply(p: Dictionary, nature: String) -> void:
	var wild: Dictionary = NATURES.get(nature, {}).get("wild", {})
	for k in wild:
		if p.has(k):
			p[k] = float(p[k]) * float(wild[k])
	if nature == "greedy" and p.has("lure"):
		# Even birds that barely look at food come for a treat.
		p["lure"] = maxf(float(p.lure), 0.6)
	p["nature"] = nature


static func ease(nature: String) -> float:
	return float(NATURES.get(nature, {}).get("ease", 0.0))


static func extra_wriggle(nature: String) -> float:
	return float(NATURES.get(nature, {}).get("wriggle", 0.0))


## How keen a creature of this family and nature is on a group activity.
static func social_weight(family: String, nature: String, activity: String) -> float:
	var fam: Dictionary = SOCIAL.get(family, {})
	var nat: Dictionary = NATURES.get(nature, {}).get("social", {})
	return float(fam.get(activity, 0.0)) * float(nat.get(activity, 1.0)) * float(nat.get("join", 1.0))


static func flocks(family: String) -> bool:
	return bool(SOCIAL.get(family, {}).get("flock", false))


static func huddles(family: String) -> bool:
	return bool(SOCIAL.get(family, {}).get("huddle", false))


## Care: the night's recovery multiplier for a patient's nature, from what
## its pen was like (`creature`: a Creature in care). 1.0 = no change.
static func care_mult(creature: Node) -> float:
	var nature := str(creature.get("nature"))
	var sid := str(creature.get("species_id"))
	match nature:
		"shy":
			return 1.2 if _need_met(creature, sid, "nook") else 0.85
		"sleepy":
			return 1.2 if _need_met(creature, sid, "lamp") else 0.85
		"greedy":
			return 1.2 if bool(creature.get("treat_today")) else 1.0
		"playful":
			return 1.2 if float(creature.get("company")) >= COMPANY_GOAL else 0.9
		"grumpy":
			var pen: Node = creature.get("enclosure")
			var clean: bool = pen != null and pen.has_method("is_clean") and bool(pen.call("is_clean"))
			if clean:
				return 1.2
			return 1.0 if pen != null and pen.has_method("mess_count") and int(pen.call("mess_count")) == 0 else 0.85
	return 1.0


## True when the pen meets the species' need that uses `setting` (true when
## the species has no such need).
static func _need_met(creature: Node, sid: String, setting: String) -> bool:
	var pen: Node = creature.get("enclosure")
	for need_id in SpeciesDB.need_ids(sid):
		var n := SpeciesDB.need(sid, need_id)
		if str(n.get("setting", "")) == setting:
			return pen != null and bool(pen.call("meets", setting, str(n.get("value", ""))))
	return true
