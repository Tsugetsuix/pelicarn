extends SceneTree
# Loose creatures, seen in the real renderer (needs a display, e.g. xvfb-run):
#   godot --path . --resolution 1280x720 --script res://tests/screenshot_creatures.gd
# Saves /tmp/shots/lc_wary_puffin.png (a puffin that has noticed you, "?")
# and /tmp/shots/lc_fox_treat.png (a crouching player, a fox cub eating a treat).
var scene; var player
func _initialize():
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	go.call_deferred()

func frames(n):
	for i in n: await process_frame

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

func go():
	player = scene.get_node("Player")
	root.get_node("GameClock").skip_to_hour(10.0)
	await frames(5)
	var puffin = null
	for c in get_nodes_in_group("creature"):
		if c.species_id == "puffin":
			puffin = c
	# 1. The puffin looks up: "?"
	puffin.brain.settle(0.0)
	puffin.brain.calm_timer = 0.0
	puffin.brain._timer = 60.0
	await frames(5)
	var at: Vector3 = puffin.global_position
	look(at + Vector3(3.4, 0.2, 2.2), at, -14.0)
	await frames(3)
	puffin.brain.alert = 0.7
	puffin.brain._set_state(puffin.brain.S.ALERT)
	player.global_position = at + Vector3(1.4, 0.2, 3.6)  # the player stands off to the side
	player.get_node("CameraPivot").global_rotation = Vector3(deg_to_rad(-14.0), atan2(-(-1.4), -(-3.6)) + 0.35, 0)
	await frames(30)
	puffin.brain.alert = 0.7
	await frames(10)
	shot("lc_wary_puffin")
	# 2. A fox cub comes for a treat while you crouch.
	root.get_node("GameClock").skip_to_hour(9.0)
	var fox = load("res://scenes/props/injured_fox_cub.tscn").instantiate()
	fox.position = Vector3(-4.0, 1.5, 30.0)
	scene.add_child(fox)
	await frames(3)
	look(Vector3(-4.0, 1.8, 37.5), fox.global_position, -12.0)
	Input.action_press("crouch")
	await frames(5)
	load("res://scripts/creatures/treat.gd").toss_for(player)
	for i in 600:
		await process_frame
		if fox.brain.state == fox.brain.S.EAT and fox.brain._timer < 5.0:
			break
	var mid: Vector3 = fox.global_position
	look(mid + Vector3(2.6, 0.3, 3.0), mid, -16.0)
	player.get_node("CameraPivot").global_rotation.y += 0.3
	await frames(20)
	shot("lc_fox_treat")
	quit()
