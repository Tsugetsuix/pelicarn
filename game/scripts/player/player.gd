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
## The stuck safety net freed this player: how is "nudge" (pushed a little
## to free room) or "respawn" (back on the last safe ground).
signal unstuck(how: String)

const DropMarker := preload("res://scripts/interaction/drop_marker.gd")
const TreatScript := preload("res://scripts/creatures/treat.gd")
const GliderScript := preload("res://scripts/player/glider.gd")
const LanternScript := preload("res://scripts/player/lantern.gd")

## How far away the player can reach things to interact with.
@export var reach: float = 2.2
## Reach up and down (m, from the feet to the thing's origin): no taking the
## helm from the sand under the ship (playtest round 3, B3). Shelves, animals
## on slopes and the ramp stay well inside this.
const REACH_UP := 3.0
## Round 9 (feeding misfires): while carrying something a station takes
## (food for a bowl, a bucket for a basin, a nook kit), that station is found
## this much further away and from any side within CARRY_TARGET_CLOSE, so a
## small step or turn no longer flips "Put it in the bowl" to "Put down".
const CARRY_TARGET_EXTRA := 1.2
const CARRY_TARGET_CLOSE := 2.4
## Walking faster than this (m/s) hides the plain "E: Put down X" prompt.
const CARRY_PROMPT_MOVING := 1.2
const REACH_DOWN := 1.6
## Swimming, the body sits low in the water: reach this much further up
## (the winch hook just above the waves).
const REACH_SWIM_UP := 1.0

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
## How far the body dips while crouching: the model is squashed to this
## much shorter (share of its height), feet staying on the ground.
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
## Round 6 (video review): in first person the carried thing moves this far
## (metres: right, up, forward) from the carry point, low on the right.
## Round 6: the spring arm keeps this far (metres) from what it hits (was 0.2).
const SPRING_MARGIN := 0.3
## Round 8 (newcomer B4): when something behind the player squeezes the camera
## closer than CAM_MIN metres it rises over the shoulder by up to CAM_SQUEEZE_RISE
## and the player's own model fades out below CAM_HIDE_BELOW, so the screen
## never fills with the back of their head. Numbers are guesses.
const CAM_MIN := 1.7
const CAM_SQUEEZE_RISE := 0.9
const CAM_HIDE_BELOW := 0.75
## Colliders the camera ignores right now (CameraFeel: the glass of the pen
## this player stands in); the squeeze check skips them like the spring arm.
var cam_ignore: Array[RID] = []
var _cam_squeeze := 0.0
var _cam_rise_limit := CAM_SQUEEZE_RISE
var _body_hidden_by_cam := false
const FIRST_PERSON_CARRY := Vector3(0.4, -0.2, -0.12)
## How quickly the camera catches up with the player (higher = tighter).
@export var camera_follow_speed: float = 12.0
@export var sprint_fov_kick: float = 6.0
@export var fov_smoothing: float = 6.0
## First-person head bob (metres) while walking.
@export var head_bob_amount: float = 0.035
## Landing squash: how much the body squashes per m/s of impact, and the cap.
@export var squash_per_speed: float = 0.012
@export var squash_max: float = 0.14

@export_group("Stuck safety net")
## Holding a move or jump key this long (seconds) while the body moves less
## than unstick_min_move (metres) makes the net look: if the body really is
## wedged (blocked every way), it is nudged free, and after two failed nudges
## put back on the last safe ground (playtest round 2, B1).
@export var unstick_after: float = 1.5
@export var unstick_min_move: float = 0.05
## Furthest sideways (metres) a nudge looks for free room.
@export var unstick_reach: float = 1.25

@export_group("Footsteps")
## Distance between footsteps at standstill; grows with speed.
@export var step_length_base: float = 1.1
@export var step_length_per_speed: float = 0.13

## Added by camera_feel.gd (context camera, UI overhaul): extra field of
## view, extra distance and a shake offset on top of the normal camera.
var cam_fov_extra: float = 0.0
var cam_distance_extra: float = 0.0
var cam_shake_offset: Vector2 = Vector2.ZERO
## Round 6: metres the third-person camera's pivot rises (CameraFeel: over the
## glider's canopy while gliding).
var cam_height_extra: float = 0.0

@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var visual: Node3D = $Visual
@onready var carry_point: Node3D = $Visual/CarryPoint

var first_person: bool = false
## Sneaking (hold crouch). Synced, so the host's creatures hear everyone right.
var crouching: bool = false
var _visual_base_y: float = 0.0
## Landing squash (tweened) and crouch (0..1, eased); _process scales Visual by both.
var _land_scale: Vector3 = Vector3.ONE
var _crouch_amount: float = 0.0
var _spawn_point: Vector3
var carried: Node3D = null
## True while aboard on an autopilot voyage. You can still walk the deck, look
## around and use things; the deck carries you (_follow_deck).
var riding: bool = false
## True while the steam umbrella is open (synced; glider.gd decides).
var gliding: bool = false
## The glider and winch-line ride helper (child "Glider", glider.gd).
var glider: GliderScript
## The hand lantern is lit (L / D-pad down; synced; scripts/player/lantern.gd).
var lantern_on: bool = false
## The lantern helper (child "Lantern" of Visual).
var lantern: Node3D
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
## Off only for tests that want to see the bare controller.
var unstick_enabled: bool = true
# Stuck safety net: how long input has been held without the body moving,
# from where, and how many nudges since we last walked freely.
var _stuck_time: float = 0.0
var _stuck_from: Vector3
var _unstick_tries: int = 0
var _unstick_spot: Vector3
# The body's own capsule, a hair smaller / bigger, for overlap checks.
var _fit_shapes: Dictionary = {}

# --- Co-op sync (written by the authority, read by puppets; see NetSync) ---
## Position: relative to the ship while aboard (net_on_ship), else global.
var net_pos: Vector3
var net_on_ship: bool = false
## Body facing (yaw), relative to the ship while aboard.
var net_yaw: float = 0.0
var net_on_floor: bool = true
## This machine's player has a panel or mini-game open (Events.ui_open), and
## the world yaw its camera looks along (forward = -z turned by it, snapped so
## it only sends when the view turns). Synced so the host's Wildlife can tell,
## per player, whether they are watching (playtest round 4, B7).
var busy: bool = false
var look_yaw: float = 0.0
# Standing on the deck of a moving ship: the ship's transform last frame.
var _deck_on: bool = false
var _deck_last: Transform3D
var _was_local: bool = true


func _ready() -> void:
	spring_arm.spring_length = third_person_distance
	spring_arm.add_excluded_object(get_rid())
	# Round 6: a little more room between the camera and walls, and the
	# camera-only roof boxes (CameraKeepOut) in its mask.
	spring_arm.margin = SPRING_MARGIN
	spring_arm.collision_mask = CameraKeepOut.SPRING_MASK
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
	# The default 1 mm margin let the capsule rest inside the margin of the
	# deck or beach while touching pen A's basin or the driftwood log; Godot
	# then reported a zero-travel floor contact for every move and the player
	# froze (playtest round 2, B1). 1 cm keeps contacts clean (feet float 9 mm,
	# which can't be seen).
	safe_margin = 0.01
	add_to_group("player")
	glider = GliderScript.new()
	glider.setup(self)
	add_child(glider)
	lantern = LanternScript.attach(self)
	var handoff: Node3D = load("res://scripts/player/handoff.gd").new()  # pass the patient to a friend
	handoff.name = "Handoff"
	add_child(handoff)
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
		["gliding", false, false], ["lantern_on", false, true], ["busy", false, false], ["look_yaw", false, false]])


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
		tag.font_size = 36
		tag.outline_size = 10
		tag.pixel_size = 0.006
		tag.position = Vector3(0, 2.35, 0)
		add_child(tag)
		ring = MeshInstance3D.new()
		ring.name = "NetRing"
		var torus := TorusMesh.new()
		torus.inner_radius = 0.3
		torus.outer_radius = 0.38
		ring.mesh = torus
		ring.position = Vector3(0, 0.04, 0)  # a coloured ring on the ground at the feet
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
	# Crouching (every machine, from the synced flag): the body gets shorter
	# and a little wider with the feet on the ground, so it reads as a crouch
	# from any distance. (Dipping the whole body sank the feet into the floor
	# and looked like standing; playtest round 2, B13.) The landing squash
	# multiplies on top. Carried things keep their own shape.
	_crouch_amount = move_toward(_crouch_amount, 1.0 if crouching else 0.0, delta * 6.0)
	var c := smoothstep(0.0, 1.0, _crouch_amount)
	var crouch_scale := Vector3(1.0 + crouch_dip * 0.35 * c, 1.0 - crouch_dip * c, 1.0 + crouch_dip * 0.35 * c)
	visual.scale = _land_scale * crouch_scale
	carry_point.scale = Vector3.ONE / visual.scale
	visual.position.y = _visual_base_y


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
	busy = Events.ui_open
	var cam := get_viewport().get_camera_3d()
	var fwd := -(cam if cam else camera).global_basis.z
	if Vector2(fwd.x, fwd.z).length() > 0.05:
		look_yaw = snappedf(atan2(-fwd.x, -fwd.z), 0.05)


## Flat unit direction this player looks along (its camera; synced as look_yaw).
func look_dir() -> Vector3:
	return Vector3(-sin(look_yaw), 0.0, -cos(look_yaw))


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
	elif event.is_action_pressed("interact"):
		_on_interact_pressed()
	elif InputMap.has_action("toss") and event.is_action_pressed("toss"):
		_on_toss_pressed()
	elif InputMap.has_action("lantern") and event.is_action_pressed("lantern"):
		lantern.toggle()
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
	crouching = bool(input.get("crouch", false)) and not _swimming and not _climbing
	var stick: Vector2 = input.look
	if stick != Vector2.ZERO:
		_look(stick * float(_setting("stick_sensitivity", stick_sensitivity)) * delta)
	if _climbing:
		_stuck_time = 0.0
		_climb_step(delta)
		_after_move(delta, input, Vector3.ZERO)
		return
	# Hauled up (or sliding down) the winch line: a scripted move.
	if glider.on_line():
		_stuck_time = 0.0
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

	var before := global_position
	var was_clean := _fits_at(before, -GUARD_DEPTH)
	if not _swimming and is_on_floor() and dir.length() > 0.1:
		_try_step_up(delta, dir)
	var fall_before := -velocity.y
	var intended := velocity * delta
	var from := global_position
	move_and_slide()
	_unpin(from, intended)
	_guard_move(before, was_clean)
	_after_move(delta, input, dir, fall_before)
	_watch_stuck(delta, input, dir)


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
	# Make sure we fit standing there (also not inside a hollow CSG shape,
	# such as under the low end of the beak ramp: playtest round 2, B1 c).
	if not _fits_at(top + Vector3.UP * 0.05):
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
	var land := KinematicCollision3D.new()
	if not test_move(raised, Vector3.DOWN * step_height, land):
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
	if top_y <= global_position.y + 0.02 or top_y > global_position.y + step_height + 0.02:
		return
	# Never put the body where it overlaps something: a body that starts a
	# physics frame inside a log, a basin rim or a ramp edge can't move in any
	# direction (playtest round 2, B1). Standing flat on the ledge top is best;
	# else where a downward sweep from the raised spot comes to rest, which is
	# free by construction; else don't step at all.
	var spot := Vector3(raised.origin.x, top_y + 0.01, raised.origin.z)
	if not _fits_at(spot):
		spot = raised.origin + land.get_travel()
		if spot.y <= global_position.y + 0.02 or not _fits_at(spot):
			return
	global_position = spot
	if velocity.y < 0.0:
		velocity.y = 0.0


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
	# Round 6: in first person what you carry sits low on the right, so the way
	# ahead stays clear (this machine only: puppets never run this).
	if first_person and not _swimming:
		carry_target += FIRST_PERSON_CARRY
	carry_point.position = carry_point.position.lerp(carry_target, 1.0 - exp(-8.0 * delta))

	glider.after_move(delta, on_floor)
	_update_footsteps(on_floor)
	_update_safe_spot(delta, on_floor)
	_update_camera(delta, input)
	_update_focus()
	_write_net_state()
	var ship := _ship_node()
	# Riders (autopilot voyage) stay carried even when the climbing deck dips
	# them a hand's width below the Aboard box for a frame.
	_deck_on = ship != null and get_parent() != ship and not _swimming \
		and (riding or ship.is_aboard(self)) and _on_ship_or_air(ship)


## Standing on the ship (or in the air above it), not on the ground beside
## it: only then does the deck carry us. The Aboard box reaches past the hull
## at the ramp foot, and a deck move there could push someone on the beach
## into the ramp (playtest round 2, B1 c).
func _on_ship_or_air(ship: Node3D) -> bool:
	if not is_on_floor() or _floor_node == null:
		return true
	return _floor_node == ship or ship.is_ancestor_of(_floor_node)


# --- Camera -------------------------------------------------------------------

## Reads how far the spring arm got (it shrinks when something is behind the
## player) and eases the over-the-shoulder rise; hides the model when the lens
## is practically inside it.
func _update_squeeze(delta: float, base_pivot: Vector3) -> void:
	var want := 0.0
	var hit := 99.0
	var rise_room := CAM_SQUEEZE_RISE
	if not first_person and not _swimming:
		hit = spring_arm.get_hit_length()
		# How far back there is room, measured from where the pivot would be
		# without the rise (so the rise can't feed back into this), and how far
		# up it may go before it is inside a roof.
		var space := get_world_3d().direct_space_state
		var skip: Array[RID] = [get_rid()]
		skip.append_array(cam_ignore)
		var back := camera_pivot.global_basis.z.normalized()
		var q := PhysicsRayQueryParameters3D.create(base_pivot, base_pivot + back * (third_person_distance + 0.5), CameraKeepOut.SPRING_MASK, skip)
		var h := space.intersect_ray(q)
		var room: float = (third_person_distance + 0.5) if h.is_empty() else base_pivot.distance_to(h.position)
		want = clampf((CAM_MIN - room) / CAM_MIN, 0.0, 1.0)
		var up := PhysicsRayQueryParameters3D.create(base_pivot, base_pivot + Vector3.UP * (CAM_SQUEEZE_RISE + 0.35), CameraKeepOut.SPRING_MASK, skip)
		var uh := space.intersect_ray(up)
		if not uh.is_empty():
			rise_room = maxf(0.0, base_pivot.distance_to(uh.position) - 0.35)
	var rate := 6.0 if want > _cam_squeeze else 2.5
	_cam_squeeze = lerpf(_cam_squeeze, want, 1.0 - exp(-rate * delta))
	_cam_rise_limit = lerpf(_cam_rise_limit, rise_room, 1.0 - exp(-10.0 * delta))
	var hide := hit < CAM_HIDE_BELOW or (_body_hidden_by_cam and hit < CAM_HIDE_BELOW + 0.25)
	if hide != _body_hidden_by_cam and not first_person:
		_body_hidden_by_cam = hide
		var model := visual.get_node_or_null("Model") as Node3D
		if model:
			model.visible = not hide
	elif first_person and _body_hidden_by_cam:
		_body_hidden_by_cam = false
		var model2 := visual.get_node_or_null("Model") as Node3D
		if model2:
			model2.visible = true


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
	var base_pivot := pivot
	_update_squeeze(delta, base_pivot + (Vector3.UP * cam_height_extra if not first_person else Vector3.ZERO))
	if not first_person:
		pivot += Vector3.UP * (cam_height_extra + minf(_cam_squeeze * CAM_SQUEEZE_RISE, _cam_rise_limit))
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
	_land_scale = Vector3.ONE
	_squash = create_tween()
	_squash.tween_property(self, "_land_scale", Vector3(1.0 + amount * 0.6, 1.0 - amount, 1.0 + amount * 0.6), 0.06) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_squash.tween_property(self, "_land_scale", Vector3.ONE, 0.16) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Safe spot and respawn ---------------------------------------------------

func _find_floor_node() -> Node:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().angle_to(up_direction) <= floor_max_angle + 0.01:
			return c.get_collider() as Node
	# Standing still against a wall, only the wall may be listed: look down.
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.1,
		global_position + Vector3.DOWN * 0.15, collision_mask, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.get("collider") as Node if not hit.is_empty() else null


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
	if not _ground_all_around() or not _fits_at(global_position):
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
	var ship := get_tree().get_first_node_in_group("ship") as Node3D
	if _safe_node and is_instance_valid(_safe_node) and _safe_node.is_inside_tree():
		spot = _safe_node.to_global(_safe_local)
		# Something may have been put down there since: then the deck.
		if ship and not _fits_at(spot + Vector3.UP * 0.1):
			spot = ship.to_global(Vector3(-2, 8.3, 0))
	elif ship:
		spot = ship.to_global(Vector3(-2, 8.3, 0))
	global_position = spot + Vector3.UP * 0.1
	velocity = Vector3.ZERO
	_cam_lag = Vector3.ZERO
	_last_global = global_position
	_climbing = false
	_jump_rising = false
	_stuck_time = 0.0
	_stuck_from = global_position
	glider.close()
	glider.stop_line()
	_set_swimming_off()
	Events.notify("Whoops! Back on solid ground.")


# --- Stuck safety net ------------------------------------------------------------

## A move that would end this deep (metres) inside something is taken back.
const GUARD_DEPTH := 0.01
## ...but at most this many frames in a row, then physics and the net decide.
const GUARD_MAX_FRAMES := 12
var _guard_frames: int = 0
## How many moves the guard took back (tests read it).
var guard_reverts: int = 0


## How many times _unpin had to free a falsely blocked move (tests read it).
var unpins: int = 0


## The main cause of playtest round 2, B1. Walking into pen A's basin (a box
## squashed to 1.6 x 0.4 x 1.6 on a CSG deck) or the driftwood log (a convex
## hull on the CSG beach), Godot's physics sometimes reports the wrong contact:
## the floor, normal up, zero travel, for every move, up included, while the
## real blocker is the thing beside you. move_and_slide then slides the
## velocity along the floor (which changes nothing), keeps it, and the body
## never moves; it also stays "on the floor", so gravity never clears the
## upward speed of a jump (the tester's frozen 2.25 m/s, 1 mm above the floor).
## When a real move made no progress and every contact was "floor", find the
## real wall with a shape query, take the part of the velocity that points
## into it away and step just out of its margin. If the query misses it too
## (the log's hull), step back a little the way we came and stop, as at any
## wall: every other direction then starts from a clean spot and works.
func _unpin(from: Vector3, intended: Vector3) -> void:
	if _swimming or intended.length() < 0.01 or get_slide_collision_count() == 0:
		return
	if global_position.distance_to(from) > intended.length() * 0.15:
		return
	for i in get_slide_collision_count():
		if get_slide_collision(i).get_normal().y < 0.7:
			return # a real wall or ceiling: move_and_slide handles it
	# (test_move can't be asked here: in this state it reports the same
	# zero-travel floor contact for every direction.)
	unpins += 1
	var wall := _wall_normal_near()
	if wall != Vector3.ZERO:
		var into := Vector3(velocity.x, 0.0, velocity.z).dot(wall)
		if into < 0.0:
			velocity.x -= wall.x * into
			velocity.z -= wall.z * into
		var out := global_position + wall * (safe_margin + 0.01)
		if _fits_at(out):
			global_position = out
		return
	var flat_dir := Vector3(intended.x, 0.0, intended.z)
	if flat_dir.length() > 0.001:
		var back := global_position - flat_dir.normalized() * 0.04 + Vector3.UP * safe_margin
		if _fits_at(back):
			global_position = back
		velocity.x = 0.0
		velocity.z = 0.0
		return
	# Only a vertical move (a jump) was stuck: lift out of the floor's margin
	# (the tester found 2 mm freed it).
	var lifted := global_position + Vector3.UP * (safe_margin + 0.005)
	if _fits_at(lifted):
		global_position = lifted


## Flat normal of the nearest solid thing touching the body's sides (not the
## floor), pointing away from it; zero if there is none.
func _wall_normal_near() -> Vector3:
	var grow := safe_margin + 0.02
	# Raised so the grown shape stays clear of the floor under the feet.
	var query := _body_query(global_position + Vector3.UP * (grow + safe_margin + 0.01), grow)
	var rest := get_world_3d().direct_space_state.get_rest_info(query)
	if rest.is_empty():
		return Vector3.ZERO
	var n: Vector3 = rest.normal
	n.y = 0.0
	if n.length() < 0.2:
		return Vector3.ZERO
	n = n.normalized()
	# Make sure it points from the wall towards us.
	var to_us := global_position - (rest.point as Vector3)
	to_us.y = 0.0
	if to_us.length() > 0.01 and n.dot(to_us) < 0.0:
		n = -n
	return n


## Godot's physics can squeeze a capsule into a slanted underside (the low
## end of the beak ramp) or push it into the ground below it, and a body that
## starts a frame deep inside something can't move at all. So a move from a
## clean spot that ends deep inside something is undone: you stop instead of
## getting wedged. Runs only for the player's own machine.
func _guard_move(before: Vector3, was_clean: bool) -> void:
	if not was_clean or _fits_at(global_position, -GUARD_DEPTH):
		_guard_frames = 0
		return
	if _guard_frames >= GUARD_MAX_FRAMES:
		return
	_guard_frames += 1
	guard_reverts += 1
	global_position = before
	velocity = Vector3(0.0, minf(velocity.y, 0.0), 0.0)
	_jump_rising = false


## True when this player's own capsule (grown by `grow` metres, negative =
## a hair smaller so resting on a floor or leaning on a wall doesn't count)
## would overlap anything solid with its feet at `feet`.
func _fits_at(feet: Vector3, grow: float = -0.005) -> bool:
	var space := get_world_3d().direct_space_state
	if not space.intersect_shape(_body_query(feet, grow), 1).is_empty():
		return false
	for h: float in [0.35, 0.85, 1.25]:
		if _inside_skin(space, feet + Vector3.UP * h):
			return false
	return true


## A shape query for this player's own capsule, grown by `grow` metres, with
## its feet at `feet` (shapes cached per size).
func _body_query(feet: Vector3, grow: float) -> PhysicsShapeQueryParameters3D:
	var cs := $CollisionShape3D as CollisionShape3D
	var shape: Shape3D = _fit_shapes.get(grow)
	if shape == null:
		shape = cs.shape
		var cap := cs.shape as CapsuleShape3D
		if cap:
			var c := CapsuleShape3D.new()
			c.radius = cap.radius + grow
			c.height = cap.height + grow * 2.0
			shape = c
		_fit_shapes[grow] = shape
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(global_basis * cs.transform.basis, feet + global_basis * cs.transform.origin)
	query.exclude = _not_me_or_crew()
	query.collide_with_areas = false
	query.collision_mask = collision_mask
	return query


## This body and every other player: un-stick checks ignore crewmates (a
## friend's copy lags a little and may brush into us; that isn't being stuck).
func _not_me_or_crew() -> Array[RID]:
	var out: Array[RID] = [get_rid()]
	for p in get_tree().get_nodes_in_group("player"):
		if p != self and p is CollisionObject3D:
			out.append((p as CollisionObject3D).get_rid())
	return out


## True when point p is inside a hollow collider. CSG boxes (the beak ramp)
## and mesh colliders are only a one-sided skin: a body whose middle got
## inside one is not seen by shape queries, yet can't move (playtest round 2,
## B1 c). Tell-tale: a surface just above p is seen from above but not from p.
func _inside_skin(space: PhysicsDirectSpaceState3D, p: Vector3) -> bool:
	var down := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.55, p, collision_mask, _not_me_or_crew())
	down.hit_back_faces = false
	var from_above := space.intersect_ray(down)
	if from_above.is_empty():
		return false
	var up := PhysicsRayQueryParameters3D.create(p, p + Vector3.UP * 0.55, collision_mask, _not_me_or_crew())
	up.hit_back_faces = false
	var from_below := space.intersect_ray(up)
	return from_below.is_empty() or (from_below.position as Vector3).y > (from_above.position as Vector3).y + 0.01


## Watches this machine's player: holding a move or jump key for
## unstick_after seconds without moving gets a check, and a body that really
## is wedged gets freed. Leaning on a wall is left alone (it can still move
## away). Riding, climbing out, the winch line and any open menu or the helm
## (Events.ui_open clears the input) don't count. Runs only for the player's
## own machine (the multiplayer authority), like all movement.
func _watch_stuck(delta: float, input: Dictionary, dir: Vector3) -> void:
	var wants: bool = (input.move as Vector2).length() > 0.2 or bool(input.jump_held)
	if global_position.distance_to(_unstick_spot) > 2.0:
		_unstick_tries = 0 # walked away freely since the last nudge
	if not unstick_enabled or not wants or riding or gliding \
			or global_position.distance_to(_stuck_from) > unstick_min_move:
		_stuck_time = 0.0
		_stuck_from = global_position
		return
	_stuck_time += delta
	if _stuck_time < unstick_after:
		return
	_stuck_time = 0.0
	_stuck_from = global_position
	if not _is_wedged():
		return
	_unstick_tries += 1
	_unstick_spot = global_position
	if _unstick_tries <= 2 and _nudge_free(-dir):
		unstuck.emit("nudge")
		return
	if _unstick_tries < 2:
		_stuck_time = unstick_after * 0.6 # no room found: try once more soon
		return
	_unstick_tries = 0
	_respawn()
	unstuck.emit("respawn")


## Blocked every way (no room to step in any flat direction or up), or
## overlapping something: what testers saw as "no key moves me".
func _is_wedged() -> bool:
	if not _fits_at(global_position, -0.02):
		return true
	for d: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT, Vector3.UP]:
		var hit := KinematicCollision3D.new()
		if not test_move(global_transform, d * 0.1, hit) or hit.get_travel().length() > 0.02:
			return false
	return true


## Looks for free room close by, first straight up, then around (starting
## with `away`, the way back from where we were pushing), and moves there.
## Free room means the whole body fits with a little to spare and there is
## ground (or sea) below. False when there is none within unstick_reach.
func _nudge_free(away: Vector3) -> bool:
	var base := global_position
	var first := Vector3(away.x, 0.0, away.z)
	first = first.normalized() if first.length() > 0.1 else -_facing()
	var spots: Array[Vector3] = []
	for up: float in [0.03, 0.1, 0.25, 0.5]:
		spots.append(base + Vector3.UP * up)
	for r: float in [0.3, 0.6, 0.9, unstick_reach]:
		for k: int in [0, 1, -1, 2, -2, 3, -3, 4]:
			var side := first.rotated(Vector3.UP, k * PI / 4.0) * r
			for up: float in [0.05, 0.35]:
				spots.append(base + side + Vector3.UP * up)
	var space := get_world_3d().direct_space_state
	for spot in spots:
		if not _fits_at(spot, 0.01) or test_move(Transform3D(global_basis, spot), Vector3.UP * 0.05):
			continue
		var below := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.3, spot + Vector3.DOWN * 2.0)
		below.exclude = [get_rid()]
		if space.intersect_ray(below).is_empty() and spot.y > water_level + 0.3:
			continue # nothing to stand on (ship's edge, cliff)
		global_position = spot
		velocity = Vector3.ZERO
		_jump_rising = false
		_last_global = global_position
		_stuck_from = global_position
		return true
	return false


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
## True when `point` is within reach up or down from our feet (`slack` m extra,
## for the host's check of a client's E).
func in_vertical_reach(point: Vector3, slack: float = 0.0) -> bool:
	var dy := point.y - global_position.y
	var up := REACH_UP + (REACH_SWIM_UP if _swimming else 0.0)
	return dy <= up + slack and dy >= -REACH_DOWN - slack


## True when `n` is a station that takes what this player carries (a bowl
## for food, a basin for a bucket...). Such targets get extra reach.
func takes_carried(n: Node) -> bool:
	return carried != null and n != null and n.has_method("accepts") and n.has_method("usable_while_carrying") \
		and bool(n.call("usable_while_carrying")) and bool(n.call("accepts", carried))


## How far E reaches to `target` (the host's reach check uses this too).
func reach_for(target: Node) -> float:
	return reach + CARRY_TARGET_EXTRA if takes_carried(target) else reach


func _update_focus() -> void:
	var best: Node3D = null
	var best_dist := reach
	if carried and not is_instance_valid(carried):
		carried = null
	var forward := -visual.global_basis.z
	var best_takes := false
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
		if not in_vertical_reach(n.global_position):
			continue
		to.y = 0.0
		var dist := to.length()
		var close_any: float = float(n.call("focus_close_range")) if n.has_method("focus_close_range") else 0.8
		var takes := takes_carried(n)
		var limit := best_dist
		if takes:
			close_any = maxf(close_any, CARRY_TARGET_CLOSE)
			limit = reach + CARRY_TARGET_EXTRA if not best_takes else best_dist
		elif best_takes:
			continue  # a station that takes what we hold always wins
		if dist < limit and (dist < close_any or forward.dot(to.normalized()) > 0.2):
			if GlassCheck.out_of_view(self, n):
				continue
			best = n
			best_dist = dist
			best_takes = takes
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
		# Round 8 (newcomer B5): "No room here" only after E was pressed with
		# nowhere to put it (a standing prompt read like the reason the player
		# could not walk on). Otherwise the normal put-down prompt.
		if not _drop_plan.ok and not _drop_plan.release and Time.get_ticks_msec() < _no_room_until_msec:
			text = _drop_plan.reason
		elif Vector2(velocity.x, velocity.z).length() > CARRY_PROMPT_MOVING and not _drop_plan.release:
			# Round 9: "E: Put down X" floating mid-screen on every walk read
			# as clutter; it shows once you slow down or stop.
			text = ""
		elif carried.has_method("get_carry_prompt"):
			text = carried.get_carry_prompt(self)
		else:
			text = "E: Put down " + str(carried.get("display_name"))
	if text != _prompt:
		_prompt = text
		prompt_changed.emit(text)


## Until when (msec) the "No room here" line shows after a refused put-down.
const NO_ROOM_SHOW_MSEC := 2000
var _no_room_until_msec := 0


func _on_interact_pressed() -> void:
	if carried and _focused == null and not _drop_plan.is_empty() and not _drop_plan.get("ok", true) and not _drop_plan.get("release", false):
		_no_room_until_msec = Time.get_ticks_msec() + NO_ROOM_SHOW_MSEC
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
	# Wherever we ride along is a good place to come back to after a fall.
	_safe_node = ship
	_safe_local = ship.to_local(global_position)
	# Romke's playtest: no longer locked in place on a voyage. We keep our
	# place in the tree (co-op sync needs that anyway) and the deck carries
	# us (_follow_deck), so everyone can walk around while the ship flies.
	_world_parent = null


func stop_riding() -> void:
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
