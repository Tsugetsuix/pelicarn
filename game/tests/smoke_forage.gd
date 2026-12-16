extends SceneTree
# Headless check of gathering food and medicine (autoload "Forage", data
# ForageDB): spots are built on every island near a player, picking one fills
# the pantry or Ada's medicine chest and leaves it bare until a random time
# later, never-picked spots ripen staggered, night flowers open at night,
# fishing lands a fish only on the bite, the pantry crate hands out fresh food
# first, fresh food heals faster, the treatment table uses the right herb,
# wreckage and supply piles say what they're for, save/load keeps it all.
#   godot --headless --path game --script res://tests/smoke_forage.gd
var scene; var player; var ship
var Forage; var Prog; var Clock; var FDB; var Wild
var failures := 0
var msgs: Array = []


func _initialize():
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://forage_test_%d.json" % OS.get_process_id()
	if saves.has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.save_path))
	root.get_node("Tutorial").reset()
	root.get_node("Tutorial").skipped = true
	FDB = load("res://scripts/data/forage_db.gd")
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn")
	Forage = root.get_node("Forage"); Prog = root.get_node("Progress")
	Clock = root.get_node("GameClock"); Wild = root.get_node("Wildlife")
	root.get_node("Events").message.connect(func(t):
		msgs.append(t)
		print("  [msg] ", t))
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


func centre_of(island_id: String) -> Vector3:
	for a in get_nodes_in_group("anchor"):
		if a.island_id == island_id:
			return a.global_position - Vector3(0, 0, 80)
	return Vector3.ZERO


func spots_of(island_id: String) -> Array:
	return get_nodes_in_group("forage_spot").filter(func(s): return str(s.spot_id).begins_with(island_id + "_"))


func spot_kind(island_id: String, kind: String):
	for s in spots_of(island_id):
		if s.kind == kind:
			return s
	return null


func stand_by(s) -> void:
	var back: Vector3 = (s.global_position - s.water_point) * Vector3(1, 0, 1)
	back = back.normalized() if back.length() > 0.1 else Vector3.BACK
	await goto(s.global_position + back * 1.2 + Vector3.UP * 0.6)


func run():
	print("1. data")
	var anchors := []
	for a in get_nodes_in_group("anchor"):
		anchors.append(a.island_id)
	var missing := anchors.filter(func(i): return not FDB.ISLANDS.has(i))
	check(missing.is_empty(), "every island has forage spots (missing %s)" % [missing])
	var opts: Array = load("res://scripts/ship/enclosure.gd").OPTIONS.food
	var bad := []
	for k in FDB.KINDS:
		for y in FDB.KINDS[k].yields:
			if FDB.KINDS[k].cat == "food" and not (y[0] in opts):
				bad.append(y[0])
			if FDB.KINDS[k].cat == "medicine" and not FDB.MEDICINES.has(y[0]):
				bad.append(y[0])
	check(bad.is_empty(), "every yield is a pantry food or a medicine (%s)" % [bad])
	var cases: Array = load("res://scripts/data/injury_db.gd").CASES.keys()
	var no_herb := cases.filter(func(c): return FDB.medicine_for(c) == "")
	print("   injuries without a herb: ", no_herb)
	var start_sea := []
	for i in ["puffin_isle", "bramble_isle", "gullrock", "saltmere"]:
		for k in FDB.ISLANDS[i]:
			if FDB.MEDICINES.has(k) and k not in start_sea:
				start_sea.append(k)
	check(start_sea.size() == FDB.MEDICINES.size(), "every herb grows in the starting sea (%s)" % [start_sea])
	var no_fish: Array = FDB.ISLANDS.keys().filter(func(i): return not ("fishing" in FDB.ISLANDS[i]))
	check(no_fish == ["cloudreach"], "every island but the sky island has a fishing spot (%s)" % [no_fish])

	print("2. Puffin Isle: spots are built near a player")
	Wild.enabled = false
	Clock.time_of_day = 10.0
	await goto(centre_of("puffin_isle") + Vector3(0, 6, 30))
	await wait(1.5)
	var spots := spots_of("puffin_isle")
	check(spots.size() >= FDB.ISLANDS.puffin_isle.size() - 1, "Puffin Isle has its spots (%d of %d)" % [spots.size(), FDB.ISLANDS.puffin_isle.size()])
	for s in spots:
		print("   ", s.spot_id, " at ", s.global_position.snapped(Vector3.ONE * 0.1), " ready=", s.is_ripe())
	var anchor: Vector3 = centre_of("puffin_isle") + Vector3(0, 0, 80)
	var too_close := spots.filter(func(s): return Vector2(s.global_position.x - anchor.x, s.global_position.z - anchor.z).length() < 40.0)
	check(too_close.is_empty(), "no spot on the ship's landing")
	var ripe := 0
	for s in spots:
		Prog.gathered.erase(s.spot_id)
		if s.is_ripe():
			ripe += 1
	check(ripe > 0 and ripe < spots.size() + 1, "some spots are ripe on the first morning (%d of %d)" % [ripe, spots.size()])
	# Staggered starts: never-picked spots don't all ripen at the same hour.
	var starts := {}
	for i in 20:
		starts[snappedf(Prog.ready_at("test_spot_%d" % i), 0.1)] = true
	check(starts.size() >= 8, "first ripening is staggered (%d different hours)" % starts.size())

	print("3. pick a herb and a food")
	var herb = spot_kind("puffin_isle", "comfrey")
	check(herb != null, "a comfrey patch on Puffin Isle")
	if herb:
		Prog.gathered[herb.spot_id] = 0.0
		await stand_by(herb)
		check(herb.can_interact(player), "comfrey can be picked")
		print("   prompt: ", herb.get_prompt())
		check("medicine" in herb.get_prompt(), "the prompt says it's medicine")
		herb.interact(player)
		await process_frame
		check(Prog.medicine_count("comfrey") >= 1, "comfrey in Ada's chest (%d)" % Prog.medicine_count("comfrey"))
		check(not herb.is_ripe(), "the patch is bare now")
		print("   bare prompt: ", herb.get_prompt())
		check(herb.can_interact(player) and herb.get_prompt().begins_with("Picked: grows back"), "a picked spot still shows a prompt: " + herb.get_prompt())
		var before_msgs := msgs.size()
		var herbs_before: int = Prog.medicine_count("comfrey")
		herb.interact(player)
		await process_frame
		check(msgs.size() > before_msgs and String(msgs[-1]).begins_with("Picked: grows back") and Prog.medicine_count("comfrey") == herbs_before, "E on a bare patch only says when it grows back")
		var real_ready: float = Prog.gathered[herb.spot_id]
		Prog.gathered[herb.spot_id] = Prog.clock_hours() + 30.0
		check(herb.get_prompt().contains("tomorrow") or herb.get_prompt().contains("in 2 days"), "30 hours: " + herb.get_prompt())
		Prog.gathered[herb.spot_id] = real_ready
		var wait_h: float = Prog.ready_at(herb.spot_id) - Prog.clock_hours()
		check(wait_h >= FDB.KINDS.comfrey.regrow[0] - 0.01 and wait_h <= FDB.KINDS.comfrey.regrow[1] + 0.01, "grows back in %.1f game hours" % wait_h)
		await wait(0.3)
		check(not herb.get_node("Ripe").visible and herb.get_node("Bare").visible, "it looks picked")
		Clock.advance_hours(wait_h + 0.2)
		check(herb.is_ripe() and herb.get_prompt().begins_with("E:"), "it grew back")
	var bush = spot_kind("puffin_isle", "berry_bush")
	check(bush != null, "a berry bush on Puffin Isle")
	if bush:
		Prog.gathered[bush.spot_id] = 0.0
		await stand_by(bush)
		print("   prompt: ", bush.get_prompt())
		check("food" in bush.get_prompt(), "the prompt says it's food")
		bush.interact(player)
		check(Prog.pantry_count("berries") >= 2, "berries in the pantry (%d)" % Prog.pantry_count("berries"))
	# Two picks happen at different random times.
	var times := {}
	for i in 6:
		Prog.use_spot("roll_test", [8.0, 20.0])
		times[snappedf(Prog.ready_at("roll_test"), 0.01)] = true
	check(times.size() >= 4, "regrow times are random")
	# The pantry has a cap.
	Prog.pantry["berries"] = FDB.PANTRY_CAP
	check(Prog.add_pantry("berries", 3) == 0, "a full pantry takes no more")
	Prog.pantry["berries"] = 2

	print("4. night flowers")
	var moon = null
	for s in get_nodes_in_group("forage_spot"):
		if s.kind == "moonflower":
			moon = s
	if moon == null:
		await goto(centre_of("bramble_isle") + Vector3(0, 6, 30))
		await wait(1.5)
		moon = spot_kind("bramble_isle", "moonflower")
	check(moon != null, "a moonflower somewhere")
	if moon:
		Prog.gathered[moon.spot_id] = 0.0
		Clock.time_of_day = 12.0
		check(not moon.is_ripe() and moon.can_interact(player) and moon.get_prompt() != "", "closed by day, with a prompt: " + moon.get_prompt())
		Clock.time_of_day = 22.0
		check(moon.is_ripe(), "open at night")
		Clock.time_of_day = 10.0

	print("5. fishing")
	await goto(centre_of("puffin_isle") + Vector3(0, 6, 30))
	await wait(0.6)
	var fish = spot_kind("puffin_isle", "fishing")
	check(fish != null, "a fishing spot on Puffin Isle")
	if fish:
		Prog.gathered[fish.spot_id] = 0.0
		var wp: Vector3 = fish.water_point
		var hit = scene.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(wp + Vector3.UP * 40, wp + Vector3.DOWN * 8))
		check(hit.is_empty() or hit.position.y < 0.0, "the bobber lands on water")
		await stand_by(fish)
		print("   prompt: ", fish.get_prompt())
		fish.interact(player)
		check(not Forage.fishing_state(fish.spot_id).is_empty(), "line cast")
		print("   prompt: ", fish.get_prompt())
		fish.interact(player)
		check(Forage.fishing_state(fish.spot_id).is_empty(), "too early: reeled in empty")
		var before: int = Prog.pantry_count("fish") + Prog.pantry_count("whole_fish")
		fish.interact(player)
		var t := 0.0
		while t < FDB.BITE_MAX + 1.0 and not (Forage.fishing_state(fish.spot_id).size() > 0 and Forage.fishing_state(fish.spot_id)[1]):
			await wait(0.1)
			t += 0.1
		check(Forage.fishing_state(fish.spot_id).size() > 0 and Forage.fishing_state(fish.spot_id)[1], "a bite after %.1f s" % t)
		await wait(0.1)
		check(fish.get_node("Bobber").visible, "the bobber shows")
		print("   prompt: ", fish.get_prompt())
		fish.interact(player)
		var after: int = Prog.pantry_count("fish") + Prog.pantry_count("whole_fish")
		check(after == before + 1, "a fish for the pantry (%d -> %d)" % [before, after])
		# Walk away mid-cast: the line comes in.
		fish.interact(player)
		await goto(fish.global_position + Vector3(0, 3, 12))
		await wait(0.2)
		check(Forage.fishing_state(fish.spot_id).is_empty(), "walking off reels the line in")
		# After CATCHES fish the spot rests.
		Forage._catches[fish.spot_id] = FDB.CATCHES - 1
		await stand_by(fish)
		fish.interact(player)
		Forage._fishing[fish.spot_id].bite_at = 0.0
		await wait(0.1)
		fish.interact(player)
		check(not Prog.can_gather(fish.spot_id), "the fish moved on after %d catches" % FDB.CATCHES)

	print("6. the pantry hands out fresh food first")
	var crate = null
	for st in get_nodes_in_group("interactable"):
		if st.get("kind") == "food_type":
			crate = st
			break
	check(crate != null, "a pantry crate aboard")
	if crate:
		Prog.pantry["fish"] = 1
		var spec: Dictionary = crate.picker_spec("food")
		print("   label: ", spec.labels.fish)
		check("fresh" in str(spec.labels.fish), "the picker shows the fresh fish")
		player.carried = null
		crate.pick_for(player, "food", "fish")
		var item = player.carried
		check(item != null and item.fresh, "fresh fish in hand: %s" % (item.describe() if item else "nothing"))
		check(Prog.pantry_count("fish") == 0, "taken from the pantry")
		crate.interact(player)
		check(Prog.pantry_count("fish") == 1, "put back into the pantry")
		crate.pick_for(player, "food", "fish")
		check(player.carried != null and player.carried.fresh, "fresh again")
		crate.interact(player)
		crate.pick_for(player, "food", "grain")
		check(player.carried != null and not player.carried.fresh, "no fresh grain: ship's stores")
		crate.interact(player)

	print("7. fresh food heals faster; herbs at the table")
	var c = scene.get_node_or_null("InjuredPuffin")
	if c:
		c.fed_today = true
		c.ate_right_food = true
		c.fresh_meal = false
		var plain: float = c.nightly_recovery(SpeciesDBNeeds(c))
		c.fresh_meal = true
		var fresh_gain: float = c.nightly_recovery(SpeciesDBNeeds(c))
		check(fresh_gain > plain or plain == 0.0, "fresh food heals faster (%.1f -> %.1f)" % [plain, fresh_gain])
		c.fed_today = false
		c.fresh_meal = false
	var table = null
	for t2 in get_nodes_in_group("treatment_table"):
		table = t2
	check(table != null, "a treatment table")
	if table and c:
		Prog.medicine["comfrey"] = 1
		c.injury = "hurt_wing"
		table.injury = "hurt_wing"
		table.calm = 0.4
		table._use_medicine(c)
		check(table.medicine == "comfrey" and table.calm > 0.6, "Ada uses comfrey: calmer (%.2f)" % table.calm)
		check(Prog.medicine_count("comfrey") == 0, "the herb is used up")
		table.calm = 0.4
		table._use_medicine(c)
		check(table.medicine == "" and table.calm == 0.4, "no comfrey left: no help")
		table.medicine = ""

	print("8. other loose things say what they're for")
	var CI = load("res://scripts/care/care_item.gd")
	var junk = CI.make("junk", "puffin_beach|crate")
	scene.add_child(junk)
	print("   ", junk.get_prompt())
	check("salvage crate" in junk.get_prompt(), "wreckage says where it goes")
	junk.queue_free()
	var pile = null
	for n in get_nodes_in_group("interactable"):
		if n.get("spot_id") != null and n.get("look") != null:
			pile = n
			break
	if pile:
		Prog.gathered.erase(pile.spot_id)
		Prog.gathered[pile.spot_id] = 0.0
		print("   ", pile.get_prompt())
		check("supplies" in pile.get_prompt(), "supply piles say they're supplies")
		pile.interact(player)
		check(not pile.can_interact(player), "a collected pile can't be used again at once")
		var h: float = Prog.ready_at(pile.spot_id) - Prog.clock_hours()
		check(h >= 16.0 and h <= 30.0, "it comes back in %.1f game hours" % h)

	print("9. every island gets its spots")
	for island_id in FDB.ISLANDS:
		if spots_of(island_id).is_empty():
			await goto(centre_of(island_id) + Vector3(0, 40, 0))
			for k in 12:
				await wait(0.5)
				if not spots_of(island_id).is_empty():
					break
		var want: int = FDB.ISLANDS[island_id].size()
		var got: Array = spots_of(island_id)
		var kinds: Array = got.map(func(s): return s.kind)
		check(got.size() >= want - 1, "%s: %d of %d spots %s" % [island_id, got.size(), want, kinds])
		var fishing = spot_kind(island_id, "fishing")
		if "fishing" in FDB.ISLANDS[island_id]:
			check(fishing != null, "%s: fishing spot placed" % island_id)
		var herbs: Array = got.filter(func(s): return FDB.MEDICINES.has(s.kind))
		check(not herbs.is_empty(), "%s: a herb patch" % island_id)

	print("10. save and load")
	Prog.pantry = {"berries": 3}
	Prog.medicine = {"marigold": 2}
	Prog.gathered["save_test"] = 123.5
	var saves = root.get_node("SaveGame")
	saves.save()
	Prog.reset()
	saves.load_into(scene)
	check(Prog.pantry_count("berries") == 3 and Prog.medicine_count("marigold") == 2, "pantry and chest kept")
	check(is_equal_approx(Prog.ready_at("save_test"), 123.5), "regrow times kept")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.save_path))

	print("TOTAL FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)


func SpeciesDBNeeds(c) -> Array:
	return load("res://scripts/data/species_db.gd").need_ids(c.species_id)
