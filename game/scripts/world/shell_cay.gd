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
	# Landmarks (giant shell, fat mooring posts, leaning palms, hibiscus): looks only.
	load("res://scripts/world/hand_island_landmarks.gd").attach(self, "shell_cay")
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
	post.radius = 0.2
	post.height = 3.2
	post.sides = 10
	post.material = _material("764427")
	add_child(post)


## Scenery helper (expedition_terrain.gd building blocks): ground, props, scatter.
## Made on first use; its queued props are drawn once _ready has finished.
func _dressing() -> Node3D:
	var d: Node3D = get_node_or_null("Dressing")
	if d == null:
		d = load("res://scripts/world/expedition_terrain.gd").new()
		d.name = "Dressing"
		d.rng.seed = hash("shell_cay")
		# Rescue spots, clues, the guide and the salvage pile stay walkable.
		for v in [Vector2(-31, 13), Vector2(-20, -15), Vector2(31, 11), Vector2(21, -16), Vector2(-19, -2),
				Vector2(-9, 1), Vector2(-6, -10), Vector2(26, 2), Vector2(37, 0), Vector2(16, -12),
				Vector2(-23, 14), Vector2(0, 26)]:
			d.keep_clear.append([Vector3(v.x, 0, v.y), 2.5])
		add_child(d)
		d._flush.call_deferred()
	return d


func _build_shore() -> void:
	var d := _dressing()
	# A soft sandy shore over the old sand disc (which stays as hidden collision).
	for child in get_children():
		if child is CSGCylinder3D and child.radius > 40.0:
			child.visible = false
	d._ground(44.0, Color("f0d9a0"), Color("d2a96a"), Color("f6e6bb"), "two_tone")
	# Leave the landing and the footpaths on both sides of the pool open.
	for i in 19:
		var angle := 0.32 + i * 0.14
		var point := Vector3(cos(angle), 0, -sin(angle)) * (39 + 2 * cos(4 * angle))
		var height: float = 5 + 10 * pow(sin(angle * 3), 4)
		if height > 8.0:
			d._place("cliff_column" if i % 2 else "cliff_column_tall", point, Vector3(1.1, height / 11.0, 1.1), null,
					["cyl", 3.0, 9.0], Color("b8653f"))
		else:
			d._place("beach_rock", point, Vector3(2.8, height / 2.6, 2.8), null, ["box", Vector3(3.0, 1.6, 2.4)], Color("b8653f"))
		if i % 2 == 0:
			d._place("bush_b" if i % 4 else "bush_a", point * 0.86, d.rng.randf_range(0.9, 1.3))
		if i % 3 == 0:
			_palm(point * 0.78)
	for base in [Vector3(-29, 0, 6), Vector3(23, 0, 9), Vector3(9, 0, -20),
			Vector3(-13, 0, -19), Vector3(-15, 0, 28), Vector3(18, 0, 27)]:
		for i in 6:
			var offset := Vector3(sin(i * 2.4), 0, cos(i * 2.4)) * sqrt(i) * 1.4
			d._place(["bush_a", "bush_b", "bush_berry"][i % 3], base + offset, d.rng.randf_range(0.7, 1.0))
			d._place("flowers_b" if i % 2 else "flowers_a", base + offset * 1.3 + Vector3(0.6, 0, 0.4), 1.2)
	# Rocks round the tide pool.
	for i in 24:
		var angle := TAU * i / 24
		var point := Vector3(8.7 * cos(angle), 0, 9.6 * sin(angle)) * 1.08
		d._place("beach_rock" if i % 2 else "rock_small_b", point, d.rng.randf_range(0.45, 0.6) * (1.0 if i % 2 else 2.0),
				null, [], Color("936445") if i % 2 else Color("dc9f67"))
	d._scatter(["shell_conch", "shell_scallop", "starfish"], 60, 12, 46, 0.9, 1.4)
	d._scatter(["grass_tuft_b", "grass_tuft_a"], 90, 12, 44, 0.8, 1.3)
	d._scatter_shore(["shell_scallop", "starfish", "shell_conch"], 40, 1.0, 6.0, 1.0, 1.5)
	d._scatter_shore(["driftwood", "beach_rock"], 10, 2.0, 7.0, 0.6, 1.0)
	d._scatter_shore(["coral_branch", "coral_tubes", "coral_fan", "coral_brain"], 22, 7.0, 10.0, 1.0, 1.5)
	d._place("rowboat", Vector3(-18, 0, 22.5), 1.0, 1.4)
	d._place("clue_shell_trail", Vector3(30, 0, 6), 1.0, 0.3)
	# Seabirds, leaping fish and butterflies (FxKit).
	FxKit.ambient(d, "reef", 44.0, 1.5, 0)


func _on_arrival(anchor: Node3D) -> void:
	if anchor.island_id == "shell_cay":
		for spawner in [$Pelican, $Crab]:
			if not Archive.is_registered(spawner.species_id):
				spawner.spawn_if_missing()


## Shared stylized material for a colour of the old placeholder palette.
func _material(color: String) -> Material:
	match color:
		"bc8e52":
			return ArtKit.material(Color("f0d9a0"), "ground")
		"b2693f", "cd8550", "764427", "a76537":
			return ArtKit.material(Color(color), "wood")
	return ArtKit.material(Color(color), "matte")


## A placeholder blob; the pool, coral and shells become their proper props.
func _oval(at: Vector3, dimensions: Vector3, color: String) -> MeshInstance3D:
	var oval := MeshInstance3D.new()
	add_child(oval)
	match color:
		"24b6bc":
			_dressing()._pond(Vector3(at.x, 0, at.z), Vector2(dimensions.x, dimensions.z), Color("2bc0c8"), Color("e8c98a"))
			return oval
		"ee7354", "fff3cf":
			var d := _dressing()
			var kinds := ["coral_branch", "coral_tubes", "coral_fan", "coral_brain"] if color == "ee7354" \
					else ["shell_conch", "shell_scallop", "starfish"]
			var info: Array = d._mesh_of(kinds[d.rng.randi() % kinds.size()])
			oval.mesh = info[0]
			oval.position = Vector3(at.x, 1.5, at.z)
			oval.rotation.y = d.rng.randf() * TAU
			oval.scale = Vector3.ONE * (d.rng.randf_range(0.9, 1.3) if color == "ee7354" else 1.4)
			oval.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			return oval
	var shape := SphereMesh.new()
	shape.radial_segments = 12
	shape.rings = 6
	oval.mesh = shape
	oval.material_override = _material(color)
	oval.position = at
	oval.scale = dimensions
	return oval


func _palm(base: Vector3) -> void:
	var d := _dressing()
	d._place("palm_a" if d.rng.randf() < 0.6 else "palm_b", Vector3(base.x, 0, base.z), d.rng.randf_range(0.9, 1.15),
			null, ["cyl", 0.4, 6.0])
