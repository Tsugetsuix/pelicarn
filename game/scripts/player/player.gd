extends CharacterBody3D
## The player: third-person movement with a first-person toggle.
##
## Input is read in one place (_read_input) so that later a co-op version can
## feed movement from the network for remote players instead.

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

var first_person: bool = false
var _spawn_point: Vector3
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	spring_arm.spring_length = third_person_distance
	spring_arm.add_excluded_object(get_rid())
	_spawn_point = global_position
	_capture_mouse(true)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_pivot.rotation.y -= event.relative.x * mouse_sensitivity
		camera_pivot.rotation.x = clampf(
			camera_pivot.rotation.x - event.relative.y * mouse_sensitivity,
			deg_to_rad(-75.0), deg_to_rad(60.0))
	elif event.is_action_pressed("toggle_camera"):
		set_first_person(not first_person)
	elif event.is_action_pressed("ui_release_mouse"):
		_capture_mouse(false)
	elif event is InputEventMouseButton and event.pressed:
		_capture_mouse(true)


func _physics_process(delta: float) -> void:
	var input := _read_input()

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

	# Fell into the sea or off the world: back to the spawn point.
	if global_position.y < -15.0:
		global_position = _spawn_point
		velocity = Vector3.ZERO

	# Turn the body to face the way we walk (third person),
	# or the way we look (first person).
	if first_person:
		visual.rotation.y = yaw
	elif dir.length() > 0.1:
		var face := atan2(-dir.x, -dir.z)
		visual.rotation.y = lerp_angle(visual.rotation.y, face, turn_speed * delta)


func _read_input() -> Dictionary:
	return {
		"move": Input.get_vector("move_left", "move_right", "move_forward", "move_back"),
		"jump": Input.is_action_just_pressed("jump"),
		"sprint": Input.is_action_pressed("sprint"),
	}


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
