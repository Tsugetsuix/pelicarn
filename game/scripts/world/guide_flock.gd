extends Node3D
## A passing skein in front of the helm. Speeds, scale, gaps, times and
## distances are guesses. Only the host chooses a course and measures pursuit.
const CRUISE := 16.0
const FOLLOW := 6.0
const GAP := 48.0
const FLAT := Vector3(1, 0, 1)
var save_key := "guide_flock"
var noted: Array[String] = []
var target := ""
var point := Vector3.ZERO
var course := Vector3.ZERO
var near_time := 0.0
var delay := 6.0
var elapsed := 0.0
var ship: Node3D
var flock: Node3D


func _ready() -> void:
	add_to_group("guide_flock")
	add_to_group("saved_section")
	ship = get_tree().get_first_node_in_group("ship")
	var tree := get_tree()
	Net.register_section(save_key, func() -> Variant:
		var n := tree.get_first_node_in_group("guide_flock")
		return n.snapshot() if n else {},
		func(v: Variant) -> void:
			var n := tree.get_first_node_in_group("guide_flock")
			if n:
				n.apply_snapshot(v))


func reset() -> void:
	from_dict({})


func to_dict() -> Dictionary:
	return {"noted": noted.duplicate()}


func from_dict(d: Dictionary) -> void:
	noted.assign(d.get("noted", []))
	target = ""
	delay = 6.0


func snapshot() -> Dictionary:
	var state := to_dict()
	state.target = target
	if target != "":
		state.point = point
		state.course = course
	return state


func apply_snapshot(state: Dictionary) -> void:
	noted.assign(state.get("noted", []))
	target = state.get("target", "")
	if target != "":
		point = state.point
		course = state.course


func note() -> String:
	for i in range(noted.size() - 1, -1, -1):
		var a: Node3D = ship.find_anchor(noted[i])
		if a and a.is_reachable() and noted[i] not in Restoration.visited:
			return "Gull trail   ·   The flock flew towards %s." % a.island_name
	return ""


## Check the whole line, including the safety margin around a locked island.
func clear_route(start: Vector3, end: Vector3) -> bool:
	for a: Node3D in ship.anchors():
		if a.is_reachable():
			continue
		var centre := a.to_global(Vector3(0, 0, -80)) * FLAT
		var foot := Geometry3D.get_closest_point_to_segment(centre, start * FLAT, end * FLAT)
		if foot.distance_to(centre) < SkyDB.BARRIER_RADIUS + 70:
			return false
	return true


func choose() -> void:
	var from := ship.global_position
	var forward := (-ship.global_basis.z * FLAT).normalized()
	var best := -INF
	for a: Node3D in ship.anchors():
		if not a.is_reachable() or a.island_id in Restoration.visited or a.island_id in noted:
			continue
		var to := (a.global_position - from) * FLAT
		var alignment := forward.dot(to.normalized())
		if to.length() < 370 or alignment < -0.15:
			continue
		var score := alignment - to.length() / 4000
		if score <= best:
			continue
		var side := (ship.global_basis.x * FLAT).normalized()
		var start := from + forward * 42 + Vector3.UP * 41 + side * (-34 if side.dot(to) > 0 else 34)
		if not clear_route(from, a.global_position) or not clear_route(start, a.global_position):
			continue
		target = a.island_id
		point = start
		course = ((a.global_position - start) * FLAT).normalized()
		best = score
		near_time = 0
		elapsed = 0


func advance(delta: float) -> void:
	if not multiplayer.is_server():
		return
	var f: Node = ship.flight
	if not ship.is_flying_free() or ship.traveling or f.docking or not f.pilot_peer \
			or Tutorial.guide_leading() or f.barrier_stopping():
		target = ""
		return
	if target == "":
		if f.speed > 5:
			delay -= delta
			if delay <= 0:
				choose()
				delay = GAP if target != "" else 3.0
		return
	var a: Node3D = ship.find_anchor(target)
	if not a or not a.is_reachable() or target in Restoration.visited or elapsed > 38 \
			or (a.global_position - point).dot(course) < 60 or not clear_route(point, a.global_position):
		target = ""
		return
	elapsed += delta
	point += course * CRUISE * delta
	var offset := point - ship.global_position
	var towards := (-ship.global_basis.z * FLAT).normalized().dot(course)
	if (offset * FLAT).length() < 90 and absf(offset.y - 30) < 42 and towards > 0.70 and f.speed > 7:
		near_time += delta
	else:
		near_time = maxf(0, near_time - delta)
	if near_time >= FOLLOW and target not in noted:
		noted.append(target)
		Progress.add_supplies(2)
		Achievements.award("as_the_gull_flies", Net.player_for_peer(f.pilot_peer))
		Events.notify("The gulls are bound for %s.  +2 supplies" % a.island_name)
		Net.push_now()


func _process(delta: float) -> void:
	if not is_instance_valid(ship):
		return
	if multiplayer.is_server():
		advance(delta)
	if target != "" and not flock:
		_build()
	if flock:
		flock.visible = target != ""
		if flock.visible:
			flock.global_position = point if multiplayer.is_server() or point.distance_to(flock.global_position) > 15 \
				else flock.global_position.lerp(point, 1.0 - exp(-10 * delta))
			flock.rotation.y = atan2(-course.x, -course.z)


func _build() -> void:
	flock = Node3D.new()
	add_child(flock)
	var model: PackedScene = load("res://assets/creatures/herring_gull/herring_gull.glb")
	for i in 11:
		var bird := model.instantiate() as Node3D
		flock.add_child(bird)
		var rank := ceili(i / 2.0)
		bird.position = Vector3(rank * (5 if i % 2 else -5), 1.6 * sin(i * 3.7), rank * 4 + sin(i))
		bird.scale = Vector3.ONE * 5.0
		var wrap := bird.find_child("Bandage", true, false) as Node3D
		if wrap:
			wrap.hide()
		var anim := bird.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if anim and anim.has_animation("fly"):
			anim.get_animation("fly").loop_mode = Animation.LOOP_LINEAR
			anim.speed_scale = 0.82 + 0.035 * i
			anim.play("fly")
			anim.seek(i * 0.13)
