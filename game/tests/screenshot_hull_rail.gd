extends SceneTree
# Round 7 (video 2:10-2:18 and 4:22-4:23): the starboard rail by the paint
# locker and the shut chest doors in flight. Needs a display:
#   VK_ICD_FILENAMES=... xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/screenshot_hull_rail.gd -- <dir> [doors]
# ("doors" makes only the two door shots.)
# Writes <dir>/hull_rail_out.png (on the crates by the locker, looking out and
# down over the rail), hull_rail_low.png (at the rail, camera swung outboard
# and low), hull_rail_hop.png (a player who jumps outward from the crates),
# doors_shut.png (in the head room facing the shut doors, prompt and message),
# doors_back.png (back to the shut doors) and locker_side.png (beside the
# locker: no prompt).
var scene: Node
var player: CharacterBody3D
var ship: Node3D
var dir := "/tmp/shots"
var doors_only := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		dir = args[0].trim_suffix("/")
	doors_only = "doors" in args
	root.get_node("SaveGame").save_path = "user://shot_hull_%d.json" % OS.get_process_id()
	root.get_node("Wildlife").set("enabled", false)
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	go.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(shot_name: String, wait := 40) -> void:
	await frames(wait)
	var img := root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png("%s/%s.png" % [dir, shot_name])
	print("wrote ", shot_name, " player ", ship.to_local(player.global_position).snapped(Vector3.ONE * 0.05),
		" camera ", ship.to_local(player.get("camera").global_position).snapped(Vector3.ONE * 0.05), " prompt '", player.get("_prompt"), "'")


## Puts the player at ship-local `at` with the camera looking along ship-local
## `look` (yaw) and pitched by `pitch_deg` (negative = looking down).
func face(at: Vector3, look: Vector3, pitch_deg: float) -> void:
	player.global_position = ship.to_global(at)
	player.velocity = Vector3.ZERO
	var d := ship.global_basis * look
	player.get_node("CameraPivot").global_rotation = Vector3(deg_to_rad(pitch_deg), atan2(-d.x, -d.z), 0)
	var vis := player.get_node("Visual") as Node3D
	vis.global_rotation = Vector3(0, atan2(-d.x, -d.z), 0)


func go() -> void:
	player = scene.get_node("Player")
	ship = scene.get_node("Pelicarn")
	root.get_node("GameClock").skip_to_hour(17.5)
	var t := root.get_node_or_null("Tutorial")
	if t and t.has_method("skip"):
		t.skip()
	await frames(20)
	if not doors_only:
		await rail_shots()
	await door_shots()
	quit()


func rail_shots() -> void:
	# On the crates beside the paint locker, looking out and down over the rail.
	face(Vector3(7.0, 9.3, 8.3), Vector3(1, 0, 0.15), -38.0)
	await shot("hull_rail_out")
	# At the rail aft of the locker, facing the deck: the camera swings outboard and low.
	face(Vector3(7.2, 8.3, 12.6), Vector3(-1, 0, 0.3), 22.0)
	await shot("hull_rail_low")
	# Sprint-jump outward from the crates (the video's way over the side).
	face(Vector3(7.0, 9.3, 8.6), Vector3(1, 0, 0), -10.0)
	await frames(10)
	Input.action_press("move_forward")
	Input.action_press("sprint")
	Input.action_press("jump")
	await frames(6)
	Input.action_release("jump")
	await frames(30)
	for a in ["move_forward", "sprint"]:
		Input.action_release(a)
	await shot("hull_rail_hop", 10)
	# Beside the paint locker (its side, by the rail): no prompt.
	face(Vector3(6.6, 8.3, 12.75), Vector3(0.2, 0, -1), -12.0)
	await shot("locker_side")


func door_shots() -> void:
	# In flight: the chest doors shut. Face them from inside the head room.
	ship.traveling = true
	await frames(240)
	face(Vector3(1.2, 8.3, -18.6), Vector3(0, 0, -1), -6.0)
	await frames(30)
	var focused: Variant = player.get("_focused")
	if focused is Node and (focused as Node).has_method("interact"):
		(focused as Node).call("interact", player)
	await shot("doors_shut", 30)
	# Back to the shut doors: the camera stays out of the gap.
	face(Vector3(-1.0, 8.3, -19.4), Vector3(0, 0, 1), 8.0)
	await shot("doors_back")
