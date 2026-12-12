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
	print("FAILURES ", failures)
	quit()
