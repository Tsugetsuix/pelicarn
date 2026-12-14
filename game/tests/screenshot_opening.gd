extends SceneTree
# Screenshots of the guided opening (Archivist Wren walking the first rescue
# with you). Needs a display, e.g. xvfb-run:
#   xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --resolution 1600x900 --script res://tests/screenshot_opening.gd -- /tmp/shots
# Saves <dir>/opening_01_ramp.png, _02_sneak, _03_first_aid, _04_table, _05_pen.
# Uses its own empty save, so your save is untouched.
var scene; var player; var ship; var hud; var tut
var dir := "/tmp/shots"


func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		dir = args[0].trim_suffix("/")
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://shot_opening_%d.json" % OS.get_process_id()
	tut = root.get_node("Tutorial")
	tut.guide_enabled = true
	tut.reset()
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn"); hud = scene.get_node("HUD")
	go.call_deferred()


func wait(s: float):
	await create_timer(s).timeout


func shot(shot_name: String):
	await process_frame
	await process_frame
	var img = root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png("%s/opening_%s.png" % [dir, shot_name])
	var g = tut.guide()
	print("shot ", shot_name, " beat=", g.beat if g else -1, " anim=", g.anim if g else "-", " wren=", g.global_position if g else Vector3.ZERO,
		" player=", player.global_position, " say=", hud.feed.state().say, " goal=", hud.objective.goal_visible())


func face(from: Vector3, to: Vector3, pitch_deg := -14.0):
	var d := to - from
	var yaw := atan2(-d.x, -d.z)
	player.global_position = from
	player.velocity = Vector3.ZERO
	player.get_node("Visual").global_rotation = Vector3(0, yaw, 0)
	player.get_node("CameraPivot").global_rotation = Vector3(deg_to_rad(pitch_deg), yaw, 0)


func creature():
	for c in get_nodes_in_group("creature"):
		if c.species_id == "puffin":
			return c


func go():
	await wait(1.6)
	var g = tut.guide()
	# 1. The hello at the foot of the beak ramp: look back at Wren and you.
	var pivot = player.get_node("CameraPivot")
	pivot.global_rotation = Vector3(deg_to_rad(-10), ship.global_rotation.y + PI * 0.82, 0)
	await wait(2.5)
	await shot("01_ramp")
	# 2. Near the puffin: she crouches and whispers.
	tut._moved = 20.0; tut._looked = 2.0
	var c = creature()
	c.brain.settle(300.0)
	face(c.global_position + Vector3(4.0, 0.6, 9.0), c.global_position)
	for i in 80:
		g = tut.guide()
		if g and g.beat >= g.Beat.SNEAK and g._path.is_empty() and g._path_key == "near":
			break
		c.brain.settle(300.0)
		await wait(0.5)
	g = tut.guide()
	var back: Vector3 = g.global_position - c.global_position
	back.y = 0.0
	back = back.normalized()
	var side := back.rotated(Vector3.UP, PI / 2)
	# You crouch beside Wren; the camera looks past you both at the puffin.
	face(g.global_position + back * 0.6 + side * 1.6 + Vector3.UP * 0.4, c.global_position, -12.0)
	Input.action_press("crouch")
	await wait(2.5)
	await shot("02_sneak")
	Input.action_release("crouch")
	# 3. First aid with Wren close by (she is beyond the puffin).
	c.brain.settle(300.0)
	g = tut.guide()
	face(c.global_position - back * 1.2 - side * 1.2 + Vector3.UP * 0.3, c.global_position + back * 2.0 - side * 2.5, -16.0)
	await wait(0.5)
	c.interact(player)  # E on the puffin (the camera angle may not focus it)
	await wait(2.0)
	await shot("03_first_aid")
	if c.field_aid.open_ui():
		c.field_aid.open_ui().simulate(0.9)
	await wait(1.0)
	# 4. Aboard: she shows you the treatment table first (beat TABLE).
	var table = ship.get_node("TreatTableHead")
	face(ship.to_global(Vector3(0.6, 8.4, -9.5)), table.global_position, -18.0)
	await wait(3.0)
	g = tut.guide()
	if g and g.beat == g.Beat.TABLE:
		g.global_position = g._table_spot(table)
		g._path.clear()
		g._path_key = "table"
	await wait(1.5)
	await shot("04_table")
	table.interact(player)
	await wait(0.5)
	if table.open_ui():
		table.open_ui().simulate(0.8)
	await wait(1.0)
	# 5. Then the free pen.
	var pen = null
	for e in get_nodes_in_group("enclosure"):
		pen = e
		break
	face(ship.to_global(Vector3(0, 8.4, 6.0)), pen.global_position)
	await wait(3.0)
	# Rendering is slow under xvfb, so don't wait for her walk (smoke_tutorial
	# checks she walks there): put her where her walk ends.
	g = tut.guide()
	if g and g._pen:
		g.global_position = g._pen.to_global(g.PEN_SPOT)
		g._path.clear()
		g._path_key = "pen"
	await wait(1.0)
	g = tut.guide()
	pen = g._pen if g and g._pen else pen
	face(pen.to_global(Vector3(-2.5, 0.4, -12.0)), pen.to_global(Vector3(1.5, 0.0, -4.0)), -16.0)
	await wait(2.0)
	await shot("05_pen")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(root.get_node("SaveGame").save_path))
	quit()
