extends SceneTree
# Screenshots of flying Pelicarn by hand (needs a display, e.g. xvfb-run). From the game folder:
#   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --resolution 1280x720 --script res://tests/screenshot_flight.gd
# Saves /tmp/shots/flight_*.png: the helm HUD and chase camera in a wind
# stream with salvage, the Mistbank barrier, and a crate being reeled in.
var scene; var ship; var flight; var helm; var sky; var player

func _initialize():
	root.get_node("Wildlife").enabled = false
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	go.call_deferred()

func frames(n):
	for i in n: await process_frame

func shot(name: String):
	await frames(4)
	var img = root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	img.save_png("/tmp/shots/%s.png" % name)
	print("saved /tmp/shots/%s.png" % name)

func put_ship(pos: Vector3, yaw: float):
	ship.global_transform = Transform3D(Basis.from_euler(Vector3(0, yaw, 0)), pos)
	flight._yaw = yaw
	flight.speed = 0.0
	flight.wind = Vector3.ZERO

func go():
	root.get_node("GameClock").skip_to_hour(10.0)
	await frames(10)
	ship = scene.get_node("Pelicarn"); player = scene.get_node("Player")
	flight = ship.get_node("Flight"); helm = ship.get_node("HelmControl"); sky = scene.get_node("Sky")
	player.global_position = ship.to_global(Vector3(5, 8.4, -1.5))
	await frames(5)
	flight.take_helm(player)
	await frames(5)
	flight.free_flight = true
	ship.current_anchor = null
	# 1. In the Puffin -> Gullrock wind stream, a salvage crate alongside.
	var s: Dictionary = load("res://scripts/data/sky_db.gd").STREAMS[0]
	var along: Vector3 = (s.to - s.from).normalized()
	var yaw := atan2(-along.x, -along.z)
	var side := along.cross(Vector3.UP).normalized()
	put_ship((s.from + s.to) * 0.5 - along * 120.0 + side * 45.0, yaw)
	helm.test_controls(1, 0.0, 0.0)
	await frames(60)
	sky._spawn_crate(ship.to_global(Vector3(-20, 10, -70)))
	helm._orbit = Vector2(-0.6, 0.05)
	helm._orbit_idle = -100.0
	await frames(40)
	await shot("flight_stream")
	# 2. The Mistbank around Bramble Isle, seen from the open sky.
	helm.test_controls(0, 0.0, 0.0)
	var bramble: Node3D = ship.find_anchor("bramble_isle")
	var centre: Vector3 = bramble.global_transform * Vector3(0, 0, -80)
	put_ship(Vector3(centre.x + 60, 55, centre.z + 420), 0.0)
	await frames(60)
	helm._orbit = Vector2(0.25, 0.0)
	await frames(40)
	await shot("flight_barrier")
	# 3. Reeling a crate in at the winch (seen from the deck).
	put_ship(Vector3(-50, 60, 420), 0.0)
	await frames(10)
	var crate = sky._spawn_crate(ship.to_global(Vector3(18, 10, 4)))
	helm.leave()
	await frames(10)
	player.global_position = ship.to_global(Vector3(3.5, 8.4, 9.5))
	player.get_node("CameraPivot").global_rotation = Vector3(deg_to_rad(-12), ship.global_rotation.y - PI / 2.0 - 0.5, 0)
	player.get_node("Visual").global_rotation = Vector3(0, ship.global_rotation.y - PI / 2.0, 0)
	await frames(20)
	ship.get_node("Winch").interact(player)
	var t0 := Time.get_ticks_msec()
	while crate.get_meta("reel_t", 0.0) < 0.45 and Time.get_ticks_msec() - t0 < 10000:
		await frames(1)
	await shot("flight_winch")
	quit()
