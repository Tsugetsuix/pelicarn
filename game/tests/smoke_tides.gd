extends SceneTree
# The changing cove (scripts/world/tides.gd, scripts/world/tide_pool.gd): the
# tide follows the clock alone and shifts from day to day so evenings see both;
# Gullrock gets a tide pool beside Seal Cove on dry ground away from the
# landing and the island's people and clues; at low water the sand bar is dry
# and walkable, at high water it is under water but never swim-deep, the way
# round stays open, eiders show at high water and the tracks at low.
#   godot --headless --path . --script res://tests/smoke_tides.gd
var scene
var failures := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func _initialize() -> void:
	root.get_node("Tutorial").reset()
	root.get_node("Tutorial").skipped = true
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func run() -> void:
	root.get_node("Wildlife").enabled = false
	await frames(20)
	var T = load("res://scripts/world/tides.gd")
	# The tide itself.
	var lo := 1.0
	var hi := 0.0
	for h in 48:
		var l: float = T.level_at(3, h * 0.5)
		lo = minf(lo, l)
		hi = maxf(hi, l)
	check(lo < 0.05 and hi > 0.95, "low and high water every day (%.2f..%.2f)" % [lo, hi])
	var low_evening := false
	var high_evening := false
	for d in range(1, 15):
		var l: float = T.level_at(d, 19.0)
		low_evening = low_evening or l < 0.3
		high_evening = high_evening or l > 0.7
	check(low_evening and high_evening, "evening players see both over two weeks")
	check(absf(T.level_at(5, 23.99) - T.level_at(6, 0.0)) < 0.02, "no jump at midnight")
	# The pool.
	var island: Node3D = null
	for n in scene.find_children("*", "Node3D", true, false):
		if n.get("island_id") == "gullrock" and n.get_node_or_null("Terrain") != null:
			island = n
	check(island != null, "Gullrock is in the world")
	if island == null:
		finish()
		return
	var pool: Node3D = island.get_node_or_null("TidePool")
	check(pool != null and pool.ready_ok, "Gullrock has its tide pool")
	if pool == null:
		finish()
		return
	var terrain = island.get_node("Terrain")
	var cove: Vector3 = terrain.get_areas()["Seal Cove"].center
	var d_cove := Vector2(pool.position.x - cove.x, pool.position.z - cove.z).length()
	check(d_cove < 40.0, "beside Seal Cove (%.1f m)" % d_cove)
	check(Vector2(pool.position.x, pool.position.z - 28.0).length() > 28.0, "away from the landing")
	var clear := true
	for n in island.get_children():
		if n is Node3D and n != pool and n.is_in_group("interactable"):
			if Vector2(n.position.x - pool.position.x, n.position.z - pool.position.z).length() < pool.RX + 3.0:
				clear = false
	check(clear, "clear of the guide, stores and clues")
	check(not terrain.is_water(pool.position), "on dry land")
	# Walk the bar at low water: ground under a ray at the middle is the bar crest.
	var player: CharacterBody3D = scene.get_node("Player")
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var mid := pool.to_global(Vector3(0, 0, 0))
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(mid + Vector3(0, 5, 0), mid - Vector3(0, 3, 0)))
	check(not hit.is_empty() and (hit.position as Vector3).y > mid.y + pool.BAR_Y - 0.1, "the sand bar is solid ground")
	pool._apply(0.0, 0.0)
	check(pool.bar_dry(0.0), "low water: the bar is dry")
	check(pool.get_node("Tracks").visible, "low water: tracks on the sand")
	check(not pool.get_node("Eider0").visible, "low water: no eiders")
	pool._apply(1.0, 0.0)
	check(not pool.bar_dry(1.0), "high water: the bar is under water")
	check(pool.water_y(1.0) - pool.BAR_Y < 0.7, "never swim-deep over the bar (%.2f m)" % (pool.water_y(1.0) - pool.BAR_Y))
	check(pool.water_y(1.0) < 1.2, "never swim-deep anywhere (%.2f m)" % pool.water_y(1.0))
	check(not pool.get_node("Tracks").visible, "high water: tracks gone")
	check(pool.get_node("Eider0").visible, "high water: eiders paddle")
	var w: MeshInstance3D = pool.get_node("Water")
	var no_body := true
	for c in w.get_children():
		if c is CollisionObject3D:
			no_body = false
	check(no_body, "the water has no collision (nobody trapped or flooded)")
	# A player on the bar at high water can walk off: put one there and walk out the gap.
	player.global_position = pool.to_global(Vector3(0, pool.BAR_Y + 0.4, 0))
	player.velocity = Vector3.ZERO
	await frames(10)
	var on_bar: bool = player.global_position.y > pool.to_global(Vector3.ZERO).y + pool.BAR_Y - 0.25
	check(on_bar and not player.is_swimming, "standing on the bar at high water, not swimming")
	var goal := pool.to_global(Vector3(pool.RX + 3.0, 0, 0))
	Input.action_press("move_forward")
	var ok := false
	for i in 600:
		var dd := Vector3(goal.x - player.global_position.x, 0, goal.z - player.global_position.z)
		if dd.length() < 1.0:
			ok = true
			break
		player.get_node("CameraPivot").global_rotation = Vector3(0, atan2(-dd.x, -dd.z), 0)
		await physics_frame
	Input.action_release("move_forward")
	check(ok, "walks out through the gap")
	# The way round: along the outside of the rim, from one gap to the other.
	var around := true
	for k in 9:
		var a := PI * (k + 1) / 10.0
		var q := pool.to_global(Vector3(cos(a) * (pool.RX + 2.4), 0, sin(a) * (pool.RZ + 2.4)))
		if terrain.is_water(terrain.to_local(q)):
			around = false
	check(around, "the way round the rim is dry land")
	# Round 8: reads as a cove, not a pond.
	for part in ["Apron", "Channel", "Weed"]:
		check(pool.has_node(part), "tide pool has its %s" % part)
	var stones := 0
	var tall := 0.0
	for n in pool.get_children():
		if str(n.name).begins_with("Barnacles"):
			stones += 1
			tall = maxf(tall, (n as Node3D).position.y - pool.position.y * 0.0)
	check(stones == pool.BARNACLE_STONES, "barnacled stones in the bed (%d)" % stones)
	check(pool.water_y(0.0) < 0.2 and pool.water_y(1.0) > 0.8, "stones are bare at low water and covered at high")
	var gap_rocks := 0
	for r in pool.get_node("Rim").get_children():
		var lp: Vector3 = (r as Node3D).position
		if absf(angle_difference(atan2(lp.z / pool.RZ, lp.x / pool.RX), -PI * 0.5)) < deg_to_rad(pool.CHANNEL_DEG * 0.8):
			gap_rocks += 1
	check(gap_rocks == 0, "the rim is open towards the sea (%d rocks in the channel gap)" % gap_rocks)
	finish()


func finish() -> void:
	print("TOTAL FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
