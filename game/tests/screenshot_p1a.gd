extends SceneTree
# Screenshots of the fair-opening UI (push 1 part A; needs a display, e.g. xvfb-run).
# From the game folder:
#   xvfb-run -a godot --path . --resolution 1600x900 --script res://tests/screenshot_p1a.gd
# Writes /tmp/shots/p1a_pantry.png (known food first), p1a_pantry_browse.png
# (every food, the known one first), p1a_pump.png (known water), p1a_notebook.png
# (opens on the patient) and p1a_loading.png (the loading picture with a tip).
var scene; var player; var ship; var hud


func _initialize():
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://pelicarn_save.json"))
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	go.call_deferred()


func frames(n):
	for i in n: await process_frame


func shot(name: String):
	await frames(30)
	var img = root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	img.save_png("/tmp/shots/%s.png" % name)
	print("wrote /tmp/shots/%s.png" % name)


func go():
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn"); hud = scene.get_node("HUD")
	# The loading picture.
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	var loading = load("res://scripts/ui/loading_screen.gd").new()
	layer.add_child(loading)
	await shot("p1a_loading")
	layer.queue_free()
	root.get_node("GameClock").skip_to_hour(11.0)
	await frames(10)
	var tut = root.get_node_or_null("Tutorial")
	if tut and tut.has_method("skip"):
		tut.skip()
	var c = null
	for n in get_nodes_in_group("creature"):
		if n.species_id == "puffin":
			c = n
	var enc = ship.get_node("EnclosureA")
	var archive = root.get_node("Archive")
	archive.discover("puffin")
	c.brain.settle()
	player.pick_up(c)
	await frames(3)
	player.global_position = enc.global_position + Vector3(0.5, 0.3, 1.0)
	await frames(4)
	player.drop()
	await frames(10)
	player.global_position = enc.get_node("FoodCrate").global_position + Vector3(0, 0.3, -1.6)
	await frames(4)
	# Pantry crate: the known food first.
	hud.open_options(enc.get_node("FoodCrate"), "pick")
	await shot("p1a_pantry")
	hud.open_options(enc.get_node("FoodCrate"), "pick", true)
	await shot("p1a_pantry_browse")
	hud.close_options()
	# The pump, once the puffin's bath is known.
	for n in load("res://scripts/data/species_db.gd").need_ids("puffin"):
		archive.confirm("puffin", n)
	hud.open_options(ship.get_node("Pump"), "pick")
	await shot("p1a_pump")
	hud.close_options()
	# The notebook opens on the patient (even after reading another page).
	for id in ["herring_gull", "kittiwake", "eider"]:
		archive.discover(id)
	hud._archive_panel._selected = "herring_gull"
	hud._toggle_archive()
	await shot("p1a_notebook")
	hud._toggle_archive()
	quit()
