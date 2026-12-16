extends Node
## The crew's progress (autoload "Progress"): supplies, reputation, ship
## upgrades, daily crew jobs, gathering spots (supply piles and forage) and
## the fresh food and medicine the crew has gathered (`pantry`, `medicine`).

signal changed
## Nell finished a ship part overnight (host only; clients see `order`
## go back to "" through the progress section).
signal part_finished(id: String)

## Reputation earned per release, by rarity.
const REPUTATION_FOR := {"common": 1, "uncommon": 2, "rare": 3, "legendary": 5}
const RELEASE_GIFT := 2

var supplies: int = 0
var reputation: int = 0
var built: Array = []
## crew id -> {"state": "none"|"active"|"ready"|"done", "points": [names]}
var jobs: Dictionary = {}
## gathering spot id (supply piles and forage spots) -> absolute game hour
## (day * 24 + hour) when it is ready again. Spots not listed have never been
## picked: ForageDB.START_SPREAD staggers their first ripening. (Saves from
## before 2026-12-15 stored a day number here, which reads as "ready now".)
var gathered: Dictionary = {}
## Fresh food gathered on the islands, waiting in the pantry: food -> count.
var pantry: Dictionary = {}
## Medicine herbs in Dr. Ada's chest: herb -> count (ForageDB.MEDICINES).
var medicine: Dictionary = {}
## Seas where every species has been discovered.
var charted: Array = []
## True once every creature is found and every sea is open (the ending).
var completed: bool = false
## The ship part Nell is building tonight ("" = none), and when it was
## ordered (absolute game hours: day * 24 + hour). See UpgradesDB.FINISH_HOUR.
var order: String = ""
var order_at: float = 0.0
## The part Nell finished this morning (for the morning note), and the day.
var finished: String = ""
var finished_day: int = 0
## Seas whose barrier the ship has flown through (the barrier stays up,
## passable, until the first crossing; scripts/world/sky.gd).
var crossed: Array = []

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
	pantry = {}
	medicine = {}
	charted = []
	completed = false
	order = ""
	order_at = 0.0
	finished = ""
	finished_day = 0
	crossed = []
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
	if order == id:
		return "Nell is building it tonight"
	if u.get("future", false):
		return "Coming in a later version"
	if reputation < u.reputation:
		return "Needs reputation %d" % u.reputation
	if supplies < u.supplies:
		return "Needs %d supplies" % u.supplies
	if order != "" and UpgradesDB.is_overnight(id):
		return "Nell is busy tonight"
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


## The workbench's button: tools are handed over at once, ship parts are
## paid now and built overnight by Nell (UpgradesDB.is_overnight).
func order_upgrade(id: String) -> bool:
	if not multiplayer.is_server():
		get_node("/root/Net").request_build(id)  # co-op: the host takes the order
		return false
	if UpgradesDB.upgrade(id).is_empty():
		return false
	var why := why_not(id)
	if why != "":
		Events.notify(why)  # e.g. a friend ordered something else a moment ago
		return false
	if not UpgradesDB.is_overnight(id):
		return build(id)
	var u := UpgradesDB.upgrade(id)
	supplies -= int(u.supplies)
	order = id
	order_at = _now_hours()
	changed.emit()
	Events.notify("Nell rolls up her sleeves: \"Leave the %s to me. I'll work on it tonight, it'll be ready in the morning.\"" % str(u.name).to_lower())
	return true


func is_ordered(id: String) -> bool:
	return order != "" and order == id


## Host: Nell finishes tonight's part (called at FINISH_HOUR, or by tests).
func finish_order() -> bool:
	if order == "":
		return false
	var id := order
	order = ""
	order_at = 0.0
	if not is_built(id):
		built.append(id)
	finished = id
	finished_day = GameClock.day
	changed.emit()
	# No toast: the morning note says it (MorningReport, "Nell finished ...").
	part_finished.emit(id)
	return true


func _now_hours() -> float:
	return float(GameClock.day) * 24.0 + GameClock.time_of_day


func _order_due() -> bool:
	return order != "" and _now_hours() - order_at >= UpgradesDB.ORDER_MIN_HOURS


## Host: the ship flew through a sea's barrier for the first time.
func mark_crossed(sea_id: String) -> void:
	if sea_id in crossed:
		return
	crossed.append(sea_id)
	changed.emit()


func has_crossed(sea_id: String) -> bool:
	return sea_id in crossed


func affordable_upgrade() -> Dictionary:
	for u in UpgradesDB.UPGRADES:
		if why_not(u.id) == "":
			return u
	return {}


## How reputation is earned, in one short line for the workshop (read from
## the real sources: on_release with REPUTATION_FOR, and Restoration._mend
## with RestoreDB.REP_PER_PATCH / REP_PER_ISLAND).
static func reputation_sources() -> String:
	return "Reputation grows when you help animals home (+%d to +%d) and mend islands (+%d a patch)." % [
		int(REPUTATION_FOR.common), int(REPUTATION_FOR.legendary), RestoreDB.REP_PER_PATCH]


## The next thing only reputation stands in the way of, while supplies are
## piling up: nothing can be ordered now, and the upgrade with the lowest
## reputation still needed is already paid for. {} otherwise.
func next_reputation_step() -> Dictionary:
	if not affordable_upgrade().is_empty() or order != "":
		return {}
	var best: Dictionary = {}
	for u in UpgradesDB.UPGRADES:
		if is_built(u.id) or u.get("future", false) or reputation >= int(u.reputation):
			continue
		if best.is_empty() or int(u.reputation) < int(best.reputation):
			best = u
	if best.is_empty() or supplies < int(best.supplies):
		return {}
	return best


## One short line naming the next reputation step (goal line, morning note),
## or "" when there is none.
func next_reputation_line() -> String:
	var u := next_reputation_step()
	if u.is_empty():
		return ""
	return "Reputation %d opens the %s: help an animal home or mend an island." % [int(u.reputation), str(u.name).to_lower()]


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


## The first evening keeps the old jobs. From day two the host picks.
func job_offered(crew_id: String) -> bool:
	var deck := get_tree().get_first_node_in_group("deck_jobs")
	return not Tutorial.guide_leading() and (GameClock.day == 1 or (deck != null and deck.open(crew_id)))


## A crewmate with a job to offer or hand in, for the goal line.
func crew_with_open_job() -> String:
	for crew_id in UpgradesDB.JOBS:
		if not crew_has_joined(crew_id):
			continue
		var s: String = job(crew_id).state
		if (s == "none" and job_offered(crew_id)) or s == "ready" or (s == "active" and crew_id == "nell" and job_points_left("nell") <= 0):
			return crew_id
	return ""


# --- Gathering ------------------------------------------------------------------

## Absolute game hours now (day * 24 + hour), the clock gathering runs on.
static func clock_hours() -> float:
	return GameClock.day * 24.0 + GameClock.time_of_day


## When a spot is ready again. Never-picked spots ripen at a staggered hour
## from the start of the game (seeded by the spot id, same on every machine).
func ready_at(spot_id: String) -> float:
	if gathered.has(spot_id):
		return float(gathered[spot_id])
	var r := RandomNumberGenerator.new()
	r.seed = hash("forage_start/" + spot_id)
	var roll := r.randf()
	# About half are ripe on the first morning; the rest ripen one by one.
	return 0.0 if roll < ForageDB.START_READY else 24.0 + roll * ForageDB.START_SPREAD


func can_gather(spot_id: String) -> bool:
	return clock_hours() >= ready_at(spot_id)


## Host: the spot was used; ready again after a random time in `regrow`
## ([min, max] game hours).
func use_spot(spot_id: String, regrow: Array) -> void:
	gathered[spot_id] = clock_hours() + randf_range(float(regrow[0]), float(regrow[1]))
	changed.emit()


## Host: a supply pile (driftwood, honey...). Grows back in 16-30 game hours.
func gather(spot_id: String, amount: int) -> void:
	gathered[spot_id] = clock_hours() + randf_range(16.0, 30.0)
	add_supplies(amount)


func pantry_count(food: String) -> int:
	return int(pantry.get(food, 0))


func medicine_count(herb: String) -> int:
	return int(medicine.get(herb, 0))


## Host: fresh food into the pantry. Returns how many fitted.
func add_pantry(food: String, n: int) -> int:
	var fit := clampi(ForageDB.PANTRY_CAP - pantry_count(food), 0, n)
	if fit > 0:
		pantry[food] = pantry_count(food) + fit
		changed.emit()
	return fit


## Host: one fresh portion out of the pantry. False if there is none.
func take_pantry(food: String) -> bool:
	if pantry_count(food) <= 0:
		return false
	pantry[food] = pantry_count(food) - 1
	if int(pantry[food]) <= 0:
		pantry.erase(food)
	changed.emit()
	return true


## Host: herbs into Ada's chest. Returns how many fitted.
func add_medicine(herb: String, n: int) -> int:
	var fit := clampi(ForageDB.MEDICINE_CAP - medicine_count(herb), 0, n)
	if fit > 0:
		medicine[herb] = medicine_count(herb) + fit
		changed.emit()
	return fit


## Host: uses the herb that helps `injury`, if the chest has one ("" if not).
func use_medicine_for(injury: String) -> String:
	var herb := ForageDB.medicine_for(injury)
	if herb == "" or medicine_count(herb) <= 0:
		return ""
	medicine[herb] = medicine_count(herb) - 1
	if int(medicine[herb]) <= 0:
		medicine.erase(herb)
	changed.emit()
	return herb


# --- Daily routine --------------------------------------------------------------

func _on_hour_changed(hour: int) -> void:
	if not multiplayer.is_server():
		return  # co-op: the host runs the daily routine and syncs the result
	if hour == UpgradesDB.FINISH_HOUR and _order_due():
		finish_order()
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
		"pantry": pantry, "medicine": medicine,
		"charted": charted, "completed": completed, "order": order, "order_at": order_at,
		"finished": finished, "finished_day": finished_day, "crossed": crossed}


func from_dict(d: Dictionary) -> void:
	supplies = int(d.get("supplies", 0))
	reputation = int(d.get("reputation", 0))
	built = d.get("built", [])
	jobs = d.get("jobs", {})
	gathered = d.get("gathered", {})
	pantry = d.get("pantry", {})
	medicine = d.get("medicine", {})
	charted = d.get("charted", [])
	completed = bool(d.get("completed", false))
	order = str(d.get("order", ""))
	order_at = float(d.get("order_at", 0.0))
	finished = str(d.get("finished", ""))
	finished_day = int(d.get("finished_day", 0))
	if d.has("crossed"):
		crossed = d.get("crossed", [])
	else:
		# Saves from before barrier crossings: every open sea counts as crossed.
		crossed = UpgradesDB.SEAS.keys().filter(func(s: String) -> bool: return UpgradesDB.SEAS[s].upgrade != "" and can_enter_sea(s))
	changed.emit()


## Turns a built-or-not part of the ship on or off: visibility, collisions,
## and whether its stations and people can be used.
static func set_node_active(node: Node, active: bool, top: bool = true) -> void:
	# Only the part itself is shown or hidden; its children follow it. Setting
	# every child visible again showed things kept hidden on purpose (the pen's
	# placeholder bowl and old kibble: playtest round 9, B3).
	if node is Node3D and (top or not (node.get_parent() is Node3D)):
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
		set_node_active(child, active, false)
