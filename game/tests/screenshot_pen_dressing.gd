extends SceneTree
# Pen dressing pictures (round 7 fix 17): a puffin pen, a grey seal pen, a
# hedgehog pen and an empty pen, each from the doorway and from a front
# corner. Needs a display (Forward+ with lavapipe looks closest to Windows):
#   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" \
#     godot --path . --rendering-driver vulkan --resolution 1600x900 \
#     --script res://tests/screenshot_pen_dressing.gd -- <dir> [before] [puffin|seal|hedgehog|empty ...]
# Writes <dir>/pen_<case>_door.jpg and pen_<case>_corner.jpg ("before" removes
# the dressing and adds a "before_" prefix, for comparisons).
var scene; var player; var ship
var dir := "/tmp/shots"
var before := false
var only: Array = []
var cam: Camera3D

const CASES := [
	["puffin", "puffin", "burrow", "sea", "dusk"],
	["seal", "grey_seal", "sand_haulout", "pool_sea", "bright"],
	["hedgehog", "hedgehog", "leaves", "fresh", "day"],
	["empty", "", "none", "empty", "bright"],
]


func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		dir = args[0].trim_suffix("/")
	before = "before" in args
	for a in args:
		for c: Array in CASES:
			if a == c[0]:
				only.append(a)
	root.get_node("SaveGame").save_path = "user://shot_pendress_%d.json" % OS.get_process_id()
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	go.call_deferred()


func frames(n: int):
	for i in n: await process_frame


func shot(enc: Node3D, shot_name: String, from: Vector3, at: Vector3):
	cam.global_position = enc.to_global(from)
	cam.look_at(enc.to_global(at), Vector3.UP)
	await frames(30)
	var img = root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(dir)
	var path := "%s/%spen_%s.jpg" % [dir, "before_" if before else "", shot_name]
	img.save_jpg(path, 0.88)
	print("wrote ", path)


func go():
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn")
	root.get_node("GameClock").skip_to_hour(11.0)
	await frames(10)
	var t = root.get_node_or_null("Tutorial")
	if t and t.has_method("skip"):
		t.skip()
	root.get_node("Wildlife").enabled = false
	var enc: Node3D = ship.get_node("EnclosureA")
	# Out of the way: this machine's player stands on the ramp, the old patient leaves.
	player.global_position = ship.to_global(Vector3(0, 9, -20))
	player.visible = false
	for c in get_nodes_in_group("creature"):
		c.enclosure = null
		c.visible = false
		c.global_position = Vector3(0, -50, 0)
	var hud = scene.get_node_or_null("HUD")
	if hud:
		hud.visible = false
	cam = Camera3D.new()
	cam.fov = 62.0
	scene.add_child(cam)
	cam.make_current()
	if before:
		var d := enc.get_node_or_null("PenDressing")
		if d:
			d.free()
	var patient: Node3D = null
	for case: Array in CASES:
		if not only.is_empty() and case[0] not in only:
			continue
		if patient:
			patient.enclosure = null
			patient.queue_free()
			patient = null
			await frames(2)
		enc.set_option("nook", case[2], true)
		enc.set_option("basin", case[3], true)
		enc.set_option("lamp", case[4], true)
		if str(case[1]) != "":
			patient = load("res://scenes/props/injured_%s.tscn" % case[1]).instantiate()
			scene.add_child(patient)
			await frames(2)
			patient.global_position = enc.to_global(Vector3(0.6, 0.05, 0.4))
			patient.enclosure = enc
			patient.state = 1
			patient.set("fed_today", true)
		var d := enc.get_node_or_null("PenDressing")
		if d:
			d.refresh()
		await frames(20)
		await shot(enc, "%s_door" % case[0], Vector3(0.0, 2.7, -5.0), Vector3(0.2, 0.0, 1.4))
		await shot(enc, "%s_corner" % case[0], Vector3(-4.3, 3.0, -4.4), Vector3(1.4, 0.0, 2.0))
	quit()
