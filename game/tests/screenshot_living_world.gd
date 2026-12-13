extends SceneTree
# Screenshots of nights, the lantern, crew cabins, sky happenings and a friend.
#   xvfb-run -a godot --path . --resolution 1280x720 --script res://tests/screenshot_living_world.gd
# Saves /tmp/shots/lw_*.png.
var scene; var player; var ship; var clock; var hap; var keep

func _initialize():
	root.get_node("SaveGame").save_path = "user://lw_shots_%d.json" % OS.get_process_id()
	root.get_node("Wildlife").set("enabled", false)
	root.get_node("Tutorial").skip()
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	go.call_deferred()

func frames(n):
	for i in n: await process_frame

func shot(name: String):
	var img = root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	img.save_png("/tmp/shots/lw_%s.png" % name)
	print("saved lw_", name)

func view(pos: Vector3, yaw: float, pitch: float):
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.get_node("CameraPivot").global_rotation = Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0)
	player.get_node("Visual").global_rotation = Vector3(0, deg_to_rad(yaw), 0)

func set_time(h: float, night: String, event := ""):
	hap.today = {"day": clock.day, "night": night, "event": event, "sighting": {}, "prev_event": ""}
	hap.last_night = night
	clock.time_of_day = h
	scene.set("_night_cloud", 1.0 if night == "cloudy" else 0.0)

func go():
	player = scene.get_node("Player")
	ship = scene.get_node("Pelicarn")
	clock = root.get_node("GameClock")
	hap = root.get_node("Happenings")
	keep = root.get_node("Keepsakes")
	clock.paused = true
	await frames(10)
	# Nights on the beach, looking along the shore.
	for n in [["moonlit", false], ["cloudy", false], ["cloudy", true]]:
		set_time(23.0, n[0])
		player.lantern_on = n[1]
		view(Vector3(-10, 2.0, 18), 200, -12)
		await frames(60)
		await shot("night_%s%s" % [n[0], "_lantern" if n[1] else ""])
	player.lantern_on = false
	# Cabins with some keepsakes and touches.
	var me: String = keep.name_of(player)
	keep.assign_cabins()
	var spot := Vector3(10, 1.5, -5)
	for sp in ["puffin", "hedgehog", "grey_seal", "tawny_owl", "golden_eagle", "hermit_crab"]:
		keep.on_release(sp, spot, player, "puffin_isle")
	var i: int = keep.cabin_of(me)
	keep.cabins[i].blanket = 3
	keep.cabins[i].pennant = 4
	keep.cabins[i].rug = 1
	keep.cabins[i].plant = 2
	keep.cabins[(i + 1) % 4].owner = "Mara"
	keep.cabins[(i + 1) % 4].blanket = 1
	keep.cabins[(i + 1) % 4].plant = 1
	keep.changed.emit()
	set_time(11.0, "moonlit")
	var cab: Node3D = ship.get_node("CrewCabins/Cabin%d" % i)
	var front: Vector3 = cab.to_global(Vector3(0, 0.3, -3.2))
	var yaw := rad_to_deg(cab.global_rotation.y) + 180.0
	view(front, yaw, -8)
	await frames(60)
	await shot("cabin_day")
	view(ship.to_global(Vector3(0, 8.4, 31.0)), 180, -10)
	await frames(40)
	await shot("cabins_deck")
	set_time(22.0, "cloudy")
	view(front, yaw, -8)
	await frames(60)
	await shot("cabin_night")
	# Sky happenings.
	set_time(15.0, "moonlit", "rainbow")
	view(Vector3(0, 2.0, 30), -30, 10)
	await frames(200)
	await shot("rainbow")
	set_time(23.0, "moonlit", "aurora")
	view(Vector3(0, 2.0, 30), 0, 16)
	await frames(260)
	await shot("aurora")
	set_time(23.5, "moonlit", "meteors")
	view(Vector3(0, 2.0, 30), 160, 25)
	await frames(260)
	await shot("meteors")
	# A friend coming to say hello.
	set_time(10.0, "moonlit")
	keep.friends = [keep.friends[0]]
	var made: Array = root.get_node("Wildlife").spawn_friends(scene, "puffin_isle", 0.0)
	view(Vector3(10, 1.8, 2), 180, -14)
	if made.size() > 0:
		made[0].global_position = Vector3(10, 1.6, -6)
	for k in 400:
		await process_frame
		if made.size() > 0 and made[0].brain.state == made[0].brain.S.FOLLOW:
			break
	await frames(8)
	await shot("friend_hello")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(root.get_node("SaveGame").save_path))
	quit()
