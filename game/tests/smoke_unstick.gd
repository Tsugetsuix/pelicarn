extends SceneTree
# Headless check that the player never gets wedged (playtest round 2, B1):
# walks, sprints and jumps into the three places where testers got stuck
# (pen A's basin, the driftwood log on the beach, the low end of the beak
# ramp) from many directions, then checks that walking or jumping still moves
# the player. Also checks the stuck safety net in player.gd.
#   godot --headless --path game --script res://tests/smoke_unstick.gd
# Add "-- nonet" to switch the safety net off (shows the raw controller),
# "-- quick" to skip the long walking part (sections 1-3).
var scene; var player
var failures := 0
var wedges := 0
var trials := 0
var use_net := true
var overlaps := 0
## Longest run of frames in a row spent 5 cm inside something.
var overlap_run := 0
var unstuck := []

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func _initialize():
	use_net = not ("nonet" in OS.get_cmdline_user_args())
	root.get_node("Wildlife").enabled = false
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://unstick_test_%d.json" % OS.get_process_id()
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player")
	if player.has_signal("unstuck"):
		player.unstuck.connect(func(how): unstuck.append(how))
	run.call_deferred()

func physics(n):
	for i in n: await physics_frame

## Camera yaw so that "forward" points along flat direction d.
func face_dir(d: Vector3):
	player.get_node("CameraPivot").global_rotation = Vector3(0, atan2(-d.x, -d.z), 0)

func release_all():
	for a in ["move_forward", "move_back", "move_left", "move_right", "jump", "sprint", "crouch"]:
		Input.action_release(a)

func place(pos: Vector3):
	release_all()
	player.global_position = pos
	player.velocity = Vector3.ZERO
	await physics(6)

## Can the player still get away? Tries the four directions and a jump.
## Returns the largest distance moved.
func escape_distance() -> float:
	var best := 0.0
	for a in ["move_forward", "move_back", "move_left", "move_right", "jump"]:
		var from: Vector3 = player.global_position
		Input.action_press(a)
		await physics(20)
		Input.action_release(a)
		best = maxf(best, player.global_position.distance_to(from))
		if best > 0.3:
			break
	await physics(4)
	return best

## Run at target from start (sprint/jump as given) for frames, then see if
## the player can still move. Returns true when wedged.
func trial(label: String, start: Vector3, target: Vector3, sprint: bool, jump_every: int, frames: int) -> bool:
	# Only fair starts: the body must fit there.
	if not fits(start + Vector3.UP * 0.1, 0.0):
		return false
	trials += 1
	await place(start)
	var d := target - start
	d.y = 0.0
	face_dir(d.normalized())
	var run_in := 0
	if sprint: Input.action_press("sprint")
	Input.action_press("move_forward")
	for f in frames:
		if jump_every > 0 and f % jump_every == 0: Input.action_press("jump")
		elif jump_every > 0 and f % jump_every == 4: Input.action_release("jump")
		await physics_frame
		if not fits(player.global_position, -0.05):
			overlaps += 1
			run_in += 1
			overlap_run = maxi(overlap_run, run_in)
			print("   overlap (>5 cm into something) %s frame %d at %s" % [label, f, player.global_position])
		else:
			run_in = 0
	release_all()
	await physics(2)
	var at: Vector3 = player.global_position
	var away := await escape_distance()
	if away < 0.05:
		wedges += 1
		print("   WEDGED %s at %s vy=%.2f floor=%s" % [label, at, player.velocity.y, player.is_on_floor()])
		return true
	return false

## Does a player capsule (grown by grow metres) fit with its feet at feet?
func fits(feet: Vector3, grow: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4 + grow
	cap.height = 1.7 + grow * 2.0
	q.shape = cap
	q.transform = Transform3D(Basis(), feet + Vector3.UP * 0.85)
	q.exclude = [player.get_rid()]
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	if not space.intersect_shape(q, 1).is_empty():
		return false
	# Inside a hollow (one-sided) collider such as the CSG beak ramp: a
	# surface just above is seen from above but not from inside.
	for h in [0.35, 0.85, 1.25]:
		var p: Vector3 = feet + Vector3.UP * h
		var down := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.55, p, 0xFFFFFFFF, [player.get_rid()])
		down.hit_back_faces = false
		var a := space.intersect_ray(down)
		if a.is_empty():
			continue
		var up := PhysicsRayQueryParameters3D.create(p, p + Vector3.UP * 0.55, 0xFFFFFFFF, [player.get_rid()])
		up.hit_back_faces = false
		var b := space.intersect_ray(up)
		if b.is_empty() or b.position.y > a.position.y + 0.01:
			return false
	return true

func ring(label: String, center: Vector3, radius: float, y: float, frames: int) -> int:
	var count := 0
	for k in 16:
		var ang := k * TAU / 16.0
		var start := center + Vector3(cos(ang), 0, sin(ang)) * radius
		start.y = y
		for mode in [[false, 0], [true, 0], [true, 9]]:
			var target := center + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6))
			if await trial("%s dir %d sprint=%s jump=%d" % [label, k, mode[0], mode[1]], start, target, mode[0], mode[1], frames):
				count += 1
	return count

func run():
	seed(7)
	await physics(10)
	if not use_net and "unstick_enabled" in player:
		player.unstick_enabled = false
	print("net: ", use_net)
	var t0 := Time.get_ticks_msec()

	var quick: bool = "quick" in OS.get_cmdline_user_args()
	await basin_slide()
	if not quick:
		await walk_checks(t0)
	if use_net and not player.has_signal("unstuck"):
		print("(this player.gd has no safety net; skipping 4-6)")
		use_net = false
	if use_net:
		await net_checks()
	print("FAILURES ", failures)
	quit()

## The tester's case (a), exactly: sprint at pen A's basin from the bow side
## at an angle. The body used to freeze against it (zero-travel "floor"
## contact) and keep its velocity, so no key moved it for a while.
func basin_slide():
	print("0. sprinting into pen A's basin at an angle slides along it")
	await place(Vector3(-2.5, 8.1, 110.6))
	face_dir((Vector3(-3.5, 8.0, 113.0) - Vector3(-2.5, 8.1, 110.6)).normalized())
	Input.action_press("sprint")
	Input.action_press("move_forward")
	var t := 0
	while player.global_position.z < 111.85 and t < 120:
		await physics(1); t += 1
	var at: Vector3 = player.global_position
	await physics(40)
	var slid: float = absf(player.global_position.x - at.x)
	release_all()
	print("   touched the basin at %s, slid %.2f m along it in 0.67 s" % [at, slid])
	check(t < 120, "reached the basin")
	check(slid > 1.0, "keeps sliding along the basin instead of freezing")
	var from: Vector3 = player.global_position
	Input.action_press("move_back")
	await physics(30)
	release_all()
	check(player.global_position.distance_to(from) > 0.5, "walking back away from the basin works at once")
	await physics(10)
	print("0b. sprinting into the driftwood log (report b) never freezes")
	for deg in [0, 48, 90, 342]:
		var a := deg_to_rad(float(deg))
		var c := Vector3(-14.19, 1.5, 36.58)
		var start := c + Vector3(cos(a), 0, sin(a)) * 4.0
		start.y = 1.6
		await place(start)
		face_dir((c - start).normalized())
		Input.action_press("sprint")
		Input.action_press("move_forward")
		await physics(70)
		release_all()
		await physics(20) # stop; a frozen body keeps its speed instead
		var stop: Vector3 = player.global_position
		Input.action_press("move_back")
		await physics(30)
		release_all()
		var away: float = player.global_position.distance_to(stop)
		print("   from %d deg: stopped at %s, walked back %.2f m" % [deg, stop, away])
		check(away > 0.5, "after running into the log from %d deg, walking back works at once" % deg)

func walk_checks(t0: int):
	print("1. pen A's basin (the ship is docked at Puffin Isle)")
	var w := 0
	# From the bow side, straight in, as in the report.
	for x in [-2.9, -3.2, -3.5, -3.93, -4.1]:
		for mode in [[false, 0], [true, 0], [false, 11], [true, 7]]:
			if await trial("basin bow x=%.2f" % x, Vector3(x, 8.1, 108.5), Vector3(x, 8.0, 113.0), mode[0], mode[1], 110):
				w += 1
	w += await ring("basin", Vector3(-3.5, 8.0, 113.0), 2.6, 8.1, 80)
	check(w == 0, "never wedged at the basin (%d wedges)" % w)

	print("2. driftwood log on the beach")
	w = await ring("log", Vector3(-14.6, 1.5, 35.6), 4.5, 1.6, 110)
	for x in [-15.5, -15.0, -14.6]:
		if await trial("log from sw", Vector3(x - 3.0, 1.6, 39.5), Vector3(-14.19, 1.5, 36.58), true, 0, 120):
			w += 1
	check(w == 0, "never wedged at the driftwood log (%d wedges)" % w)

	print("3. low end of the beak ramp")
	w = 0
	for z in [43.0, 43.8, 44.2, 44.8, 46.0, 48.0]:
		for mode in [[false, 0], [true, 0], [true, 9], [false, 13]]:
			if await trial("ramp from west z=%.1f" % z, Vector3(-8.0, 1.6, z), Vector3(0.0, 1.5, z), mode[0], mode[1], 110):
				w += 1
	w += await ring("ramp foot", Vector3(-1.46, 1.5, 44.2), 3.5, 1.6, 80)
	check(w == 0, "never wedged at the ramp (%d wedges)" % w)
	print("   %d trials, %d wedges, %d frames deep inside something, %.1f s" % [trials, wedges, overlaps, (Time.get_ticks_msec() - t0) / 1000.0])
	# Godot lets a sprinting capsule sink into a convex hull for a frame now
	# and then and pushes it out the next; staying inside is what wedged.
	check(overlap_run <= 4, "the body never stays 5 cm inside anything (longest: %d frames)" % overlap_run)
	if use_net:
		check(unstuck.is_empty(), "walking around never needed the safety net (%s)" % [unstuck])

	if "guard_reverts" in player:
		print("   moves taken back by the guard: %d, falsely blocked moves freed: %d" % [player.guard_reverts, player.unpins])

func net_checks():
	if true:
		print("4. safety net: wedged under the ramp (as in the co-op report) works free")
		unstuck.clear()
		await place(Vector3(-1.46, 1.5, 44.2)) # the tester's spot: head in the planks
		print("   placed at %s, wedged: %s" % [player.global_position, player._is_wedged()])
		check(player._is_wedged(), "the tester's spot under the ramp counts as wedged")
		face_dir(Vector3(-1, 0, 0))
		Input.action_press("move_forward")
		var t := 0
		while not "respawn" in unstuck and t < 400:
			await physics(1); t += 1
		release_all()
		print("   after %.2f s: %s, now at %s" % [t / 60.0, unstuck, player.global_position])
		check(t < 240, "freed within 4 s (no free room within reach there: safe ground)")
		check(fits(player.global_position, -0.01), "free room after")
		check(await escape_distance() > 0.3, "can walk again")
		unstuck.clear()
		# A hollow CSG slab like the ramp, with the player's middle inside it
		# 0.3 m from its edge: room to nudge into close by.
		var slab := CSGBox3D.new()
		slab.size = Vector3(2.0, 0.5, 2.0)
		slab.use_collision = true
		scene.add_child(slab)
		slab.global_position = Vector3(-20 + 0.7, 1.5 + 0.85, -8)
		await place(Vector3(-20, 1.5, -8))
		var wedged_at: Vector3 = player.global_position
		check(player._is_wedged(), "wedged in a hollow slab, near its edge")
		face_dir(Vector3(1, 0, 0))
		Input.action_press("move_forward")
		t = 0
		while unstuck.is_empty() and t < 400:
			await physics(1); t += 1
		release_all()
		print("   net acted after %.2f s: %s, now at %s" % [t / 60.0, unstuck, player.global_position])
		check(unstuck.size() == 1 and unstuck[0] == "nudge", "a nudge frees the player")
		check(t >= 85 and t <= 110, "the net waits about 1.5 s of held input")
		check(fits(player.global_position, -0.01), "free room after the nudge")
		check(player.global_position.distance_to(wedged_at) < 1.6, "nudged only a short way")
		check(await escape_distance() > 0.3, "can walk again after the nudge")
		slab.queue_free()

		print("5. safety net: no room to nudge into means back to safe ground")
		var c := Vector3(-20, 1.5, 0)
		await place(c + Vector3.UP * 0.05)
		await physics(60) # let a safe spot be recorded
		print("   safe spot: ", player._safe_node.to_global(player._safe_local) if player._safe_node else null)
		unstuck.clear()
		var cage := Node3D.new()
		scene.add_child(cage)
		var box := func(pos: Vector3, size: Vector3):
			var b := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = size
			cs.shape = shape
			b.add_child(cs)
			cage.add_child(b)
			b.global_position = pos
		# A thick box around the player that overlaps it a little: nothing can move it.
		var at := c + Vector3(6, 0.0, 0)
		box.call(at + Vector3(0, 3.1 + 1.0, 0), Vector3(5, 2.0, 5))
		box.call(at + Vector3(1.38 + 0.0, 1.5, 0), Vector3(2.0, 3.0, 5))
		box.call(at + Vector3(-1.38, 1.5, 0), Vector3(2.0, 3.0, 5))
		box.call(at + Vector3(0, 1.5, 1.38), Vector3(5, 3.0, 2.0))
		box.call(at + Vector3(0, 1.5, -1.38), Vector3(5, 3.0, 2.0))
		await physics(2)
		await place(at + Vector3.UP * 0.02)
		Input.action_press("move_forward")
		t = 0
		while not "respawn" in unstuck and t < 600:
			await physics(1); t += 1
		release_all()
		print("   after %.2f s: %s, now at %s" % [t / 60.0, unstuck, player.global_position])
		check("respawn" in unstuck and not "nudge" in unstuck, "no room: put back on the last safe ground")
		check(player.global_position.distance_to(c) < 1.0, "on the safe spot recorded before")
		check(t < 300, "freed within 5 s")
		cage.queue_free()
		await physics(30)

		print("6. pushing against a wall or sitting in a menu is not stuck")
		unstuck.clear()
		var wall := StaticBody3D.new()
		var wcs := CollisionShape3D.new()
		var ws := BoxShape3D.new(); ws.size = Vector3(4, 3, 0.5)
		wcs.shape = ws; wall.add_child(wcs); scene.add_child(wall)
		wall.global_position = Vector3(-25, 3.0, 0)
		await place(Vector3(-25, 1.6, 2))
		face_dir(Vector3(0, 0, -1))
		Input.action_press("move_forward")
		await physics(240)
		release_all()
		var z: float = player.global_position.z
		print("   pushing on a wall for 4 s: z=%.2f" % z)
		check(z > 0.0 and z < 1.0 and absf(player.global_position.x + 25) < 0.5, "pushing a wall for 4 s keeps you at the wall")
		check(unstuck.is_empty(), "the net leaves a wall-pusher alone")
		wall.queue_free()
		var ev = root.get_node("Events")
		await place(Vector3(-1.46, 1.5, 44.2))
		ev.ui_open = true
		Input.action_press("move_forward")
		await physics(150)
		release_all()
		ev.ui_open = false
		check(unstuck.is_empty(), "the net does nothing while a menu is open")
		await place(Vector3(-25, 1.6, 5))


