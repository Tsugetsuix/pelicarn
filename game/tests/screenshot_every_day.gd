extends "res://tests/smoke_every_day.gd"
## With a display, pass -- <absolute folder>. Uses the real local chore camera.
var folder: String


func shot(id: String) -> void:
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var err := root.get_texture().get_image().save_png(folder.path_join(id + ".png"))
	check(err == OK, "saved " + id)


func run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if not args.is_empty() else ProjectSettings.globalize_path("res://../_codex/shots")
	DirAccess.make_dir_recursive_absolute(folder)
	root.get_node("Tutorial").skipped = true
	for i in 20:
		await process_frame
	clock.paused = true
	clock.day = 4
	player = root.get_node("Net").local_player()
	jobs = ship.get_node("DeckJobs")
	jobs.roll(clock.day)
	var c := patient()
	c.aided = true
	c.treatments = 2
	c.injury = "hurt_wing"
	clock.time_of_day = 10.65
	jobs.offers.assign(["coal"])
	player.global_position = ship.to_global(Vector3(-4, 8.2, 18))
	for i in 3:
		await process_frame
	for i in 100:
		c.care_mood._behave(0.1)
	var camera := Camera3D.new()
	ship.add_child(camera)
	camera.position = Vector3(3.9, 9.24, 20.25)
	camera.look_at(c.body_visual.global_position + Vector3.UP * 0.39)
	camera.fov = 52
	camera.make_current()
	await shot("wander")
	for id: String in ["catch", "coal", "patch", "bellows"]:
		jobs.offers.assign([id])
		ship.traveling = id == "bellows"
		jobs._process(0.01)
		for i in 55:
			c.care_mood._behave(0.1)
		var spot: Node3D = c.care_mood._grab if id == "catch" else jobs.get_node(id)
		player.global_position = spot.to_global(Vector3(0, 0.1, 0.95))
		player.velocity = Vector3.ZERO
		spot.interact(player)
		jobs._process(0.01)
		if jobs.rounds.has(id):
			jobs.rounds[id].t = 3.2
			jobs.rounds[id].hits = 2
			if id == "coal":
				jobs.stroke(1, id, 2)
			await shot(id)
			jobs.stroke(1, id, 5)
			jobs._process(0.01)
		else:
			check(false, "could not open " + id)
		ship.traveling = false
		await process_frame
	var hud := world.get_node("HUD")
	progress.supplies = 14
	progress.reputation = 7
	hud._open_workshop()
	await shot("workshop")
	hud._workshop_list.get_parent().scroll_vertical = 2000
	await shot("tools")
	hud._close_workshop()
	var gulls := get_first_node_in_group("guide_flock")
	var dest: Node3D = ship.find_anchor("saltmere")
	root.get_node("Restoration").visited = ["puffin_isle", "gullrock"]
	ship.global_position += Vector3(110, 80, 203)
	ship.look_at(Vector3(dest.global_position.x, ship.global_position.y, dest.global_position.z))
	player.global_position = ship.to_global(Vector3(5, 8.1, -1.6))
	ship.flight.set_physics_process(false)
	ship.flight.take_helm(player)
	ship.flight.free_flight = true
	ship.flight.throttle = 2
	ship.flight.speed = 16
	gulls.advance(7)
	check(gulls.target != "", "flock in flight")
	await shot("flock")
	await process_frame
	ship.flight.leave_helm()
	print("TOTAL FAILURES: ", failures)
	quit(1 if failures else 0)
