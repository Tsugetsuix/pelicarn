extends SceneTree
# Round 8 (B1, B2, B3, B8): the first rescue's pick-up, hurt animal visibility, pump hint.
#   godot --headless --path game --script res://tests/smoke_first_pickup.gd
var scene; var player
var failures := 0

func _initialize():
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://pickup_test_%d.json" % OS.get_process_id()
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player")
	run.call_deferred()

func frames(n):
	for i in n: await process_frame

func check(ok, label):
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1

func press(a):
	var e := InputEventAction.new(); e.action = a; e.pressed = true
	Input.parse_input_event(e)
	await frames(2)
	var e2 := InputEventAction.new(); e2.action = a; e2.pressed = false
	Input.parse_input_event(e2)
	await frames(2)

func goto(pos: Vector3, face_y := 0.0):
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.get_node("Visual").global_rotation = Vector3(0, face_y, 0)
	await frames(6)

func puffin():
	for c in get_nodes_in_group("creature"):
		if c.species_id == "puffin":
			return c
	return null

func run():
	await frames(10)
	var c = puffin()
	var goals = load("res://scripts/world/goals.gd")
	c.brain.settle()
	# B1: ambient animals fade away from an unaided hurt creature.
	var Amb = load("res://scripts/art/ambient_animal.gd")
	check(Amb.hurt_creature_near(scene, c.global_position + Vector3(5, 0, 0)), "ambient animals 5 m from the hurt puffin keep clear")
	check(not Amb.hurt_creature_near(scene, c.global_position + Vector3(40, 0, 0)), "ambient animals 40 m away are fine")
	var wl = root.get_node("Wildlife")
	var pushed: Vector3 = wl.clear_of_hurt(c.global_position + Vector3(3, 0, 0))
	check(pushed.distance_to(c.global_position) >= 13.0, "wildlife spawns are pushed out of the clear zone (%.1f m)" % pushed.distance_to(c.global_position))
	# B2: first aid ends with the player 8 m away: still carried.
	await goto(c.global_position + Vector3(0, 0.3, 1.4))
	await press("interact")
	check(c.in_aid, "E starts the first aid")
	await goto(c.global_position + Vector3(0, 0.3, 8.0))
	var ui = c.field_aid.open_ui()
	if ui:
		ui.simulate(0.8)
	await frames(3)
	check(player.carried == c, "player 8 m away at the end still gets it in their hands")
	# Reset: put it down, aided.
	player.carried = null
	c.on_dropped(scene, c.global_position, 0.0)
	await frames(2)
	check(c.aided and c.carrier == null, "aided and on the ground")
	check(goals.current(self).contains("Pick up"), "goal says to pick it up (%s)" % goals.current(self))
	# B3: it stays put for a long time, and E from 1.8 m behind works.
	var spot: Vector3 = c.global_position
	c.brain.calm_timer = 0.0
	await frames(240)
	check(c.global_position.distance_to(spot) < 0.3, "an aided animal stays put (%.2f m)" % c.global_position.distance_to(spot))
	check(c.brain.can_be_caught(), "always catchable")
	await goto(c.global_position + Vector3(0, 0.3, 1.8), PI)  # facing away from it
	check("Pick up" in str(player._prompt), "prompt even when facing away: %s" % player._prompt)
	await press("interact")
	check(player.carried == c, "E picks it up")
	# Hands full at the end: it stays calm, toast does not lie.
	player.carried = null
	c.on_dropped(scene, c.global_position, 0.0)
	c.aided = false
	c.field_aid.start(player)
	var msgs: Array = []
	var ev = root.get_node("Events")
	ev.message.connect(func(t): msgs.append(t))
	var box = load("res://scripts/interaction/carryable.gd").new()
	scene.add_child(box)
	player.pick_up(box)
	c.field_aid.finish_for(player.get_multiplayer_authority(), 0.8)
	await frames(3)
	check(c.aided and c.carrier == null, "hands full: stays put")
	check(not msgs.any(func(t): return "Into the basket" in str(t)), "no basket toast when it did not go in (%s)" % str(msgs))
	player.carried = null
	box.queue_free()
	# B2 Wren: no ramp line while nobody carries it.
	var wl_script = load("res://scripts/data/opening_db.gd")
	check(wl_script.LINES.has("pickup"), "pickup line exists")
	# B8: pump shows the known water first once the need is noted.
	var pump = null
	for n in get_nodes_in_group("interactable"):
		if n.has_method("picker_spec") and str(n.get("kind")) == "pump":
			pump = n
	check(pump != null, "pump found")
	if pump:
		c.state = 1
		c.enclosure = get_nodes_in_group("enclosure")[0]
		var arch = root.get_node("Archive")
		var spec: Dictionary = pump.picker_spec("basin")
		check(spec.get("known", []).is_empty(), "before the note the pump knows nothing")
		check("not known yet" in str(spec.hint) and "notebook" in str(spec.hint), "unknown need hint: %s" % str(spec.hint))
		arch.add_note("puffin", "bath")
		spec = pump.picker_spec("basin")
		check(spec.get("known", []) == ["sea"], "pump lists seawater first (%s)" % str(spec.get("known")))
	print("TOTAL FAILURES: ", failures)
	quit(failures)
