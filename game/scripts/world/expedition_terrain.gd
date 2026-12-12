extends Node3D
## Low-poly scenery for the two expeditions. Large landmarks have collision.
var materials := {}


func build(alpine: bool) -> void:
	_column(Vector3(0, 0.5, 0), 47, 47, 2, "a3bdcf" if alpine else "db9756", 48)
	_oval(Vector3(0, 1.51, 0), Vector3(11, 0.12, 12), "48aabb")
	for i in 12:
		var angle := TAU * i / 12
		_oval(Vector3(cos(angle) * 5, 1.55, sin(angle) * 5.7), Vector3(1.3, 0.42, 1), "6a8896" if alpine else "bf603c")
	for i in 13:
		var angle := 0.37 + i * 0.2
		var point := Vector3(cos(angle), 0, -sin(angle)) * 40
		var height := 9.0 + 5.0 * sin(i * 2.4) + 10.0 * sin(angle)
		if alpine:
			_column(point + Vector3.UP * height * 0.5, 11, 0, height, "63778e")
			_column(point + Vector3.UP * height * 0.8, 4.8, 0, height * 0.46, "eaf5ff")
		else:
			_mesa(point, height * 0.62, 6.3)
	for point in [Vector3(-32, 0, -2), Vector3(-23, 0, 21), Vector3(-14, 0, 10),
			Vector3(14, 0, -14), Vector3(28, 0, 19), Vector3(-12, 0, -20), Vector3(10, 0, 15)]:
		if alpine:
			_pine(point)
			_pine(point + Vector3(3, 0, 2))
		else:
			_cactus(point)
	if alpine:
		_oval(Vector3(-21, 1.49, 6), Vector3(24, 0.13, 17), "729654")
		for i in 7:
			var base := Vector3(18 + i * 1.85, 1.45, 5 + sin(i) * 2)
			_oval(base, Vector3(3.2, 4 + sin(i), 3), "717883")
			_oval(base + Vector3(0, 1.1, 0.9), Vector3(1.5, 0.85, 0.85), "e28632")
			_oval(base + Vector3.UP * 1.65, Vector3(2.5, 1.1, 2.5), "f0fbff")
	else:
		_mesa(Vector3(16, 0, 5), 10, 2.6)
		_mesa(Vector3(28, 0, 5), 10, 2.6)
		_oval(Vector3(22, 10, 5), Vector3(18, 4, 6), "aa4931")
	if alpine:
		# A broken line of glacial ice edges the eastern shore.
		for i in 12:
			var angle := 0.9 + i * 0.078
			var ice := Vector3(sin(angle) * 44, 1.4, cos(angle) * 44)
			_column(ice, 2.3, 1.6, 3.9 + sin(i) * 2.4, "79c1d9", 5)
		for i in 5:
			_pine(Vector3(-33 + 3 * i, 0, 24 + i * 1.55))
	else:
		for i in 6:
			_mesa(Vector3(-37 + i * 3.0, 0, 17 + 3.0 * i), 4.0 + 2.2 * sin(i), 2.7)
		for i in 5:
			_cactus(Vector3(29 - i * 3.0, 0, 26 + 2.6 * i))
	for base in [Vector3(-27, 1.55, 14), Vector3(-7, 1.55, -18), Vector3(10, 1.55, 24),
			Vector3(-10, 1.55, 27), Vector3(20, 1.55, -20), Vector3(-21, 1.55, -20)]:
		for i in 12:
			var point: Vector3 = base + Vector3(sin(i * 2.4), 0, cos(i * 2.4)) * sqrt(i)
			_oval(point, Vector3(0.7, 0.65, 0.8), "478062")
			_oval(point + Vector3.UP * 0.35, Vector3(0.36, 0.24, 0.36), "ffbf35" if alpine else "d63658")


func _mesa(point: Vector3, height: float, width: float) -> void:
	_column(point + Vector3.UP * height * 0.5, width, width * 0.77, height, "a43e2a")
	_column(point + Vector3.UP * height * 0.76, width * 0.87, width * 0.86, 0.65, "e18e56")
	_column(point + Vector3.UP * height, width * 0.92, width * 0.93, 1.2, "c5643b")


func _pine(point: Vector3) -> void:
	_column(point + Vector3.UP * 3, 0.42, 0.32, 5, "644c39")
	for level in 3:
		var center := point + Vector3.UP * (4.8 + level * 1.6)
		var radius := 2.3 - level * 0.35
		_column(center, radius, 0, 4, "246553")
		_column(center + Vector3.UP * 0.7, radius * 0.72, 0, 2.9, "ebf8ff")


func _cactus(point: Vector3) -> void:
	_column(point + Vector3.UP * 4, 0.55, 0.45, 5, "387553")
	for side in [-1, 1]:
		var arm := point + Vector3(side * 1.1, 3.5 + side * 0.5, 0)
		_oval(arm + Vector3(-side * 0.45, 0, 0), Vector3(1.65, 0.75, 0.74), "428360")
		_oval(arm + Vector3.UP * 0.8, Vector3(0.76, 2.4, 0.74), "428360")
		_oval(arm + Vector3.UP * 2, Vector3(0.54, 0.44, 0.54), "ec3653")


func _material(color: String) -> Material:
	if not materials.has(color):
		var surface := StandardMaterial3D.new()
		surface.albedo_color = Color(color)
		materials[color] = surface
	return materials[color]


func _column(at: Vector3, bottom: float, top: float, height: float, color: String, sides := 8) -> void:
	var shape := CylinderMesh.new()
	shape.radial_segments = sides
	shape.bottom_radius = bottom
	shape.top_radius = top
	shape.height = height
	var piece := MeshInstance3D.new()
	piece.mesh = shape
	piece.material_override = _material(color)
	piece.position = at
	add_child(piece)
	piece.create_trimesh_collision()


func _oval(at: Vector3, size: Vector3, color: String) -> void:
	var shape := SphereMesh.new()
	shape.radial_segments = 8
	shape.rings = 4
	var piece := MeshInstance3D.new()
	piece.mesh = shape
	piece.material_override = _material(color)
	piece.position = at
	piece.scale = size
	add_child(piece)
