extends SceneTree
# Close-up sheet of the flight art (barriers, wind streams, salvage, winch, davit,
# hook, umbrella, updraft, helm panel). Needs a display (xvfb-run). From game/:
#   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --resolution 1280x720 --script res://tests/screenshot_flight_art.gd -- [out_dir] [prefix]
# Saves <out_dir>/<prefix>_<item>.png (default /tmp/shots/flight_art_*.png).
var scene; var ship; var player; var sky; var cam: Camera3D
var out_dir := "/tmp/shots"
var prefix := "flight_art"

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out_dir = args[0]
	if args.size() > 1: prefix = args[1]
	root.get_node("Wildlife").set("enabled", false)
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	go.call_deferred()

func frames(n):
	for i in n: await process_frame

func shot(item: String):
	await frames(3)
	await RenderingServer.frame_post_draw
	var img = root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var path := "%s/%s_%s.png" % [out_dir, prefix, item]
	img.save_png(path)
	print("saved ", path)

func look(from: Vector3, at: Vector3, fov := 60.0):
	cam.current = true
	cam.fov = fov
	cam.global_transform = Transform3D(Basis.looking_at(at - from, Vector3.UP), from)

func go():
	root.get_node("GameClock").skip_to_hour(10.0)
	await frames(10)
	ship = scene.get_node("Pelicarn"); player = scene.get_node("Player"); sky = scene.get_node("Sky")
	cam = Camera3D.new(); cam.far = 4000.0
	scene.add_child(cam)
	# Park the ship in the open sky so the deck props read against the air.
	ship.global_transform = Transform3D(Basis.from_euler(Vector3(0, 0.4, 0)), Vector3(-50, 60, 420))
	ship.current_anchor = null
	player.global_position = ship.to_global(Vector3(0, 8.4, -6))
	await frames(20)
	# Winch (starboard).
	look(ship.to_global(Vector3(10.5, 10.6, 8.5)), ship.to_global(Vector3(7, 8.8, 5)), 50)
	await shot("winch")
	# Davit and rope top (port).
	look(ship.to_global(Vector3(-3.0, 11.5, 15.5)), ship.to_global(Vector3(-9.0, 9.4, 10.0)), 55)
	await shot("davit")
	# Hook at the end of the rope.
	var line = ship.get_node("WinchLine")
	await frames(30)
	var end: Vector3 = line.end_position()
	var out: Vector3 = line.outward()
	look(end + out * 3.5 + Vector3(0, 1.2, 1.5), end + Vector3(0, 0.6, 0), 50)
	await shot("hook")
	# Salvage crate alongside the ship.
	var crate = sky._spawn_crate(ship.to_global(Vector3(20, 10, -10)))
	crate.set_meta("drift", Vector3.ZERO)
	await frames(5)
	look(crate.global_position + Vector3(7, 3.5, 6), crate.global_position + Vector3(0, 2.2, 0), 50)
	await shot("salvage")
	# Umbrella: the player gliding in the open air.
	ship.global_position += Vector3(0, 0, 600)
	player.global_position = Vector3(-50, 80, 300)
	player.velocity = Vector3.ZERO
	Input.action_press("jump")
	player.get_node("Glider").open()
	await frames(40)
	var p: Vector3 = player.global_position
	look(p + Vector3(3.2, 1.0, 3.2), p + Vector3(0, 1.9, 0), 60)
	await shot("umbrella")
	look(p + Vector3(2.0, 6.5, 3.0), p + Vector3(0, 2.2, 0), 60)
	await shot("umbrella_top")
	Input.action_release("jump")
	player.get_node("Glider").close()
	# Updraft at Puffin Isle's dock.
	var dock: Node3D = null
	for u in scene.get_node("Updrafts").get_children():
		if str(u.name).begins_with("Updraft_puffin_isle") and not str(u.name).ends_with("dock"):
			dock = u
			break
	if dock:
		player.global_position = ship.global_position + Vector3(0, 10, 0)
		var b: Vector3 = dock.global_position
		look(b + Vector3(20, 14, 20), b + Vector3(0, 8, 0), 65)
		await frames(30)
		await shot("updraft")
	# Wind stream seen from alongside.
	var s: Dictionary = load("res://scripts/data/sky_db.gd").STREAMS[0]
	var mid: Vector3 = (s.from + s.to) * 0.5
	var along: Vector3 = (s.to - s.from).normalized()
	var side: Vector3 = along.cross(Vector3.UP).normalized()
	look(mid + side * 55.0 - along * 50.0 + Vector3(0, 12, 0), mid + along * 20.0, 60)
	await frames(20)
	await shot("stream")
	# Barriers, one per sea.
	var done := {}
	for b in sky.get_node("Barriers").get_children():
		var sea := String(b.get_meta("sea", ""))
		if done.has(sea) or not b.visible:
			continue
		done[sea] = true
		var c: Vector3 = b.global_position
		var dir := Vector3(c.x, 0, c.z).normalized()
		if dir.length() < 0.1: dir = Vector3(0, 0, 1)
		look(c - dir * 520.0 + Vector3(0, 70, 0), c + Vector3(0, 60, 0), 65)
		await frames(20)
		await shot("barrier_" + sea)
		look(c - dir * 300.0 + Vector3(0, 45, 0), c - dir * 200.0 + Vector3(0, 50, 0) + dir.cross(Vector3.UP) * 60.0, 70)
		await frames(10)
		await shot("barrier_" + sea + "_near")
	# Helm view in a stream (chase camera + helm panel).
	var flight = ship.get_node("Flight"); var helm = ship.get_node("HelmControl")
	player.global_position = ship.to_global(Vector3(5, 8.4, -1.5))
	await frames(5)
	flight.take_helm(player)
	await frames(5)
	flight.free_flight = true
	ship.current_anchor = null
	var yaw := atan2(-along.x, -along.z)
	ship.global_transform = Transform3D(Basis.from_euler(Vector3(0, yaw, 0)), mid - along * 120.0 + side * 30.0)
	flight._yaw = yaw
	cam.current = false
	helm.test_controls(1, 0.0, 0.0)
	await frames(60)
	helm._orbit = Vector2(-0.5, 0.05)
	helm._orbit_idle = -100.0
	await frames(40)
	await shot("helm")
	quit()
