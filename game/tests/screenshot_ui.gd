extends SceneTree
# Screenshots of the workshop and world map panels (needs xvfb-run). From the game folder:
#   godot --path . --resolution 1280x720 --script res://tests/screenshot_ui.gd
func _initialize():
	var scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	go.call_deferred(scene)
func go(scene):
	for i in 10: await process_frame
	var hud = scene.get_node("HUD")
	hud._open_workshop()
	for i in 5: await process_frame
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	root.get_viewport().get_texture().get_image().save_png("/tmp/shots/workshop.png")
	hud._close_workshop()
	hud._open_map()
	for i in 5: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/shots/map_locked.png")
	quit()
