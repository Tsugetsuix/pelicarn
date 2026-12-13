extends CharacterBody3D
## The player: third-person movement with a first-person toggle, swimming,
## a safe respawn, and the little touches that make moving feel good
## (coyote time, jump buffer, step-up, camera smoothing, landing squash).
##
## Input is read in one place (_read_input) so that later a co-op version can
## feed movement from the network for remote players instead.
##
## Co-op: every player is moved by its own machine (its multiplayer
## authority). That machine writes net_pos / net_yaw / ... each physics frame
## and a MultiplayerSynchronizer ("NetSync") sends them; on other machines the
## player is a "puppet" that only follows those values (_puppet_step) and reads
## no input, owns no camera and shows no prompts. Aboard the ship, positions are
## sent relative to the ship so everyone stays in step while it flies.
## Offline every player is the authority, so nothing here changes.
##
## Layout of this file, top to bottom: settings (exports), signals, state,
## input, the physics step (ground / air / swim / climb-out), camera, safe
## spot and respawn, footsteps, then interaction (owned by another worker).

signal prompt_changed(text: String)
## Sound hooks. surface is "wood", "grass", or a node's "surface" meta.
signal footstep(surface: String)
signal jumped
## impact is the downward speed (m/s) just before touching the ground.
signal landed(impact: float)
signal entered_water
signal left_water
signal swim_stroke
## The thing you'd use with E changed (null when there's nothing in reach).
signal focus_changed(target: Node3D)
## For sounds and effects: something was picked up, put down or used.
signal picked_up(item: Node3D)
signal put_down(item: Node3D)
signal interacted(target: Node3D)
## Steam umbrella-glider opened / folded (see scripts/player/glider.gd).
signal glider_opened
signal glider_closed
## Riding the ship's winch line: up = hauled up to the deck, else sliding down.
signal line_ride_started(up: bool)
signal line_ride_finished(up: bool)

const DropMarker := preload("res://scripts/interaction/drop_marker.gd")
const TreatScript := preload("res://scripts/creatures/treat.gd")
const GliderScript := preload("res://scripts/player/glider.gd")

## How far away the player can reach things to interact with.
@export var reach: float = 2.2

@export_group("Ground")
@export var walk_speed: float = 5.0
@export var sprint_speed: float = 8.5
## How fast we speed up towards the target speed on the ground (m/s per second).
@export var acceleration: float = 32.0
## How fast we slow down when letting go of the stick on the ground.
@export var deceleration: float = 40.0
@export var turn_speed: float = 12.0
## Hold crouch (C) to sneak: slower and much quieter to wild creatures.
@export var crouch_speed: float = 2.3
## How far the body dips while crouching (metres).
@export var crouch_dip: float = 0.22
## Ledges up to this height (metres) are stepped onto without jumping.
@export var step_height: float = 0.35

@export_group("Jump and air")
@export var jump_velocity: float = 5.0
## Gravity is this much stronger while falling, so jumps feel less floaty.
@export var fall_gravity_multiplier: float = 1.25
## Letting go of jump while rising multiplies the upward speed by this.
@export var jump_cut: float = 0.45
## You can still jump this long (seconds) after walking off an edge.
@export var coyote_time: float = 0.12
## A jump pressed this long (seconds) before landing still happens.
@export var jump_buffer_time: float = 0.12
## Share of ground acceleration you keep in the air (0..1).
@export var air_control: float = 0.35
## Below this height you are put back on the last safe ground.
@export var respawn_below: float = -30.0

@export_group("Swimming")
## Height of the sea surface. The sea has no collision; below it is void.
@export var water_level: float = 0.0
## Start swimming once the feet are this far below the surface.
@export var swim_enter_depth: float = 0.6
## Where the feet float below the surface (head stays above water).
@export var float_depth: float = 1.15
@export var swim_speed: float = 3.0
@export var swim_sprint_speed: float = 4.5
@export var swim_acceleration: float = 7.0
## How quickly the water slows vertical movement (higher = thicker water).
@export var water_drag: float = 5.0
@export var bob_height: float = 0.06
@export var bob_speed: float = 1.8
## Space while swimming: a small upward and forward push.
@export var stroke_up: float = 2.0
@export var stroke_boost: float = 2.0
@export var stroke_cooldown: float = 0.55
## Highest ledge (metres above the feet) you can climb out onto from the water.
@export var climb_out_height: float = 3.0
@export var climb_out_time: float = 0.4
## Deeper than this under the surface means we slipped under the world (a
## hard dive only sinks a few metres), so go back to the last safe ground.
@export var max_sink_depth: float = 10.0

@export_group("Camera")
@export var mouse_sensitivity: float = 0.003
## Controller right-stick look speed (radians per second), if Settings lacks it.
@export var stick_sensitivity: float = 2.5
@export var third_person_distance: float = 4.5
## How quickly the camera catches up with the player (higher = tighter).
@export var camera_follow_speed: float = 12.0
@export var sprint_fov_kick: float = 6.0
@export var fov_smoothing: float = 6.0
## First-person head bob (metres) while walking.
@export var head_bob_amount: float = 0.035
## Landing squash: how much the body squashes per m/s of impact, and the cap.
@export var squash_per_speed: float = 0.012
@export var squash_max: float = 0.14

@export_group("Footsteps")
## Distance between footsteps at standstill; grows with speed.
@export var step_length_base: float = 1.1
@export var step_length_per_speed: float = 0.13

## Added by camera_feel.gd (context camera, UI overhaul): extra field of
## view, extra distance and a shake offset on top of the normal camera.
var cam_fov_extra: float = 0.0
var cam_distance_extra: float = 0.0
var cam_shake_offset: Vector2 = Vector2.ZERO

@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var visual: Node3D = $Visual
@onready var carry_point: Node3D = $Visual/CarryPoint

var first_person: bool = false
## Sneaking (hold crouch). Synced, so the host's creatures hear everyone right.
var crouching: bool = false
var _visual_base_y: float = 0.0
var _spawn_point: Vector3
var carried: Node3D = null
## True while riding along on a voyage: you can look around but not walk.
var riding: bool = false
## True while the steam umbrella is open (synced; glider.gd decides).
var gliding: bool = false
## The glider and winch-line ride helper (child "Glider", glider.gd).
var glider: GliderScript
## True while in the sea. Read-only from outside (animation, sound, UI).
var is_swimming: bool:
	get:
		return _swimming
var _focused: Node3D = null
var _prompt: String = ""
## What currently shows the focus glow (may have been freed since).
var _highlighted: Variant = null
## Where the carried thing would land right now (see DropPlanner.plan).
var _drop_plan: Dictionary = {}
var _drop_marker: Node3D = null
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

# Movement state.
var _swimming: bool = false
var _swim_time: float = 0.0
var _stroke_timer: float = 0.0
var _coyote_timer: float = 0.0
var _jump_buffer: float = 0.0
var _jump_rising: bool = false
var _was_on_floor: bool = true
var _fall_speed: float = 0.0
var _floor_node: Node = null
# Climbing out of the water: a short scripted move from _climb_from to _climb_to.
var _climbing: bool = false
var _climb_t: float = 0.0
var _climb_from: Vector3
var _climb_to: Vector3
var _climb_dir: Vector3
# Last safe ground: the floor node and our position local to it (ships move).
var _safe_node: Node3D = null
var _safe_local: Vector3
var _safe_timer: float = 0.0
var _grounded_time: float = 0.0
# Camera feel.
var _pivot_base: Vector3
var _cam_lag: Vector3 = Vector3.ZERO
var _last_global: Vector3
var _base_fov: float = 70.0
var _bob_phase: float = 0.0
var _carry_base: Vector3
var _squash: Tween
var _step_distance: float = 0.0

# --- Co-op sync (written by the authority, read by puppets; see NetSync) ---
## Position: relative to the ship while aboard (net_on_ship), else global.
var net_pos: Vector3
var net_on_ship: bool = false
## Body facing (yaw), relative to the ship while aboard.
var net_yaw: float = 0.0
var net_on_floor: bool = true
# Standing on the deck of a moving ship: the ship's transform last frame.
var _deck_on: bool = false
var _deck_last: Transform3D
var _was_local: bool = true


func _ready() -> void:
	spring_arm.spring_length = third_person_distance
	spring_arm.add_excluded_object(get_rid())
	_spawn_point = global_position
	_pivot_base = camera_pivot.position
	_base_fov = camera.fov
	_carry_base = carry_point.position
	_visual_base_y = visual.position.y
	_last_global = global_position
	# Glue to gentle slopes and down small steps instead of hopping off them.
	floor_snap_length = 0.35
	floor_stop_on_slope = true
	floor_constant_speed = true
	add_to_group("player")
	glider = GliderScript.new()
	glider.setup(self)
	add_child(glider)
	CameraFeel.attach(self)
	net_pos = global_position
	_setup_net_sync()
	_was_local = is_multiplayer_authority()
	apply_net_identity()
	if _was_local:
		_capture_mouse(true)


# --- Co-op ----------------------------------------------------------------------

## The synchronizer that shows this player to the others (see Net.add_sync).
func _setup_net_sync() -> void:
	var net := get_node_or_null("/root/Net")
	if net == null or has_node("NetSync"):
		return
	# [property, sent every frame, sent at spawn]
	net.add_sync(self, [["net_pos", true, true], ["net_on_ship", true, true], ["net_yaw", true, true],
		["velocity", true, false], ["net_on_floor", false, false], ["_swimming", false, false],
		["riding", false, false], ["first_person", false, false], ["crouching", false, false],
		["gliding", false, false]])


## Local player or someone else's? Sets up the camera, and in co-op a name
## tag and a coloured ring. Called again when joining or leaving a game.
func apply_net_identity() -> void:
	var local := is_multiplayer_authority()
	if local:
		camera.make_current()
	else:
		camera.current = false
		_clear_focus()
	var net := get_node_or_null("/root/Net")
	var online: bool = net != null and net.is_online()
	var peer := get_multiplayer_authority()
	var tag := get_node_or_null("NetTag") as Label3D
	var ring := visual.get_node_or_null("NetRing") as MeshInstance3D
	if online and tag == null:
		tag = Label3D.new()
		tag.name = "NetTag"
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.font_size = 48
		tag.outline_size = 12
		tag.pixel_size = 0.006
		tag.position = Vector3(0, 2.35, 0)
		add_child(tag)
		ring = MeshInstance3D.new()
		ring.name = "NetRing"
		var torus := TorusMesh.new()
		torus.inner_radius = 0.3
		torus.outer_radius = 0.38
		ring.mesh = torus
		ring.position = Vector3(0, 1.25, 0)
		ring.material_override = StandardMaterial3D.new()
		visual.add_child(ring)
	if tag:
		tag.visible = online and not local
		ring.visible = online
		if online:
			tag.text = net.player_label(peer)
			tag.modulate = net.slot_color(peer)
			(ring.material_override as StandardMaterial3D).albedo_color = net.slot_color(peer)


## Puppet: follow what the player's own machine sent. Runs every rendered
## frame. Aboard, the smoothing happens in ship space, so a puppet never lags
## behind a fast-moving ship.
var _puppet_local: Vector3
var _puppet_was_on_ship: bool = false


func _process(delta: float) -> void:
	if not is_multiplayer_authority():
		_puppet_step(delta)
	# Crouching dips the body a little (every machine, from the synced flag).
	var dip := -crouch_dip if crouching else 0.0
	visual.position.y = lerpf(visual.position.y, _visual_base_y + dip, 1.0 - exp(-14.0 * delta))


func _puppet_step(delta: float) -> void:
	var ship := _ship_node()
	var on_ship := net_on_ship and ship != null
	var yaw := net_yaw + (ship.global_rotation.y if on_ship else 0.0)
	var smooth := 1.0 - exp(-20.0 * delta)
	if on_ship:
		if not _puppet_was_on_ship:
			_puppet_local = ship.to_local(global_position)
		if _puppet_local.distance_to(net_pos) > 4.0:
			_puppet_local = net_pos
		else:
			_puppet_local = _puppet_local.lerp(net_pos, smooth)
		global_position = ship.to_global(_puppet_local)
	elif global_position.distance_to(net_pos) > 4.0:
		global_position = net_pos
	else:
		global_position = global_position.lerp(net_pos, smooth)
	_puppet_was_on_ship = on_ship
	visual.global_rotation = Vector3(0.0, lerp_angle(visual.global_rotation.y, yaw, 1.0 - exp(-15.0 * delta)), 0.0)


## Authority: what the others need to show us (sent by NetSync).
func _write_net_state() -> void:
	var ship := _ship_node()
	net_on_ship = ship != null and (riding or ship.is_aboard(self))
	if net_on_ship:
		net_pos = ship.to_local(global_position)
		net_yaw = visual.global_rotation.y - ship.global_rotation.y
	else:
		net_pos = global_position
		net_yaw = visual.global_rotation.y
	net_on_floor = is_on_floor()


## Standing on the deck while the ship moves (co-op voyages, where players
## aren't reparented): move along with it. Offline riders are children of the
## ship, so this does nothing then.
func _follow_deck() -> void:
	var ship := _ship_node()
	if ship == null or get_parent() == ship:
		_deck_on = false
		return
	var now := ship.global_transform
	if _deck_on and not now.is_equal_approx(_deck_last):
		global_position = now * (_deck_last.affine_inverse() * global_position)
		_last_global = global_position  # the camera moves with the ship, no lag
	_deck_last = now


func _ship_node() -> Node3D:
	return get_tree().get_first_node_in_group("ship") as Node3D


func _online() -> bool:
	var net := get_node_or_null("/root/Net")
	return net != null and net.is_online()


func _clear_focus() -> void:
	if _highlighted != null and is_instance_valid(_highlighted):
		InteractFX.set_highlight(_highlighted as Node3D, false)
	_highlighted = null
	_focused = null
	if _prompt != "":
		_prompt = ""
		prompt_changed.emit("")


## Co-op client: the host says we now carry item (shown in our hands).
func net_take(item: Node3D) -> void:
	if carried and carried != item:
		net_let_go()
	pick_up(item)


## Co-op client: the host says we no longer carry anything.
func net_let_go() -> void:
	if carried == null:
		return
	var item := carried
	carried = null
	_drop_plan = {}
	put_down.emit(item)


# --- Input ------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	# Co-op: only the player this machine controls reads input.
	if Events.ui_open or not is_multiplayer_authority():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var rel: Vector2 = (event as InputEventMouseMotion).relative
		_look(rel * _look_sensitivity())
	elif event.is_action_pressed("interact") and not riding:
		_on_interact_pressed()
	elif InputMap.has_action("toss") and event.is_action_pressed("toss") and not riding:
		_on_toss_pressed()
	elif event.is_action_pressed("toggle_camera"):
		set_first_person(not first_person)
	elif event.is_action_pressed("ui_release_mouse"):
		_capture_mouse(false)
	elif event is InputEventMouseButton and event.pressed and not get_tree().paused:
		_capture_mouse(true)


## Everything this player's controls say this frame. A co-op version can fill
## the same dictionary from the network for remote players.
func _read_input() -> Dictionary:
	var look := Vector2.ZERO
	if (InputMap.has_action("look_left") and InputMap.has_action("look_right")
			and InputMap.has_action("look_up") and InputMap.has_action("look_down")):
		look = Input.get_vector("look_left", "look_right", "look_up", "look_down")
	return {
		"move": Input.get_vector("move_left", "move_right", "move_forward", "move_back"),
		"jump": Input.is_action_just_pressed("jump"),
		"jump_held": Input.is_action_pressed("jump"),
		"sprint": Input.is_action_pressed("sprint"),
		"crouch": InputMap.has_action("crouch") and Input.is_action_pressed("crouch"),
		"look": look,
	}


## Turns the camera. amount is in radians (x = yaw, y = pitch, +y looks down).
func _look(amount: Vector2) -> void:
	if _setting("invert_y", false):
		amount.y = -amount.y
	camera_pivot.rotation.y -= amount.x
	camera_pivot.rotation.x = clampf(camera_pivot.rotation.x - amount.y,
		deg_to_rad(-75.0), deg_to_rad(60.0))


func _look_sensitivity() -> float:
	return float(_setting("mouse_sensitivity", mouse_sensitivity))


## Reads a value from the Settings autoload if it exists, else the fallback.
func _setting(key: String, fallback: Variant) -> Variant:
	var settings := get_node_or_null("/root/Settings")
	if settings == null:
		return fallback
	var value: Variant = settings.get(key)
	return fallback if value == null else value


# --- Physics step -----------------------------------------------------------

func _physics_process(delta: float) -> void:
	if carried != null and not is_instance_valid(carried):
		carried = null  # what we held was freed (released, despawned)
	var local := is_multiplayer_authority()
	if local != _was_local:
		_was_local = local
		apply_net_identity()
	if not local:
		return  # a puppet: placed in _process from what its owner sent
	_follow_deck()
	var input := _read_input()
	if Events.ui_open:
		input = {"move": Vector2.ZERO, "jump": false, "jump_held": false, "sprint": false, "crouch": false, "look": Vector2.ZERO}
	crouching = bool(input.get("crouch", false)) and not _swimming and not _climbing and not riding
	var stick: Vector2 = input.look
	if stick != Vector2.ZERO:
		_look(stick * float(_setting("stick_sensitivity", stick_sensitivity)) * delta)
	# Riding along: look around only. In co-op the deck carries us, so we can
	# walk around while the ship flies.
	if riding and not _online():
		return

	if _climbing:
		_climb_step(delta)
		_after_move(delta, input, Vector3.ZERO)
		return
	# Hauled up (or sliding down) the winch line: a scripted move.
	if glider.on_line():
		glider.line_step(delta)
		_after_move(delta, input, Vector3.ZERO)
		return

	# Move relative to where the camera looks.
	var yaw := camera_pivot.global_rotation.y
	var move: Vector2 = input.move
	var dir := Vector3(move.x, 0.0, move.y).rotated(Vector3.UP, yaw)

	_update_water_state()
	if _swimming:
		_swim_step(delta, input, dir)
	else:
		_ground_air_step(delta, input, dir)
		glider.glide_step(delta, input, dir)

	if not _swimming and is_on_floor() and dir.length() > 0.1:
		_try_step_up(delta, dir)
	var fall_before := -velocity.y
	move_and_slide()
	_after_move(delta, input, dir, fall_before)


func _ground_air_step(delta: float, input: Dictionary, dir: Vector3) -> void:
	var on_floor := is_on_floor()
	# Coyote time: a short grace period after leaving the ground.
	if on_floor:
		_coyote_timer = coyote_time
	else:
		_coyote_timer -= delta
	# Jump buffer: remember a jump pressed slightly too early.
	if input.jump:
		_jump_buffer = jump_buffer_time
	else:
		_jump_buffer -= delta

	if _jump_buffer > 0.0 and _coyote_timer > 0.0 and velocity.y <= 0.5:
		velocity.y = jump_velocity
		_jump_buffer = 0.0
		_coyote_timer = 0.0
		_jump_rising = true
		jumped.emit()
	elif not on_floor:
		var g := _gravity * (fall_gravity_multiplier if velocity.y < 0.0 else 1.0)
		velocity.y -= g * delta
	# Variable jump height: letting go early cuts the climb short.
	if _jump_rising:
		if velocity.y <= 0.0:
			_jump_rising = false
		elif not input.jump_held:
			velocity.y *= jump_cut
			_jump_rising = false

	var speed := sprint_speed if input.sprint else walk_speed
	if crouching:
		speed = crouch_speed
	var target := dir * speed
	var rate := acceleration if dir.length() > 0.05 else deceleration
	if not on_floor:
		rate = acceleration * air_control
	var horizontal := Vector2(velocity.x, velocity.z).move_toward(Vector2(target.x, target.z), rate * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.y


## Enters or leaves the sea based on how deep the feet are.
func _update_water_state() -> void:
	var depth := water_level - global_position.y
	if not _swimming and depth > swim_enter_depth:
		_swimming = true
		_swim_time = 0.0
		_jump_rising = false
		_jump_buffer = 0.0
		entered_water.emit()
		_fx("splash", Vector3(global_position.x, water_level, global_position.z))
	elif _swimming and depth < swim_enter_depth - 0.15:
		_set_swimming_off()


func _set_swimming_off() -> void:
	if not _swimming:
		return
	_swimming = false
	_coyote_timer = 0.0
	left_water.emit()


func _swim_step(delta: float, input: Dictionary, dir: Vector3) -> void:
	_swim_time += delta
	_stroke_timer -= delta
	# Float: steer vertical speed towards a gently bobbing float height.
	var float_y := water_level - float_depth + sin(_swim_time * bob_speed) * bob_height
	var want_vy := clampf((float_y - global_position.y) * 3.0, -3.0, 3.0)
	velocity.y = lerpf(velocity.y, want_vy, 1.0 - exp(-water_drag * delta))

	var speed := swim_sprint_speed if input.sprint else swim_speed
	var target := dir * speed
	var horizontal := Vector2(velocity.x, velocity.z).move_toward(Vector2(target.x, target.z), swim_acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.y

	if input.jump:
		if not _try_climb_out(dir):
			if _stroke_timer <= 0.0:
				_stroke_timer = stroke_cooldown
				velocity.y += stroke_up
				var push := dir if dir.length() > 0.05 else _facing()
				velocity += push * stroke_boost
				swim_stroke.emit()


## The way the body faces, flat on the ground.
func _facing() -> Vector3:
	var f := -visual.global_basis.z
	f.y = 0.0
	return f.normalized() if f.length() > 0.01 else Vector3.FORWARD


## From the water, pull up onto a shore or ledge in front of us, if there is one.
func _try_climb_out(dir: Vector3) -> bool:
	var forward := dir.normalized() if dir.length() > 0.05 else _facing()
	# Is there something right in front of us? Probe a little ahead.
	if not test_move(global_transform, forward * 0.6):
		return false
	var space := get_world_3d().direct_space_state
	var feet := global_position
	var probe := feet + forward * 0.9
	var ray := PhysicsRayQueryParameters3D.create(
		probe + Vector3.UP * (climb_out_height + 0.3), Vector3(probe.x, feet.y, probe.z))
	ray.exclude = [get_rid()]
	var hit := space.intersect_ray(ray)
	if hit.is_empty():
		return false
	var top: Vector3 = hit.position
	var normal: Vector3 = hit.normal
	if normal.y < 0.7 or top.y - feet.y > climb_out_height or top.y < water_level - swim_enter_depth:
		return false
	# Make sure we fit standing there.
	var shape_query := PhysicsShapeQueryParameters3D.new()
	shape_query.shape = ($CollisionShape3D as CollisionShape3D).shape
	shape_query.transform = Transform3D(Basis.IDENTITY, top + Vector3.UP * 0.9)
	shape_query.exclude = [get_rid()]
	if not space.intersect_shape(shape_query, 1).is_empty():
		return false
	_climbing = true
	_climb_t = 0.0
	_climb_from = feet
	_climb_to = top + Vector3.UP * 0.05
	_climb_dir = forward
	velocity = Vector3.ZERO
	visual.global_rotation = Vector3(0.0, atan2(-forward.x, -forward.z), 0.0)
	swim_stroke.emit()
	return true


## Scripted pull-up: rise first, then roll forward onto the ledge.
func _climb_step(delta: float) -> void:
	_climb_t = minf(_climb_t + delta / climb_out_time, 1.0)
	var rise := smoothstep(0.0, 0.65, _climb_t)
	var over := smoothstep(0.35, 1.0, _climb_t)
	var p := _climb_from.lerp(_climb_to, over)
	p.y = lerpf(_climb_from.y, _climb_to.y + 0.1, rise)
	global_position = p
	if _climb_t >= 1.0:
		_climbing = false
		global_position = _climb_to
		velocity = _climb_dir * 1.5
		_swimming = true # so that _set_swimming_off emits left_water once
		_set_swimming_off()


## Walks up small ledges (stairs, kerbs, low rocks) without needing to jump.
func _try_step_up(delta: float, dir: Vector3) -> void:
	# Probe along where the player wants to go: when blocked by a ledge the
	# velocity itself is already near zero. At least a few centimetres ahead.
	var motion := dir.normalized() * maxf(Vector2(velocity.x, velocity.z).length() * delta, 0.08)
	var hit := KinematicCollision3D.new()
	if not test_move(global_transform, motion, hit):
		return
	# Only real walls of static things; slopes are handled by move_and_slide.
	if hit.get_normal().y > 0.7 or hit.get_collider() is RigidBody3D or hit.get_collider() is CharacterBody3D:
		return
	# Back off a few centimetres from the ledge so rising doesn't scrape its edge.
	var back := dir.normalized() * 0.05
	var raised := global_transform.translated(-back)
	if test_move(raised, Vector3.UP * step_height):
		return # no headroom
	raised.origin += Vector3.UP * step_height
	var ahead := motion + back
	if test_move(raised, ahead):
		return # too tall to step onto
	raised.origin += ahead
	if not test_move(raised, Vector3.DOWN * step_height):
		return # nothing to stand on
	# The rounded capsule bottom tends to rest on the ledge's edge, so read the
	# ledge top with a short ray just past the edge and stand right on it.
	var probe := raised.origin + dir.normalized() * 0.45
	var ray := PhysicsRayQueryParameters3D.create(probe, probe + Vector3.DOWN * (step_height + 0.05))
	ray.exclude = [get_rid()]
	var top := get_world_3d().direct_space_state.intersect_ray(ray)
	if top.is_empty() or (top.normal as Vector3).y < 0.7:
		return
	var top_y: float = (top.position as Vector3).y
	if top_y <= global_position.y + 0.02:
		return
	global_position = Vector3(raised.origin.x, top_y + 0.01, raised.origin.z)


## Everything that happens after moving: facing, landing, footsteps, camera,
## safe spot, respawn and focus.
func _after_move(delta: float, input: Dictionary, dir: Vector3, fall_before: float = 0.0) -> void:
	var on_floor := is_on_floor()
	_floor_node = _find_floor_node() if on_floor else null

	# Landing.
	if on_floor and not _was_on_floor and not _swimming:
		var impact := maxf(fall_before, 0.0)
		landed.emit(impact)
		_landing_squash(impact)
		_step_distance = 0.0
	_was_on_floor = on_floor

	# Respawn when fallen into the void (sky islands, or no sea below), or
	# when somehow far under the sea.
	if global_position.y < respawn_below or global_position.y < water_level - max_sink_depth:
		_respawn()

	# Turn the body to face the way we walk (third person),
	# or the way we look (first person).
	var yaw := camera_pivot.global_rotation.y
	if first_person:
		visual.global_rotation = Vector3(0.0, yaw, 0.0)
	elif dir.length() > 0.1 and not gliding:
		var face := atan2(-dir.x, -dir.z)
		visual.global_rotation = Vector3(0.0, lerp_angle(visual.global_rotation.y, face, turn_speed * delta), 0.0)

	# Hold carried things up out of the water while swimming.
	var carry_target := _carry_base + (Vector3(0.0, 0.95, 0.15) if _swimming else Vector3.ZERO)
	carry_point.position = carry_point.position.lerp(carry_target, 1.0 - exp(-8.0 * delta))

	glider.after_move(delta, on_floor)
	_update_footsteps(on_floor)
	_update_safe_spot(delta, on_floor)
	_update_camera(delta, input)
	_update_focus()
	_write_net_state()
	var ship := _ship_node()
	_deck_on = ship != null and get_parent() != ship and (riding or ship.is_aboard(self))


# --- Camera -------------------------------------------------------------------

func _update_camera(delta: float, input: Dictionary) -> void:
	# Follow smoothing: when the body moves, the camera lags a little behind and
	# then catches up. Big jumps (teleports, respawns) snap instantly.
	var moved := global_position - _last_global
	_last_global = global_position
	if moved.length() > 3.0:
		_cam_lag = Vector3.ZERO
	else:
		_cam_lag -= moved
	if first_person:
		_cam_lag.x = 0.0
		_cam_lag.z = 0.0
	_cam_lag *= exp(-camera_follow_speed * delta)
	_cam_lag = _cam_lag.limit_length(1.2)

	var pivot := global_position + global_basis * _pivot_base + _cam_lag
	# Keep a third-person camera above the sea while swimming (the sea has no
	# collision, so the spring arm can't avoid it by itself).
	if _swimming and not first_person:
		var dip := maxf(sin(camera_pivot.rotation.x), 0.0) * spring_arm.spring_length
		pivot.y = maxf(pivot.y, water_level + 0.45 + dip)
	camera_pivot.global_position = pivot

	# Sprint FOV kick.
	var flat_speed := Vector2(velocity.x, velocity.z).length()
	var sprinting: bool = input.get("sprint", false) and flat_speed > walk_speed + 0.5
	var want_fov := float(_setting("camera_fov", _base_fov)) + (sprint_fov_kick if sprinting else 0.0) + cam_fov_extra
	camera.fov = lerpf(camera.fov, want_fov, 1.0 - exp(-fov_smoothing * delta))
	if not first_person:
		spring_arm.spring_length = lerpf(spring_arm.spring_length, third_person_distance + cam_distance_extra, 1.0 - exp(-4.0 * delta))

	# First-person head bob, only while walking on the ground.
	var bob_target := 0.0
	if first_person and is_on_floor() and flat_speed > 0.5:
		_bob_phase += delta * flat_speed * 2.2
		bob_target = sin(_bob_phase) * head_bob_amount * clampf(flat_speed / walk_speed, 0.5, 1.4)
	camera.v_offset = lerpf(camera.v_offset, bob_target, 1.0 - exp(-12.0 * delta)) + cam_shake_offset.y
	camera.h_offset = cam_shake_offset.x


func _landing_squash(impact: float) -> void:
	if first_person or impact < 2.0:
		return
	var amount := minf(impact * squash_per_speed, squash_max)
	if _squash and _squash.is_valid():
		_squash.kill()
	visual.scale = Vector3.ONE
	_squash = create_tween()
	_squash.tween_property(visual, "scale", Vector3(1.0 + amount * 0.6, 1.0 - amount, 1.0 + amount * 0.6), 0.06) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_squash.tween_property(visual, "scale", Vector3.ONE, 0.16) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Safe spot and respawn ---------------------------------------------------

func _find_floor_node() -> Node:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().angle_to(up_direction) <= floor_max_angle + 0.01:
			return c.get_collider() as Node
	return null


## Every half second on flat, solid ground away from edges, remember where we are
## relative to the thing we stand on (so a moving ship carries the spot along).
func _update_safe_spot(delta: float, on_floor: bool) -> void:
	if not on_floor or _swimming:
		_grounded_time = 0.0
		return
	_grounded_time += delta
	_safe_timer -= delta
	if _safe_timer > 0.0 or _grounded_time < 0.4:
		return
	_safe_timer = 0.5
	var floor_3d := _floor_node as Node3D
	if floor_3d == null or floor_3d is RigidBody3D or floor_3d is CharacterBody3D:
		return
	if get_floor_normal().y < 0.85 or global_position.y < water_level - 0.2:
		return
	if not _ground_all_around():
		return
	_safe_node = floor_3d
	_safe_local = floor_3d.to_local(global_position)


## True when there is ground just around our feet (we are not on an edge).
func _ground_all_around() -> bool:
	var space := get_world_3d().direct_space_state
	for k in 4:
		var offset := Vector3(0.7, 0.0, 0.0).rotated(Vector3.UP, k * PI * 0.5)
		var from := global_position + offset + Vector3.UP * 0.5
		var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.2)
		ray.exclude = [get_rid()]
		if space.intersect_ray(ray).is_empty():
			return false
	return true


func _respawn() -> void:
	var spot := _spawn_point
	if _safe_node and is_instance_valid(_safe_node) and _safe_node.is_inside_tree():
		spot = _safe_node.to_global(_safe_local)
	else:
		var ship := get_tree().get_first_node_in_group("ship") as Node3D
		if ship:
			spot = ship.to_global(Vector3(-2, 8.3, 0))
	global_position = spot + Vector3.UP * 0.1
	velocity = Vector3.ZERO
	_cam_lag = Vector3.ZERO
	_last_global = global_position
	_climbing = false
	glider.close()
	glider.stop_line()
	_set_swimming_off()
	Events.notify("Whoops! Back on solid ground.")


# --- Footsteps -----------------------------------------------------------------

func _update_footsteps(on_floor: bool) -> void:
	var flat_speed := Vector2(velocity.x, velocity.z).length()
	if not on_floor or _swimming or flat_speed < 0.5:
		_step_distance = 0.0
		return
	var stride := step_length_base + step_length_per_speed * flat_speed
	# Start halfway so the first step sounds soon after setting off.
	if _step_distance == 0.0:
		_step_distance = stride * 0.5
	_step_distance += flat_speed * get_physics_process_delta_time()
	if _step_distance >= stride:
		_step_distance -= stride
		footstep.emit(_surface_of(_floor_node))


## What the ground is made of: a "surface" meta on it or an ancestor, wood for
## anything on the ship, else grass.
func _surface_of(node: Node) -> String:
	var n := node
	while n:
		if n.has_meta("surface"):
			return str(n.get_meta("surface"))
		if n.is_in_group("ship"):
			return "wood"
		n = n.get_parent()
	return "grass"


# --- Interaction (owned by the interaction worker) ------------------------------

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
	# Co-op client: the host decides what happens (see Net.request_interact).
	if not multiplayer.is_server():
		if _focused or carried:
			get_node("/root/Net").request_interact(_focused)
		return
	var net := get_node_or_null("/root/Net")
	if net and net.is_online():
		# Co-op host: messages and menus from this go to this player only.
		net.run_for_peer(get_multiplayer_authority(), _interact_now)
	else:
		_interact_now()


func _interact_now() -> void:
	if _focused:
		var target := _focused
		target.interact(self)
		interacted.emit(target)
	elif carried:
		drop()


## Toss a treat ahead (F) to lure creatures. The host makes it; a client asks.
func _on_toss_pressed() -> void:
	if carried:
		return
	if not multiplayer.is_server():
		get_node("/root/Net").request_toss()
		return
	TreatScript.toss_for(self)


func pick_up(item: Node3D) -> void:
	if carried:
		return
	carried = item
	InteractFX.set_highlight(item, false)
	item.on_picked_up(self, carry_point)
	if _drop_marker == null and is_multiplayer_authority():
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
	glider.close()
	riding = true
	velocity = Vector3.ZERO
	# Wherever we ride along is a good place to come back to after a fall.
	_safe_node = ship
	_safe_local = ship.to_local(global_position)
	# Co-op: synced players must keep their place in the tree (moving them
	# would break their sync), so there the deck carries them instead
	# (_follow_deck).
	if _online():
		_world_parent = null
		return
	_world_parent = get_parent()
	reparent(ship, true)


func stop_riding() -> void:
	if _world_parent:
		reparent(_world_parent, true)
	_world_parent = null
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


## Art pass effects (splash, ripple) when the effect kit exists.
func _fx(effect: String, pos: Vector3) -> void:
	var kit: Variant = load("res://scripts/art/fx_kit.gd") if ResourceLoader.exists("res://scripts/art/fx_kit.gd") else null
	if kit:
		kit.spawn(get_tree(), effect, pos)
