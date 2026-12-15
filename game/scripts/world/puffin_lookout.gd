extends Node3D
## Maren's lookout (content plan after round 7, feature 1, 2026-12-15).
##
## A split rock on Puffin Isle's north clifftop, a few steps back from the edge.
## At dusk the puffins come home in three passes (DUSK_PASSES): a pair skims
## along the sea face below eye level, a group of three rises over the edge and
## sweeps just over the head of anyone at the rock, and a straggler lands by
## the little burrow beside it. The rest land at the colony burrows. By day a
## pair now and then flies from the colony out to sea over the rock
## (DAY_TRIPS). From the beach the same flight shows against the sky.
##
## Looks only, on every machine: the birds are decorative models (not
## creatures, never wildlife or patients), and where they are is worked out
## from the shared clock alone (GameClock, synced by the host), so every
## player sees the same flight with nothing sent over the network. Time skips
## and sleep just skip passes; nothing is saved. No marker, goal or prompt:
## Maren's line is the only hint. Achievement "mind_your_hat" (this machine's
## player) for being at the rock when the group skims over.
##
## Node: Island/PuffinLookout in test_island.tscn (after PuffinCliffs, which
## gives the ground and the burrows). Numbers are guesses.

## Where the rock is: clifftop angle (degrees, like PuffinCliffs; north = 180)
## and how far in from the sea face (m). Near where the north cliff path tops out.
const LOOKOUT_DEG := 193.0
const EDGE_BACK := 4.5
## Start hours of the evening passes (the sun sets at 18:00) and the day trips.
const DUSK_PASSES := [17.8, 18.5, 19.2]
const DAY_TRIPS := [9.5, 12.5, 15.5]
## Real seconds one pass / day trip takes at the default clock speed (scaled
## with GameClock.minutes_per_day so it stays the same flight).
const PASS_SECONDS := 26.0
const TRIP_SECONDS := 16.0
## Landed birds stay in view this long after the pass ends, then go in.
const LINGER_SECONDS := 10.0
## Day-trip birds stand at their burrows this long before they take off.
const TRIP_WAIT_SECONDS := 12.0
## Height (m above the ground at the rock) the group crosses the rock at: just
## over a standing head (~1.8 m).
const SKIM_HEIGHT := 2.5
## The pair's height below the rock's ground as it passes the cliff face.
const PAIR_DROP := 4.5
## Flight paths keep this far over the ground (m) except when landing.
const CLEARANCE := 1.6
const BIRDS := 6
const BIRD_SCALE := 1.9 * 1.3
## Nothing is shown or moved while this machine's camera is further away (m).
const SHOW_RANGE := 340.0
## The achievement: this machine's player within this flat distance (m) of the
## rock when the group crosses it.
const OVERHEAD_RANGE := 5.5
## Split rock: two halves of rock_large_a, this far apart (m), this scale.
const ROCK_GAP := 0.9
const ROCK_SCALE := 0.62
const ROCK_PROP := "res://assets/props/rock_large_a.glb"
const PUFFIN := "res://assets/creatures/puffin/puffin.glb"

## Island-local spot of the rock (on the ground), the outward (sea) direction
## and the sideways direction towards the colony.
var spot := Vector3.ZERO
var out_dir := Vector3.FORWARD
var side_dir := Vector3.RIGHT
## The straggler's burrow beside the rock (island-local, on the ground).
var near_burrow := Vector3.ZERO
## Colony burrows the others land at (island-local).
var landings: Array[Vector3] = []
var ready_ok := false

var _cliffs: Node3D
var _birds: Array = []  # [{node, anim, clip}]
var _paths: Dictionary = {}  # "dusk"/"day" -> Array of {curve: Curve3D, from, to, land}
var _hour := -1.0
var _skim_done := {}  # pass start -> true once its group crossed the rock
var _sounds := {}


func _ready() -> void:
	_cliffs = get_parent().get_node_or_null("PuffinCliffs") as Node3D
	if _cliffs == null or not _cliffs.has_method("edge_point"):
		return
	if _cliffs.has_method("build_cliffs"):
		_cliffs.build_cliffs()
	var p: Variant = _cliffs.edge_point(LOOKOUT_DEG, EDGE_BACK)
	if p == null:
		return
	spot = p
	var a := deg_to_rad(LOOKOUT_DEG)
	out_dir = Vector3(sin(a), 0, cos(a))
	_pick_landings()
	var to_colony := landings[0] - spot if not landings.is_empty() else Vector3(-out_dir.z, 0, out_dir.x)
	side_dir = (to_colony - out_dir * to_colony.dot(out_dir))
	side_dir.y = 0.0
	side_dir = side_dir.normalized() if side_dir.length() > 0.01 else Vector3(-out_dir.z, 0, out_dir.x)
	near_burrow = _ground(spot - out_dir * 2.2 + side_dir * 5.0)
	_build_rock()
	_build_burrow()
	_build_paths()
	_build_birds()
	ready_ok = true


# --- Places -------------------------------------------------------------------

func _ground(local: Vector3) -> Vector3:
	return Vector3(local.x, _cliffs.ground_y(local), local.z)


## The five colony burrows nearest the lookout (they are towards the colony).
func _pick_landings() -> void:
	var spots: Array = _cliffs.get("burrow_spots") if _cliffs.get("burrow_spots") != null else []
	var colony := deg_to_rad(166.0)
	var cands: Array = []
	for b in spots:
		var bp: Vector3 = b
		var ang := rad_to_deg(atan2(bp.x, bp.z))
		if absf(angle_difference(deg_to_rad(ang), colony)) < deg_to_rad(16.0) and bp.distance_to(spot) > 8.0:
			cands.append(bp)
	cands.sort_custom(func(x: Vector3, y: Vector3) -> bool: return x.distance_to(spot) < y.distance_to(spot))
	for i in mini(5, cands.size()):
		landings.append(cands[i])
	# Fallback: clifftop points towards the colony.
	var k := 0
	while landings.size() < 5 and k < 10:
		var t := 0.4 + k * 0.08
		var q: Vector3 = spot.lerp(Vector3(sin(colony) * 80.0, 0, cos(colony) * 80.0), t)
		landings.append(_ground(q))
		k += 1


func _build_rock() -> void:
	var rock := Node3D.new()
	rock.name = "SplitRock"
	rock.position = spot
	# The split faces the sea: look through the gap and you look out to sea.
	rock.rotation.y = atan2(out_dir.x, out_dir.z)
	add_child(rock)
	if not ResourceLoader.exists(ROCK_PROP):
		return
	var scene: PackedScene = load(ROCK_PROP)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var half := scene.instantiate() as Node3D
		half.name = "Half" + ("L" if i == 0 else "R")
		half.scale = Vector3.ONE * ROCK_SCALE
		# Long side along the sea direction, leaning apart a little.
		half.rotation = Vector3(0, PI / 2 + s * 0.12, s * 0.16)
		half.position = Vector3(s * (ROCK_GAP * 0.5 + 0.55), -0.15, 0)
		rock.add_child(half)
	LookRock.apply(rock, LookRock.theme_of(get_parent()))


func _build_burrow() -> void:
	var shore: Variant = load("res://scripts/world/puffin_shore.gd")
	if shore == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = "LookoutBurrow"
	mi.mesh = shore.burrow_mesh()
	mi.position = near_burrow + Vector3(0, -0.06, 0)
	mi.rotation.y = atan2(-out_dir.x, -out_dir.z)
	mi.add_to_group("no_rock")
	add_child(mi)


# --- Flight paths -------------------------------------------------------------

## Island-local point from the rock: `f` metres out to sea, `s` towards the
## colony, at height `y` above the rock's ground.
func _at(f: float, s: float, y: float) -> Vector3:
	return spot + out_dir * f + side_dir * s + Vector3(0, y, 0)


func _build_paths() -> void:
	var sea_y := -spot.y  # y relative to the rock's ground for sea level
	var edge := EDGE_BACK
	var dusk: Array = []
	# The pair (birds 0, 1): along the sea face below eye level, then up to the colony.
	for i in 2:
		var o := float(i)
		var pts: Array[Vector3] = [
			_at(130.0, -22.0 + o * 1.5, sea_y + 4.0),
			_at(60.0, -8.0 + o * 1.2, -PAIR_DROP - 4.0),
			_at(edge + 11.0 + o, 1.0 + o * 1.3, -PAIR_DROP),
			_at(edge + 10.0 + o, 16.0, -PAIR_DROP + 0.5),
			_at(edge + 6.0 + o, 26.0 + o, 1.5),
		]
		_add_landing(pts, landings[i])
		dusk.append({"pts": pts, "from": 0.0 + o * 0.03, "to": 0.62 + o * 0.03, "land": true})
	# The group (birds 2-4): up over the edge and just over the rock.
	for i in 3:
		var o := float(i) - 1.0
		var pts: Array[Vector3] = [
			_at(125.0, -36.0 + o * 3.0, sea_y + 9.0),
			_at(45.0, -10.0 + o * 1.5, -2.0 + o * 0.4),
			_at(edge + 3.0, -2.0 + o * 0.9, 1.6 + absf(o) * 0.3),
			_at(0.0, o * 0.8, SKIM_HEIGHT + absf(o) * 0.35),
			_at(-14.0, 4.0 + o * 1.4, 5.0),
			_at(-9.0, 18.0 + o * 1.4, 5.5),
		]
		_add_landing(pts, landings[2 + i])
		dusk.append({"pts": pts, "from": 0.14 + absf(o) * 0.025 + (0.01 if o > 0 else 0.0), "to": 0.86 + o * 0.02, "land": true})
	# The straggler (bird 5): late, low past the rock's side, lands by the burrow beside it.
	var sp: Array[Vector3] = [
		_at(100.0, 20.0, sea_y + 6.0),
		_at(edge + 7.0, 5.0, -1.0),
		_at(1.5, 3.0, 1.5),
	]
	_add_landing(sp, near_burrow)
	dusk.append({"pts": sp, "from": 0.6, "to": 0.97, "land": true})
	_paths["dusk"] = _bake(dusk)
	# Day trip (birds 0, 1): from the colony out over the rock to sea.
	var day: Array = []
	for i in 2:
		var o := float(i)
		var b: Vector3 = landings[i]
		var pts: Array[Vector3] = [
			b,
			b + Vector3(0, 0.8, 0) + (spot - b).normalized() * 1.2,
			b + Vector3(0, 3.5, 0) + (spot - b) * 0.35,
			_at(-1.0, o * 1.2, 4.2 + o * 0.6),
			_at(edge + 10.0, -3.0 + o, -2.0),
			_at(90.0, -14.0 + o * 2.0, sea_y + 6.0),
			_at(200.0, -24.0 + o * 3.0, sea_y + 5.0),
		]
		day.append({"pts": pts, "from": 0.04 + o * 0.08, "to": 0.92 + o * 0.08, "land": false})
	_paths["day"] = _bake(day)


## Ends a path at `b`: in over the burrow from above, then down onto it.
func _add_landing(pts: Array[Vector3], b: Vector3) -> void:
	var last: Vector3 = pts[pts.size() - 1]
	var dir := Vector3(b.x - last.x, 0, b.z - last.z).normalized()
	pts.append(b - dir * 3.5 + Vector3(0, 2.6, 0))
	pts.append(b - dir * 1.0 + Vector3(0, 0.7, 0))
	pts.append(b)


## Lifts control points clear of the ground (not the landing ones) and makes
## a smooth Curve3D through them.
func _bake(list: Array) -> Array:
	for e in list:
		var pts: Array[Vector3] = e.pts
		var n := pts.size()
		var keep := 2 if e.land else 0
		var start := 0 if e.land else 3
		for i in range(start, n - keep):
			var g: float = _cliffs.ground_y(pts[i])
			pts[i].y = maxf(pts[i].y, maxf(g, 0.0) + CLEARANCE + 0.6)
		var c := Curve3D.new()
		c.bake_interval = 0.4
		for i in n:
			var prev: Vector3 = pts[maxi(i - 1, 0)]
			var next: Vector3 = pts[mini(i + 1, n - 1)]
			var tan := (next - prev) / 6.0
			c.add_point(pts[i], -tan if i > 0 else Vector3.ZERO, tan if i < n - 1 else Vector3.ZERO)
		e["curve"] = c
	return list


# --- Birds --------------------------------------------------------------------

func _build_birds() -> void:
	if not ResourceLoader.exists(PUFFIN):
		return
	var scene: PackedScene = load(PUFFIN)
	for i in BIRDS:
		var n := Node3D.new()
		n.name = "Puffin%d" % i
		n.visible = false
		n.add_to_group("ambient_animal")
		var m := scene.instantiate() as Node3D
		m.name = "Model"
		m.scale = Vector3.ONE * BIRD_SCALE
		n.add_child(m)
		var bandage := m.find_child("Bandage", true, false)
		if bandage is Node3D:
			bandage.visible = false
		for gi in m.find_children("*", "GeometryInstance3D", true, false):
			(gi as GeometryInstance3D).visibility_range_end = 260.0
		var anim := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if anim:
			for clip in anim.get_animation_list():
				anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		add_child(n)
		_birds.append({"node": n, "anim": anim, "clip": ""})


func _play(b: Dictionary, clip: String, speed := 1.0) -> void:
	var anim: AnimationPlayer = b.anim
	if anim == null:
		return
	if not anim.has_animation(clip):
		clip = "idle"
	anim.speed_scale = speed
	if b.clip != clip:
		b.clip = clip
		anim.play(clip, 0.25)


## Game hours per real second at the current clock speed.
static func hours_per_second() -> float:
	var clock: Node = Engine.get_main_loop().root.get_node_or_null("/root/GameClock") if Engine.get_main_loop() else null
	var mpd: float = clock.minutes_per_day if clock != null else 20.0
	return 24.0 / (maxf(mpd, 0.1) * 60.0)


## The pass (dusk or day) going on at `hour`: {kind, start, u} with u = 0..1
## through the flight (below 0 waiting, above 1 lingering), or {} for none.
static func pass_at(hour: float) -> Dictionary:
	var hps := hours_per_second()
	var best := {}
	for kind in ["dusk", "day"]:
		var starts: Array = DUSK_PASSES if kind == "dusk" else DAY_TRIPS
		var dur: float = (PASS_SECONDS if kind == "dusk" else TRIP_SECONDS) * hps
		var pre: float = (0.0 if kind == "dusk" else TRIP_WAIT_SECONDS) * hps
		var post: float = (LINGER_SECONDS if kind == "dusk" else 0.0) * hps
		for s in starts:
			var st: float = s
			if hour >= st - pre and hour <= st + dur + post:
				if best.is_empty() or st > float(best.start):
					best = {"kind": kind, "start": st, "u": (hour - st) / dur}
	return best


## Where bird `i` is at `hour` (island-local) and whether it shows: {show,
## pos, dir, landed, flying}. A pure function of the hour, the same on every machine.
func bird_pose(i: int, hour: float) -> Dictionary:
	var p := pass_at(hour)
	if p.is_empty() or not _paths.has(p.kind):
		return {"show": false}
	var list: Array = _paths[p.kind]
	if i >= list.size():
		return {"show": false}
	var e: Dictionary = list[i]
	var c: Curve3D = e.curve
	var u: float = p.u
	var k := clampf((u - float(e.from)) / (float(e.to) - float(e.from)), 0.0, 1.0)
	if u < float(e.from):
		if p.kind == "day":
			return {"show": true, "pos": c.sample_baked(0.0), "dir": side_dir, "landed": true, "flying": false}
		return {"show": false}
	var length := c.get_baked_length()
	if k >= 1.0:
		if not e.land:
			return {"show": false}
		var end := c.sample_baked(length)
		return {"show": true, "pos": end, "dir": (end - c.sample_baked(length - 1.5)), "landed": true, "flying": false}
	# Arriving birds slow into the landing; leaving ones speed up out to sea.
	var t := 1.0 - pow(1.0 - k, 1.35) if e.land else pow(k, 1.2)
	var off := t * length
	var pos := c.sample_baked(off, true)
	var ahead := c.sample_baked(minf(off + 1.0, length), true)
	var dir := ahead - pos
	if dir.length() < 0.01:
		dir = pos - c.sample_baked(maxf(off - 1.0, 0.0), true)
	return {"show": true, "pos": pos, "dir": dir, "landed": false, "flying": length - off > 0.6}


func _process(delta: float) -> void:
	if not ready_ok:
		return
	var clock := get_node_or_null("/root/GameClock")
	if clock == null:
		return
	# A smooth local clock: clients only get the host's time a few times a
	# second, so follow it gently and jump only on a real skip.
	var now: float = clock.time_of_day
	if _hour < 0.0:
		_hour = now
	elif not clock.paused:
		_hour += delta * hours_per_second()
	var diff := wrapf(now - _hour, -12.0, 12.0)
	if absf(diff) > 0.05:
		_hour = now
	else:
		_hour += diff * minf(1.0, delta * 2.0)
	_hour = fposmod(_hour, 24.0)
	var cam := get_viewport().get_camera_3d() if get_viewport() else null
	var far := cam != null and cam.global_position.distance_to(to_global(spot)) > SHOW_RANGE
	update_birds(_hour, far, delta)


## Places the birds for `hour` (tests call it directly). `hidden` hides all.
func update_birds(hour: float, hidden := false, delta := 0.0) -> void:
	for i in _birds.size():
		var b: Dictionary = _birds[i]
		var n: Node3D = b.node
		var pose := {} if hidden else bird_pose(i, hour)
		if pose.is_empty() or not pose.show:
			n.visible = false
			continue
		n.visible = true
		var pos: Vector3 = pose.pos
		n.position = pos
		var d: Vector3 = pose.dir
		var flat := Vector3(d.x, 0, d.z)
		if flat.length() > 0.01:
			var yaw := atan2(-flat.x, -flat.z)
			var turn := angle_difference(n.rotation.y, yaw)
			n.rotation.y = yaw
			# Bank into turns, pitch with the climb (looks only).
			var bank := clampf(-turn * 6.0, -0.6, 0.6) if pose.flying else 0.0
			n.rotation.z = lerpf(n.rotation.z, bank, minf(1.0, delta * 4.0)) if delta > 0.0 else bank
			n.rotation.x = clampf(atan2(d.y, flat.length()) * 0.6, -0.5, 0.5) if pose.flying else 0.0
		if pose.flying:
			_play(b, "fly", 1.15)
		else:
			_play(b, "idle", 1.0)
	_cues(hour)


## Wing sounds as the group crosses the rock, calls on landing, and the
## achievement for this machine's player at the rock.
func _cues(hour: float) -> void:
	var p := pass_at(hour)
	if p.is_empty() or p.kind != "dusk":
		return
	var key := "%s" % p.start
	var cross: float = _cross_u()
	if p.u >= cross and not _skim_done.has(key):
		_skim_done[key] = true
		var at := to_global(spot + Vector3(0, SKIM_HEIGHT, 0))
		var audio := get_node_or_null("/root/Audio")
		if audio:
			audio.play_sfx("startle_flap", at, -2.0)
			audio.play_creature_call("puffin", at)
		var me := _local_player()
		if me != null:
			var flat := me.global_position - to_global(spot)
			flat.y = 0.0
			if flat.length() < OVERHEAD_RANGE and absf(me.global_position.y - to_global(spot).y) < 4.0:
				var ach := get_node_or_null("/root/Achievements")
				if ach and ach.has_method("unlock"):
					ach.unlock("mind_your_hat")
	if p.u >= 0.9 and not _sounds.has(key):
		_sounds[key] = true
		var audio2 := get_node_or_null("/root/Audio")
		if audio2 and not landings.is_empty():
			audio2.play_creature_call("puffin", to_global(landings[0]))


## How far (0..1 of the pass) the middle bird of the group is when it is over the rock.
func _cross_u() -> float:
	if not _paths.has("dusk") or (_paths.dusk as Array).size() < 4:
		return 2.0
	var e: Dictionary = _paths.dusk[3]
	var c: Curve3D = e.curve
	var off := c.get_closest_offset(spot + Vector3(0, SKIM_HEIGHT, 0))
	var t := off / maxf(c.get_baked_length(), 0.01)
	# invert t = 1 - (1 - k)^1.35
	var k := 1.0 - pow(maxf(1.0 - t, 0.0), 1.0 / 1.35)
	return float(e.from) + k * (float(e.to) - float(e.from))


func _local_player() -> Node3D:
	var net := get_node_or_null("/root/Net")
	if net and net.has_method("local_player"):
		return net.local_player() as Node3D
	return get_tree().get_first_node_in_group("player") as Node3D
