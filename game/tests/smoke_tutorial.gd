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
## Every toast / stamp text and Wren line shown during the run (round 8 T1).
var texts: Array = []


func _initialize():
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://tutorial_test_%d.json" % OS.get_process_id()
	if saves.has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.save_path))
	Tut = root.get_node("Tutorial")
	Tut.guide_enabled = true  # off by default in --script runs
	Tut.reset()
	Goals = load("res://scripts/world/goals.gd")
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn"); hud = scene.get_node("HUD")
	Ev = root.get_node("Events"); Ar = root.get_node("Archive"); Clock = root.get_node("GameClock")
	Tut.step_completed.connect(func(s): completed.append(s.id); print("  [step done] ", s.id))
	Tut.tip_requested.connect(func(t): tips.append(t.id); print("  [tip] ", t.id))
	Tut.chatter.connect(func(who, line): chatter += 1; texts.append("say: " + str(line)))
	Ev.message.connect(func(t): texts.append("toast: " + str(t)))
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


func guide():
	return Tut.guide()


func archivist_hidden() -> bool:
	var a = ship.get_node("Archivist")
	return not a.visible and not a.is_in_group("interactable")


## On solid, dry ground (not floating, not sunk in).
func on_ground(n: Node3D) -> bool:
	var from := n.global_position + Vector3.UP * 1.0
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0)
	var ex: Array[RID] = []
	for p in get_nodes_in_group("player"):
		ex.append(p.get_rid())
	q.exclude = ex
	var hit := n.get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and absf(hit.position.y - n.global_position.y) < 0.35 and n.global_position.y > 0.1


## Keeps the player a few metres behind Wren until cond() is true (or time is up).
func follow_wren(cond: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not cond.call():
		var g = guide()
		if g == null or Time.get_ticks_msec() > end:
			return false
		var back: Vector3 = g.global_basis.z
		back.y = 0.0
		var spot: Vector3 = g.global_position + back.normalized() * 3.0 + Vector3.UP * 0.4
		if player.global_position.distance_to(spot) > 2.0:
			player.global_position = spot
			player.velocity = Vector3.ZERO
		await wait(0.25)
	return true


func run():
	await wait(1.2)
	check(Tut.is_active() and Tut.current_step().id == "move", "fresh game starts at the first step")
	check(hud._tutorial_cards.state().step == "Find your feet", "the first step shows its keys as one hint line (%s)" % hud._tutorial_cards.state())
	var g = guide()
	check(g != null, "a new game starts with Wren walking with you")
	check(g != null and g.global_position.distance_to(player.global_position) < 4.0, "she stands beside the player")
	check(player.global_position.distance_to(ship.to_global(Vector3(-0.9, 1.5, -46.0))) < 2.0, "the player starts at the foot of the beak ramp (%s)" % player.global_position)
	check(g != null and on_ground(g), "Wren stands on the ground")
	check(archivist_hidden(), "the ship's own Wren is hidden while she walks with you (never two Wrens)")
	await wait(1.0)
	check(chatter >= 1, "Wren says hello as subtitles (no blocking dialogue)")
	check(not Ev.ui_open, "the hello does not block input")
	check(Goals.current(self).begins_with("Walk with Wren"), "the goal says to walk with Wren (%s)" % Goals.current(self))
	var c = creature()
	check(c != null and c.injury == "hurt_wing", "the first puffin has a hurt wing")

	print("0. skip, and a save loaded mid-opening")
	Tut.skip()
	await frames(3)
	check(guide() == null and not archivist_hidden(), "skip() sends Wren away and brings the ship's Wren back")
	Tut.reset()
	Tut.play_time = 100.0  # like a save loaded part way through the opening
	await wait(1.2)
	g = guide()
	check(g != null and g.beat == g.Beat.LEAD and g.global_position.distance_to(player.global_position) < 12.0,
		"a save loaded mid-opening brings her back near the player, ready to lead (%s)" % (g.beat if g else -1))
	Tut.dismiss_guide()
	Tut.reset()
	await wait(1.2)
	g = guide()
	check(g != null and g.beat == g.Beat.GREET, "a new game starts with her hello again")

	print("1. move")
	Input.action_press("move_forward")
	for i in 400:
		await physics_frame
		if Tut._moved > 6.0:
			break
	Input.action_release("move_forward")
	Tut._looked = 1.0  # mouse motion can't be faked headless with a captured mouse
	check(await reach("find"), "moving completes the first step")

	print("2. Wren leads the way")
	# Round 5 video review: no free discoveries while she greets and leads.
	var found_before: Array = SpeciesDB.all_ids().filter(func(id): return Ar.is_discovered(id))
	var found_order: Array = []
	root.get_node("Wildlife").discovered.connect(func(id: String) -> void: found_order.append(id))
	check(Tut.discovery_held("herring_gull") and Tut.discovery_held("puffin"), "nothing can be discovered while Wren greets and leads")
	c.brain.settle(120.0)
	var lead_ok = await follow_wren(func(): return guide() != null and guide().beat >= guide().Beat.LEAD, 12.0)
	check(lead_ok, "after the hello she leads")
	g = guide()
	var d0: float = g.global_position.distance_to(c.global_position)
	await follow_wren(func(): return false, 3.0)
	check(g.global_position.distance_to(c.global_position) < d0 - 3.0, "she walks towards the hurt puffin (%.1f -> %.1f m)" % [d0, g.global_position.distance_to(c.global_position)])
	check(on_ground(g), "walking on the ground, not floating or sunk in (%s)" % g.global_position)
	# Round 5 video review: she stands and faces you while a line is read.
	g._queue.append("Mind the rocks here, they're slippery when wet.")
	await follow_wren(func(): return g._talk_t > 0.0, 6.0)
	await wait(0.4)
	check(g._talk_t > 0.0 and g.move_speed == 0.0, "she stands still while her line is read (%.1f s left, speed %.1f)" % [g._talk_t, g.move_speed])
	var OD = load("res://scripts/data/opening_db.gd")
	check(is_equal_approx(OD.line_seconds("Shh."), OD.LINE_MIN) and OD.line_seconds("x".repeat(60)) > 3.9, "lines get their reading time")
	# Fall behind: she waits, turns to you, and the marker shows her.
	var back: Vector3 = g.global_position + (ship.global_position - g.global_position).normalized() * 18.0
	await goto(Vector3(back.x, g.global_position.y + 1.0, back.z), 0.0)
	await wait(1.5)
	check(g.waiting, "she waits when you fall behind")
	check(Goals.target(self) == g, "the marker points at Wren while she waits")
	c.brain.settle(120.0)
	var at_puffin = await follow_wren(func(): return guide().beat >= guide().Beat.SNEAK, 45.0)
	check(at_puffin, "she leads you to the puffin")
	var found_lead: Array = SpeciesDB.all_ids().filter(func(id): return Ar.is_discovered(id) and id not in found_before)
	check(found_lead.is_empty(), "nothing was added to the notebook on the walk (%s)" % [found_lead])
	check(not Tut.discovery_held("puffin") and (Ar.is_discovered("puffin") or Tut.discovery_held("herring_gull")),
		"at the puffin only the puffin can be discovered first")
	print("   Wren at ", g.global_position, " puffin at ", c.global_position)
	check(g.global_position.distance_to(c.global_position) < 12.0, "and stops near it (%.1f m)" % g.global_position.distance_to(c.global_position))
	await wait(1.0)
	check(g.anim == "crouch", "she crouches near the puffin (%s)" % g.anim)
	check(on_ground(g), "crouching on the ground")
	c.brain.settle(120.0)
	await goto(c.global_position + Vector3(0, 0.3, 6.0), 0.0)
	check(await reach("sneak"), "seeing the hurt puffin completes 'find' (%s)" % Tut.current_step().get("id", ""))
	check(Ar.is_discovered("puffin"), "seeing it discovers the puffin")
	check(not found_order.is_empty() and found_order[0] == "puffin", "the hurt puffin is the first species discovered (%s)" % [found_order])

	print("3. creep up and toss a treat")
	c.brain.settle(120.0)
	Input.action_press("crouch")
	await wait(0.6)
	Input.action_release("crouch")
	check(await reach("treat"), "crouching near it completes 'sneak'")
	check(g.beat == g.Beat.TREAT, "Wren moves on to the treat")
	c.brain.settle(120.0)
	await goto(c.global_position + Vector3(0, 0.3, 5.0), 0.0)  # facing the puffin (-z)
	await press("toss")
	await wait(1.0)
	check(await reach("pick_up"), "a treat near it completes 'treat'")
	check(g.beat == g.Beat.AID, "Wren moves on to the first aid")

	print("4. first aid")
	c.brain.settle()
	await goto(c.global_position + Vector3(0, 0.3, 1.4), 0.0)
	check(target_is(c), "now the marker points at the puffin")
	await press("interact")
	# The puffin's injury case: a hurt wing, folded and splinted first.
	check(c.in_aid and c.field_aid.open_ui() != null and c.field_aid.open_ui().game == "splint", "E starts the first aid (fold the wing)")
	check(player.carried == null, "not carried during the first aid")
	check(g.global_position.distance_to(c.global_position) < 12.0, "Wren is close by during the first aid")
	if c.field_aid.open_ui():
		c.field_aid.open_ui().simulate(0.9)
	await frames(3)
	check(player.carried == c, "picked up")
	check(await reach("to_wren"), "picking up completes 'pick_up'")
	await wait(0.5)
	check(g.beat == g.Beat.RETURN, "Wren heads back to the ship")
	check(Goals.target(self) == g, "marker points at Wren while carrying")
	# Round 8 (B2): put down again, Wren waits by it and the goal says pick it up.
	player.drop()
	await wait(1.0)
	check(c.carrier == null and c.aided, "put down on the ground, still aided")
	check(g.beat == g.Beat.RETURN and not g._said.has("registered"), "Wren stays in the return beat")
	check(Goals.current(self).contains("Pick up"), "goal says to pick it up (%s)" % Goals.current(self))
	check(Goals.target(self) == c, "marker points at the puffin")
	await wait(3.0)
	check(g.global_position.distance_to(c.global_position) < 10.0, "Wren waits by it (%.1f m)" % g.global_position.distance_to(c.global_position))
	await goto(c.global_position + Vector3(0, 0.3, 1.2), 0.0)
	await press("interact")
	check(player.carried == c, "picked up again")

	print("5. back aboard with Wren")
	var aboard = await follow_wren(func(): return c.registered, 90.0)
	check(aboard, "she walks back up the beak ramp with you and adds the puffin to the archive")
	check(ship.is_aboard_point(g.global_position), "she is aboard (%s)" % ship.to_local(g.global_position))
	check(Ar.is_registered("puffin"), "the puffin is in the archive")
	check(await reach("enclosure"), "registering completes 'to_wren'")
	# Round 3 playtest (B5): before the pen she shows the treatment table.
	await wait(0.5)
	check(g.beat == g.Beat.TABLE, "aboard, Wren points to the treatment table first (beat %d)" % g.beat)
	var table = ship.get_node("TreatTableHead")
	check(Goals.target(self) == table and Goals.current(self).contains("treatment table"),
		"the goal and marker point at the table (%s)" % Goals.current(self))
	check(not Tut.step_relevant(Tut.current_step()), "the pen hint waits while she shows the table")
	var at_table = await follow_wren(func(): return guide()._path.is_empty() and guide()._path_key == "table", 30.0)
	check(at_table and g.global_position.distance_to(table.global_position) < 4.0,
		"she waits by the table (%.1f m)" % g.global_position.distance_to(table.global_position))
	await goto(table.global_position + ship.global_basis.x * 1.3 + Vector3.UP * 0.3, ship.global_rotation.y + PI / 2.0)
	await wait(0.3)
	if player._focused != table:
		table.interact(player)  # as pressing E does, if the facing is off
	else:
		await press("interact")
	check(c.in_treatment and table.open_ui() != null, "laying it on the table starts the treatment")
	if table.open_ui():
		table.open_ui().simulate(0.8)
	await wait(0.6)
	check(c.treatments == 1 and player.carried == c, "treated and handed back")
	check(g.beat == g.Beat.TABLE and Tut.step_relevant(Tut.current_step()), "then the pen hint is back")
	var p = Goals.target(self)
	check(p != null and p.is_in_group("enclosure"), "marker points at a free enclosure")
	var at_pen = await follow_wren(func(): return guide()._path.is_empty() and guide()._path_key == "pen", 30.0)
	check(at_pen, "she walks to the free pen")
	check(on_ground(g), "standing on the deck (%s)" % ship.to_local(g.global_position))
	var enc = p
	check(g.global_position.distance_to(enc.global_position) < 9.0, "she waits by the pen (%.1f m)" % g.global_position.distance_to(enc.global_position))

	print("6. enclosure and feeding")
	# From here the clue counts must come from the clue spots only: stop the
	# wild puffins (watching them on the walk may already have given notes).
	root.get_node("Wildlife").enabled = false
	if Ar.data.has("puffin"):
		Ar.data.puffin.notes.clear()
	await goto(enc.global_position + Vector3(0, 0.2, -3.0), 0.0)
	await press("interact")
	check(c.enclosure != null, "put in the enclosure")
	check(await reach("feed"), "enclosure completes 'enclosure'")
	await wait(0.5)
	check(g.beat == g.Beat.PEN, "Wren tells you to feed it (beat %d, fed %s, bowl %s)" % [g.beat, c.fed_today, enc.settings.get("bowl", "")])
	check(target_is(enc.get_node("FoodCrate")), "marker points at the food crate")
	enc.use_station("food")
	check(await reach("clues"), "feeding completes 'feed'")
	# Watching wild puffins on the walk may already have given a note.
	check(Tut.current_progress().ends_with("/2"), "clue progress counts to 2 (got %s)" % Tut.current_progress())

	print("7. hand-off")
	await wait(0.5)
	# Round 6: fed but no water yet, so she stays and asks for the water.
	if enc.settings.get("basin", "") != "sea":
		check(guide() != null and guide().beat == g.Beat.PEN and guide()._said.has("water"), "fed, no water: Wren stays and asks for seawater")
		enc.set_option("basin", "sea")
		await wait(0.5)
	check(guide() != null and guide().beat == g.Beat.HANDOFF, "after dinner Wren says goodbye")
	var said_before := chatter
	var gone := false
	for i in 200:
		if guide() == null:
			gone = true
			break
		await wait(0.25)
	check(chatter > said_before, "her goodbye lines show as subtitles")
	check(gone, "she walks off into the ship and is gone")
	await frames(3)
	check(not archivist_hidden(), "the ship's own Wren is back at her desk")
	Tut.reset()
	Tut._caught_up = false
	await wait(1.2)
	check(guide() == null, "a game already past the first aid never brings her back")
	check(Tut.is_active() and Tut.current_step().id == "clues", "and the tutorial picks up at the clues (%s)" % Tut.current_step().get("id", ""))

	print("5. clues")
	var gt = Goals.target(self)
	check(gt == null or not gt.has_method("is_found"), "no marker leads to the clues: watch or search (%s)" % gt)
	var clues = scene.get_node("Clues")
	for n in ["ShelterClue", "BathClue"]:
		var cl = clues.get_node(n)
		await goto(cl.global_position + Vector3(0, 0.3, 1.5), 0.0)
		await press("interact"); await close_dialogue()
	check(await reach("stations"), "two clues complete 'clues'")

	print("6. stations")
	for pick in [["nook", "burrow"], ["basin", "sea"], ["lamp", "dusk"]]:
		enc.set_option(pick[0], pick[1])
	check(await reach("release"), "matching the notes completes 'stations'")

	print("7. sleep and care")
	var hammock = ship.get_node("Hammock")
	await goto(hammock.global_position + Vector3(0, 0.3, 1.3), 0.0)
	# Round 3 playtest (B11): no sleeping through the day.
	Clock.time_of_day = 10.0
	var day_before: int = Clock.day
	await press("interact")
	await frames(3)
	check(Clock.day == day_before and Clock.time_of_day < 11.0, "the hammock won't skip the day at 10:00")
	var sh: Dictionary = hud.feed.shown
	print("   shown on screen so far: ", sh)
	check(int(sh.toast) + int(sh.stamp) <= 10, "the first rescue shows at most 10 toasts and stamps (round 8 T1): %s" % [sh])
	check(hammock.get_prompt().contains("18:00"), "its prompt says when you can sleep (%s)" % hammock.get_prompt())
	# The first dark night teaches the lantern key (hint line, once).
	var hap = root.get_node("Happenings")
	var night_was = hap.today.get("night", "moonlit")
	hap.today["night"] = "cloudy"
	Clock.time_of_day = 21.0
	check(Tut._tip_lantern(), "a cloudy night aboard brings the lantern tip")
	player.lantern_on = true
	check(not Tut._tip_lantern(), "not once the lantern is lit")
	player.lantern_on = false
	hap.today["night"] = night_was
	await press("interact")
	await frames(3)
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

	print("8. release")
	await goto(c.global_position + Vector3(0, 0.3, 1.4), 0.0)
	await press("interact")
	check(player.carried == c, "carrying for release")
	# Anywhere on its island will do, not just where it was found.
	await goto(c.found_position + Vector3(12, 0.3, -6), 0.0)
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
	print("MESSAGES ", texts.size())
	for t in texts:
		print("   ", t)
	print("FAILURES ", failures)
	quit(failures)
