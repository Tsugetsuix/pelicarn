class_name Creature
extends Carryable
## A rescued creature (in its carry basket).
##
## Life of a rescue: wild -> in care (in an enclosure) -> ready -> released.
## Care is checked once per in-game day, at midnight, for the day that ended.

enum State { WILD, IN_CARE, READY }

## Recovery points per day: a base amount if fed, plus a bonus per need met.
const BASE_RECOVERY := 15.0
const RECOVERY_PER_NEED := 12.0
## Days in a row without food before the creature passes away.
const DAYS_WITHOUT_FOOD_LIMIT := 2
## How close to where it was found the creature must be to release it.
const RELEASE_RADIUS := 10.0

@export var species_id: String = "puffin"

var state: State = State.WILD
var registered: bool = false
var recovery: float = 0.0
var fed_today: bool = false
var days_unfed: int = 0
var enclosure: Node3D = null
var found_position: Vector3

@onready var mood_label: Label3D = $MoodLabel
@onready var body_visual: Node3D = $Puffin


func _ready() -> void:
	super._ready()
	add_to_group("creature")
	found_position = global_position
	display_name = "injured " + species_short_name()
	GameClock.day_started.connect(_on_day_started)


func species_short_name() -> String:
	return SpeciesDB.get_species(species_id).get("name", species_id).split(" ")[-1].to_lower()


func _process(_delta: float) -> void:
	mood_label.visible = carrier == null
	mood_label.text = _mood_text()
	if state == State.READY:
		# Flap: a little hop and wiggle.
		var t := Time.get_ticks_msec() / 1000.0
		body_visual.position.y = 0.38 + absf(sin(t * 6.0)) * 0.08
		body_visual.rotation.z = sin(t * 12.0) * 0.15


# --- Carrying -----------------------------------------------------------

func on_picked_up(by: Node3D, carry_point: Node3D) -> void:
	enclosure = null
	super.on_picked_up(by, carry_point)


func on_dropped(world: Node, spot: Vector3, facing_y: float) -> void:
	super.on_dropped(world, spot, facing_y)
	for e in get_tree().get_nodes_in_group("enclosure"):
		if e.contains(global_position):
			enclosure = e
			if state == State.WILD:
				state = State.IN_CARE
				Events.notify("The %s is settled in the enclosure." % species_short_name())
			break


func get_carry_prompt(player: Node3D) -> String:
	if _can_release(player):
		return "E: Release the " + species_short_name()
	return "E: Put down " + display_name


## Called by the player instead of a normal drop. Returns true if released.
func try_release(player: Node3D) -> bool:
	if not _can_release(player):
		return false
	_release(player)
	return true


func _can_release(player: Node3D) -> bool:
	if state != State.READY:
		return false
	var ship := get_tree().get_first_node_in_group("ship")
	if ship and ship.is_aboard(player):
		return false
	return player.global_position.distance_to(found_position) < RELEASE_RADIUS


func _release(player: Node3D) -> void:
	var start := global_position
	reparent(player.get_parent(), true)
	carrier = null
	collision_layer = 0
	remove_from_group("interactable")
	remove_from_group("creature")
	GameClock.day_started.disconnect(_on_day_started)
	set_process(false)
	Archive.add_rescue(species_id)
	Events.notify("The %s is free! Rescue complete." % species_short_name())
	$Basket.visible = false
	mood_label.visible = false
	var away := start + Vector3(randf_range(-20, 20), 25.0, randf_range(-30, -10))
	var tween := create_tween()
	tween.tween_property(self, "global_position", start + Vector3(0, 1.5, 0), 0.6)
	tween.tween_property(self, "global_position", away, 3.0)
	tween.tween_callback(queue_free)


# --- Care -----------------------------------------------------------------

func feed() -> bool:
	if fed_today:
		return false
	fed_today = true
	return true


## Which needs the current enclosure meets right now.
func needs_met() -> Array:
	var met: Array = []
	if enclosure == null:
		return met
	for need_id in SpeciesDB.need_ids(species_id):
		if need_id == "food":
			if fed_today:
				met.append(need_id)
		elif enclosure.meets(need_id):
			met.append(need_id)
	return met


func _on_day_started(_day: int) -> void:
	if state == State.WILD:
		return
	if fed_today:
		days_unfed = 0
		var met := needs_met()
		if state == State.IN_CARE:
			recovery = minf(100.0, recovery + BASE_RECOVERY + RECOVERY_PER_NEED * (met.size() - 1))
		for need_id in met:
			if Archive.confirm(species_id, need_id):
				Events.notify("New archive entry: " + SpeciesDB.need(species_id, need_id).archive)
		if state == State.IN_CARE and recovery >= 100.0:
			state = State.READY
			Events.notify("The %s is testing its wing. It looks ready to go home!" % species_short_name())
	else:
		days_unfed += 1
		if days_unfed >= DAYS_WITHOUT_FOOD_LIMIT:
			_pass_away()
			return
		Events.notify("The %s went hungry yesterday." % species_short_name())
	fed_today = false


func _pass_away() -> void:
	if carrier and carrier.get("carried") == self:
		carrier.carried = null
	Events.notify("The %s passed away in the night. The crew shares a quiet moment. What you learned stays in the archive." % species_short_name())
	queue_free()


func _mood_text() -> String:
	var name := species_short_name().capitalize()
	match state:
		State.WILD:
			return name + "\nHurt wing"
		State.READY:
			return name + "\nReady to fly!"
	var met := needs_met().size()
	var total := SpeciesDB.need_ids(species_id).size()
	var mood := "Uneasy"
	if not fed_today and GameClock.time_of_day >= 10.0:
		mood = "Hungry"
	elif enclosure == null:
		mood = "Nervous"
	elif met >= total:
		mood = "Very content"
	elif met >= total - 1:
		mood = "Content"
	elif met >= 2:
		mood = "Calm"
	return "%s\n%s  -  recovery %d%%" % [name, mood, int(recovery)]
