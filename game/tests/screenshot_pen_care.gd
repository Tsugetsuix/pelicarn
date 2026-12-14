extends SceneTree
# Push 1 C: the pen answers your care, and the release moment. Needs a display:
#   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --resolution 1600x900 --script res://tests/screenshot_pen_care.gd -- /tmp/shots [only]
# Writes <dir>/p1c_pen_unhappy.png (empty bowl, dry basin, no nook, lamp off,
# patient hunched), p1c_pen_cared.png (everything right, eating its fish),
# p1c_pen_bath.png (bathing in seawater), p1c_release_basket.png (basket
# tipped open) and p1c_release_lookback.png (stepped out, looking back).
# `only` = a comma list of those names without "p1c_" (default: all).
var scene; var player; var ship; var clock
var dir := "/tmp/shots"
var only: Array = []


func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		dir = args[0].trim_suffix("/")
	if args.size() > 1:
		only = args[1].split(",")
	root.get_node("SaveGame").save_path = "user://shot_p1c_%d.json" % OS.get_process_id()
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	go.call_deferred()


func frames(n: int):
	for i in n: await process_frame


func wanted(n: String) -> bool:
	return only.is_empty() or n in only


func shot(shot_name: String, settle: int = 8):
	await frames(settle)
	var img = root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png("%s/p1c_%s.png" % [dir, shot_name])
	print("wrote p1c_", shot_name)


## Camera at `pos` (the player's feet, player hidden) looking along yaw/pitch.
func view(pos: Vector3, yaw_deg: float, pitch_deg: float, hide_player := true):
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.get_node("CameraPivot").global_rotation = Vector3(deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), 0)
	player.get_node("Visual").global_rotation = Vector3(0, deg_to_rad(yaw_deg), 0)
	player.get_node("Visual").visible = not hide_player


func go():
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn")
	clock = root.get_node("GameClock")
	await frames(10)
	var t = root.get_node_or_null("Tutorial")
	if t and t.has_method("skip"):
		t.skip()
	clock.skip_to_hour(11.0)
	clock.paused = true
	var c = null
	for n in get_nodes_in_group("creature"):
		if n.species_id == "puffin":
			c = n
	var found: Vector3 = c.found_position
	var enc: Node3D = ship.get_node("EnclosureA")
	c.brain.settle()
	c.injury = ""
	player.pick_up(c)
	await frames(3)
	player.global_position = enc.to_global(Vector3(-1.2, 0.3, -1.6))
	player.get_node("Visual").global_rotation = Vector3(0, enc.global_rotation.y + PI, 0)
	await frames(4)
	player.drop()
	await frames(20)
	var yaw := rad_to_deg(enc.global_rotation.y)
	# From the doorway (front, pen-local -z), looking into the pen.
	# The camera hangs about 3.5 m behind this point (the player is hidden).
	var door := enc.to_global(Vector3(0.3, 0.3, -1.6))
	if wanted("pen_unhappy"):
		enc.set_option("lamp", "late_dark", true)  # off at 11:00
		enc.set_option("basin", "empty", true)
		enc.set_option("nook", "none", true)
		enc.settings.mess = 3
		enc.refresh()
		view(door, yaw + 180.0, -24.0)
		await frames(36)
		print("   activity ", c.care_mood.activity, " hunch ", c.care_mood._hunch, " issues ", c.care_mood.issues)
		await shot("pen_unhappy")
	# Everything right; the meal went in 11 s ago (clock paused: it stays mid-meal).
	enc.settings.mess = 0
	enc.settings.swept = true
	enc.set_option("lamp", "dusk", true)
	enc.set_option("basin", "sea", true)
	enc.set_option("nook", "burrow", true)
	enc.set_option("food", "fish", true)
	c.feed("fish")
	var per_hour: float = clock.minutes_per_day * 60.0 / 24.0
	c.fed_at = c.care_mood.clock_hours() - 11.6 / per_hour
	c.care_mood.happy_t = 0.0
	if wanted("pen_cared"):
		view(door, yaw + 180.0, -24.0)
		await frames(36)
		print("   activity ", c.care_mood.activity, " meal ", enc.meal_left(), " hunch ", c.care_mood._hunch)
		await shot("pen_cared")
	if wanted("pen_bath"):
		c.fed_at = c.care_mood.clock_hours() - 60.0 / per_hour
		clock.paused = false
		clock.skip_to_hour(12.12)
		clock.paused = true
		var b: Vector3 = enc.get_node("Basin").global_position
		var from_b: Vector3 = enc.to_global(Vector3(-1.2, 0.3, 0.2))
		var d := b - from_b
		view(from_b, rad_to_deg(atan2(-d.x, -d.z)), -26.0)
		await frames(36)
		print("   activity ", c.care_mood.activity, " lift ", c.care_mood._bath_lift(enc))
		await shot("pen_bath")
	if wanted("release_basket") or wanted("release_lookback"):
		# Back on the beach at sunset: healed, set free where it was found.
		clock.paused = false
		clock.skip_to_hour(18.4)
		clock.paused = true
		c.state = 2
		c.recovery = 100.0
		player.get_node("Visual").visible = true
		player.pick_up(c)
		await frames(3)
		var from := found + Vector3(1.5, 0.6, 2.5)
		player.global_position = from
		player.get_node("Visual").global_rotation = Vector3(0, deg_to_rad(210.0), 0)
		player.get_node("CameraPivot").global_rotation = Vector3(deg_to_rad(-12.0), deg_to_rad(180.0), 0)
		await frames(10)
		var freed_before: Array = get_nodes_in_group("wildlife")
		c._release(player)
		var freed = null
		for w in get_nodes_in_group("wildlife"):
			if w not in freed_before:
				freed = w
		if freed == null:
			print("   no freed animal (wildlife off?)")
			quit()
			return
		player.crouching = true
		while freed.brain.release_t < 1.45:
			await process_frame
		await shot("release_basket", 0)
		while freed.brain.release_t < 4.35:
			await process_frame
		await shot("release_lookback", 0)
	quit()
