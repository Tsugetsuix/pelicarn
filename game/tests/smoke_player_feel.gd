extends SceneTree
# Headless check of the player controller: swimming, climbing out, void respawn,
# jump buffer, coyote time and variable jump height. From the game folder:
#   godot --headless --path . --script res://tests/smoke_player_feel.gd
# The test island's beach is a flat disc (top y = 1.5, radius 45) in the sea.
var scene; var player; var Ev
var failures := 0
var counts := {}

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func _initialize():
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://feel_test_%d.json" % OS.get_process_id()
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player")
	Ev = root.get_node("Events")
	for s in ["jumped", "landed", "entered_water", "left_water", "swim_stroke", "footstep"]:
		counts[s] = 0
		player.connect(s, _count.bind(s))
	run.call_deferred()

# Signals carry 0 or 1 argument; bind puts the name last.
func _count(a = null, b = null):
	var s: String = b if b != null else a
	counts[s] += 1

func physics(n):
	for i in n: await physics_frame

func face(yaw: float):
	player.get_node("CameraPivot").global_rotation = Vector3(0, yaw, 0)

func place(pos: Vector3):
	player.global_position = pos
	player.velocity = Vector3.ZERO
	await physics(20)

func release_all():
	for a in ["move_forward", "jump", "sprint"]:
		Input.action_release(a)

func run():
	await physics(10)
	var beach_y := 1.5

	print("1. walk into the sea")
	# PuffinShore: z=0 is now steep rock. Cross the sandy southeast shelf.
	await place(Vector3(30, 1.7, 25))
	check(player.is_on_floor() and not player.is_swimming, "starts on the beach, dry")
	face(-PI / 2) # forward = +x, out to sea
	Input.action_press("move_forward")
	var t := 0
	while not player.is_swimming and t < 400:
		await physics(1); t += 1
	await physics(120)
	Input.action_release("move_forward")
	check(player.is_swimming, "walking off the beach into the sea starts swimming")
	check(counts.entered_water == 1, "entered_water emitted once")
	await physics(180) # 3 s
	var y: float = player.global_position.y
	print("   floating at y=%.2f x=%.2f" % [y, player.global_position.x])
	check(y > -2.0 and y < 0.0, "floats near the surface after 3 s")
	check(absf(y - (player.water_level - player.float_depth)) < 0.35, "feet near float depth, head above water")
	var sx: float = player.global_position.x
	Input.action_press("move_forward")
	await physics(60)
	Input.action_release("move_forward")
	var swum: float = player.global_position.x - sx
	print("   swam %.2f m in 1 s" % swum)
	check(swum > 1.5 and swum < player.walk_speed, "swims slower than walking")
	var before_strokes: int = counts.swim_stroke
	Input.action_press("jump"); await physics(2); Input.action_release("jump")
	await physics(10)
	check(counts.swim_stroke == before_strokes + 1, "space in the water does a stroke")

	print("2. swim back and climb out")
	face(PI / 2) # forward = -x, back to the beach
	Input.action_press("move_forward")
	t = 0
	while player.is_swimming and t < 900:
		await physics(1); t += 1
		if t % 30 == 0:
			Input.action_press("jump") # tap jump every half second while swimming
		elif t % 30 == 2:
			Input.action_release("jump")
	await physics(60) # Walk the sloping wet sand to the flat beach top.
	release_all()
	print("   now at ", player.global_position, " after ", t, " frames")
	check(not player.is_swimming, "climbed out of the water")
	check(player.global_position.y > beach_y - 0.2, "standing on the beach top")
	check(counts.left_water >= 1, "left_water emitted")

	print("3. falling into a void respawns at the last safe spot")
	await place(Vector3(-25, 1.7, 5))
	await physics(90) # let the safe spot be recorded
	var safe: Vector3 = player.global_position
	player.water_level = -1000.0 # pretend there is no sea, like the Skyreach
	await place(Vector3(3000, 5, 3000))
	t = 0
	while player.global_position.distance_to(safe) > 2.0 and t < 600:
		await physics(1); t += 1
	print("   back at ", player.global_position, " after ", t, " frames")
	check(player.global_position.distance_to(safe) < 1.0, "respawned at the last safe spot")
	await physics(20)
	check(player.is_on_floor(), "standing on the ground after respawn")
	player.water_level = 0.0

	print("4. jump buffer: jump pressed just before landing still jumps")
	await place(Vector3(-25, beach_y + 2.0, 5))
	var jumps: int = counts.jumped
	t = 0
	while player.global_position.y > beach_y + 0.25 and t < 200:
		await physics(1); t += 1
	check(not player.is_on_floor(), "still in the air when pressing jump")
	Input.action_press("jump")
	await physics(12)
	check(counts.jumped == jumps + 1 and player.velocity.y > 1.0, "buffered jump happened on landing")
	await physics(60)
	Input.action_release("jump")
	await physics(30)

	print("5. jump buffer: a jump pressed long before landing doesn't")
	await place(Vector3(-25, beach_y + 6.0, 5))
	jumps = counts.jumped
	Input.action_press("jump"); await physics(2); Input.action_release("jump")
	await physics(90)
	check(counts.jumped == jumps and player.is_on_floor(), "early press is forgotten")

	print("6. coyote time: jump just after running off the edge")
	await place(Vector3(40, 1.7, 0))
	face(-PI / 2)
	jumps = counts.jumped
	Input.action_press("move_forward")
	t = 0
	while player.is_on_floor() and t < 300:
		await physics(1); t += 1
	await physics(3) # 0.05 s after leaving the edge
	Input.action_press("jump")
	await physics(3)
	check(counts.jumped == jumps + 1, "coyote jump works 0.05 s after the edge")
	release_all()
	await physics(200)

	print("7. no coyote jump long after the edge")
	await place(Vector3(40, 1.7, 0))
	face(-PI / 2)
	jumps = counts.jumped
	Input.action_press("move_forward")
	t = 0
	while player.is_on_floor() and t < 300:
		await physics(1); t += 1
	await physics(18) # 0.3 s
	Input.action_press("jump")
	await physics(3)
	check(counts.jumped == jumps, "no jump 0.3 s after the edge")
	release_all()
	await physics(200)

	print("8. variable jump height")
	await place(Vector3(-25, 1.7, 5))
	Input.action_press("jump")
	var top_hold := await apex()
	Input.action_release("jump")
	await physics(60)
	Input.action_press("jump"); await physics(4); Input.action_release("jump")
	var top_tap := await apex()
	print("   held apex %.2f m, tapped apex %.2f m" % [top_hold - beach_y, top_tap - beach_y])
	check(top_hold - beach_y > 1.0, "a held jump is over a metre high")
	check(top_tap < top_hold - 0.3, "a tapped jump is lower")
	await physics(60)

	print("9. footsteps and landing")
	check(counts.landed > 0, "landed emitted")
	var steps: int = counts.footstep
	face(0.0)
	Input.action_press("move_forward")
	await physics(120)
	Input.action_release("move_forward")
	var made: int = counts.footstep - steps
	print("   %d footsteps in 2 s of walking" % made)
	check(made >= 4 and made <= 12, "footsteps at a walking cadence")
	check(player._surface_of(player._floor_node) == "grass" or player._floor_node != null, "has a floor surface")
	var ship = scene.get_node("Pelicarn")
	check(player._surface_of(ship) == "wood", "ship counts as wood")

	print("10. step up small ledges, not tall ones")
	var low := add_box(Vector3(-20, beach_y + 0.15, -12), Vector3(4, 0.3, 4))
	var tall := add_box(Vector3(-20, beach_y + 0.3, -22), Vector3(4, 0.6, 4))
	await place(Vector3(-20, 1.7, -7))
	face(0.0) # forward = -z
	Input.action_press("move_forward")
	await physics(50)
	Input.action_release("move_forward")
	await physics(10)
	print("   on low ledge y=%.2f" % player.global_position.y)
	check(player.global_position.y > beach_y + 0.25, "walks up a 0.3 m ledge")
	await place(Vector3(-20, beach_y + 0.35, -12.5))
	Input.action_press("move_forward")
	await physics(90)
	Input.action_release("move_forward")
	print("   at tall ledge z=%.2f y=%.2f" % [player.global_position.z, player.global_position.y])
	check(player.global_position.y < beach_y + 0.5, "doesn't walk up a 0.6 m ledge")
	low.queue_free(); tall.queue_free()

	print("11. crouching shows: the body gets shorter, feet stay on the ground")
	await place(Vector3(-20, 1.7, 0))
	var vis: Node3D = player.get_node("Visual")
	var stand_h: float = vis.scale.y
	Input.action_press("crouch")
	await physics(30)
	print("   visual scale %.2f -> %.2f, visual y %.3f" % [stand_h, vis.scale.y, vis.position.y])
	check(player.crouching and vis.scale.y < 0.85, "holding crouch squashes the body visibly")
	check(absf(vis.position.y) < 0.01, "feet stay on the ground while crouching")
	var cp: Node3D = player.get_node("Visual/CarryPoint")
	check(absf(cp.global_basis.get_scale().y - 1.0) < 0.02, "carried things keep their shape")
	Input.action_release("crouch")
	await physics(30)
	check(absf(vis.scale.y - 1.0) < 0.02, "standing up again")

	print("FAILURES ", failures)
	quit()

# Highest feet height reached during the current jump.
func apex() -> float:
	var top: float = player.global_position.y
	for i in 120:
		await physics_frame
		top = maxf(top, player.global_position.y)
		if player.is_on_floor() and i > 5:
			break
	return top

func add_box(pos: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	b.add_child(cs)
	scene.add_child(b)
	b.global_position = pos
	return b
