extends Node
## Gathering food and medicine on the islands (autoload "Forage"; data in
## ForageDB, design note in "Pelicarn gathering.md").
##
## Every island gets the forage spots listed in ForageDB.ISLANDS: berry
## bushes, herb patches, rock pools, seaweed, grub logs, night flowers and a
## fishing spot. Press E on a ripe one and what it gives goes straight into
## the ship's stores: food into the pantry as fresh food (Progress.pantry;
## the pantry crates hand it out first, and a patient fed fresh food heals
## faster), herbs into Dr. Ada's medicine chest (Progress.medicine; the
## treatment table uses the right one by itself). Then the spot is bare until
## a random number of game hours has passed (Progress.gathered holds when it
## is ready again; never-picked spots ripen staggered).
##
## Fishing: E casts a line, the bobber bobs, and after a few seconds it is
## pulled under: E again within ForageDB.BITE_WINDOW lands a fish (E too early
## reels in an empty hook). After ForageDB.CATCHES fish the spot rests.
##
## Placement works like Restoration: when a player comes near an island the
## host works out where its spots go (`_geo`, from terrain areas on generated
## islands, raycasts around the centre on hand-built ones) and every machine
## builds the same ForageSpot nodes under the world's "Forage" node, named by
## spot id. Co-op: Net section "forage" sends the placement and who is fishing
## where; ready times ride in the "progress" section. E from a client reaches
## the host through Net.request_interact like everything else.

const SpotScript := preload("res://scripts/world/forage_spot.gd")

## Spots are worked out and built when a player is this close to an island.
const BUILD_RANGE := 230.0
const ANCHOR_OFFSET := Vector3(0, 0, 80)
## Keep spots off the ship's landing and away from each other and from
## anything else you press E on.
const SHIP_CLEAR := 45.0
const SPACING := 7.0
const OTHER_CLEAR := 3.5
## Free air needed over a spot (huts, walls, trees and cliff faces keep out).
const CLEAR_RADIUS := 1.1
## Hand-built islands: land spots are looked for this far from the centre.
const LAND_RING := Vector2(6.0, 55.0)

## island id -> [[spot id, kind, [x, y, z], yaw, [wx, wy, wz]], ...] (global)
var _geo: Dictionary = {}
## Host: spot id -> {"peer", "bite_at", "bite_end", "biting"}
var _fishing: Dictionary = {}
## Host: spot id -> fish caught since the spot last rested.
var _catches: Dictionary = {}
## Clients: spot id -> [peer, biting] from the host.
var _fish_view: Dictionary = {}
var _time: float = 0.0
var _tick: float = 0.0
var _failed: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var net := get_node_or_null("/root/Net")
	if net:
		net.register_section("forage", _net_get, _net_set)
		# Who fishes where changes often: its own small section.
		net.register_section("forage_fish", _net_get_fish, func(v: Variant) -> void: _fish_view = v as Dictionary)


func reset() -> void:
	_geo = {}
	_fishing = {}
	_catches = {}
	_fish_view = {}
	_failed = {}
	var root := _root(false)
	if root:
		for c in root.get_children():
			c.queue_free()


# --- Questions anyone can ask ------------------------------------------------------

func is_ready(spot_id: String, kind: String) -> bool:
	var progress := get_node_or_null("/root/Progress")
	if progress == null or not progress.can_gather(spot_id):
		return false
	if bool(ForageDB.kind(kind).get("night", false)):
		return is_night_open()
	return true


## Night flowers are open from 20:00 until 05:00.
static func is_night_open() -> bool:
	var h: float = Engine.get_main_loop().root.get_node("GameClock").time_of_day
	return h >= 20.0 or h < 5.0


## [peer, biting] while someone fishes at this spot, else [].
func fishing_state(spot_id: String) -> Array:
	if multiplayer.is_server():
		var f: Dictionary = _fishing.get(spot_id, {})
		return [] if f.is_empty() else [int(f.peer), bool(f.biting)]
	return _fish_view.get(spot_id, [])


func can_use(spot: Node3D, player: Node3D) -> bool:
	if player == null or player.get("carried") != null:
		return false
	var kind := str(spot.get("kind"))
	var id := str(spot.get("spot_id"))
	if kind == "fishing":
		var st := fishing_state(id)
		if not st.is_empty():
			return int(st[0]) == player.get_multiplayer_authority()
	# An unripe spot can still be looked at: its prompt says when it is ready
	# and E answers with the same words (round 8 B7).
	return true


func prompt_for(spot: Node3D) -> String:
	var kind := str(spot.get("kind"))
	var id := str(spot.get("spot_id"))
	var info := ForageDB.kind(kind)
	if kind == "fishing":
		var st := fishing_state(id)
		if not st.is_empty():
			var me := _local_peer()
			if int(st[0]) != me:
				return ""
			return "E: Reel in!" if bool(st[1]) else "Wait for a bite...  (E reels in)"
		if not is_ready(id, kind):
			return wait_words(id, kind)
		return "E: Cast a line  (fish for the pantry)"
	if not is_ready(id, kind):
		return wait_words(id, kind)
	var what := "medicine for Ada's chest" if info.get("cat", "") == "medicine" else "food for the pantry"
	return "E: %s  (%s)" % [info.get("verb", "Gather"), what]


## Why a spot can't be used yet, and when: "Picked: grows back tomorrow",
## "Not ripe yet (ready this evening)", "Opens at night".
func wait_words(spot_id: String, kind: String) -> String:
	var progress := get_node_or_null("/root/Progress")
	if progress == null:
		return ""
	var picked: bool = progress.gathered.has(spot_id)
	var info := ForageDB.kind(kind)
	if bool(info.get("night", false)) and progress.can_gather(spot_id):
		return "Closed by day: opens in the evening"
	var at: float = progress.ready_at(spot_id)
	var now: float = progress.clock_hours()
	var day_diff := int(floor(at / 24.0)) - int(floor(now / 24.0))
	var hour := fposmod(at, 24.0)
	var when := ""
	if day_diff <= 0:
		when = "later this morning" if hour < 12.0 else ("this afternoon" if hour < 17.0 else ("this evening" if hour < 21.0 else "tonight"))
	elif day_diff == 1:
		when = "tomorrow"
	else:
		when = "in %d days" % day_diff
	if picked:
		return "Picked: grows back %s" % when
	return "Not ripe yet (ready %s)" % when


func _local_peer() -> int:
	var net := get_node_or_null("/root/Net")
	var p: Node3D = net.local_player() if net else null
	return p.get_multiplayer_authority() if p else 1


# --- Host: using a spot ------------------------------------------------------------

func use(spot: Node3D, player: Node3D) -> void:
	if not multiplayer.is_server() or player == null:
		return
	var kind := str(spot.get("kind"))
	var id := str(spot.get("spot_id"))
	if kind == "fishing":
		_fish(spot, player)
		return
	if player.get("carried") != null:
		return
	if not is_ready(id, kind):
		Events.notify(wait_words(id, kind))
		return
	var info := ForageDB.kind(kind)
	var got := _give(info.get("yields", []), str(info.get("cat", "food")))
	_get_progress().use_spot(id, info.get("regrow", [10.0, 20.0]))
	_tell(spot, player, got, str(info.get("cat", "food")))
	var ach := get_node_or_null("/root/Achievements")
	if ach and ach.has_method("count"):
		ach.count("forage", 1, player)
		if str(info.get("cat", "")) == "medicine":
			ach.count("herbs", 1, player)
	_push()


## Host: puts each yield into the stores; returns [[value, n, fitted], ...].
func _give(yields: Array, cat: String) -> Array:
	var progress := _get_progress()
	var out: Array = []
	for y in yields:
		var n := randi_range(int(y[1]), int(y[2]))
		var fit: int = progress.add_medicine(str(y[0]), n) if cat == "medicine" else progress.add_pantry(str(y[0]), n)
		out.append([str(y[0]), n, fit])
	return out


func _tell(spot: Node3D, player: Node3D, got: Array, cat: String) -> void:
	var parts: Array = []
	var full: Array = []
	for g in got:
		if int(g[2]) > 0:
			parts.append("%d %s" % [int(g[2]), ForageDB.value_name(str(g[0]))])
		if int(g[2]) < int(g[1]):
			full.append(ForageDB.value_name(str(g[0])))
	var where := "Ada's medicine chest" if cat == "medicine" else "the pantry"
	var msg := ""
	if not parts.is_empty():
		msg = "+%s for %s." % [", ".join(parts), where]
		InteractFX.float_text(spot, "+" + ", ".join(parts), 1.4)
	if not full.is_empty():
		msg += (" " if msg != "" else "") + "%s is full of %s." % [where.capitalize(), " and ".join(full)]
	var net := get_node_or_null("/root/Net")
	if net and net.has_method("run_for_peer"):
		net.run_for_peer(player.get_multiplayer_authority(), func() -> void: Events.notify(msg))
	else:
		Events.notify(msg)


func _fish(spot: Node3D, player: Node3D) -> void:
	var id := str(spot.get("spot_id"))
	var peer := player.get_multiplayer_authority()
	var f: Dictionary = _fishing.get(id, {})
	if f.is_empty():
		if player.get("carried") != null:
			return
		if not is_ready(id, "fishing"):
			_say(peer, wait_words(id, "fishing"))
			return
		_fishing[id] = {"peer": peer, "bite_at": _time + randf_range(ForageDB.BITE_MIN, ForageDB.BITE_MAX), "bite_end": 0.0, "biting": false}
		_push()
		return
	if int(f.peer) != peer:
		return
	_fishing.erase(id)
	if not bool(f.biting):
		_say(peer, "Too soon! Nothing on the hook. Cast again and wait for the bobber to go under.")
		_push()
		return
	var fish := "whole_fish" if randf() < ForageDB.WHOLE_FISH_CHANCE else "fish"
	var got := _give([[fish, 1, 1]], "food")
	_tell(spot, player, got, "food")
	_catches[id] = int(_catches.get(id, 0)) + 1
	if int(_catches[id]) >= ForageDB.CATCHES:
		_catches.erase(id)
		_get_progress().use_spot(id, ForageDB.kind("fishing").regrow)
		_say(peer, "The fish have moved on from here. They'll be back later.")
	var ach := get_node_or_null("/root/Achievements")
	if ach and ach.has_method("count"):
		ach.count("fish", 1, player)
	_push()


func _say(peer: int, msg: String) -> void:
	var net := get_node_or_null("/root/Net")
	if net and net.has_method("run_for_peer"):
		net.run_for_peer(peer, func() -> void: Events.notify(msg))
	else:
		Events.notify(msg)


## Host: bites, missed bites, anglers who walked off.
func _update_fishing(delta: float) -> void:
	_time += delta
	var net := get_node_or_null("/root/Net")
	var changed := false
	for id in _fishing.keys():
		var f: Dictionary = _fishing[id]
		var spot := _spot(id)
		var angler: Node3D = net.player_for_peer(int(f.peer)) if net else null
		if spot == null or angler == null or angler.global_position.distance_to(spot.global_position) > ForageDB.LINE_RANGE \
				or angler.get("carried") != null:
			_fishing.erase(id)
			changed = true
			continue
		if not bool(f.biting) and _time >= float(f.bite_at):
			f.biting = true
			f.bite_end = _time + ForageDB.BITE_WINDOW
			changed = true
		elif bool(f.biting) and _time > float(f.bite_end):
			f.biting = false
			f.bite_at = _time + randf_range(ForageDB.BITE_MIN, ForageDB.BITE_MAX)
			changed = true
			_say(int(f.peer), "It got away! Press E the moment the bobber goes under.")
	if changed:
		_push()


func _spot(id: String) -> ForageSpot:
	var root := _root(false)
	return root.get_node_or_null(id) as ForageSpot if root else null


func _get_progress() -> Node:
	return get_node("/root/Progress")


func _push() -> void:
	var net := get_node_or_null("/root/Net")
	if net and net.has_method("push_now"):
		net.push_now()


# --- Building near players ---------------------------------------------------------

func _world() -> Node:
	var scene := get_tree().current_scene
	return scene if scene and scene.is_in_group("world") else null


func _root(make: bool = true) -> Node3D:
	var world := _world()
	if world == null:
		return null
	var r := world.get_node_or_null("Forage") as Node3D
	if r == null and make:
		r = Node3D.new()
		r.name = "Forage"
		world.add_child(r)
	return r


func _process(delta: float) -> void:
	var world := _world()
	if world == null:
		_geo.clear()
		_fishing.clear()
		return
	if multiplayer.is_server():
		_update_fishing(delta)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.5
	if multiplayer.is_server():
		_build_near_players()


func _centres() -> Dictionary:
	var out := {}
	for a in get_tree().get_nodes_in_group("anchor"):
		var id := str(a.get("island_id"))
		if ForageDB.ISLANDS.has(id):
			out[id] = {"c": (a as Node3D).global_position - ANCHOR_OFFSET, "anchor": (a as Node3D).global_position}
	return out


func _build_near_players() -> void:
	var centres := _centres()
	for island_id in centres:
		if _geo.has(island_id):
			continue
		var c: Vector3 = centres[island_id].c
		var near := INF
		for pl in get_tree().get_nodes_in_group("player"):
			near = minf(near, (pl as Node3D).global_position.distance_to(c))
		if near > BUILD_RANGE:
			continue
		# Terrain that is still being built has no ground yet: try again later.
		if float(_failed.get(island_id, -10.0)) > _time - 3.0:
			continue
		var spots := work_out(island_id, c, centres[island_id].anchor)
		if spots.is_empty():
			_failed[island_id] = _time
			continue
		_geo[island_id] = spots
		_build_island(island_id)
		_push()


## Host: where an island's forage spots go (global points). Deterministic for
## an island (seeded), so a reload puts them in the same places.
func work_out(island_id: String, centre: Vector3, anchor: Vector3) -> Array:
	var island := _island_node(island_id)
	var terrain: Node3D = IslandTerrain.terrain_of(island) if island else null
	var areas: Dictionary = terrain.call("get_areas") if terrain else {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("forage/" + island_id)
	var placed: Array = []
	var out: Array = []
	var kinds: Array = ForageDB.ISLANDS.get(island_id, [])
	for i in kinds.size():
		var kind: String = kinds[i]
		var info := ForageDB.kind(kind)
		var where := str(info.get("where", "land"))
		var spot: Variant = null
		var water: Variant = null
		for attempt in 40:
			var p: Variant = null
			var w: Variant = null
			if where == "land":
				p = _land_point(terrain, areas, info, centre, rng)
			else:
				var sh := _shore_point(terrain, areas, info, centre, rng, where == "water")
				if not sh.is_empty():
					p = sh[0]
					w = sh[1]
			if p == null or not _clear(p as Vector3, placed, anchor):
				continue
			spot = p
			water = w
			break
		if spot == null:
			continue
		placed.append(spot)
		var yaw := rng.randf() * TAU
		if water != null:
			var d: Vector3 = (water as Vector3) - (spot as Vector3)
			yaw = atan2(d.x, d.z)
		out.append(["%s_%d_%s" % [island_id, i, kind], kind, _vec(spot), snappedf(yaw, 0.01), _vec(water if water != null else spot)])
	return out


func _land_point(terrain: Node3D, areas: Dictionary, info: Dictionary, centre: Vector3, rng: RandomNumberGenerator) -> Variant:
	if terrain and not areas.is_empty():
		var names: Array = []
		for n in areas:
			if n != "Landing" and str(areas[n].get("kind", "")) in (info.get("areas", []) as Array):
				names.append(n)
		if names.is_empty():
			for n in areas:
				if n != "Landing" and not bool(terrain.call("is_water", areas[n].center)):
					names.append(n)
		if names.is_empty():
			return null
		var pick: String = names[rng.randi_range(0, names.size() - 1)]
		var local: Vector3 = terrain.call("random_point", pick, rng)
		if bool(terrain.call("is_water", local)):
			return null
		return _ground(terrain.to_global(local) + Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2)), centre.y)
	var ang := rng.randf() * TAU
	var d := rng.randf_range(LAND_RING.x, LAND_RING.y)
	var g: Variant = _ground(centre + Vector3(sin(ang) * d, 0, cos(ang) * d), centre.y)
	if g == null or (g as Vector3).y < centre.y + 0.6:
		return null
	return g


## [land point, water point] where an island meets the sea, or [] (water =
## a point CAST_OUT beyond the shore for fishing, else the land point).
func _shore_point(terrain: Node3D, areas: Dictionary, info: Dictionary, centre: Vector3, rng: RandomNumberGenerator, need_open: bool) -> Array:
	var dir_ang := rng.randf() * TAU
	if terrain and not areas.is_empty():
		var names: Array = []
		for n in areas:
			if n != "Landing" and str(areas[n].get("kind", "")) in (info.get("areas", []) as Array):
				names.append(n)
		if not names.is_empty():
			var a: Dictionary = areas[names[rng.randi_range(0, names.size() - 1)]]
			var g: Vector3 = a.global
			dir_ang = atan2(g.x - centre.x, g.z - centre.z) + rng.randf_range(-0.25, 0.25)
	var dir := Vector3(sin(dir_ang), 0, cos(dir_ang))
	var last: Variant = null
	var r := 4.0
	while r < 170.0:
		var pt := centre + dir * r
		var hit := _ray(pt, centre.y)
		if hit.is_empty() or (hit.position as Vector3).y < centre.y + 0.05:
			# Water (or open sea) here: the last low land before it is the shore.
			if last != null and ((last as Vector3) - pt).length() < 5.0 and (last as Vector3).y < centre.y + 3.5:
				var w := Vector3(pt.x, centre.y, pt.z) + dir * (ForageDB.CAST_OUT - 2.0)
				if need_open:
					var wh := _ray(w, centre.y)
					if not wh.is_empty() and (wh.position as Vector3).y > centre.y - 0.3:
						return []
				return [last, w if need_open else last]
			if last != null:
				return []
		elif (hit.normal as Vector3).y >= 0.6 and not _is_blocked(hit):
			last = hit.position
		r += 1.5
	return []


func _ray(pt: Vector3, base_y: float) -> Dictionary:
	var world := _world() as Node3D
	if world == null:
		return {}
	var space := world.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(pt.x, base_y + 60.0, pt.z), Vector3(pt.x, base_y - 8.0, pt.z))
	return space.intersect_ray(q)


func _is_blocked(hit: Dictionary) -> bool:
	var col: Object = hit.get("collider")
	return col is Node and ((col as Node).is_in_group("player") or (col as Node).is_in_group("creature") \
			or (col as Node).is_in_group("wildlife") or (col as Node).is_in_group("ship"))


func _ground(pt: Vector3, base_y: float) -> Variant:
	var hit := _ray(pt, base_y)
	if hit.is_empty() or _is_blocked(hit) or (hit.normal as Vector3).y < 0.75:
		return null
	var p: Vector3 = hit.position
	if p.y < base_y + 0.15:
		return null
	return p


func _clear(p: Vector3, placed: Array, anchor: Vector3) -> bool:
	var flat := Vector2(p.x - anchor.x, p.z - anchor.z)
	if flat.length() < SHIP_CLEAR:
		return false
	for q in placed:
		if (q as Vector3).distance_to(p) < SPACING:
			return false
	if _crowded(p):
		return false
	for n in get_tree().get_nodes_in_group("interactable"):
		if n is Node3D and not (n is ForageSpot) and (n as Node3D).is_inside_tree() \
				and (n as Node3D).global_position.distance_to(p) < OTHER_CLEAR:
			return false
	return true


## Something solid stands where the spot would go (a hut, a wall, a tree, a
## cliff face): a ball of free air is needed above the ground.
func _crowded(p: Vector3) -> bool:
	var world := _world() as Node3D
	if world == null:
		return false
	var ball := SphereShape3D.new()
	ball.radius = CLEAR_RADIUS
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.transform = Transform3D(Basis(), p + Vector3.UP * (CLEAR_RADIUS + 0.45))
	q.collide_with_areas = false
	for hit in world.get_world_3d().direct_space_state.intersect_shape(q, 4):
		var col: Object = hit.get("collider")
		if col is Node and ((col as Node).is_in_group("player") or (col as Node).is_in_group("wildlife") or (col as Node).is_in_group("creature")):
			continue
		return true
	return false


func _island_node(island_id: String) -> Node:
	for a in get_tree().get_nodes_in_group("anchor"):
		if str(a.get("island_id")) == island_id and a.get_parent() and str(a.get_parent().get("island_id")) == island_id:
			return a.get_parent()
	return null


## Every machine: make the spot nodes of an island.
func _build_island(island_id: String) -> void:
	var root := _root()
	if root == null:
		return
	for rec in _geo.get(island_id, []):
		var id := str(rec[0])
		if root.has_node(id):
			continue
		var spot: ForageSpot = SpotScript.new()
		spot.name = id
		spot.spot_id = id
		spot.kind = str(rec[1])
		spot.water_point = _unvec(rec[4])
		spot.position = _unvec(rec[2])
		spot.rotation.y = float(rec[3])
		root.add_child(spot)


func spot_count() -> int:
	var root := _root(false)
	return root.get_child_count() if root else 0


static func _vec(v: Variant) -> Array:
	var p: Vector3 = v
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]


static func _unvec(a: Variant) -> Vector3:
	var arr: Array = a
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))


# --- Co-op ---------------------------------------------------------------------------

func _net_get() -> Variant:
	return {"geo": _geo.duplicate(true)}


func _net_get_fish() -> Variant:
	var fish := {}
	for id in _fishing:
		fish[id] = [int(_fishing[id].peer), bool(_fishing[id].biting)]
	return fish


func _net_set(v: Variant) -> void:
	var d: Dictionary = v
	var geo: Dictionary = d.get("geo", {})
	# A new game on the host: islands it no longer has go here too.
	for island_id in _geo.keys():
		if not geo.has(island_id):
			var root := _root(false)
			for rec in _geo[island_id]:
				var n := root.get_node_or_null(str(rec[0])) if root else null
				if n:
					n.queue_free()
			_geo.erase(island_id)
	for island_id in geo:
		if not _geo.has(island_id):
			_geo[island_id] = geo[island_id]
			_build_island(island_id)
