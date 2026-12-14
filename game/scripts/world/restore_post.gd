extends StaticBody3D
## The mending post at an island's landing (built by the Restoration autoload):
## a salvage crate for wreckage carried from damaged patches, and a basket of
## seedlings for trampled ones. Placeholder look built in code; art can swap
## in a model under "Model" (keep the collision box).

@export var island_id: String = ""


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("restore_post")
	_build()


func _rest() -> Node:
	return get_node_or_null("/root/Restoration")


func usable_while_carrying() -> bool:
	return true


func can_interact(player: Node3D) -> bool:
	var r := _rest()
	if r == null:
		return false
	var held := Held.of(player)
	if held != null:
		return held.get("kind") == "junk"
	return r.needs_seedling(island_id) != ""


func get_prompt() -> String:
	var net := get_node_or_null("/root/Net")
	var p: Node3D = net.local_player() if net else null
	var held := Held.of(p)
	if held != null and held.get("kind") == "junk":
		return "E: Toss the %s in the salvage crate" % held.call("describe")
	var r := _rest()
	var plant: String = r.needs_seedling(island_id) if r else ""
	return "E: Take a %s" % RestoreDB.PLANT_NAMES.get(plant, "seedling")


func interact(player: Node3D) -> void:
	var r := _rest()
	if r == null:
		return
	var held := Held.of(player)
	if held != null and held.get("kind") == "junk":
		r.deliver_junk(player, held)
	elif held == null:
		r.give_seedling(player, island_id)


func _build() -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 0.9, 1.1)
	shape.shape = box
	shape.position = Vector3(0, 0.45, 0)
	add_child(shape)
	var model := Node3D.new()
	model.name = "Model"
	add_child(model)
	var wood := _mat(Color(0.5, 0.36, 0.22))
	# Salvage crate, open at the top, with some junk already inside.
	var crate := Node3D.new()
	crate.name = "SalvageCrate"
	crate.position = Vector3(-0.5, 0, 0)
	model.add_child(crate)
	for side in [[Vector3(1.2, 0.8, 0.08), Vector3(0, 0.4, 0.5)], [Vector3(1.2, 0.8, 0.08), Vector3(0, 0.4, -0.5)],
			[Vector3(0.08, 0.8, 1.0), Vector3(0.6, 0.4, 0)], [Vector3(0.08, 0.8, 1.0), Vector3(-0.6, 0.4, 0)],
			[Vector3(1.2, 0.08, 1.0), Vector3(0, 0.04, 0)]]:
		_box(crate, side[0], side[1], wood)
	_box(crate, Vector3(0.9, 0.3, 0.7), Vector3(0.05, 0.3, 0.02), _mat(Color(0.42, 0.34, 0.3)))
	# Seedling basket.
	var basket := Node3D.new()
	basket.name = "SeedlingBasket"
	basket.position = Vector3(0.75, 0, 0.05)
	model.add_child(basket)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.38
	cyl.bottom_radius = 0.3
	cyl.height = 0.42
	_mesh(basket, cyl, Vector3(0, 0.21, 0), _mat(Color(0.74, 0.58, 0.32)))
	for i in 5:
		var a := TAU * i / 5.0
		var leaf := SphereMesh.new()
		leaf.radius = 0.1
		leaf.height = 0.16
		_mesh(basket, leaf, Vector3(cos(a) * 0.18, 0.5, sin(a) * 0.18), _mat(Color(0.38, 0.66, 0.3)))
	# A little sign with a leaf on it.
	_box(model, Vector3(0.08, 1.4, 0.08), Vector3(1.3, 0.7, -0.4), wood)
	_box(model, Vector3(0.5, 0.35, 0.05), Vector3(1.3, 1.25, -0.37), _mat(Color(0.86, 0.8, 0.62)))
	var leaf_sign := SphereMesh.new()
	leaf_sign.radius = 0.1
	leaf_sign.height = 0.04
	var l := _mesh(model, leaf_sign, Vector3(1.3, 1.25, -0.34), _mat(Color(0.3, 0.6, 0.28)))
	l.rotation.x = PI / 2


func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mesh(parent, b, at, mat)


func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	parent.add_child(m)
	return m


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	return m
