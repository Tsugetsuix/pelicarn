extends SceneTree
# Screenshots of ship upgrades and progression: Nell's scaffolding, the sea
# upgrades on the ship, the workshop cards, Full steam with the lantern beam,
# and a Mistbank that is open but not crossed yet. Needs a display:
#   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --resolution 1280x720 --script res://tests/screenshot_upgrades.gd
# Saves /tmp/shots/up_*.png. Extra args after --: shot names to take only those.
var scene; var ship; var cam; var Pr; var only := []

func _initialize():
	root.get_node("Wildlife").enabled = false
	root.get_node("Tutorial").skip() if root.get_node("Tutorial").has_method("skip") else null
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	only = Array(OS.get_cmdline_user_args())
	go.call_deferred()

func frames(n):
	for i in n: await process_frame

func want(n: String) -> bool:
	return only.is_empty() or only.has(n)

func shot(n: String):
	await frames(10)
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	root.get_viewport().get_texture().get_image().save_png("/tmp/shots/%s.png" % n)
	print("saved /tmp/shots/%s.png" % n)

func view(from: Vector3, at: Vector3):
	cam.global_position = ship.to_global(from)
	cam.look_at(ship.to_global(at), Vector3.UP)
	cam.make_current()

func go():
	Pr = root.get_node("Progress")
	var clock = root.get_node("GameClock")
	clock.skip_to_hour(17.0)
	await frames(10)
	ship = scene.get_node("Pelicarn")
	var player = scene.get_node("Player")
	player.global_position = ship.to_global(Vector3(-3, 8.4, 20))
	cam = Camera3D.new()
	cam.fov = 55.0
	cam.far = 4000.0
	scene.add_child(cam)
	Pr.reset()
	Pr.supplies = 14
	Pr.reputation = 7
	Pr.changed.emit()
	await frames(5)

	# 1. Evening, the second pen on order: Nell's scaffolding on deck.
	Pr.order_upgrade("enclosure_2")
	clock.skip_to_hour(20.5)
	await frames(5)
	if want("up_scaffold"):
		view(Vector3(-9, 14, 4), Vector3(0, 9, 15))
		await shot("up_scaffold")

	# 2. The workshop cards with an order in.
	if want("up_workshop"):
		Pr.build("galley")
		Pr.changed.emit()
		var hud = scene.get_node("HUD")
		player.camera.make_current()
		hud._open_workshop()
		await shot("up_workshop")
		hud._close_workshop()

	# 3. All the sea upgrades on the ship.
	Pr.finish_order()
	Pr.reputation = 20
	Pr.supplies = 60
	for id in ["fog_lantern", "steam_boiler", "brass_plating", "storm_sails", "crows_nest"]:
		Pr.build(id)
	clock.skip_to_hour(16.0)
	await frames(10)
	if want("up_parts_side"):
		view(Vector3(-95, 20, 10), Vector3(0, 16, 14))
		await shot("up_parts_side")
	if want("up_parts_back"):
		view(Vector3(-40, 22, 95), Vector3(0, 10, 40))
		await shot("up_parts_back")
	if want("up_bag"):
		view(Vector3(-62, 36, 30), Vector3(0, 28, 14))
		await shot("up_bag")
		var fin = ship.get_node("ShipParts/StormRig/SailL")
		print("fin global ", fin.global_position, " visible ", fin.is_visible_in_tree(), " env ", ship.get_node("Model/Pelicarn/Envelope/Envelope_mesh").scale)
	if want("up_boiler"):
		view(Vector3(-22, 12, 58), Vector3(-9, 6, 46))
		await shot("up_boiler")

	# 4. Flying at Full steam at dusk, lantern beam on.
	var flight = ship.get_node("Flight")
	var helm = ship.get_node("HelmControl")
	clock.skip_to_hour(19.6)
	player.global_position = ship.to_global(Vector3(5, 8.4, -1.5))
	await frames(5)
	flight.take_helm(player)
	await frames(5)
	helm.test_controls(4, 0.0, 0.0)
	for i in 300: await physics_frame
	if want("up_full_steam"):
		await shot("up_full_steam")
	if want("up_beam"):
		view(Vector3(-40, 22, -70), Vector3(0, 10, -60))
		await shot("up_beam")
	quit()
