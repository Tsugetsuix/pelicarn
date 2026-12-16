extends SceneTree
# Round 8 camera fixes (newcomer B4/F5, explorer B4): the camera never ends up
# in the player's face against a pen wall, the port rail or the cabin row, and
# people standing behind the player don't fill the screen. Needs a display:
#   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --resolution 1600x900 --script res://tests/screenshot_camera_r8.gd -- <dir> [prefix] [night]
# Writes <dir>/<prefix>cam_<name>.png and prints the spring arm's length.
var scene; var player; var ship
var dir := "/tmp/shots"
var prefix := ""
var night := false
var only := []


func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		dir = args[0].trim_suffix("/")
	if args.size() > 1 and args[1] != "":
		prefix = args[1]
	night = args.size() > 2 and args[2] == "night"
	if args.size() > 3 and args[3] != "":
		only = Array(args[3].split(","))
	root.get_node("SaveGame").save_path = "user://shot_camr8_%d.json" % OS.get_process_id()
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	go.call_deferred()


func frames(n: int):
	for i in n: await process_frame


func shot(shot_name: String):
	if not only.is_empty() and not only.has(shot_name):
		return
	await frames(40)
	var img = root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png("%s/%scam_%s.png" % [dir, prefix, shot_name])
	print("wrote ", shot_name, " arm=", snappedf(player.get_node("CameraPivot/SpringArm3D").get_hit_length(), 0.01))


## Stands at `pos` with the camera behind the player towards `back` (flat dir).
func stand(pos: Vector3, back: Vector3, pitch_deg := -12.0):
	player.global_position = pos
	player.velocity = Vector3.ZERO
	var yaw := atan2(back.x, back.z)
	player.get_node("CameraPivot").global_rotation = Vector3(deg_to_rad(pitch_deg), yaw, 0)
	player.get_node("Visual").global_rotation = Vector3(0, yaw, 0)


func go():
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn")
	root.get_node("GameClock").skip_to_hour(21.5 if night else 11.0)
	await frames(10)
	var t = root.get_node_or_null("Tutorial")
	if t and t.has_method("skip"):
		t.skip()
	for c in root.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	var enc: Node3D = ship.get_node("EnclosureA")
	var deck_y: float = ship.to_local(enc.global_position).y + 0.3
	var side: Vector3 = ship.global_basis.x  # ship-local +x in world
	# 1. In the pen against the side glass, the camera towards the wall.
	stand(enc.to_global(Vector3(4.4, 0.3, 0.5)), enc.global_basis * Vector3(1, 0, 0))
	await shot("pen_wall")
	# 2. Same pen, back to the doorway glass (turned round, walking S).
	stand(enc.to_global(Vector3(0.0, 0.3, -4.6)), enc.global_basis * Vector3(0, 0, -1), -20.0)
	await shot("pen_door")
	# 3. Port deck rail (camera towards the rail) and 4. the other rail.
	stand(ship.to_global(Vector3(-7.4, deck_y, 22.0)), -side)
	await shot("rail_port")
	stand(ship.to_global(Vector3(7.4, deck_y, 22.0)), side)
	await shot("rail_starboard")
	# 5. The cabin row, camera towards the cabins.
	stand(ship.to_global(Vector3(-5.0, deck_y, 39.0)), -side)
	await shot("cabin_row")
	stand(ship.to_global(Vector3(5.0, deck_y, 39.0)), side)
	await shot("cabin_row_b")
	# 6. Someone standing right behind the player (Wren, a crew member).
	var who: Node3D = null
	for n in get_nodes_in_group("interactable"):
		if n is Node3D and n.get_script() and str(n.get_script().resource_path).begins_with("res://scripts/npc/") and n.is_inside_tree():
			who = n
			break
	if who:
		var spot: Vector3 = ship.to_global(Vector3(0.0, deck_y, 16.0))
		var back := Vector3(0.3, 0, 1.0).normalized()
		stand(spot, back, -8.0)
		who.global_position = spot + back * 1.5
		await shot("person_behind")
	print("done")
	quit()
