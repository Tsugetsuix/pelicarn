extends SceneTree
# Screenshot of the co-op panel (F8) while hosting (needs xvfb-run). From the game folder:
#   xvfb-run godot --path . --resolution 1280x720 --script res://tests/screenshot_coop.gd
func _initialize():
	var scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	go.call_deferred(scene)
func go(scene):
	for i in 10: await process_frame
	root.get_node("Net").host(24690)
	for i in 10: await process_frame
	var panel = scene.get_node("HUD/CoopPanel")
	panel._toggle()
	for i in 5: await process_frame
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	root.get_viewport().get_texture().get_image().save_png("/tmp/shots/coop_panel.png")
	quit()
