class_name GrassField
extends Node3D
## Grass for a hand-made island (Puffin Isle, Bramble Isle): tells LookGrass
## (scripts/art/look_grass.gd) where grass grows by raycasting down onto the
## island's ground colliders. Put one under the island root in its scene and list
## the ground nodes (CSG shapes with collision, or physics bodies) in `grounds`:
## node path (relative to this node) -> density (1 = full meadow; below 0.3 reads
## as sparse dry dune grass, e.g. a beach).
## Only ground facing up (slope under ~40°) above `min_height` gets grass; where a
## prop, rock or path with collision sits on top, the ray hits that first and no
## grass grows. Colour comes from the ground's material unless set in `colors`.

@export var grounds: Dictionary = {}
## Optional colour per ground (same keys as `grounds`), sRGB.
@export var colors: Dictionary = {}
## No grass below this height (world y): wet sand and the sea.
@export var min_height := 0.8
## Nodes without collision that still clear the grass (ponds): their xz bounds as an oval.
@export var clear: PackedStringArray = []

var _by_id := {}      # collider instance id -> [density, linear colour, dry]
var _clear: Array = []  # [centre Vector2, half size Vector2]
var _rect := Rect2()
var _level := 0.0
var _ready_done := false


func _ready() -> void:
	add_to_group("grass_field")
	# Colliders (CSG) exist after the first physics frame.
	await get_tree().physics_frame
	_collect()
	_ready_done = true


func _collect() -> void:
	_by_id.clear()
	_clear.clear()
	for path in clear:
		var cn := get_node_or_null(NodePath(path)) as Node3D
		if cn:
			var ab := _aabb_of(cn)
			_clear.append([Vector2(ab.get_center().x, ab.get_center().z), Vector2(ab.size.x, ab.size.z) * 0.5 + Vector2(0.6, 0.6)])
	var first := true
	for key in grounds:
		var n := get_node_or_null(NodePath(String(key))) as Node3D
		if n == null:
			push_warning("GrassField: no ground node %s" % key)
			continue
		var dens := float(grounds[key])
		var col := Color(0.42, 0.66, 0.3)
		if colors.has(key):
			col = Color(colors[key])
		else:
			var c: Variant = _color_of(n)
			if c != null:
				col = c
		var dry := 1.0 if dens < 0.3 else 0.12
		if dry > 0.5:
			col = col.lerp(Color(0.78, 0.74, 0.5), 0.5)
		_by_id[n.get_instance_id()] = [dens, col.srgb_to_linear(), dry]
		var aabb := _aabb_of(n)
		if aabb.size == Vector3.ZERO:
			continue
		var r := Rect2(aabb.position.x, aabb.position.z, aabb.size.x, aabb.size.z)
		_rect = r if first else _rect.merge(r)
		_level = aabb.end.y if first else maxf(_level, aabb.end.y)
		first = false


static func _color_of(n: Node) -> Variant:
	var m: Material = null
	if n is CSGShape3D:
		m = n.get("material")
		if m == null:
			m = (n as CSGShape3D).material_override
	elif n is GeometryInstance3D:
		m = (n as GeometryInstance3D).material_override
	if m is ShaderMaterial:
		var a: Variant = (m as ShaderMaterial).get_shader_parameter("albedo")
		if a is Color:
			return a
		if a is Vector3:
			return Color(a.x, a.y, a.z)
	elif m is BaseMaterial3D:
		return (m as BaseMaterial3D).albedo_color
	return null


static func _aabb_of(n: Node3D) -> AABB:
	if n is CSGShape3D:
		var meshes: Array = (n as CSGShape3D).get_meshes()
		if meshes.size() >= 2 and meshes[1] is Mesh:
			return n.global_transform * (meshes[0] as Transform3D) * (meshes[1] as Mesh).get_aabb()
	if n is VisualInstance3D:
		var ab := (n as VisualInstance3D).get_aabb()
		if ab.size != Vector3.ZERO:
			return n.global_transform * ab
	var out := AABB()
	var first := true
	for c in n.find_children("*", "CollisionShape3D", true, false):
		var cs := c as CollisionShape3D
		if cs.shape == null:
			continue
		var ab: AABB = cs.global_transform * cs.shape.get_debug_mesh().get_aabb()
		out = ab if first else out.merge(ab)
		first = false
	return out


func grass_rect() -> Rect2:
	if not _ready_done:
		return Rect2()
	if _rect.size == Vector2.ZERO:
		_collect()   # CSG meshes can arrive a frame late
	return _rect


func grass_level() -> float:
	return _level


func grass_grid(origin: Vector2, step: float, n: int) -> Dictionary:
	if not _ready_done or _by_id.is_empty():
		return {}
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	q.collide_with_areas = false
	# Players and animals never count as ground (and never make holes).
	var skip: Array[RID] = []
	for grp in ["player", "creature", "wildlife"]:
		for b in get_tree().get_nodes_in_group(grp):
			if b is CollisionObject3D:
				skip.append((b as CollisionObject3D).get_rid())
	q.exclude = skip
	var hs := PackedFloat32Array()
	var ds := PackedFloat32Array()
	var cs := PackedColorArray()
	hs.resize(n * n)
	ds.resize(n * n)
	cs.resize(n * n)
	var any := false
	var top := _level + 12.0
	for j in n:
		for i in n:
			var x := origin.x + i * step
			var z := origin.y + j * step
			var idx := j * n + i
			hs[idx] = 0.0
			ds[idx] = 0.0
			cs[idx] = Color(0, 0, 0, 0)
			if not _rect.grow(1.0).has_point(Vector2(x, z)):
				continue
			q.from = Vector3(x, top, z)
			q.to = Vector3(x, min_height - 2.0, z)
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				continue
			var p: Vector3 = hit.position
			hs[idx] = p.y
			var info: Variant = _by_id.get((hit.collider as Object).get_instance_id() if hit.collider else 0)
			if info == null or (hit.normal as Vector3).y < 0.76 or p.y < min_height:
				continue
			var cleared := false
			for cl in _clear:
				if ((Vector2(x, z) - cl[0]) / cl[1]).length_squared() < 1.0:
					cleared = true
			if cleared:
				continue
			ds[idx] = float(info[0]) * smoothstep(0.76, 0.9, (hit.normal as Vector3).y)
			var c: Color = info[1]
			cs[idx] = Color(c.r, c.g, c.b, info[2])
			any = true
	if not any:
		return {}
	return {"h": hs, "d": ds, "c": cs}
