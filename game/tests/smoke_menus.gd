extends SceneTree
# Headless test for save slots, the pause menu and the other menus. From the repo root:
#   godot --headless --path game --script res://tests/smoke_menus.gd
# Uses a throwaway save folder, so real save slots are never touched.
var sg; var menus; var clock; var settings
var scene; var failures := 0
var dir := ""


func check(ok, label) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1


func frames(n: int) -> void:
	for i in n:
		await process_frame


func _initialize():
	sg = root.get_node("SaveGame"); menus = root.get_node("Menus")
	clock = root.get_node("GameClock"); settings = root.get_node("Settings")
	dir = "user://menus_test_%d/" % OS.get_process_id()
	sg.slot_dir = dir
	sg.legacy_path = dir + "pelicarn_save.json"
	sg.set_slot(0)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	run.call_deferred()


func run():
	# The island with no slot picked saves to the old single file (as tests and F6 do).
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await frames(8)
	clock.day = 3
	sg.save()
	check(FileAccess.file_exists(sg.legacy_path), "scratch save goes to the old single file")

	print("1. migration")
	check(sg.migrate_legacy(), "old save moved")
	check(FileAccess.file_exists(sg.slot_path(1)) and not FileAccess.file_exists(sg.legacy_path), "now in slot 1")
	var info1 = sg.slot_info(1)
	check(info1.exists and info1.day == 3, "slot 1 info (day %d)" % info1.day)
	check(not sg.migrate_legacy(), "migrates only once")

	print("2. new game in slot 2")
	OS.delay_msec(1100)
	sg.start_new(2, false)
	check(sg.slot == 2 and sg.save_path == sg.slot_path(2), "slot 2 picked")
	check(clock.day == 1 and sg.play_time == 0.0, "state reset")
	clock.day = 5
	clock.time_of_day = 14.5
	sg.play_time = 125.0
	sg.save()
	var info2 = sg.slot_info(2)
	print("   ", info2)
	check(info2.exists and info2.day == 5 and is_equal_approx(info2.time, 14.5), "slot 2 day and time")
	check(info2.play_time >= 125.0 and info2.saved_at > 0 and info2.rank != "", "slot 2 play time, date, rank")
	check(info2.location != "", "slot 2 location: " + str(info2.location))
	check(not sg.slot_info(3).exists, "slot 3 empty")
	check(sg.latest_slot() == 2, "latest slot is 2")

	print("3. load slot 1 and slot 2")
	sg.load_slot(1, false)
	sg.load_into(scene)
	await frames(3)
	check(clock.day == 3 and sg.slot == 1, "slot 1 loaded (day %d)" % clock.day)
	sg.load_slot(2, false)
	check(sg.play_time >= 125.0, "play time restored")
	sg.load_into(scene)
	await frames(3)
	check(clock.day == 5, "slot 2 loaded (day %d)" % clock.day)

	print("4. pause menu and stuck button")
	var player = get_first_node_in_group("player")
	var ship = get_first_node_in_group("ship")
	player.global_position = Vector3(400, 40, 400)
	player.velocity = Vector3(0, -30, 0)
	menus.open_pause()
	check(paused and menus.is_open() and menus.top_kind() == "pause", "pause menu open, game paused")
	menus.unstick()
	check(not paused and not menus.is_open(), "stuck button closes the menu")
	var deck = ship.to_global(Vector3(-2, 8.3, 0))
	check(player.global_position.distance_to(deck) < 0.5 and player.velocity == Vector3.ZERO, "player back on deck")
	await frames(20)
	check(ship.is_aboard(player),
		"player stays aboard (y %.1f)" % player.global_position.y)
	menus.open_pause()
	menus.back()
	check(not paused and not menus.is_open(), "back resumes")

	print("5. other screens")
	menus.open_pause()
	menus.open_settings()
	await frames(2)
	var tabs = root.find_child("Tabs", true, false)
	check(menus.top_kind() == "settings" and tabs and tabs.get_tab_count() == 4, "settings has 4 tabs")
	menus.back()
	check(menus.top_kind() == "pause" and paused, "back to pause menu")
	menus.open_controls()
	check(menus.top_kind() == "controls", "controls list")
	menus.close_all()
	menus.resume()
	menus.open_slots("load")
	await frames(2)
	var rows = root.find_children("Slot*", "Button", true, false)
	check(rows.size() == 3 and rows[2].disabled, "load list: 3 slots, empty one disabled")
	menus.close_all()
	menus.open_credits()
	check(menus.top_kind() == "credits", "credits")
	menus.close_all()

	print("6. rebinding")
	var cfg_path := "user://settings.cfg"
	var backup = FileAccess.get_file_as_string(cfg_path) if FileAccess.file_exists(cfg_path) else null
	menus.open_settings()
	await frames(2)
	var b := Button.new()
	menus._start_rebind("jump", b)
	var k := InputEventKey.new()
	k.physical_keycode = KEY_J
	k.pressed = true
	menus._capture_rebind(k)
	var first = InputMap.action_get_events("jump").filter(func(e): return e is InputEventKey)[0]
	check(first.physical_keycode == KEY_J, "jump rebound to J")
	menus._start_rebind("interact", b)
	menus._capture_rebind(k)
	await frames(1)
	check(menus._rebind_warning.visible, "duplicate key warning")
	settings.reset_bindings()
	first = InputMap.action_get_events("jump").filter(func(e): return e is InputEventKey)[0]
	check(first.physical_keycode == KEY_SPACE, "reset to Space")
	# Graphics look options reach the art knobs.
	var LG = load("res://scripts/art/look_grass.gd")
	var LP = load("res://scripts/art/look_profile.gd")
	settings.set_value("grass", 0)
	check(not LG.enabled, "grass off")
	settings.set_value("grass", 1)
	check(LG.enabled and LG.range_m <= 28.0, "grass close by")
	settings.set_value("quality", 0)
	check(LP.quality == "low", "quality low reaches LookProfile")
	settings.set_value("surface_detail", 0.5)
	check(is_equal_approx(LP.detail, 0.3), "surface detail scales the quality's detail")
	settings.set_value("art_style", 1)
	check(not LP.grounded and not LG.enabled, "classic toon: no grass")
	settings.set_value("art_style", 0)
	settings.set_value("grass", 2)
	settings.set_value("quality", 2)
	settings.set_value("surface_detail", 1.0)
	check(LP.grounded and LG.enabled and LP.quality == "high" and is_equal_approx(LP.detail, 1.0), "look back to defaults")
	menus.close_all()
	b.free()
	if backup != null:
		var f := FileAccess.open(cfg_path, FileAccess.WRITE)
		f.store_string(backup)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(cfg_path))

	print("7. delete")
	sg.delete_slot(2)
	check(not sg.slot_info(2).exists and sg.latest_slot() == 1, "slot 2 deleted")

	print("8. title screen")
	sg.set_slot(0)
	root.remove_child(scene)
	scene.free()
	change_scene_to_file("res://scenes/ui/title_screen.tscn")
	await frames(5)
	var title = current_scene
	check(title != null and title._continue.visible and not title._load.disabled, "title shows Continue")
	sg.delete_slot(1)
	title._refresh_menu()
	check(not title._continue.visible and title._load.disabled, "no saves: Continue hidden")

	print("9. loading picture (round 5 video review: no black screen)")
	menus.change_scene("res://scenes/world/test_island.tscn")
	var shown = null
	for i in 400:
		await process_frame
		if menus.loading_screen() != null:
			shown = menus.loading_screen()
			break
	check(shown != null, "loading the world shows the loading picture")
	if shown:
		await frames(2)
		var pics: Array = shown.find_children("*", "TextureRect", true, false).filter(func(t): return t.texture != null)
		check(pics.size() >= 2, "with the picture and the logo (%d)" % pics.size())
		check(shown.tip_text() != "" and not shown.tip_text().contains("{"), "and a tip with its keys filled in (%s)" % shown.tip_text())
	var loaded := false
	for i in 2000:
		await process_frame
		if current_scene != null and current_scene.is_in_group("world") and menus.loading_screen() == null and not menus._changing:
			loaded = true
			break
	check(loaded, "the world is loaded and the picture fades away")
	await frames(5)

	for i in range(1, 4):
		sg.delete_slot(i)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dir + "pelicarn_save.json.migrated"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dir))
	print("FAILURES ", failures)
	quit(failures)
