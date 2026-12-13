extends Node
## The crew's progress (autoload "Progress"): supplies, reputation, ship
## upgrades, daily crew jobs and daily gathering spots.

signal changed

## Reputation earned per release, by rarity.
const REPUTATION_FOR := {"common": 1, "uncommon": 2, "rare": 3, "legendary": 5}
const RELEASE_GIFT := 2

var supplies: int = 0
var reputation: int = 0
var built: Array = []
## crew id -> {"state": "none"|"active"|"ready"|"done", "points": [names]}
var jobs: Dictionary = {}
## gathering spot id -> day it was last used
var gathered: Dictionary = {}
## Seas where every species has been discovered.
var charted: Array = []
## True once every creature is found and every sea is open (the ending).
var completed: bool = false

## Seas of the hand-made species (catalogue species carry their own "ocean").
const HOME_SEA := {
	"puffin": "hearthwater", "hedgehog": "greenmantle",
	"brown_pelican": "sunspill", "hermit_crab": "sunspill", "fennec": "sunspill",
	"desert_tortoise": "sunspill", "burrowing_owl": "sunspill",
	"marmot": "frostcrown", "chough": "frostcrown", "cragling": "frostcrown",
}
const CHART_BONUS := 5


func _ready() -> void:
	GameClock.hour_changed.connect(_on_hour_changed)


func reset() -> void:
	supplies = 0
	reputation = 0
	built = []
	jobs = {}
	gathered = {}
	charted = []
	completed = false
	changed.emit()


# --- Supplies, reputation, upgrades ------------------------------------------

func add_supplies(n: int) -> void:
	supplies += n
	changed.emit()


func on_release(species_id: String) -> void:
	var rarity: String = SpeciesDB.get_species(species_id).get("rarity", "common")
	var rep: int = REPUTATION_FOR.get(rarity, 1)
	reputation += rep
	supplies += RELEASE_GIFT
	changed.emit()
	Events.notify("The locals send a thank-you gift: +%d supplies. Reputation +%d." % [RELEASE_GIFT, rep])
	var old_rank := UpgradesDB.rank_for(reputation - rep)
	var new_rank := UpgradesDB.rank_for(reputation)
	if new_rank != old_rank:
		Events.notify("The crew's honours grow: you are now known as %s!" % new_rank)
	check_milestones()


# --- Completion ------------------------------------------------------------------

static func sea_of(species_id: String) -> String:
	if HOME_SEA.has(species_id):
		return HOME_SEA[species_id]
	return SpeciesDB.get_species(species_id).get("ocean", "")


static func species_in_sea(sea_id: String) -> Array:
	return SpeciesDB.all_ids().filter(func(id): return sea_of(id) == sea_id)


func released(species_id: String) -> bool:
	var archive: Node = get_tree().root.get_node("Archive")
	return int(archive.data.get(species_id, {}).get("rescues", 0)) > 0


## How many species of a sea (or all, with "") have been released.
func released_count(sea_id: String = "") -> int:
	var ids: Array = SpeciesDB.all_ids() if sea_id == "" else species_in_sea(sea_id)
	return ids.filter(func(id): return released(id)).size()


func discovered(species_id: String) -> bool:
	return get_tree().root.get_node("Archive").is_discovered(species_id)


## How many species of a sea (or all, with "") have been discovered.
func discovered_count(sea_id: String = "") -> int:
	var ids: Array = SpeciesDB.all_ids() if sea_id == "" else species_in_sea(sea_id)
	return ids.filter(func(id): return discovered(id)).size()


func seas_open() -> int:
	return UpgradesDB.SEAS.keys().filter(func(s): return can_enter_sea(s)).size()


## Charts finished seas and checks for the ending. Called after each release
## and each new discovery. The game is complete once every species has been
## discovered and every sea is open (helping them home is the deeper,
## optional layer: it earns supplies and reputation).
func check_milestones() -> void:
	for sea_id in UpgradesDB.SEAS:
		if sea_id in charted:
			continue
		var ids := species_in_sea(sea_id)
		if not ids.is_empty() and discovered_count(sea_id) == ids.size():
			charted.append(sea_id)
			supplies += CHART_BONUS
			Events.notify("Sea charted: every creature of the %s is in your field notebook! The harbours send %d supplies." % [UpgradesDB.SEAS[sea_id].name, CHART_BONUS])
	if not completed and discovered_count() == SpeciesDB.all_ids().size() and seas_open() == UpgradesDB.SEAS.size():
		completed = true
		Events.ending_reached.emit()
	changed.emit()


func is_built(id: String) -> bool:
	return id in built


## "" if it can be built, otherwise why not.
func why_not(id: String) -> String:
	var u := UpgradesDB.upgrade(id)
	if is_built(id):
		return "Built"
	if u.get("future", false):
		return "Coming in a later version"
	if reputation < u.reputation:
		return "Needs reputation %d" % u.reputation
	if supplies < u.supplies:
		return "Needs %d supplies" % u.supplies
	return ""


func build(id: String) -> bool:
	if not multiplayer.is_server():
		get_node("/root/Net").request_build(id)  # co-op: the host builds
		return false
	if why_not(id) != "":
		return false
	var u := UpgradesDB.upgrade(id)
	supplies -= u.supplies
	built.append(id)
	changed.emit()
	Events.notify("Built: %s!" % u.name)
	return true


func affordable_upgrade() -> Dictionary:
	for u in UpgradesDB.UPGRADES:
		if why_not(u.id) == "":
			return u
	return {}


## Whether Pelicarn can sail into a sea.
func can_enter_sea(sea_id: String) -> bool:
	var up: String = UpgradesDB.SEAS.get(sea_id, {}).get("upgrade", "")
	return up == "" or is_built(up)


# --- Crew jobs ----------------------------------------------------------------

func job(crew_id: String) -> Dictionary:
	if not jobs.has(crew_id):
		jobs[crew_id] = {"state": "none", "points": []}
	return jobs[crew_id]


func start_job(crew_id: String) -> void:
	var j := job(crew_id)
	j.state = "active"
	j.points = []
	changed.emit()


func complete_job(crew_id: String) -> void:
	var j := job(crew_id)
	j.state = "done"
	add_supplies(UpgradesDB.JOBS[crew_id].reward)


## For "fetch" jobs: is someone waiting for this NPC to hand something over?
func fetch_job_from(npc_id: String) -> String:
	for crew_id in UpgradesDB.JOBS:
		var data: Dictionary = UpgradesDB.JOBS[crew_id]
		if data.type == "fetch" and data.from == npc_id and job(crew_id).state == "active":
			return crew_id
	return ""


func mark_point(crew_id: String, point: String) -> void:
	var j := job(crew_id)
	if point not in j.points:
		j.points.append(point)
		changed.emit()


func job_points_left(crew_id: String) -> int:
	return UpgradesDB.JOBS[crew_id].get("points", 0) - job(crew_id).points.size()


## Crew that joins with a room (Bo, Ada, Juno) is only aboard once it's built.
func crew_has_joined(crew_id: String) -> bool:
	var needs: String = UpgradesDB.JOBS.get(crew_id, {}).get("needs", "")
	return needs == "" or is_built(needs)


## Whether a creature of this size can be carried with the tools built so far.
func can_carry(size: String) -> bool:
	var tool: String = UpgradesDB.CARRY_TOOL.get(size, "")
	return tool == "" or is_built(tool)


## A crewmate with a job to offer or hand in, for the goal line.
func crew_with_open_job() -> String:
	for crew_id in UpgradesDB.JOBS:
		if not crew_has_joined(crew_id):
			continue
		var s: String = job(crew_id).state
		if s == "none" or s == "ready" or (s == "active" and crew_id == "nell" and job_points_left("nell") <= 0):
			return crew_id
	return ""


# --- Gathering ------------------------------------------------------------------

func can_gather(spot_id: String) -> bool:
	return int(gathered.get(spot_id, 0)) < GameClock.day


func gather(spot_id: String, amount: int) -> void:
	gathered[spot_id] = GameClock.day
	add_supplies(amount)


# --- Daily routine --------------------------------------------------------------

func _on_hour_changed(hour: int) -> void:
	if not multiplayer.is_server():
		return  # co-op: the host runs the daily routine and syncs the result
	if hour == 7:
		# New day, new jobs.
		for crew_id in jobs:
			if jobs[crew_id].state == "done":
				jobs[crew_id].state = "none"
		changed.emit()
	elif hour == 10 and is_built("galley"):
		_bo_feeds_patients()


func _bo_feeds_patients() -> void:
	for c in get_tree().get_nodes_in_group("creature"):
		if c.state != Creature.State.WILD and c.enclosure != null and not c.fed_today:
			Events.notify("Bo noticed the %s hadn't eaten and fed it." % c.species_short_name())
			c.feed(c.enclosure.settings.food)


# --- Saving -----------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {"supplies": supplies, "reputation": reputation, "built": built, "jobs": jobs, "gathered": gathered,
		"charted": charted, "completed": completed}


func from_dict(d: Dictionary) -> void:
	supplies = int(d.get("supplies", 0))
	reputation = int(d.get("reputation", 0))
	built = d.get("built", [])
	jobs = d.get("jobs", {})
	gathered = d.get("gathered", {})
	charted = d.get("charted", [])
	completed = bool(d.get("completed", false))
	changed.emit()


## Turns a built-or-not part of the ship on or off: visibility, collisions,
## and whether its stations and people can be used.
static func set_node_active(node: Node, active: bool) -> void:
	if node is Node3D:
		node.visible = active
	if node is CSGShape3D and node.get_meta("had_collision", node.use_collision):
		node.set_meta("had_collision", true)
		node.use_collision = active
	if node is CollisionObject3D:
		if not node.has_meta("layer"):
			node.set_meta("layer", node.collision_layer)
		node.collision_layer = node.get_meta("layer") if active else 0
	if node.has_method("get_prompt"):
		if active:
			node.add_to_group("interactable")
		else:
			node.remove_from_group("interactable")
	if node.has_method("patient"):
		if active:
			node.add_to_group("enclosure")
		else:
			node.remove_from_group("enclosure")
	for child in node.get_children():
		set_node_active(child, active)
