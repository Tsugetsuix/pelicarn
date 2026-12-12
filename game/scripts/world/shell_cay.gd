extends Node3D
## The two shores share one landing. Keep decoration clear of the rescue paths.

func _ready() -> void:
	var sand := CSGCylinder3D.new()
	sand.radius = 46.0
	sand.height = 2.0
	sand.sides = 48
	sand.position.y = 0.5
	sand.use_collision = true
	sand.material = _material("bc8e52")
	add_child(sand)
	# A shallow, walkable tide pool.
	_oval(Vector3(0, 1.51, 0), Vector3(17, 0.12, 19), "24b6bc")
	for point in [Vector3(-22, 0, -3), Vector3(-16, 0, -6), Vector3(21, 0, 20),
			Vector3(25, 0, -17), Vector3(15, 0, -15), Vector3(-8, 0, 28), Vector3(11, 0, 27)]:
		_palm(point)
	_build_shore()
	for i in 29:
		var plank := CSGBox3D.new()
		plank.size = Vector3(1.05, 0.22, 3.0)
		plank.position = Vector3(-19 - i * 1.1, 1.59, 17)
		plank.use_collision = true
		if i % 4 == 0:
			for side in [-1, 1]:
				_piling(plank.position + Vector3(0, -0.75, side * 1.45))
		plank.material = _material("b2693f" if i % 2 else "cd8550")
		add_child(plank)
	for center in [Vector3(-23, 1.5, -17), Vector3(-5, 1.5, -8), Vector3(8, 1.5, 3), Vector3(-8, 1.5, 4)]:
		for i in 5:
			var offset := Vector3(cos(i * 2.4), 0.25, sin(i * 2.4))
			var coral := _oval(center + offset, Vector3(0.7, 1.6 + sin(i), 0.7), "ee7354")
			coral.rotation.z = offset.x * -0.5
	for i in 8:
		_oval(Vector3(25 + i * 0.65, 1.53, 4 + sin(i)), Vector3(0.6, 0.42, 0.5), "fff3cf")
	await get_tree().process_frame
	get_tree().get_first_node_in_group("ship").voyage_finished.connect(_on_arrival)


func _piling(at: Vector3) -> void:
	var post := CSGCylinder3D.new()
	post.position = at
	post.radius = 0.18
	post.height = 3.2
	post.material = _material("764427")
	add_child(post)


func _build_shore() -> void:
	# Leave the landing and the footpaths on both sides of the pool open.
	for i in 19:
		var angle := 0.32 + i * 0.14
		var point := Vector3(cos(angle), 0, -sin(angle)) * (39 + 2 * cos(4 * angle))
		var height: float = 5 + 10 * pow(sin(angle * 3), 4)
		var rock := _oval(point, Vector3(10, height, 9), "985337")
		rock.rotation.z = 0.18 * sin(i)
		_oval(point + Vector3.UP * height * 0.42, Vector3(7, 2.3, 6), "456c39")
		if i % 3 == 0:
			_palm(point * 0.78)
	for base in [Vector3(-29, 1.5, 6), Vector3(23, 1.5, 9), Vector3(9, 1.5, -20),
			Vector3(-13, 1.5, -19), Vector3(-15, 1.5, 28), Vector3(18, 1.5, 27)]:
		for i in 9:
			var offset := Vector3(sin(i * 2.4), 0, cos(i * 2.4)) * sqrt(i)
			_oval(base + offset, Vector3(2.6, 1.4 + sin(i), 2.3), "387854" if i % 2 else "6b973e")
			_oval(base + offset + Vector3.UP * 0.63, Vector3(0.5, 0.5, 0.5), "ea6735")
	for i in 24:
		var angle := TAU * i / 24
		var point := Vector3(8.7 * cos(angle), 1.48, 9.6 * sin(angle))
		_oval(point, Vector3(1.7, 0.65, 1.35), "936445" if i % 2 else "dc9f67")


func _on_arrival(anchor: Node3D) -> void:
	if anchor.island_id == "shell_cay":
		for spawner in [$Pelican, $Crab]:
			if not Archive.is_registered(spawner.species_id):
				spawner.spawn_if_missing()


func _material(color: String) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = Color(color)
	return surface


func _oval(at: Vector3, dimensions: Vector3, color: String) -> MeshInstance3D:
	var oval := MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radial_segments = 10
	shape.rings = 4
	oval.mesh = shape
	oval.material_override = _material(color)
	oval.position = at
	oval.scale = dimensions
	add_child(oval)
	return oval


func _palm(base: Vector3) -> void:
	var trunk := CSGCylinder3D.new()
	trunk.radius = 0.37
	trunk.height = 6.0
	trunk.sides = 8
	trunk.position = base + Vector3.UP * 4.5
	trunk.material = _material("a76537")
	trunk.use_collision = true
	add_child(trunk)
	for i in 8:
		var angle := TAU * i / 8.0
		var offset := Vector3(cos(angle), 0, -sin(angle)) * 1.6
		var leaf := _oval(base + Vector3.UP * 7.3 + offset, Vector3(4.6, 0.5, 1.45),
				"3b9657" if i % 2 else "73b84c")
		leaf.rotation = Vector3(0, angle, -0.23 if i % 2 else 0.12)
