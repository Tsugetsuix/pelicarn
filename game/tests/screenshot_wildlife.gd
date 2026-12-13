extends SceneTree
# Island wildlife in the real renderer (needs a display, e.g. xvfb-run):
#   godot --path . --resolution 1280x720 --script res://tests/screenshot_wildlife.gd
# Saves /tmp/shots/wl_*.png: the start view, the puffin colony (with the hurt
# one among them), Gullrock's bird stacks, and the field notebook.
var scene; var player
func _initialize():
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	go.call_deferred()

func frames(n):
	for i in n: await process_frame

func shot(name: String):
	var img = root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	img.save_png("/tmp/shots/%s.png" % name)
	print("saved /tmp/shots/%s.png" % name)

func look(from: Vector3, at: Vector3, pitch: float):
	player.global_position = from
	player.velocity = Vector3.ZERO
	var d := at - from
	var yaw := atan2(-d.x, -d.z)
	player.get_node("CameraPivot").global_rotation = Vector3(deg_to_rad(pitch), yaw, 0)
	player.get_node("Visual").global_rotation = Vector3(0, yaw, 0)

func centre(species: String) -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for c in get_nodes_in_group("wildlife"):
		if c.species_id == species:
			sum += c.global_position
			n += 1
	return sum / maxf(1, n)

func go():
	player = scene.get_node("Player")
	root.get_node("Tutorial").skip()
	root.get_node("GameClock").skip_to_hour(10.0)
	await create_timer(2.5).timeout
	# 1. Start view: eiders at the rock pools, the beach.
	look(Vector3(-6, 2.6, 30), Vector3(-16, 1.5, 22), -10.0)
	await create_timer(1.5).timeout
	shot("wl_start_view")
	# 2. The puffin colony on the slope; one of them is hurt.
	var at := centre("puffin")
	player.crouching = true
	look(at + Vector3(-2.5, 0.4, 7.0), at, -12.0)
	await create_timer(3.0).timeout
	shot("wl_puffin_colony")
	player.crouching = false
	# 3. Gullrock's zones.
	look(Vector3(-330 + 10, 3, 330 + 20), Vector3(-330 + 24, 1.5, 330 - 14), -8.0)
	await create_timer(3.0).timeout
	var b := centre("kittiwake")
	look(b + Vector3(-3.0, 1.0, 8.0), b, -10.0)
	await create_timer(2.5).timeout
	shot("wl_gullrock_stacks")
	var s := centre("grey_seal")
	look(s + Vector3(4.0, 1.0, 9.0), s, -10.0)
	await create_timer(2.5).timeout
	shot("wl_gullrock_seals")
	# 4. The field notebook.
	scene.get_node("HUD")._toggle_archive()
	await frames(10)
	shot("wl_notebook")
	quit()
