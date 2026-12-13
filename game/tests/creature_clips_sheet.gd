extends SceneTree
# Pose sheet of the behaviour clips (needs a display, e.g. xvfb-run -a).
#   godot --path . --resolution 1500x1000 --script res://tests/creature_clips_sheet.gd -- <out.png> <id> [id...]
# One row per creature; columns: idle, hide, eat, then hop / fly / swim when
# the model has them. Each cell is posed at a telling moment of the clip.
const CELL := Vector2i(250, 190)
const COLS := ["idle", "hide", "eat", "hop", "fly", "swim"]
const AT := {"idle": 0.4, "hide": 0.4, "eat": 0.25, "hop": 0.16, "fly": 0.3, "swim": 0.4}

func _initialize():
	setup.call_deferred()

func setup():
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var ids := args.slice(1)
	root.size = Vector2i(CELL.x * COLS.size() + 120, CELL.y * ids.size() + 30)
	var bg := ColorRect.new()
	bg.color = Color(0.16, 0.18, 0.22)
	bg.size = Vector2(root.size)
	root.add_child(bg)
	for ci in COLS.size():
		_label(COLS[ci], Vector2(120 + ci * CELL.x + 8, 4), 18)
	for ri in ids.size():
		var id: String = ids[ri]
		_label(id, Vector2(6, 30 + ri * CELL.y + CELL.y / 2 - 10), 14)
		for ci in COLS.size():
			_cell(id, COLS[ci], Vector2(120 + ci * CELL.x, 30 + ri * CELL.y))
	for i in 12:
		await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(out)
	print("saved ", out)
	quit()

func _label(text: String, pos: Vector2, size: int) -> void:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	root.add_child(l)

func _cell(id: String, anim: String, pos: Vector2) -> void:
	var model: Node3D = load("res://assets/creatures/%s/%s.glb" % [id, id]).instantiate()
	var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	if ap == null or not ap.has_animation(anim):
		model.free()
		return
	var box := SubViewportContainer.new()
	box.position = pos + Vector2(3, 3)
	box.size = Vector2(CELL) - Vector2(6, 6)
	box.stretch = true
	root.add_child(box)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.size = CELL - Vector2i(6, 6)
	box.add_child(vp)
	var world := Node3D.new()
	vp.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.45, 0.62, 0.78) if anim == "swim" else Color(0.62, 0.78, 0.86)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.8, 0.9)
	e.ambient_light_energy = 0.4
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.25, 0.45, 0.6, 0.75) if anim == "swim" else Color(0.55, 0.72, 0.42)
	if anim == "swim":
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.material = gm
	ground.mesh = pm
	world.add_child(ground)
	model.rotation_degrees.y = 235.0
	world.add_child(model)
	# Frame on the idle pose so every column has the same camera.
	ap.play("idle")
	ap.seek(0.0, true)
	var aabb := AABB()
	var first := true
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = m.global_transform * m.get_aabb()
		aabb = b if first else aabb.merge(b)
		first = false
	ap.play(anim)
	ap.seek(AT.get(anim, 0.4), true)
	ap.pause()
	var cam := Camera3D.new()
	cam.fov = 30
	world.add_child(cam)
	var c := aabb.get_center()
	var r := aabb.size.length()
	cam.look_at_from_position(c + Vector3(0, r * 0.55, r * 1.9), c)
