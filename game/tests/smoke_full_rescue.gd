extends SceneTree
# Headless test of one full rescue. Run from the repo root:
#   godot --headless --path game --script res://tests/smoke_full_rescue.gd
var scene; var player; var ship; var hud
var Ev; var Ar; var Clock

func _initialize():
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://pelicarn_save.json"))
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn"); hud = scene.get_node("HUD")
	Ev = root.get_node("Events"); Ar = root.get_node("Archive"); Clock = root.get_node("GameClock")
	Ev.message.connect(func(t): print("  [msg] ", t))
	Ev.dialogue_requested.connect(func(s, l): print("  [", s, "] ", " | ".join(l)))
	run.call_deferred()

func frames(n):
	for i in n: await process_frame

func press(a):
	var e := InputEventAction.new(); e.action = a; e.pressed = true
	Input.parse_input_event(e)
	await frames(2)
	var e2 := InputEventAction.new(); e2.action = a; e2.pressed = false
	Input.parse_input_event(e2)
	await frames(2)

func goto(pos: Vector3, face_y: float):
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.get_node("Visual").global_rotation = Vector3(0, face_y, 0)
	await frames(6)

func close_dialogue():
	var n := 0
	while Ev.ui_open and n < 20:
		await press("interact"); n += 1

func creature():
	var c = get_nodes_in_group("creature")
	return c[0] if c.size() > 0 else null

func goal():
	return load("res://scripts/world/goals.gd").current(self)

func run():
	await frames(10)
	print("   goal: ", goal())
	var c = creature()
	print("1. pick up. prompt before: ", player._prompt)
	await goto(c.global_position + Vector3(0, 0.3, 1.4), 0.0)
	print("   prompt: ", player._prompt)
	await press("interact")
	print("   carrying=", player.carried == c)
	print("   goal: ", goal())

	print("2. archivist")
	await goto(Vector3(1.2, 8.2, 64), -PI / 2)
	print("   prompt: ", player._prompt)
	await press("interact")
	await close_dialogue()
	print("   registered=", Ar.is_registered("puffin"), " ui_open=", Ev.ui_open)
	print("   goal: ", goal())

	print("3. enclosure")
	await goto(Vector3(0, 8.2, 107), 0.0)
	await press("interact")
	print("   state=", c.state, " enclosure=", c.enclosure)
	print("   goal: ", goal())

	print("4. clues")
	var clues = scene.get_node("Clues")
	for n in ["ShelterClue", "BathClue"]:
		var cl = clues.get_node(n)
		await goto(cl.global_position + Vector3(0, 0.3, 1.5), 0.0)
		print("   ", n, " prompt: ", player._prompt)
		await press("interact"); await close_dialogue()
	var bed = clues.get_node("BedtimeClue")
	print("   bedtime active at ", Clock.describe(), ": ", bed.is_active())
	Clock.skip_to_hour(19.0)
	await goto(bed.global_position + Vector3(0, 0.5, 1.5), 0.0)
	print("   bedtime active at ", Clock.describe(), ": ", bed.is_active(), " prompt: ", player._prompt)
	await press("interact"); await close_dialogue()

	print("5. care setup")
	var enc = ship.get_node("Enclosure")
	for st in ["FeedingBowl", "NookSpot", "Basin", "Basin", "LampPost"]:
		var node = enc.get_node(st)
		await goto(node.global_position + Vector3(0, 0.3, 1.3), 0.0)
		print("   ", st, " prompt: ", player._prompt)
		await press("interact")
	print("   needs met now: ", c.needs_met(), " mood: ", c.mood_label.text.replace("\n", " / "))
	print("   goal: ", goal())
	await goto(Vector3(1.2, 8.2, 64), -PI / 2)
	await press("interact"); await close_dialogue()

	print("6. days pass")
	Clock.skip_to_hour(7.0)
	await frames(3)
	print("   ", Clock.describe(), " recovery=", c.recovery, " state=", c.state)
	enc.use_station("food")
	Clock.skip_to_hour(7.0)
	await frames(3)
	print("   ", Clock.describe(), " recovery=", c.recovery, " state=", c.state)

	print("7. release")
	await goto(c.global_position + Vector3(0, 0.3, 1.4), 0.0)
	await press("interact")
	print("   carrying=", player.carried == c, " prompt aboard: ", player._prompt)
	await goto(c.found_position + Vector3(2, 0.3, 0), 0.0)
	print("   prompt on beach: ", player._prompt, " aboard=", ship.is_aboard(player), " dist=", player.global_position.distance_to(c.found_position), " found=", c.found_position, " state=", c.state)
	await press("interact")
	await frames(10)
	print("   rescues=", Ar.data.puffin.rescues, " creatures left=", get_nodes_in_group("creature").size())

	print("8. next puffin")
	Clock.skip_to_hour(7.0)
	await frames(3)
	var c2 = creature()
	print("   new creature=", c2 != null)
	await goto(c2.global_position + Vector3(0, 0.3, 1.4), 0.0)
	await press("interact")
	await goto(Vector3(1.2, 8.2, 64), -PI / 2)
	await press("interact"); await close_dialogue()

	print("9. neglect")
	await goto(Vector3(0, 8.2, 107), 0.0)
	await press("interact")
	Clock.skip_to_hour(7.0); await frames(2)
	Clock.skip_to_hour(7.0); await frames(2)
	print("   creature still there=", is_instance_valid(c2) and c2.is_inside_tree())

	print("10. archive screen")
	print(hud._archive_bbcode())

	print("11. save and load")
	var enc2 = ship.get_node("Enclosure")
	var sg = root.get_node("SaveGame")
	Clock.skip_to_hour(7.0); await frames(2)
	var cs = creature()
	cs.recovery = 42.0
	var found_before = cs.found_position
	sg.save()
	var day_before = Clock.day
	var rescues_before = Ar.data.puffin.rescues
	Ar.data = {}
	enc2.has_nook = false
	Clock.day = 99
	sg.load_into(scene)
	await frames(3)
	print("   day restored=", Clock.day == day_before, " rescues restored=", Ar.data.puffin.rescues == rescues_before, " nook restored=", enc2.has_nook, " creatures=", get_nodes_in_group("creature").size(), " recovery=", creature().recovery, " found ok=", creature().found_position.is_equal_approx(found_before))
	print("   goal: ", goal())
	quit()
