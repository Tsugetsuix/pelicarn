extends SceneTree
# Headless check of the steam umbrella-glider, updrafts and the winch line.
# From the game folder:
#   godot --headless --path . --script res://tests/smoke_glide.gd
# Puffin Isle: beach disc (top y 1.5, radius 45) at the origin; the ship is
# docked at (0, 0, 80) with its deck at y 8; the winch line hangs off the
# port side (-x) into the sea.
var scene; var player; var ship; var line
var failures := 0
var counts := {"glider_opened": 0, "glider_closed": 0, "line_ride_started": 0, "line_ride_finished": 0}

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func _initialize():
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://glide_test_%d.json" % OS.get_process_id()
	root.get_node("Wildlife").set("enabled", false)
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player")
	ship = scene.get_node("Pelicarn")
	for s in counts:
		player.connect(s, _count.bind(s))
	run.call_deferred()

func _count(a = null, b = null):
	var s: String = b if b != null else a
	counts[s] += 1

func physics(n):
	for i in n: await physics_frame

func face(yaw: float):
	player.get_node("CameraPivot").global_rotation = Vector3(0, yaw, 0)

# Camera yaw that makes "forward" point from the player towards target.
func face_to(target: Vector3):
	var d: Vector3 = target - player.global_position
	face(atan2(-d.x, -d.z))

func place(pos: Vector3, settle := 20):
	player.global_position = pos
	player.velocity = Vector3.ZERO
	await physics(settle)

func release_all():
	for a in ["move_forward", "jump", "sprint", "interact"]:
		Input.action_release(a)

func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

func run():
	await physics(10)
	line = ship.get_node_or_null("WinchLine")
	check(line != null, "ship has a WinchLine")
	check(scene.get_node_or_null("Updrafts") != null, "world has Updrafts")
	check(player.glider != null and player.glider.can_glide(), "player has a glider, available from the start")

	print("1. a normal jump doesn't open the glider")
	await place(Vector3(-25, 1.7, 5))
	var opened: int = counts.glider_opened
	Input.action_press("jump")
	var ever := false
	for i in 70:
		await physics(1)
		ever = ever or player.gliding
	Input.action_release("jump")
	await physics(20)
	check(not ever and counts.glider_opened == opened, "holding jump through a normal jump keeps it folded")

	print("2. pressing jump while falling opens it and caps the fall speed")
	await place(Vector3(-20, 40, 0), 15)
	var fall_before: float = player.velocity.y
	Input.action_press("jump")
	await physics(60)
	print("   fall speed %.2f before, %.2f gliding" % [-fall_before, -player.velocity.y])
	check(player.gliding, "glider is open")
	check(counts.glider_opened == opened + 1, "glider_opened emitted")
	check(player.velocity.y > -3.5 and player.velocity.y < 0.0, "fall speed capped low")
	check(player.get_node("Visual").get_node_or_null("Umbrella") != null and player.get_node("Visual/Umbrella").visible, "umbrella shown")
	# Round 6: this machine's camera looks over the canopy, and the brass shaft
	# goes see-through for this player only (others see the whole umbrella).
	var shaft := player.get_node_or_null("Visual/Umbrella/Handle") as Node3D
	var hgeo: GeometryInstance3D = shaft if shaft is GeometryInstance3D else (shaft.find_children("*", "GeometryInstance3D", true, false)[0] if shaft else null)
	check(hgeo != null and hgeo.transparency > 0.5, "own glider: the handle is see-through (%.2f)" % (hgeo.transparency if hgeo else -1.0))
	check(float(player.cam_height_extra) > 1.0, "own glider: the camera rises over the canopy (%.2f m)" % float(player.cam_height_extra))
	check(player.camera.global_position.y > player.global_position.y + 3.2, "own glider: the camera is above the canopy (%.2f m over the feet)" % (player.camera.global_position.y - player.global_position.y))
	# Camera-only roof boxes: the workshop roof, in the spring arm's mask only.
	var roof := scene.get_node_or_null("Pelicarn/Workshop/CameraKeepOut") as StaticBody3D
	check(roof != null and roof.collision_layer != 1 and roof.collision_layer != 0 and roof.collision_mask == 0, "workshop roof has a camera-only box")
	var galley_roof := scene.get_node_or_null("Pelicarn/Galley/CameraKeepOut") as StaticBody3D
	var galley := scene.get_node("Pelicarn/Galley") as Node3D
	check(galley_roof != null and (galley_roof.collision_layer != 0) == galley.is_visible_in_tree(), "galley roof box is on only once the galley is built")
	check(roof != null and (player.spring_arm.collision_mask & roof.collision_layer) != 0 and (player.collision_mask & roof.collision_layer) == 0,
		"the camera sees the roof box, the player's body doesn't")

	print("3. gliding flies forward and steers")
	face(0.0) # forward = -z
	Input.action_press("move_forward")
	await physics(100) # turn round and get up to speed
	var p0: Vector3 = player.global_position
	await physics(60)
	var moved: Vector2 = flat(player.global_position - p0)
	print("   flew %.2f m in 1 s, dropped %.2f m" % [moved.length(), p0.y - player.global_position.y])
	check(moved.length() > 6.0 and moved.length() < 11.0, "forward airspeed about 8-10 m/s")
	check(p0.y - player.global_position.y < 4.0, "sinks slowly")
	face(PI / 2) # turn towards -x
	p0 = player.global_position
	await physics(90)
	var vel := Vector2(player.velocity.x, player.velocity.z)
	check(vel.x < -3.0, "turned towards the stick")

	print("4. landing folds the umbrella")
	face_to(Vector3(-10, 0, 0))
	var t := 0
	while not player.is_on_floor() and t < 900:
		await physics(1); t += 1
		face_to(Vector3(-10, 0, 0))
	await physics(3)
	release_all()
	print("   landed at ", player.global_position, " after ", t, " frames")
	check(player.is_on_floor() and not player.is_swimming, "landed on the beach")
	check(not player.gliding and counts.glider_closed >= 1, "glider folded on landing")
	await physics(30)

	print("5. an updraft lifts a gliding player")
	var dock = scene.get_node("Updrafts/Updraft_puffin_isle_dock")
	check(dock != null, "dock updraft exists")
	var base: Vector3 = dock.global_position
	await place(base + Vector3(0, 10, 0), 2)
	Input.action_press("jump")
	Input.action_press("move_forward")
	var y0: float = player.global_position.y
	var yaw := 0.0
	var top := y0
	for i in 240: # circle inside the column for 4 s
		await physics(1)
		yaw += 2.2 / 60.0
		face(yaw)
		top = maxf(top, player.global_position.y)
	print("   rose from %.1f to %.1f (column top %.1f)" % [y0, player.global_position.y, dock.top_y])
	check(player.gliding, "still gliding")
	check(player.global_position.y > y0 + 8.0, "lifted well up")
	check(top < dock.top_y + 0.5, "stops at the top of the column")
	release_all()
	await place(Vector3(-25, 1.7, 5))
	print("   not gliding: falls through it")
	await place(base + Vector3(0, 10, 0), 2)
	await physics(30)
	check(player.global_position.y < base.y + 9.0 and not player.gliding, "no lift without the glider")
	await place(Vector3(-25, 1.7, 5))

	print("6. jump off the docked ship, ride the updraft, land")
	var deck: Vector3 = ship.to_global(Vector3(-6.5, 8.1, 4))
	await place(deck, 30)
	check(ship.is_aboard(player), "starts aboard")
	await place(ship.to_global(Vector3(-11.5, 9.0, 4)), 2)
	Input.action_press("jump")
	await physics(2)
	Input.action_release("jump")
	Input.action_press("jump") # fresh press in mid-air, then hold
	Input.action_press("move_forward")
	var stage := 0
	t = 0
	var lowest := 999.0
	var circle_t := 0
	while t < 3600:
		await physics(1); t += 1
		lowest = minf(lowest, player.global_position.y)
		var pos: Vector3 = player.global_position
		if stage == 0:
			face_to(base)
			if flat(pos - base).length() < 2.5:
				stage = 1
		elif stage == 1:
			circle_t += 1
			yaw = player.get_node("CameraPivot").global_rotation.y + 2.2 / 60.0
			face(yaw)
			if circle_t > 300 or pos.y > dock.top_y - 2.0:
				stage = 2
		else:
			face_to(Vector3(0, 0, 0))
		if player.is_on_floor() or player.is_swimming:
			break
	release_all()
	await physics(30)
	var where: Vector3 = player.global_position
	print("   landed at %s after %.1f s (lowest %.1f)" % [where, t / 60.0, lowest])
	check(player.is_on_floor() or player.is_swimming, "came down safely")
	check(player.is_on_floor() and flat(where).length() < 45.0, "landed on the island")
	check(not player.gliding, "glider folded")
	check(lowest > -3.0, "never fell into the void")

	print("7. gliding far out to sea ends in a swim")
	await place(Vector3(140, 12, 140), 2)
	Input.action_press("jump")
	t = 0
	while not player.is_swimming and t < 900:
		await physics(1); t += 1
	release_all()
	await physics(20)
	check(player.is_swimming and not player.gliding, "splashed down and swims")

	print("8. the winch line reaches the sea below the ship")
	await physics(30)
	var end: Vector3 = line.end_position()
	var rope_top: Vector3 = line.global_position
	print("   rope top %s end %s length %.1f" % [rope_top, end, line.length()])
	check(line.length() > 6.0, "rope hangs down")
	check(end.y < 2.0 and end.y > 0.5, "hook hangs just above the water")
	check(flat(end - rope_top).length() < 0.5, "rope hangs straight down")
	check(not ship.is_aboard_point(end + Vector3(line.outward() * 1.2)), "the hook is outside the ship")

	print("9. ride the winch line up, carrying a creature")
	var puffin = null
	for c in get_nodes_in_group("creature"):
		if c.species_id == "puffin":
			puffin = c
	check(puffin != null, "found the puffin")
	await place(Vector3(-25, 1.7, 5))
	puffin.brain.settle()
	player.pick_up(puffin)
	await physics(5)
	check(Held.of(player) == puffin, "carrying the puffin")
	var out: Vector3 = line.outward()
	await place(Vector3(end.x, -1.0, end.z) + out * 1.3, 40)
	check(player.is_swimming, "swimming by the hook")
	face_to(end)
	player.get_node("Visual").global_rotation = Vector3(0, atan2(out.x, out.z), 0)
	await physics(5)
	var hook = line.get_node("RopeEnd")
	check(player._focused == hook, "the hook is in focus")
	check(player._prompt == "E: Ride the winch line up", "prompt says ride up")
	var e := InputEventAction.new(); e.action = "interact"; e.pressed = true
	Input.parse_input_event(e)
	await physics(2)
	var e2 := InputEventAction.new(); e2.action = "interact"; e2.pressed = false
	Input.parse_input_event(e2)
	check(player.glider.on_line() or counts.line_ride_started > 0, "E starts the ride")
	t = 0
	while player.glider.on_line() and t < 900:
		await physics(1); t += 1
	await physics(30)
	print("   arrived at %s after %.1f s" % [player.global_position, t / 60.0])
	check(counts.line_ride_finished == 1, "ride finished")
	check(t / 60.0 > 1.0 and t / 60.0 < 8.0, "takes a few seconds")
	check(ship.is_aboard(player), "back aboard")
	check(player.is_on_floor(), "standing on the deck")
	check(Held.of(player) == puffin, "still carrying the puffin")

	print("10a. no sliding down while the rope dangles in open sky")
	var handle = line.get_node("DeckHandle")
	line._find_ground(line.global_position + Vector3(0, 400, 0))
	check(not line.reaches_ground(), "a rope 400 m up can't reach the ground")
	check(handle.get_prompt().begins_with("E: Check"), "prompt doesn't offer the slide")
	check(handle.can_interact(player), "E still answers (with a hint)")
	handle.interact(player)
	check(not player.glider.on_line(), "slide refused up high")
	await physics(6)
	check(line.reaches_ground(), "rope reaches again at the ship's real height")

	print("10. slide down the line from the deck")
	check(handle.can_interact(player), "deck handle usable")
	check(handle.get_prompt().begins_with("E: Slide down"), "prompt says slide down")
	handle.interact(player)
	t = 0
	while player.glider.on_line() and t < 900:
		await physics(1); t += 1
	await physics(60)
	print("   down at %s after %.1f s" % [player.global_position, t / 60.0])
	check(not ship.is_aboard(player), "off the ship")
	check(player.is_swimming, "in the sea below")
	check(Held.of(player) == puffin, "still carrying the puffin")

	print("11. the line follows a moving ship")
	ship.global_position += Vector3(0, 6, 3)
	await physics(90)
	end = line.end_position()
	rope_top = line.global_position
	check(flat(end - rope_top).length() < 1.0 and end.y < 2.0, "rope end caught up with the ship")
	ship.global_position -= Vector3(0, 6, 3)
	await physics(10)

	print("12. every island has updrafts")
	var ups = scene.get_node("Updrafts")
	var all_ok := true
	for a in get_nodes_in_group("anchor"):
		var n := 0
		for u in ups.get_children():
			if str(u.name).begins_with("Updraft_%s_" % a.island_id):
				n += 1
				print("   %s base y %.1f top %.1f" % [u.name, u.global_position.y, u.top_y])
		if n < 2:
			all_ok = false
			print("   %s has only %d" % [a.island_id, n])
	check(all_ok, "a dock column and island columns at every anchor")

	print("FAILURES ", failures)
	quit()
