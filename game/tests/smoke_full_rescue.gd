extends SceneTree
# Headless playtest across all five islands with a dedicated save. Run from the repo root:
#   godot --headless --path game --script res://tests/smoke_full_rescue.gd
var scene; var player; var ship; var hud
var Ev; var Ar; var Clock

func _initialize():
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://rescue_test_%d.json" % OS.get_process_id()
	if saves.has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.save_path))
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

func creature(species := "puffin"):
	for c in get_nodes_in_group("creature"):
		if c.species_id == species:
			return c
	return null

func goal():
	return load("res://scripts/world/goals.gd").current(self)

## Injury cases: E on a hurt animal starts its first aid; finish it the way a
## player would (simulated score) and it lands in the hands.
func first_aid(c, score := 0.8):
	await frames(2)
	if c == null or not c.in_aid:
		return
	var ui = c.field_aid.open_ui()
	print("   first aid: case=", c.injury, " game=", ui.game if ui else "none")
	if ui:
		ui.simulate(score)
	await frames(3)

func run():
	await frames(10)
	print("   goal: ", goal())
	var c = creature()
	print("0. looks: model anims=", c.anim.get_animation_list() if c.anim else "none", " playing=", c.anim.current_animation if c.anim else "")
	print("   puffin asleep at 23:00=", c.is_sleep_time(23.0), " at 10:00=", c.is_sleep_time(10.0))
	print("1. pick up. prompt before: ", player._prompt)
	c.brain.settle()  # loose and skittish: tests/smoke_creatures.gd covers catching
	await goto(c.global_position + Vector3(0, 0.3, 1.4), 0.0)
	print("   prompt: ", player._prompt)
	check(c.injury == "hurt_wing", "the first puffin has a hurt wing (%s)" % c.injury)
	check("wing" in str(player._prompt), "the prompt names the first aid")
	await press("interact")
	check(c.in_aid and c.field_aid.open_ui() != null and c.field_aid.open_ui().game == "splint", "E starts the splint first aid")
	check(player.carried == null, "not carried before the first aid")
	await first_aid(c)
	check(player.carried == c and c.aided, "carried after the first aid")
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
	var enc = ship.get_node("EnclosureA")
	for st in ["FeedingBowl", "NookSpot", "Basin", "LampPost"]:
		var node = enc.get_node(st)
		await goto(node.global_position + Vector3(0, 0.3, 1.3), 0.0)
		print("   ", st, " prompt: ", player._prompt)
		await press("interact")
		if st != "FeedingBowl":
			# Care stations open a list of options to pick from.
			print("   picker open=", hud._options_panel.visible, " options=", hud._options_list.find_children("*", "Button", true, false).size())
			var pick = {"NookSpot": ["nook", "burrow"], "Basin": ["basin", "sea"], "LampPost": ["lamp", "dusk"]}[st]
			enc.set_option(pick[0], pick[1])
			hud.close_options()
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
	c2.brain.settle()
	await goto(c2.global_position + Vector3(0, 0.3, 1.4), 0.0)
	await press("interact")
	await first_aid(c2)
	await goto(Vector3(1.2, 8.2, 64), -PI / 2)
	await press("interact"); await close_dialogue()

	print("9. neglect")
	await goto(Vector3(0, 8.2, 107), 0.0)
	await press("interact")
	Clock.skip_to_hour(7.0); await frames(2)
	Clock.skip_to_hour(7.0); await frames(2)
	print("   creature still there=", is_instance_valid(c2) and c2.is_inside_tree())

	print("9b. progression")
	var Pr = root.get_node("Progress")
	var bramble_locked = ship.find_anchor("bramble_isle")
	ship.travel_to(bramble_locked)
	print("   locked: traveling=", ship.traveling, " reason=", bramble_locked.locked_reason())
	print("   supplies=", Pr.supplies, " rep=", Pr.reputation, " encB active=", ship.get_node("EnclosureB") in get_nodes_in_group("enclosure"))
	print("   goal: ", goal())
	var nell = ship.get_node("Nell")
	await goto(nell.global_position + Vector3(0, 0.3, 1.4), 0.0)
	print("   nell prompt: ", player._prompt)
	await press("interact"); await close_dialogue()
	print("   nell job=", Pr.job("nell").state, " goal: ", goal())
	for jp in ship.get_node("JobPoints").get_children():
		await goto(jp.global_position + Vector3(0, 0.3, 1.2), 0.0)
		print("   ", jp.name, " prompt: ", player._prompt)
		await press("interact")
	await goto(nell.global_position + Vector3(0, 0.3, 1.4), 0.0)
	await press("interact"); await close_dialogue()
	print("   nell job=", Pr.job("nell").state, " supplies=", Pr.supplies)
	var wood = scene.get_node("Driftwood")
	await goto(wood.global_position + Vector3(0, 0.3, 1.4), 0.0)
	print("   driftwood prompt: ", player._prompt)
	await press("interact")
	print("   supplies=", Pr.supplies, " driftwood again: ", wood.get_prompt())
	print("   goal: ", goal())
	var bench = ship.get_node("Workbench")
	await goto(bench.global_position + Vector3(0, 0.3, 1.4), 0.0)
	print("   bench prompt: ", player._prompt)
	await press("interact"); await frames(3)
	print("   workshop open=", hud._workshop_panel.visible)
	var buttons = hud._workshop_list.find_children("*", "Button", true, false)
	print("   workshop buttons=", buttons.size(), " enabled=", buttons.filter(func(b): return not b.disabled).map(func(b): return b.text))
	Pr.supplies = 20; Pr.reputation = 3; Pr.changed.emit()
	await frames(2)
	for b in hud._workshop_list.find_children("*", "Button", true, false):
		if not b.disabled and b.text.begins_with("Order Second"):
			b.pressed.emit()
	await frames(2)
	hud._close_workshop()
	# Ship parts are built overnight by Nell (UpgradesDB.FINISH_HOUR); skip the night's work.
	check(Pr.order == "enclosure_2", "the workbench orders the second enclosure")
	Pr.finish_order()
	for id in ["galley", "crows_nest", "fog_lantern"]:
		print("   build ", id, ": ", Pr.build(id))
	print("   built=", Pr.built, " supplies=", Pr.supplies, " steam: ", Pr.why_not("steam_boiler"))
	print("   encB active=", ship.get_node("EnclosureB") in get_nodes_in_group("enclosure"), " bo interactable=", ship.get_node("Galley/Bo") in get_nodes_in_group("interactable"), " lantern visible=", ship.get_node("FogLantern").visible)
	var bo = ship.get_node("Galley/Bo")
	await goto(bo.global_position + Vector3(0, 0.3, 1.4), 0.0)
	await press("interact"); await close_dialogue()
	print("   bo job=", Pr.job("bo").state, " goal: ", goal())
	var maren = scene.get_node("Fisher")
	await goto(maren.global_position + Vector3(0, 0.3, -1.4), PI)
	print("   maren prompt: ", player._prompt)
	await press("interact"); await close_dialogue()
	print("   bo job=", Pr.job("bo").state)
	await goto(bo.global_position + Vector3(0, 0.3, 1.4), 0.0)
	await press("interact"); await close_dialogue()
	print("   bo job=", Pr.job("bo").state, " supplies=", Pr.supplies)
	hud._open_map(); await frames(2)
	print("   map: ", hud._map_list.find_children("*", "Button", true, false).map(func(b): return b.text + (" (disabled)" if b.disabled else "")))
	hud._close_map()
	Clock.skip_to_hour(7.0); await frames(2)
	print("   next morning: nell job=", Pr.job("nell").state, " driftwood: ", wood.get_prompt())

	print("10. fly to Bramble Isle")
	await goto(Vector3(0, 8.2, 100), 0.0)
	var bramble = ship.find_anchor("bramble_isle")
	Engine.time_scale = 10.0
	ship.travel_to(bramble)
	await frames(5)
	print("   riding=", player.riding, " goal: ", goal())
	await ship.voyage_finished
	Engine.time_scale = 1.0
	await frames(5)
	print("   arrived. anchor=", ship.current_anchor.island_id, " riding=", player.riding, " aboard=", ship.is_aboard(player), " player=", player.global_position)
	print("   goal: ", goal())

	print("10b. hedgehog rescue")
	var h = creature("hedgehog")
	h.brain.settle()
	await goto(h.global_position + Vector3(0, 0.3, 1.4), 0.0)
	await press("interact")
	await first_aid(h)
	print("   carrying hedgehog=", player.carried == h)
	await goto(ship.get_node("Archivist").global_position + Vector3(-1.8, 0.2, 0), -PI / 2)
	await press("interact"); await close_dialogue()
	var encB = ship.get_node("EnclosureB")
	await goto(encB.global_position + Vector3(0, 0.2, 1.0), 0.0)
	await press("interact")
	print("   in enclosure B=", h.enclosure == encB, " goal: ", goal())
	encB.use_station("food")
	print("   after wrong food: fed=", h.fed_today, " right=", h.ate_right_food)
	for cl in ["FoodClue", "ShelterClue", "WaterClue"]:
		var node = scene.get_node("BrambleIsle/Clues/" + cl)
		await goto(node.global_position + Vector3(0, 0.3, 1.5), 0.0)
		await press("interact"); await close_dialogue()
	Clock.skip_to_hour(23.0)
	var bc = scene.get_node("BrambleIsle/Clues/BedtimeClue")
	await goto(bc.global_position + Vector3(0, 0.3, 1.5), 0.0)
	print("   night clue prompt: ", player._prompt)
	await press("interact"); await close_dialogue()
	print("   goal: ", goal())
	Clock.skip_to_hour(7.0); await frames(2)
	print("   day after wrong food: recovery=", h.recovery)
	encB.use_station("food_type")
	encB.use_station("food")
	encB.use_station("nook"); encB.use_station("nook")
	encB.use_station("basin")
	encB.use_station("lamp"); encB.use_station("lamp")
	print("   settings=", encB.settings, " met=", h.needs_met())
	Clock.skip_to_hour(7.0); await frames(2)
	for night in 4:
		if h.recovery >= 100.0:
			break
		encB.use_station("food")
		Clock.skip_to_hour(7.0); await frames(2)
	print("   recovery=", h.recovery, " state=", h.state)
	await goto(h.global_position + Vector3(0, 0.3, 1.4), 0.0)
	await press("interact")
	await goto(h.found_position + Vector3(2, 0.3, 0), 0.0)
	print("   prompt: ", player._prompt)
	await press("interact"); await frames(5)
	print("   hedgehog rescues=", Ar.data.hedgehog.rescues)

	print("10. archive screen")
	print(hud._archive_bbcode())

	print("11. save and load")
	var enc2 = ship.get_node("EnclosureA")
	Ar.data.puffin.rescues = Ar.data.puffin.rescues
	var sg = root.get_node("SaveGame")
	Clock.skip_to_hour(7.0); await frames(2)
	var cs = creature()
	cs.recovery = 42.0
	var found_before = cs.found_position
	sg.save()
	var day_before = Clock.day
	var rescues_before = Ar.data.puffin.rescues
	Ar.data = {}
	enc2.settings.nook = "none"
	Clock.day = 99
	sg.load_into(scene)
	await frames(3)
	print("   day restored=", Clock.day == day_before, " rescues restored=", Ar.data.puffin.rescues == rescues_before, " nook restored=", enc2.settings.nook == "burrow", " ship at=", ship.current_anchor.island_id, " creatures=", get_nodes_in_group("creature").size(), " recovery=", creature().recovery, " found ok=", creature().found_position.is_equal_approx(found_before))
	var Pr2 = root.get_node("Progress")
	var built_before = Pr2.built.duplicate()
	var supplies_before = Pr2.supplies
	sg.save()
	Pr2.reset()
	sg.load_into(scene)
	await frames(3)
	print("   progress restored=", Pr2.built == built_before and Pr2.supplies == supplies_before, " encB active=", ship.get_node("EnclosureB") in get_nodes_in_group("enclosure"))
	print("   goal: ", goal())
	await check_shell_cay()


var failures := 0


func check(ok, label):
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1


func check_shell_cay():
	await frames(12)
	var progress = root.get_node("Progress")
	var save_game = root.get_node("SaveGame")
	var island = scene.get_node("ShellCay")
	var target = ship.find_anchor("shell_cay")
	check(ship.current_anchor.island_id == "bramble_isle" and Ar.data.hedgehog.rescues == 1, "Bramble Isle save")
	ship.travel_to(target)
	check(not ship.traveling and not target.is_reachable(), "boiler gate")
	progress.reputation = 6
	progress.supplies = 8
	check(progress.build("steam_boiler") and progress.supplies == 0, "boiler purchase")
	await goto(ship.global_position + Vector3(0, 8.2, 20), 0)
	hud._open_map()
	await frames(3)
	Engine.time_scale = 8
	for button in hud._map_list.find_children("*", "Button", true, false):
		if button.text.trim_prefix("! ").begins_with("Shell"):
			button.pressed.emit()
	check(ship.traveling, "map departure")
	if not ship.traveling:
		quit(1)
		return
	await ship.voyage_finished
	Engine.time_scale = 1
	await frames(20)
	check(ship.is_aboard(player) and ship.current_anchor == target, "arrival")
	player.global_position = island.global_position + Vector3(0, -18, 0)
	for tick in 45:
		await physics_frame
	check(ship.is_aboard(player) and player.is_on_floor(), "fall recovery at current island")
	await gangway_down()
	await goto(ship.global_position + Vector3(0, 8.2, -17), 0)
	player.camera_pivot.global_rotation = Vector3.ZERO
	Input.action_press("move_forward")
	for tick in 380:
		await physics_frame
		if player.global_position.z < island.global_position.z + 36:
			break
	Input.action_release("move_forward")
	check(player.global_position.distance_to(island.global_position + Vector3(0, 1.5, 36)) < 1.0, "walk down the beak to Shell Cay")
	for side in ["Crab", "Pelican"]:
		var route = island.get_node(side).get_child(-1)
		for sign_node in [route.first, route.second]:
			await goto(sign_node.global_position + Vector3(0, 0.2, 1.1), 0)
			check(player._focused == sign_node, sign_node.title)
			await press("interact")
			await close_dialogue()
	var salvage = island.get_node("Salvage")
	salvage.interact(player)
	salvage.interact(player)
	check(progress.supplies == 2, "one gather")
	for child in ["Lio", "Pelican_shelter", "Pelican_bath", "Crab_shelter", "Crab_bath", "Pelican_bedtime", "Crab_bedtime"]:
		var spot = island.get_node(child)
		if child.ends_with("bedtime"):
			check(not spot.is_active(), "hidden in daylight")
			Clock.skip_to_hour(19 if child == "Pelican_bedtime" else 21)
		await goto(spot.global_position + Vector3(0, 0.2, 1.1), 0)
		check(player._focused == spot, child)
		await press("interact")
		await close_dialogue()
	var ids = ["brown_pelican", "hermit_crab"]
	for i in 2:
		var c = creature(ids[i])
		var trail = island.get_node("Pelican" if i == 0 else "Crab").get_child(-1)
		check(trail.visible and trail.patient == c, "rescue trail")
		await goto(c.global_position + Vector3(0, 0.3, 1.2), 0)
		await press("interact")
		await first_aid(c)
		check(player.carried == c, "pickup")
		await goto(ship.get_node("Archivist").global_position + Vector3(-1.8, 0.2, 0), -PI / 2)
		await press("interact")
		await close_dialogue()
		check(c.registered and Ar.has_note(ids[i], "bath"), "intake and research")
		if i == 1:
			await goto(ship.get_node("EnclosureA").global_position + Vector3(2, 0.2, 1.1), 0)
			await press("interact")
			check(c.enclosure == null, "occupied pen protected")
			await press("interact")
		var pen = ship.get_node("EnclosureA" if i == 0 else "EnclosureB")
		await goto(pen.global_position + Vector3(0, 0.2, 1.1), 0)
		await press("interact")
		check(c.enclosure == pen, "drop")
		for setting in ["food", "nook", "basin", "lamp"]:
			var need_id = SpeciesDB.need_for_setting(ids[i], setting)
			var desired = SpeciesDB.need(ids[i], need_id).value
			for turn in pen.OPTIONS[setting].size():
				if pen.settings[setting] == desired:
					break
				pen.use_station("food_type" if setting == "food" else setting)
		pen.use_station("food")
		check(c.needs_met().size() == 4, "all needs")
	Clock.skip_to_hour(7)
	await frames(4)
	var healed := {}
	for id in ids:
		healed[id] = creature(id).recovery
		check(healed[id] > 40.0, "%s healed a lot in one night with every need met (%d%%)" % [id, int(healed[id])])
	save_game.save()
	save_game.load_into(scene)
	await frames(6)
	for id in ids:
		var c = creature(id)
		check(is_equal_approx(c.recovery, healed[id]) and c.enclosure != null and Ar.knows(id, "shelter"), "saved health, pen and archive")
	for night in 4:
		var all_ready := true
		for id in ids:
			if creature(id).recovery < 100.0:
				all_ready = false
				creature(id).enclosure.use_station("food")
		if all_ready:
			break
		Clock.skip_to_hour(7)
		await frames(5)
	for id in ids:
		var c = creature(id)
		check(c.recovery == 100, "ready")
		await goto(c.global_position + Vector3(0, 0.3, 1.2), 0)
		await press("interact")
		await goto(c.found_position + Vector3(1, 0.3, 0), 0)
		await press("interact")
		check(Ar.data[id].rescues == 1, "release " + id)
	check(progress.reputation == 8 and progress.supplies == 6, "rewards")
	Clock.skip_to_hour(7)
	await frames(8)
	check(creature(ids[0]) != null and creature(ids[1]) != null, "return visits")
	await check_expedition("redrock", "Redrock")
	check(progress.reputation >= 10, "earned plating reputation from rescues")
	check(progress.build("brass_plating"), "build plating with earned supplies")
	await check_expedition("frostbell", "Frostbell")
	check(Ar.species_seen().size() == 10, "ten species recorded")
	var saves = root.get_node("SaveGame")
	saves.save()
	saves.load_into(scene)
	await frames(5)
	check(ship.current_anchor.island_id == "frostbell" and Ar.data.cragling.rescues == 1, "final island and release saved")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.save_path))
	print("FAILURES ", failures)
	quit(failures)


func check_expedition(id: String, node_name: String):
	var island = scene.get_node(node_name)
	var destination = ship.find_anchor(id)
	if id == "redrock":
		check(not ship.find_anchor("frostbell").is_reachable(), "Ice Gate closed")
	await goto(ship.global_position + Vector3(-2, 8.2, 0), 0)
	hud._open_map()
	await frames(3)
	Engine.time_scale = 8
	for button in hud._map_list.find_children("*", "Button", true, false):
		if button.text.trim_prefix("! ") == destination.island_name and not button.disabled:
			button.pressed.emit()
	check(ship.traveling, "depart for " + id)
	if not ship.traveling:
		Engine.time_scale = 1
		return
	await ship.voyage_finished
	Engine.time_scale = 1
	await frames(20)
	check(ship.current_anchor == destination and ship.is_aboard(player), "arrive at " + id)
	await gangway_down()
	await goto(ship.global_position + Vector3(0, 8.2, -17), 0)
	player.camera_pivot.global_rotation = Vector3.ZERO
	Input.action_press("move_forward")
	for tick in 380:
		await physics_frame
		if player.global_position.z < island.global_position.z + 36:
			break
	Input.action_release("move_forward")
	check(player.global_position.distance_to(island.global_position + Vector3(0, 1.5, 36)) < 1.0, "walk ashore at " + id)
	for landmark in ["Guide", "Stores"]:
		await inspect_site(island.get_node(landmark))
	for spawner in island.spawners:
		var species = spawner.species_id
		var route = spawner.get_child(-1)
		check(route.visible, species + " trail")
		await inspect_site(route.first)
		await inspect_site(route.second)
		var patient = creature(species)
		await goto(patient.global_position + Vector3(0, 0.25, 1.1), 0)
		await press("interact")
		await first_aid(patient)
		check(player.carried == patient, species + " pickup")
		await inspect_site(ship.get_node("Archivist"), Vector3(-1.8, 0.2, 0), -PI / 2)
		check(patient.registered, species + " registered")
		var pen = ship.get_node("EnclosureA")
		await goto(pen.global_position + Vector3(0, 0.2, 1.1), 0)
		await press("interact")
		check(patient.enclosure == pen, species + " placed")
		for need_id in SpeciesDB.need_ids(species):
			var need = SpeciesDB.need(species, need_id)
			if not need.known_at_start:
				var site = island.get_node(species + "_" + need_id)
				if site.active_from >= 0:
					Clock.time_of_day = 9
					check(not site.is_active(), species + " clue hidden")
					Clock.time_of_day = site.active_from + 0.5
				await inspect_site(site)
				check(Ar.has_note(species, need_id), species + " observed " + need_id)
			for turn in pen.OPTIONS[need.setting].size():
				if pen.settings[need.setting] == need.value:
					break
				pen.use_station("food_type" if need.setting == "food" else need.setting)
		pen.use_station("food")
		check(patient.needs_met().size() == 4, species + " care")
		Clock.skip_to_hour(7)
		await frames(4)
		var healed_to: float = patient.recovery
		check(healed_to > 40.0, "%s healed a lot in one night with every need met (%d%%)" % [species, int(healed_to)])
		var saves = root.get_node("SaveGame")
		saves.save()
		saves.load_into(scene)
		await frames(18)
		patient = creature(species)
		check(patient.enclosure == pen and is_equal_approx(patient.recovery, healed_to), species + " save")
		check(Ar.unknown_needs(species).is_empty() and Ar.knows(species, "bedtime"), species + " archive")
		# Healing takes about two nights with every need met (round 6), a
		# bit more for long-care species: feed it until it is ready.
		for night in 4:
			if patient.recovery >= 100.0:
				break
			pen.use_station("food")
			Clock.skip_to_hour(7)
			await frames(3)
		await goto(patient.global_position + Vector3(0, 0.3, 1.2), 0)
		await press("interact")
		await goto(patient.found_position + Vector3(1, 0.3, 0), 0)
		await press("interact")
		check(Ar.data[species].rescues == 1, species + " released")


func inspect_site(site, offset := Vector3(0, 0.2, 1.1), yaw := 0.0):
	await goto(site.global_position + offset, yaw)
	check(player._focused == site, "inspect " + site.name)
	await press("interact")
	await close_dialogue()


## The gangway slides out and the chest doors open after docking (gangway.gd).
func gangway_down():
	var g = ship.get_node_or_null("Gangway")
	for tick in 600:
		if g == null or g.deployed >= 1.0:
			return
		await physics_frame
