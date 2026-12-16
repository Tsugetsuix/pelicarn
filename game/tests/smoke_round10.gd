extends SceneTree
# Round 10 playtest fixes (Gemini, `playtests/round10_gemini-4-hydrogen.md`):
# slow healing is explained and never stalls for good (B1), the dock hint
# goes away (B2), a click on a workshop card orders or says why (B3), the
# binoculars marker isn't "!" (B4).
#   godot --headless --path game --script res://tests/smoke_round10.gd
var scene; var player; var ship
var failures := 0
var notes: Array = []

func _initialize():
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://round10_test_%d.json" % OS.get_process_id()
	root.get_node("Wildlife").enabled = false
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player")
	run.call_deferred()

func frames(n):
	for i in n: await process_frame

func check(ok, label):
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1

func _noted(text, _a = null, _b = null):
	notes.append(str(text))

func run():
	await frames(12)
	ship = get_first_node_in_group("ship")
	var ev = root.get_node("Events")
	ev.message.connect(_noted)
	var archive = root.get_node("Archive")
	var pen_a = ship.get_node("EnclosureA")
	var c
	for n in get_nodes_in_group("creature"):
		if n.species_id == "puffin":
			c = n
	c.brain.settle()
	c.state = 1
	c.registered = true
	c.enclosure = pen_a
	c.recovery = 10.0
	c.global_position = pen_a.global_position + Vector3(0, 0.3, 0)
	var sid: String = c.species_id
	var SDB = load("res://scripts/data/species_db.gd")
	# Food right, nothing else.
	for need_id in SDB.need_ids(sid):
		var nd: Dictionary = SDB.need(sid, need_id)
		if nd.setting != "food":
			var other := "none"
			for v in pen_a.OPTIONS.get(nd.setting, []):
				if v != nd.value:
					other = v
					break
			pen_a.set_option(nd.setting, other, true)
	# Forget everything but food.
	var s: Dictionary = archive._species(sid)
	s.notes.clear()
	s.entries = s.entries.filter(func(n): return SDB.need(sid, n).setting == "food")
	await frames(3)
	check(c.pen_wrong_count() > 0, "pen has wrong settings (%d)" % c.pen_wrong_count())
	var MR = load("res://scripts/world/morning_report.gd")
	var lines: Array = MR.lines(self)
	var slow := false
	for l in lines:
		if "healing slowly" in str(l[1]):
			slow = true
	check(slow, "the morning note says it heals slowly: %s" % str(lines))
	var unknown_before: int = archive.unknown_needs(sid).size()
	for night in 3:
		c.fed_today = true
		c.ate_right_food = true
		c._check_slow_healing(c.needs_met())
	check(archive.unknown_needs(sid).size() == unknown_before - 1, "after 3 slow nights one need is noted (%d -> %d)" % [unknown_before, archive.unknown_needs(sid).size()])
	check(c.slow_nights == 0, "and the count starts again")
	var said := false
	for t in notes:
		if "Wren found an old field note" in t:
			said = true
	check(said, "Wren says so")
	var goals = load("res://scripts/world/goals.gd")
	c.fed_today = true
	c.ate_right_food = true
	var g: Array = goals._goal_for(c, archive, ship, "puffin_isle")
	check("enclosure" in str(g[1]) or "heals slowly" in str(g[1]), "the goal now points at the pen or explains: %s" % g[1])
	# Saved.
	c.slow_nights = 2
	var saves = root.get_node("SaveGame")
	saves.save()
	c.slow_nights = 0
	saves.load_into(scene)
	await frames(6)
	var c2
	for n in get_nodes_in_group("creature"):
		if n.species_id == "puffin":
			c2 = n
	check(c2 != null and c2.slow_nights == 2, "slow nights are saved")

	# B4: the binoculars marker.
	var Pr = root.get_node("Progress")
	Pr.supplies = 50
	Pr.reputation = 10
	if not Pr.is_built("binoculars"):
		Pr.built.append("binoculars")
	var wild = c2
	wild.state = 0
	wild.registered = false
	wild.enclosure = null
	wild.carrier = null
	if wild:
		wild._update_beacon()
		var b = wild.get_node_or_null("Beacon")
		check(b != null and b.text != "!", "the hurt-animal marker isn't the startled '!' (%s)" % (b.text if b else "none"))

	# B3: a click on a workshop card.
	var hud = get_first_node_in_group("hud")
	Pr.supplies = 50
	Pr.reputation = 10
	hud._open_workshop()
	await frames(3)
	var btn: Button = null
	for n in hud._workshop_list.find_children("*", "Button", true, false):
		if n.has_meta("upgrade") and not n.disabled:
			btn = n
			break
	check(btn != null, "a ready card has its order button")
	if btn:
		var id: String = btn.get_meta("upgrade")
		var card: Control = btn.get_parent().get_parent()
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		card.gui_input.emit(click)
		await frames(2)
		check(Pr.is_built(id) or Pr.is_ordered(id), "clicking the card (not the button) orders %s" % id)

	# B2: the dock hint goes when it stops being true.
	var helm = ship.get_node("HelmControl")
	var obj = hud.get("objective")
	helm._dock_hint = "Close enough to dock at Nowhere: {interact}"
	obj.show_hint(helm._dock_hint, false, 6.0)
	check(obj._hint_value == helm._dock_hint, "dock hint showing")
	helm._exit()
	check(obj._hint_value == "" and helm._dock_hint == "", "leaving the helm takes the dock hint down")

	print("TOTAL FAILURES: %d" % failures)
	quit(1 if failures else 0)
