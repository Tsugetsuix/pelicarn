extends SceneTree
# Renders one screenshot (needs a display, e.g. xvfb-run). From the game folder:
#   godot --path . --resolution 1280x720 --script res://tests/screenshot.gd -- x y z yaw pitch hour name
# Saves /tmp/shots/<name>.png. Uses whatever save exists; delete it first for a fresh state.
# Usage: --script shot.gd -- x y z yaw pitch hour name
var args
func _initialize():
	args = OS.get_cmdline_user_args()
	var scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	go.call_deferred(scene)
func go(scene):
	var p = scene.get_node("Player")
	var clock = root.get_node("GameClock")
	clock.skip_to_hour(float(args[5]))
	for i in 5: await process_frame
	p.global_position = Vector3(float(args[0]), float(args[1]), float(args[2]))
	p.get_node("CameraPivot").global_rotation = Vector3(deg_to_rad(float(args[4])), deg_to_rad(float(args[3])), 0)
	for i in 40: await process_frame
	var img = root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	img.save_png("/tmp/shots/%s.png" % args[6])
	quit()
