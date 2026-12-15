extends SceneTree
# Flying Pelicarn by hand (design 2.1): helm, throttle, wheel, climb/sink,
# walking the deck in flight, docking, sea barriers, wind streams, the
# salvage winch, leaving the helm, saving while flying free.
# Run from the game folder:
#   godot --headless --path . --script res://tests/smoke_flight.gd
var scene; var player; var ship; var flight; var helm; var sky
var Ev; var Pr; var saves
var failures := 0
var msgs: Array = []
var started := 0
var finished := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func _initialize():
	saves = root.get_node("SaveGame")
	saves.save_path = "user://flight_test_%d.json" % OS.get_process_id()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.save_path))
	root.get_node("Wildlife").enabled = false
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn")
	Ev = root.get_node("Events"); Pr = root.get_node("Progress")
	Ev.message.connect(func(t):
		msgs.append(t)
		print("  [msg] ", t))
	run.call_deferred()

func frames(n):
	for i in n: await physics_frame

func seconds(s: float):
	await frames(int(s * 60.0))

func press(a):
	Input.action_press(a)
	var e := InputEventAction.new(); e.action = a; e.pressed = true
	Input.parse_input_event(e)
	await frames(3)
	Input.action_release(a)
	var e2 := InputEventAction.new(); e2.action = a; e2.pressed = false
	Input.parse_input_event(e2)
	await frames(3)

func hold(a, s: float):
	Input.action_press(a)
	await seconds(s)
	Input.action_release(a)
	await frames(2)

func heard(part: String) -> bool:
	return msgs.any(func(t): return String(t).contains(part))

## Puts the (free) ship somewhere, facing yaw, standing still.
func put_ship(pos: Vector3, yaw: float):
	ship.global_transform = Transform3D(Basis.from_euler(Vector3(0, yaw, 0)), pos)
	flight._yaw = yaw
	flight.speed = 0.0
	flight.vspeed = 0.0
	flight.yaw_rate = 0.0
	flight.wind = Vector3.ZERO
	await frames(3)

func set_throttle(step: int):
	var guard := 0
	while helm._throttle != step and guard < 8:
		guard += 1
		await press("move_forward" if helm._throttle < step else "move_back")

func take_helm():
	var h: Node3D = ship.get_node("Helm")
	player.global_position = ship.to_global(Vector3(5, 8.4, -1.5))
	player.velocity = Vector3.ZERO
	player.get_node("Visual").global_rotation = Vector3(0, ship.global_rotation.y, 0)
	await frames(6)
	print("   helm prompt: ", player._prompt, " focus: ", player.get("_focused"))
	await press("interact")
	await frames(4)
	return h

func make_block(at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	b.add_child(cs)
	scene.add_child(b)
	b.global_position = at
	return b

func ship_local(p: Node3D) -> Vector3:
	return ship.to_local(p.global_position)

func run():
	await frames(30)
	flight = ship.get_node("Flight"); helm = ship.get_node("HelmControl")
	sky = scene.get_node_or_null("Sky")
	check(flight != null and helm != null and sky != null and ship.has_node("Winch"), "flight, helm control, winch and sky exist")
	ship.voyage_started.connect(func(_a): started += 1)
	ship.voyage_finished.connect(func(_a): finished += 1)
	var puffin_anchor: Node3D = ship.current_anchor
	check(puffin_anchor != null and puffin_anchor.island_id == "puffin_isle", "starts anchored at Puffin Isle")

	print("1. take the helm")
	# A second crewmate stands on the deck for the whole flight.
	var mate: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	mate.name = "Deckhand"
	scene.add_child(mate)
	mate.global_position = ship.to_global(Vector3(-3, 8.5, 18))
	await frames(10)
	player.camera.make_current()
	await take_helm()
	check(flight.pilot_peer == 1, "E at the helm makes us the pilot")
	await frames(4)
	check(helm.piloting and helm.camera != null and helm.camera.current, "chase camera on while piloting")
	check(Ev.ui_open, "our player stands still at the wheel")
	check(helm._panel.visible, "helm HUD shows: " + helm._top.text)
	await frames(3)
	var hud_feed: Control = scene.get_node("HUD").feed
	check(helm.screen_gap() > 40.0 and is_equal_approx(float(hud_feed.bottom_gap), helm.screen_gap()),
		"toasts sit above the helm panel (gap %.0f)" % float(hud_feed.bottom_gap))
	check(ship.get_node("Helm").get_prompt() == "", "no helm prompt for the pilot")

	print("2. take off and throttle")
	await hold("jump", 2.0)
	check(flight.free_flight and ship.current_anchor == null, "climbing casts off (free flight, no anchor)")
	check(started >= 1, "take-off counts as a voyage start")
	check(ship.global_position.y > 2.0, "she lifts off: y=%.1f" % ship.global_position.y)
	await put_ship(Vector3(-50, 60, 420), 0.0)
	var mate_start: Vector3 = ship_local(mate)
	var p0: Vector3 = ship.global_position
	await set_throttle(3)
	check(helm._throttle == 3, "three steps up: full ahead")
	await seconds(6.0)
	var moved: Vector3 = ship.global_position - p0
	print("   moved ", moved, " speed ", flight.speed)
	check(-moved.z > 30.0 and absf(moved.x) < 5.0, "throttle flies her forward along her heading (north)")
	check(flight.speed > 10.0, "speed builds up (heavy)")

	print("3. the wheel")
	var yaw0: float = ship.global_rotation.y
	await hold("move_right", 4.0)
	var dyaw := angle_difference(yaw0, ship.global_rotation.y)
	print("   yaw change ", dyaw, " heading ", flight.heading())
	check(dyaw < -0.15, "D turns her to starboard (heading east-ish)")
	check(flight.heading() > 5.0 and flight.heading() < 180.0, "compass heading follows")

	print("4. climb and sink, within limits")
	var y0: float = ship.global_position.y
	await hold("jump", 3.0)
	check(ship.global_position.y > y0 + 6.0, "Space climbs: %.1f -> %.1f" % [y0, ship.global_position.y])
	await seconds(2.0)
	y0 = ship.global_position.y
	await hold("crouch", 3.0)
	check(ship.global_position.y < y0 - 6.0, "C sinks: %.1f -> %.1f" % [y0, ship.global_position.y])
	await set_throttle(0)
	await put_ship(Vector3(-50, 16, 420), 0.0)
	await hold("crouch", 4.0)
	check(ship.global_position.y >= flight.MIN_Y - 0.5, "never sinks into the sea: y=%.1f" % ship.global_position.y)
	await put_ship(Vector3(-50, 296, 420), 0.0)
	await hold("jump", 3.0)
	check(ship.global_position.y <= flight.MAX_Y + 0.01, "ceiling holds: y=%.1f" % ship.global_position.y)

	print("5. crew on deck stay aboard while she flies")
	await put_ship(Vector3(-50, 60, 420), 0.0)
	await set_throttle(3)
	Input.action_press("move_left")
	await seconds(5.0)
	Input.action_release("move_left")
	await hold("jump", 1.5)
	var mate_now: Vector3 = ship_local(mate)
	print("   deckhand ship-local ", mate_start, " -> ", mate_now, " aboard=", ship.is_aboard(mate))
	check(ship.is_aboard(mate) and mate_now.distance_to(mate_start) < 1.5, "a crewmate standing on deck stays put on deck")
	check(ship_local(player).distance_to(helm.PILOT_SPOT) < 1.5, "the pilot stays at the wheel")

	print("6. wind stream")
	await set_throttle(0)
	var s: Dictionary = load("res://scripts/data/sky_db.gd").STREAMS[0]
	var mid: Vector3 = (s.from + s.to) * 0.5
	var along: Vector3 = (s.to - s.from).normalized()
	await put_ship(mid - along * 40.0, 0.0)
	var w0: Vector3 = ship.global_position
	await seconds(4.0)
	var pushed: float = (ship.global_position - w0).dot(along)
	print("   pushed along the stream ", pushed, " m, in_stream=", flight.in_stream)
	check(pushed > 15.0 and flight.in_stream, "a wind stream carries her along")
	await put_ship(Vector3(-50, 60, 420), 0.0)
	var c0: Vector3 = ship.global_position
	await seconds(4.0)
	check(ship.global_position.distance_to(c0) < 3.0, "outside a stream she hovers")

	print("7. a locked sea pushes her back")
	var bramble: Node3D = ship.find_anchor("bramble_isle")
	check(not bramble.is_reachable(), "Greenmantle is locked")
	var centre: Vector3 = bramble.global_transform * Vector3(0, 0, -80)
	await put_ship(Vector3(centre.x, 60, centre.z + 330), 0.0)
	var msgs_before := msgs.size()
	await set_throttle(3)
	# Round 7 (video 3:13-3:17): she eases to a stop in front of the wall
	# (no sudden jump in speed or heading, a little shudder), says what the
	# sea needs at the helm, then turns slowly to face out.
	var max_dv := 0.0
	var max_dyaw := 0.0
	var max_roll := 0.0
	var top_speed := 0.0
	var saw_need := false
	var last_v: float = flight.speed
	var last_yaw: float = ship.global_rotation.y
	var stopped_at := -1.0
	for i in 60 * 30:
		await physics_frame
		var v: float = flight.speed
		max_dv = maxf(max_dv, absf(v - last_v))
		max_dyaw = maxf(max_dyaw, absf(angle_difference(last_yaw, ship.global_rotation.y)))
		max_roll = maxf(max_roll, absf(ship.global_rotation.z))
		top_speed = maxf(top_speed, v)
		last_v = v
		last_yaw = ship.global_rotation.y
		if flight.barrier_stopping() and helm._dock.visible and String(helm._dock.text).contains("fog lantern"):
			saw_need = true
		if stopped_at < 0.0 and top_speed > 5.0 and absf(v) < 0.3:
			stopped_at = Vector2(ship.global_position.x - centre.x, ship.global_position.z - centre.z).length()
		if stopped_at >= 0.0 and not flight.barrier_stopping():
			break
	print("   top speed %.1f, largest speed step %.2f m/s per frame, largest turn step %.4f rad, shudder roll %.3f, stopped %.1f m out" % [top_speed, max_dv, max_dyaw, max_roll, stopped_at])
	check(max_dv < 0.5, "she slows down smoothly, no sudden stop (largest step %.2f m/s per frame)" % max_dv)
	check(max_dyaw < 0.012, "she turns away slowly, no snap (largest step %.4f rad per frame)" % max_dyaw)
	check(max_roll > 0.004, "a little shudder as she stops (roll %.3f)" % max_roll)
	check(stopped_at >= 270.0, "she stops before the wall (%.1f m from the island, wall at 270)" % stopped_at)
	check(saw_need, "the helm names the upgrade the sea needs while she turns back ('%s')" % helm._dock.text)
	var dist := Vector2(ship.global_position.x - centre.x, ship.global_position.z - centre.z).length()
	print("   distance from Bramble Isle ", dist)
	check(dist >= 265.0, "can't fly into the Mistbank")
	check(heard("Mistbank"), "the barrier says why")
	# Round 4, B9: she stops and turns to face out, and says it once.
	var out_dir: Vector3 = Vector3(ship.global_position.x - centre.x, 0, ship.global_position.z - centre.z).normalized()
	var fwd: Vector3 = -ship.global_basis.z
	fwd.y = 0.0
	check(flight.throttle == 0 and helm._throttle == 0, "the barrier stops the engines (throttle %d, telegraph %d)" % [flight.throttle, helm._throttle])
	check(fwd.normalized().dot(out_dir) > 0.7, "and turns her away from the wall (%.2f)" % fwd.normalized().dot(out_dir))
	var mist_msgs: Array = msgs.slice(msgs_before).filter(func(t): return String(t).contains("Mistbank"))
	await set_throttle(3)
	await seconds(1.0)
	await set_throttle(0)
	check(mist_msgs.size() == 1, "the Mistbank message comes once (%d)" % mist_msgs.size())
	var wall: Node3D = sky.get_node_or_null("Barriers/Barrier_bramble_isle")
	check(wall != null and wall.visible, "the barrier is visible")
	await set_throttle(0)

	print("8. the winch reels in salvage")
	await put_ship(Vector3(-50, 60, 420), 0.0)
	await seconds(1.0)
	await press("ui_release_mouse")
	await frames(4)
	check(flight.pilot_peer == 0 and not helm.piloting, "Esc leaves the helm")
	check(player.camera.current and not Ev.ui_open, "leaving gives our own camera back")
	var crate: Node3D = sky._spawn_crate(ship.to_global(Vector3(15, 12, 5)))
	await frames(4)
	var winch: Node3D = ship.get_node("Winch")
	player.global_position = ship.to_global(Vector3(5.6, 8.4, 5))
	player.velocity = Vector3.ZERO
	player.get_node("Visual").global_rotation = Vector3(0, ship.global_rotation.y - PI / 2.0, 0)
	await frames(8)
	print("   winch prompt: ", player._prompt)
	check(player.get("_focused") == winch and player._prompt.contains("Reel"), "the winch offers to reel in the crate")
	var before: int = Pr.supplies
	await press("interact")
	await seconds(2.6)
	print("   supplies ", before, " -> ", Pr.supplies)
	check(Pr.supplies >= before + 2 and Pr.supplies <= before + 4, "the crate becomes supplies")
	check(not is_instance_valid(crate) or crate.is_queued_for_deletion(), "the crate is gone")

	print("9. saving while flying free")
	saves.save()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(saves.save_path))
	print("   saved anchor: ", data.get("ship_anchor"))
	check(String(data.get("ship_anchor", "")) != "", "a free-flying save names an island to put her at")

	print("10. dock at an anchor")
	await take_helm()
	check(helm.piloting, "back at the helm")
	await put_ship(puffin_anchor.global_position + Vector3(10, 40, 25), 0.0)
	await frames(4)
	check(flight.dock_candidate() == puffin_anchor, "slow and close: can dock at Puffin Isle")
	print("   dock line: ", helm._dock.text)
	var fin_before := finished
	await press("interact")
	check(flight.docking == puffin_anchor, "E starts docking")
	await seconds(4.6)
	check(ship.current_anchor == puffin_anchor and not flight.free_flight, "docked: anchor set")
	check(ship.global_position.distance_to(puffin_anchor.global_position) < 0.1, "eased onto the anchor")
	check(finished == fin_before + 1, "docking finishes the voyage (voyage_finished)")
	check(not helm.piloting and player.camera.current, "docking hands the wheel back")
	check(ship.is_aboard(mate), "the deckhand arrived too")

	print("11. solid ground: bump into a cliff, rise over a hill")
	await take_helm()
	await put_ship(Vector3(-50, 60, 420), 0.0)
	flight.free_flight = true
	ship.current_anchor = null
	var cliff := make_block(Vector3(-50, 60, 300), Vector3(200, 120, 6))
	await set_throttle(3)
	await seconds(9.0)
	print("   ship z ", ship.global_position.z, " cliff z 300")
	check(heard("Bonk"), "flying into a cliff bumps her back with a message")
	check(ship.global_position.z > 300.0 + 30.0, "the beak never passes through the cliff")
	await set_throttle(0)
	cliff.queue_free()
	await put_ship(Vector3(-50, 40, 420), 0.0)
	var hill := make_block(Vector3(-50, 20, 420), Vector3(200, 42, 200))
	await seconds(3.0)
	print("   over the hill: y ", ship.global_position.y)
	check(ship.global_position.y > 43.0, "ground under the hull lifts her up over it")
	hill.queue_free()
	check(ship.is_aboard(mate), "the deckhand is still aboard after the bumps")
	await press("ui_release_mouse")

	print("12. the map's autopilot takes over from free flight")
	await take_helm()
	await put_ship(Vector3(-50, 60, 420), 1.0)
	flight.free_flight = true
	ship.current_anchor = null
	var gull_anchor: Node3D = ship.find_anchor("gullrock")
	ship.cruise_speed = 150.0
	ship.travel_to(gull_anchor)
	await frames(4)
	check(ship.traveling and flight.pilot_peer == 0 and not flight.free_flight, "picking an island on the map hands over to the autopilot")
	check(not helm.piloting and player.camera.current, "the pilot lets go for the autopilot")
	var t := 0
	while ship.traveling and t < 40 * 60:
		await frames(1)
		t += 1
	check(ship.current_anchor == gull_anchor and ship.global_position.distance_to(gull_anchor.global_position) < 0.1, "the autopilot lands at Gullrock")
	check(ship.global_basis.is_equal_approx(gull_anchor.global_basis), "and lines her up with the anchor")
	check(ship.is_aboard(player) and ship.is_aboard(mate), "everyone arrives aboard")

	print("13. walking the deck while the autopilot sails (Romke's playtest)")
	player.global_position = ship.to_global(Vector3(0, 8.5, 10))
	await frames(20)
	ship.cruise_speed = 40.0
	ship.travel_to(puffin_anchor)
	await seconds(1.5)
	check(ship.traveling and player.riding, "a voyage is under way with us aboard")
	var deck_before := ship_local(player)
	player.camera_pivot.global_rotation.y = ship.global_rotation.y
	await hold("move_forward", 1.5)
	await hold("move_left", 1.0)
	var deck_after := ship_local(player)
	var walked := Vector2(deck_after.x - deck_before.x, deck_after.z - deck_before.z).length()
	print("   walked on deck: %.1f m (local %s -> %s)" % [walked, deck_before, deck_after])
	check(walked > 2.0, "we can walk around the deck during the voyage")
	check(ship.is_aboard(player) and absf(deck_after.y - 8.0) < 0.2, "and stay on the deck while she flies, not sunk into it")
	check(player.get_parent() != ship, "riders are no longer parented to the ship (the deck carries them)")
	# Romke: on autopilot the ship must fly where her head points, and turn
	# smoothly (no snaps) onto the course and back to the dock's heading.
	t = 0
	var ap_pos: Vector3 = ship.global_position
	var ap_yaw: float = ship.global_rotation.y
	var ap_worst_off := 0.0
	var ap_worst_step := 0.0
	var ap_cruise := 0
	while ship.traveling and t < 60 * 60:
		await frames(1)
		t += 1
		var ap_moved: Vector3 = ship.global_position - ap_pos
		var ap_flat := Vector2(ap_moved.x, ap_moved.z)
		var ap_head3: Vector3 = -ship.global_basis.z
		var ap_head := Vector2(ap_head3.x, ap_head3.z)
		if ap_flat.length() > 10.0 / 60.0:  # cruising faster than 10 m/s
			ap_cruise += 1
			ap_worst_off = maxf(ap_worst_off, rad_to_deg(absf(ap_head.angle_to(ap_flat))))
		ap_worst_step = maxf(ap_worst_step, rad_to_deg(absf(angle_difference(ap_yaw, ship.global_rotation.y))))
		ap_pos = ship.global_position
		ap_yaw = ship.global_rotation.y
	print("   autopilot: %d cruising frames, head off course at most %.1f deg, biggest turn per frame %.2f deg" % [ap_cruise, ap_worst_off, ap_worst_step])
	check(ap_cruise > 60 and ap_worst_off < 5.0, "on autopilot she flies the way her head points")
	check(ap_worst_step < 3.0, "and turns smoothly onto the course and back")
	check(ship.global_basis.is_equal_approx(puffin_anchor.global_basis), "and lands lined up with the anchor")
	check(ship.current_anchor == puffin_anchor and not player.riding, "back at Puffin Isle, voyage over")
	check(ship.is_aboard(player), "still aboard on arrival")

	mate.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.save_path))
	print("FAILURES ", failures)
	quit(1 if failures > 0 else 0)
