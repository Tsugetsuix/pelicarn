extends SceneTree
# Headless check of the data-driven islands and every catalogue creature.
# Run from the game folder:
#   godot --headless --path . --script res://tests/smoke_wild_islands.gd
var scene; var player; var ship; var hud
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
	run.call_deferred()

func frames(n):
	for i in n: await process_frame

func run():
	await frames(10)
	var DB = load("res://scripts/data/species_db.gd")
	var Islands = load("res://scripts/data/islands_db.gd")
	var Enclosure = load("res://scripts/ship/enclosure.gd")
	var Pr = root.get_node("Progress"); var Ar = root.get_node("Archive"); var Clock = root.get_node("GameClock")
	var ids: Array = DB.all_ids()
	check(ids.size() == 56, "56 species in the game (%d)" % ids.size())

	# Every species: a scene with a model, and needs the enclosure can meet.
	var homes := {}
	for island in Islands.ISLANDS:
		for id in Islands.ISLANDS[island].species:
			check(not homes.has(id), "%s lives on one island" % id)
			homes[id] = island
	var bad := []
	for id in ids:
		var sp: Dictionary = DB.get_species(id)
		if not ResourceLoader.exists(sp.scene):
			bad.append(id + " scene")
		for need_id in DB.need_ids(id):
			var n: Dictionary = DB.need(id, need_id)
			if n.value not in Enclosure.OPTIONS[n.setting]:
				bad.append("%s %s=%s" % [id, n.setting, n.value])
			if not Enclosure.LABELS.has(n.value):
				bad.append("%s label %s" % [id, n.value])
	check(bad.is_empty(), "all species scenes and care options valid " + str(bad))
	var homeless: Array = ids.filter(func(id): return not homes.has(id) and id not in ["puffin", "hedgehog", "brown_pelican", "hermit_crab", "fennec", "desert_tortoise", "burrowing_owl", "marmot", "chough", "cragling"])
	check(homeless.is_empty(), "every catalogue species has an island " + str(homeless))

	# Islands: anchors exist, are locked until their sea's upgrade is built.
	var wild = scene.get_node("WildIslands")
	for island in wild.get_children():
		check(ship.find_anchor(island.island_id) != null, "anchor " + island.island_id)
	var sky = ship.find_anchor("cloudreach")
	check(not sky.is_reachable(), "Skyreach locked at start: " + sky.locked_reason())
	check(ship.find_anchor("gullrock").is_reachable(), "Gullrock open at start")
	# Spread out: islands at least 200 m apart.
	var anchors: Array = ship.anchors()
	var close := []
	for a in anchors:
		for b in anchors:
			if a != b and a.global_position.distance_to(b.global_position) < 200.0:
				close.append(a.island_id + "/" + b.island_id)
	check(close.is_empty(), "islands far enough apart " + str(close))

	# Gullrock spawns two creatures; the guide points to them.
	var gull = wild.get_node("gullrock")
	gull.top_up()
	await frames(3)
	check(gull.wild_here().size() == 2, "two creatures waiting on Gullrock")
	var lines: Array = gull.get_node("Guide").get_lines(player)
	print("   guide: ", " | ".join(lines))
	check(lines.size() >= 3, "guide gives hints")
	var clues: Array = gull.find_children("*_*", "", false, false).filter(func(n): return n.has_method("is_found"))
	check(clues.size() >= 12, "Gullrock has clues (%d)" % clues.size())

	# Unlock everything and fly to the Skyreach.
	Pr.supplies = 100; Pr.reputation = 30; Pr.changed.emit()
	for id in ["enclosure_2", "fog_lantern", "steam_boiler", "brass_plating", "storm_sails"]:
		Pr.build(id)
	check(sky.is_reachable(), "Skyreach open after storm sails")
	player.global_position = ship.to_global(Vector3(0, 8.3, 10))
	await frames(5)
	Engine.time_scale = 10.0
	ship.travel_to(sky)
	await ship.voyage_finished
	Engine.time_scale = 1.0
	await frames(5)
	check(ship.current_anchor == sky, "arrived at Cloudreach")
	check(ship.is_aboard(player), "player still aboard after the climb")
	var cloud = wild.get_node("cloudreach")
	check(cloud.wild_here().size() == 2, "two creatures waiting on Cloudreach")

	# Full care of one sky creature: register, settle, set up, heal, release.
	var c = cloud.wild_here()[0]
	var id: String = c.species_id
	print("   rescuing ", id)
	c.registered = true; Ar.register(id)
	var pen = ship.get_node("EnclosureA")
	c.on_dropped(ship, pen.global_position + Vector3.UP * 0.2, 0.0)
	check(c.enclosure == pen, "settled in enclosure")
	for setting in ["food", "nook", "basin", "lamp"]:
		var need_id = DB.need_for_setting(id, setting)
		pen.set_option(setting, DB.need(id, need_id).value)
	var days := 0
	while c.state != 2 and days < 10:
		pen.use_station("food")
		Clock.skip_to_hour(7.0)
		await frames(2)
		days += 1
	check(c.state == 2, "%s recovered in %d days (care_days %s)" % [id, days, DB.get_species(id).get("care_days", 2)])
	var rep_before: int = Pr.reputation
	player.global_position = c.found_position + Vector3(1.5, 0.3, 0)
	await frames(3)
	c.try_release(player)
	await frames(5)
	check(Ar.data[id].rescues == 1 and Pr.reputation > rep_before, "released, reputation up")

	# The option picker lists every option.
	hud.open_options(pen, "food")
	await frames(2)
	check(hud._options_list.find_children("*", "Button", true, false).size() == Enclosure.OPTIONS.food.size(), "food picker lists all foods")
	hud.close_options()

	# Save and load keeps the sky island trip.
	var sg = root.get_node("SaveGame")
	sg.save()
	sg.load_into(scene)
	await frames(5)
	check(ship.current_anchor.island_id == "cloudreach", "save keeps the ship at Cloudreach")
	print("FAILURES ", failures)
	quit()
