extends SceneTree
# Screenshots of the steam umbrella-glider, an updraft and the winch line.
#   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --resolution 1280x720 --script res://tests/screenshot_glide.gd
# Saves /tmp/shots/glide_*.png.
var scene; var player; var ship
func _initialize():
	root.get_node("Wildlife").set("enabled", false)
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	go.call_deferred()

func shot(name: String):
	await RenderingServer.frame_post_draw
	var img = root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	img.save_png("/tmp/shots/%s.png" % name)
	print("saved /tmp/shots/%s.png" % name)

func cam(yaw_deg: float, pitch_deg: float):
	player.get_node("CameraPivot").global_rotation = Vector3(deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), 0)

func go():
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn")
	root.get_node("GameClock").skip_to_hour(10.0)
	for i in 10: await physics_frame
	# 1. Gliding off the ship towards the island, banking a little.
	player.global_position = ship.to_global(Vector3(-16, 14, 6))
	cam(30, -12)
	Input.action_press("jump")
	for i in 3: await physics_frame
	Input.action_release("jump")
	Input.action_press("jump")
	Input.action_press("move_forward")
	for i in 50:
		await physics_frame
		cam(30 + i * 0.6, -12)
	await shot("glide_umbrella")
	# 2. Riding the dock updraft, seen from the deck.
	var dock = scene.get_node("Updrafts/Updraft_puffin_isle_dock")
	player.global_position = dock.global_position + Vector3(0, 6, 0)
	player.velocity = Vector3.ZERO
	for i in 60:
		await physics_frame
		cam(60 + i * 2.0, -18)
	player.get_node("CameraPivot/SpringArm3D").spring_length = 9.0
	for i in 10: await physics_frame
	await shot("glide_updraft")
	player.get_node("CameraPivot/SpringArm3D").spring_length = player.third_person_distance
	Input.action_release("move_forward")
	Input.action_release("jump")
	# 3. The winch line down the port side, from the water by the hook.
	var line = ship.get_node("WinchLine")
	var end: Vector3 = line.end_position()
	var out: Vector3 = line.outward()
	player.global_position = Vector3(end.x, -1.0, end.z) + out * 2.0 + Vector3(0, 0, 3)
	player.velocity = Vector3.ZERO
	for i in 60: await physics_frame
	cam(rad_to_deg(atan2(out.x, out.z)) + 20, 22)
	for i in 10: await physics_frame
	await shot("glide_winch")
	# 4. Halfway up the line.
	line.ride(player, true)
	for i in 70: await physics_frame
	cam(rad_to_deg(atan2(out.x, out.z)) + 35, 10)
	for i in 3: await physics_frame
	await shot("glide_winch_ride")
	quit()
