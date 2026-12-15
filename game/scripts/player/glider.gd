extends Node
## The steam umbrella-glider and riding the winch line, for one player.
## A child "Glider" of every player (made in player.gd _ready); player.gd
## calls glide_step / after_move / line_step from its physics step.
##
## Gliding: while falling, press jump in mid-air (or keep holding jump during a
## long drop) to open the umbrella. Hold jump to keep gliding; let go, land or
## splash down to fold it. Falls slowly, flies forward, steers with the move
## keys, banks into turns. Updrafts (group "updraft", see updraft.gd) lift a
## gliding player. Carrying a creature makes it a little heavier.
##
## Winch line (see scripts/ship/winch_line.gd): start_line(line, up) hauls the
## player up the ship's rope to the deck (or lowers them down it).
##
## Co-op: everything here runs on the player's own machine; the "gliding" flag
## is synced (player.gd NetSync), and every machine shows the umbrella from
## that flag (_process), so remote players see it too.

## Fall speed while gliding (m/s), and with something in your arms.
@export var sink_speed: float = 2.4
@export var sink_speed_carrying: float = 3.2
## Forward airspeed with the stick pushed, and drifting with no input.
@export var glide_speed: float = 9.0
@export var drift_speed: float = 7.0
## Carrying a creature multiplies the airspeed by this.
@export var carry_speed_factor: float = 0.82
## How fast the heading turns towards the stick (radians per second).
@export var turn_rate: float = 1.9
## How quickly the horizontal and vertical speeds settle (m/s per second).
@export var glide_accel: float = 12.0
@export var catch_accel: float = 22.0
## Holding jump opens the umbrella by itself once falling faster than this.
@export var hold_open_speed: float = 6.5
## Needs at least this much air below the feet (ground or sea) to open.
@export var min_open_height: float = 1.8
## Visual bank (radians) at full turn rate.
@export var max_bank: float = 0.45
## Winch line: climbing and sliding speeds (m/s).
@export var haul_speed: float = 5.0
@export var slide_speed: float = 9.0

const HANG := 1.7  # rope point (hands) above the feet while hanging on
## The rope ends this far above the ground or sea (winch_line.gd HOOK_UP).
const HOOK_UP := 1.3

var player: CharacterBody3D
var visual: Node3D
var _heading: float = 0.0
var _bank: float = 0.0
var _turn_now: float = 0.0
var _umbrella: Node3D = null
var _shown: bool = false
var _steam_timer: float = 0.0
## Round 6 (video review): on this machine's own player the brass handle and
## boiler covered the middle of the screen. They fade to this much see-through
## (0 solid .. 1 gone) in third person and hide in first person; everyone else
## still sees the whole umbrella.
const OWN_SHAFT_FADE := 0.8
const SHAFT_PARTS: Array[String] = ["Handle", "Boiler"]
var _shaft_fade := -1.0
var _open_tween: Tween

# Winch line ride.
var _line: Node3D = null
var _line_up: bool = true
## The current "line" is a boarding ladder (boarding_ladder.gd, round 6): same
## scripted climb, but no winch signals (sound, "Up the Rope").
var _on_ladder: bool = false
var _phase: int = 0  # 0 grab/step on, 1 along the rope, 2 swing onto the deck
var _phase_t: float = 0.0
var _s: float = 0.0  # metres down the rope from its top
var _from: Vector3


func setup(p: CharacterBody3D) -> void:
	player = p
	visual = p.get_node("Visual") as Node3D
	name = "Glider"


## One place to gate the glider later (e.g. behind an upgrade).
func can_glide() -> bool:
	return true


func is_gliding() -> bool:
	return bool(player.get("gliding"))


# --- Gliding ----------------------------------------------------------------------

## After the normal air step: opens, flies or folds the umbrella.
func glide_step(delta: float, input: Dictionary, dir: Vector3) -> void:
	if not is_gliding():
		if _should_open(input):
			open()
		else:
			return
	if _should_close(input):
		close()
		return
	var v := player.velocity
	# Heading turns gently towards the stick.
	_turn_now = 0.0
	var pushing := dir.length() > 0.1
	if pushing:
		var want_yaw := atan2(-dir.x, -dir.z)
		var diff := wrapf(want_yaw - _heading, -PI, PI)
		var turn := clampf(diff, -turn_rate * delta, turn_rate * delta)
		_heading = wrapf(_heading + turn, -PI, PI)
		_turn_now = turn / maxf(delta, 0.0001)
	var heavy := Held.of(player) != null
	var lift := lift_here()
	var speed := glide_speed if pushing else drift_speed
	if heavy:
		speed *= carry_speed_factor
	if lift > 0.0:
		speed *= 0.65  # linger in a rising column
	var fwd := Vector3(-sin(_heading), 0.0, -cos(_heading))
	var flat := Vector2(v.x, v.z).move_toward(Vector2(fwd.x, fwd.z) * speed, glide_accel * delta)
	v.x = flat.x
	v.z = flat.y
	var sink := sink_speed_carrying if heavy else sink_speed
	var want_vy := maxf(-sink, lift) if lift > 0.0 else -sink
	var rate := catch_accel if v.y < want_vy - 0.5 else glide_accel
	v.y = move_toward(v.y, want_vy, rate * delta)
	player.velocity = v


## How fast (m/s) the updrafts here push up; 0 outside them.
func lift_here() -> float:
	var best := 0.0
	for u in player.get_tree().get_nodes_in_group("updraft"):
		if u.has_method("lift_at"):
			best = maxf(best, float(u.lift_at(player.global_position, sink_speed)))
	return best


func _should_open(input: Dictionary) -> bool:
	if not can_glide() or player.is_on_floor() or on_line():
		return false
	if player.get("_swimming") or player.get("_climbing") or player.get("riding"):
		return false
	if not input.get("jump_held", false) or player.get("_jump_rising"):
		return false
	var v := player.velocity
	if input.get("jump", false):
		if v.y > 2.5:
			return false
	elif v.y > -hold_open_speed:
		return false
	return height_above_ground() > min_open_height


func _should_close(input: Dictionary) -> bool:
	if player.is_on_floor() or on_line():
		return true
	if player.get("_swimming") or player.get("_climbing") or player.get("riding"):
		return true
	var events := player.get_node_or_null("/root/Events")
	var ui_open: bool = events != null and bool(events.get("ui_open"))
	return not ui_open and not input.get("jump_held", false)


## Metres of air under the feet, down to the ground or the sea (up to 50).
func height_above_ground() -> float:
	var feet := player.global_position
	var water: float = float(player.get("water_level"))
	var best := 50.0
	if feet.y >= water:
		best = feet.y - water
	var ray := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.1, feet + Vector3.DOWN * 50.0)
	ray.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		best = minf(best, feet.y - (hit.position as Vector3).y)
	return best


func open() -> void:
	if is_gliding():
		return
	var flat := Vector2(player.velocity.x, player.velocity.z)
	if flat.length() > 1.0:
		_heading = atan2(-flat.x, -flat.y)
	else:
		_heading = visual.global_rotation.y
	player.set("gliding", true)
	player.emit_signal("glider_opened")


func close() -> void:
	if not is_gliding():
		return
	player.set("gliding", false)
	_turn_now = 0.0
	player.emit_signal("glider_closed")


## After moving: fold on landing, face the flight and bank into turns.
func after_move(delta: float, on_floor: bool) -> void:
	if is_gliding() and (on_floor or player.get("_swimming")):
		close()
	var target_bank := 0.0
	if is_gliding():
		target_bank = clampf(-_turn_now / turn_rate, -1.0, 1.0) * max_bank
	_bank = lerpf(_bank, target_bank, 1.0 - exp(-5.0 * delta))
	if absf(_bank) < 0.002 and not is_gliding():
		_bank = 0.0
	if is_gliding() and not player.get("first_person"):
		var yaw := lerp_angle(visual.global_rotation.y, _heading, 1.0 - exp(-8.0 * delta))
		visual.global_rotation = Vector3(-0.12, yaw, _bank)
	elif _bank != 0.0 or absf(visual.global_rotation.z) > 0.001 or absf(visual.global_rotation.x) > 0.001:
		visual.global_rotation = Vector3(0.0, visual.global_rotation.y, _bank)


# --- Umbrella look (every machine, from the synced flag) -------------------------

func _process(delta: float) -> void:
	if player == null:
		return
	var want := is_gliding()
	if want != _shown:
		_shown = want
		_show_umbrella(want)
	if _shown:
		_steam_timer -= delta
		if _steam_timer <= 0.0:
			_steam_timer = 0.7
			_steam(0.6)
		if _umbrella:
			var spin := _umbrella.get_node_or_null("Canopy") as Node3D
			if spin:
				spin.rotate_y(delta * 0.8)
			_fade_own_shaft()
	# Puppets: lean into the turn from their velocity (looks only).
	if not player.is_multiplayer_authority():
		var lean := 0.0
		if _shown:
			var fwd := -visual.global_basis.z
			var side := Vector3(player.velocity.x, 0.0, player.velocity.z).cross(fwd).y
			lean = clampf(side * 0.05, -max_bank, max_bank)
		_bank = lerpf(_bank, lean, 1.0 - exp(-5.0 * delta))
		visual.global_rotation = Vector3(0.0, visual.global_rotation.y, _bank)


## This machine's player only: the handle and boiler see-through (third
## person) or hidden (first person), so they don't fill the screen.
func _fade_own_shaft() -> void:
	var own := player.is_multiplayer_authority()
	var fp: bool = own and player.get("first_person") == true
	var want := (1.0 if fp else OWN_SHAFT_FADE) if own else 0.0
	if is_equal_approx(want, _shaft_fade):
		return
	_shaft_fade = want
	for part in SHAFT_PARTS:
		var n := _umbrella.get_node_or_null(part) as Node3D
		if n == null:
			continue
		n.visible = want < 0.99
		var geos: Array[Node] = n.find_children("*", "GeometryInstance3D", true, false)
		if n is GeometryInstance3D:
			geos.append(n)
		for g in geos:
			(g as GeometryInstance3D).transparency = want if want < 0.99 else 0.0


func _show_umbrella(on: bool) -> void:
	if _umbrella == null:
		_umbrella = _build_umbrella()
		visual.add_child(_umbrella)
	if _open_tween and _open_tween.is_valid():
		_open_tween.kill()
	if on:
		_umbrella.visible = true
		_umbrella.scale = Vector3(0.25, 0.6, 0.25)
		_open_tween = create_tween()
		_open_tween.tween_property(_umbrella, "scale", Vector3.ONE, 0.28) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_steam(1.4)
	else:
		_open_tween = create_tween()
		_open_tween.tween_property(_umbrella, "scale", Vector3(0.2, 0.7, 0.2), 0.15)
		_open_tween.tween_callback(func() -> void: _umbrella.visible = false)


## A placeholder steam umbrella: canvas canopy, brass rim, ribs, handle and a
## little boiler. Restyle by replacing the "Umbrella" node's children.
func _build_umbrella() -> Node3D:
	var root := Node3D.new()
	root.name = "Umbrella"
	root.visible = false
	var brass := _mat(Color(0.85, 0.62, 0.28), 0.6)
	var canvas := _mat(Color(0.93, 0.86, 0.68), 0.0)
	var stripe := _mat(Color(0.72, 0.25, 0.2), 0.0)
	var handle := MeshInstance3D.new()
	handle.name = "Handle"
	var hm := CylinderMesh.new()
	hm.top_radius = 0.035
	hm.bottom_radius = 0.035
	hm.height = 1.5
	handle.mesh = hm
	handle.material_override = brass
	handle.position = Vector3(0, 1.85, -0.05)
	root.add_child(handle)
	var boiler := MeshInstance3D.new()
	boiler.name = "Boiler"
	var bm := CylinderMesh.new()
	bm.top_radius = 0.09
	bm.bottom_radius = 0.11
	bm.height = 0.3
	boiler.mesh = bm
	boiler.material_override = brass
	boiler.position = Vector3(0, 2.2, -0.05)
	root.add_child(boiler)
	var canopy := Node3D.new()
	canopy.name = "Canopy"
	canopy.position = Vector3(0, 2.75, -0.05)
	root.add_child(canopy)
	var cone := MeshInstance3D.new()
	cone.name = "Cloth"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = 1.25
	cm.height = 0.55
	cm.radial_segments = 8
	cm.rings = 1
	cone.mesh = cm
	cone.material_override = canvas
	canopy.add_child(cone)
	var band := MeshInstance3D.new()
	band.name = "Stripe"
	var sm := CylinderMesh.new()
	sm.top_radius = 0.75
	sm.bottom_radius = 0.98
	sm.height = 0.13
	sm.radial_segments = 8
	sm.rings = 1
	band.mesh = sm
	band.material_override = stripe
	band.position = Vector3(0, -0.0, 0)
	band.scale = Vector3(1.01, 1.0, 1.01)
	canopy.add_child(band)
	var rim := MeshInstance3D.new()
	rim.name = "Rim"
	var tm := TorusMesh.new()
	tm.inner_radius = 1.2
	tm.outer_radius = 1.28
	tm.rings = 16
	tm.ring_segments = 6
	rim.mesh = tm
	rim.material_override = brass
	rim.position = Vector3(0, -0.27, 0)
	canopy.add_child(rim)
	var knob := MeshInstance3D.new()
	knob.name = "Finial"
	var km := SphereMesh.new()
	km.radius = 0.08
	km.height = 0.16
	knob.mesh = km
	knob.material_override = brass
	knob.position = Vector3(0, 0.32, 0)
	canopy.add_child(knob)
	FlightArt.swap(root, "umbrella")  # art: model from assets/flight when it exists
	return root


func _mat(c: Color, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = 0.45 if metal > 0.0 else 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## A little puff of steam from the boiler (when the effect kit exists).
func _steam(size: float) -> void:
	if not ResourceLoader.exists("res://scripts/art/fx_kit.gd") or _umbrella == null or not _umbrella.is_inside_tree():
		return
	var kit: Variant = load("res://scripts/art/fx_kit.gd")
	if kit:
		var at := _umbrella.global_transform * Vector3(0, 2.35, -0.05)
		kit.spawn(player.get_tree(), "dust", at, {"color": Color(1, 1, 1), "scale": size})


# --- Winch line ride --------------------------------------------------------------

func on_line() -> bool:
	return _line != null and is_instance_valid(_line)


## Hauled up the line (up = true) from its end, or lowered from the deck.
func start_line(line: Node3D, up: bool) -> void:
	if on_line():
		return
	close()
	player.call("_set_swimming_off")
	player.set("_climbing", false)
	player.velocity = Vector3.ZERO
	_line = line
	_line_up = up
	_on_ladder = line.get("is_ladder") == true
	_phase = 0
	_phase_t = 0.0
	_from = player.global_position
	_s = _bottom_s(line) if up else 0.0
	if not _on_ladder:
		player.emit_signal("line_ride_started", up)


func stop_line() -> void:
	if _line == null:
		return
	_line = null
	player.velocity = Vector3.ZERO
	if not _on_ladder:
		player.emit_signal("line_ride_finished", _line_up)
	_on_ladder = false


## Scripted move along the rope; the rope moves with the ship.
func line_step(delta: float) -> void:
	if not on_line():
		_line = null
		return
	player.velocity = Vector3.ZERO
	var out: Vector3 = _line.call("outward")
	var hang := func(s: float) -> Vector3:
		return (_line.call("point_at", s) as Vector3) + Vector3.DOWN * HANG + out * 0.4
	var deck: Vector3 = _line.call("deck_spot")
	# Face the rope (the ship).
	visual.global_rotation = Vector3(0.0, atan2(out.x, out.z), 0.0)
	_phase_t += delta
	if _line_up:
		match _phase:
			0:  # grab the hook
				var k := smoothstep(0.0, 1.0, _phase_t / 0.35)
				player.global_position = _from.lerp(hang.call(_bottom_s(_line)), k)
				if _phase_t >= 0.35:
					_phase = 1
					_phase_t = 0.0
					_s = _bottom_s(_line)
			1:  # hauled up, easing in
				var speed := haul_speed * clampf(_phase_t / 0.6, 0.25, 1.0)
				_s = maxf(_s - speed * delta, 0.0)
				player.global_position = hang.call(_s)
				if _s <= 0.0:
					_phase = 2
					_phase_t = 0.0
					_from = player.global_position
			2:  # swing over the rail onto the deck
				var k := smoothstep(0.0, 1.0, _phase_t / 0.6)
				var top: Vector3 = hang.call(0.0)
				var p := top.lerp(deck, k)
				p.y = lerpf(top.y, deck.y, k) + sin(k * PI) * 1.4
				player.global_position = p
				if _phase_t >= 0.6:
					player.global_position = deck
					stop_line()
	else:
		var stop_at := maxf(_bottom_s(_line) - 0.15, 0.0)
		match _phase:
			0:  # step over the rail onto the rope
				var k := smoothstep(0.0, 1.0, _phase_t / 0.5)
				var top: Vector3 = hang.call(0.0)
				var p := _from.lerp(top, k)
				p.y = lerpf(_from.y, top.y, k) + sin(k * PI) * 1.0
				player.global_position = p
				if _phase_t >= 0.5:
					_phase = 1
					_phase_t = 0.0
					_s = 0.0
			1:
				var speed := slide_speed * clampf(_phase_t / 0.5, 0.3, 1.0)
				_s = minf(_s + speed * delta, stop_at)
				player.global_position = hang.call(_s)
				if _s >= stop_at:
					stop_line()


## Where along the rope the feet are just at the ground (or the sea).
func _bottom_s(line: Node3D) -> float:
	return maxf(float(line.call("length")) - (HANG - HOOK_UP), 0.0)
