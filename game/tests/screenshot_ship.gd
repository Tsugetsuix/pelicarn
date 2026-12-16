extends SceneTree
# Screenshots of the Pelicarn itself (the concept A ship) from fixed cameras.
# Needs a display, e.g. from the game folder:
#   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --resolution 1600x900 --script res://tests/screenshot_ship.gd
# Saves /tmp/shots/ship_*.png. Cameras are given in ship space (Godot units).
# Extra args after --: view names to take only those; "stowed" shows the ship as
# in flight (gangway in, doors shut), saved as ship_<view>_stowed.png; "night"
# sets the clock to 21:30 (lit lanterns, string bulbs), saved as <view>_night.png.
var scene; var ship

const VIEWS := {
	"ship_three": [Vector3(-70, 34, -62), Vector3(0, 14, 6)],
	"ship_side": [Vector3(-110, 18, 14), Vector3(0, 16, 14)],
	"ship_front": [Vector3(-26, 16, -58), Vector3(0, 16, -22)],
	"ship_back": [Vector3(48, 30, 100), Vector3(0, 14, 10)],
	"ship_deck": [Vector3(3, 13, 34), Vector3(0, 14, -12)],
	"ship_ramp": [Vector3(-4, 4.5, -46), Vector3(0, 12, -14)],
	"ship_headroom": [Vector3(3.5, 11, -9.5), Vector3(-1, 10.5, -19)],
	"ship_head": [Vector3(-16, 26, -40), Vector3(0, 23, -22)],
	# Round 6: rope ladders down both sides, pantry crate by the pen gate.
	"ship_ladder_port": [Vector3(-30, 5, -12), Vector3(-9, 5, 2)],
	"ship_ladder_star": [Vector3(26, 3, 14), Vector3(9, 5, 2)],
	# Deck dressing: the concept picture view (aft towards the pens) and a cabin door close up.
	"deck_concept": [Vector3(-3.4, 10.0, 1.0), Vector3(1.5, 9.3, 28)],
	"deck_cabins": [Vector3(1.2, 9.9, 37.2), Vector3(6.6, 9.9, 40.2)],
	"ship_pen_gate": [Vector3(3, 11.5, 1), Vector3(-1.5, 8.5, 10)],
}

func _initialize():
	root.get_node("Wildlife").enabled = false
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	go.call_deferred()

func frames(n):
	for i in n: await process_frame

func go():
	root.get_node("GameClock").skip_to_hour(16.5)
	await frames(10)
	ship = scene.get_node("Pelicarn")
	var player = scene.get_node("Player")
	player.global_position = ship.to_global(Vector3(-3, 8.4, 20))
	var cam := Camera3D.new()
	cam.fov = 55.0
	cam.far = 4000.0
	scene.add_child(cam)
	cam.make_current()
	var only := []
	var suffix := ""
	for a in OS.get_cmdline_user_args():
		if a == "stowed":
			suffix = "_stowed"
			var g = ship.get_node_or_null("Gangway")
			if g:
				ship.traveling = true
				g.deployed = 0.0
				g._apply()
		elif a == "night":
			suffix += "_night"
			root.get_node("GameClock").skip_to_hour(21.5)
			await frames(40)
		else:
			only.append(a)
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	for name in VIEWS:
		if not only.is_empty() and not only.has(name):
			continue
		var v: Array = VIEWS[name]
		cam.global_position = ship.to_global(v[0])
		cam.look_at(ship.to_global(v[1]), Vector3.UP)
		cam.make_current()
		await frames(8)
		var img = root.get_viewport().get_texture().get_image()
		img.save_png("/tmp/shots/%s%s.png" % [name, suffix])
		print("saved /tmp/shots/%s%s.png" % [name, suffix])
	quit()
