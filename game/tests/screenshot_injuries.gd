extends SceneTree
# Screenshots of the injury cases (needs a display, e.g. xvfb-run). From the game folder:
#   godot --path . --resolution 1280x720 --script res://tests/screenshot_injuries.gd [-- <out dir>]
# Writes <out>/inj_cue_<case>.png (how each case shows on the animal),
# inj_field_<game>.png (each first-aid game, part way through) and
# inj_table_wash.png (the new wash game at the treatment table).
# Default out dir: /tmp/shots. A second argument picks cases: -- /tmp/shots tangled,stuck
var scene; var player; var ship
var out_dir := "/tmp/shots"
## Only these cases (all when empty): -- <dir> tangled,oiled
var only: Array = []
var IDB

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	if args.size() > 1:
		only = Array(args[1].split(","))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://pelicarn_save.json"))
	root.get_node("Wildlife").enabled = false
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	IDB = load("res://scripts/data/injury_db.gd")
	go.call_deferred()

func frames(n):
	for i in n: await process_frame

func shot(name: String):
	await frames(30)
	var img = root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(out_dir)
	img.save_png("%s/%s.png" % [out_dir, name])
	print("wrote %s/%s.png" % [out_dir, name])

func look_at_creature(c, dist := 1.5, side := 0.6):
	var at: Vector3 = c.global_position
	player.global_position = at + Vector3(side, 0.1, dist)
	player.velocity = Vector3.ZERO
	var to: Vector3 = at - player.global_position
	var yaw := atan2(-to.x, -to.z)
	player.get_node("Visual").global_rotation = Vector3(0, yaw, 0)
	player.get_node("CameraPivot").global_rotation = Vector3(deg_to_rad(-38.0), yaw, 0)

func go():
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn")
	root.get_node("GameClock").skip_to_hour(11.0)
	await frames(10)
	var t = root.get_node_or_null("Tutorial")
	if t and t.has_method("skip"):
		t.skip()
	var start = null
	for n in get_nodes_in_group("creature"):
		if n.species_id == "puffin":
			start = n
	var spot: Vector3 = start.global_position
	for n in get_nodes_in_group("creature"):
		n.global_position += Vector3(0, 0, -200)
		n.found_position = n.global_position
	var by_game := {}
	for id in IDB.all_ids():
		if not only.is_empty() and id not in only:
			continue
		var case: Dictionary = IDB.get_case(id)
		var species := "puffin" if "hopper" in case.families else "hedgehog"
		var c = load("res://scenes/props/injured_%s.tscn" % species).instantiate()
		scene.add_child(c)
		c.global_position = spot
		c.found_position = spot
		await frames(2)
		c.injury = id
		c.aided = false
		c.brain.settle(120.0)
		# Close-up with a camera of its own (and the player out of the way).
		player.global_position = spot + Vector3(6, 0.5, 6)
		var cam := Camera3D.new()
		scene.add_child(cam)
		var size: float = 0.9 if species == "puffin" else 1.0
		# From the front-left (the models face -Z), a little above.
		var front: Vector3 = (c.global_basis * Vector3(-0.55, 0.0, -1.0)).normalized()
		cam.global_position = spot + (front * 1.1 + Vector3(0, 0.75, 0)) * size
		cam.look_at(spot + Vector3(0, 0.18, 0), Vector3.UP)
		cam.fov = 45.0
		cam.make_current()
		await frames(20)
		await shot("inj_cue_" + id)
		cam.queue_free()
		await frames(1)
		player.set_first_person(false)
		look_at_creature(c, 1.4, 0.2)
		# Over the player's shoulder, the animal in front (the panel sits to the right).
		var cam2 := Camera3D.new()
		scene.add_child(cam2)
		var back: Vector3 = (player.global_position - spot)
		back.y = 0.0
		back = back.normalized()
		var side: Vector3 = back.cross(Vector3.UP).normalized()
		cam2.global_position = spot + back * 2.6 + side * 1.6 + Vector3(0, 1.6, 0)
		cam2.look_at(spot - side * 0.9 + Vector3(0, 0.2, 0), Vector3.UP)
		cam2.fov = 55.0
		cam2.make_current()
		# The first aid, part way through.
		if not by_game.has(case.field):
			by_game[case.field] = true
			c.interact(player)
			await frames(3)
			var ui = c.field_aid.open_ui()
			if ui:
				ui.start_now()
				match ui.game:
					"untangle":
						ui.press_dir(ui._end_dir)
						ui.press_dir(ui._end_dir)
						ui.step(0.4)
					"splint":
						ui.set_hold(1)
						for i in 30:
							ui.step(0.05)
						ui._flinch_t = 0.0
						# Show the tell before a flinch (amber, trembling): time to let go.
						ui.set_hold(0)
						ui._tense_t = 60.0  # (slow software frames: keep it showing)
					"soothe":
						ui.set_hold(1)
						for i in 50:
							ui.set_hold(1 if ui._inhaling() else 0)
							ui.step(0.05)
						ui.set_hold(1)
					"towel":
						ui._folds = 1
						ui.step(0.3)
					"warm":
						for i in 4:
							ui.rub(i % 2)
							ui.step(0.3)
					"lever":
						ui._heaves = [0.9]
						ui.step(0.5)
				ui._say({"untangle": "A loop comes free!", "splint": "It's tensing up...", "soothe": "Trust grows...",
					"towel": "Wrapped!", "warm": "Warmer...", "lever": "Heave! It budges."}.get(ui.game, ""))
				ui._flash_t = 60.0
				await shot("inj_field_" + ui.game)
				# It may have finished by itself while the shot waited (round 3, B13).
				if is_instance_valid(ui) and not ui._done:
					ui.simulate(0.8)
				await frames(3)
		if player.carried:
			player.carried = null
		cam2.queue_free()
		c.queue_free()
		await frames(2)
	# The new table game.
	var UI = load("res://scripts/care/treatment_ui.gd")
	var u = UI.new()
	u.game = "wash"
	u.creature_name = "puffin"
	u.title_override = "Wash off the oil"
	scene.add_child(u)
	await frames(2)
	u._started = true
	u.scrub(u._spot_dir)
	u._t += 0.3
	u._spots_done = 2
	u._say("Sparkling!")
	await shot("inj_table_wash")
	u.close()
	quit()
