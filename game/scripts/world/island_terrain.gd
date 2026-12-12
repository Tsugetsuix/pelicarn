extends "res://scripts/world/expedition_terrain.gd"
## Low-poly scenery for the data-driven islands (see IslandsDB).
## Each theme builds ground, a ring of landmarks around the edge and small
## props around each habitat. The landing (towards +z) is kept clear.

const RADIUS := 47.0


func build_theme(theme: String, habitats: Array) -> void:
	var ground: String = {"cliffs": "56704a", "harbour": "6f675c", "woodland": "3f6f2c", "marsh": "4a6532",
		"reef": "c29a5a", "badlands": "b56a35", "peaks": "b9c9d6", "sky": "5f9f52"}.get(theme, "56704a")
	if theme == "sky":
		# A floating island: wide top, rocky cone underneath.
		_column(Vector3(0, 0.5, 0), RADIUS, RADIUS, 2, ground, 32)
		_column(Vector3(0, -14, 0), 8, RADIUS - 1, 27, "8a7f9a", 16)
		_column(Vector3(0, -34, 0), 1, 8, 14, "6f6585", 10)
	else:
		_column(Vector3(0, 0.5, 0), RADIUS, RADIUS, 2, ground, 48)
		# A sandy rim where the land meets the sea.
		_oval(Vector3(0, 0.0, 0), Vector3(RADIUS + 3, 1.2, RADIUS + 3), "e8d6a6" if theme != "peaks" else "b9c6cf")
	# Landing path from the beak ramp into the island.
	_oval(Vector3(0, 1.5, 30), Vector3(3.5, 0.08, 14), {"harbour": "9a6b45", "peaks": "9fb0bd", "sky": "c7b8e8"}.get(theme, "b0915e"))
	# Edge landmarks, leaving a gap at the landing.
	for i in 16:
		var angle := deg_to_rad(35.0 + i * 18.6)
		var point := Vector3(sin(angle), 0, cos(angle)) * 42.0
		_edge_landmark(theme, point, i)
	# Props around each habitat so it looks like a place of its own.
	for h in habitats:
		_habitat_props(theme, h, habitats.find(h))


func _edge_landmark(theme: String, p: Vector3, i: int) -> void:
	var h := 7.0 + 4.0 * sin(i * 1.7)
	match theme:
		"cliffs":
			_column(p + Vector3.UP * h * 0.5, 3.6, 2.4, h + 4, "6f7378", 7)
			_column(p + Vector3.UP * (h + 2.3), 2.5, 1.6, 0.8, "f4f4ee", 7)
		"harbour":
			_house(p * 0.95, i)
		"woodland":
			_tree(p, 1.2 + 0.3 * sin(i))
			_tree(p * 0.88 + Vector3(2, 0, 0), 0.9)
		"marsh":
			_reeds(p * 0.95, 9)
			if i % 3 == 0:
				_tree(p, 0.8)
		"reef":
			_palm(p)
			if i % 2 == 0:
				_oval(p * 1.08 + Vector3.UP * 0.6, Vector3(2.5, 1.4, 2.5), ["ee7354", "f0a3c8", "f2c14e"][i % 3])
		"badlands":
			if i % 2 == 0:
				_mesa(p, h * 0.9, 4.5)
			else:
				_cactus(p)
		"peaks":
			_column(p + Vector3.UP * h, 9, 0, h * 2.2, "63778e")
			_column(p + Vector3.UP * h * 1.6, 4.2, 0, h * 1.0, "f4fbff")
		"sky":
			_crystal(p, i)
			_oval(p * 1.25 + Vector3(0, -3 + sin(i) * 2, 0), Vector3(6, 2.2, 4), "ffffff")


func _habitat_props(theme: String, h: Dictionary, index: int) -> void:
	var c: Vector3 = h.center
	match theme:
		"cliffs":
			_oval(c + Vector3(-4, 1.5, 2), Vector3(3, 0.1, 2.4), "3f8fb0")
			_column(c + Vector3(5, 2.5, -4), 1.5, 1.0, 3, "6f7378", 6)
		"harbour":
			for k in 3:
				_crate(c + Vector3(4 + k * 1.1, 1.5, -4 + (k % 2)))
			if index == 0:
				_column(c + Vector3(-5, 1.9, 3), 1.6, 1.6, 0.8, "a9a9a9", 12)
				_oval(c + Vector3(-5, 2.3, 3), Vector3(1.3, 0.1, 1.3), "6fc2e0")
		"woodland":
			_tree(c + Vector3(-6, 0, -5), 1.4)
			_oval(c + Vector3(5, 1.6, 3), Vector3(2.5, 0.6, 1.8), "8a6a3e")
		"marsh":
			_oval(c + Vector3(-4, 1.5, 3), Vector3(4, 0.1, 3), "4f7f6f")
			_reeds(c + Vector3(5, 0, -3), 6)
		"reef":
			_oval(c + Vector3(-4, 1.5, 3), Vector3(4, 0.1, 3), "2bb5c0")
			_oval(c + Vector3(5, 1.9, -3), Vector3(1.2, 1.6, 1.2), "f0a3c8")
		"badlands":
			_cactus(c + Vector3(6, 0, -5))
			_oval(c + Vector3(-4, 1.5, 3), Vector3(3, 0.15, 2), "c27a42")
		"peaks":
			_pine(c + Vector3(-6, 0, -5))
			_oval(c + Vector3(5, 1.6, 3), Vector3(3, 0.6, 2), "f4fbff")
		"sky":
			_oval(c + Vector3(-4, 1.7, 3), Vector3(3, 0.7, 2.5), "ffffff")
			_crystal(c + Vector3(5, 0, -4), index)


func _house(p: Vector3, i: int) -> void:
	var colors := ["e8d2a6", "c9d6df", "f0c8b0", "d6e3c3"]
	var w := 5.0
	_column(p + Vector3.UP * 4, w * 0.75, w * 0.75, 6, colors[i % 4], 4)
	_column(p + Vector3.UP * 8.5, w * 0.85, 0, 3, "a44a3a" if i % 2 else "5a4a6a", 4)


func _crate(p: Vector3) -> void:
	var box := CSGBox3D.new()
	box.size = Vector3(0.9, 0.9, 0.9)
	box.position = p + Vector3.UP * 0.45
	box.use_collision = true
	box.material = _material("a8773f")
	add_child(box)


func _tree(p: Vector3, size: float) -> void:
	_column(p + Vector3.UP * 3 * size, 0.6 * size, 0.45 * size, 5 * size, "6b4a2e")
	_oval(p + Vector3.UP * 7 * size, Vector3(4, 3.2, 4) * size, "3f7f3a")
	_oval(p + Vector3(1.2, 8.2, 0.6) * size, Vector3(2.6, 2.2, 2.6) * size, "5a9a45")


func _reeds(p: Vector3, count: int) -> void:
	for k in count:
		var off := Vector3(sin(k * 2.4), 0, cos(k * 2.4)) * (0.5 + k * 0.25)
		var h := 2.4 + 0.6 * sin(k)
		_oval(p + off + Vector3.UP * (1.5 + h * 0.5), Vector3(0.12, h, 0.12), "9aa84a")
		_oval(p + off + Vector3.UP * (1.5 + h), Vector3(0.18, 0.5, 0.18), "6b4a2e")


func _palm(p: Vector3) -> void:
	_column(p + Vector3.UP * 4.5, 0.45, 0.3, 7, "8a6a44")
	for k in 5:
		var a := k * TAU / 5
		_oval(p + Vector3(cos(a) * 1.8, 8.1, sin(a) * 1.8), Vector3(2.6, 0.25, 1.0), "3f9a55")


func _crystal(p: Vector3, i: int) -> void:
	var colors := ["b8a6ff", "8fe3ff", "ffc6f2"]
	_column(p + Vector3.UP * 3.5, 0.9, 0, 4.5, colors[i % 3], 5)
	_column(p + Vector3(1.0, 2.6, 0.6), 0.6, 0, 3, colors[(i + 1) % 3], 5)
