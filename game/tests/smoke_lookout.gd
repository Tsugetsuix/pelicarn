extends SceneTree
# Maren's lookout (scripts/world/puffin_lookout.gd): the split rock stands on
# the clifftop and can be walked to, the dusk flight skims over a standing
# head at the rock, the pair passes below eye level, every bird lands on a
# burrow, nothing flies through the ground, the day trip goes out to sea, it
# all follows the clock alone, and no creature or wildlife is touched.
#   godot --headless --path . --script res://tests/smoke_lookout.gd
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


func run() -> void:
	await frames(20)
	var wl := root.get_node_or_null("Wildlife")
	if wl:
		wl.enabled = false
	var lk: Node3D = scene.get_node_or_null("Island/PuffinLookout")
	check(lk != null and lk.ready_ok, "lookout built")
	if lk == null or not lk.ready_ok:
		finish()
		return
	var cliffs: Node3D = scene.get_node("Island/PuffinCliffs")
	var spot: Vector3 = lk.spot
	check(cliffs.is_top(spot), "rock on the clifftop (%s)" % spot)
	check(spot.y > 15.0, "rock up high (%.1f m)" % spot.y)
	var rock: Node3D = lk.get_node_or_null("SplitRock")
	check(rock != null and rock.get_child_count() == 2, "split rock has two halves")
	# Something solid at each half, nothing solid in the gap.
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var gp := lk.to_global(spot)
	var od: Vector3 = lk.out_dir
	var side := Vector3(-od.z, 0, od.x)
	var hits := 0
	for s in [-1.0, 1.0]:
		var q := PhysicsRayQueryParameters3D.create(gp + side * s * 1.1 + Vector3(0, 6, 0), gp + side * s * 1.1 - Vector3(0, 2, 0))
		var h := space.intersect_ray(q)
		if not h.is_empty() and (h.position as Vector3).y > gp.y + 0.5:
			hits += 1
	check(hits == 2, "both halves are solid (%d)" % hits)
	# Walkable: a player-height spot beside the rock on the landward side.
	var stand: Vector3 = gp - lk.out_dir * 2.0
	var q2 := PhysicsRayQueryParameters3D.create(stand + Vector3(0, 6, 0), stand - Vector3(0, 4, 0))
	var h2 := space.intersect_ray(q2)
	check(not h2.is_empty() and absf((h2.position as Vector3).y - gp.y) < 0.8, "ground to stand on behind the rock")

	# Flight paths stay above the ground except where they land.
	var dusk: Array = lk._paths.dusk
	var day: Array = lk._paths.day
	check(dusk.size() == 6 and day.size() == 2, "six dusk paths, two day paths")
	var worst := 99.0
	for e in dusk + day:
		var c: Curve3D = e.curve
		var L := c.get_baked_length()
		var land_from := L - 4.5 if e.land else L
		var start := 4.5 if not e.land else 0.0
		var off := start
		while off < land_from:
			var p := c.sample_baked(off, true)
			var gap: float = p.y - maxf(cliffs.ground_y(p), 0.0)
			if gap < 0.5:
				print("  low: path %d at %.1f/%.1f gap %.2f" % [(dusk + day).find(e), off, L, gap])
			worst = minf(worst, gap)
			off += 0.5
	check(worst > 0.5, "flights clear the ground (closest %.2f m)" % worst)
	var ends_ok := true
	for i in dusk.size():
		var c: Curve3D = dusk[i].curve
		var end := c.sample_baked(c.get_baked_length())
		if absf(end.y - cliffs.ground_y(end)) > 0.3:
			ends_ok = false
	check(ends_ok, "every dusk bird lands on the ground")
	var near: Vector3 = lk.near_burrow
	var c5: Curve3D = dusk[5].curve
	check(c5.sample_baked(c5.get_baked_length()).distance_to(near) < 0.2, "straggler lands by the burrow beside the rock")
	check(near.distance_to(spot) < 8.0, "that burrow is near the rock (%.1f m)" % near.distance_to(spot))

	# Step through the first dusk pass by the clock alone.
	var start_h: float = lk.DUSK_PASSES[0]
	var hps: float = lk.hours_per_second()
	var dur: float = lk.PASS_SECONDS * hps
	var min_over := 99.0  # group's height over the rock's ground when within 1.2 m flat
	var pair_low := false
	var shown_before := false
	var t := -0.05
	while t <= 1.0 + lk.LINGER_SECONDS / lk.PASS_SECONDS + 0.05:
		var hour := start_h + t * dur
		for i in 6:
			var pose: Dictionary = lk.bird_pose(i, hour)
			if t < 0.0 and pose.get("show", false):
				shown_before = true
			if not pose.get("show", false):
				continue
			var p: Vector3 = pose.pos
			var flat := Vector2(p.x - spot.x, p.z - spot.z).length()
			if i >= 2 and i <= 4 and flat < 1.2:
				min_over = minf(min_over, p.y - spot.y)
			if i < 2 and flat < 22.0 and p.y < spot.y - 1.5 and p.y > 3.0:
				pair_low = true
		t += 0.002
	check(not shown_before, "no birds before the pass")
	check(min_over > 1.9 and min_over < 3.6, "the group skims over a standing head at the rock (%.2f m)" % min_over)
	check(pair_low, "the pair passes below eye level near the rock")
	var after: Dictionary = lk.bird_pose(2, start_h + dur * 1.02)
	check(after.get("show", false) and after.get("landed", false), "landed birds stay a moment")
	var later: Dictionary = lk.bird_pose(2, start_h + dur * 1.0 + (lk.LINGER_SECONDS + 3.0) * hps)
	check(not later.get("show", false), "then they go in")
	check(lk.pass_at(12.0).is_empty(), "no pass at noon")
	check(lk.pass_at(2.0).is_empty(), "no pass at night")

	# The day trip: from the colony out to sea.
	var dh: float = lk.DAY_TRIPS[0]
	var tdur: float = lk.TRIP_SECONDS * hps
	var a0: Dictionary = lk.bird_pose(0, dh - 2.0 * hps)
	check(a0.get("show", false) and a0.get("landed", false), "day trip: birds wait at their burrows")
	var a1: Dictionary = lk.bird_pose(0, dh + tdur * 0.86)
	check(a1.get("show", false) and Vector2(a1.pos.x - spot.x, a1.pos.z - spot.z).length() > 60.0, "day trip: out to sea")
	check(lk.bird_pose(0, dh + tdur * 1.05).get("show", false) == false, "day trip: gone afterwards")

	# Same hour, same flight: a second evaluation matches (pure function of the clock).
	var h := start_h + dur * 0.4
	check((lk.bird_pose(3, h).pos as Vector3).is_equal_approx(lk.bird_pose(3, h).pos), "pose follows the clock alone")

	# The real thing: set the clock and let it run; birds show, nothing else changes.
	var creatures_before := get_nodes_in_group("creature").size() + get_nodes_in_group("wildlife").size()
	var clock := root.get_node("GameClock")
	clock.time_of_day = start_h + dur * 0.4
	await frames(10)
	var visible := 0
	for i in 6:
		if (lk.get_node("Puffin%d" % i) as Node3D).visible:
			visible += 1
	check(visible >= 4, "birds visible mid-pass in the world (%d)" % visible)
	check(get_nodes_in_group("creature").size() + get_nodes_in_group("wildlife").size() == creatures_before, "no creatures or wildlife added or taken")
	# Achievement for this machine's player standing at the rock.
	var player: CharacterBody3D = scene.get_node("Player")
	player.global_position = lk.to_global(spot - lk.out_dir * 1.5) + Vector3(0, 0.3, 0)
	var ach := root.get_node("Achievements")
	ach.earned.erase("mind_your_hat")
	clock.time_of_day = start_h + dur * (lk._cross_u() - 0.03)
	lk._hour = clock.time_of_day
	await frames(40)
	clock.time_of_day = start_h + dur * (lk._cross_u() + 0.02)
	await frames(20)
	check(ach.earned.has("mind_your_hat"), "Mind Your Hat earned at the rock")
	finish()


func finish() -> void:
	print("TOTAL FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
