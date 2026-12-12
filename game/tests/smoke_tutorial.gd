extends SceneTree
# Headless check of the guided first hour (autoload "Tutorial"), the objective
# marker target (Goals.target_point) and the morning summary card.
# Plays the first puffin rescue like smoke_full_rescue.gd and checks that the
# tutorial steps tick off in order. Run from the repo root:
#   godot --headless --path game --script res://tests/smoke_tutorial.gd
var scene; var player; var ship; var hud
var Ev; var Ar; var Clock; var Tut; var Goals
var failures := 0
var completed: Array = []
var tips: Array = []
var chatter := 0


func _initialize():
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://tutorial_test_%d.json" % OS.get_process_id()
	if saves.has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.save_path))
	Tut = root.get_node("Tutorial")
	Tut.reset()
	Goals = load("res://scripts/world/goals.gd")
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn"); hud = scene.get_node("HUD")
	Ev = root.get_node("Events"); Ar = root.get_node("Archive"); Clock = root.get_node("GameClock")
	Tut.step_completed.connect(func(s): completed.append(s.id); print("  [step done] ", s.id))
	Tut.tip_requested.connect(func(t): tips.append(t.id); print("  [tip] ", t.id))
	Tut.chatter.connect(func(who, line): chatter += 1)
	run.call_deferred()


func check(ok, label):
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1


func frames(n):
	for i in n: await process_frame


func wait(seconds: float):
	await create_timer(seconds).timeout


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


func creature(species := "puffin"):
	for c in get_nodes_in_group("creature"):
		if c.species_id == species:
			return c
	return null


## Waits until the tutorial reaches a step (or past it), up to a few seconds.
func reach(step_id: String) -> bool:
	var want: int = Tut.step_ids().find(step_id)
	for i in 40:
		if Tut.index >= want:
			return Tut.index == want
		await wait(0.1)
	return false


func target_is(node) -> bool:
	var p = Goals.target_point(self)
	return p != null and node != null and (p as Vector3).distance_to(node.global_position) < 0.5


func run():
	await wait(1.2)
	check(Tut.is_active() and Tut.current_step().id == "move", "fresh game starts at the first step")
	check(hud._tutorial_cards.state().step != "" or not hud._tutorial_cards.visible, "step card shows")
	await wait(1.0)
	check(chatter >= 1, "Wren's intro plays as chatter (no blocking dialogue)")
	check(not Ev.ui_open, "the intro does not block input")
	var c = creature()
	check(target_is(c), "marker points at the injured puffin")
	check(Goals.target(self) == c, "Goals.target gives the creature node")

	print("1. move and jump")
	Input.action_press("move_forward")
	for i in 400:
		await physics_frame
		if Tut._moved > 6.0:
			break
	Input.action_release("move_forward")
	Tut._looked = 1.0  # mouse motion can't be faked headless with a captured mouse
	check(await reach("jump"), "moving completes the first step")
	await press("jump")
	check(await reach("find"), "jumping completes the jump step")
	await wait(2.5)
	var cards = hud._tutorial_cards
	print("   card: ", cards.state(), " vis=", cards._step_card.visible, " a=", cards._step_card.modulate.a, " pos=", cards._step_card.position, " completing=", cards._completing)
	check(cards.state().step == "An injured puffin", "next step card shows after a step completes")

	print("2. find and pick up")
	c.brain.settle()  # loose creatures are skittish; this test is about the tutorial steps
	await goto(c.global_position + Vector3(0, 0.3, 1.4), 0.0)
	check(await reach("pick_up"), "walking up to the puffin completes 'find'")
	await press("interact")
	check(player.carried == c, "picked up")
	check(await reach("to_wren"), "picking up completes 'pick_up'")
	check(target_is(ship.get_node("Archivist")), "marker points at Wren while carrying")

	print("3. register with Wren")
	await goto(Vector3(1.2, 8.2, 64), -PI / 2)
	await press("interact")
	check(Ev.ui_open and hud.is_dialogue_open(), "Wren's dialogue opens")
	await close_dialogue()
	check(c.registered, "registered")
	check(await reach("enclosure"), "registering completes 'to_wren'")
	var p = Goals.target(self)
	check(p != null and p.is_in_group("enclosure"), "marker points at a free enclosure")

	print("4. enclosure and feeding")
	await goto(Vector3(0, 8.2, 107), 0.0)
	await press("interact")
	check(c.enclosure != null, "put in the enclosure")
	check(await reach("feed"), "enclosure completes 'enclosure'")
	var enc = ship.get_node("EnclosureA")
	check(target_is(enc.get_node("FoodCrate")), "marker points at the food crate")
	enc.use_station("food")
	check(await reach("clues"), "feeding completes 'feed'")
	check(Tut.current_progress() == "0/2", "clue progress starts at 0/2 (got %s)" % Tut.current_progress())

	print("5. clues")
	var clue_target = Goals.target(self)
	check(clue_target != null and clue_target.has_method("is_found"), "marker points at a clue spot")
	var clues = scene.get_node("Clues")
	for n in ["ShelterClue", "BathClue"]:
		var cl = clues.get_node(n)
		await goto(cl.global_position + Vector3(0, 0.3, 1.5), 0.0)
		await press("interact"); await close_dialogue()
	check(await reach("stations"), "two clues complete 'clues'")

	print("6. stations")
	for pick in [["nook", "burrow"], ["basin", "sea"], ["lamp", "dusk"]]:
		enc.set_option(pick[0], pick[1])
	check(await reach("sleep"), "matching the notes completes 'stations'")
	var tp = Tut.target_point()
	check(tp != null and tp.distance_to(ship.get_node("Hammock").global_position) < 0.5, "marker points at the hammock")

	print("7. sleep and care")
	var hammock = ship.get_node("Hammock")
	await goto(hammock.global_position + Vector3(0, 0.3, 1.3), 0.0)
	await press("interact")
	await frames(3)
	check(await reach("care"), "sleeping completes 'sleep' (recovery %d)" % c.recovery)
	check(c.recovery > 0, "patient recovered overnight")
	await wait(0.2)
	check(hud.morning_summary_visible(), "morning summary card after waking")
	var lines: Array = load("res://scripts/world/morning_report.gd").lines(self)
	check(lines.size() >= 2 and lines[-1][0] == "rumour", "morning summary has patient news and a rumour")
	print("   morning: ", lines.map(func(l): return l[1]))
	enc.use_station("food")
	Clock.skip_to_hour(7.0)
	await frames(3)
	check(c.state == 2, "puffin ready")
	check(await reach("release"), "ready completes 'care'")

	print("8. release")
	await goto(c.global_position + Vector3(0, 0.3, 1.4), 0.0)
	await press("interact")
	check(player.carried == c, "carrying for release")
	await goto(c.found_position + Vector3(2, 0.3, 0), 0.0)
	await press("interact")
	await frames(10)
	check(Ar.data.puffin.rescues == 1, "released")
	check(await reach("reward"), "release completes 'release'")
	await wait(9.6)
	check(not Tut.is_active(), "tutorial finished after the reward card")
	check(completed == Tut.step_ids(), "every step completed once, in order: %s" % [completed])
	check("archive" in tips, "archive tip shown")
	await wait(26.0)
	check(tips.size() >= 2, "more one-off tips follow (%s)" % [tips])

	print("9. save, load and new game")
	var d: Dictionary = Tut.to_dict()
	Tut.reset()
	check(Tut.is_active() and Tut.index == 0, "reset() starts over")
	Tut.from_dict(d)
	check(not Tut.is_active() and Tut.tips_seen == d.tips, "from_dict() restores a finished tutorial")
	# An older save without tutorial data, already past the first rescue, skips it quietly.
	Tut.reset()
	Tut._caught_up = false
	await wait(1.2)
	check(not Tut.is_active(), "a save past the first rescue skips the tutorial")
	Tut.reset()
	Tut.skip()
	check(not Tut.is_active() and Tut.skipped, "skip() ends the tutorial")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(root.get_node("SaveGame").save_path))
	print("FAILURES ", failures)
	quit(failures)
