extends CharacterBody3D
## The player: third-person movement with a first-person toggle.
##
## Input is read in one place (_read_input) so that later a co-op version can
## feed movement from the network for remote players instead.

signal prompt_changed(text: String)
## The thing you'd use with E changed (null when there's nothing in reach).
signal focus_changed(target: Node3D)
## For sounds and effects: something was picked up, put down or used.
signal picked_up(item: Node3D)
signal put_down(item: Node3D)
signal interacted(target: Node3D)

const DropMarker := preload("res://scripts/interaction/drop_marker.gd")

## How far away the player can reach things to interact with.
@export var reach: float = 2.2

@export var walk_speed: float = 5.0
@export var sprint_speed: float = 8.5
@export var acceleration: float = 30.0
@export var jump_velocity: float = 5.0
@export var mouse_sensitivity: float = 0.003
@export var third_person_distance: float = 4.5
@export var turn_speed: float = 12.0

@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var visual: Node3D = $Visual
@onready var carry_point: Node3D = $Visual/CarryPoint

var first_person: bool = false
var _spawn_point: Vector3
var carried: Node3D = null
## True while riding along on a voyage: you can look around but not walk.
var riding: bool = false
var _focused: Node3D = null
var _prompt: String = ""
## What currently shows the focus glow (may have been freed since).
var _highlighted: Variant = null
## Where the carried thing would land right now (see DropPlanner.plan).
var _drop_plan: Dictionary = {}
var _drop_marker: Node3D = null
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	spring_arm.spring_length = third_person_distance
	spring_arm.add_excluded_object(get_rid())
	_spawn_point = global_position
	add_to_group("player")
	_capture_mouse(true)


func _unhandled_input(event: InputEvent) -> void:
	if Events.ui_open:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_pivot.rotation.y -= event.relative.x * mouse_sensitivity
		camera_pivot.rotation.x = clampf(
			camera_pivot.rotation.x - event.relative.y * mouse_sensitivity,
			deg_to_rad(-75.0), deg_to_rad(60.0))
	elif event.is_action_pressed("interact") and not riding:
		_on_interact_pressed()
	elif event.is_action_pressed("toggle_camera"):
		set_first_person(not first_person)
	elif event.is_action_pressed("ui_release_mouse"):
		_capture_mouse(false)
	elif event is InputEventMouseButton and event.pressed:
		_capture_mouse(true)


func _physics_process(delta: float) -> void:
	if riding:
		return
	var input := _read_input()
	if Events.ui_open:
		input = {"move": Vector2.ZERO, "jump": false, "sprint": false}

	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif input.jump:
		velocity.y = jump_velocity

	# Move relative to where the camera looks.
	var yaw := camera_pivot.global_rotation.y
	var dir := Vector3(input.move.x, 0.0, input.move.y).rotated(Vector3.UP, yaw)
	var speed := sprint_speed if input.sprint else walk_speed
	var target := dir * speed
	velocity.x = move_toward(velocity.x, target.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target.z, acceleration * delta)

	move_and_slide()

	# Return to the ship at the current island, including after loading a voyage.
	if global_position.y < -15.0:
		var ship := get_tree().get_first_node_in_group("ship")
		global_position = ship.to_global(Vector3(-2, 8.3, 0)) if ship else _spawn_point
		velocity = Vector3.ZERO

	# Turn the body to face the way we walk (third person),
	# or the way we look (first person).
	if first_person:
		visual.global_rotation = Vector3(0.0, yaw, 0.0)
	elif dir.length() > 0.1:
		var face := atan2(-dir.x, -dir.z)
		visual.global_rotation = Vector3(0.0, lerp_angle(visual.global_rotation.y, face, turn_speed * delta), 0.0)

	_update_focus()


func _read_input() -> Dictionary:
	return {
		"move": Input.get_vector("move_left", "move_right", "move_forward", "move_back"),
		"jump": Input.is_action_just_pressed("jump"),
		"sprint": Input.is_action_pressed("sprint"),
	}


## Finds the closest interactable in reach, roughly in front of us.
func _update_focus() -> void:
	var best: Node3D = null
	var best_dist := reach
	if carried and not is_instance_valid(carried):
		carried = null
	var forward := -visual.global_basis.z
	for node in get_tree().get_nodes_in_group("interactable"):
		var n := node as Node3D
		if n == null or not n.is_inside_tree() or n == carried:
			continue
		# While carrying, only things like people can still be used.
		if carried and not (n.has_method("usable_while_carrying") and n.usable_while_carrying()):
			continue
		if n.has_method("can_interact") and not n.can_interact(self):
			continue
		var to := n.global_position - global_position
		to.y = 0.0
		var dist := to.length()
		if dist < best_dist and (dist < 0.8 or forward.dot(to.normalized()) > 0.2):
			best = n
			best_dist = dist
	_focused = best

	# Glow on whatever E would use; put back the old look on the last one.
	var lit: Node3D = _highlighted as Node3D if is_instance_valid(_highlighted) else null
	var stale := lit == null and typeof(_highlighted) != TYPE_NIL
	if best != lit or stale:
		if lit:
			InteractFX.set_highlight(lit, false)
		if best:
			InteractFX.set_highlight(best, true)
		_highlighted = best
		focus_changed.emit(best)
	elif best and Engine.get_physics_frames() % 15 == 0:
		InteractFX.set_highlight(best, true)  # re-light anything that lost it (e.g. moved aboard)

	# Where the carried thing would land (drives the ground marker).
	if carried:
		_drop_plan = DropPlanner.plan(self, carried, visual.global_rotation.y)
		_drop_plan["release"] = carried.has_method("can_release") and carried.can_release(self)
	else:
		_drop_plan = {}

	var text := ""
	if _focused and _focused.has_method("get_prompt"):
		text = _focused.get_prompt()
	elif carried:
		if not _drop_plan.ok and not _drop_plan.release:
			text = _drop_plan.reason
		elif carried.has_method("get_carry_prompt"):
			text = carried.get_carry_prompt(self)
		else:
			text = "E: Put down " + str(carried.get("display_name"))
	if text != _prompt:
		_prompt = text
		prompt_changed.emit(text)


func _on_interact_pressed() -> void:
	if _focused:
		var target := _focused
		target.interact(self)
		interacted.emit(target)
	elif carried:
		drop()


func pick_up(item: Node3D) -> void:
	if carried:
		return
	carried = item
	InteractFX.set_highlight(item, false)
	item.on_picked_up(self, carry_point)
	if _drop_marker == null:
		_drop_marker = DropMarker.new()
		_drop_marker.player = self
		add_child(_drop_marker)
	picked_up.emit(item)


func drop() -> void:
	if carried == null:
		return
	var item := carried
	carried = null
	if item.has_method("try_release") and item.try_release(self):
		_drop_plan = {}
		put_down.emit(item)
		return
	# Find room in front (nudging closer if needed); refuse if there's none.
	var facing := visual.global_rotation.y
	var plan := DropPlanner.plan(self, item, facing)
	if not plan.ok:
		carried = item
		if item.has_method("refuse_drop"):
			item.refuse_drop()
		return
	var spot: Vector3 = plan.spot
	# Things put down aboard belong to the ship, so they fly along.
	var parent := get_parent()
	var ship := get_tree().get_first_node_in_group("ship")
	if ship and ship.is_aboard(self):
		parent = ship
	item.on_dropped(parent, spot, facing)
	_drop_plan = {}
	put_down.emit(item)


var _world_parent: Node = null


func start_riding(ship: Node3D) -> void:
	riding = true
	velocity = Vector3.ZERO
	_world_parent = get_parent()
	reparent(ship, true)


func stop_riding() -> void:
	if _world_parent:
		reparent(_world_parent, true)
	riding = false


func set_first_person(value: bool) -> void:
	first_person = value
	spring_arm.spring_length = 0.0 if first_person else third_person_distance
	# Hide our own body in first person so it doesn't block the view,
	# but keep its shadow.
	for child in visual.get_children():
		if child is GeometryInstance3D:
			child.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				if first_person else GeometryInstance3D.SHADOW_CASTING_SETTING_ON)


func _capture_mouse(capture: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE
