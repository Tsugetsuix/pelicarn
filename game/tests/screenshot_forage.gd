extends SceneTree
# Screenshots of forage spots (ripe and picked), fishing with a bite, a night
# flower, and the pantry picker with fresh food.
#   xvfb-run -a godot --path . --resolution 1280x720 --script res://tests/screenshot_forage.gd
# Saves /tmp/shots/fg_*.png.
var scene; var player; var clock; var prog; var forage

func _initialize():
	root.get_node("SaveGame").save_path = "user://fg_shots_%d.json" % OS.get_process_id()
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
	img.save_png("/tmp/shots/fg_%s.png" % name)
	print("saved fg_", name)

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

## A camera of its own (the player's would stand in the way): `dist` from the
## target towards `from_dir`, `height` up, looking at it.
var cam: Camera3D
func frame(target: Vector3, from_dir: Vector3, dist: float, height: float):
	if cam == null:
		cam = Camera3D.new()
		cam.fov = 55.0
		scene.add_child(cam)
	var d := Vector3(from_dir.x, 0, from_dir.z).normalized()
	cam.global_position = target + d * dist + Vector3.UP * height
	cam.look_at(target + Vector3.UP * 0.4)
	cam.current = true

func centre_of(island_id: String) -> Vector3:
	for a in get_nodes_in_group("anchor"):
		if a.island_id == island_id:
			return a.global_position - Vector3(0, 0, 80)
	return Vector3.ZERO

func spot(island_id: String, kind: String):
	for s in get_nodes_in_group("forage_spot"):
		if str(s.spot_id).begins_with(island_id + "_") and s.kind == kind:
			return s
	return null

func ripe_and_picked(island_id: String, kind: String, name: String, from := Vector3(1, 0, 1), dist := 3.6):
	var s = spot(island_id, kind)
	if s == null:
		print("no ", kind, " on ", island_id)
		return
	prog.gathered[s.spot_id] = 0.0
	# Stand the player beside it (so the island is built around), out of shot.
	look(s.global_position, -from, 3.0, -22.0)
	frame(s.global_position, from, dist, dist * 0.55)
	await frames(40)
	await shot(name + "_ripe")
	prog.gathered[s.spot_id] = 99999.0
	await frames(20)
	await shot(name + "_picked")
	prog.gathered[s.spot_id] = 0.0

func go():
	player = scene.get_node("Player")
	clock = root.get_node("GameClock")
	prog = root.get_node("Progress")
	forage = root.get_node("Forage")
	clock.paused = true
	clock.time_of_day = 10.5
	await frames(10)
	player.global_position = centre_of("puffin_isle") + Vector3(0, 6, 30)
	await frames(60)
	await ripe_and_picked("puffin_isle", "berry_bush", "bush")
	await ripe_and_picked("puffin_isle", "comfrey", "comfrey")
	await ripe_and_picked("puffin_isle", "marigold", "marigold")
	await ripe_and_picked("puffin_isle", "rock_pool", "pool")
	await ripe_and_picked("puffin_isle", "seaweed", "seaweed")
	await ripe_and_picked("puffin_isle", "greens", "greens")
	# Fishing: the spot, then a line out, then a bite.
	var f = spot("puffin_isle", "fishing")
	if f:
		prog.gathered[f.spot_id] = 0.0
		var back: Vector3 = (f.global_position - f.water_point) * Vector3(1, 0, 1)
		look(f.global_position, back.normalized().rotated(Vector3.UP, 0.6), 4.5, -15.0)
		frame(f.global_position.lerp(f.water_point, 0.4), back.normalized().rotated(Vector3.UP, 1.0), 6.0, 2.6)
		await frames(40)
		await shot("fishing_spot")
		player.global_position = f.global_position + back.normalized() * 1.0 + Vector3.UP * 0.5
		await frames(5)
		f.interact(player)
		forage._fishing[f.spot_id].bite_at = 9999.0
		player.get_node("CameraPivot").global_rotation = Vector3(deg_to_rad(-12.0), atan2(back.x, back.z) + 0.5, 0)
		await frames(40)
		await shot("fishing_line")
		forage._fishing[f.spot_id].bite_at = 0.0
		forage._fishing[f.spot_id].bite_end = 9999.0
		forage._fishing[f.spot_id].biting = true
		await frames(15)
		await shot("fishing_bite")
		forage._fishing.erase(f.spot_id)
	# Bramble Isle: grub log, hazel, and the night flower by night.
	player.global_position = centre_of("bramble_isle") + Vector3(0, 6, 30)
	await frames(80)
	await ripe_and_picked("bramble_isle", "grub_log", "log")
	await ripe_and_picked("bramble_isle", "hazel", "hazel", Vector3(1, 0, 1), 4.5)
	var m = spot("bramble_isle", "moonflower")
	if m:
		prog.gathered[m.spot_id] = 0.0
		clock.time_of_day = 22.5
		look(m.global_position, Vector3(-1, 0, -1), 3.0, -25.0)
		frame(m.global_position, Vector3(1, 0, 1), 2.6, 1.4)
		await frames(60)
		await shot("moonflower_night")
		clock.time_of_day = 12.0
		await frames(30)
		await shot("moonflower_day")
	clock.time_of_day = 10.5
	# Frostbell lichen.
	player.global_position = centre_of("frostbell") + Vector3(0, 10, 30)
	await frames(80)
	await ripe_and_picked("frostbell", "lichen_rock", "lichen")
	# The pantry crate's picker with fresh food in it.
	prog.pantry = {"fish": 3, "berries": 2, "shellfish": 1}
	var ship = scene.get_node("Pelicarn")
	player.global_position = ship.global_transform * Vector3(0, 8.5, 20)
	await frames(30)
	var crate = null
	for st in get_nodes_in_group("interactable"):
		if st.get("kind") == "food_type":
			crate = st
			break
	if crate:
		look(crate.global_position, Vector3(0, 0, 1), 2.5)
		cam.current = false
		player.get_node("CameraPivot/SpringArm3D/Camera3D").current = true if player.has_node("CameraPivot/SpringArm3D/Camera3D") else false
		await frames(20)
		var hud = scene.get_node("HUD")
		hud.open_options(crate, "pick", true)
		await frames(30)
		await shot("pantry_picker")
	quit()
