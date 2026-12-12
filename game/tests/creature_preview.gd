extends SceneTree
# Renders a creature model on a plain studio backdrop (needs a display, e.g. xvfb-run).
#   godot --path . --resolution 1200x800 --script res://tests/creature_preview.gd -- <id> [anim] [yaw_deg] [out_name] [time]
# Loads res://assets/creatures/<id>/<id>.glb, plays <anim> (default idle) and
# yaw 180 = facing the camera; saves /tmp/shots/<out_name>.png. Also prints the model's animation list and size.
var args
func _initialize():
	setup.call_deferred()
func setup():
	args = OS.get_cmdline_user_args()
	var id: String = args[0]
	var anim: String = args[1] if args.size() > 1 else "idle"
	var yaw: float = float(args[2]) if args.size() > 2 else 215.0
	var out: String = args[3] if args.size() > 3 else id + "_" + anim
	var at: float = float(args[4]) if args.size() > 4 else 0.4
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.62, 0.78, 0.86)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.8, 0.9)
	e.ambient_light_energy = 0.35
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(20, 20)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.55, 0.72, 0.42)
	pm.material = gm
	ground.mesh = pm
	world.add_child(ground)
	var model: Node3D = load("res://assets/creatures/%s/%s.glb" % [id, id]).instantiate()
	model.rotation_degrees.y = yaw
	world.add_child(model)
	var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	if ap:
		print("animations: ", ap.get_animation_list())
		if ap.has_animation(anim):
			ap.play(anim)
			ap.seek(at, true)
			ap.pause()
	# Fit camera to the model's bounds.
	var aabb := AABB()
	var first := true
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = m.global_transform * m.get_aabb()
		aabb = b if first else aabb.merge(b)
		first = false
	print("size: ", aabb.size)
	var cam := Camera3D.new()
	cam.fov = 30
	world.add_child(cam)
	var c := aabb.get_center()
	var r := aabb.size.length()
	cam.look_at_from_position(c + Vector3(0, r * 0.45, r * 1.9), c)
	go(out)
func go(out):
	for i in 8: await process_frame
	var img = root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	img.save_png("/tmp/shots/%s.png" % out)
	quit()
