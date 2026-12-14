extends SceneTree
# Screenshots of damaged patches, the mending post, mended patches and a
# legend caught in wreckage with its calm ring and snags.
#   xvfb-run -a godot --path . --resolution 1280x720 --script res://tests/screenshot_restoration.gd
# Saves /tmp/shots/rs_*.png.
var scene; var player; var ship; var clock; var rest

func _initialize():
	root.get_node("SaveGame").save_path = "user://rs_shots_%d.json" % OS.get_process_id()
	root.get_node("Wildlife").set("enabled", false)
	root.get_node("Tutorial").skip()
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	go.call_deferred()

func frames(n):
	for i in n: await process_frame

func shot(name: String):
	var img = root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	img.save_png("/tmp/shots/rs_%s.png" % name)
	print("saved rs_", name)

## Stand `dist` metres from `target` (towards `from_dir`) and look at it.
func look(target: Vector3, from_dir: Vector3, dist: float, pitch: float = -18.0):
	var d := Vector3(from_dir.x, 0, from_dir.z).normalized()
	var pos := target + d * dist + Vector3.UP * 1.0
	var space = scene.get_world_3d().direct_space_state
	var hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 30, pos + Vector3.DOWN * 60))
	if not hit.is_empty():
		pos.y = hit.position.y + 0.2
	player.global_position = pos
	player.velocity = Vector3.ZERO
	var yaw := rad_to_deg(atan2(d.x, d.z))
	player.get_node("CameraPivot").global_rotation = Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0)
	player.get_node("Visual").global_rotation = Vector3(0, deg_to_rad(yaw + 180.0), 0)

func centre_of(island_id: String) -> Vector3:
	for a in get_nodes_in_group("anchor"):
		if a.island_id == island_id:
			return a.global_position - Vector3(0, 0, 80)
	return Vector3.ZERO

func node(path: String) -> Node3D:
	return scene.get_node_or_null("Restoration/" + path)

func go():
	player = scene.get_node("Player")
	ship = scene.get_node("Pelicarn")
	clock = root.get_node("GameClock")
	rest = root.get_node("Restoration")
	clock.paused = true
	clock.time_of_day = 10.5
	await frames(10)
	# Puffin Isle: wreckage on the beach, and the post at the landing.
	player.global_position = centre_of("puffin_isle") + Vector3(0, 6, 30)
	await frames(60)
	var site := node("Site_puffin_beach")
	if site:
		look(site.global_position, Vector3(-0.6, 0, 1), 8.0)
		await frames(50)
		await shot("beach_wreckage")
	var post := node("Post_puffin_isle")
	if post:
		var junk: Array = get_nodes_in_group("care_item").filter(func(i): return i.kind == "junk")
		look(post.global_position, Vector3(0.4, 0, 1), 4.5, -14)
		await frames(5)
		if not junk.is_empty():
			junk[0].interact(player)
		await frames(50)
		await shot("post_carrying")
		if player.carried:
			post.interact(player)
		rest._mend("puffin_beach", player)
		for i in get_nodes_in_group("care_item").filter(func(i): return i.kind == "junk"):
			i.consume()
	if site:
		look(site.global_position, Vector3(-0.6, 0, 1), 8.0)
		await frames(50)
		await shot("beach_mended")
	# Bramble Isle: the trunk across the pond and the trampled hedgerow.
	player.global_position = centre_of("bramble_isle") + Vector3(0, 6, 30)
	await frames(60)
	var brook := node("Site_bramble_brook")
	if brook:
		look(brook.global_position, Vector3(1, 0, 0.6), 7.0)
		await frames(50)
		await shot("bramble_blocked")
	var hedge := node("Site_bramble_hedge")
	if hedge:
		var seedling = load("res://scripts/care/care_item.gd").make("seedling", "hawthorn")
		scene.add_child(seedling)
		look(hedge.global_position, Vector3(0, 0, 1), 6.5)
		await frames(5)
		player.pick_up(seedling)
		rest.sites.bramble_hedge.planted = 3
		await frames(50)
		await shot("bramble_planting")
		seedling.consume()
		rest._mend("bramble_hedge", player)
	if brook:
		rest._mend("bramble_brook", player)
		look(brook.global_position, Vector3(1, 0, 0.6), 7.0)
		await frames(80)
		await shot("bramble_mended")
	# Hollowwood: a sign, then Hollowhorn caught in rigging, half calmed.
	player.global_position = centre_of("hollowwood") + Vector3(0, 20, 60)
	await frames(60)
	for s in load("res://scripts/data/restore_db.gd").sites_of("hollowwood"):
		rest._mend(s.id, player)
	await frames(10)
	var sign0 := node("Legend_hollowhorn/Sign0")
	if sign0:
		look(sign0.global_position, centre_of("hollowwood") - sign0.global_position, 4.0, -25)
		await frames(50)
		await shot("legend_sign")
		rest.find_sign("hollowhorn", 0, player)
		rest.find_sign("hollowhorn", 1, player)
	await frames(30)
	var legend: Node3D = rest.legend_creature("hollowhorn")
	if legend:
		rest.calm["hollowhorn"] = 0.5
		look(legend.global_position, Vector3(0.7, 0, 1), 11.0, -22)
		player.crouching = true
		await frames(80)
		await shot("legend_tangled")
		rest.calm_open["hollowhorn"] = true
		rest.calm["hollowhorn"] = 1.0
		root.get_node("Progress").built.append("rigging_knife")
		look(legend.global_position, Vector3(-0.3, 0, 1), 6.0, -15)
		await frames(60)
		await shot("legend_calm")
	quit()
