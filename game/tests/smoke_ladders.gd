extends SceneTree
# Round 6 ship access (fix list items 7, 8, 9, 13): rope ladders down both
# sides (E: Climb aboard from the water), the rail guards beside the pens and
# cabins, the pantry crate by the pen gate, no focus through walls, and the
# prompt beside people's heads.
# Run: godot --headless --path game --script res://tests/smoke_ladders.gd
# Puffin Isle: the ship is docked at (0, 0, 80) over the sea, deck at y 8.
var scene; var player; var ship
var failures := 0
var rides := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func _initialize():
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://ladder_test_%d.json" % OS.get_process_id()
	root.get_node("Wildlife").set("enabled", false)
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player")
	ship = scene.get_node("Pelicarn")
	player.connect("line_ride_finished", func(_up): rides += 1)
	run.call_deferred()

func physics(n):
	for i in n: await physics_frame

func place(pos: Vector3, settle := 20):
	player.global_position = pos
	player.velocity = Vector3.ZERO
	await physics(settle)

func face_visual(target: Vector3):
	var d: Vector3 = target - player.global_position
	player.get_node("Visual").global_rotation = Vector3(0, atan2(-d.x, -d.z), 0)

func press(action: String):
	var e := InputEventAction.new(); e.action = action; e.pressed = true
	Input.parse_input_event(e)
	await physics(3)
	var e2 := InputEventAction.new(); e2.action = action; e2.pressed = false
	Input.parse_input_event(e2)
	await physics(3)

func wait_for(cond: Callable, seconds: float) -> bool:
	var frames := int(seconds * 60.0)
	for i in frames:
		if cond.call():
			return true
		await physics_frame
	return cond.call()

func climb_from_water(ladder: Node3D, label: String):
	var foot: Node3D = ladder.get_node("Foot")
	var out: Vector3 = ladder.outward()
	var spot: Vector3 = foot.global_position + out * 1.2
	spot.y = -1.0
	await place(spot, 40)
	face_visual(foot.global_position)
	await physics(4)
	check(player.is_swimming, "%s: swimming beside the ladder" % label)
	check(player._focused == foot and player._prompt == "E: Climb aboard",
		"%s: the ladder's foot offers 'E: Climb aboard' (prompt '%s')" % [label, player._prompt])
	var before := rides
	await press("interact")
	var started: bool = await wait_for(func(): return player.glider.on_line(), 2.0)
	check(started, "%s: climbing" % label)
	var up: bool = await wait_for(func(): return not player.glider.on_line() and ship.is_aboard(player), 10.0)
	check(up, "%s: on the deck (%s)" % [label, str(ship.to_local(player.global_position))])
	await physics(20)
	check(ship.is_aboard(player) and player.is_on_floor() and absf(ship.to_local(player.global_position).y - 8.0) < 0.3,
		"%s: standing on the deck" % label)
	check(rides == before, "%s: no winch-line signals for a ladder (no 'Up the Rope', no whirr)" % label)


func run():
	await physics(30)
	print("1. two ladders, hanging into the sea")
	var port: Node3D = ship.get_node_or_null("LadderPort")
	var star: Node3D = ship.get_node_or_null("LadderStarboard")
	check(port != null and star != null, "ship has LadderPort and LadderStarboard")
	if port == null or star == null:
		print("FAILURES %d" % (failures + 1))
		quit(1)
		return
	for l in [port, star]:
		var lp: Vector3 = ship.to_local(l.global_position)
		check(absf(lp.x) > 8.5 and l.visible and l.is_down(), "%s hangs outside the hull (x %.1f)" % [l.name, lp.x])
		check(l.bottom().y <= 0.0 and l.get_node("Ladder/Rungs").multimesh.instance_count > 15,
			"%s reaches the water (bottom y %.2f, %d rungs)" % [l.name, l.bottom().y, l.get_node("Ladder/Rungs").multimesh.instance_count])
		check(l.get_node("Foot").is_in_group("interactable"), "%s foot is an interactable" % l.name)
	check(port.outward().x < -0.9 and star.outward().x > 0.9, "outward points away from the ship on each side")

	print("2. climb aboard from the water, both sides")
	await climb_from_water(port, "port")
	await climb_from_water(star, "starboard")
	check(port.get_node("Foot").usable_while_carrying(), "ladders work while carrying (an animal comes too)")

	print("3. not from the deck, not in flight")
	await place(ship.to_global(Vector3(-6.0, 8.3, 2.0)), 20)
	check(not port.can_climb(player), "no climbing from the deck")
	ship.traveling = true
	await physics(4)
	check(not port.visible and not star.visible, "ladders pulled up while the ship flies")
	var spot: Vector3 = port.end_position() + port.outward() * 1.0
	await place(Vector3(spot.x, -1.0, spot.z), 20)
	check(not port.get_node("Foot").can_interact(player), "no climbing while the ship flies")
	ship.traveling = false
	await physics(4)
	check(port.visible and port.get_node("Foot").can_interact(player), "back down once docked")

	print("4. the rail guards beside the pens and cabins")
	var guards: Node = ship.get_node_or_null("RailGuards")
	if OS.get_cmdline_user_args().has("noguard") and guards:
		guards.collision_layer = 0
	check(guards != null and guards.get_child_count() >= 2, "RailGuards on both sides")
	# Stand on the pump and the broom rack (steps by the rail) and jump outward.
	for spec in [["pump", Vector3(5.7, 9.4, 22.5), 1.0], ["broom rack", Vector3(-6.2, 9.4, 22.5), -1.0],
			["pen passage", Vector3(-6.5, 8.3, 28.0), -1.0], ["cabin bunk", Vector3(6.4, 9.0, 37.5), 1.0],
			# Round 7 (video 2:10-2:18): the crates by the paint locker, the
			# winch, the hammock and the stern corner crates.
			["crates by the paint locker", Vector3(7.0, 9.3, 8.3), 1.0], ["salvage winch", Vector3(7.0, 9.6, 5.0), 1.0],
			["hammock", Vector3(-6.0, 9.3, -3.0), -1.0], ["stern corner crate", Vector3(-6.5, 9.3, 54.75), -1.0]]:
		await place(ship.to_global(spec[1]), 20)
		var dir: Vector3 = ship.global_basis * Vector3(spec[2], 0, 0)
		player.get_node("CameraPivot").global_rotation = Vector3(0, atan2(-dir.x, -dir.z), 0)
		Input.action_press("move_forward")
		Input.action_press("sprint")
		for i in 100:
			if i % 25 == 0:
				Input.action_press("jump")
			elif i % 25 == 20:
				Input.action_release("jump")  # round 7: full (held) jumps
			await physics_frame
		for a in ["move_forward", "sprint", "jump"]:
			Input.action_release(a)
		await physics(30)
		check(ship.is_aboard(player), "jumping outward from the %s keeps you aboard" % spec[0])

	print("4b. the bow glide-off gap drops you clear of the hull")
	# Round 7: from the crates in the forward corners (HullGuard.GLIDE_GAPS)
	# a jump outward goes over the rail cap and down past the outside of the
	# hull (skin at |x| 8.32), never inside it.
	for spec in [["port", Vector3(-6.9, 9.2, -7.1), -1.0], ["starboard", Vector3(6.9, 9.2, -7.1), 1.0]]:
		await place(ship.to_global(spec[1]), 20)
		var dir: Vector3 = ship.global_basis * Vector3(spec[2], 0, 0)
		player.get_node("CameraPivot").global_rotation = Vector3(0, atan2(-dir.x, -dir.z), 0)
		Input.action_press("move_forward")
		Input.action_press("sprint")
		var closest := INF
		for i in 150:
			if i == 2:
				Input.action_press("jump")  # a full jump: held, not tapped
			elif i == 30:
				Input.action_release("jump")
			await physics_frame
			var lp: Vector3 = ship.to_local(player.global_position)
			if lp.y < 7.9 and lp.y > 1.0:
				closest = minf(closest, absf(lp.x))
		for a in ["move_forward", "sprint", "jump"]:
			Input.action_release(a)
		await physics(10)
		check(not ship.is_aboard(player), "%s glide-off gap: a jump takes you over the side" % spec[0])
		check(closest > 8.7, "%s glide-off gap: falling past the hull, never inside it (closest |x| %.2f, skin 8.32)" % [spec[0], closest])
		var g: Node = player.get_node_or_null("Glider")
		if g and g.has_method("close"):
			g.close()

	print("5. the pantry crate stands by the pen gate")
	var prog = root.get_node("Progress")
	if not prog.built.has("enclosure_2"):
		prog.built.append("enclosure_2")
		prog.changed.emit()
	await physics(4)
	for pen_name in ["EnclosureA", "EnclosureB"]:
		var pen: Node3D = ship.get_node(pen_name)
		var crate: Node3D = pen.get_node("FoodCrate")
		var lp: Vector3 = pen.to_local(crate.global_position)
		check(lp.z < -5.4 and absf(lp.x) < 3.6 and absf(lp.x) > 2.3,
			"%s crate in front of the glass, beside the doorway (%s)" % [pen_name, str(lp)])
		await place(crate.global_position + ship.global_basis * Vector3(0, 0.3, -1.3), 20)
		face_visual(crate.global_position)
		await physics(3)
		check(player._focused == crate, "%s crate: E works from the walkway in front (focus %s, hidden %s, can %s, at %s, group %s vis %s)" % [pen_name,
			player._focused.name if player._focused else "none", GlassCheck.out_of_view(player, crate), crate.can_interact(player), str(ship.to_local(player.global_position)), crate.is_in_group("interactable"), crate.is_visible_in_tree()])

	print("6. no focus through walls")
	var cabins: Node3D = ship.get_node("CrewCabins")
	var pennant: Node3D = cabins.get_node("Cabin0/Pennant")
	var cab0: Node3D = cabins.get_node("Cabin0")
	# In front of the cabin's open side: visible.
	await place(cab0.global_position + ship.global_basis * Vector3(1.8, 0.3, 0.0), 20)
	check(not GlassCheck.out_of_view(player, pennant), "pennant seen from in front of the cabin")
	# Behind the cabin's side wall (in the next cabin along): hidden.
	var cab2: Node3D = cabins.get_node("Cabin2")
	await place(cab2.global_position + ship.global_basis * Vector3(0.8, 0.3, 0.0), 20)
	var behind: bool = GlassCheck.out_of_view(player, pennant)
	check(behind, "pennant hidden from the next cabin (a wall between)")
	check(player._focused != pennant, "no prompt for it there")
	# People: the head room's Archivist is seen from a step away.
	var arch: Node3D = ship.get_node("Archivist")
	await place(arch.global_position + ship.global_basis * Vector3(-1.6, 0.3, 0.0), 20)
	check(not GlassCheck.out_of_view(player, arch), "a person a step away is seen")

	print("7. the prompt sits beside a person's head, not on the face")
	var hud = scene.get_node("HUD")
	var prompt = hud.get("prompt") if hud.get("prompt") != null else null
	if prompt == null:
		for c in hud.get_children():
			if c.get_script() and str(c.get_script().resource_path).ends_with("hud_prompt.gd"):
				prompt = c
	check(prompt != null, "found the HUD prompt")
	if prompt:
		face_visual(arch.global_position)
		await physics(4)
		var cam: Camera3D = player.get_node("CameraPivot/SpringArm3D/Camera3D")
		var d: Vector3 = arch.global_position - player.global_position
		player.get_node("CameraPivot").global_rotation = Vector3(-0.1, atan2(-d.x, -d.z), 0)
		check(player._focused == arch, "the Archivist is focused (%s)" % player._prompt)
		for i in 30:
			await process_frame
		var slip: Control = prompt._slip
		var head: Vector2 = cam.unproject_position(arch.global_position + Vector3.UP * 1.65)
		var r := Rect2(slip.global_position, slip.size)
		check(slip.visible and not r.grow(8.0).has_point(head) and r.position.x > head.x,
			"prompt slip %s is right of the face %s, not over it" % [str(r), str(head)])

	print("FAILURES %d" % failures)
	quit(1 if failures else 0)
