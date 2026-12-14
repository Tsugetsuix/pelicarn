extends SceneTree
# Screenshots of the title screen and every menu (needs xvfb-run). From the repo root:
#   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --resolution 1600x900 --script res://tests/screenshot_menus.gd
# Writes /tmp/shots/menu_*.png. Uses a throwaway save folder so real slots are untouched.
const OUT := "/tmp/shots"
var menus; var sg

func _initialize():
	go.call_deferred()


func shot(name: String, wait := 6) -> void:
	for i in wait: await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s/menu_%s.png" % [OUT, name])
	print("saved ", name)


func go():
	DirAccess.make_dir_recursive_absolute(OUT)
	menus = root.get_node("Menus"); sg = root.get_node("SaveGame")
	sg.slot_dir = "user://menu_shots_%d/" % OS.get_process_id()
	sg.legacy_path = sg.slot_dir + "legacy.json"
	# One saved game in slot 2 so the slot list and Continue show something.
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(sg.slot_dir))
	var f = FileAccess.open(sg.slot_path(2), FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 2, "clock": {"day": 6, "time": 15.5}, "archive": {"puffin": {"rescues": 1}, "hedgehog": {"rescues": 1}},
		"progress": {"reputation": 8}, "meta": {"play_time": 4520.0, "saved_at": int(Time.get_unix_time_from_system()) - 3600,
		"released": 2, "rank": "Deckhand", "location": "Bramble Isle"}}))
	f.close()
	change_scene_to_file("res://scenes/ui/title_screen.tscn")
	await shot("title", 40)
	menus.open_slots("load")
	await shot("slots_load")
	menus.back()
	menus.open_slots("new")
	await shot("slots_new")
	menus.close_all()
	menus.open_play_together()
	await shot("play_together", 12)
	menus.close_all()
	menus.open_credits()
	await shot("credits")
	menus.close_all()
	# Achievements: a few earned (one secret), some on their way.
	var ach = root.get_node("Achievements")
	ach.reset_all()
	ach.enabled = true
	for id in ["first_page", "keen_eye", "gently_does_it", "homeward_bound", "umbrella_weather", "butterfingers"]:
		ach.earned[id] = int(Time.get_unix_time_from_system()) - 7200
	ach.stats["salvage"] = 4
	ach.sets["islands"] = ["puffin_isle", "bramble_isle", "gullrock"]
	menus.open_achievements()
	await shot("achievements")
	menus.close_all()
	menus.open_settings()
	var tabs = root.find_child("Tabs", true, false)
	for i in tabs.get_tab_count():
		tabs.current_tab = i
		await shot("settings_" + tabs.get_tab_title(i).to_lower())
	menus.close_all()
	# Pause menu over the game.
	sg.set_slot(0)  # fresh game (no file in the throwaway folder)
	change_scene_to_file("res://scenes/world/test_island.tscn")
	for i in 30: await process_frame
	menus.open_pause()
	await shot("pause", 8)
	menus.open_controls()
	await shot("controls")
	menus.close_all()
	menus.open_crew()
	await shot("crew", 12)
	menus.close_all()
	paused = false
	await shot("hud", 8)
	root.get_node("Progress").supplies += 1  # the status chips show too: the card must sit below them
	await shot("hud_chips", 4)
	ach.unlock("night_owl")
	await shot("achievement_card", 20)
	ach.reset_all()
	# Chat log, an emote bubble and the emote wheel.
	var social = root.get_node("Social")
	social.chat_received.emit(2, "Skylark", Color(0.35, 0.7, 1.0), "Found the puffin by the rock pools!")
	social.chat_received.emit(1, "Deckhand", Color(0.95, 0.75, 0.25), "On my way, bring the basket")
	social.send_emote("cheer")
	var sui = root.find_child("SocialUI", true, false)
	sui._open_wheel()
	await shot("social", 10)
	sui._close_wheel(false)
	for i in range(1, 4):
		sg.delete_slot(i)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(sg.slot_dir))
	quit()
