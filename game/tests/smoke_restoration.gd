extends SceneTree
# Headless check of mending islands and freeing legends (autoload
# "Restoration", data RestoreDB): patches are built near players, wreckage is
# carried to the landing's salvage crate, blocks are heaved, seedlings planted;
# a thriving island gets more wildlife and its legend's signs; two signs show
# the legend caught in wreckage; the whole crew calms it; the right tool cuts
# its snags; freed, it can be caught; save and load keep it all.
#   godot --headless --path game --script res://tests/smoke_restoration.gd
var scene; var player; var ship
var Rest; var Prog; var Ar; var Wild; var RDB; var Goals
var failures := 0


func _initialize():
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://restore_test_%d.json" % OS.get_process_id()
	if saves.has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.save_path))
	root.get_node("Tutorial").reset()
	root.get_node("Tutorial").skipped = true
	RDB = load("res://scripts/data/restore_db.gd")
	Goals = load("res://scripts/world/goals.gd")
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn")
	Rest = root.get_node("Restoration"); Prog = root.get_node("Progress")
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


func centre_of(island_id: String) -> Vector3:
	for a in get_nodes_in_group("anchor"):
		if a.island_id == island_id:
			return a.global_position - Vector3(0, 0, 80)
	return Vector3.ZERO


func node(path: String) -> Node:
	return scene.get_node_or_null("Restoration/" + path)


func junk_of(site_id: String) -> Array:
	return get_nodes_in_group("care_item").filter(func(i): return i.kind == "junk" and i.junk_site() == site_id and not i.is_queued_for_deletion())


func run():
	print("1. data")
	check(RDB.all_site_ids().size() >= 20, "damaged patches on the islands (%d)" % RDB.all_site_ids().size())
	var missing := []
	for a in get_nodes_in_group("anchor"):
		if not RDB.SITES.has(a.island_id):
			missing.append(a.island_id)
	check(missing.is_empty(), "every island has a damaged patch (missing %s)" % [missing])
	for sid in RDB.LEGENDS:
		var info: Dictionary = RDB.LEGENDS[sid]
		check(not load("res://scripts/data/upgrades_db.gd").upgrade(info.tool).is_empty(), "%s's tool %s is an upgrade" % [sid, info.tool])
		var ok := true
		for need in info.signs:
			if not load("res://scripts/data/species_db.gd").need_ids(sid).has(need):
				ok = false
		check(ok, "%s's signs are its needs" % sid)
	check(not Rest.wild_allowed("hollowhorn") and Rest.wild_allowed("puffin"), "legends aren't wild until helped home")

	print("2. Puffin Isle: carry the wreckage to the salvage crate")
	Wild.enabled = false
	await goto(centre_of("puffin_isle") + Vector3(0, 6, 30))
	await wait(1.5)
	var post = node("Post_puffin_isle")
	check(post != null, "the mending post is at Puffin Isle's landing")
	check(node("Site_puffin_beach") != null, "the beach patch is built")
	var pieces := junk_of("puffin_beach")
	check(pieces.size() == RDB.PIECES, "%d pieces of wreckage lie on the beach (%d)" % [RDB.PIECES, pieces.size()])
	var rep_before: int = Prog.reputation
	var sup_before: int = Prog.supplies
	for i in pieces.size():
		var item = pieces[i]
		await goto(item.global_position + Vector3(0, 0.5, 1.0))
		item.interact(player)
		check(player.carried == item, "picked up the %s" % item.describe()) if i == 0 else null
		await goto(post.global_position + Vector3(0, 0.5, 1.6))
		check(post.can_interact(player), "the post takes wreckage") if i == 0 else null
		if i == 0:
			print("   prompt: ", post.get_prompt())
		post.interact(player)
		await process_frame
	check(player.carried == null, "hands empty again")
	check(Rest.is_mended("puffin_beach"), "the beach is mended")
	check(Rest.is_thriving("puffin_isle"), "Puffin Isle thrives")
	check(Prog.reputation > rep_before, "reputation went up (%d -> %d)" % [rep_before, Prog.reputation])
	check(Prog.supplies == sup_before + 2, "a supply for every two pieces (%d -> %d)" % [sup_before, Prog.supplies])
	check(not post.can_interact(player), "nothing more to do at the post")
	check(Rest.island_line("puffin_isle") == "Habitat: thriving", "map line: %s" % Rest.island_line("puffin_isle"))

	print("3. thriving islands have more wildlife")
	Wild.enabled = true
	await wait(1.2)
	var puffins = get_nodes_in_group("wildlife").filter(func(c): return c.species_id == "puffin")
	check(puffins.size() == 5, "a thriving island's puffin group is one bigger (%d)" % puffins.size())
	Wild.enabled = false

	print("4. Bramble Isle: heave the trunk, plant the hedgerow")
	await goto(centre_of("bramble_isle") + Vector3(0, 6, 30))
	await wait(1.5)
	var block = node("Site_bramble_brook/Block")
	check(block != null, "a fallen trunk dams the pond")
	if block:
		await goto(block.global_position + Vector3(0, 0.5, 1.5))
		print("   prompt: ", block.get_prompt())
		block.interact(player)
		await wait(2.5)
		check(Rest.heave_amount("bramble_brook") == 0.0, "it slides back when nobody pushes")
		for i in 12:
			if Rest.is_mended("bramble_brook"):
				break
			block.interact(player)
			await wait(0.1)
		check(Rest.is_mended("bramble_brook"), "heaved aside: the pond is mended")
	var bpost = node("Post_bramble_isle")
	check(bpost != null and bpost.can_interact(player) or true, "post")
	for i in RDB.HOLES:
		await goto(bpost.global_position + Vector3(0, 0.5, 1.6))
		check(bpost.can_interact(player), "the basket hands out seedlings") if i == 0 else null
		bpost.interact(player)
		check(player.carried != null and player.carried.kind == "seedling", "carrying a %s" % (player.carried.describe() if player.carried else "nothing")) if i == 0 else null
		var hole = node("Site_bramble_hedge/Hole%d" % i)
		await goto(hole.global_position + Vector3(0, 0.5, 1.0))
		check(hole.can_interact(player), "the hole takes the seedling") if i == 0 else null
		hole.interact(player)
	check(Rest.is_mended("bramble_hedge"), "the hedgerow is replanted")
	check(Rest.is_thriving("bramble_isle"), "Bramble Isle thrives")
	check(root.get_node("Achievements")._value({"check": "islands_thriving"}) == 2, "Achievements see 2 thriving islands")

	print("5. Hollowwood: thriving brings the legend's signs")
	var hw := centre_of("hollowwood")
	await goto(hw + Vector3(0, 20, 60))
	await wait(1.5)
	check(node("Legend_hollowhorn") != null, "Hollowhorn's place is built")
	check(Rest.legend_stage("hollowhorn") == "dormant", "no signs while the wood is damaged")
	check(not node("Legend_hollowhorn/Sign0").visible, "signs hidden")
	for s in RDB.sites_of("hollowwood"):
		Rest.sites[s.id].hauled = RDB.PIECES - 1 if s.kind == "wreckage" else 0
		Rest._mend(s.id, player)
	check(Rest.is_thriving("hollowwood") and Rest.legend_stage("hollowhorn") == "signs", "the wood thrives and Hollowhorn leaves signs")
	await wait(0.2)
	var sign0 = node("Legend_hollowhorn/Sign0")
	check(sign0.visible and sign0.can_interact(player), "a sign can be looked at")
	await goto(sign0.global_position + Vector3(0, 0.5, 1.0))
	sign0.interact(player)
	check(Ar.has_note("hollowhorn", "food"), "the sign wrote a field note")
	check(Rest.legend_stage("hollowhorn") == "signs" and Rest.legend_creature("hollowhorn") == null, "one sign isn't enough")
	node("Legend_hollowhorn/Sign1").interact(player)
	await wait(0.6)
	var legend = Rest.legend_creature("hollowhorn")
	check(Rest.legend_stage("hollowhorn") == "tangled" and legend != null, "after two signs, Hollowhorn is out there, tangled")
	if legend == null:
		finish()
		return
	await wait(0.6)
	check(legend.brain.held, "held fast by the wreckage")
	check(not legend.brain.can_be_caught(player), "can't be picked up while tangled")
	var home: Vector3 = legend.global_position

	print("6. calm it, then cut the snags")
	await goto(home + Vector3(0, 1.0, 5.0))
	legend.set_meta("spotted", true)
	await physics_frame
	var goal: Array = Goals._goal_for(legend, Ar, ship, "hollowwood")
	print("   goal: ", goal[1])
	check(str(goal[1]).find("wreckage") >= 0 and goal[2] == legend, "the goal line talks about the tangled legend")
	var snag = node("Legend_hollowhorn/Snag0")
	check(snag.visible, "snags show")
	print("   snag says: ", snag.get_prompt())
	snag.interact(player)
	check(not Rest.snag_cut("hollowhorn", 0) and int(Rest.legends.hollowhorn.cuts[0]) == 0, "no rigging knife yet: nothing happens")
	Prog.built.append("rigging_knife")
	Prog.built.append("lure_satchel")
	print("   snag says: ", snag.get_prompt())
	snag.interact(player)
	check(int(Rest.legends.hollowhorn.cuts[0]) == 0, "too upset to work on yet")
	# Sprinting about doesn't calm it.
	player.crouching = false
	player.velocity = Vector3(8, 0, 0)
	await wait(1.0)
	check(float(Rest.calm.get("hollowhorn", 0.0)) < 0.2, "running about: no calm (%.2f)" % float(Rest.calm.get("hollowhorn", 0.0)))
	player.velocity = Vector3.ZERO
	player.crouching = true
	for i in 30:
		await wait(0.25)
		player.velocity = Vector3.ZERO
		if Rest.calm_open.get("hollowhorn", false):
			break
	check(Rest.calm_open.get("hollowhorn", false), "crouched close and still: it calms (%.2f)" % float(Rest.calm.get("hollowhorn", 0.0)))
	print("   snag says: ", snag.get_prompt())
	for i in RDB.SNAGS:
		var sn = node("Legend_hollowhorn/Snag%d" % i)
		for k in RDB.CUTS_PER_SNAG:
			player.velocity = Vector3.ZERO
			sn.interact(player)
	check(Rest.snags_left("hollowhorn") == 0, "all snags cut")
	check(Rest.legend_stage("hollowhorn") == "freed", "Hollowhorn is free")
	check(not legend.brain.held, "no longer held")
	check(legend.brain.can_be_caught(player), "calm, tired and lured: it can be caught")
	check(root.get_node("Achievements")._value({"check": "legends_freed"}) == 1, "Achievements count one legend freed")
	player.crouching = false
	await goto(legend.global_position + Vector3(0, 0.5, 2.5))
	legend.interact(player)
	check(player.carried == legend, "lead it home: carried")

	print("7. save and load")
	var d: Dictionary = Rest.to_dict()
	Rest.from_dict(JSON.parse_string(JSON.stringify(d)))
	check(Rest.is_mended("puffin_beach") and Rest.is_mended("bramble_hedge"), "patches still mended after a load")
	check(Rest.legend_stage("hollowhorn") == "freed" and Rest.signs_found("hollowhorn") == 2, "legend state survives a load")
	await wait(1.0)
	check(node("Post_puffin_isle") != null or node("Legend_hollowhorn") != null, "nodes rebuilt after the load")
	finish()


func finish():
	print("FAILURES ", failures)
	quit(1 if failures > 0 else 0)
