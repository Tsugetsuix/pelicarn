extends SceneTree
# MomentCamera (Phantom Camera addon): eases this machine's camera to a close
# shot of an animal and back to normal play, then removes itself.
#   godot --headless --path game --script res://tests/smoke_moment_camera.gd
# With a display, -- shots <dir> also writes moment_before/_in/_back.png.
var scene; var player; var fails := 0
var shots_dir := ""


func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 1 and a[0] == "shots":
		shots_dir = a[1]
	root.get_node("SaveGame").save_path = "user://smoke_moment_%d.json" % OS.get_process_id()
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	go.call_deferred()


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func frames(n: int):
	for i in n:
		await process_frame


func seconds(s: float):
	await create_timer(s).timeout


func shot(n: String):
	if shots_dir == "":
		return
	DirAccess.make_dir_recursive_absolute(shots_dir)
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shots_dir, n])


func go():
	player = scene.get_node("Player")
	root.get_node("GameClock").skip_to_hour(11.0)
	await frames(10)
	root.get_node("Tutorial").skip()
	var MC: GDScript = load("res://scripts/player/moment_camera.gd")
	var c = null
	for n in get_nodes_in_group("creature"):
		if n.species_id == "puffin":
			c = n
	check(c != null, "a puffin to look at")
	c.brain.settle()
	player.global_position = c.global_position + Vector3(0, 0.5, 3.0)
	player.velocity = Vector3.ZERO
	# Land and let the camera settle first, or "before" is taken mid-drop.
	await seconds(1.5)
	var cam: Camera3D = player.camera
	var before: Transform3D = cam.global_transform
	check(not MC.active(player), "no moment before")
	check(cam.find_children("*", "PhantomCameraHost", true, false).is_empty(), "no Phantom Camera host in normal play")
	await shot("moment_before")
	var off := Vector3(0.9, 0.55, 1.1)
	MC.show_on(player, c, off, 0.6)
	await frames(2)
	check(MC.active(player), "moment active")
	await seconds(1.2)
	var want: Vector3 = c.global_position + off
	check(cam.global_position.distance_to(want) < 0.4, "camera eased to the close shot (%.2f m off)" % cam.global_position.distance_to(want))
	var to_c: Vector3 = (c.global_position + Vector3(0, 0.15, 0) - cam.global_position).normalized()
	check((-cam.global_basis.z).dot(to_c) > 0.97, "camera looks at the animal")
	await shot("moment_in")
	MC.release(player, 0.6)
	await seconds(1.3)
	check(not MC.active(player), "moment removed after release")
	await frames(3)
	check(cam.find_children("*", "PhantomCameraHost", true, false).is_empty(), "host removed")
	check(player.get_node("CameraPivot/SpringArm3D").get_node_or_null("MomentGhost") == null, "ghost removed")
	check(cam.global_position.distance_to(before.origin) < 0.3, "camera back where normal play had it (%.2f m)" % cam.global_position.distance_to(before.origin))
	await shot("moment_back")
	# The spring arm still drives the camera afterwards.
	player.get_node("CameraPivot").rotate_y(0.6)
	await frames(10)
	check(cam.global_position.distance_to(before.origin) > 0.5, "spring arm moves the camera again")
	print("TOTAL FAILURES: ", fails)
	quit(1 if fails > 0 else 0)
