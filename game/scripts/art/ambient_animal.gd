extends Node3D
## A decorative wild animal that lives on an island (made by ambient_island.gd).
## No collision and never interactable: it only makes the island feel alive.
##
## Modes:
##   walk   - wanders between nearby free spots, idles, sleeps at night.
##            Birds that can fly hop into the air and land further away when
##            someone walks up; others trot away.
##   shore  - like walk but short scuttles along the beach (crabs go sideways).
##   lounge - stays put on the ground, dozing and looking around (seals, herons).
##   swim   - paddles about on the water near its home spot, bobbing.
##   fly    - circles over the island (gulls, eagles, bats at night).

const FLEE_DIST := 4.5

var life: Node3D
var species := ""
var mode := "walk"
var scale_factor := 1.6
var walk_speed := 0.9
var can_fly := false
var nocturnal := false
var sideways := false
## Hidden in the hours it is asleep instead of dozing (bats, owls).
var hide_when_asleep := false
## For fly mode: circle centre (global), radius, height above it, speed (m/s).
var circle_center := Vector3.ZERO
var circle_radius := 25.0
var circle_height := 15.0
var fly_speed := 6.0
## For swim mode: water height and how far it drifts from home.
var water_y := 0.0
var swim_range := 4.0
var on_back := false

var _model: Node3D
var _anim: AnimationPlayer
var _clip := ""
var _state := "idle"
var _timer := 0.0
var _target := Vector3.ZERO
var _speed := 0.0
var _home := Vector3.ZERO
var _angle := 0.0
var _phase := 0.0
var _ground_timer := 0.0
var _ground_y := 0.0
var _hop_from := Vector3.ZERO
var _hop_to := Vector3.ZERO
var _hop_t := 0.0
var _hop_len := 1.0
var _hop_h := 4.0
var _asleep := false
## Fly mode (round 7, item 3): the least height above circle_center per slice of
## the circle that keeps the bird FLY_CLEAR above the ground under its path
## (measured once with rays), so circling birds rise over cliffs instead of
## flying through them. Empty until measured.
var _lift_ring := PackedFloat32Array()
var _lift := 0.0
## Slices of the circle measured, metres kept between a flyer and the ground,
## and how fast (1/s) the extra height eases in and out.
const LIFT_SLICES := 48
const FLY_CLEAR := 3.0
const LIFT_EASE := 1.5
## Round 8 (B1): ambient animals of a kind that can be hurt keep this far
## from a hurt creature nobody has helped yet, so the patient stands out.
## They shrink away (looks only, every machine) and come back once it is aided.
const HURT_CLEAR := 12.0
const HURT_CHECK_EVERY := 0.6
const HURT_FADE := 2.0
var _hurt_t := randf() * HURT_CHECK_EVERY
var _hurt_near := false
var _hurt_k := 0.0


func setup(model_scene: PackedScene) -> void:
	add_to_group("ambient_animal")  # LookNightRim: a moonlit edge at night (round 7)
	_model = model_scene.instantiate() as Node3D
	_model.name = "Model"
	_model.scale = Vector3.ONE * scale_factor
	add_child(_model)
	var bandage := _model.find_child("Bandage", true, false)
	if bandage is Node3D:
		bandage.visible = false
	for gi in _model.find_children("*", "GeometryInstance3D", true, false):
		var g := gi as GeometryInstance3D
		g.visibility_range_end = 140.0 if mode != "fly" else 260.0
		if scale_factor * 0.5 < 0.5:
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim:
		for clip in _anim.get_animation_list():
			_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	if sideways:
		_model.rotation.y = PI / 2
	if on_back:
		_model.rotation.z = PI
		_model.position.y = 0.25 * scale_factor
	_phase = randf() * TAU


func _ready() -> void:
	_home = global_position
	_ground_y = global_position.y
	_angle = randf() * TAU
	match mode:
		"fly":
			_state = "circle"
			_play("fly", randf_range(0.9, 1.15))
			_angle = randf() * TAU
		"swim":
			_state = "swim"
			_target = _home
			_play("idle", randf_range(0.8, 1.1))
		"lounge":
			_state = "idle"
			_play("idle" if randf() < 0.6 else "sleep")
			_timer = randf_range(3, 12)
		_:
			_state = "idle"
			_timer = randf_range(0.5, 5.0)
			_play("idle")
	if _anim and _anim.current_animation_length > 0.0:
		_anim.seek(randf() * _anim.current_animation_length, true)


func _play(clip: String, speed := 1.0) -> void:
	if _anim == null:
		return
	if not _anim.has_animation(clip):
		clip = "idle"
	_anim.speed_scale = speed
	if _clip != clip:
		_clip = clip
		_anim.play(clip, 0.3)


## Whether this animal should be asleep now.
func _sleep_time() -> bool:
	var h: float = life.hour if life else 12.0
	var night := h >= 21.0 or h < 5.5
	return not night if nocturnal else night


func _process(delta: float) -> void:
	_phase += delta
	_update_hurt_clear(delta)
	if _hurt_k >= 0.99:
		return
	var sleepy := _sleep_time()
	if hide_when_asleep:
		visible = not sleepy
		if sleepy:
			return
	match _state:
		"circle":
			_do_circle(delta)
		"swim":
			_do_swim(delta)
		"hop":
			_do_hop(delta)
		"walk", "flee":
			if sleepy and _state == "walk":
				_start_sleep()
			else:
				_do_walk(delta)
		"sleep":
			if not sleepy:
				_state = "idle"
				_timer = randf_range(1, 3)
				_play("idle")
		_:
			_do_idle(delta, sleepy)


func _do_idle(delta: float, sleepy: bool) -> void:
	if sleepy and mode != "swim":
		_start_sleep()
		return
	if mode != "lounge" and _check_flee():
		return
	_timer -= delta
	if _timer > 0.0:
		return
	if mode == "lounge":
		_play("sleep" if _clip == "idle" and randf() < 0.4 else "idle")
		_timer = randf_range(5, 14)
		if _clip == "idle":
			rotation.y += randf_range(-0.8, 0.8)
		return
	var reach := 2.5 if mode == "shore" else 7.0
	var p: Variant = life.pick_near(global_position, reach * 0.4, reach, mode == "shore")
	if p == null:
		_timer = randf_range(1, 3)
		return
	_target = p
	_state = "walk"
	_speed = walk_speed * randf_range(0.8, 1.2)
	_play("walk", clampf(_speed / maxf(walk_speed, 0.1), 0.7, 2.5))


func _start_sleep() -> void:
	_state = "sleep"
	_play("sleep", 0.8)


func _check_flee() -> bool:
	var v: Variant = life.nearest_viewer(global_position, FLEE_DIST)
	if v == null:
		return false
	var away: Vector3 = global_position - (v as Vector3)
	away.y = 0
	if away.length() < 0.1:
		away = Vector3(randf() - 0.5, 0, randf() - 0.5)
	away = away.normalized()
	if can_fly:
		var land: Variant = life.pick_away(global_position, away, 12.0, 24.0, mode == "shore")
		if land != null:
			_start_hop(land, randf_range(3.5, 6.0))
			return true
	var run: Variant = life.pick_away(global_position, away, 3.0, 7.0, mode == "shore")
	if run == null:
		return false
	_target = run
	_state = "flee"
	_speed = maxf(walk_speed * 3.0, 2.2)
	_play("walk", 2.4)
	return true


func _do_walk(delta: float) -> void:
	var to := _target - global_position
	to.y = 0
	var dist := to.length()
	if dist < 0.15:
		_state = "idle"
		_timer = randf_range(2.0, 7.0) if mode != "shore" else randf_range(0.6, 2.5)
		_play("idle")
		return
	if _state == "walk" and _check_flee():
		return
	var dir := to / dist
	var step := minf(_speed * delta, dist)
	var p := global_position + dir * step
	_ground_timer -= delta
	if _ground_timer <= 0.0:
		_ground_timer = 0.25
		var g: Variant = life.ground_at(p)
		if g != null:
			_ground_y = (g as Vector3).y
	p.y = lerpf(global_position.y, _ground_y, minf(1.0, delta * 8.0))
	global_position = p
	_face(dir, delta)


func _face(dir: Vector3, delta: float, rate := 6.0) -> void:
	var want := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, want, minf(1.0, rate * delta))


func _start_hop(to: Vector3, height: float) -> void:
	_hop_from = global_position
	_hop_to = to
	_hop_t = 0.0
	_hop_h = height
	_hop_len = maxf(1.0, _hop_from.distance_to(_hop_to) / 5.5)
	_state = "hop"
	_play("fly", 1.3)


func _do_hop(delta: float) -> void:
	_hop_t += delta / _hop_len
	var t := minf(_hop_t, 1.0)
	var p := _hop_from.lerp(_hop_to, t)
	p.y += sin(t * PI) * _hop_h
	var dir := _hop_to - _hop_from
	dir.y = 0
	if dir.length() > 0.01:
		_face(dir.normalized(), delta, 8.0)
	global_position = p
	if t >= 1.0:
		_ground_y = _hop_to.y
		_state = "idle"
		_timer = randf_range(3, 8)
		_play("idle")


func _do_circle(delta: float) -> void:
	_angle += delta * fly_speed / maxf(circle_radius, 1.0)
	var r := circle_radius * (1.0 + 0.15 * sin(_angle * 0.7 + _phase))
	var p := circle_center + Vector3(sin(_angle) * r, circle_height + sin(_angle * 1.3 + _phase) * 2.0, cos(_angle) * r)
	if _lift_ring.is_empty():
		_measure_lift()
	if not _lift_ring.is_empty():
		# Look a slice ahead too, so the bird climbs before the cliff, not in it.
		var f := fposmod(_angle, TAU) / TAU * LIFT_SLICES
		var i := int(f) % LIFT_SLICES
		var need := maxf(_lift_ring[i], maxf(_lift_ring[(i + 1) % LIFT_SLICES], _lift_ring[(i + LIFT_SLICES - 1) % LIFT_SLICES]))
		var want := maxf(0.0, need - (p.y - circle_center.y))
		_lift = lerpf(_lift, want, minf(1.0, delta * LIFT_EASE)) if want < _lift else maxf(_lift, want)
		p.y += _lift
	var dir := p - global_position
	global_position = p
	if dir.length() > 0.001:
		var flat := Vector3(dir.x, 0, dir.z).normalized()
		rotation.y = atan2(-flat.x, -flat.z)
		# Bank into the turn.
		rotation.z = lerpf(rotation.z, -0.35, minf(1.0, delta * 2.0))


## Fills _lift_ring: for each slice of the circle, the height above
## circle_center the bird needs to stay FLY_CLEAR over the highest ground
## under its path (inner and outer edge of the radius wobble).
func _measure_lift() -> void:
	if not is_inside_tree():
		return
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var q := PhysicsRayQueryParameters3D.new()
	var ring := PackedFloat32Array()
	ring.resize(LIFT_SLICES)
	for k in LIFT_SLICES:
		var a := TAU * (k + 0.5) / LIFT_SLICES
		var need := -INF
		for rr in [0.82, 1.0, 1.18]:
			var x := circle_center + Vector3(sin(a), 0, cos(a)) * circle_radius * float(rr)
			q.from = Vector3(x.x, circle_center.y + 150.0, x.z)
			q.to = Vector3(x.x, circle_center.y - 10.0, x.z)
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				need = maxf(need, (hit.position as Vector3).y - circle_center.y + FLY_CLEAR)
		ring[k] = need
	_lift_ring = ring


func _do_swim(delta: float) -> void:
	var to := _target - global_position
	to.y = 0
	var dist := to.length()
	if dist < 0.2:
		_timer -= delta
		if _timer <= 0.0:
			var a := randf() * TAU
			_target = _home + Vector3(sin(a), 0, cos(a)) * randf_range(0.5, swim_range)
			_timer = randf_range(2.0, 6.0)
	else:
		var dir := to / dist
		var v: Variant = life.nearest_viewer(global_position, 6.0)
		var spd := 0.35
		if v != null:
			spd = 1.2
		global_position += dir * minf(spd * delta, dist)
		_face(dir, delta, 2.0)
	var p := global_position
	p.y = water_y + sin(_phase * 1.7) * 0.05
	global_position = p
	rotation.z = sin(_phase * 0.9) * 0.06


## Fades the animal out while an unaided hurt creature lies within HURT_CLEAR.
func _update_hurt_clear(delta: float) -> void:
	if mode == "fly" or mode == "swim" or _model == null:
		return
	_hurt_t -= delta
	if _hurt_t <= 0.0:
		_hurt_t = HURT_CHECK_EVERY
		_hurt_near = hurt_creature_near(self, global_position)
	var want := 1.0 if _hurt_near else 0.0
	if is_equal_approx(_hurt_k, want):
		return
	_hurt_k = move_toward(_hurt_k, want, delta / HURT_FADE)
	_model.scale = Vector3.ONE * scale_factor * maxf(0.001, 1.0 - _hurt_k)
	_model.visible = _hurt_k < 0.99


## True when a hurt, still unaided, loose creature is within HURT_CLEAR of `at`.
static func hurt_creature_near(from: Node, at: Vector3) -> bool:
	for c in from.get_tree().get_nodes_in_group("creature"):
		if c.get("wild_healthy") == true or bool(c.get("aided")) or int(c.get("state")) != 0:
			continue
		if str(c.get("injury")) == "" or c.get("carrier") != null:
			continue
		if (c as Node3D).global_position.distance_to(at) < HURT_CLEAR:
			return true
	return false
