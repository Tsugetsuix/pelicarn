extends SceneTree
# Round 8 (newcomer B5): carrying the puffin and holding a move key must always
# move the player (no stall) on the beach, the port deck and inside pen A.
#   godot --headless --path . --script res://tests/smoke_carry_walk.gd
var scene; var player; var ship
var failures := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func _initialize():
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://carrywalk_%d.json" % OS.get_process_id()
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn")
	run.call_deferred()

func physics(n):
	for i in n: await physics_frame

func ground_at(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 6.0, p + Vector3.DOWN * 12.0, 1, [player.get_rid()])
	var h: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(q)
	return h.position if not h.is_empty() else p

## Walks `secs` seconds holding `action` from `start`.
func walk(start: Vector3, action: String, secs: float) -> float:
	# Returns the metres moved (flat).
	player.global_position = start + Vector3.UP * 0.1
	player.velocity = Vector3.ZERO
	await physics(10)
	var p0: Vector3 = player.global_position
	Input.action_press(action)
	var longest_still := 0.0
	var still := 0.0
	var last: Vector3 = p0
	for i in int(secs * 60.0):
		await physics_frame
		var d: float = player.global_position.distance_to(last)
		last = player.global_position
		if d < 0.002:
			still += 1.0 / 60.0
			longest_still = maxf(longest_still, still)
		else:
			still = 0.0
	Input.action_release(action)
	return Vector2(player.global_position.x - p0.x, player.global_position.z - p0.z).length()

func run():
	Engine.time_scale = 4.0
	await physics(20)
	for n in get_nodes_in_group("creature"):
		n.injury = ""
	var c = null
	for n in get_nodes_in_group("creature"):
		if n.species_id == "puffin":
			c = n
	c.brain.settle()
	var spots := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for i in 6:
		var o := Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-1.5, 1.5))
		spots["beach%d" % i] = ground_at(Vector3(17.7, 2.0, 20.1) + o)
	var enc: Node3D = ship.get_node("EnclosureA")
	for i in 6:
		var o := Vector3(rng.randf_range(-4.0, 4.0), 0, rng.randf_range(-4.0, 4.0))
		spots["penA%d" % i] = enc.to_global(Vector3(0, 0.3, 0) + o)
	var ship_pos: Vector3 = ship.global_position
	for dx in [-6.5, -4.0, 4.0, 6.5]:
		for dz in [8.0, 20.0, 30.0]:
			var g: Vector3 = ship.to_global(Vector3(dx, ship.to_local(enc.global_position).y + 0.3, dz))
			spots["deck_%s_%s" % [dx, dz]] = g
	var dirs := ["move_forward", "move_back", "move_left", "move_right"]
	# Phase 1: every walk empty-handed (a wall is a wall). Phase 2: carrying.
	var base := {}
	for name in spots:
		for a in dirs:
			base[name + a] = await walk(spots[name], a, 2.5)
	player.pick_up(c)
	await physics(5)
	var tried := 0
	for name in spots:
		if not player._fits_at(spots[name] + Vector3.UP * 0.1):
			continue  # a spot inside a prop
		for a in dirs:
			var still: float = await walk(spots[name], a, 2.5)
			tried += 1
			var b: float = base[name + a]
			var ok := b < 1.0 or still > b * 0.5
			if not ok:
				print("   STALL at ", name, " ", a, " ", spots[name], " carrying ", still, " m, empty-handed ", b, " m")
			check(ok, "%s %s: carrying gets as far as empty-handed (%.1f / %.1f m)" % [name, a, still, b])
	check(tried > 20, "enough spots tried (%d)" % tried)
	Engine.time_scale = 1.0
	print("TOTAL FAILURES: ", failures)
	quit(failures)
