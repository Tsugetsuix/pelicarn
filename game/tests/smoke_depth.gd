extends SceneTree
# Headless check of milestone 5: tools, new rooms and crew, honours and the ending.
# Run from the game folder:
#   godot --headless --path . --script res://tests/smoke_depth.gd
var scene; var player; var ship; var hud
var Ev; var Ar; var Pr; var Clock
var failures := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func _initialize():
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://pelicarn_save.json"))
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn"); hud = scene.get_node("HUD")
	Ev = root.get_node("Events"); Ar = root.get_node("Archive"); Pr = root.get_node("Progress"); Clock = root.get_node("GameClock")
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

func run():
	await frames(10)
	var Goals = load("res://scripts/world/goals.gd")
	var DB = load("res://scripts/data/species_db.gd")
	var Up = load("res://scripts/data/upgrades_db.gd")

	print("1. tools: a medium creature needs the carry crate")
	var gull = scene.get_node("WildIslands/gullrock")
	var eider = gull.spawn("eider")
	await frames(2)
	# Loose creatures wander; calm this one so the test looks at tools, not catching.
	if eider.get("brain"):
		eider.brain.settle()
	# Healthy wild animals nearby could take the focus; this test is about tools.
	for a in get_nodes_in_group("wildlife"):
		a.queue_free()
	await frames(2)
	await goto(eider.global_position + Vector3(0, 0.3, 1.4), 0.0)
	# Keep it right in front of us (it may have shuffled or the slope moved us).
	eider.brain.settle()
	eider.global_position = player.global_position + Vector3(0, -0.3, -1.2)
	await frames(4)
	print("   prompt: ", player._prompt, " focus: ", player.get("_focused"))
	check(player._prompt.contains("carry crate"), "prompt names the missing tool")
	await press("interact")
	check(player.carried == null, "can't pick it up without the crate")
	check(eider.has_node("CarryGear") and not eider.get_node("Basket").visible, "medium creature sits in a crate")
	Pr.supplies = 50; Pr.reputation = 4; Pr.changed.emit()
	check(Pr.build("carry_crate"), "build carry crate")
	await frames(3)
	await press("interact")
	# Its injury case comes first: the first aid (smoke_injuries.gd covers the games).
	check(eider.in_aid and eider.field_aid.open_ui() != null, "E starts the eider's first aid (%s)" % eider.injury)
	if eider.field_aid.open_ui():
		eider.field_aid.open_ui().simulate(0.8)
	await frames(3)
	check(player.carried == eider, "picked up with the crate")
	await press("interact")
	await frames(2)
	if player.carried != null:
		# No room in front (rock, slope): turn around and try again.
		player.visual.rotation.y += PI
		await press("interact")
		await frames(2)
	check(player.carried == null and eider.carrier == null, "put the eider down")
	check(Pr.why_not("lure_satchel").begins_with("Needs reputation"), "lure satchel needs reputation: " + Pr.why_not("lure_satchel"))

	print("2. binoculars")
	check(eider.get_node_or_null("Beacon") == null or not eider.get_node("Beacon").visible, "no marker before binoculars")
	Pr.build("binoculars")
	await frames(3)
	if not (eider.get_node_or_null("Beacon") != null and eider.get_node("Beacon").visible):
		print("   eider state=", eider.state, " registered=", eider.registered, " carrier=", eider.carrier, " carried=", player.carried)
	check(eider.get_node_or_null("Beacon") != null and eider.get_node("Beacon").visible, "marker over the wild creature")

	print("3. rooms and crew")
	check(not ship.get_node("AftDeck").visible, "no aft deck yet")
	check(ship.get_node("Deck/RailBack").visible, "back rail in place")
	Pr.reputation = 6; Pr.changed.emit()
	check(Pr.build("sick_bay"), "build sick bay")
	check(Pr.build("enclosure_3"), "build third enclosure")
	check(Pr.build("map_room"), "build map room")
	await frames(3)
	check(ship.get_node("AftDeck").visible and not ship.get_node("Deck/RailBack").visible, "aft deck replaces the back rail")
	check(ship.get_node("EnclosureC") in get_nodes_in_group("enclosure"), "third enclosure usable")
	var ada = ship.get_node("SickBay/Ada")
	await goto(ada.global_position + Vector3(0, 0.3, -1.4), PI)
	check(ship.is_aboard(player), "the aft deck counts as aboard")
	check(ship.is_aboard_point(ship.to_global(Vector3(0, 9, 84))), "the back of the aft deck counts as aboard")
	check(ship.is_aboard_point(ship.get_node("EnclosureC").global_position + Vector3(0, 1, 0)), "the third pen is aboard")
	print("   ada prompt: ", player._prompt)
	await press("interact"); await close_dialogue()
	check(Pr.job("ada").state == "active", "Ada gives her job")
	print("   goal: ", Goals.current(self))
	var agnes = gull.get_node("Guide")
	await goto(agnes.global_position + Vector3(0, 0.3, -1.4), PI)
	await press("interact"); await close_dialogue()
	check(Pr.job("ada").state == "ready", "Agnes hands over the salve")
	var before: int = Pr.supplies
	await goto(ada.global_position + Vector3(0, 0.3, -1.4), PI)
	await press("interact"); await close_dialogue()
	check(Pr.job("ada").state == "done" and Pr.supplies == before + 3, "Ada pays for the salve")
	var juno = ship.get_node("MapRoom/Juno")
	await goto(juno.global_position + Vector3(0, 0.3, -1.4), PI)
	await press("interact"); await close_dialogue()
	check(Pr.job("juno").state == "active", "Juno gives her job")
	hud._open_map(); await frames(2)
	var texts: Array = hud._map_list.find_children("*", "Label", true, false).map(func(l): return l.text)
	check(texts.any(func(t): return t.contains("Juno's chart")), "map shows Juno's charts")
	hud._close_map()

	print("4. honours, sea charts and the ending")
	check(Up.rank_for(0) == "Deckhand" and Up.rank_for(16) == "Warden", "ranks by reputation")
	var ended := [false]
	Ev.ending_reached.connect(func(): ended[0] = true)
	for id in ["fog_lantern", "steam_boiler", "brass_plating", "storm_sails"]:
		Pr.reputation = 20; Pr.supplies = 100
		Pr.build(id)
	var all: Array = DB.all_ids()
	# Completion is discovering every species (not helping each one home).
	for id in all:
		if id != "puffin":
			Ar.discover(id)
	Pr.check_milestones()
	check(Pr.charted.size() == 4 and "hearthwater" not in Pr.charted, "four seas charted, home sea waits for the puffin")
	check(not Pr.completed, "not complete with one species left")
	Ar.discover("puffin")
	Pr.check_milestones()
	await frames(2)
	check(Pr.completed and ended[0], "ending reached")
	check(Pr.charted.size() == 5, "all seas charted")
	await close_dialogue()
	print("   goal: ", Goals.current(self))
	print("   counters: ", hud._counters_label.text)
	print(hud._archive_bbcode().split("\n").slice(0, 4))

	print("5. save and load")
	var sg = root.get_node("SaveGame")
	sg.save()
	Pr.reset()
	sg.load_into(scene)
	await frames(4)
	check(Pr.completed and Pr.charted.size() == 5 and Pr.is_built("sick_bay"), "ending, charts and rooms saved")
	check(ship.get_node("AftDeck").visible, "aft deck back after loading")
	print("FAILURES ", failures)
	quit()
