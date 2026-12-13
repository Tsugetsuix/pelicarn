extends SceneTree
# Look sheets of the hands-on care art (needs a display, e.g. xvfb-run). From the game folder:
#   godot --path . --resolution 1280x720 --script res://tests/screenshot_care_art.gd
# Writes /tmp/shots/care_art_<sheet>.png: big props, carried items, nook kits,
# food variants, and the lamp dial / bucket fill / food tint parts in use.
var world: Node3D
var cam: Camera3D

func _initialize():
	go.call_deferred()

func frames(n):
	for i in n: await process_frame

func setup():
	if world:
		world.free()
	world = Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.62, 0.78, 0.88)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.82, 0.78)
	e.ambient_light_energy = 0.35
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-50), deg_to_rad(-35), 0)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.42, 0.3, 0.2)
	gm.resource_name = "deck_wood"
	ground.material_override = gm
	world.add_child(ground)
	cam = Camera3D.new()
	world.add_child(cam)
	cam.current = true
	load("res://scripts/art/look_toonify.gd").attach(world)

func put(file: String, at: Vector3, label: String, yaw := 0.0) -> Node3D:
	var m: Node3D = load("res://scripts/art/care_art.gd").model(file)
	world.add_child(m)
	m.position = at
	m.rotation.y = yaw
	var l := Label3D.new()
	l.text = label
	l.font_size = 40
	l.outline_size = 10
	l.pixel_size = 0.0035
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = Vector3(at.x, 0.03, at.z + 0.42)
	world.add_child(l)
	return m

func shot(name: String, from: Vector3, to: Vector3, fov := 40.0):
	cam.fov = fov
	cam.position = from
	cam.look_at(to)
	await frames(20)
	var img = root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	img.save_png("/tmp/shots/care_art_%s.png" % name)
	print("wrote /tmp/shots/care_art_%s.png" % name)

func go():
	# Props seen from the front (-Z side): camera at -Z looking at +Z.
	setup()
	put("pump", Vector3(-2.7, 0, 0), "pump", PI)
	put("broom_rack", Vector3(-1.3, 0, 0), "broom_rack", PI)
	put("nook_store", Vector3(0.4, 0, 0), "nook_store", PI)
	put("pantry", Vector3(2.2, 0, 0), "pantry", PI)
	put("treatment_table", Vector3(3.8, 0, 0), "treatment_table + towel", PI)
	put("towel", Vector3(3.8, 0.85, 0), "", PI)
	await shot("sources", Vector3(0.6, 2.2, 6.2), Vector3(0.6, 0.6, 0), 45.0)
	await shot("sources_back", Vector3(0.6, 2.2, -6.2), Vector3(0.6, 0.6, 0), 45.0)
	# Carried items: bucket (empty / half / full), broom, food bowl, droppings, lamp dial.
	setup()
	var b0 := put("bucket", Vector3(-2.2, 0, 0), "empty")
	b0.get_node("Fill").visible = false
	var b1 := put("bucket", Vector3(-1.5, 0, 0), "half")
	b1.get_node("Fill").scale = Vector3(0.9, 0.5, 0.9)
	var b2 := put("bucket", Vector3(-0.8, 0, 0), "mud")
	var mud := StandardMaterial3D.new()
	mud.albedo_color = Color("6b4a2e")
	b2.get_node("Fill").material_override = mud
	put("broom", Vector3(0.2, 0, -0.3), "broom", PI / 2 + 0.4)
	var fb := put("food_bowl", Vector3(1.3, 0, 0), "Food tinted")
	load("res://scripts/art/care_art.gd").show_food(fb, "unknown", Color(0.9, 0.5, 0.2))
	put("droppings", Vector3(2.1, 0, 0), "droppings")
	var dial := put("lamp_dial", Vector3(2.9, 0.3, 0), "lamp_dial", PI)
	dial.get_node("Needle").rotation.z = -2.0
	await shot("items", Vector3(0.4, 1.6, 3.2), Vector3(0.4, 0.15, 0), 50.0)
	# Nook kits.
	setup()
	var nooks: Array = load("res://scripts/ship/enclosure.gd").OPTIONS.nook
	var i := 0
	for n in nooks:
		if n == "none":
			continue
		put("nook_kit_" + n, Vector3(-2.45 + (i % 7) * 0.8, 0, -0.5 + (i / 7) * 1.0), n)
		i += 1
	await shot("nook_kits", Vector3(0, 2.4, 3.6), Vector3(0, 0.0, 0.0), 45.0)
	# Food variants.
	setup()
	var foods: Array = load("res://scripts/ship/enclosure.gd").OPTIONS.food
	i = 0
	for f in foods:
		var m := put("food_bowl", Vector3(-2.3 + (i % 6) * 0.92, 0, -0.9 + (i / 6) * 0.9), f)
		load("res://scripts/art/care_art.gd").show_food(m, f, Color.WHITE)
		i += 1
	await shot("foods", Vector3(0, 2.6, 3.0), Vector3(0, -0.1, 0.0), 45.0)
	quit()
