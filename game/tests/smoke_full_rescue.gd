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

func creature(species := "puffin"):
	for c in get_nodes_in_group("creature"):
		if c.species_id == species:
			return c
	return null

func goal():
	return load("res://scripts/world/goals.gd").current(self)

func run():
	await frames(10)
	print("   goal: ", goal())
	var c = creature()
	print("0. looks: model anims=", c.anim.get_animation_list() if c.anim else "none", " playing=", c.anim.current_animation if c.anim else "")
	print("   puffin asleep at 23:00=", c.is_sleep_time(23.0), " at 10:00=", c.is_sleep_time(10.0))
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
	var enc = ship.get_node("EnclosureA")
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
		if not b.disabled and b.text.begins_with("Build Second"):
			b.pressed.emit()
	await frames(2)
	hud._close_workshop()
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
	await goto(h.global_position + Vector3(0, 0.3, 1.4), 0.0)
	await press("interact")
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
	quit()
