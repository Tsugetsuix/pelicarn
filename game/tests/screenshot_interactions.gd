extends SceneTree
# Screenshots of interaction feedback (needs a display, e.g. xvfb-run). From the game folder:
#   godot --path . --resolution 1280x720 --script res://tests/screenshot_interactions.gd -- prefix
# Saves /tmp/shots/<prefix>_focus.png, _carry.png, _blocked.png and _station.png.
var scene; var player; var prefix := "ti"

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		prefix = args[0]
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player")
	go.call_deferred()

func frames(n):
	for i in n: await process_frame

func shot(name: String, wait := 30):
	await frames(wait)
	var img = root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	img.save_png("/tmp/shots/%s_%s.png" % [prefix, name])
	print("saved ", name, " prompt=", player._prompt)

func place(pos: Vector3, face_y: float, cam_yaw_deg: float, cam_pitch_deg: float):
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.get_node("Visual").global_rotation = Vector3(0, face_y, 0)
	player.get_node("CameraPivot").global_rotation = Vector3(deg_to_rad(cam_pitch_deg), deg_to_rad(cam_yaw_deg), 0)
	await frames(8)

func go():
	root.get_node("GameClock").skip_to_hour(11.0)
	await frames(5)
	var c = null
	for n in get_nodes_in_group("creature"):
		if n.species_id == "puffin":
			c = n
	# Focus: the puffin glows; camera looks from the side.
	await place(c.global_position + Vector3(1.4, 0.3, 0), PI / 2, 0.0, -28.0)
	await shot("focus")
	# Carry: puffin in hands, marker on the sand.
	var e := InputEventAction.new(); e.action = "interact"; e.pressed = true
	Input.parse_input_event(e)
	await frames(3)
	var e2 := InputEventAction.new(); e2.action = "interact"; e2.pressed = false
	Input.parse_input_event(e2)
	await place(player.global_position, PI / 2, 0.0, -32.0)
	await shot("carry")
	# Blocked: a wall right in front.
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new(); box.size = Vector3(3, 2.5, 0.2)
	cs.shape = box; wall.add_child(cs)
	var mesh := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = box.size; mesh.mesh = bm
	wall.add_child(mesh)
	scene.add_child(wall)
	wall.rotation.y = PI / 2
	wall.global_position = player.global_position + Vector3(-0.85, 1.0, 0)
	await shot("blocked")
	wall.queue_free()
	await frames(3)
	player.drop()
	# Station: focus the nook spot and change a setting.
	var enc = scene.get_node("Pelicarn/EnclosureA")
	var nook = enc.get_node("NookSpot")
	await place(nook.global_position + Vector3(1.3, 0.3, 0), PI / 2, 20.0, -40.0)
	await frames(25)
	enc.set_option("nook", "burrow")
	await shot("station", 5)
	quit()
