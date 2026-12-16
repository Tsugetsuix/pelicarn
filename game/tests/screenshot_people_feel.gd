extends SceneTree
## --fixed-fps 30 --disable-vsync --resolution 960x540 --script res://tests/screenshot_people_feel.gd -- <dir> [bench|moves]
var folder: String
var world: Node3D
var ship: Node3D
var player: CharacterBody3D
var camera: Camera3D

func _initialize() -> void:
	go.call_deferred()

func go() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_node("Tutorial").skipped = true
	root.get_node("Wildlife").enabled = false
	camera = Camera3D.new()
	root.add_child(camera)
	if "bench" in args:
		await load_world()
		await benchmark()
	elif "album" in args:
		await load_world()
		await album()
	elif "moves" in args or "targets" in args or "measure" in args:
		await moves()
	else:
		if args.size() == 1:
			await moves()
		await load_world()
		await scenes()
	print("SHOTS DONE")
	quit()

func load_world() -> void:
	world = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await frames(12)
	ship = world.get_node("Pelicarn")
	player = root.get_node("Net").local_player()
	root.get_node("GameClock").paused = true
	root.get_node("GameClock").time_of_day = 15.0
	get_first_node_in_group("hud").hide()
	root.get_node("Achievements/AchievementCard").hide()
	camera.make_current()

func frames(count: int) -> void:
	for i in count:
		await process_frame

func exterior() -> void:
	camera.fov = 48
	camera.global_position = ship.to_global(Vector3(61, 25, -58))
	camera.look_at(ship.to_global(Vector3(0, 17, 7)))

func benchmark() -> void:
	exterior()
	await frames(60)
	ship.travel_to(ship.find_anchor("gullrock"))
	assert(ship.traveling)
	for stage: String in ["takeoff", "cruise"]:
		var times: Array[float] = []
		for i in 150:
			var start := Time.get_ticks_usec()
			exterior()
			await process_frame
			times.append((Time.get_ticks_usec() - start) / 1000.0)
		times.sort()
		print("BENCH ",stage," ms mean ", times.reduce(func(a: float,b: float) -> float: return a+b)/times.size(), " median ",times[75]," p95 ",times[142])


func moves() -> void:
	world = Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	world.add_child(floor_body)
	var plane := MeshInstance3D.new()
	plane.mesh = PlaneMesh.new()
	plane.scale = Vector3.ONE * 12
	world.add_child(plane)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	player = load("res://scenes/player/player.tscn").instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	var model: Node3D = player.get_node("Visual/Model")
	model.set_process(false)
	camera.make_current()
	camera.fov = 34
	await frames(5)
	player.velocity = Vector3.DOWN
	player.move_and_slide()
	if "measure" in OS.get_cmdline_user_args():
		print("floor ", player.is_on_floor()," clip lengths:")
		print("rig ",model._skel.global_transform)
		for clip: String in ["walk","run","sprint","carry_walk","idle_tend","pickup"]:
			print(clip," ",model._anim.get_animation(clip).length)
			model._anim.play(clip, 0)
			for j in 12:
				model._anim.seek(model._anim.current_animation_length * j / 12.0, true)
				var foot: Vector3 = model._skel.to_global(model._skel.get_bone_global_pose(model._bone.foot_L).origin)
				var hand: Vector3 = model._skel.to_global(model._skel.get_bone_global_pose(model._bone.hand_l).origin)
				print(j," foot ",foot.snapped(Vector3.ONE*0.001)," hand ",hand.snapped(Vector3.ONE*0.001))
				if j == 0:
					model._turn_bone("spine",0,0.5)
					print("bend ",model._skel.to_global(model._skel.get_bone_global_pose(model._bone.hand_l).origin))
		return
	model._clip = ""
	var target := StaticBody3D.new()
	target.set_script(load("res://scripts/interaction/station.gd"))
	world.add_child(target)
	target.hide()
	var item: Node3D
	var actions := ["walk","run","sprint","start","stop","turn","kneel","pickup","carry","putdown","feed","lever","pump","crate","cart"]
	if "targets" in OS.get_cmdline_user_args():
		actions = ["pickup","putdown","feed","lever","pump"]
	for action: String in actions:
		target.hide()
		for prop: Node in target.get_children():
			if prop is Node3D:
				prop.free()
		var size := Vector2i(320, 320)
		var strip := Image.create_empty(size.x * 6, size.y * 2, false, Image.FORMAT_RGB8)
		var speed: float = {"walk":1.55,"run":5.0,"sprint":8.5,"turn":5.0,"stop":5.0,"carry":5.0,"cart":5.0,"crate":5.0}.get(action,0.0)
		if action in ["pickup","crate","cart"]:
			if item:
				player.net_let_go()
				item.free()
			var species: String = {"pickup":"puffin","crate":"eider","cart":"grey_seal"}[action]
			item = load("res://scenes/props/injured_%s.tscn" % species).instantiate()
			world.add_child(item)
			item.position = Vector3(0,0,-0.83)
			item.aided = true
			item.brain.settle()
			for label: Label3D in item.find_children("*","Label3D",true,false):
				label.hide()
			item.set_process(false)
			item.brain.set_physics_process(false)
			if action != "pickup":
				player.pick_up(item)
		camera.fov = 46 if action == "cart" else 34
		player.visual.rotation.y = 0.0
		for i in 45:
			tick(model,speed,item)
		if action == "pickup":
			player.pick_up(item)
		elif action == "putdown":
			player.net_let_go()
			item.on_dropped(world,Vector3(0,0,-0.85),0.0)
		elif action in ["feed","pump"]:
			if is_instance_valid(item):
				item.hide()
			target.kind = "food" if action == "feed" else action
			target.position = Vector3(0.16,0.0,-0.82)
			if action == "feed":
				var bowl := CareArt.model("food_bowl")
				CareArt.show_food(bowl,"fish",Color.SALMON)
				target.add_child(bowl)
			else:
				target.add_child(CareArt.model("pump"))
			target.show()
			player.interacted.emit(target)
		var step: int = {"walk":5,"run":2,"sprint":2,"carry":2,"crate":2,"cart":2,"kneel":7,"lever":9}.get(action,4)
		for j in 6:
			for k in step:
				var t := (j * step + k + 1) / 30.0
				if action == "start":
					speed = minf(5,t*33)
				if action == "stop":
					speed = maxf(0,5-t*33)
				if action == "turn":
					player.visual.rotation.y = minf(t*3.0,PI*0.5)
				if action in ["kneel","lever"]:
					if j < 4:
						player.set_meta("care_pose",{"at":Vector3.FORWARD,"pose":"kneel","lever":action=="lever","frame":Engine.get_process_frames()})
					elif player.has_meta("care_pose"):
						player.remove_meta("care_pose")
				tick(model,speed,item)
				if action == "putdown" and k > 1:
					await process_frame
			if "targets" in OS.get_cmdline_user_args():
				var skel: Skeleton3D = model._skel
				print(action,j," target ",model.motion.aim," wrist ",skel.to_global(skel.get_bone_global_pose(model._bone.hand_r).origin)," shoulder ",skel.to_global(skel.get_bone_global_pose(model._bone.upperarm_r).origin))
			for side in 2:
				camera.position = Vector3(3.9,1.22,-0.55 if action == "cart" else -0.21) if side == 0 else Vector3(0,1.45,3.8)
				camera.look_at(Vector3(0,0.94,-0.55 if action == "cart" else -0.21))
				await RenderingServer.frame_post_draw
				var img := root.get_texture().get_image()
				var w := img.get_height()
				img = img.get_region(Rect2i((img.get_width()-w)/2,0,w,w))
				img.resize(size.x,size.y,Image.INTERPOLATE_LANCZOS)
				strip.blit_rect(img,Rect2i(Vector2i.ZERO,size),Vector2i(j,side)*size)
		strip.save_png(folder.path_join(action+".png"))
		print("saved ", action)
	world.free()

func tick(model: Node3D,speed: float,item: Node3D) -> void:
	player.velocity = -player.visual.global_basis.z * speed
	if is_instance_valid(item) and item.has_node("CarryFeel"):
		item.get_node("CarryFeel").set_process(false)
		item.get_node("CarryFeel")._apply(1.0/30)
	model._process(1.0/30)


func photo(id: String) -> void:
	await RenderingServer.frame_post_draw
	var err := root.get_texture().get_image().save_png(folder.path_join(id+".png"))
	assert(err == OK)
	print("saved ",id)

func scenes() -> void:
	player.global_position = ship.to_global(Vector3(0,8.12,-14.5))
	player.velocity = Vector3.ZERO
	player.visual.global_rotation.y = ship.global_rotation.y + PI
	var bird: Node3D = world.find_child("InjuredPuffin",true,false)
	bird.aided = true
	bird.brain.settle()
	bird.global_position = player.global_position
	player.pick_up(bird)
	camera.fov = 52
	camera.global_position = ship.to_global(Vector3(3.35,9.7,-16.2))
	camera.look_at(ship.to_global(Vector3(0.75,9.06,-13.68)))
	await frames(100)
	print("Welcome ",player.position,ship.get_node("Archivist").position,ship.get_node("PatientVisit").snapshot())
	await photo("welcome")
	root.get_node("GameClock").time_of_day = 17.45
	launch_view()
	await frames(24)
	await photo("berthed")
	ship.travel_to(ship.find_anchor("gullrock"))
	for stage: String in ["lines","burner","lift","cruise"]:
		for i in int({"lines":27,"burner":33,"lift":44,"cruise":75}[stage]):
			launch_view()
			await process_frame
		var launch: Node = ship.get_node("LaunchFeel")
		print(stage, " ",launch.drive," wings ",launch.wings.size()," plumes ",launch.plumes.size())
		await photo(stage)
	await skies()
	await album()

func launch_view() -> void:
	camera.fov = 49
	camera.global_position = ship.to_global(Vector3(38,17,-69))
	camera.look_at(ship.to_global(Vector3(0,17,3)))

func skies() -> void:
	var air: Node3D = get_first_node_in_group("look_air")
	var clock := root.get_node("GameClock")
	clock.time_of_day = 13.5
	for day in range(1,5):
		clock.day = day
		air._build_banks()
		var family: String = air.Shapes.NAMES[day-1]
		var bank: Dictionary = air._banks[0]
		for b: Dictionary in air._banks:
			if b.kind == family:
				bank = b
				break
		print("SKY ",day," ",bank.sea," ",bank.kind," ",bank.centre," banks ",air._banks.size())
		camera.global_position = bank.centre + (Vector3(-50,30,85) if day == 4 else Vector3(50,-19,101))
		camera.look_at(bank.centre-Vector3.UP*7)
		air.sky = air.Shapes.SKY[day-1]
		await frames(15)
		await photo("sky_"+family)

func album() -> void:
	var hud: CanvasLayer = get_first_node_in_group("hud")
	hud.show()
	hud._toggle_archive()
	await frames(18)
	var book: Control = hud._archive_panel
	book._show_photos()
	var page: Control = book._photos
	var examples: Array[String] = []
	page.files = examples
	page.display(0,false)
	await frames(4)
	await photo("album_empty")
	for id: String in ["welcome","sky_tower","lift","sky_broken","berthed","sky_fair","sky_veil"]:
		examples.append(folder.path_join(id+".png"))
	page.display(0,false)
	for name: String in ["album","album_large"]:
		for i in 200:
			await process_frame
			if page.task < 0 and page.pending.is_empty():
				break
		await frames(3)
		print("Album state ",page.task," ",page.pending.size()," ",page.is_processing()," ",page.grid.get_child(0).text," ",page.grid.get_child(0).get_node("Print").texture)
		await photo(name)
		if not page.large:
			page.grid.get_child(2).pressed.emit()
