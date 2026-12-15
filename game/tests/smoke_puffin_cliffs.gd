extends SceneTree
# Puffin Isle's tall cliffs (scripts/world/puffin_cliffs.gd): the collision
# matches the ground, the turf slopes can be walked up, the old island's
# gameplay spots still stand on their ground, and the landing stays open.
# Round 4: the colony slope's top ramps onto the high clifftop, a swimmer can
# climb out at the north landing and walk the cliff path up, and no sea stack
# stands on land. v1 art pass: the dressed home ground (shore_checks).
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


## Walks the player towards `goal` (flat distance 1.2 m) with move_forward,
## tapping jump while swimming. False if it takes longer than `limit` seconds.
func walk_to(player: CharacterBody3D, goal: Vector3, limit: float, swim := false) -> bool:
	var t := 0
	var ok := false
	Input.action_press("move_forward")
	while t < int(limit * 60.0):
		var d := Vector3(goal.x - player.global_position.x, 0, goal.z - player.global_position.z)
		if d.length() < 1.2 and (not swim or not player.is_swimming):
			ok = true
			break
		player.get_node("CameraPivot").global_rotation = Vector3(0, atan2(-d.x, -d.z), 0)
		if swim and t % 30 == 0:
			Input.action_press("jump")
		elif t % 30 == 2:
			Input.action_release("jump")
		await physics_frame
		t += 1
	Input.action_release("move_forward")
	Input.action_release("jump")
	return ok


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
	# Round 4, B1: the colony slope's top runs on west onto the high clifftop
	# (no wall): walk from the slope top round to the full-height clifftop.
	var col_a := float(cliffs.SLOPES[0][0])
	var end_a: float = col_a + float(cliffs.SLOPES[0][1]) + float(cliffs.RAMP_DEG) + 4.0
	var worst_deg := 0.0
	var start_h := -1.0
	var top_h := 0.0
	var ad := col_a
	while ad <= end_a:
		# Along the slope top at 86 m, then in to 78 m on the narrower clifftop.
		var rr := lerpf(86.0, 78.0, clampf((ad - (col_a + 12.0)) / 14.0, 0.0, 1.0))
		var a := deg_to_rad(ad)
		var pnt := Vector3(sin(a) * rr, 0, cos(a) * rr)
		var hh: float = cliffs._height_at(pnt)
		if start_h < 0.0:
			start_h = hh
		top_h = hh
		worst_deg = maxf(worst_deg, rad_to_deg(atan(cliffs._slope_at(pnt.x, pnt.z))))
		var g: Variant = ray_y(space, pnt.x, pnt.z)
		if g == null or absf(float(g) - hh) > 0.6:
			worst_deg = 90.0
		ad += 0.5
	check(worst_deg < 35.0 and top_h > start_h + 3.5,
		"the slope top joins the high clifftop (%.1f m -> %.1f m, steepest %.0f deg)" % [start_h, top_h, worst_deg])
	# Round 4, B3: a low way out of the sea on the north side: a landing just
	# above the water with open sea beside it, and a path from it up to the top.
	var land: Vector3 = cliffs.path_point(0.04)
	var out := Vector3(land.x, 0, land.z).normalized()
	var sea_h: float = cliffs._height_at(land + out * 7.0)
	check(land.y > 0.2 and land.y < 1.6 and sea_h < -1.0 and land.z < -40.0,
		"north sea landing at %s, %.1f m above the water, sea beside it (%.1f)" % [land, land.y, sea_h])
	var steep_path := 0.0
	var prev: Vector3 = land
	var gap := 0.0
	for k in range(5, 98):  # from the landing; the very end meets the clifftop
		var q: Vector3 = cliffs.path_point(k / 100.0)
		var run := Vector2(q.x - prev.x, q.z - prev.z).length()
		steep_path = maxf(steep_path, rad_to_deg(atan2(absf(q.y - prev.y), maxf(run, 0.01))))
		gap = maxf(gap, run)
		prev = q
	var end_p: Vector3 = prev
	check(steep_path < 35.0 and end_p.y > 15.0 and gap < 3.0,
		"the cliff path climbs from the landing to %.1f m (steepest %.0f deg)" % [end_p.y, steep_path])
	var g_land: Variant = ray_y(space, land.x, land.z, 10.0)
	check(g_land != null and absf(float(g_land) - land.y) < 0.3, "the landing has collision (%s)" % [g_land])
	# And a real walk: swim to the landing, climb out, follow the path up.
	var player: CharacterBody3D = scene.get_node("Player")
	var start := land + out * 14.0
	player.global_position = Vector3(start.x, -0.6, start.z)
	player.velocity = Vector3.ZERO
	await frames(20)
	var climbed := await walk_to(player, land, 10.0, true)
	check(climbed and not player.is_swimming and player.global_position.y > 0.3,
		"a swimmer climbs out onto the north landing (at %s)" % player.global_position)
	var reached := true
	for k in range(2, 20):
		if not await walk_to(player, cliffs.path_point(k / 20.0), 8.0):
			reached = false
			print("   stuck on the path at ", player.global_position, " heading for ", cliffs.path_point(k / 20.0))
			break
	check(reached and player.global_position.y > 15.0, "walked up the cliff path to %.1f m" % player.global_position.y)
	# And from the slope top along the ramp onto the high clifftop.
	var ramp_pts: Array = []
	var a2 := col_a
	while a2 <= end_a:
		var rr2 := lerpf(86.0, 78.0, clampf((a2 - (col_a + 12.0)) / 14.0, 0.0, 1.0))
		var pp := Vector3(sin(deg_to_rad(a2)) * rr2, 0, cos(deg_to_rad(a2)) * rr2)
		pp.y = cliffs._height_at(pp)
		ramp_pts.append(pp)
		a2 += 4.0
	player.global_position = ramp_pts[0] + Vector3.UP * 0.3
	player.velocity = Vector3.ZERO
	await frames(20)
	var ramp_ok := true
	for pp in ramp_pts.slice(1):
		if not await walk_to(player, pp, 8.0):
			ramp_ok = false
			print("   stuck on the ramp at ", player.global_position, " heading for ", pp)
			break
	check(ramp_ok and player.global_position.y > 21.0, "walked from the slope top onto the high clifftop (%.1f m)" % player.global_position.y)
	# Round 4, B11: sea stacks stand in the sea, never on the turf.
	var on_land := 0
	var stacks := 0
	for o in cliffs.stack_spots:
		stacks += 1
		if float(cliffs._height_at(Vector3(o.x, 0, o.z))) > -1.0:
			on_land += 1
	check(stacks > 0 and on_land == 0, "%d sea stacks, %d on land" % [stacks, on_land])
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
	await shore_checks(space, player)
	placement_checks()
	print("FAILURES ", failures)
	quit()


## v1 art pass (2026-12-14): the home ground inside the cliffs (puffin_shore.gd):
## Maren's hut stands and is solid, a swimmer walks up the beach, the path from
## the ramp to the colony slope can be walked, and no boulder sits on a
## gameplay spot.
func shore_checks(space: PhysicsDirectSpaceState3D, player: CharacterBody3D) -> void:
	var shore = scene.get_node_or_null("Island/PuffinShore")
	check(shore != null, "Puffin Isle has its dressed home ground")
	if shore == null:
		return
	var hut := shore.get_node_or_null("MarenHut") as Node3D
	check(hut != null and hut.get_node_or_null("HutBody") != null, "Maren's hut stands with collision")
	if hut:
		var g: Variant = ray_y(space, hut.global_position.x, hut.global_position.z, 20.0)
		check(g != null and float(g) > hut.global_position.y + 2.0, "the hut's walls are solid (ray hits %s)" % [g])
	# The beach shelves into the sea: walk out of the water onto the sand.
	var a := deg_to_rad(-25.0)
	var start := Vector3(sin(a) * 56.0, -0.6, cos(a) * 56.0)
	var goal := Vector3(sin(a) * 41.0, 1.5, cos(a) * 41.0)
	player.global_position = start
	player.velocity = Vector3.ZERO
	await frames(20)
	var out_ok := await walk_to(player, goal, 12.0, true)
	check(out_ok and player.global_position.y > 1.2, "a swimmer walks up the beach (at %s)" % player.global_position)
	# Walk the dirt path from the ramp foot up the colony slope.
	var pts: Array = shore.PATH
	player.global_position = Vector3(pts[1].x, 2.0, pts[1].y)
	player.velocity = Vector3.ZERO
	await frames(20)
	var walked := true
	for k in range(2, pts.size() - 1):
		var q := Vector3(pts[k].x, 0, pts[k].y)
		if not await walk_to(player, q, 10.0):
			walked = false
			print("   stuck on the path at ", player.global_position, " heading for ", q)
			break
	check(walked and player.global_position.y > 12.0, "walked the path from the ramp up the colony slope (%.1f m)" % player.global_position.y)
	# Boulders keep off the gameplay spots.
	var hits := 0
	for c in shore.CLEAR:
		var q := Vector3(float(c[0]), 6.0, float(c[1]))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(q, q + Vector3.DOWN * 8.0))
		if not hit.is_empty() and (hit.position as Vector3).y > 3.6:
			hits += 1
	check(hits == 0, "nothing solid stands on the gameplay spots (%d)" % hits)


## Share of the upper part of a box (island-local) that is under the ground of
## `t` (a terrain with _height_at). A prop standing on the ground scores 0, one
## pushed into a cliff wall scores high.
func buried_share(t: Node, box: AABB) -> float:
	var n := 0
	var b := 0
	for i in 3:
		for j in 4:
			for k in 3:
				var l := box.position + box.size * Vector3(0.25 + i * 0.25, 0.4 + j * 0.2, 0.25 + k * 0.25)
				n += 1
				if float(t._height_at(l)) > l.y + 0.05:
					b += 1
	return float(b) / n


## Round 7 (item 3): nothing placed on the islands sits inside the rock. A blue
## mooring post and a dark lobster pot stood inside Puffin Isle's cliff wall at
## the north landing, and circling puffins flew through the inner bank.
## Every terrain prop (except rock-like ones, which may sink into rock, and
## water plants) is checked against its terrain's heightmap; ambient animals
## standing on the cliffs and circling birds against Puffin Isle's.
func placement_checks() -> void:
	const ROCKLIKE := ["rock", "stack", "ice", "crystal", "floating", "cloud", "reed", "cattail", "boulder",
		"coral", "tide_pool", "lily", "tussock", "jetty", "boardwalk", "mesa", "hoodoo", "peak", "snow_mound"]
	var terrains := 0
	for t in scene.find_children("*", "Node3D", true, false):
		if not (t.has_method("_height_at") and t.get("placed_props") != null):
			continue
		terrains += 1
		var bad: Array = []
		for e in t.placed_props:
			var box: AABB = (e[1] as Transform3D) * (e[2] as AABB)
			var nm := String(e[0])
			if box.size.y < 0.05 or ROCKLIKE.any(func(w: String) -> bool: return w in nm):
				continue
			var f := buried_share(t, box)
			if f > 0.3:
				bad.append("%s %.2f at %s" % [nm, f, box.get_center()])
		check(bad.is_empty(), "%s: no prop stuck in the ground (%s)" % [scene.get_path_to(t), ", ".join(bad.slice(0, 4))])
	check(terrains >= 10, "placement checked on %d terrains" % terrains)
	var cliffs: Node3D = scene.get_node("Island/PuffinCliffs")
	var life: Node = scene.get_node_or_null("AmbientLife/Life_puffin_isle")
	check(life != null, "Puffin Isle's ambient life is out")
	if life == null:
		return
	var stuck: Array = []
	var flyers := 0
	for a in life.get_children():
		if a.get("mode") == null:
			continue
		if a.mode == "fly":
			flyers += 1
			var ring: PackedFloat32Array = a._lift_ring
			var worst := -99.0
			for s in 64:
				var ang := TAU * s / 64.0
				var lift := 0.0
				if not ring.is_empty():
					lift = maxf(0.0, ring[int(ang / TAU * ring.size()) % ring.size()] - (a.circle_height - 2.0))
				for rr in [0.85, 1.0, 1.15]:
					var p: Vector3 = a.circle_center + Vector3(sin(ang) * a.circle_radius * rr, a.circle_height - 2.0 + lift,
							cos(ang) * a.circle_radius * rr)
					var l := cliffs.to_local(p)
					worst = maxf(worst, float(cliffs._height_at(l)) - l.y)
			if worst > 0.0:
				stuck.append("%s flies %.1f m into the cliffs" % [a.name, worst])
		else:
			var l := cliffs.to_local((a as Node3D).global_position)
			if Vector2(l.x, l.z).length() > cliffs.RIM and float(cliffs._height_at(l + Vector3(0, 0, 0))) > l.y + 0.6:
				stuck.append("%s %s %s at %s home %s: %.1f m under the cliff ground" % [a.name, a.species, a.mode, l, a._home, float(cliffs._height_at(l)) - l.y])
	check(flyers > 0 and stuck.is_empty(), "%d circling birds and the cliff animals stay out of the rock (%s)" % [flyers, ", ".join(stuck)])
