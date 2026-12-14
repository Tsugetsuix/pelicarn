extends SceneTree
## Achievements: the list is sound, counters and events unlock, saving works.
## Run: godot --headless --path game --script res://tests/smoke_achievements.gd

var failures := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var db: GDScript = load("res://scripts/data/achievements_db.gd")
	var list: Array = db.LIST
	var ach: Node = root.get_node("Achievements")
	var archive: Node = root.get_node("Archive")
	var progress: Node = root.get_node("Progress")
	ach.reset_all()

	# --- The list -------------------------------------------------------------------
	check(list.size() >= 25, "at least 25 achievements (%d)" % list.size())
	var hidden := list.filter(func(a): return a.get("hidden", false)).size()
	check(hidden >= 3 and hidden <= 5, "3 to 5 hidden (%d)" % hidden)
	var ids := {}
	var steams := {}
	var bad := []
	for a in list:
		for key in ["id", "steam", "title", "text", "group", "scope", "check"]:
			if not a.has(key) or str(a[key]) == "":
				bad.append("%s missing %s" % [a.get("id", "?"), key])
		if ids.has(a.id):
			bad.append("duplicate id " + a.id)
		ids[a.id] = true
		if steams.has(a.steam):
			bad.append("duplicate steam name " + a.steam)
		steams[a.steam] = true
		if not RegEx.create_from_string("^[A-Z0-9_]+$").search(a.steam):
			bad.append("steam name not UPPER_SNAKE: " + a.steam)
		if a.group not in db.GROUPS:
			bad.append("unknown group " + a.group)
		if a.scope not in ["crew", "you"]:
			bad.append("unknown scope " + a.scope)
	check(bad.is_empty(), "every entry is complete and unique %s" % [bad])
	check(db.island_ids().size() == 13, "13 islands to visit (%d)" % db.island_ids().size())
	# Each goal must be reachable.
	for a in list:
		if a.has("goal"):
			var pr: Array = ach.progress(a.id)
			if int(pr[1]) <= 0:
				bad.append(a.id)
	check(bad.is_empty(), "every goal is positive %s" % [bad])

	# --- Crew counters --------------------------------------------------------------
	check(not ach.is_unlocked("first_page"), "nothing earned after reset")
	archive.discover("puffin")
	ach._check_counters()
	check(ach.is_unlocked("first_page"), "discovering a species earns First Page")
	check(not ach.is_unlocked("keen_eye"), "Keen Eye not yet")
	var all: Array = SpeciesDB.all_ids()
	for i in 9:
		archive.discover(all[i + 1])
	ach._check_counters()
	check(ach.is_unlocked("keen_eye"), "10 species earns Keen Eye")
	check(ach.progress("every_page") == [10, all.size()], "Every Page shows 10 / %d (%s)" % [all.size(), ach.progress("every_page")])
	archive.add_rescue("puffin")
	ach._check_counters()
	check(ach.is_unlocked("homeward_bound"), "a release earns Homeward Bound")
	progress.reputation = 15
	ach._check_counters()
	check(ach.is_unlocked("warden"), "reputation 15 earns Warden")
	check(not ach.is_unlocked("legend_of_the_pelicarn"), "top rank not yet")
	var legend := ""
	for s in all:
		if str(SpeciesDB.get_species(s).get("rarity", "")) == "legendary":
			legend = s
			break
	archive.add_rescue(legend)
	ach._check_counters()
	check(ach.is_unlocked("legend_returned") and ach.is_unlocked("stuff_of_legends"), "releasing a legend earns Legend Returned and Stuff of Legends")

	# --- Your own deeds -------------------------------------------------------------
	ach.count("salvage", 9)
	check(not ach.is_unlocked("sky_scavenger"), "9 salvage is not enough")
	ach.count("salvage", 1)
	check(ach.is_unlocked("sky_scavenger"), "10 salvage earns Sky Scavenger")
	ach.on_treatment(1, 0, "bandage", 0.9)
	check(ach.is_unlocked("steady_hands"), "a 0.9 treatment earns Steady Hands")
	ach.on_treatment(1, 0, "thorns", 0.2)
	check(not ach.is_unlocked("field_medic"), "two treatment games is not Field Medic")
	ach.on_treatment(1, 0, "medicine", 0.2)
	check(ach.is_unlocked("field_medic"), "all three games earn Field Medic")
	for island in db.island_ids():
		ach.add_to_set("islands", island)
	check(ach.is_unlocked("island_hopper"), "every island earns Island Hopper")
	check(ach.unlock("night_owl") and not ach.unlock("night_owl"), "unlock returns true once only")

	# --- Saved for the player, not the slot -----------------------------------------
	var count_before: int = ach.unlocked_count()
	var salvage: int = ach.stats.get("salvage", 0)
	ach.earned = {}
	ach.stats = {}
	ach.sets = {}
	ach._load()
	check(ach.unlocked_count() == count_before and int(ach.stats.get("salvage", 0)) == salvage, "achievements load back from achievements.cfg (%d)" % count_before)

	# --- In the world: catching, the menu screen --------------------------------------
	var world: Node = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(world)
	for i in 30:
		await process_frame
	var player: Node = world.get_node("Player")
	ach._watch_local(0.25)
	check(ach.is_unlocked("hands_on_the_wheel") == false, "standing on the island isn't taking the helm")
	check("puffin_isle" in ach.sets.get("islands", []), "standing on Puffin Isle counts it as visited")
	var creature: Node = null
	for c in root.get_tree().get_nodes_in_group("creature"):
		creature = c
		break
	if creature:
		# Scooping up only: no injury case first aid (smoke_injuries.gd covers it).
		creature.set("injury", "")
		if creature.get("brain"):
			creature.brain.settle()
		ach._hook_players()
		player.global_position = creature.global_position + Vector3(0, 0, 1)
		creature.interact(player)
		check(ach.is_unlocked("gently_does_it"), "scooping up a hurt creature earns Gently Does It")
	else:
		check(false, "found a hurt creature to catch")
	var menus: Node = root.get_node("Menus")
	menus.open_achievements()
	await process_frame
	check(menus.top_kind() == "achievements", "the Achievements screen opens")
	# Round 4, B6: down on the d-pad / stick scrolls the list, not jump to Back.
	await process_frame
	await process_frame
	var list_box: ScrollContainer = menus.find_child("AchievementList", true, false)
	check(list_box != null and root.gui_get_focus_owner() == list_box, "the list has focus")
	if list_box:
		var down := InputEventAction.new()
		down.action = "ui_down"
		down.pressed = true
		for i in 3:
			root.push_input(down)
			await process_frame
		check(list_box.scroll_vertical > 0 and root.gui_get_focus_owner() == list_box,
			"down scrolls the list (%d) and keeps focus" % list_box.scroll_vertical)
	menus.close_all()

	# --- The opening: at most one card (round 3 playtest, B7) ---------------------------
	ach.reset_all()
	ach._card_queue.clear()  # earlier cards from this test
	ach._card.visible = false
	ach._last_card_at = -100.0
	var gs := GDScript.new()
	gs.source_code = "extends Node3D\nvar beat := 1\nvar _finished := false\nvar puppet := true\n"
	gs.reload()
	var fake: Node3D = gs.new()
	fake.add_to_group("wren_guide")
	root.add_child(fake)
	check(ach.opening_quiet(), "Wren walking the opening makes the cards quiet")
	var shown: Array = []
	var last_name := ""
	for id in ["first_page", "nature_watcher", "ruffled_feathers", "gently_does_it"]:
		ach.unlock(id)
	for i in 60:
		ach._tick_card(0.25)
		if ach._card.visible and ach._card_name.text != last_name:
			last_name = ach._card_name.text
			shown.append(last_name)
	check(shown.size() == 1 and ach.held_cards() == 3, "one card in the opening, the rest wait (%s, %d held)" % [shown, ach.held_cards()])
	var hud_chips_bottom := 18.0 + 56.0
	check(ach._card.position.y >= hud_chips_bottom, "the card sits below the status chips (y %.0f)" % ach._card.position.y)
	fake.queue_free()
	await process_frame
	shown.clear()
	var first_title := ""
	for i in 30:
		ach._tick_card(0.25)
		if ach._card.visible and ach._card_name.text != last_name:
			last_name = ach._card_name.text
			shown.append(last_name)
			if first_title == "":
				first_title = ach._card_title.text
	# (On a busy machine the crew checks may queue unrelated cards after it.)
	check(shown.size() >= 1 and str(shown[0]).contains("+2 more") and first_title.begins_with("3 "),
		"after she leaves the rest come as one card (%s / %s)" % [shown, first_title])

	# --- Round 4 playtest, B8: the morning note and two at once ----------------------
	ach.reset_all()
	ach._card_queue.clear()
	ach._card.visible = false
	var hs := GDScript.new()
	hs.source_code = "extends Node\nvar note := Rect2()\nfunc morning_note_rect() -> Rect2:\n\treturn note\nfunc moment_showing() -> bool:\n\treturn false\n"
	hs.reload()
	var fake_hud: Node = hs.new()
	fake_hud.add_to_group("hud")
	root.add_child(fake_hud)
	for hud in get_nodes_in_group("hud"):
		if hud != fake_hud:
			hud.remove_from_group("hud")  # only the stand-in for this check
	fake_hud.note = Rect2(Vector2(1200, 74), Vector2(380, 160))
	ach.unlock("shipwright")
	ach.unlock("overnight_delivery")
	for i in 8:
		ach._tick_card(0.25)
	check(not ach._card.visible, "no card while the morning note is up")
	fake_hud.note = Rect2()
	ach._tick_card(0.25)
	check(ach._card.visible and ach._card_name.text.contains(" and ") and ach._card_title.text.begins_with("2 "),
		"two unlocked at once come as one card (%s / %s)" % [ach._card_name.text, ach._card_title.text])
	var seen_names := [ach._card_name.text]
	for i in 30:
		ach._tick_card(0.25)
		if ach._card.visible and ach._card_name.text not in seen_names:
			seen_names.append(ach._card_name.text)
	check(seen_names.size() == 1, "and no second card after it (%s)" % [seen_names])
	# A card already up when the note slides in steps below it.
	ach.unlock("first_page")
	ach._tick_card(0.25)
	fake_hud.note = Rect2(Vector2(1200, 74), Vector2(380, 160))
	ach._tick_card(0.25)
	check(ach._card.position.y >= 74 + 160, "a card already up moves below the morning note (y %.0f)" % ach._card.position.y)
	fake_hud.queue_free()

	ach.reset_all()
	print("TOTAL FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
