extends SceneTree
# Round 5 video review checks: the third-person camera inside a pen (it comes
# in close and stays inside the glass), the patient's need bubble at normal
# and very close range, and a pen seen from the deck. Needs a display:
#   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --resolution 1600x900 --script res://tests/screenshot_pen_view.gd -- /tmp/shots
# Writes <dir>/pen_inside.png, pen_inside_back.png, pen_bubble_close.png, pen_from_deck.png.
var scene; var player; var ship
var dir := "/tmp/shots"


func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		dir = args[0].trim_suffix("/")
	root.get_node("SaveGame").save_path = "user://shot_pen_%d.json" % OS.get_process_id()
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	go.call_deferred()


func frames(n: int):
	for i in n: await process_frame


func shot(shot_name: String):
	await frames(40)
	var img = root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png("%s/%s.png" % [dir, shot_name])
	print("wrote ", shot_name, " cam_extra=", player.get("cam_distance_extra"), " arm=", player.get_node("CameraPivot/SpringArm3D").get_hit_length())


func face(pos: Vector3, yaw_deg: float, pitch_deg: float):
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.get_node("CameraPivot").global_rotation = Vector3(deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), 0)


func go():
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn")
	root.get_node("GameClock").skip_to_hour(11.0)
	await frames(10)
	var t = root.get_node_or_null("Tutorial")
	if t and t.has_method("skip"):
		t.skip()
	var c = null
	for n in get_nodes_in_group("creature"):
		if n.species_id == "puffin":
			c = n
	var enc: Node3D = ship.get_node("EnclosureA")
	c.brain.settle()
	player.pick_up(c)
	await frames(3)
	player.global_position = enc.to_global(Vector3(0.5, 0.3, 1.0))
	await frames(4)
	player.drop()
	await frames(30)
	# Standing in the pen, looking towards the back glass: the camera behind
	# the player must stay inside the glass house.
	var yaw := rad_to_deg(enc.global_rotation.y)
	face(enc.to_global(Vector3(0, 0.3, -1.5)), yaw + 180.0, -14.0)
	await shot("pen_inside")
	# Looking towards the doorway from the back of the pen.
	face(enc.to_global(Vector3(-1.0, 0.3, 3.2)), yaw, -16.0)
	await shot("pen_inside_back")
	# Crouched right beside the patient: the bubble must stay small.
	face(c.global_position + enc.global_basis * Vector3(0.0, 0.0, -1.0), yaw + 180.0, -25.0)
	player.set("crouching", true)
	await shot("pen_bubble_close")
	player.set("crouching", false)
	# The pen from the deck in front of it.
	face(enc.to_global(Vector3(2.0, 0.3, -11.0)), yaw + 180.0, -10.0)
	await shot("pen_from_deck")
	quit()
