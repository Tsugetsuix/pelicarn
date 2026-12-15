extends SceneTree
# Bird hide from wreckage (scripts/world/bird_hide.gd, RestoreDB.HIDES): built
# with Puffin Isle's patches but only standing once the beach is mended (old
# saves too), clear of the salvage post, the landing and spawn spots; a
# crouched player behind the screen is quieter to healthy gulls on the beach
# side, standing or the open side or a hurt animal is not; the host sends a
# calm gull to the scraps in front.
#   godot --headless --path . --script res://tests/smoke_hide.gd
var scene
var player: CharacterBody3D
var Rest
var failures := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func _initialize() -> void:
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://hide_test_%d.json" % OS.get_process_id()
	root.get_node("Tutorial").reset()
	root.get_node("Tutorial").skipped = true
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func ground_y(x: float, z: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 40, z), Vector3(x, -10, z))
	var excl: Array[RID] = []
	for g in ["creature", "wildlife", "player"]:
		for n in get_nodes_in_group(g):
			excl.append(n.get_rid())
	q.exclude = excl
	var hit = scene.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else 0.0


func wild(species: String, at: Vector3, healthy := true):
	var c = load("res://scenes/props/injured_%s.tscn" % species).instantiate()
	c.wild_healthy = healthy
	c.position = Vector3(at.x, ground_y(at.x, at.z), at.z)
	scene.add_child(c)
	c.found_position = c.global_position
	c.brain.settle(0.0)
	c.brain.calm_timer = 0.0
	return c


func run() -> void:
	player = scene.get_node("Player")
	Rest = root.get_node("Restoration")
	root.get_node("Wildlife").enabled = false
	await frames(30)
	var hide: Node3D = scene.get_node_or_null("Restoration/Hide_puffin_beach")
	check(hide != null, "hide built with Puffin Isle's patches")
	if hide == null:
		finish()
		return
	check(not hide.visible, "not there while the beach is a mess")
	var body: StaticBody3D = hide.get_node("Body")
	check((body.get_child(0) as CollisionShape3D).disabled, "no collision while not there")
	# Placement.
	var post: Node3D = scene.get_node("Restoration/Post_puffin_isle")
	var hp := hide.global_position
	check(Vector2(hp.x - post.global_position.x, hp.z - post.global_position.z).length() > 5.5, "clear of the salvage crate (%.1f m)" % hp.distance_to(post.global_position))
	check(Vector2(hp.x - 0.0, hp.z - 40.0).length() > 9.0, "clear of the landing (%.1f m)" % Vector2(hp.x, hp.z - 40.0).length())
	var spots_ok := true
	for m in scene.get_node("CreatureSpawner").get_children():
		if (m as Node3D).global_position.distance_to(hp) < 5.0:
			spots_ok = false
	check(spots_ok, "clear of the patient spawn spots")
	check(hp.y > 0.5, "on dry ground (%.2f)" % hp.y)
	# Mend the beach.
	Rest._mend("puffin_beach", player)
	await frames(45)
	check(hide.visible, "the hide stands once the beach is mended")
	check(not (body.get_child(0) as CollisionShape3D).disabled, "and is solid")
	check(hide.get_node_or_null("Screen/Lashing0") != null, "the rope is lashed round its posts")
	# An old save that already had the beach clear gets it too.
	var d: Dictionary = Rest.to_dict()
	Rest.from_dict({})
	await frames(45)
	var h2: Node3D = scene.get_node_or_null("Restoration/Hide_puffin_beach")
	check(h2 == null or not h2.visible, "a fresh game has no hide")
	Rest.from_dict(d)
	await frames(60)
	hide = scene.get_node_or_null("Restoration/Hide_puffin_beach")
	check(hide != null and hide.visible, "loading a save with the beach clear brings it back")
	if hide == null:
		finish()
		return
	# Cover: a gull on the beach side, a player crouched behind.
	var front: Vector3 = hide.to_global(Vector3(0, 0, 6.0))
	var behind: Vector3 = hide.to_global(Vector3(0, 0, -1.0))
	var gull = wild("herring_gull", front)
	await frames(5)
	player.global_position = behind + Vector3(0, 0.2, 0)
	player.velocity = Vector3.ZERO
	await frames(5)
	player.crouching = true
	var covered: float = gull.brain.noise_of(player)
	player.crouching = false
	var standing: float = gull.brain.noise_of(player)
	var open_side: Vector3 = hide.to_global(Vector3(0, 0, 2.0))
	player.global_position = open_side + Vector3(0, 0.2, 0)
	await frames(3)
	player.crouching = true
	var exposed: float = gull.brain.noise_of(player)
	check(covered < exposed * 0.5, "crouched behind the screen is much quieter (%.3f vs %.3f)" % [covered, exposed])
	check(standing > covered * 2.0, "standing up gives you away (%.3f)" % standing)
	player.global_position = behind + Vector3(0, 0.2, 0)
	await frames(3)
	var hurt = wild("herring_gull", hide.to_global(Vector3(1.5, 0, 6.0)), false)
	await frames(3)
	player.crouching = true
	check(absf(hurt.brain.noise_of(player) - exposed) < 0.05, "a hurt animal isn't fooled")
	hurt.queue_free()
	player.crouching = false
	# The forager: a calm gull is sent to the scraps.
	player.global_position = hide.to_global(Vector3(0, 0, -25.0)) + Vector3(0, 2, 0)
	gull.global_position = hide.to_global(Vector3(6.0, 0, 9.0))
	gull.global_position.y = ground_y(gull.global_position.x, gull.global_position.z)
	gull.found_position = gull.global_position
	gull.brain.settle(0.0)
	gull.brain.calm_timer = 0.0
	hide._send_forager()
	var target: Vector3 = hide.forage_point()
	var start_d: float = Vector2(gull.global_position.x - target.x, gull.global_position.z - target.z).length()
	await frames(300)
	var end_d: float = Vector2(gull.global_position.x - target.x, gull.global_position.z - target.z).length()
	check(end_d < start_d - 1.5, "a calm gull walks to the scraps (%.1f -> %.1f m)" % [start_d, end_d])
	finish()


func finish() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(root.get_node("SaveGame").save_path))
	print("TOTAL FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
