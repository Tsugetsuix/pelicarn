extends SceneTree
# Push 1 part B shots: the first aid and treatment close-ups and the careful carry
# (needs a display, e.g. xvfb-run). From the game folder:
#   xvfb-run -a godot --path . --resolution 1600x900 --script res://tests/screenshot_closeup.gd -- [out dir] [what]
# what: all (default), carry, field, table. Writes <out>/p1b_carry_side.png,
# p1b_carry_front.png, p1b_field_<game>.png, p1b_field_calm.png, p1b_table_bandage.png.
var scene; var player; var ship
var out_dir := "/tmp/shots"
var what := "all"
## Field cases to shoot (third argument, comma separated).
var cases: Array = ["hurt_wing", "tangled", "oiled", "chilled", "stuck", "thorns"]
var IDB

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	if args.size() > 1:
		what = args[1]
	if args.size() > 2:
		cases = Array(args[2].split(","))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://pelicarn_save.json"))
	root.get_node("Wildlife").enabled = false
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	IDB = load("res://scripts/data/injury_db.gd")
	go.call_deferred()

func frames(n):
	for i in n: await process_frame

func shot(name: String, wait := 15):
	await frames(wait)
	var img = root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(out_dir)
	img.save_png("%s/%s.png" % [out_dir, name])
	print("wrote %s/%s.png" % [out_dir, name])

func face(p, target: Vector3):
	var to: Vector3 = target - p.global_position
	var yaw := atan2(-to.x, -to.z)
	p.get_node("Visual").global_rotation = Vector3(0, yaw, 0)
	p.get_node("CameraPivot").global_rotation = Vector3(deg_to_rad(-20.0), yaw, 0)

func go():
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn")
	root.get_node("GameClock").skip_to_hour(11.0)
	await frames(10)
	var t = root.get_node_or_null("Tutorial")
	if t and t.has_method("skip"):
		t.skip()
	# Let the island title and the first toasts fade first.
	await create_timer(7.0).timeout
	var start = null
	for n in get_nodes_in_group("creature"):
		if n.species_id == "puffin":
			start = n
	var spot: Vector3 = start.global_position
	start.global_position += Vector3(0, 0, -200)
	start.found_position = start.global_position
	if what in ["all", "carry"]:
		await carry_shots(spot)
	if what in ["all", "field"]:
		await field_shots(spot)
	if what in ["all", "table"]:
		await table_shots()
	quit()

func make_puffin(spot: Vector3, case_id: String):
	var c = load("res://scenes/props/injured_puffin.tscn").instantiate()
	scene.add_child(c)
	c.global_position = spot
	c.found_position = spot
	await frames(2)
	c.injury = case_id
	c.aided = case_id == ""
	c.brain.settle(120.0)
	return c

func carry_shots(spot: Vector3):
	var c = await make_puffin(spot + Vector3(3, 0, 0), "hurt_wing")
	c.aided = true
	player.global_position = spot
	player.velocity = Vector3.ZERO
	await frames(5)
	player.pick_up(c)
	face(player, spot + Vector3(0, 0, -5))
	await frames(20)
	var cam := Camera3D.new()
	scene.add_child(cam)
	var fwd: Vector3 = -player.get_node("Visual").global_basis.z
	var right: Vector3 = player.get_node("Visual").global_basis.x
	var mid: Vector3 = player.global_position + Vector3(0, 1.05, 0)
	cam.global_position = mid + right * 2.6 + fwd * 0.4 + Vector3(0, 0.15, 0)
	cam.look_at(mid, Vector3.UP)
	cam.fov = 40.0
	cam.make_current()
	await shot("p1b_carry_side")
	cam.global_position = mid + fwd * 2.6 + right * 0.5 + Vector3(0, 0.2, 0)
	cam.look_at(mid, Vector3.UP)
	await shot("p1b_carry_front")
	# Round 6: the player's own views while carrying (third person from
	# behind, then first person: the puffin low on the right, face showing).
	player.camera.make_current()
	face(player, spot + Vector3(0, 0, -5))
	await shot("p1b_carry_back", 30)
	player.set_first_person(true)
	player.get_node("CameraPivot").global_rotation.x = deg_to_rad(-12.0)
	await shot("p1b_carry_fp", 30)
	player.set_first_person(false)
	cam.make_current()
	# Putting it down, part way through (gentle lower).
	player.drop()
	await shot("p1b_carry_putdown", 8)
	cam.queue_free()
	await frames(2)
	if is_instance_valid(c):
		c.queue_free()
	player.camera.make_current()
	await frames(2)

func field_shots(spot: Vector3):
	for case_id in cases:
		var c = await make_puffin(spot, case_id)
		var game: String = IDB.field_game(case_id)
		player.set_first_person(false)
		player.global_position = spot + Vector3(0.6, 0.1, 1.7)
		player.velocity = Vector3.ZERO
		face(player, spot)
		await frames(5)
		c.interact(player)
		await frames(3)
		var ui = c.field_aid.open_ui()
		if ui == null:
			print("no ui for ", case_id)
			continue
		# Round 6: the very first frames of the close-up (no pass behind the head).
		await shot("p1b_field_%s_start" % ui.game, 1)
		ui.start_now()
		# Slow software frames: keep the host from giving up on it meanwhile.
		c.field_aid._started = Time.get_ticks_msec() / 1000.0 + 3600.0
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
				ui.set_hold(0)
				ui._tense_t = 60.0
			"soothe":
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
		ui.hold_for_test = true
		await shot("p1b_field_" + ui.game, 8)
		if is_instance_valid(ui) and not ui._done:
			if case_id == "hurt_wing":
				ui._tense_t = 0.0
				ui.hold_for_test = false
				ui.begin_calm(0.9)
				await shot("p1b_field_calm", 2)
			else:
				ui.simulate(0.8)
		await frames(40)
		if player.carried:
			var held = player.carried
			player.carried = null
			held.queue_free()
		if is_instance_valid(c):
			c.queue_free()
		await frames(3)

func table_shots():
	var table = null
	for n in get_nodes_in_group("treatment_table"):
		if n.visible:
			table = n
	if table == null:
		print("no table")
		return
	var c = await make_puffin(table.global_position + Vector3(2, 0, 0), "hurt_wing")
	c.aided = true
	var tp: Vector3 = table.global_position
	var dir: Vector3 = (table.global_basis.x).normalized()
	player.global_position = tp + dir * 1.1
	player.velocity = Vector3.ZERO
	face(player, tp)
	await frames(10)
	player.pick_up(c)
	await frames(5)
	table.interact(player)
	await frames(3)
	var ui = table.open_ui()
	if ui == null:
		print("no table ui")
		return
	await shot("p1b_table_start", 1)
	ui._started = true
	table._started = Time.get_ticks_msec() / 1000.0 + 3600.0
	for i in 9:
		ui._bandage_key(ui._step % 4)
		ui._t += 0.3
	ui._say("Nice and snug!")
	ui._flash_t = 60.0
	ui.hold_for_test = true
	await shot("p1b_table_bandage", 8)
	ui.simulate(0.8)
	await shot("p1b_table_after", 60)
