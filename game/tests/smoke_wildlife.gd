extends SceneTree
# Headless check of island wildlife and the field notebook (autoload
# "Wildlife"): every species lives in a zone, populations appear near players
# and go away when they leave, seeing an animal discovers its species,
# watching it forage/nest/bathe/sleep writes a field note, and hurt animals
# stay off the goal line and marker until someone has seen them.
#   godot --headless --path game --script res://tests/smoke_wildlife.gd
var scene; var player; var ship
var Ar; var Wild; var Goals; var IDB; var SDB
var failures := 0


func _initialize():
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://wildlife_test_%d.json" % OS.get_process_id()
	if saves.has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.save_path))
	root.get_node("Tutorial").reset()
	root.get_node("Tutorial").skipped = true
	Goals = load("res://scripts/world/goals.gd")
	IDB = load("res://scripts/data/islands_db.gd")
	SDB = load("res://scripts/data/species_db.gd")
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn")
	Ar = root.get_node("Archive"); Wild = root.get_node("Wildlife")
	root.get_node("Events").message.connect(func(t): print("  [msg] ", t))
	run.call_deferred()


func check(ok, label):
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1


func wait(seconds: float):
	await create_timer(seconds).timeout


func goto(pos: Vector3):
	player.global_position = pos
	player.velocity = Vector3.ZERO
	await physics_frame
	await physics_frame


## Stands 4 m from `animal` where nothing blocks the view (rocks and bushes
## around a random gull made the watching checks flaky).
func goto_watch(animal: Node3D) -> void:
	for dir in [Vector3(0, 0, 4), Vector3(4, 0, 0), Vector3(-4, 0, 0), Vector3(0, 0, -4), Vector3(3, 0, 3), Vector3(-3, 0, -3)]:
		await goto(animal.global_position + dir + Vector3.UP * 0.5)
		await physics_frame
		face(animal)
		if Wild._in_view(player, animal):
			return


## Turns this player's camera towards `animal` (watching means looking: B7).
func face(animal: Node3D, extra := 0.0) -> void:
	var d: Vector3 = animal.global_position - player.global_position
	player.get_node("CameraPivot").global_rotation = Vector3(0, atan2(-d.x, -d.z) + extra, 0)


func wild(species: String) -> Array:
	return get_nodes_in_group("wildlife").filter(func(c): return c.species_id == species)


func run():
	print("1. zones")
	var missing := []
	for id in SDB.all_ids():
		if IDB.islands_of(id).is_empty():
			missing.append(id)
	check(missing.is_empty(), "every species lives in some island zone (missing %s)" % [missing])
	var anchors := {}
	for a in get_nodes_in_group("anchor"):
		anchors[a.island_id] = true
	for island_id in IDB.ZONES:
		check(anchors.has(island_id), "zone island %s has an anchor" % island_id)
	check(IDB.pool_of("puffin_isle").size() >= 4, "Puffin Isle has a pool of species (%s)" % [IDB.pool_of("puffin_isle")])

	print("2. population near the player")
	await wait(1.5)
	var all: Array = get_nodes_in_group("wildlife")
	print("   ", all.size(), " animals: ", all.map(func(c): return c.species_id))
	check(all.size() >= 10, "Puffin Isle has a wild population (%d)" % all.size())
	check(wild("puffin").size() >= 3, "a group of healthy puffins")
	var k = wild("kittiwake")[0] if not wild("kittiwake").is_empty() else null
	check(k != null and not k.is_in_group("creature") and not k.is_in_group("interactable"), "wildlife is not a patient and can't be picked up")
	check(k != null and k.is_loose() and k.wild_healthy, "wildlife runs on the creature brain")
	check(get_nodes_in_group("creature").filter(func(c): return c.species_id == "puffin").size() == 1, "still one hurt puffin")

	print("3. discovering")
	var before: int = Ar.discovered_count()
	check(not Ar.is_discovered("herring_gull"), "gulls not discovered yet")
	var gull = wild("herring_gull")[0]
	gull.brain.settle(20.0)
	# Crouch: gulls flock, so one startled gull nearby would take them all off.
	Input.action_press("crouch")
	await goto(gull.global_position + Vector3(0, 0.5, 6.0))
	face(gull)
	await wait(2.6)  # SIGHT_TIME 2 s (round 5 video review)
	check(Ar.is_discovered("herring_gull"), "standing near a gull discovers it")
	check(Ar.discovered_count() > before, "the notebook count goes up (%d -> %d)" % [before, Ar.discovered_count()])

	print("4. watching writes field notes")
	var nest_need := ""
	for n in SDB.need_ids("herring_gull"):
		if SDB.need("herring_gull", n).setting == "nook":
			nest_need = n
	check(not Ar.has_note("herring_gull", nest_need), "gull shelter unknown")
	gull.brain.settle(0.0)
	gull.brain.routine = "nest"
	gull.brain._set_state(gull.brain.S.ROUTINE)
	gull.brain._timer = 30.0
	Input.action_press("crouch")
	await goto_watch(gull)
	# Watching counts game time; slow headless frames can fall behind the wall clock.
	for i in 24:
		await wait(0.5)
		face(gull)
		if i >= 11 and Ar.has_note("herring_gull", nest_need):
			break
	check(gull.brain.state == gull.brain.S.ROUTINE, "the gull keeps nesting while you crouch nearby (%s)" % gull.brain.state_name())
	check(Ar.has_note("herring_gull", nest_need), "watching it nest notes its shelter")
	Input.action_release("crouch")

	print("4b. watching means stopping to watch (round 3 playtest, B4)")
	# A daytime nap is not its bedtime.
	var napper = gull
	napper.brain.settle(0.0)
	root.get_node("GameClock").time_of_day = 10.0
	napper.brain._nap_t = 10.0
	napper.brain._set_state(napper.brain.S.REST)
	check(napper.brain.showing_need() == "", "a daytime nap doesn't show the lamp need ('%s')" % napper.brain.showing_need())
	napper.brain._nap_t = 0.0
	napper.brain.settle(0.0)
	player.velocity = Vector3(3.0, 0.0, 0.0)
	check(not Wild._is_still(player), "walking past is not watching")
	player.velocity = Vector3.ZERO
	check(Wild._is_still(player), "standing still is")
	# While Wren leads the first rescue, notes wait.
	var bath_need := ""
	for n in SDB.need_ids("herring_gull"):
		if SDB.need("herring_gull", n).setting == "basin":
			bath_need = n
	if bath_need != "":
		Ar.data.herring_gull.notes.erase(bath_need)  # the walk so far may have noted it
		Wild._watch_t.clear()  # (and marked this gull's bath as watched)
		var gs := GDScript.new()
		gs.source_code = "extends Node3D\nvar beat := 1\nvar _finished := false\nvar puppet := true\n"
		gs.reload()
		var fake: Node3D = gs.new()
		fake.add_to_group("wren_guide")
		scene.add_child(fake)
		check(root.get_node("Tutorial").guide_leading(), "a guide at the LEAD beat counts as leading")
		gull.brain.settle(0.0)
		gull.brain.routine = "bathe"
		gull.brain._set_state(gull.brain.S.ROUTINE)
		gull.brain._timer = 60.0
		Input.action_press("crouch")
		await goto_watch(gull)
		await wait(6.0)
		check(not Ar.has_note("herring_gull", bath_need), "no field note while Wren still leads")
		fake.queue_free()
		await physics_frame
		gull.brain._set_state(gull.brain.S.ROUTINE)
		gull.brain._timer = 60.0
		for i in 24:
			await wait(0.5)
			face(gull)
			if i % 4 == 0:
				print("   gull ", gull.brain.state_name(), " shows '", gull.brain.showing_need(), "' at ", snappedf(player.global_position.distance_to(gull.global_position), 0.1), " m, still ", Wild._is_still(player), " view ", Wild._in_view(player, gull), ", leading ", root.get_node("Tutorial").guide_leading())
			if i >= 11 and Ar.has_note("herring_gull", bath_need):
				break
		check(Ar.has_note("herring_gull", bath_need), "once she's done, watching it bathe writes the note")
		Input.action_release("crouch")
	else:
		check(false, "gulls have a bathing need to watch")

	print("4c. a panel open, or looking away: no note (round 4 playtest, B7)")
	var Ev: Node = root.get_node("Events")
	Ar.data.herring_gull.notes.erase(nest_need)
	Wild._watch_t.clear()
	gull.brain.settle(0.0)
	gull.brain.routine = "nest"
	gull.brain._set_state(gull.brain.S.ROUTINE)
	gull.brain._timer = 60.0
	Input.action_press("crouch")
	await goto_watch(gull)
	Ev.ui_open = true
	await wait(0.3)
	check(bool(player.busy), "a panel open marks the player busy (synced)")
	for i in 12:
		await wait(0.5)
		gull.brain._timer = 60.0
	check(not Ar.has_note("herring_gull", nest_need), "no field note while a panel is open")
	Ev.ui_open = false
	Wild._watch_t.clear()
	for i in 12:
		face(gull, PI)
		await wait(0.5)
		gull.brain._timer = 60.0
	check(Wild._view_angle(player, gull) > Wild.WATCH_CONE, "looking away (%.0f deg off)" % Wild._view_angle(player, gull))
	check(not Ar.has_note("herring_gull", nest_need), "no field note with your back to it")
	gull.brain.settle(0.0)
	gull.brain.routine = "nest"  # (a pairing up may have ended it meanwhile)
	gull.brain._set_state(gull.brain.S.ROUTINE)
	gull.brain._timer = 60.0
	await goto_watch(gull)
	for i in 24:
		face(gull)
		await wait(0.5)
		if i % 4 == 0:
			print("   gull ", gull.brain.state_name(), " shows '", gull.brain.showing_need(), "' at ", snappedf(player.global_position.distance_to(gull.global_position), 0.1), " m, off ", snappedf(Wild._view_angle(player, gull), 1.0), " busy ", player.busy)
		if i >= 11 and Ar.has_note("herring_gull", nest_need):
			break
	check(Ar.has_note("herring_gull", nest_need), "turning to watch it writes the note")
	Input.action_release("crouch")

	print("5. hurt animals must be spotted")
	var spotted_msgs: Array = []
	root.get_node("Events").message.connect(func(t): spotted_msgs.append(t))
	var hurt = get_nodes_in_group("creature").filter(func(c): return c.species_id == "puffin")[0]
	hurt.remove_meta("spotted") if hurt.has_meta("spotted") else null
	await goto(Vector3(-30, 2.0, 30))
	await wait(0.6)
	check(Goals.target(self) == null, "no marker on an unseen hurt animal (%s)" % Goals.current(self))
	hurt.brain.settle(20.0)
	await goto(hurt.global_position + Vector3(0, 0.6, 5.0))
	face(hurt)
	await wait(2.6)
	check(hurt.has_meta("spotted"), "seeing it marks it spotted")
	var want_line: String = str(load("res://scripts/data/injury_db.gd").get_case(hurt.injury).get("spotted", "")) % hurt.species_short_name()
	check(hurt.injury == "" or spotted_msgs.has(want_line), "the spotted message uses its case's words (%s: %s)" % [hurt.injury, want_line])
	check(Goals.target(self) == hurt, "then the marker points at it (%s)" % Goals.current(self))

	print("6. populations follow the players")
	await goto(Vector3(0, 3.0, -560))
	await wait(1.5)
	var here: Array = get_nodes_in_group("wildlife").map(func(c): return c.species_id)
	print("   at Bramble Isle: ", here)
	check(wild("puffin").is_empty(), "Puffin Isle's animals go when everyone leaves")
	check(not wild("hedgehog").is_empty() or not wild("mallard").is_empty(), "Bramble Isle's animals appear")

	print("6b. generated islands: groups live in their named areas")
	var gull_isle = scene.get_node("WildIslands/gullrock")
	var areas: Dictionary = gull_isle.get_meta("areas", {})
	check(areas.has("Bird Cliffs") and areas.has("Seal Cove"), "Gullrock has its named areas (%s)" % [areas.keys()])
	await goto(gull_isle.global_position + Vector3(0, 6.0, 30))
	await wait(1.5)
	var placed := 0
	var off := []
	for c in get_nodes_in_group("wildlife"):
		var zone: Dictionary = IDB.zone_of("gullrock", c.species_id)
		var ar: Dictionary = areas.get(str(zone.get("area", "")), {})
		if ar.is_empty():
			continue
		var d: float = Vector2(c.found_position.x - ar.global.x, c.found_position.z - ar.global.z).length()
		if d <= float(ar.radius) * 1.6:
			placed += 1
		else:
			off.append("%s %.0f m" % [c.species_id, d])
	check(placed >= 8 and off.is_empty(), "every Gullrock group's home is inside its area (%d placed, off: %s)" % [placed, off])
	var clue_ok := true
	for cl in gull_isle.get_children():
		if cl.get("species_id") != null and cl.get("need_id") != null:
			var ar2: Dictionary = areas.get(str(IDB.zone_of("gullrock", cl.species_id).get("area", "")), {})
			if not ar2.is_empty() and Vector2(cl.global_position.x - ar2.global.x, cl.global_position.z - ar2.global.z).length() > float(ar2.radius) * 1.6:
				clue_ok = false
	check(clue_ok, "habitat clues sit in their species' area")

	print("7. completion is discovery")
	var Pr = root.get_node("Progress")
	check(not Pr.completed, "not complete yet")
	Wild.enabled = false
	check(get_nodes_in_group("wildlife").is_empty(), "disabling clears populations")

	print("FAILURES ", failures)
	quit(1 if failures > 0 else 0)
