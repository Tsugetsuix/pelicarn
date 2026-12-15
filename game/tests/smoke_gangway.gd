extends SceneTree
# Gangway and chest doors: docked = open and out; leaving a dock (autopilot or
# free flight) = gangway slides into the bow and the doors shut; docking again
# opens them. Run: godot --headless --path game --script res://tests/smoke_gangway.gd
var scene; var ship; var g
var failures := 0

func _initialize():
	root.get_node("Wildlife").enabled = false
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	go.call_deferred()

func check(ok: bool, what: String):
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func frames(n):
	for i in n: await process_frame

func run_for(seconds: float):
	var steps := int(seconds * 60.0)
	for i in steps:
		g._physics_process(1.0 / 60.0)

func go():
	await frames(10)
	ship = scene.get_node("Pelicarn")
	g = ship.get_node_or_null("Gangway")
	check(g != null, "ship has a Gangway node")
	if g == null:
		quit(1)
		return
	var ramp: CSGShape3D = ship.get_node("BeakRamp")
	var rest: Transform3D = ramp.transform
	var vis: Node3D = g._ramp_visual
	check(vis != null, "found the gangway model (RampFrame)")
	check(g._doors.size() == 2, "found both chest doors")
	check(g.is_docked() and is_equal_approx(g.deployed, 1.0), "docked at start: open")
	check(ramp.use_collision, "gangway walkable when docked")
	check(g._door_block.get_child(0).disabled, "doorway open when docked")
	var vis_docked: Vector3 = ship.to_local(vis.global_position)
	check(vis_docked.distance_to(ramp.position) < 0.6, "model sits on the collider (%.2f m)" % vis_docked.distance_to(ramp.position))

	# Leave on the autopilot.
	ship.traveling = true
	run_for(1.0)
	check(g.deployed < 1.0 and g.deployed > 0.0, "closing while leaving")
	check(not ramp.use_collision, "gangway not walkable while moving")
	run_for(g.SECONDS + 0.5)
	check(is_zero_approx(g.deployed), "fully stowed in flight")
	check(not vis.visible, "gangway model hidden inside the bow")
	check(not g._door_block.get_child(0).disabled, "doorway blocked in flight")
	var stow_pos: Vector3 = ramp.position
	check(stow_pos.z > -12.0 and stow_pos.y > 5.5 and stow_pos.y < 8.0,
		"stowed under the head room floor (%s)" % str(stow_pos))
	var dl: Node3D = g._doors[0][0]
	check(dl.transform.basis.is_equal_approx(g._doors[0][1].basis), "doors shut")
	# Round 7 (video 4:22-4:23): the shut doors say why and keep the camera out.
	var notice: Node = ship.get_node_or_null("ChestDoors/Notice1")
	var player: Node3D = scene.get_node("Player")
	check(notice != null and notice.is_in_group("interactable"), "a notice stands on the inside of the doors")
	if notice:
		check(notice.can_interact(player) and notice.get_prompt().contains("shut while flying"), "in flight: '%s'" % notice.get_prompt())
		var said: Array[String] = []
		var hear := func(t: String) -> void: said.append(t)
		root.get_node("Events").message.connect(hear)
		notice.interact(player)
		root.get_node("Events").message.disconnect(hear)
		check(said.size() == 1 and said[0].contains("dock") and said[0].contains("glide"), "E says how to get off: dock at the helm or glide off ('%s')" % (said[0] if said.size() else ""))
	var cam_slab: CollisionObject3D = ship.get_node_or_null("ChestDoorCameraKeepOut")
	check(cam_slab != null and cam_slab.collision_layer == CameraKeepOut.LAYER, "a camera-only slab keeps the camera off the shut doors")

	# Dock again. While the doors swing open the camera slab is still on.
	ship.traveling = false
	run_for(g.SECONDS * 0.25)
	check(cam_slab == null or cam_slab.collision_layer == CameraKeepOut.LAYER, "the camera slab stays on while the doors swing (%.2f open)" % g.doors_open())
	run_for(g.SECONDS * 0.75 + 0.5)
	check(is_equal_approx(g.deployed, 1.0), "open again after docking")
	check(ramp.transform.is_equal_approx(rest), "gangway back exactly where it was")
	check(ramp.use_collision and vis.visible, "walkable and visible again")
	check(not dl.transform.basis.is_equal_approx(g._doors[0][1].basis), "doors open")
	if notice:
		check(not notice.can_interact(player), "docked: no door notice")
	check(cam_slab == null or cam_slab.collision_layer == 0, "docked: the camera slab is off")

	# Free flight counts as not docked too.
	if ship.flight:
		ship.flight.free_flight = true
		run_for(g.SECONDS + 0.5)
		check(is_zero_approx(g.deployed), "stowed in free flight")
		ship.flight.free_flight = false
		run_for(g.SECONDS + 0.5)
		check(is_equal_approx(g.deployed, 1.0), "open after free flight ends")

	print("FAILURES %d" % failures)
	quit(1 if failures else 0)
