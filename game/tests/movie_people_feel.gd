extends "res://tests/screenshot_people_feel.gd"
## Scripted Forward+ playthrough. --write-movie take.avi --fixed-fps 30
## Trim the warm-up before FIRST FRAME. All distances and framing are guesses.

func go() -> void:
	root.get_node("Tutorial").skipped = true
	root.get_node("Wildlife").enabled = false
	camera = Camera3D.new()
	root.add_child(camera)
	await load_world()
	var clock := root.get_node("GameClock")
	clock.time_of_day = 15.9
	var hud: CanvasLayer = get_first_node_in_group("hud")
	# Show only real crew subtitles from the normal feed during the visit.
	var layer := CanvasLayer.new()
	root.add_child(layer)
	hud.feed._sub.reparent(layer)
	var bird: Node3D = world.find_child("InjuredPuffin",true,false)
	bird.aided = true
	bird.brain.settle()
	bird.global_position = ship.to_global(Vector3(0,1.58,-45.5))
	bird.brain.set_physics_process(false)
	player.global_position = ship.to_global(Vector3(0,2.2,-61.5))
	player.velocity = Vector3.ZERO
	player.visual.global_rotation.y = PI
	player.camera_pivot.global_rotation.y = PI
	camera.fov = 43
	await frames(24)
	print("FIRST FRAME ",Engine.get_process_frames())
	var visit: Node = ship.get_node("PatientVisit")
	for i in 566:
		var at := ship.to_local(player.global_position)
		if i == 10:
			Input.action_press("move_forward")
		if i < 145 and at.z >= -46.6:
			Input.action_release("move_forward")
		if i == 126:
			print("PICKUP ",bird.global_position," ",player.global_position)
			player.pick_up(bird)
		if i == 168:
			Input.action_press("move_forward")
		if i > 170 and at.z >= -14.9:
			Input.action_release("move_forward")
		if i % 30 == 0:
			print("STEP ",i/30," ",at," ",visit.snapshot())
		if i < 174:
			camera.position = player.global_position + Vector3(-3.85,1.38,-1.7)
			camera.look_at(player.global_position + Vector3(0,0.93,0.45))
		elif at.z < -23:
			var arc := smoothstep(-44,-26,at.z)
			camera.position = player.global_position + Vector3(4.3-3.4*arc,1.7+0.6*arc,-2.5-2.0*arc)
			camera.look_at(player.global_position + Vector3(0,1.18,0.4))
		elif i > 387 and i < 498:
			camera.fov = 51
			camera.position = ship.to_global(Vector3(3.6,9.65,-16.25))
			camera.look_at(ship.to_global(Vector3(0.75,9.06,-13.68)))
		else:
			camera.fov = 53
			camera.position = ship.to_global(Vector3(-1.23,9.56,-11.08))
			camera.look_at(ship.to_global(Vector3(0.83,9.05,minf(-14.35,at.z))))
		await process_frame
	Input.action_release("move_forward")
	layer.hide()
	clock.time_of_day = 17.45
	var flight: Node = ship.flight
	# Direct flight inputs below replace the local pilot UI and chase camera.
	ship.get_node("HelmControl").set_process(false)
	flight.take_helm(player)
	for i in 330:
		if i >= 44:
			flight.set_input(1,3 if i>150 else 0,0.0,1.0 if i<256 else 0.0)
		var arc := smoothstep(25,325,i)
		camera.fov = 49 + 6.5*smoothstep(40,140,i)
		camera.position = ship.to_global(Vector3(38+arc*48,17+arc*9,-69+arc*51))
		camera.look_at(ship.to_global(Vector3(0,17,3+arc*7)))
		if i%30==0:
			print("LAUNCH ",i/30," ",ship.global_position," ",flight.speed)
		await process_frame
	# Cut to another day's free flight up the flank of a tower.
	clock.day = 2
	clock.time_of_day = 14.8
	var air: Node3D = get_first_node_in_group("look_air")
	air._build_banks()
	for bank: Dictionary in air._banks:
		if bank.kind == "tower" and bank.sea == "hearthwater":
			flight._move_ship(Transform3D(Basis.IDENTITY,bank.centre+Vector3(-53,-29,189)))
			flight.vspeed = 0
			flight._yaw = 0
			flight.speed = 22
			break
	for i in 450:
		flight.set_input(1,3,0.0,0.14 if i<175 else 0.0)
		var arc := smoothstep(0,450,i)
		camera.position = ship.to_global(Vector3(-44-arc*46,30-arc*11,97-arc*130))
		camera.look_at(ship.to_global(Vector3(7,16,7+arc*4)))
		if i%60==0:
			print("FLIGHT ",i/30," ",ship.global_position," ",flight.speed)
		await process_frame
	print("END FRAME ",Engine.get_process_frames())
	quit()
