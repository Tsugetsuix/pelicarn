extends SceneTree
# Like screenshot.gd, but with every ship room and rescue tool already built.
#   godot --path . --resolution 1280x720 --script res://tests/screenshot_depth.gd -- x y z yaw pitch hour name
var args: PackedStringArray
func _initialize() -> void:
	args = OS.get_cmdline_user_args()
	setup.call_deferred()
func setup() -> void:
	var progress: Node = root.get_node("Progress")
	progress.reset()
	progress.reputation = 20
	for id in ["enclosure_2", "galley", "workshop", "enclosure_3", "sick_bay", "map_room", "binoculars", "carry_crate", "rescue_cart"]:
		if not progress.built.has(id):
			progress.built.append(id)
	var scene: Node = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	go.call_deferred(scene)
func go(scene: Node) -> void:
	var p: Node3D = scene.get_node("Player")
	root.get_node("GameClock").skip_to_hour(float(args[5]))
	for i in 5: await process_frame
	p.global_position = Vector3(float(args[0]), float(args[1]), float(args[2]))
	p.get_node("CameraPivot").global_rotation = Vector3(deg_to_rad(float(args[4])), deg_to_rad(float(args[3])), 0)
	for i in 40: await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	img.save_png("/tmp/shots/%s.png" % args[6])
	quit()
