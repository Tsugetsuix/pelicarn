extends SceneTree
# Screenshots of the 3D atlas world map (needs xvfb-run). From the game folder:
#   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --resolution 1600x900 --script res://tests/screenshot_map.gd -- [dir]
# Shots: map_start (only Hearthwater open), map_hover (an island under the mouse),
# map_open (every sea open), map_zoom (zoomed in).
func _initialize():
	var scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	go.call_deferred(scene)

func shot(dir: String, name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(dir + "/" + name + ".png")
	print("shot ", name)

func go(scene):
	var args := OS.get_cmdline_user_args()
	var dir: String = args[0] if args.size() > 0 else "/tmp/shots"
	DirAccess.make_dir_recursive_absolute(dir)
	for i in 30: await process_frame
	var hud = scene.get_node("HUD")
	hud._open_map()
	for i in 60: await process_frame
	shot(dir, "map_start")
	var atlas = hud._map_chart
	var ship = scene.get_tree().get_first_node_in_group("ship")
	var a = ship.find_anchor("gullrock")
	if a:
		hud._show_island(a)
	for i in 30: await process_frame
	shot(dir, "map_hover")
	hud._close_map()
	var progress = root.get_node("Progress")
	for id in ["fog_lantern", "steam_boiler", "brass_plating", "storm_sails"]:
		if not progress.is_built(id):
			progress.built.append(id)
	hud._open_map()
	var b = ship.find_anchor("hollowwood")
	if b:
		hud._show_island(b)
	for i in 60: await process_frame
	shot(dir, "map_open")
	atlas._zoom_goal = 0.6
	atlas._pan = Vector3(-20, 0, -25)
	for i in 40: await process_frame
	shot(dir, "map_zoom")
	quit()
