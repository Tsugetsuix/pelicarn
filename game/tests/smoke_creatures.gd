extends SceneTree
# Loose creatures: behaviour families, noticing, fleeing, crouching, grabbing,
# tossing food, wriggly carrying and shell creatures. Run from game/:
#   godot --headless --path . --script res://tests/smoke_creatures.gd
# Prints PASS/FAIL lines and "FAILURES N".
var scene; var player; var ship
var Ev; var Clock; var Prog
var failures := 0
var msgs: Array = []

func check(ok: bool, what: String) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		failures += 1

func _initialize():
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://creatures_test_%d.json" % OS.get_process_id()
	# This test needs the island to itself (no wild populations).
	root.get_node("Wildlife").enabled = false
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn")
	Ev = root.get_node("Events"); Clock = root.get_node("GameClock"); Prog = root.get_node("Progress")
	Ev.message.connect(func(t):
		msgs.append(t)
		print("  [msg] ", t))
	run.call_deferred()

func physics(n: int):
	for i in n:
		await physics_frame

func seconds(s: float):
	await physics(int(s * 60.0))

func press(a: String):
	# Input events are handled on idle frames: under load several physics
	# frames can pass in one, so wait for idle frames too (the press would be
	# released before anyone saw it).
	var e := InputEventAction.new(); e.action = a; e.pressed = true
	Input.parse_input_event(e)
	await process_frame
	await process_frame
	await physics(2)
	var e2 := InputEventAction.new(); e2.action = a; e2.pressed = false
	Input.parse_input_event(e2)
	await process_frame
	await process_frame
	await physics(2)

func release_all():
	for a in ["move_forward", "sprint", "crouch", "jump"]:
		Input.action_release(a)

func place(pos: Vector3, face: Vector3 = Vector3.ZERO):
	player.global_position = pos
	player.velocity = Vector3.ZERO
	if face != Vector3.ZERO:
		aim(face)
	await physics(3)

## Points camera and body at a point (so "forward" walks there).
func aim(at: Vector3):
	var d: Vector3 = at - player.global_position
	d.y = 0.0
	var yaw := atan2(-d.x, -d.z)
	player.camera_pivot.global_rotation.y = yaw
	player.get_node("Visual").global_rotation = Vector3(0, yaw, 0)

func flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func creature(species: String):
	for c in get_nodes_in_group("creature"):
		if c.species_id == species:
			return c
	return null

## Spawns a creature of a species on the ground at (x, z).
func spawn(species: String, x: float, z: float):
	var c = load("res://scenes/props/injured_%s.tscn" % species).instantiate()
	c.position = Vector3(x, ground_y(x, z), z)
	scene.add_child(c)
	# Catching only: no injury case (after its own deferred pick; smoke_injuries.gd covers cases).
	c.set_deferred("injury", "")
	# Family behaviour only: no personality on top (natures have their own test).
	c.nature = ""
	return c

func ground_y(x: float, z: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 40, z), Vector3(x, -10, z))
	var excl: Array[RID] = []
	for n in get_nodes_in_group("creature"):
		excl.append(n.get_rid())
	excl.append(player.get_rid())
	q.exclude = excl
	var hit = scene.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else 0.0

## A fresh, unbothered creature (no alarm, no calm bonus).
func reset(c):
	c.injury = ""  # catching only (smoke_injuries.gd covers injury cases)
	c.brain.alert = 0.0
	c.brain.calm_timer = 0.0
	c.brain.stamina = float(c.brain.p.stamina)
	c.brain._set_state(c.brain.S.IDLE)
	c.brain._timer = 1.0

func run():
	await physics(10)
	# This test checks family behaviour: no personalities on top (natures have
	# their own test, smoke_natures.gd).
	for c in get_nodes_in_group("creature"):
		c.nature = ""
	Clock.time_of_day = 10.0
	# This test is about catching: no injury cases, so E picks up straight
	# away and nobody is pinned (tests/smoke_injuries.gd covers the cases).
	for n in get_nodes_in_group("creature"):
		n.injury = ""
	var S = load("res://scripts/creatures/creature_brain.gd").S

	print("1. families")
	var DB = load("res://scripts/data/species_db.gd")
	var Fam = load("res://scripts/data/creature_families.gd")
	var ids: Array = DB.all_ids()
	var missing: Array = Fam.unmapped(ids)
	check(ids.size() >= 56 and missing.is_empty(), "all %d species map to a family (unmapped: %s)" % [ids.size(), missing])
	var used := {}
	for id in ids:
		used[Fam.family_of(id)] = true
		if not Fam.FAMILIES.has(Fam.family_of(id)):
			check(false, "%s's family '%s' exists" % [id, Fam.family_of(id)])
	check(used.size() == 8, "all eight families are used (%s)" % [used.keys()])
	for fam in Fam.FAMILIES:
		var p: Dictionary = Fam.FAMILIES[fam]
		check(float(p.flee_speed) < player.sprint_speed and float(p.home_radius) >= 8.0 and float(p.home_radius) <= 20.0,
			"%s: slower than a sprinting player, home radius %.0f m" % [fam, p.home_radius])
	for id in Fam.LEGENDARY_TRICK:
		check(Fam.family_of(id) == "legendary", "legendary trick for a legendary (%s)" % id)

	print("2. a wild puffin wanders, but stays home")
	var c = creature("puffin")
	# The tutorial puffin lives up on the grassy slope now; this test runs on the beach.
	c.global_position = Vector3(-16.5, 1.5, 22.0)
	c.found_position = c.global_position
	check(c != null and c.is_loose(), "the puffin is loose (no basket)")
	check(not c.get_node("Basket").visible, "its basket is hidden while it runs free")
	await place(ship.to_global(Vector3(-3.5, 8.3, 2.0)))
	reset(c)
	var home: Vector3 = c.found_position
	var radius: float = c.brain.p.home_radius
	var far := 0.0
	var walked := 0.0
	var last: Vector3 = c.global_position
	var saw_walk := false
	var upright := true
	Engine.time_scale = 4.0
	for i in 60 * 20:
		await physics_frame
		far = maxf(far, flat_dist(c.global_position, home))
		walked += flat_dist(c.global_position, last)
		last = c.global_position
		if c.anim and c.anim.current_animation == "walk":
			saw_walk = true
		if absf(c.global_rotation.x) > 0.01 or absf(c.global_rotation.z) > 0.01:
			upright = false
	Engine.time_scale = 1.0
	print("   walked %.1f m, furthest %.1f m from home (radius %.0f)" % [walked, far, radius])
	check(walked > 3.0, "it wanders about (%.1f m)" % walked)
	check(far <= radius + 0.5, "it stays within its home radius (%.1f <= %.0f m)" % [far, radius])
	check(saw_walk, "it plays its walk animation while moving")
	check(upright, "it stays upright")
	check(absf(c.global_position.y - ground_y(c.global_position.x, c.global_position.z)) < 0.3, "it stands on the ground")

	print("3. sprinting is loud")
	reset(c)
	c.brain._timer = 30.0  # stand still for the test
	var start: Vector3 = c.global_position
	var away: Vector3 = (Vector3(-4, 0, 26) - start)
	away.y = 0.0
	away = away.normalized()
	await place(start + away * 11.0 + Vector3.UP * 0.5, start)
	Input.action_press("sprint")
	Input.action_press("move_forward")
	var fled := false
	var noticed := false
	for i in 120:
		aim(c.global_position)
		await physics_frame
		if i % 10 == 0:
			print("   dist %.1f speed %.1f alert %.2f %s noise %.2f" % [flat_dist(player.global_position, c.global_position), Vector2(player.velocity.x, player.velocity.z).length(), c.brain.alert, c.brain.state_name(), c.brain.noise_of(player)])
		if c.brain.state == S.ALERT or c.brain.alert >= 0.35:
			noticed = true
		if c.brain.state == S.FLEE:
			fled = true
		if fled or flat_dist(player.global_position, c.global_position) < 2.5:
			break
	release_all()
	check(noticed, "it notices a sprinting player")
	check(fled, "and flees (state %s)" % c.brain.state_name())
	await seconds(1.2)
	check(flat_dist(c.global_position, start) > 1.0, "it moved away (%.1f m)" % flat_dist(c.global_position, start))
	check(c.get_node("NoticeBubble").visible, "a '!' or '?' bubble shows (%s)" % c.get_node("NoticeBubble").text)

	print("4. crouching gets close")
	await place(c.global_position + away * 40.0)  # far away to calm down
	reset(c)
	await seconds(0.5)
	reset(c)
	var at: Vector3 = c.global_position
	await place(at + away * 7.0 + Vector3.UP * 0.5, at)
	Input.action_press("crouch")
	await physics(2)
	Input.action_press("move_forward")
	var crouch_fled := false
	var max_alert := 0.0
	for i in 60 * 8:
		aim(c.global_position)
		await physics_frame
		if c.brain.state == S.FLEE or c.brain.state == S.ALERT:
			crouch_fled = true
		max_alert = maxf(max_alert, c.brain.alert)
		if flat_dist(player.global_position, c.global_position) < 1.6:
			break
	Input.action_release("move_forward")
	await physics(4)
	check(player.crouching, "the player is crouching")
	check(player.get_node("Visual").scale.y < 0.9, "crouching makes the body shorter")
	var close := flat_dist(player.global_position, c.global_position)
	check(close < 2.0, "crept up to %.1f m" % close)
	check(not crouch_fled, "it didn't notice or flee (highest alarm %.2f)" % max_alert)
	check(c.brain.can_be_caught(player), "now it can be picked up")
	aim(c.global_position)
	await physics(2)
	await press("interact")
	check(player.carried == c, "scooped up the puffin while crouching")
	check(c.get_node("Basket").visible, "it sits in its basket in your arms")
	check(c.wriggle < 0.4, "a calm catch barely wriggles (%.2f)" % c.wriggle)
	release_all()
	# Put it down again.
	await press("interact")
	check(player.carried == null, "put it back down")
	await physics(4)

	print("5. a grab at a scared creature fails")
	reset(c)
	await place(c.global_position + away * 1.4 + Vector3.UP * 0.3, c.global_position)
	c.brain.alert = 0.9
	c.brain._set_state(S.ALERT)
	var before: Vector3 = c.global_position
	msgs.clear()
	await press("interact")
	check(player.carried == null, "it slips away instead of being picked up")
	check(c.brain.state == S.FLEE and c.brain._dash_t > 0.0, "it dashes off (%s)" % c.brain.state_name())
	check(msgs.any(func(m): return "puffin" in m and "crouch" in m.to_lower()), "a funny message with a tip shows")
	await seconds(0.8)
	check(flat_dist(c.global_position, before) > 0.8, "it got away %.1f m" % flat_dist(c.global_position, before))

	print("6. food lures a runner")
	Prog.built.append("carry_crate")
	Clock.time_of_day = 9.0  # fox cubs nap at noon
	var fox = spawn("fox_cub", -4.0, 30.0)
	await physics(3)
	check(fox.brain.family() == "runner", "the fox cub is a runner")
	await place(Vector3(-4.0, ground_y(-4.0, 37.5) + 0.3, 37.5), fox.global_position)
	await physics(3)
	check(not fox.brain.can_be_caught(player) or fox.brain.alert < 0.35, "(the fox starts relaxed: %s)" % fox.brain.state_name())
	await press("toss")
	var treats := get_nodes_in_group("treat")
	check(treats.size() == 1, "F tosses a treat")
	await press("toss")
	check(get_nodes_in_group("treat").size() == 1, "tossing has a short cooldown")
	var ate := false
	var sought := false
	for i in 60 * 12:
		await physics_frame
		if fox.brain.state == S.SEEK_FOOD:
			sought = true
		if fox.brain.state == S.EAT:
			ate = true
			break
	check(sought, "the fox comes for the treat")
	check(ate, "and eats it (%s)" % fox.brain.state_name())
	check(fox.brain.can_be_caught(player), "an eating creature can be picked up")
	await place(fox.global_position + Vector3(0, 0.3, 1.4), fox.global_position)
	await press("interact")
	check(player.carried == fox, "picked up the fox cub while it eats")
	check(fox.wriggle == 0.0, "medium creatures sit still in the carry crate")
	await press("interact")
	await physics(4)

	print("7. a scared creature slips out")
	Prog.built.erase("carry_crate")
	Clock.time_of_day = 10.0
	reset(c)
	await place(c.global_position + away * 1.4 + Vector3.UP * 0.3, c.global_position)
	c.brain._set_state(S.TIRED)
	c.brain._timer = 5.0
	await press("interact")
	check(player.carried == c, "picked up the worn-out puffin")
	check(c.wriggle >= 0.4, "a scared catch wriggles (%.2f)" % c.wriggle)
	await physics(30)
	var wobbles := absf(c.body_visual.rotation.x) + absf(c.body_visual.rotation.y) + absf(c.body_visual.rotation.z) > 0.01
	check(wobbles, "it visibly wobbles in your arms")
	# Sprint-jump across the open beach.
	await place(Vector3(-6.0, ground_y(-6.0, 28.0) + 0.2, 28.0), Vector3(4.0, 1.5, 28.0))
	Input.action_press("sprint")
	Input.action_press("move_forward")
	await seconds(0.6)
	await press("jump")
	var slip_gap := -1.0
	for i in 40:
		if player.carried == null and slip_gap < 0.0:
			slip_gap = flat_dist(c.global_position, player.global_position)
		await physics_frame
	release_all()
	check(player.carried == null, "sprint-jumping makes it slip out")
	check(c.is_loose() and c.brain.state in [S.FLEE, S.HIDE, S.ALERT], "it's loose again and running (%s)" % c.brain.state_name())
	check(c.global_position.y > 0.05 and slip_gap >= 0.0 and slip_gap < 3.0, "it landed near you on the ground (%.1f m)" % slip_gap)
	check(msgs.any(func(m): return "Calm creatures" in m), "a funny 'slips away' message shows")

	print("8. shell creatures just get picked up")
	var crab = spawn("hermit_crab", 0.0, 34.0)
	await physics(3)
	await place(crab.global_position + Vector3(0, 0.3, 1.3), crab.global_position)
	crab.brain.alert = 1.4
	await physics(3)
	check(crab.brain.state == S.HIDE, "the crab hides in its shell (%s)" % crab.brain.state_name())
	msgs.clear()
	await press("interact")
	check(player.carried == crab, "picked it up right away")
	check(msgs.any(func(m): return "pinch" in m), "with a pinch joke")
	await press("interact")

	print("9. legendary creatures need the satchel and a clue")
	var legend = spawn("hollowhorn", 4.0, 20.0)
	await physics(3)
	check(not legend.brain.can_be_caught(player), "a legendary can't be caught without the satchel and its clue")
	check("satchel" in legend.brain.hint(), "its goal hint mentions the satchel")
	Prog.built.append("lure_satchel")
	root.get_node("Archive").add_note("hollowhorn", SpeciesDBNeed.first_need(DB, "hollowhorn"))
	check(legend.brain.lure_unlocked(), "with both, food can lure it")

	print("10. the goal line explains how to catch")
	reset(c)
	await place(c.global_position + away * 6.0 + Vector3.UP * 0.3)
	var goal: String = load("res://scripts/world/goals.gd").current(self)
	print("   goal: ", goal)
	check("crouch" in goal.to_lower() or "puffin" in goal.to_lower(), "goal mentions how to catch it")

	print("11. every family copes with a sprinting crowd-pleaser")
	Prog.built.append("carry_crate")
	var crowd: Array = []
	var spots := {"burrower": "hedgehog", "runner": "roe_fawn", "swimmer": "otter", "climber": "red_squirrel",
		"shell": "desert_tortoise", "night": "tawny_owl", "hopper": "kittiwake"}
	var k := 0
	for fam in spots:
		crowd.append(spawn(spots[fam], -10.0 + k * 3.0, 33.0 + (k % 2) * 3.0))
		k += 1
	await physics(3)
	Engine.time_scale = 3.0
	Input.action_press("sprint")
	Input.action_press("move_forward")
	var states := {}
	for i in 60 * 15:
		var ang := float(i) / 60.0 * 0.9
		aim(Vector3(-1.0 + cos(ang) * 9.0, 1.5, 34.0 + sin(ang) * 6.0))
		await physics_frame
		for cc in crowd:
			states[cc.brain.state_name()] = true
	release_all()
	Engine.time_scale = 1.0
	print("   states seen: ", states.keys())
	for cc in crowd:
		var swims: bool = cc.brain.style() == "swim"
		var gy := ground_y(cc.global_position.x, cc.global_position.z)
		var ok_y: bool = (absf(cc.global_position.y - gy) < 0.35) or (swims and cc.global_position.y > -0.5)
		check(ok_y and flat_dist(cc.global_position, cc.found_position) <= float(cc.brain.p.home_radius) + 1.0,
			"%s (%s) stays on its feet near home (%s, %.1f m from home)" % [cc.species_id, cc.brain.family(), cc.global_position, flat_dist(cc.global_position, cc.found_position)])
	check(states.has("FLEE") and (states.has("TIRED") or states.has("CORNERED")), "creatures flee, and tire or get cornered, under a sprinting chase")

	print("FAILURES ", failures)
	quit(1 if failures > 0 else 0)


class SpeciesDBNeed:
	static func first_need(db, id: String) -> String:
		var ids: Array = db.need_ids(id)
		return str(ids[0]) if not ids.is_empty() else "food"
