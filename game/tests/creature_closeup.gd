extends SceneTree
# Close-up of a creature in the real game world (needs a display, e.g. xvfb-run):
#   godot --path . --resolution 960x540 --script res://tests/creature_closeup.gd -- <species> <hour> <name> [yaw_deg] [dist]
# Saves /tmp/shots/<name>.png. Uses whatever save exists; delete it first for a fresh state.
var args
func _initialize():
	args = OS.get_cmdline_user_args()
	var scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	go.call_deferred(scene)
func go(scene):
	root.get_node("GameClock").skip_to_hour(float(args[1]))
	for i in 5: await process_frame
	var c: Node3D = null
	for n in get_nodes_in_group("creature"):
		if n.species_id == args[0]:
			c = n
	var yaw := deg_to_rad(float(args[3]) if args.size() > 3 else 30.0)
	var dist := float(args[4]) if args.size() > 4 else 1.6
	scene.get_node("Player").visible = false
	var cam := Camera3D.new()
	cam.fov = 45
	scene.add_child(cam)
	var target: Vector3 = c.global_position + Vector3(0, 0.35, 0)
	var fwd: Vector3 = -c.global_transform.basis.z  # where the creature faces
	var off: Vector3 = fwd.rotated(Vector3.UP, yaw) * dist + Vector3(0, dist * 0.45, 0)
	cam.look_at_from_position(target + off, target)
	cam.make_current()
	for i in 40: await process_frame
	var img = root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	img.save_png("/tmp/shots/%s.png" % args[2])
	quit()
