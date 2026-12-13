extends Node3D
## Builds the updrafts for every island from UpdraftsDB (one "Updrafts" node
## under the world root, made by winch_line.gd's attach hook). Every machine
## builds the same columns (islands are seeded), so nothing is synced.

const UpdraftScript := preload("res://scripts/world/updraft.gd")
const DB := preload("res://scripts/data/updrafts_db.gd")

var built: bool = false


func _ready() -> void:
	name = "Updrafts"
	# Islands build their ground in _ready; wait until physics knows it.
	for i in 3:
		await get_tree().physics_frame
	build_all()


func build_all() -> void:
	if built:
		return
	built = true
	for a in get_tree().get_nodes_in_group("anchor"):
		var anchor := a as Node3D
		if anchor == null:
			continue
		var id := str(anchor.get("island_id"))
		var centre := anchor.global_position - Vector3(0, 0, 80)
		var dock: Dictionary = DB.DOCK
		_add(id + "_dock", anchor.global_transform * (dock.at as Vector3), dock, anchor.global_position.y,
			anchor.global_position.y + float(dock.rise))
		if DB.SPOTS.has(id):
			var n := 0
			for spot: Dictionary in DB.SPOTS[id]:
				var at: Vector2 = spot.at
				_add("%s_%d" % [id, n], centre + Vector3(at.x, 0, at.y), spot, centre.y)
				n += 1
		else:
			var n := 0
			for p: Vector3 in _high_points(centre):
				_add("%s_%d" % [id, n], p, DB.AUTO, centre.y)
				n += 1


## The highest ground spots around an island centre, spaced apart.
func _high_points(centre: Vector3) -> Array[Vector3]:
	var space := get_world_3d().direct_space_state
	var hits: Array[Vector3] = []
	var steps := int(DB.AUTO_RADIUS / DB.AUTO_STEP)
	for ix in range(-steps, steps + 1):
		for iz in range(-steps, steps + 1):
			var off := Vector3(ix * DB.AUTO_STEP, 0, iz * DB.AUTO_STEP)
			if off.length() > DB.AUTO_RADIUS:
				continue
			var hit := _ground(space, centre + off, centre.y)
			if hit.y > centre.y + 0.5:
				hits.append(hit)
	hits.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y > b.y)
	var out: Array[Vector3] = []
	for h in hits:
		var ok := true
		for o in out:
			if Vector2(h.x - o.x, h.z - o.z).length() < DB.AUTO_SPACING:
				ok = false
				break
		if ok:
			out.append(h)
			if out.size() >= DB.AUTO_COUNT:
				break
	if out.is_empty():
		out.append(centre + Vector3(0, 1.5, 0))
	return out


## Ground (or sea, at y 0) under a point; floor is the island's base height.
func _ground(space: PhysicsDirectSpaceState3D, at: Vector3, floor_y: float) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, floor_y + 250.0, at.z), Vector3(at.x, floor_y - 40.0, at.z))
	var hit := space.intersect_ray(ray)
	# Look past the ship and players (only the land counts).
	for i in 6:
		if hit.is_empty() or not _skip(hit.collider as Node):
			break
		ray.exclude = ray.exclude + [hit.rid]
		hit = space.intersect_ray(ray)
	var sea := 0.0 if floor_y < 20.0 else floor_y - 40.0
	if hit.is_empty():
		return Vector3(at.x, sea, at.z)
	return Vector3(at.x, maxf((hit.position as Vector3).y, sea), at.z)


## min_top: the lift reaches at least this high (the dock column reaches
## above the deck even where the sea is far below, as at the Skyreach).
func _add(node_name: String, at: Vector3, spec: Dictionary, floor_y: float, min_top: float = -INF) -> void:
	var base := _ground(get_world_3d().direct_space_state, at, floor_y)
	var u := Area3D.new()
	u.set_script(UpdraftScript)
	u.name = "Updraft_" + node_name
	u.set("radius", float(spec.r))
	u.set("strength", float(spec.lift))
	u.set("top_y", maxf(base.y + float(spec.rise), min_top))
	add_child(u)
	u.global_position = base
	u.call("build", base.y)


static func _skip(n: Node) -> bool:
	while n:
		if n.is_in_group("ship") or n.is_in_group("player") or n.is_in_group("creature") or n.is_in_group("wildlife"):
			return true
		n = n.get_parent()
	return false
