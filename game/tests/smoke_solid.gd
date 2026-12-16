extends SceneTree
# Checks that prop models placed in scenes are solid (Solidify autoload).
#   godot --headless --path . --script res://tests/smoke_solid.gd
var failures := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func _initialize() -> void:
	var saves: Node = root.get_node("SaveGame")
	saves.save_path = "user://solid_test_%d.json" % OS.get_process_id()
	var scene: Node = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	run.call_deferred(scene)

func props(n: Node, out: Array) -> void:
	if n is Node3D and n.scene_file_path.begins_with("res://assets/props/"):
		out.append(n)
	for c in n.get_children():
		props(c, out)

func run(scene: Node) -> void:
	for i in 20: await physics_frame
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/props/collision.json"))
	var all: Array = []
	props(scene, all)
	var solid := 0
	var should := 0
	var missing: Dictionary = {}
	for p in all:
		var prop_name: String = p.scene_file_path.get_file().get_basename()
		var shape: String = (table.get(prop_name, {"shape": "convex"}) as Dictionary).get("shape", "none")
		var wrapped := false
		var up: Node = p.get_parent()
		while up:
			if up is CollisionObject3D or up.scene_file_path.begins_with("res://scenes/art/small/"):
				wrapped = true
			up = up.get_parent()
		if shape == "none" or wrapped:
			continue
		should += 1
		if p.has_node("Solid"):
			solid += 1
		else:
			missing[prop_name] = true
	print("   props in scenes: ", all.size(), ", should be solid: ", should, ", solid: ", solid, " missing: ", missing.keys())
	check(should > 50 and solid == should, "every solid prop placed in a scene has a collider")
	# Walk into the big rock on Puffin Isle and get stopped by it.
	var player: CharacterBody3D = scene.get_node("Player")
	var rock: Node3D = scene.get_node("Island/Rock1Model")
	var start := rock.global_position + Vector3(0, 0, 7)
	start.y = 2.2
	player.global_position = start
	player.velocity = Vector3.ZERO
	player.get_node("CameraPivot").global_rotation = Vector3(0, 0, 0)
	for i in 10: await physics_frame
	Input.action_press("move_forward")
	for i in 150: await physics_frame
	Input.action_release("move_forward")
	var passed: float = rock.global_position.z - player.global_position.z
	print("   player z after walking at the rock: ", player.global_position.z, " rock z: ", rock.global_position.z)
	check(passed < -0.5, "the rock blocks the player")
	# A ray from above lands on a tree trunk on Bramble Isle.
	var bramble: Node = scene.find_child("BrambleIsle", true, false)
	var tree_node: Node3D = null
	var found: Array = []
	if bramble:
		props(bramble, found)
	for p in found:
		if (p.scene_file_path as String).get_file().begins_with("tree_"):
			tree_node = p
			break
	if tree_node:
		var space := player.get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(tree_node.global_position + Vector3(0, 30, 0), tree_node.global_position + Vector3(0, -5, 0))
		var hit := space.intersect_ray(q)
		var body: Node = hit.get("collider") if hit else null
		check(body != null, "a tree on Bramble Isle has a solid trunk (hit %s)" % [body])
		var solid_body: Node = tree_node.get_node_or_null("Solid")
		check(solid_body != null and solid_body.get_meta("surface", "") == "wood", "tree collider says wood for footsteps")
	else:
		check(false, "found a tree on Bramble Isle")
	await pen_glass(scene, player)
	print("FAILURES ", failures)
	quit()


## Round 5 video review: the greenhouse glass over each pen is solid, the
## doorway is open, and inside a pen the camera comes in close.
func pen_glass(scene: Node, player: CharacterBody3D) -> void:
	var pen: Node3D = scene.get_node("Pelicarn/EnclosureA")
	check(pen.has_node("GlassWalls"), "the pen has glass colliders")
	# Walk from the middle of the pen at the back glass (pen +z).
	var walk := func(from_local: Vector3, dir_local: Vector3, frames: int) -> Vector3:
		player.global_position = pen.to_global(from_local)
		player.velocity = Vector3.ZERO
		var d: Vector3 = pen.global_basis * dir_local
		player.get_node("CameraPivot").global_rotation = Vector3(0, atan2(-d.x, -d.z), 0)
		for i in 10: await physics_frame
		Input.action_press("move_forward")
		for i in frames: await physics_frame
		Input.action_release("move_forward")
		for i in 5: await physics_frame
		return pen.to_local(player.global_position)
	var back: Vector3 = await walk.call(Vector3(0, 0.3, 2.0), Vector3(0, 0, 1), 120)
	print("   pen-local z after walking at the back glass: ", back.z)
	check(back.z < 5.3, "the back glass stops the player")
	var side: Vector3 = await walk.call(Vector3(2.5, 0.3, 0), Vector3(1, 0, 0), 120)
	print("   pen-local x after walking at the side glass: ", side.x)
	check(side.x < 5.4, "the side glass stops the player")
	# Over the old low fence (where the player used to hop through): the
	# glass above it stops them too.
	var high: Vector3 = await walk.call(Vector3(0, 1.2, 4.6), Vector3(0, 0, 1), 60)
	print("   pen-local z after walking at the glass above the fence: ", high.z)
	check(high.z < 5.3, "the glass above the low fence stops the player")
	var high_side: Vector3 = await walk.call(Vector3(4.6, 1.2, 0), Vector3(1, 0, 0), 60)
	check(high_side.x < 5.4, "the side glass above the fence stops the player (x %.2f)" % high_side.x)
	# In through the doorway from the deck in front of it.
	var door: Vector3 = await walk.call(Vector3(0, 0.3, -8.0), Vector3(0, 0, 1), 140)
	print("   pen-local z after walking in through the doorway: ", door.z)
	check(door.z > -4.0, "the doorway lets the player in")
	# Nothing can be used through the glass (GlassCheck, used by focus and Net._in_reach).
	var dummy := Node3D.new()
	pen.add_child(dummy)
	dummy.position = Vector3(4.4, 0.2, 0.0)
	player.global_position = pen.to_global(Vector3(6.3, 0.3, 0.0))
	for i in 3: await physics_frame
	check(GlassCheck.blocks(player, dummy), "a thing behind the side glass can't be reached from outside")
	player.global_position = pen.to_global(Vector3(3.2, 0.3, 0.0))
	for i in 3: await physics_frame
	check(not GlassCheck.blocks(player, dummy), "the same thing can be reached from inside the pen")
	dummy.queue_free()
	player.global_position = pen.to_global(Vector3(0, 0.3, -3.0))
	for i in 3: await physics_frame
	# Inside, the camera comes in close (CameraFeel).
	for i in 60: await process_frame
	var extra: float = player.get("cam_distance_extra")
	print("   camera distance extra inside the pen: ", extra)
	check(extra < -1.0, "the camera comes in close inside a pen")
	# Round 8 (newcomer B4): against the side glass with the camera turned to
	# it, the camera must not collapse into the player's back (the glass is
	# ignored by the spring arm while the player is inside).
	var arm: SpringArm3D = player.get_node("CameraPivot/SpringArm3D")
	for spot: Vector3 in [Vector3(4.6, 0.3, 0.0), Vector3(0.0, 0.3, 4.4), Vector3(-4.6, 0.3, 2.0)]:
		player.global_position = pen.to_global(spot)
		var cam_back: Vector3 = pen.global_basis * Vector3(signf(spot.x) if absf(spot.x) > 4.0 else 0.0, 0.0, signf(spot.z) if absf(spot.x) <= 4.0 else 0.0)
		player.get_node("CameraPivot").global_rotation = Vector3(deg_to_rad(-12.0), atan2(cam_back.x, cam_back.z), 0.0)
		for i in 80: await process_frame
		print("   spring arm at ", spot, ": ", arm.get_hit_length())
		check(arm.get_hit_length() > 1.7, "camera keeps its distance against the pen glass at %s (%.2f m)" % [spot, arm.get_hit_length()])
	# Squeezed elsewhere (the hull's side), the camera rises and the model fades.
	check(player.CAM_MIN > 1.0 and player.CAM_HIDE_BELOW < player.CAM_MIN, "camera squeeze numbers are sane")
	# The head room's roof can't be stood on (the camera ended up inside the model there).
	var ship_node: Node3D = get_first_node_in_group("ship")
	var roof_ok := true
	for rx in [-5.0, -3.0, -1.0, 1.0, 3.0, 5.0]:
		for rz in [-18.0, -14.0, -10.0]:
			var from: Vector3 = ship_node.to_global(Vector3(rx, 30.0, rz))
			var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 40.0, 1)
			var hit := root.get_world_3d().direct_space_state.intersect_ray(q)
			if hit.is_empty() or (hit.normal as Vector3).y > 0.7:
				roof_ok = false
				print("   standable roof at ", rx, ",", rz, " normal ", hit.get("normal"))
	check(roof_ok, "the head room roof is too steep to stand on")
	player.global_position = pen.to_global(Vector3(0, 0.3, -3.0))
	player.get_node("CameraPivot").global_rotation = Vector3.ZERO
