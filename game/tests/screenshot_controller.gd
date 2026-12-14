extends SceneTree
# Screenshots of the game as a controller player sees it (needs xvfb-run). From the repo root:
#   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --resolution 1600x900 --script res://tests/screenshot_controller.gd
# Writes /tmp/shots/pad_*.png: settings (controller rebinding), controls list,
# a key hint, the notebook, the map, the workshop and a first-aid game, all
# with controller button names. Uses a throwaway save folder.
const OUT := "/tmp/shots"
var menus
var settings


func _initialize():
	go.call_deferred()


func shot(name: String, wait := 6) -> void:
	for i in wait:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s/pad_%s.png" % [OUT, name])
	print("saved ", name)


func go():
	DirAccess.make_dir_recursive_absolute(OUT)
	menus = root.get_node("Menus")
	settings = root.get_node("Settings")
	var sg = root.get_node("SaveGame")
	sg.slot_dir = "user://pad_shots_%d/" % OS.get_process_id()
	sg.legacy_path = sg.slot_dir + "legacy.json"
	sg.set_slot(0)
	settings.using_gamepad = true
	settings.changed.emit()
	change_scene_to_file("res://scenes/ui/title_screen.tscn")
	await shot("title", 40)
	menus.open_settings()
	var tabs = root.find_child("Tabs", true, false)
	for i in tabs.get_tab_count():
		if tabs.get_tab_title(i) == "Controls":
			tabs.current_tab = i
	await process_frame
	var sc := tabs.get_current_tab_control() as ScrollContainer
	if sc:
		await process_frame
		sc.scroll_vertical = int(sc.get_v_scroll_bar().max_value)
	await shot("settings_controller", 8)
	menus.close_all()
	change_scene_to_file("res://scenes/world/test_island.tscn")
	for i in 40:
		await process_frame
	paused = false
	var hud = current_scene.find_child("HUD", true, false)
	menus.open_pause()
	menus.open_controls()
	await shot("controls", 8)
	menus.close_all()
	paused = false
	settings.using_gamepad = true
	hud.objective.show_hint("{crouch} crouch and creep closer    {toss} toss a treat    {interact} help it, gently", true)
	await shot("hint", 20)
	hud.objective.clear_hint()
	hud._toggle_archive()
	await shot("notebook", 12)
	hud._toggle_archive()
	hud._open_map()
	await shot("map", 30)
	hud._close_map()
	hud._open_workshop()
	await shot("workshop", 12)
	hud._close_workshop()
	var ui = load("res://scripts/care/field_aid_ui.gd").new()
	ui.game = "untangle"
	ui.creature_name = "puffin"
	root.add_child(ui)
	ui.start_now()
	await shot("field_untangle", 12)
	ui.simulate(0.6)
	var t = load("res://scripts/care/treatment_ui.gd").new()
	t.game = "bandage"
	t.creature_name = "puffin"
	root.add_child(t)
	await shot("table_bandage", 12)
	t.simulate(0.6)
	quit()
