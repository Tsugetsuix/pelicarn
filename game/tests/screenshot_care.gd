extends SceneTree
# Screenshots of hands-on care (needs a display, e.g. xvfb-run). From the game folder:
#   godot --path . --resolution 1280x720 --script res://tests/screenshot_care.gd
# Writes /tmp/shots/hc_bubble.png (puffin in a pen, wrong food: "yuck" bubble),
# hc_places.png (pump, broom rack, care items on deck), hc_treat_<game>.png
# (the three treatment mini-games) and hc_table.png (the table near Wren).
var scene; var player; var ship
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

func view(pos: Vector3, yaw: float, pitch: float):
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.get_node("CameraPivot").global_rotation = Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0)

func run_tutorial_off():
	var t = root.get_node_or_null("Tutorial")
	if t and t.has_method("skip"):
		t.skip()

func go():
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn")
	var clock = root.get_node("GameClock")
	clock.skip_to_hour(11.0)
	await frames(10)
	run_tutorial_off()
	var c = null
	for n in get_nodes_in_group("creature"):
		if n.species_id == "puffin":
			c = n
	var enc = ship.get_node("EnclosureA")
	c.brain.settle()
	player.pick_up(c)
	await frames(3)
	player.global_position = enc.global_position + Vector3(0.5, 0.3, 1.0)
	player.get_node("Visual").global_rotation = Vector3.ZERO
	await frames(4)
	player.drop()
	await frames(4)
	enc.get_node("FoodCrate").pick_for(player, "food", "berries")
	enc.put_food(player.carried)
	enc.add_mess()
	await frames(20)
	c.care_mood._cycle_i = c.care_mood.issues.find("wrong_food")
	c.care_mood._cycle_t = 30.0
	player.set_first_person(true)
	view(c.global_position + Vector3(0.9, -0.2, 2.6), 18.0, -14.0)
	await shot("hc_bubble")
	player.set_first_person(false)
	# Care places on deck: the pump and broom rack between the pens, items lying about.
	var CareSource = load("res://scripts/care/care_source.gd")
	var pump = ship.get_node("Pump")
	player.global_position = pump.global_position + Vector3(-1.5, 0.3, 0)
	await frames(3)
	var b = CareSource.give(player, "bucket", "sea")
	player.drop()
	await frames(3)
	player.set_first_person(true)
	view(ship.to_global(Vector3(0.0, 8.3, 21.0)), -105.0, -20.0)
	await shot("hc_places")
	view(ship.to_global(Vector3(-1.0, 8.3, 38.0)), 160.0, -15.0)
	await shot("hc_store")
	player.set_first_person(false)
	# The table near Wren and the three mini-games.
	var table = ship.get_node("TreatTableHead")
	view(table.global_position + Vector3(2.2, 0.3, 3.0), 35.0, -18.0)
	await shot("hc_table")
	var UI = load("res://scripts/care/treatment_ui.gd")
	for g in ["bandage", "thorns", "medicine"]:
		var u = UI.new()
		u.game = g
		u.creature_name = "puffin"
		u.table = table
		root.add_child(u)
		await frames(5)
		if g == "bandage":
			for i in 7:
				u._bandage_key(i % 4)
		elif g == "thorns":
			u._pulled = 1
			u._pull = 0.5
			u._meter = 0.62
			u.set_hold(1)
		else:
			u._t = 1.0
		u._say("Nice and snug!" if g == "bandage" else "")
		await shot("hc_treat_" + g)
		u.close()
	quit()
