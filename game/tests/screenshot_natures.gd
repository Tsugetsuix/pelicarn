extends SceneTree
# Natures and wild group life in the real renderer (needs a display, e.g. xvfb-run):
#   godot --path . --resolution 1280x720 --script res://tests/screenshot_natures.gd
# Saves /tmp/shots/nat_*.png: two wild puffins grooming, a squabble (puffed
# up), a greedy patient begging in its pen, and a shy one shrinking back.
var scene; var player; var ship

func _initialize():
	root.get_node("Wildlife").enabled = false
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	go.call_deferred()

func shot(name: String):
	var img = root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	img.save_png("/tmp/shots/%s.png" % name)
	print("saved /tmp/shots/%s.png" % name)

func look(from: Vector3, at: Vector3, pitch: float):
	player.global_position = from
	player.velocity = Vector3.ZERO
	var d := at - from
	var yaw := atan2(-d.x, -d.z)
	player.get_node("CameraPivot").global_rotation = Vector3(deg_to_rad(pitch), yaw, 0)
	player.get_node("Visual").global_rotation = Vector3(0, yaw, 0)

func ground_y(x: float, z: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 60, z), Vector3(x, -10, z))
	var excl: Array[RID] = []
	for g in ["creature", "wildlife", "player"]:
		for n in get_nodes_in_group(g):
			excl.append(n.get_rid())
	q.exclude = excl
	var hit = scene.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else 0.0

func wild(x: float, z: float, nature: String):
	var c = load("res://scenes/props/injured_puffin.tscn").instantiate()
	c.wild_healthy = true
	c.position = Vector3(x, ground_y(x, z), z)
	scene.add_child(c)
	c.found_position = c.global_position
	c.nature = nature
	c.brain._social_cd = 0.0
	c.brain.settle(30.0)
	return c

func go():
	player = scene.get_node("Player")
	ship = scene.get_node("Pelicarn")
	root.get_node("Tutorial").skip()
	var clock = root.get_node("GameClock")
	clock.skip_to_hour(10.5)
	await create_timer(2.0).timeout
	var spot := Vector3(7.6, 0, -1.5)
	spot.y = ground_y(spot.x, spot.z)
	var a = wild(spot.x, spot.z, "brave")
	var b = wild(spot.x + 2.0, spot.z, "playful")
	await create_timer(0.5).timeout
	player.set_first_person(true)  # the animals, not the back of your head
	# 1. Grooming.
	Input.action_press("crouch")
	look(spot + Vector3(1.0, 0.4, 4.2), spot + Vector3(1.0, 0, 0), -14.0)
	root.get_node("Wildlife").start_pair(a, b, "groom")
	for i in 40:
		await create_timer(0.25).timeout
		if a.brain.social_on:
			break
	var mid: Vector3 = (a.global_position + b.global_position) * 0.5
	look(mid + Vector3(0.3, 0.0, 2.2), mid, -30.0)
	await create_timer(1.2).timeout
	shot("nat_wild_groom")
	# 2. A squabble.
	a.brain._end_social()
	for x in [a, b]:
		x.brain._social_cd = 0.0
		x.brain.settle(30.0)
	root.get_node("Wildlife").start_pair(a, b, "squabble")
	for i in 40:
		await create_timer(0.25).timeout
		if a.brain.social_on:
			break
	await create_timer(0.8).timeout
	mid = (a.global_position + b.global_position) * 0.5
	look(mid + Vector3(-0.4, 0.0, 2.2), mid, -30.0)
	await create_timer(0.6).timeout
	shot("nat_wild_squabble")
	Input.action_release("crouch")
	# 3. The patient in its pen: greedy begging for a treat.
	var c = null
	for n in get_nodes_in_group("creature"):
		if n.species_id == "puffin":
			c = n
	var enc = ship.get_node("EnclosureA")
	c.brain.settle()
	c.reparent(ship)
	c.global_position = enc.global_position + Vector3(0, 0.15, 0)
	c.enclosure = enc
	c.state = 1
	var DB = load("res://scripts/data/species_db.gd")
	for need_id in DB.need_ids("puffin"):
		var n = DB.need("puffin", need_id)
		if n.setting != "food":
			enc.set_option(n.setting, n.value)
	c.feed(DB.need("puffin", "food").value)
	clock.skip_to_hour(12.0)
	c.nature = "greedy"
	c.treat_today = false
	var penpos: Vector3 = c.global_position
	look(penpos + Vector3(0.6, 0.0, 2.6), penpos, -24.0)
	await create_timer(2.5).timeout
	shot("nat_pen_greedy_begs")
	# 4. Shy: shrinks back from you.
	c.nature = "shy"
	look(penpos + Vector3(0.2, 0.0, 1.5), penpos, -34.0)
	await create_timer(2.0).timeout
	shot("nat_pen_shy")
	# 5. Playful, nobody about all morning: mopes.
	c.nature = "playful"
	c.company = 0.0
	look(penpos + Vector3(0.6, 0.0, 5.0), penpos, -16.0)
	await create_timer(2.5).timeout
	shot("nat_pen_playful_lonely")
	quit()
