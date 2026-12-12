class_name Creature
extends Carryable
## A rescued creature (in its carry basket).
##
## Life of a rescue: wild -> in care (in an enclosure) -> ready -> released.
## Care is checked once per in-game day, at midnight, for the day that ended.

enum State { WILD, IN_CARE, READY }

## Recovery points per day: a base amount if fed (less if the food was
## wrong), plus a bonus per other need met.
const BASE_RECOVERY := 15.0
const WRONG_FOOD_RECOVERY := 5.0
const RECOVERY_PER_NEED := 12.0
## Days in a row without food before the creature passes away.
const DAYS_WITHOUT_FOOD_LIMIT := 2
## How close to where it was found the creature must be to release it.
const RELEASE_RADIUS := 10.0
## Hours a species sleeps, by its bedtime (the lamp value of its "bedtime"
## need). Each pair is [from, to) in hours; a pair may wrap past midnight.
const SLEEP_HOURS := {
	"dusk": [[20.0, 6.0]],
	"day": [[7.0, 18.0]],
	"shade_at_noon": [[11.0, 16.0], [0.0, 4.0]],
	"early_nights": [[16.0, 8.0]],
	"late_dark": [[9.0, 17.0]],
	"early_dawn": [[16.0, 4.0]],
}

@export var species_id: String = "puffin"

var state: State = State.WILD
var registered: bool = false
var recovery: float = 0.0
var fed_today: bool = false
var ate_right_food: bool = false
var days_unfed: int = 0
var enclosure: Node3D = null
var found_position: Vector3

@onready var mood_label: Label3D = $MoodLabel
@onready var body_visual: Node3D = $Animal
@onready var _rest_y: float = $Animal.position.y
## The model's animations (idle, walk, sleep, maybe fly), if it has any.
var anim: AnimationPlayer = null


func _ready() -> void:
	super._ready()
	add_to_group("creature")
	found_position = global_position
	display_name = "injured " + species_short_name()
	GameClock.day_started.connect(_on_day_started)
	_add_carry_gear()
	anim = body_visual.find_child("AnimationPlayer", true, false)
	if anim:
		for a in anim.get_animation_list():
			anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		anim.speed_scale = randf_range(0.9, 1.1)  # so two of a kind don't move in sync


func species_short_name() -> String:
	return SpeciesDB.get_species(species_id).get("name", species_id).split(" ")[-1].to_lower()


## "small", "medium", "large" or "huge" (from the catalogue; default small).
func size() -> String:
	return SpeciesDB.get_species(species_id).get("size", "small")


## Which tool is still missing to carry this creature ("" if none).
func missing_tool() -> String:
	if Progress.can_carry(size()):
		return ""
	return UpgradesDB.CARRY_TOOL[size()]


func get_prompt() -> String:
	var tool := missing_tool()
	if tool != "" and carrier == null:
		return "This %s is too big for a basket. Needs the %s (Nell's workbench)." % [species_short_name(), UpgradesDB.upgrade(tool).name.to_lower()]
	return super.get_prompt()


func interact(player: Node3D) -> void:
	var tool := missing_tool()
	if tool != "":
		Events.notify("You can't carry the %s yet. Build the %s at Nell's workbench." % [species_short_name(), UpgradesDB.upgrade(tool).name.to_lower()])
		return
	super.interact(player)


## Bigger creatures travel in a crate or on a cart instead of a basket.
func _add_carry_gear() -> void:
	var kind := size()
	if kind == "small" or not has_node("Basket"):
		return
	$Basket.visible = false
	var gear := Node3D.new()
	gear.name = "CarryGear"
	add_child(gear)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.62, 0.43, 0.24)
	if kind == "medium":
		# An open crate: a floor and four low slatted walls.
		for part in [[Vector3(0, 0.05, 0), Vector3(0.8, 0.1, 0.8)], [Vector3(0, 0.2, 0.38), Vector3(0.8, 0.3, 0.05)],
				[Vector3(0, 0.2, -0.38), Vector3(0.8, 0.3, 0.05)], [Vector3(0.38, 0.2, 0), Vector3(0.05, 0.3, 0.8)],
				[Vector3(-0.38, 0.2, 0), Vector3(0.05, 0.3, 0.8)]]:
			_gear_box(gear, part[0], part[1], wood)
	elif kind == "large":
		# A low cart with four wheels.
		_gear_box(gear, Vector3(0, 0.2, 0), Vector3(0.9, 0.08, 1.2), wood)
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color(0.2, 0.18, 0.16)
		for x in [-0.48, 0.48]:
			for z in [-0.45, 0.45]:
				var wheel := MeshInstance3D.new()
				var mesh := CylinderMesh.new()
				mesh.top_radius = 0.16
				mesh.bottom_radius = 0.16
				mesh.height = 0.06
				wheel.mesh = mesh
				wheel.material_override = dark
				wheel.position = Vector3(x, 0.16, z)
				wheel.rotation.z = PI / 2
				gear.add_child(wheel)
	# Huge creatures follow on a halter: no container at all.


func _gear_box(parent: Node3D, at: Vector3, box_size: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box_size
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	parent.add_child(m)


## With binoculars, a marker floats high above injured creatures in the wild.
func _update_beacon() -> void:
	var want := state == State.WILD and not registered and carrier == null and Progress.is_built("binoculars")
	var beacon := get_node_or_null("Beacon") as Label3D
	if want and beacon == null:
		beacon = Label3D.new()
		beacon.name = "Beacon"
		beacon.text = "!"
		beacon.font_size = 96
		beacon.outline_size = 18
		beacon.modulate = Color(1.0, 0.8, 0.2)
		beacon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		beacon.no_depth_test = true
		beacon.fixed_size = true
		beacon.pixel_size = 0.0008
		beacon.visibility_range_end = 120.0
		beacon.position = Vector3(0, 4.0, 0)
		add_child(beacon)
	if beacon:
		beacon.visible = want
		beacon.position.y = 4.0 + sin(Time.get_ticks_msec() / 300.0) * 0.3


func _process(_delta: float) -> void:
	_update_beacon()
	mood_label.visible = carrier == null
	mood_label.text = _mood_text()
	_play(_wanted_animation())
	if state == State.READY:
		# Flap: a little hop and wiggle.
		var t := Time.get_ticks_msec() / 1000.0
		body_visual.position.y = _rest_y + absf(sin(t * 6.0)) * 0.08
		body_visual.rotation.z = sin(t * 12.0) * 0.15


# --- Looks ------------------------------------------------------------------

func _wanted_animation() -> String:
	if state == State.READY:
		return "walk"
	if is_sleep_time(GameClock.time_of_day):
		return "sleep"
	return "idle"


func _play(anim_name: String) -> void:
	if anim and anim.current_animation != anim_name and anim.has_animation(anim_name):
		anim.play(anim_name, 0.4)
	var bandage := body_visual.find_child("Bandage", true, false)
	if bandage:
		bandage.visible = state != State.READY


## True while this species is asleep, going by its bedtime need.
func is_sleep_time(hour: float) -> bool:
	var bedtime: String = SpeciesDB.need(species_id, "bedtime").get("value", "")
	for span in SLEEP_HOURS.get(bedtime, []):
		var from: float = span[0]
		var to: float = span[1]
		if (from <= to and hour >= from and hour < to) or (from > to and (hour >= from or hour < to)):
			return true
	return false


# --- Carrying -----------------------------------------------------------

func on_picked_up(by: Node3D, carry_point: Node3D) -> void:
	enclosure = null
	super.on_picked_up(by, carry_point)
	# A startled little hop in the basket (looks only).
	InteractFX.hop(body_visual, 0.14, 0.36)


func on_dropped(world: Node, spot: Vector3, facing_y: float) -> void:
	super.on_dropped(world, spot, facing_y)
	# Settles in with a soft squash once it lands (looks only).
	var settle := create_tween()
	settle.tween_interval(0.16)
	var squashed: Array[Node3D] = [body_visual]
	settle.tween_callback(func() -> void:
		InteractFX.squash(squashed, Vector3(1.12, 0.86, 1.12), 0.3))
	for e in get_tree().get_nodes_in_group("enclosure"):
		if e.contains(global_position):
			if e.patient() != null:
				Events.notify("This enclosure is occupied. Pick the basket back up and use a free enclosure.")
				return
			enclosure = e
			if state == State.WILD:
				state = State.IN_CARE
				Events.notify("The %s is settled in the enclosure." % species_short_name())
			break


func get_carry_prompt(player: Node3D) -> String:
	if _can_release(player):
		return "E: Release the " + species_short_name()
	return "E: Put down " + display_name


## True if putting it down here would set it free (used for the drop marker).
func can_release(player: Node3D) -> bool:
	return _can_release(player)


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
	var audio := get_node_or_null("/root/Audio")
	if audio:
		audio.play_sfx("release", start)
		audio.play_creature_call(species_id, start)
	Events.notify("The %s is free! Rescue complete." % species_short_name())
	Progress.on_release(species_id)
	$Basket.visible = false
	if has_node("CarryGear"):
		$CarryGear.visible = false
	if has_node("Beacon"):
		$Beacon.visible = false
	mood_label.visible = false
	body_visual.rotation = Vector3.ZERO
	body_visual.position.y = 0.0
	var tween := create_tween()
	if anim and anim.has_animation("fly"):
		# Fliers take off and head out to sea.
		anim.play("fly", 0.2)
		var away := start + Vector3(randf_range(-20, 20), 25.0, randf_range(-30, -10))
		_face(away)
		tween.tween_property(self, "global_position", start + Vector3(0, 1.5, 0), 0.6)
		tween.tween_property(self, "global_position", away, 3.0)
	else:
		# Walkers trundle off into the undergrowth, shrinking out of sight.
		if anim:
			anim.play("walk", 0.2)
		var dir := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		var away := start + dir * 5.0
		_face(away)
		tween.tween_property(self, "global_position", away, 4.0)
		tween.parallel().tween_property(body_visual, "scale", Vector3.ONE * 0.01, 1.0).set_delay(3.0)
	tween.tween_callback(queue_free)


## Turns the creature to look at a point (its model faces -Z).
func _face(point: Vector3) -> void:
	var flat := Vector3(point.x, global_position.y, point.z)
	if flat.distance_to(global_position) > 0.01:
		look_at(flat, Vector3.UP)


# --- Care -----------------------------------------------------------------

func feed(food: String) -> bool:
	if fed_today:
		return false
	fed_today = true
	var food_need := SpeciesDB.need(species_id, "food")
	ate_right_food = food == food_need.get("value", "")
	if ate_right_food:
		var audio := get_node_or_null("/root/Audio")
		if audio:
			audio.play_creature_call(species_id, global_position)
		Events.notify("The %s gobbles it up happily." % species_short_name())
	else:
		Events.notify("The %s sniffs the food and only nibbles a little. Maybe it eats something else?" % species_short_name())
	return true


## Which needs the current enclosure meets right now.
func needs_met() -> Array:
	var met: Array = []
	if enclosure == null:
		return met
	for need_id in SpeciesDB.need_ids(species_id):
		var n := SpeciesDB.need(species_id, need_id)
		if n.setting == "food":
			if fed_today and ate_right_food:
				met.append(need_id)
		elif enclosure.meets(n.setting, n.value):
			met.append(need_id)
	return met


func _on_day_started(_day: int) -> void:
	# Co-op: care is scored on the host only; clients are sent the result.
	if state == State.WILD or not multiplayer.is_server():
		return
	if fed_today:
		days_unfed = 0
		var met := needs_met()
		if state == State.IN_CARE:
			var base := BASE_RECOVERY if ate_right_food else WRONG_FOOD_RECOVERY
			var others := met.size() - (1 if ate_right_food else 0)
			# Species that need longer care (catalogue "care_days") heal more slowly.
			var pace := 2.0 / maxf(1.0, float(SpeciesDB.get_species(species_id).get("care_days", 2)))
			if Progress.is_built("sick_bay"):
				pace *= 1.25  # Dr. Ada's treatments
			recovery = minf(100.0, recovery + (base + RECOVERY_PER_NEED * others) * pace)
		for need_id in met:
			if Archive.confirm(species_id, need_id):
				Events.notify("New archive entry: " + SpeciesDB.need(species_id, need_id).archive)
		if state == State.IN_CARE and recovery >= 100.0:
			state = State.READY
			Events.notify("The %s is up and about again. It looks ready to go home!" % species_short_name())
	else:
		days_unfed += 1
		if days_unfed >= DAYS_WITHOUT_FOOD_LIMIT:
			_pass_away()
			return
		Events.notify("The %s went hungry yesterday." % species_short_name())
	fed_today = false
	ate_right_food = false


func _pass_away() -> void:
	if carrier and carrier.get("carried") == self:
		carrier.carried = null
	Events.notify("The %s passed away in the night. The crew shares a quiet moment. What you learned stays in the archive." % species_short_name())
	queue_free()


func _mood_text() -> String:
	var name := species_short_name().capitalize()
	match state:
		State.WILD:
			return name + "\nHurt, needs help"
		State.READY:
			return name + "\nReady to go home!"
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
