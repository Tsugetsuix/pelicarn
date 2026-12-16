extends SceneTree
var failures := 0
var ship: Node3D
var player: CharacterBody3D
var world: Node3D
var clock: Node

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1

func _initialize() -> void:
	root.get_node("SaveGame").save_path = "user://people_feel_%d.json" % OS.get_process_id()
	root.get_node("Wildlife").enabled = false
	world = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	ship = world.get_node("Pelicarn")
	clock = root.get_node("GameClock")
	run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func run() -> void:
	await frames(12)
	clock.paused = true
	player = root.get_node("Net").local_player()
	player.global_position = ship.to_global(Vector3(0,8.15,3))
	await frames(25)
	await movement()
	await visits()
	await takeoff()
	skies()
	await photos()
	await manual_lift()
	print("FAILURES ", failures)
	quit(1 if failures else 0)

func movement() -> void:
	var model: Node3D = player.get_node("Visual/Model")
	check(player.is_on_floor(),"player on deck")
	player.set_physics_process(false)
	player.velocity = Vector3.FORWARD * 5.0
	model._process(0.05)
	check(model.motion.pitch > 0.0 and model._clip == "run" and is_equal_approx(model._speed * model.GAIT_SPEED.run,5.0),"start lean and measured running stride")
	player.velocity = Vector3.ZERO
	model._process(0.05)
	check(model.motion.pitch < 0 and player.velocity == Vector3.ZERO,"braking pose leaves controls alone")
	player.interacted.emit(ship.get_node("Winch"))
	check(model.motion.gesture == "crank" and root.get_node("Net")._reaches().has(1),"winch gesture in host snapshot")
	var notice := ship.get_node("ChestDoors/Notice0")
	player.interacted.emit(notice)
	check(model.motion.gesture=="door","chest door reach")
	for n: Node in get_nodes_in_group("interactable"):
		if n.has_method("picker_spec") and n.get("kind") == "pump":
			player.interacted.emit(n)
			break
	check(model.motion.gesture=="pump","pump reach")
	for species: String in ["puffin","eider","grey_seal"]:
		var c: Node3D = load("res://scenes/props/injured_%s.tscn"%species).instantiate()
		world.add_child(c)
		c.global_position = player.to_global(Vector3.FORWARD * (90 if species == "eider" else 1))
		c.aided = true
		player.pick_up(c)
		var feel: Node = c.get_node("CarryFeel")
		if species == "eider":
			check(c.position.length() < 1,"held patient restored locally without a lift from a distant spawn")
		feel._apply(1)
		model._process(0.05)
		check(feel.grip.x > 0 and (c.position.y < -0.7 if species == "grey_seal" else c.position.y > 0.0),species+" grip and load height")
		player.net_let_go()
		c.queue_free()
		await frames(2)
	player.set_physics_process(true)


func visits() -> void:
	var wren: StaticBody3D = ship.get_node("Archivist")
	var v: Node = ship.get_node("PatientVisit")
	var home := wren.position
	var c: Node3D = load("res://scenes/props/injured_puffin.tscn").instantiate()
	world.add_child(c)
	c.aided = true
	c.global_position = ship.to_global(Vector3(0,8,-20))
	player.set_physics_process(false)
	player.global_position = c.global_position
	player.pick_up(c)
	await frames(2)
	check(not v.active,"no visit on gangway")
	player.global_position = ship.to_global(Vector3(0,8,-14))
	await frames(2)
	check(v.active and v.patient == c,"patient boarded and Wren comes over")
	var safe := true
	for i in 100:
		safe = safe and wren.position.x > 1.0 and wren.position.z > -18 and wren.collision_layer == 0 and v.clear(wren.position)
		await physics_frame
	check(safe and home.distance_to(wren.position) > 1.0,"visitor stays off gangway and player, table and pen routes")
	check(wren.is_in_group("interactable") and wren.can_interact(player) and wren._creature_to_register(player)==c and ship.get_node("Workbench").is_in_group("interactable"),"registration and workbench still usable")
	var first: String = v.line
	check(first.contains("puffin"),"one patient-specific line")
	await frames(440)
	check(not v.active and wren.position == home and wren.collision_layer == v.layer,"back at desk, no repeated visit")
	player.global_position = ship.to_global(Vector3(0,8,-22))
	await frames(3)
	player.global_position = ship.to_global(Vector3(0,8,-14))
	await frames(65)
	check(v.active and v.line != first and v.serial == 2,"no consecutive identical line")
	player.global_position = ship.to_global(Vector3(0,8,7))
	await frames(480)
	c.state = 2  # READY, carried back towards the gangway
	player.global_position = ship.to_global(Vector3(0,8,-14))
	await frames(70)
	check(v.active and v.leaving and v.line.contains("home"),"Wren sees off a healed puffin")
	player.net_let_go()
	c.queue_free()
	player.set_physics_process(true)
	await frames(180)


func takeoff() -> void:
	var fx: Node = ship.get_node("LaunchFeel")
	var bench: Node3D = ship.get_node("Workbench")
	var wren: Node3D = ship.get_node("Archivist")
	var marker := Node3D.new()
	ship.add_child(marker)
	marker.position = Vector3(3,8,2)
	player.global_position = ship.to_global(Vector3(0,8.1,3))
	player.velocity = Vector3.ZERO
	await frames(32)
	var base := ship.to_local(player.global_position)
	var props := [bench.transform,wren.transform,marker.transform,ship.get_node("Model").transform]
	var max_shift := 0.0
	var max_sway := 0.0
	var stable := true
	ship.cruise_speed = 220
	ship.travel_to(ship.find_anchor("gullrock"))
	for i in 315:
		await physics_frame
		max_sway = maxf(max_sway,absf(fx.sway))
		max_shift = maxf(max_shift,ship.to_local(player.global_position).distance_to(base))
		stable = stable and props == [bench.transform,wren.transform,marker.transform,ship.get_node("Model").transform]
	check(stable and max_shift < 0.08,"deck, crew, prop and player relative shift %.4f m" % max_shift)
	check(max_sway > 0.02 and fx.drive > 0.99 and not fx.lines[0].visible and fx.plumes.size()==2,"lift, stowed lines, twin exhausts and engines at speed")
	await frames(675)
	check(not ship.traveling and not fx.airborne,"docked after unchanged voyage duration")
	await frames(110)
	check(is_zero_approx(fx.sway) and fx.lines[0].visible and fx.drive == 0.0,"docking settled and moored")


func skies() -> void:
	var air: Node3D = get_first_node_in_group("look_air")
	var kinds := {}
	var budget := true
	var safe := true
	for day in range(1,5):
		clock.day = day
		air._build_banks()
		var first: Dictionary = air._banks[0]
		air._build_banks()
		check(first.pos == air._banks[0].pos and first.centre == air._banks[0].centre,"day %d repeats the same shapes and positions" % day)
		kinds[air.Shapes.family(day,"hearthwater")] = true
		budget = budget and air._banks.size() <= air.MAX_ROUTE_BANKS + air.SCENERY_BANKS
		for bank: Dictionary in air._banks:
			budget = budget and bank.node.multimesh.instance_count <= 16
			safe = safe and air._clear_of_islands(bank.centre,air._islands,air.ISLAND_CLEAR)
		var at: Vector3 = air._banks[0].centre
		air._update_veil(at,0.6)
		safe = safe and air.veil <= 0.33
		air._update_veil(at,3.0)
		safe = safe and air.veil < 0.08
	check(kinds.size() == 4 and air.Shapes.family(1,"greenmantle") != air.Shapes.family(1,"hearthwater"),"four skies, regional variation")
	check(budget and safe,"bank and puff budgets, island and barrier clearance, short veil")


func wait_reads(page: Control) -> void:
	for i in 300:
		await process_frame
		if page.task < 0 and page.pending.is_empty():
			return
	check(false,"photo worker finished")

func photos() -> void:
	var hud: CanvasLayer = get_first_node_in_group("hud")
	var book: Control = hud._archive_panel
	hud._toggle_archive()
	await frames(3)
	var settings := root.get_node("Settings")
	settings.using_gamepad = true
	var page: Control = book._photos
	book._album_button.pressed.emit()
	await wait_reads(page)
	check(page.visible and not book._spread.visible,"notebook opens local photo page")
	page.files.clear()
	page.display(0,false)
	check(page.grid.get_child(0) is Label and root.gui_get_focus_owner()==page.back,"empty album has a way back")
	var base := "user://photo_test_%d_" % Time.get_ticks_usec()
	var path := base + "good.png"
	var img := Image.create_empty(900,600,false,Image.FORMAT_RGBA8)
	img.fill(Color.ORANGE)
	img.save_png(path)
	var original := FileAccess.get_sha256(path)
	var broken := FileAccess.open(base+"bad.png",FileAccess.WRITE)
	broken.store_string("corrupt".repeat(12))
	broken.close()
	for i in 73:
		page.files.append(path)
	page.files[1] = base+"bad.png"
	page.files[2] = base+"deleted.png"
	page.display(0,false)
	await wait_reads(page)
	var grid: GridContainer = page.grid
	check(grid.get_child_count()==6 and grid.get_child(0).get_node("Print").texture.get_width()==448,"many files, only six reduced previews")
	check(grid.get_child(1).text == "Photo unavailable" and grid.get_child(2).text == "Photo unavailable","damaged and deleted photos tolerated")
	var turn := InputEventAction.new()
	turn.action = "tab_next"
	turn.pressed = true
	for i in 12:
		book._input(turn)
	await wait_reads(page)
	check(page.index==72 and grid.get_child_count()==1 and root.gui_get_focus_owner()==grid.get_child(0),"controller pages quickly to last print")
	grid.get_child(0).pressed.emit()
	await wait_reads(page)
	check(page.large and grid.get_child(0).get_node("Print").texture.get_width()==900,"large view reads original")
	book._input(turn)
	check(page.large and page.index==0,"next wraps in large view")
	var cancel := InputEventJoypadButton.new()
	cancel.button_index = JOY_BUTTON_B
	cancel.pressed = true
	book._input(cancel)
	check(not page.large and grid.get_child_count()==6,"controller back to prints")
	book._input(cancel)
	check(book._spread.visible and not page.visible and FileAccess.get_sha256(path)==original,"back to notes, photo unchanged")
	settings.using_gamepad = false
	hud._toggle_archive()


func manual_lift() -> void:
	var flight: Node = ship.flight
	var fx: Node = ship.get_node("LaunchFeel")
	ship.get_node("HelmControl").set_process(false)
	player.global_position = ship.to_global(Vector3(0,8.1,3))
	player.velocity = Vector3.ZERO
	await frames(32)
	var base := ship.to_local(player.global_position)
	var bench: Node3D = ship.get_node("Workbench")
	var before := bench.transform
	var start := ship.global_position
	var max_shift := 0.0
	flight.take_helm(player)
	flight.set_input(1,0,0.0,1.0)
	for i in 310:
		await physics_frame
		max_shift = maxf(max_shift,ship.to_local(player.global_position).distance_to(base))
	var net := root.get_node("Net")
	var welcome: Dictionary = net._get_ship_state(true)
	fx.airborne = false
	fx.drive = 0.0
	net._set_ship_state(welcome)
	await process_frame
	await process_frame
	check(not ship.traveling and not fx.burner.playing and not fx.lines[0].visible,"hand flight welcome does not replay the burner or moorings")
	check(fx.airborne and ship.global_position.y > start.y+12.0 and fx.drive > 0.99,"hand launch climbs and engines catch up")
	check(before==bench.transform and max_shift < 0.08,"hand launch, deck-relative player shift %.4f m" % max_shift)
