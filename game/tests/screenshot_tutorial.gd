extends SceneTree
# Screenshots of the tutorial and HUD in a fresh game (needs a display, e.g. xvfb-run):
#   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --resolution 1600x900 --script res://tests/screenshot_tutorial.gd -- 1600
# Saves /tmp/shots/tut_<tag>_<name>.png. Uses its own empty save, so your save is untouched.
var scene; var player; var ship; var hud; var tag := "1600"


func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		tag = args[0]
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://shot_tutorial_%d.json" % OS.get_process_id()
	root.get_node("Tutorial").reset()
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn"); hud = scene.get_node("HUD")
	go.call_deferred()


func wait(s: float):
	await create_timer(s).timeout


func shot(name: String):
	await process_frame
	await process_frame
	var img = root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	img.save_png("/tmp/shots/tut_%s_%s.png" % [tag, name])
	print("shot ", name, " tutorial=", root.get_node("Tutorial").current_step().get("id", "-"), " cards=", hud._tutorial_cards.state(), " card at ", hud._tutorial_cards._step_card.position, " vis=", hud._tutorial_cards._step_card.visible, " top=", hud._tutorial_cards.cards_top)


func look(from: Vector3, yaw_deg: float, pitch_deg := -12.0):
	player.global_position = from
	player.velocity = Vector3.ZERO
	player.get_node("CameraPivot").global_rotation = Vector3(deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), 0)


func creature():
	for c in get_nodes_in_group("creature"):
		if c.species_id == "puffin":
			return c


func go():
	var tut = root.get_node("Tutorial")
	await wait(1.0)
	look(Vector3(-8, 2.5, 24), 180)
	await wait(5.0)
	await shot("01_start")
	# Walk a little and jump, as a player would.
	tut._moved = 20.0; tut._looked = 2.0; tut._jumped = true
	await wait(3.5)
	var c = creature()
	look(c.global_position + Vector3(4, 1.0, 9), 25)
	await wait(2.0)
	await shot("02_find_marker")
	look(c.global_position + Vector3(0.4, 1.0, 1.6), 0)
	player.get_node("Visual").global_rotation = Vector3(0, 0.0, 0)
	await wait(2.5)
	await shot("03_pickup_prompt")
	player._on_interact_pressed()
	await wait(2.5)
	look(Vector3(0, 8.4, 92), 180, -8)
	await wait(1.5)
	await shot("04_carry_to_wren")
	look(ship.get_node("Archivist").global_position + Vector3(-1.8, 0.2, 0), -90)
	player.get_node("Visual").global_rotation = Vector3(0, -PI / 2, 0)
	await wait(0.5)
	player._on_interact_pressed()
	await wait(0.6)
	await shot("05_dialogue_typing")
	await wait(2.5)
	await shot("06_dialogue")
	while root.get_node("Events").ui_open:
		hud._finish_typing(); hud._next_line()
	await wait(2.5)
	look(Vector3(-4, 8.4, 92), 200, -14)
	await wait(2.5)
	await shot("07_enclosure_tip")
	look(Vector3(0, 8.4, 108), 180)
	player.get_node("Visual").global_rotation = Vector3(0, 0, 0)
	await wait(0.3)
	player._on_interact_pressed()
	await wait(3.0)
	await shot("08_feed")
	var enc = ship.get_node("EnclosureA")
	hud.open_options(enc, "food")
	await wait(0.5)
	await shot("09_options")
	hud.close_options()
	enc.use_station("food")
	await wait(3.0)
	await shot("10_clues")
	hud.show_morning_summary()
	await wait(1.5)
	await shot("11_morning")
	hud._toggle_archive()
	await wait(0.5)
	await shot("12_archive")
	hud._toggle_archive()
	hud._open_workshop()
	await wait(0.5)
	await shot("13_workshop")
	hud._close_workshop()
	hud._open_map()
	await wait(0.5)
	await shot("14_map")
	hud._close_map()
	# Night, behind-you marker arrow.
	root.get_node("GameClock").skip_to_hour(21.0)
	look(Vector3(-10, 2.5, 20), 0, -10)
	await wait(3.0)
	await shot("15_night")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(root.get_node("SaveGame").save_path))
	quit()
