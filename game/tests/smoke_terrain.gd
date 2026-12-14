extends SceneTree
# Headless check of the generated island terrain (island_terrain.gd).
# Run from the game folder:
#   godot --headless --path . --script res://tests/smoke_terrain.gd
# For every data-driven island: named areas exist and sit on dry land; the
# landing stays flat at 1.5; collision matches the visible ground; following
# the paths from the landing reaches every area over walkable ground (ray hits
# the ground everywhere, slope under the player's floor angle, no water).
var scene
var failures := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func _initialize():
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://pelicarn_save.json"))
	var t0 := Time.get_ticks_msec()
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	print("   world built in %d ms" % (Time.get_ticks_msec() - t0))
	run.call_deferred()

func frames(n):
	for i in n: await physics_frame

func run():
	await frames(10)
	var IT = load("res://scripts/world/island_terrain.gd")
	var player: CharacterBody3D = scene.get_node("Player")
	var max_slope_deg: float = rad_to_deg(player.floor_max_angle)
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var wild = scene.get_node("WildIslands")
	for island in wild.get_children():
		var id: String = island.island_id
		var t = IT.terrain_of(island)
		check(t != null, "%s has a generated terrain" % id)
		if t == null:
			continue
		var areas: Dictionary = IT.areas(island)
		check(areas.size() >= 5, "%s has %d named areas" % [id, areas.size()])
		check(island.get_meta("areas", {}).size() == areas.size(), "%s areas meta on the island" % id)
		var size := 0.0
		for r in t.outline:
			size = maxf(size, r)
		print("   %s: %d areas, far coast %.0f m, highest ground %.1f m, %d paths, %d pools, %d houses" % [id, areas.size(), size, t.max_ground_y, t.paths.size(), t.pools.size(), t._houses.size()])
		var kinds := {}
		for n in areas:
			kinds[areas[n].kind] = true
			print("      %-18s %-10s r=%4.1f at (%.0f, %.1f, %.0f)" % [n, areas[n].kind, areas[n].radius, areas[n].center.x, areas[n].center.y, areas[n].center.z])
		check(kinds.size() >= 5, "%s has %d kinds of area" % [id, kinds.size()])
		# Landing: flat at 1.5 where the guide and stores stand and along the path.
		var flat := true
		for p in [Vector3(-4, 0, 26), Vector3(5, 0, 26), Vector3(0, 0, 40), Vector3(0, 0, 14), Vector3(0, 0, 46)]:
			if absf(t.ground_y(p) - 1.5) > 0.02:
				flat = false
		check(flat, "%s landing is flat at 1.5" % id)
		var guide: Node3D = island.get_node("Guide")
		check(absf(guide.position.y - t.ground_y(guide.position)) < 0.05, "%s guide stands on the ground" % id)
		# Collision matches the visible ground (rays at random land points).
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var worst := 0.0
		var misses := 0
		for k in 200:
			var a := rng.randf() * TAU
			var rr: float = sqrt(rng.randf()) * t._outline_r(a) * 0.98
			var lp := Vector3(sin(a) * rr, 0, cos(a) * rr)
			var hit := _ray(space, t, island.to_global(lp), t.max_ground_y + 30.0, true)
			if hit.is_empty():
				misses += 1
				continue
			worst = maxf(worst, absf(island.to_local(hit.position).y - t.ground_y(lp)))
		check(misses == 0 and worst < 0.05, "%s collision matches the ground (misses %d, worst %.3f m)" % [id, misses, worst])
		# Every area is reached by a path over walkable ground.
		for n in areas:
			if areas[n].kind == "landing":
				continue
			var c: Vector3 = areas[n].center
			var best := INF
			var best_line: PackedVector3Array
			for line: PackedVector3Array in t.paths:
				var e: Vector3 = line[line.size() - 1]
				var d := Vector2(e.x - c.x, e.z - c.z).length()
				if d < best:
					best = d
					best_line = line
			var reach: float = areas[n].radius * 1.5
			# Walk the network back to the landing: path, then the path it branched from...
			var route := _route(t.paths, best_line)
			var bad := []
			var steep := 0.0
			for line: PackedVector3Array in route:
				for q in line:
					var hit := _ray(space, t, island.to_global(q), t.max_ground_y + 30.0, false)
					if hit.is_empty():
						bad.append("hole at %s" % q)
						continue
					var gp: Vector3 = island.to_local(hit.position)
					if gp.y < 0.0:
						bad.append("sea at %s" % q)
					if t._in_water(q, -0.3):
						bad.append("pond at %s" % q)
					if hit.collider == t.get_node("GroundBody"):
						steep = maxf(steep, rad_to_deg(acos(clampf((hit.normal as Vector3).y, -1.0, 1.0))))
			check(best < reach and bad.is_empty() and steep < max_slope_deg - 3.0,
					"%s: path to %s (%s) ends %.1f m from it, steepest %.0f deg %s" % [id, n, areas[n].kind, best, steep, str(bad.slice(0, 3))])
			# The area itself: dry, walkable ground near the centre.
			var rp: Vector3 = t.random_point(n)
			check(not t.is_water(rp) and t._slope(rp) < 0.8, "%s: %s has walkable ground (%s)" % [id, n, rp])
		# Straight line from the landing to each centre (informative).
		var straight := []
		for n in areas:
			var c: Vector3 = areas[n].center
			var s := Vector3(0, 0, 40)
			var worst_s := 0.0
			for k in 60:
				var q := s.lerp(Vector3(c.x, 0, c.z), k / 59.0)
				worst_s = maxf(worst_s, rad_to_deg(atan(t._slope(q))))
			straight.append("%s %.0f" % [n, worst_s])
		print("      straight-line steepest (deg): ", ", ".join(straight))
		# Island rock look (LookRock): a palette for the theme, set on the ground mesh.
		var LR = load("res://scripts/art/look_rock.gd")
		check(LR.PALETTES.has(t.theme), "%s: rock palette for theme %s" % [id, t.theme])
		var gm := t.get_node_or_null("Ground") as GeometryInstance3D
		var ra: Variant = gm.get_instance_shader_parameter("rock_a") if gm else null
		check(ra is Vector4 and (ra as Vector4).w > 0.0, "%s: ground has its rock palette" % id)
	print("FAILURES ", failures)
	quit()


## The path, and the paths it branches from, back to the landing trunk.
func _route(paths: Array, line: PackedVector3Array) -> Array:
	var out := [line]
	var cur := line
	for guard in 12:
		var start: Vector3 = cur[0]
		var found := false
		for other: PackedVector3Array in paths:
			if other == cur or other in out:
				continue
			for q in other:
				if q.distance_to(start) < 0.01:
					out.append(other)
					cur = other
					found = true
					break
			if found:
				break
		if not found:
			break
	return out


func _ray(space: PhysicsDirectSpaceState3D, t: Node3D, at: Vector3, top: float, ground_only: bool) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, t.global_position.y + top, at.z), Vector3(at.x, t.global_position.y - 10.0, at.z))
	if ground_only:
		var body := t.get_node("GroundBody") as CollisionObject3D
		var ex: Array[RID] = []
		var hit := space.intersect_ray(q)
		while not hit.is_empty() and hit.collider != body and ex.size() < 8:
			ex.append((hit.collider as CollisionObject3D).get_rid())
			q.exclude = ex
			hit = space.intersect_ray(q)
		return hit
	return space.intersect_ray(q)
