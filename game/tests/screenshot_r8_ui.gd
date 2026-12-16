extends SceneTree
# Round 8 UI shots: workshop, morning note, island title card. Needs xvfb-run.
#   xvfb-run -a godot --path game --resolution 1600x900 --script res://tests/screenshot_r8_ui.gd -- <dir> <prefix>
func _initialize() -> void:
	var scene: Node = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	go.call_deferred(scene)


func go(scene: Node) -> void:
	var args := OS.get_cmdline_user_args()
	var dir: String = args[0] if args.size() > 0 else "/tmp/shots"
	var prefix: String = args[1] if args.size() > 1 else "r8"
	DirAccess.make_dir_recursive_absolute(dir)
	root.get_node("Tutorial").skipped = true
	for i in 30: await process_frame
	var hud: Node = scene.get_node("HUD")
	var gm: Node = root.get_node("GameClock")
	gm.time_of_day = 9.0
	# Island title card (the first-arrival one).
	hud._moments.title("NORTHERN SEA", "Puffin Isle", "", 2.0)
	await create_timer(0.9).timeout
	root.get_viewport().get_texture().get_image().save_png("%s/%s_title.png" % [dir, prefix])
	await create_timer(3.5).timeout
	# Morning note.
	hud.show_morning_summary()
	await create_timer(1.0).timeout
	root.get_viewport().get_texture().get_image().save_png("%s/%s_morning.png" % [dir, prefix])
	print("morning left ", hud._morning_left)
	await create_timer(9.5).timeout
	print("morning visible after 10 s: ", hud.morning_summary_visible())
	root.get_viewport().get_texture().get_image().save_png("%s/%s_morning_after.png" % [dir, prefix])
	hud._open_workshop()
	for i in 8: await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s/%s_workshop.png" % [dir, prefix])
	quit()
