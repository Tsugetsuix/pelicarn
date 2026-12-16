extends Node
## Flying Pelicarn by hand (design 2.1 "Fly it yourself"). Child "Flight" of
## the ship, made by pelicarn_ship.gd.
##
## Host only: simulates the ship while someone is at the helm (or while it
## hovers free after they let go). Heavy and floaty: the throttle is a
## telegraph with steps that stay set, the wheel turns with inertia, Space /
## C climb and sink. Wind streams push, islands bump the ship back gently,
## locked seas push it back (SkyDB.BARRIERS). Docking eases the ship onto an
## anchor and ends like an autopilot voyage (voyage_finished).
##
## Co-op: the host decides everything here. `pilot_peer` is who is at the helm
## (0 = nobody); a client pilot sends its controls with Net.send_helm_input
## and helm actions (leave, dock) with Net.request_helm. The state reaches
## clients as the Net section "flight" (net_state / net_apply); the ship's
## transform is synced by Net already.

signal pilot_changed(peer_id: int)

## Throttle telegraph: step -> fraction of MAX_SPEED.
const THROTTLE := {-1: -0.3, 0: 0.0, 1: 0.34, 2: 0.67, 3: 1.0, 4: UpgradesDB.FULL_STEAM}
const THROTTLE_NAMES := {-1: "Slow astern", 0: "Stop", 1: "Slow ahead", 2: "Half ahead", 3: "Full ahead", 4: "Full steam"}
const MAX_SPEED := 24.0
const ACCEL := 3.0            # m/s per second (heavy)
const MAX_YAW := 0.32         # rad/s at full wheel
const YAW_ACCEL := 0.35       # rad/s per second (inertia)
const MAX_CLIMB := 7.0        # m/s
const CLIMB_ACCEL := 6.0
const MIN_Y := 12.0           # free flight keeps the ship origin above this (hull clear of the sea)
const MAX_Y := 300.0          # ceiling
const LEAN_ROLL := 0.06       # rad of bank at full turn and speed
const DOCK_RANGE := 45.0      # metres (flat) from an anchor to dock
const DOCK_MAX_SPEED := 7.0
const DOCK_SECONDS := 4.0
const DOCK_MAX_ABOVE := 90.0  # metres above the anchor she can still dock from
## The helm says what docking needs once an island's anchor is this close (m, flat).
const DOCK_HINT_RANGE := 260.0
const CLEARANCE := 3.0        # metres kept between hull and ground

## Hull sample points (ship space) checked against the ground below.
const KEEL := [Vector3(0, 1, -36), Vector3(0, 0, 0), Vector3(0, 0, 36), Vector3(-13, 10, 16), Vector3(13, 10, 16)]

var pilot_peer: int = 0
var throttle: int = 0
var turn: float = 0.0
var lift: float = 0.0
## Forward speed (m/s, negative = astern), climb speed and turn rate.
var speed: float = 0.0
var vspeed: float = 0.0
var yaw_rate: float = 0.0
## Push from wind streams (eases in and out).
var wind := Vector3.ZERO
## True while off the anchor and flown by hand (or hovering).
var free_flight: bool = false
## Anchor being docked at (eased onto over DOCK_SECONDS), or null.
var docking: Node3D = null
## Set on clients from the host: in a wind stream right now.
var in_stream: bool = false

var _yaw: float = 0.0
var _roll: float = 0.0
var _pitch: float = 0.0
var _dock_t: float = 0.0
var _cast_off := 2.0
var _dock_from: Transform3D
var _stun: float = 0.0
## Turning away from a locked sea's wall: seconds left and the heading out.
var _turn_away: float = 0.0
var _away_yaw: float = 0.0
## Round 7 (video 3:13-3:17): easing to a stop before a locked sea's wall:
## seconds left, the speed when it began, and the shudder (0..1, fades) with
## its clock. Looks come from the ship's transform, so every machine sees them.
var _brake: float = 0.0
var _brake_from: float = 0.0
var _shake: float = 0.0
var _shake_t: float = 0.0
## Counts the host's own throttle changes (a barrier stopping her); the pilot's
## HelmControl takes the new setting when it changes. Synced.
var throttle_serial: int = 0
var _note_cooldown: Dictionary = {}
var _self_rids: Array[RID] = []

@onready var ship: Node3D = get_parent()


func _ready() -> void:
	# Move the ship before anyone standing on it, so the deck never lags.
	process_physics_priority = -20


func _net() -> Node:
	return get_node_or_null("/root/Net")


func _sky() -> Node:
	return ship.get_parent().get_node_or_null("Sky") if ship.get_parent() else null


func is_piloted() -> bool:
	return pilot_peer != 0


## The name of whoever is at the helm ("" = nobody).
func pilot_name() -> String:
	if pilot_peer == 0:
		return ""
	var net := _net()
	return net.player_label(pilot_peer) if net and net.is_online() else "You"


# --- Helm (host) ------------------------------------------------------------------

## Host: `player` pressed E at the helm.
func take_helm(player: Node3D) -> void:
	if player == null:
		return
	var peer := player.get_multiplayer_authority()
	if ship.traveling:
		Events.notify("Pelicarn is on autopilot. Wait until she lands.")
		return
	if pilot_peer != 0 and pilot_peer != peer and _pilot_present():
		Events.notify("%s is at the helm." % pilot_name())
		return
	pilot_peer = peer
	throttle = 0
	turn = 0.0
	lift = 0.0
	pilot_changed.emit(pilot_peer)
	_push()


## Host: a helm action from the pilot ("leave", "dock").
func helm_action(peer: int, action: String) -> void:
	if peer != pilot_peer:
		return
	match action:
		"leave":
			leave_helm()
		"dock":
			try_dock()


func leave_helm() -> void:
	if pilot_peer == 0:
		return
	pilot_peer = 0
	# Let go of the wheel: she slows to a gentle hover.
	throttle = 0
	turn = 0.0
	lift = 0.0
	pilot_changed.emit(0)
	_push()


## Host: the pilot's controls this moment.
func set_input(peer: int, new_throttle: int, new_turn: float, new_lift: float) -> void:
	if peer != pilot_peer:
		return
	# While a barrier turns her away, the host's Stop wins over a friend's
	# packets that were sent before they heard about it.
	if _turn_away > 0.0 or _brake > 0.0:
		new_throttle = throttle
	throttle = clampi(new_throttle, -1, max_throttle())
	turn = clampf(new_turn, -1.0, 1.0)
	lift = clampf(new_lift, -1.0, 1.0)


## The top throttle notch: 4 ("Full steam") once the steam boiler is built.
static func max_throttle() -> int:
	return 4 if Progress.is_built("steam_boiler") else 3


func _pilot_present() -> bool:
	var net := _net()
	if net == null or not net.is_online():
		return pilot_peer == 1
	return net.player_for_peer(pilot_peer) != null


func _push() -> void:
	var net := _net()
	if net and net.is_online() and net.is_host():
		net.push_now()


## Host: the autopilot (world map) takes over.
func on_autopilot() -> void:
	leave_helm()
	docking = null
	free_flight = false
	speed = 0.0
	vspeed = 0.0
	yaw_rate = 0.0
	wind = Vector3.ZERO


# --- Docking ------------------------------------------------------------------------

## The anchor Pelicarn could dock at right now (slow, close), or null.
func dock_candidate() -> Node3D:
	if not free_flight or docking != null or ship.traveling:
		return null
	if absf(speed) > DOCK_MAX_SPEED:
		return null
	var a := nearest_anchor(true)
	if a == null:
		return null
	var flat := Vector2(a.global_position.x - ship.global_position.x, a.global_position.z - ship.global_position.z)
	if flat.length() > DOCK_RANGE or ship.global_position.y - a.global_position.y > DOCK_MAX_ABOVE:
		return null
	return a


## Round 7 (video 4:03-4:27): why Pelicarn can't dock at anchor `a` right
## now, for the helm HUD: "locked", "far", "high", "fast", or "" (she can).
func dock_problem(a: Node3D) -> String:
	if a == null:
		return "far"
	if not a.is_reachable():
		return "locked"
	var flat := Vector2(a.global_position.x - ship.global_position.x, a.global_position.z - ship.global_position.z)
	if flat.length() > DOCK_RANGE:
		return "far"
	if ship.global_position.y - a.global_position.y > DOCK_MAX_ABOVE:
		return "high"
	if absf(speed) > DOCK_MAX_SPEED:
		return "fast"
	return ""


func try_dock() -> bool:
	var a := dock_candidate()
	if a == null:
		Events.notify("Slow down and come within %d m of an island's anchor to dock." % int(DOCK_RANGE))
		return false
	docking = a
	_dock_t = 0.0
	_dock_from = ship.global_transform
	Events.notify("Easing in to dock at %s..." % a.island_name)
	_push()
	return true


func _dock_step(delta: float) -> void:
	_dock_t += delta / DOCK_SECONDS
	var t := clampf(_dock_t, 0.0, 1.0)
	var k := t * t * (3.0 - 2.0 * t)
	var to := docking.global_transform
	var q := _dock_from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), k)
	_move_ship(Transform3D(Basis(q), _dock_from.origin.lerp(to.origin, k)))
	if t >= 1.0:
		_finish_dock()


func _finish_dock() -> void:
	var a := docking
	docking = null
	free_flight = false
	speed = 0.0
	vspeed = 0.0
	yaw_rate = 0.0
	wind = Vector3.ZERO
	throttle = 0
	ship.place_at(a)
	leave_helm()
	_push()
	Events.notify("Welcome to %s. The beak is down." % a.island_name)
	ship.voyage_finished.emit(a)


# --- Simulation (host) -------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	if pilot_peer != 0 and not _pilot_present():
		leave_helm()
	if ship.traveling:
		ship.step_voyage(delta)
		return
	if docking != null:
		_dock_step(delta)
		return
	_stun = maxf(_stun - delta, 0.0)
	for k in _note_cooldown.keys():
		_note_cooldown[k] = float(_note_cooldown[k]) - delta
	if not free_flight:
		if pilot_peer != 0 and (throttle != 0 or lift > 0.1 or absf(turn) > 0.1):
			_take_off()
		else:
			return
	_fly(delta)


func _take_off() -> void:
	_cast_off = 0.0
	free_flight = true
	var from: Node3D = ship.current_anchor
	ship.current_anchor = null
	_yaw = ship.global_rotation.y
	speed = 0.0
	vspeed = 0.0
	yaw_rate = 0.0
	_push()
	Events.notify("Pelicarn casts off%s. She's all yours, captain!" % ((" from " + str(from.island_name)) if from else ""))
	ship.voyage_started.emit(null)


func _fly(delta: float) -> void:
	_check_barrier_ahead()
	var target_speed: float = float(THROTTLE.get(throttle, 0.0)) * MAX_SPEED
	if _stun > 0.0:
		target_speed = 0.0
	var steer := clampf(0.45 + absf(speed) / 10.0, 0.45, 1.0)
	if _brake > 0.0:
		# Easing to a stop before a sea's wall: smooth, wheel held straight.
		_brake = maxf(_brake - delta, 0.0)
		var k := 1.0 - _brake / SkyDB.BARRIER_BRAKE_SECONDS
		speed = _brake_from * (1.0 - k * k * (3.0 - 2.0 * k))
		yaw_rate = move_toward(yaw_rate, 0.0, YAW_ACCEL * delta)
		if _brake <= 0.0:
			_turn_away = SkyDB.BARRIER_TURN_SECONDS
	else:
		speed = move_toward(speed, target_speed, ACCEL * delta)
		if _turn_away <= 0.0:  # (while turning away from a wall she steers herself, below)
			yaw_rate = move_toward(yaw_rate, -turn * MAX_YAW * steer, YAW_ACCEL * delta)
	var climb := MAX_CLIMB * (UpgradesDB.STORM_CLIMB if Progress.is_built("storm_sails") else 1.0)
	vspeed = move_toward(vspeed, lift * climb, CLIMB_ACCEL * delta)
	var sky := _sky()
	var want_wind: Vector3 = sky.wind_at(ship.global_position) if sky else Vector3.ZERO
	in_stream = want_wind.length() > 1.0
	wind = wind.lerp(want_wind, 1.0 - exp(-0.9 * delta))

	if _turn_away > 0.0:
		# Stopped by a sea barrier: she swings round to face out herself,
		# slowly, easing into and out of the turn (round 7).
		_turn_away -= delta
		var diff := angle_difference(_yaw, _away_yaw)
		var want := clampf(diff * 0.8, -SkyDB.BARRIER_TURN_RATE, SkyDB.BARRIER_TURN_RATE)
		yaw_rate = move_toward(yaw_rate, want, YAW_ACCEL * delta)
		if absf(diff) < 0.03 and absf(yaw_rate) < 0.02:
			_turn_away = 0.0
	_yaw += yaw_rate * delta
	var fwd := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var vel := fwd * speed + Vector3.UP * vspeed + wind
	var pos := ship.global_position + vel * delta

	# Soft floor (lift off the anchor gently, never into the sea) and ceiling.
	if pos.y < MIN_Y:
		pos.y = move_toward(pos.y, MIN_Y, clampf(MIN_Y - pos.y, 3.0, 6.0) * delta)
		vspeed = maxf(vspeed, 0.0)
	if pos.y > MAX_Y:
		pos.y = MAX_Y
		vspeed = minf(vspeed, 0.0)

	pos = _keep_off_ground(pos, delta)
	# Ramp up lift (including automatic ground clearance) over the first
	# second and a half only. Once clear, normal throttle and lift apply.
	if _cast_off < 1.65:
		_cast_off += delta
		pos = ship.global_position.lerp(pos,smoothstep(0.45,1.65,_cast_off))
	pos = _bump_ahead(pos, vel)
	pos = _barriers(pos)

	# A gentle bank into turns and nose up/down when climbing (small, so the
	# deck stays easy to walk).
	var spd := clampf(absf(speed) / MAX_SPEED, 0.0, 1.0)
	_roll = lerpf(_roll, clampf(yaw_rate / MAX_YAW, -1.0, 1.0) * LEAN_ROLL * spd, 1.0 - exp(-1.5 * delta))
	_pitch = lerpf(_pitch, clampf(vspeed / climb, -1.0, 1.0) * 0.025, 1.0 - exp(-1.5 * delta))
	# A barrier stop: she rears a little (nose up) while braking and shudders.
	var rear := 0.0
	if _brake > 0.0:
		rear = SkyDB.BARRIER_REAR * sin(PI * (1.0 - _brake / SkyDB.BARRIER_BRAKE_SECONDS))
	_shake = maxf(_shake - delta / SkyDB.BARRIER_SHUDDER_SECONDS, 0.0)
	_shake_t += delta
	var shudder := SkyDB.BARRIER_SHUDDER * _shake * _shake * sin(_shake_t * 23.0)
	_move_ship(Transform3D(Basis.from_euler(Vector3(_pitch + rear + shudder * 0.4, _yaw, _roll + shudder)), pos))


var _colliders: Array[Node3D] = []
var _colliders_age: float = 999.0


## Moves the ship and puts its colliders there at once (Godot otherwise
## moves them at the end of the frame, a frame after the players on deck
## were carried along, which lets them sink into a rising deck).
func _move_ship(t: Transform3D) -> void:
	ship.global_transform = t
	_colliders_age += get_physics_process_delta_time()
	if _colliders_age > 2.0:
		_colliders_age = 0.0
		_colliders.clear()
		_collect(ship)
	for n in _colliders:
		if is_instance_valid(n) and n.is_inside_tree():
			n.force_update_transform()


func _collect(n: Node) -> void:
	for c in n.get_children():
		if c.is_in_group("player"):
			continue
		if c is CollisionObject3D or (c is CSGShape3D and (c as CSGShape3D).is_root_shape() and (c as CSGShape3D).use_collision):
			_colliders.append(c as Node3D)
		_collect(c)


## Ground under the hull: rise over hills instead of scraping them.
func _keep_off_ground(pos: Vector3, delta: float) -> Vector3:
	var need := 0.0
	var basis := Basis.from_euler(Vector3(0.0, _yaw, 0.0))
	var keel: Array = KEEL
	var aft := ship.get_node_or_null("AftDeck") as Node3D
	if aft and aft.visible:
		keel = KEEL + [Vector3(0, 1, 62), Vector3(0, 1, 86)]
	for p in keel:
		var w: Vector3 = pos + basis * p
		var hit := _ray(w + Vector3.UP * 60.0, w - Vector3.UP * CLEARANCE)
		if not hit.is_empty():
			need = maxf(need, (hit.position as Vector3).y + CLEARANCE - w.y)
	if need > 0.0:
		pos.y += minf(need, 10.0 * delta)
		vspeed = maxf(vspeed, 0.0)
		speed *= 1.0 - 0.6 * delta
	return pos


## Something solid straight ahead (or behind when going astern): a soft bump.
func _bump_ahead(pos: Vector3, vel: Vector3) -> Vector3:
	var flat := Vector3(vel.x, 0.0, vel.z)
	if flat.length() < 0.6:
		return pos
	var dir := flat.normalized()
	var basis := Basis.from_euler(Vector3(0.0, _yaw, 0.0))
	var astern := speed < 0.0
	var origins := [Vector3(0, 6, 58 if not ship.get_node_or_null("AftDeck") or not ship.get_node("AftDeck").visible else 88), Vector3(0, 30, 36)] if astern \
		else [Vector3(0, 5, -40), Vector3(0, 30, -16), Vector3(-9, 8, -6), Vector3(9, 8, -6)]
	var reach := flat.length() * 1.2 + 6.0
	for o in origins:
		var w: Vector3 = pos + basis * o
		var hit := _ray(w, w + dir * reach)
		if not hit.is_empty():
			_bump(dir)
			return pos - dir * 0.6
	return pos


func _bump(dir: Vector3) -> void:
	# Brass plating: the hull shrugs a bump off (shorter stop, smaller bounce).
	var plated := Progress.is_built("brass_plating")
	var bounce := UpgradesDB.PLATED_BOUNCE if plated else 1.0
	speed = -signf(speed) * minf(absf(speed) * 0.35 + 1.0, 4.0) * bounce
	wind = -dir * 2.0 * bounce
	_stun = UpgradesDB.PLATED_STUN if plated else 1.6
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("ship_bump", ship.global_position)
	_note("bump", "Bonk! Pelicarn nudges the island and bounces back. Nothing broken, only pride.", 5.0)


## Locked seas: a wall of weather around each of their islands.
func _barriers(pos: Vector3) -> Vector3:
	var sky := _sky()
	if sky == null:
		return pos
	var zone: Dictionary = sky.locked_zone_at(pos)
	if zone.is_empty():
		return pos
	var c: Vector3 = zone.center
	var out := Vector3(pos.x - c.x, 0.0, pos.z - c.z)
	if out.length() < 0.01:
		out = Vector3(0, 0, 1)
	out = out.normalized()
	var r: float = zone.radius
	pos.x = c.x + out.x * r
	pos.z = c.z + out.z * r
	var fwd := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	if fwd.dot(out) * speed < 0.0 and _brake <= 0.0 and _turn_away <= 0.0:
		# Reached the wall without seeing it coming (wind, a turn): brake now.
		_start_barrier_stop(zone, out)
	wind = wind.lerp(out * 1.5, 0.1)
	_note("barrier_" + str(zone.sea), str(zone.text), SkyDB.BARRIER_NOTE_SECONDS)
	return pos


## Round 7: a locked sea's wall within BARRIER_LOOKAHEAD seconds ahead starts
## the stop early, so she eases to a halt in front of it.
func _check_barrier_ahead() -> void:
	if _brake > 0.0 or _turn_away > 0.0 or absf(speed) < 0.5:
		return
	var sky := _sky()
	if sky == null:
		return
	var fwd := Vector3(-sin(_yaw), 0.0, -cos(_yaw)) * signf(speed)
	var look := absf(speed) * SkyDB.BARRIER_LOOKAHEAD + 6.0
	var zone: Dictionary = sky.locked_zone_at(ship.global_position + fwd * look)
	if zone.is_empty():
		return
	var c: Vector3 = zone.center
	var out := Vector3(ship.global_position.x - c.x, 0.0, ship.global_position.z - c.z)
	if out.length() < 0.01:
		out = Vector3(0, 0, 1)
	out = out.normalized()
	if fwd.dot(out) >= 0.0:
		return
	_start_barrier_stop(zone, out)
	_note("barrier_" + str(zone.sea), str(zone.text), SkyDB.BARRIER_NOTE_SECONDS)


## "Pelicarn turns back": the engines go to Stop (so holding the throttle open
## doesn't creep her back in, round 4 B9), she eases to a halt with a shudder
## over BARRIER_BRAKE_SECONDS, then turns to face out (round 7).
func _start_barrier_stop(zone: Dictionary, out: Vector3) -> void:
	_brake = SkyDB.BARRIER_BRAKE_SECONDS
	_brake_from = speed
	_shake = 1.0
	throttle = 0
	throttle_serial += 1
	_away_yaw = atan2(-out.x, -out.z)
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("ship_bump", ship.global_position)
	barrier_sea = str(zone.get("sea", ""))
	_push()


## The sea whose wall stopped her last (for the helm HUD's line); synced.
var barrier_sea: String = ""


## True while easing to a stop at, or turning away from, a sea's wall.
func barrier_stopping() -> bool:
	if not multiplayer.is_server():
		return barrier_sea != ""  # the host only sends it while she's stopping
	return _brake > 0.0 or _turn_away > 0.0


func _note(key: String, text: String, cooldown: float) -> void:
	if float(_note_cooldown.get(key, 0.0)) > 0.0:
		return
	_note_cooldown[key] = cooldown
	Events.notify(text)


## A ray that ignores the ship itself (its parts are remembered once hit).
func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var space := ship.get_world_3d().direct_space_state
	for i in 6:
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.exclude = _self_rids
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return {}
		var body := hit.get("collider") as Node
		if body and (body == ship or ship.is_ancestor_of(body) or body.is_in_group("player")):
			_self_rids.append(hit.rid)
			continue
		return hit
	return {}


# --- Helpers ----------------------------------------------------------------------

## The nearest island anchor (reachable ones only when asked).
func nearest_anchor(reachable_only: bool = false) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for a in ship.anchors():
		if reachable_only and not a.is_reachable():
			continue
		var d: float = (a.global_position - ship.global_position).length()
		if d < best_d:
			best = a
			best_d = d
	return best


## Compass heading in degrees (0 = north = -z, 90 = east = +x).
func heading() -> float:
	var f := -ship.global_basis.z
	return fposmod(rad_to_deg(atan2(f.x, -f.z)), 360.0)


# --- Co-op --------------------------------------------------------------------------

func net_state() -> Dictionary:
	return {"pilot": pilot_peer, "throttle": throttle, "free_flight": free_flight, "docking": docking.island_id if docking else "",
		"speed": snappedf(speed, 0.5), "stream": in_stream, "throttle_serial": throttle_serial,
		"barrier": barrier_sea if barrier_stopping() else ""}


func net_apply(d: Dictionary) -> void:
	if d.is_empty():
		return
	var was_free := free_flight
	var was_pilot := pilot_peer
	pilot_peer = int(d.get("pilot", 0))
	throttle = int(d.get("throttle", 0))
	throttle_serial = int(d.get("throttle_serial", throttle_serial))
	free_flight = bool(d.get("free_flight", false))
	speed = float(d.get("speed", 0.0))
	in_stream = bool(d.get("stream", false))
	barrier_sea = str(d.get("barrier", ""))
	var dock_id := str(d.get("docking", ""))
	docking = ship.find_anchor(dock_id) if dock_id != "" else null
	if free_flight and not was_free:
		ship.current_anchor = null
		ship.voyage_started.emit(null)
	elif was_free and not free_flight and not ship.traveling:
		# (the "ship" section, applied just before, names the anchor)
		var a: Node3D = ship.current_anchor if ship.current_anchor else nearest_anchor()
		ship.current_anchor = a
		ship.voyage_finished.emit(a)
	if pilot_peer != was_pilot:
		pilot_changed.emit(pilot_peer)
