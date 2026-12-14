extends SceneTree
# Puffin Isle's tall cliffs (scripts/world/puffin_cliffs.gd): the collision
# matches the ground, the turf slopes can be walked up, the old island's
# gameplay spots still stand on their ground, and the landing stays open.
#   godot --headless --path . --script res://tests/smoke_puffin_cliffs.gd
var scene
var failures := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func _initialize() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://pelicarn_save.json"))
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func ray_y(space: PhysicsDirectSpaceState3D, x: float, z: float, top := 80.0) -> Variant:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, top, z), Vector3(x, -10, z))
	var hit := space.intersect_ray(q)
	return null if hit.is_empty() else (hit.position as Vector3).y


func run() -> void:
	await frames(10)
	var cliffs = scene.get_node_or_null("Island/PuffinCliffs")
	check(cliffs != null, "Puffin Isle has its cliffs")
	if cliffs == null:
		quit(1)
		return
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	# Tall: the clifftop reaches HEIGHT[0] or more somewhere round the north.
	var tallest := 0.0
	for k in 72:
		var a := TAU * k / 72.0
		for r in [60.0, 70.0, 80.0]:
			tallest = maxf(tallest, cliffs._height_at(Vector3(sin(a) * r, 0, cos(a) * r)))
	check(tallest >= 17.0, "clifftop is tall (%.1f m)" % tallest)
	# Collision matches the ground mesh on the cliff land (props may sit higher).
	var misses := 0
	var worst := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in 300:
		var a := deg_to_rad(rng.randf_range(135.0, 300.0))
		var r := rng.randf_range(48.0, 84.0)
		var x := sin(a) * r
		var z := cos(a) * r
		var want: float = cliffs._height_at(Vector3(x, 0, z))
		if want < 0.5 or cliffs._slope_at(x, z) > 0.6:
			continue
		var got: Variant = ray_y(space, x, z)
		if got == null:
			misses += 1
		elif float(got) < want - 0.05:
			worst = maxf(worst, want - float(got))
	check(misses == 0 and worst < 0.1, "collision matches the cliff ground (misses %d, worst %.2f m)" % [misses, worst])
	# Each turf slope can be walked up from the beach to the top (< 40 degrees).
	for sl in cliffs.SLOPES:
		var a := deg_to_rad(float(sl[0]))
		var steepest := 0.0
		var rim: float = cliffs.RIM
		var slope_len: float = cliffs.SLOPE_LEN
		var r: float = rim + 1.0
		var end_h := 0.0
		while r < rim + slope_len + 6.0:
			var x: float = sin(a) * r
			var z: float = cos(a) * r
			steepest = maxf(steepest, rad_to_deg(atan(cliffs._slope_at(x, z))))
			end_h = cliffs._height_at(Vector3(x, 0, z))
			r += 0.5
		check(steepest < 40.0 and end_h > 12.0, "slope at %d deg climbs to %.1f m, steepest %.0f deg" % [int(sl[0]), end_h, steepest])
	# The old island's gameplay spots still stand on ground just below them.
	var spots := ["InjuredPuffin", "Fisher", "Driftwood", "Clues/ShelterClue", "Clues/BathClue", "Clues/BedtimeClue",
		"CreatureSpawner/Spot1", "CreatureSpawner/Spot2", "CreatureSpawner/Spot3"]
	for path in spots:
		var n := scene.get_node_or_null(path) as Node3D
		if n == null:
			continue
		var p := n.global_position
		var g: Variant = ray_y(space, p.x, p.z, p.y + 0.8)
		check(g != null and absf(float(g) - p.y) < 1.6, "%s still on its ground (at %.1f, ground %s)" % [path, p.y, g])
	# The landing, the path to the ramp and the east bathing water are untouched.
	for v in [Vector2(0, 40), Vector2(0, 30), Vector2(-4, 26), Vector2(5, 26)]:
		var g: Variant = ray_y(space, v.x, v.y)
		check(g != null and absf(float(g) - 1.5) < 0.6, "landing at %s is flat beach (%s)" % [v, g])
	check(float(cliffs._height_at(Vector3(46, 0, -22))) < 0.0, "the bathing puffins' water east stays open sea")
	check(float(cliffs._height_at(Vector3(0, 0, 60))) < 0.0, "no cliff land south by the ship")
	print("FAILURES ", failures)
	quit()
