extends Node
## Autoload "Solidify": gives every prop model placed in a scene a real collider.
##
## Props are the glb models in res://assets/props/. When one enters the tree
## (as a scene instance, so its scene_file_path is the glb), a StaticBody3D is
## added under it, shaped from assets/props/collision.json (made by the art
## pass; shapes are in prop units at scale 1, base at y 0):
##   cylinder (radius, height), box (size [x, y, z]), sphere (radius),
##   convex / trimesh (built from the prop's own meshes), none (walk-through).
## Props batched by expedition_terrain.gd are not instances and get their
## colliders there. Small decoration wrappers (res://scenes/art/small) and props
## that already sit inside a physics body are left alone.

const TABLE_PATH := "res://assets/props/collision.json"
const PROP_DIR := "res://assets/props/"
const SKIP_WRAPPERS := "res://scenes/art/small/"
const STONY := ["rock", "cliff", "sea_stack", "mesa", "hoodoo", "nesting_rock", "peak", "boulder",
	"lighthouse", "ice", "snow", "crystal", "coral", "floating_rock"]
const WOODY := ["log", "stump", "crate", "barrel", "jetty", "boardwalk", "driftwood", "fence", "signpost",
	"rowboat", "bridge", "house", "beehive", "mooring", "lobster_pot", "supply", "tree", "palm", "pine", "willow"]

var _table: Dictionary = {}


func _ready() -> void:
	if FileAccess.file_exists(TABLE_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TABLE_PATH))
		if parsed is Dictionary:
			_table = parsed
	get_tree().node_added.connect(_on_node_added)
	# Props already in the tree (e.g. a scene added before this autoload was ready).
	_scan.call_deferred(get_tree().root)


func _scan(n: Node) -> void:
	_on_node_added(n)
	for c in n.get_children():
		_scan(c)


func _on_node_added(node: Node) -> void:
	if node is Node3D and node.scene_file_path.begins_with(PROP_DIR):
		_solidify.call_deferred(node)


## The prop name of a glb path, e.g. "res://assets/props/rock_large_a.glb" -> "rock_large_a".
static func prop_name_of(path: String) -> String:
	return path.get_file().get_basename()


## Ground type for footstep sounds.
static func surface_of(prop_name: String) -> String:
	for pre in STONY:
		if prop_name.begins_with(pre):
			return "stone"
	for pre in WOODY:
		if prop_name.begins_with(pre):
			return "wood"
	return "grass"


func _solidify(prop: Node3D) -> void:
	if not is_instance_valid(prop) or not prop.is_inside_tree() or prop.has_node("Solid"):
		return
	var up := prop.get_parent()
	while up:
		if up is CollisionObject3D or up.scene_file_path.begins_with(SKIP_WRAPPERS):
			return
		up = up.get_parent()
	var prop_name := prop_name_of(prop.scene_file_path)
	var spec: Dictionary = _table.get(prop_name, {"shape": "convex"})
	var kind: String = spec.get("shape", "none")
	if kind == "none":
		return
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.set_meta("surface", surface_of(prop_name))
	body.set_meta("prop", prop_name)
	match kind:
		"cylinder":
			var c := CylinderShape3D.new()
			c.radius = float(spec.get("radius", 0.5))
			c.height = float(spec.get("height", 1.0))
			_add_shape(body, c, Vector3(0, c.height * 0.5, 0))
		"box":
			var b := BoxShape3D.new()
			var sz: Array = spec.get("size", [1.0, 1.0, 1.0])
			b.size = Vector3(float(sz[0]), float(sz[1]), float(sz[2]))
			_add_shape(body, b, Vector3(0, b.size.y * 0.5, 0))
		"sphere":
			var sp := SphereShape3D.new()
			sp.radius = float(spec.get("radius", 0.5))
			_add_shape(body, sp, Vector3(0, sp.radius, 0))
		"convex", "trimesh":
			for mi in _meshes(prop):
				if mi.mesh == null:
					continue
				var shape: Shape3D = mi.mesh.create_trimesh_shape() if kind == "trimesh" else mi.mesh.create_convex_shape(true, true)
				if shape == null:
					continue
				var cs := CollisionShape3D.new()
				cs.shape = shape
				cs.transform = _relative(mi, prop)
				body.add_child(cs)
	if body.get_child_count() == 0:
		body.free()
		return
	prop.add_child(body)


func _add_shape(body: StaticBody3D, shape: Shape3D, at: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = at
	body.add_child(cs)


func _meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_meshes(c))
	return out


## Transform of node inside root (root's own transform excluded).
func _relative(node: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n and n != root:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf
