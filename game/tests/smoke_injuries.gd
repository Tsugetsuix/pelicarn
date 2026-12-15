extends SceneTree
# Injury cases (scripts/data/injury_db.gd): every hurt animal has a case that
# decides a first-aid game in the field (field_aid.gd / field_aid_ui.gd) and
# its treatment table game. Checks the data, plays every field game well and
# clumsily, the new "wash" table game, and the whole thing in the world for
# every case (cue on the animal, pinned animals, E starts the first aid, it
# lands in your hands, the table plays the case's game, save and load).
# Run from the game folder:
#   godot --headless --path . --script res://tests/smoke_injuries.gd
# Prints PASS/FAIL lines and "FAILURES N".
var scene; var player; var ship
var Ev; var Clock; var Saves
var failures := 0
var IDB; var FieldUI; var TreatUI
var world_spot := Vector3.ZERO

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func _initialize():
	Saves = root.get_node("SaveGame")
	Saves.save_path = "user://injuries_test_%d.json" % OS.get_process_id()
	if Saves.has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Saves.save_path))
	root.get_node("Wildlife").enabled = false
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn")
	Ev = root.get_node("Events"); Clock = root.get_node("GameClock")
	Ev.message.connect(func(t): print("  [msg] ", t))
	IDB = load("res://scripts/data/injury_db.gd")
	FieldUI = load("res://scripts/care/field_aid_ui.gd")
	TreatUI = load("res://scripts/care/treatment_ui.gd")
	run.call_deferred()

func frames(n):
	for i in n: await process_frame

func press(a):
	var e := InputEventAction.new(); e.action = a; e.pressed = true
	Input.parse_input_event(e)
	await frames(2)
	var e2 := InputEventAction.new(); e2.action = a; e2.pressed = false
	Input.parse_input_event(e2)
	await frames(2)

func goto(pos: Vector3, face_y: float = 0.0):
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.get_node("Visual").global_rotation = Vector3(0, face_y, 0)
	await frames(6)

func run():
	await frames(10)
	Clock.skip_to_hour(10.0)
	await frames(2)
	check_data()
	await check_field_games()
	await check_wash()
	await check_in_world()
	await check_closeup()
	print("FAILURES ", failures)
	quit(1 if failures > 0 else 0)


# --- 1. Data ----------------------------------------------------------------------------

func check_data():
	print("1. data")
	var DB = load("res://scripts/data/species_db.gd")
	var Table = load("res://scripts/care/treatment_table.gd")
	var no_case: Array = []
	for id in DB.all_ids():
		if IDB.cases_for(id).is_empty():
			no_case.append(id)
	check(no_case.is_empty(), "every species has a case that fits it (none: %s)" % [no_case])
	var games := {}
	for id in IDB.all_ids():
		var c: Dictionary = IDB.get_case(id)
		games[c.field] = true
		check(c.field in FieldUI.FIELD_TITLES, "%s: field game '%s' exists" % [id, c.field])
		check(c.table in Table.GAMES and c.check_up in Table.GAMES, "%s: table games %s / %s exist" % [id, c.table, c.check_up])
		check(str(c.verb).contains("%s") and str(c.done).contains("%s"), "%s: prompt and message name the animal" % id)
	check(games.size() == 6, "six field games in use (%s)" % [games.keys()])
	check(IDB.pick("puffin", 1234) == IDB.pick("puffin", 1234), "same seed, same case")
	var seen := {}
	for s in 40:
		seen[IDB.pick("puffin", s)] = true
	check(seen.size() >= 3, "puffins get different cases (%s)" % [seen.keys()])
	check(IDB.pick("puffin", 5, true) == "hurt_wing", "the first puffin always has a hurt wing")
	for s in 20:
		var hedgehog_case: String = IDB.pick("hedgehog", s)
		if hedgehog_case == "hurt_wing" or hedgehog_case == "tangled":
			check(false, "a hedgehog never gets '%s'" % hedgehog_case)
	check(IDB.table_game("oiled", "intake", "puffin") == "wash", "oiled -> wash at the table")
	check(IDB.table_game("", "intake", "puffin") in Table.GAMES, "old patients without a case still get a game")
	check(IDB.brain_mods("tangled", false).get("pinned", false) and not IDB.brain_mods("tangled", true).has("pinned"),
		"tangled is pinned until freed")


# --- 2. Field games ------------------------------------------------------------------------

## A field game on its own (no world needed): returns the UI.
func make_ui(game: String):
	var u = FieldUI.new()
	u.game = game
	u.creature_name = "puffin"
	root.add_child(u)
	u.start_now()
	return u

## Plays `game` the way a careful player would, in small time steps.
func play_well(u) -> void:
	var guard := 0
	while not u._complete() and u._t < u._duration() and guard < 2000:
		guard += 1
		match u.game:
			"untangle":
				u.press_dir(u._end_dir)
				u.step(0.3)
			"splint":
				u.set_hold(0 if u._flinch_t > 0.0 or u._tense_t > 0.0 else 1)
				u.step(0.05)
			"soothe":
				u.set_hold(1 if u._inhaling() else 0)
				u.step(0.05)
			"towel":
				if absf(u._sway_x()) < 0.15 and u._towel_cool <= 0.0:
					u.press_e()
				u.step(0.02)
			"warm":
				u.rub(0 if u._last_side != 0 else 1)
				u.step(0.25)
			"lever":
				if u._lever_y() > 0.95 and u._lever_cool <= 0.0:
					u.press_e()
				u.step(0.02)

## Plays it badly: wrong keys, holding through flinches, bad timing, too fast.
func play_clumsy(u) -> void:
	var guard := 0
	while u._t < u._duration() and not u._complete() and guard < 2000:
		guard += 1
		match u.game:
			"untangle":
				u.press_dir((u._end_dir + 1) % 4)
				u.press_dir(u._end_dir)
				u.step(0.4)
			"splint":
				u.set_hold(1)
				u.step(0.05)
			"soothe":
				u.set_hold(0 if u._inhaling() else 1)
				u.step(0.05)
			"towel":
				if absf(u._sway_x()) > 0.8 and u._towel_cool <= 0.0:
					u.press_e()
				u.step(0.02)
			"warm":
				u.rub(0 if u._last_side != 0 else 1)
				u.step(0.05)
			"lever":
				if u._lever_y() < 0.3 and u._lever_cool <= 0.0:
					u.press_e()
				u.step(0.02)

func finish(u) -> float:
	var got := [-1.0]
	u.finished.connect(func(s): got[0] = s)
	u._process(0.0)  # ends it when complete or out of time
	if got[0] < 0.0:
		u.simulate(u.score())
	return got[0]

func check_field_games():
	print("2. field games")
	for game in FieldUI.FIELD_TITLES:
		var u = make_ui(game)
		await frames(1)
		check(root.get_node("Events").ui_open, "%s: opens and blocks this player's controls" % game)
		play_well(u)
		var completed: bool = u._complete()
		var good := finish(u)
		check(completed and good >= 0.7, "%s: careful play finishes with a good score (%.2f)" % [game, good])
		await frames(2)
		check(not root.get_node("Events").ui_open, "%s: closes again" % game)
		var v = make_ui(game)
		await frames(1)
		play_clumsy(v)
		var bad := finish(v)
		check(bad >= 0.0 and bad < good, "%s: clumsy play still finishes, with a lower score (%.2f < %.2f)" % [game, bad, good])
		await frames(2)
		# Waiting: the clock doesn't start until the first input.
		var w = FieldUI.new()
		w.game = game
		root.add_child(w)
		await frames(3)
		check(not w._started and w._t == 0.0, "%s: the clock waits for the first input" % game)
		w.simulate(0.5)
		await frames(1)
	await check_fair_games()


## Splint by the rule like a person (let go 0.25 s after the tell shows).
func play_splint_human(u, reaction: float) -> void:
	var guard := 0
	var seen := -1.0
	while not u._complete() and u._t < u._duration() and guard < 2000:
		guard += 1
		var warned: bool = u._tense_t > 0.0 or u._flinch_t > 0.0
		if warned and seen < 0.0:
			seen = u._t
		elif not warned:
			seen = -1.0
		u.set_hold(0 if warned and u._t - seen >= reaction else (1 if not warned else u._hold_override))
		u.step(0.05)

## A key press as the game sees it.
func key_event(action: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	return e

## Round 3 playtest (B1, B2): following the rule beats holding or mashing,
## and the first press only starts the clock.
func check_fair_games():
	print("2b. fair games: the rule wins, the first press only starts")
	var holds: Array = []
	var rules: Array = []
	for i in 6:
		var h = make_ui("splint")
		await frames(1)
		var guard := 0
		while not h._complete() and h._t < h._duration() and guard < 2000:
			guard += 1
			h.set_hold(1)
			h.step(0.05)
		holds.append(finish(h))
		await frames(1)
		var r = make_ui("splint")
		await frames(1)
		play_splint_human(r, 0.25)
		rules.append(finish(r))
		await frames(1)
	var hold_avg: float = holds.reduce(func(a, b): return a + b, 0.0) / holds.size()
	var rule_avg: float = rules.reduce(func(a, b): return a + b, 0.0) / rules.size()
	check(hold_avg <= 0.6, "splint: holding E throughout scores poorly (%.2f)" % hold_avg)
	check(rule_avg >= 0.9 and rule_avg > hold_avg + 0.3,
		"splint: letting go 0.25 s after it tenses scores clearly best (%.2f vs %.2f)" % [rule_avg, hold_avg])
	# The first press starts the clock and is not a move.
	for game in ["towel", "lever"]:
		var f = FieldUI.new()
		f.game = game
		f.creature_name = "puffin"
		root.add_child(f)
		await frames(1)
		f._input(key_event("interact"))
		check(f._started and f._misses == 0 and f._folds == 0 and f._heaves.is_empty(),
			"%s: the first E only starts the clock (misses %d, folds %d, heaves %d)" % [game, f._misses, f._folds, f._heaves.size()])
		f.simulate(0.5)
		await frames(1)
	var m = TreatUI.new()
	m.game = "medicine"
	root.add_child(m)
	await frames(1)
	m._input(key_event("interact"))
	check(m._started and m._doses.is_empty(), "medicine: the first E only starts the clock")
	m.simulate(0.5)
	await frames(1)
	# Mashing E (every 0.1 s) scores worse than waiting for the moment.
	for game in ["towel", "lever"]:
		var mash = make_ui(game)
		await frames(1)
		var guard := 0
		while not mash._complete() and mash._t < mash._duration() and guard < 2000:
			guard += 1
			mash.press_e()
			mash.step(0.1)
		var mashed := finish(mash)
		await frames(1)
		var good = make_ui(game)
		await frames(1)
		play_well(good)
		var timed := finish(good)
		await frames(1)
		check(mashed < timed - 0.2, "%s: mashing E scores worse than timing it (%.2f < %.2f)" % [game, mashed, timed])
	var mm = TreatUI.new()
	mm.game = "medicine"
	root.add_child(mm)
	await frames(1)
	mm._started = true
	var g2 := 0
	while not mm._complete() and g2 < 200:
		g2 += 1
		mm.give_dose()
		mm._t += 0.1
		mm._cool = maxf(0.0, mm._cool - 0.1)
	var med_mash: float = mm.score()
	mm.simulate(0.5)
	await frames(1)
	var mw = TreatUI.new()
	mw.game = "medicine"
	root.add_child(mw)
	await frames(1)
	mw._started = true
	g2 = 0
	while not mw._complete() and g2 < 2000:
		g2 += 1
		var cyc: float = fmod(mw._t, mw.BREATH) / mw.BREATH
		if absf(cyc - 0.75) < 0.02 and mw._cool <= 0.0:
			mw.give_dose()
		mw._t += 0.02
		mw._cool = maxf(0.0, mw._cool - 0.02)
	var med_good: float = mw.score()
	mw.simulate(0.5)
	await frames(1)
	check(med_mash < med_good - 0.2, "medicine: mashing scores worse than timing (%.2f < %.2f)" % [med_mash, med_good])


# --- 3. Wash at the table --------------------------------------------------------------------

func check_wash():
	print("3. the wash game (table)")
	var u = TreatUI.new()
	u.game = "wash"
	root.add_child(u)
	await frames(1)
	u._started = true
	var guard := 0
	while not u._complete() and guard < 200:
		guard += 1
		u.scrub(u._spot_dir)
		u._t += 0.2
	check(u._complete() and u.score() > 0.9, "scrubbing the dirty spots gently cleans it (%.2f)" % u.score())
	u.simulate(u.score())
	var v = TreatUI.new()
	v.game = "wash"
	root.add_child(v)
	await frames(1)
	v._started = true
	v.scrub((v._spot_dir + 1) % 4)
	check(v._spots_done == 0 and v._spot_dirt == 1.0, "scrubbing the wrong spot does nothing")
	v.scrub(v._spot_dir)
	v.scrub(v._spot_dir)
	check(v._rough == 1, "scrubbing too fast is too rough")
	v.simulate(0.2)
	await frames(2)


# --- 4. In the world, every case -----------------------------------------------------------------

func spawn(species: String, at: Vector3):
	var c = load("res://scenes/props/injured_%s.tscn" % species).instantiate()
	scene.add_child(c)
	c.global_position = at
	c.found_position = at
	return c

func check_in_world():
	print("4. in the world")
	var start = null
	for n in get_nodes_in_group("creature"):
		if n.species_id == "puffin":
			start = n
	# Out of the way: this part brings its own patients.
	for n in get_nodes_in_group("creature"):
		n.global_position += Vector3(0, 0, -200)
		n.found_position = n.global_position
	await frames(3)
	var spot: Vector3 = start.global_position + Vector3(0, 0, 200) if start else Vector3(0, 2, 40)
	world_spot = spot
	var table = ship.get_node_or_null("TreatTableHead")
	for id in IDB.all_ids():
		var species := "puffin" if "hopper" in IDB.get_case(id).families else "hedgehog"
		var c = spawn(species, spot)
		await frames(2)
		check(c.injury != "", "%s: a new patient gets a case by itself (%s)" % [species, c.injury])
		c.injury = id
		c.aided = false
		await frames(2)
		print("  case ", id, " on a ", species)
		var cue_kind: String = IDB.get_case(id).cue
		if cue_kind in ["loops", "smear", "thorns", "mud"]:
			check(c.body_visual.get_node_or_null("InjuryCue") != null and c.body_visual.get_node("InjuryCue").get_child_count() > 0,
				"%s: shows on the animal (%s)" % [id, cue_kind])
		if c.brain.pinned():
			c.brain.alert = 1.2
			c.brain._react()
			check(c.brain.state == c.brain.S.CORNERED and c.brain.can_be_caught(), "%s: it can't run off, it struggles on the spot" % id)
		c.brain.settle()
		await goto(c.global_position + Vector3(0, 0.3, 1.3))
		c.global_position = player.global_position + Vector3(0, -0.3, -1.2)
		await frames(3)
		check(str(player._prompt).begins_with("E: " + str(IDB.get_case(id).verb).split(" ")[0]), "%s: prompt '%s'" % [id, player._prompt])
		await press("interact")
		var ui = c.field_aid.open_ui()
		check(c.in_aid and ui != null and ui.game == IDB.get_case(id).field, "%s: E starts the %s first aid" % [id, IDB.get_case(id).field])
		check(player.carried == null and not c.is_loose(), "%s: it holds still and isn't carried yet" % id)
		await press("interact")  # E again (the UI has the keys) changes nothing
		check(c.in_aid and player.carried == null, "%s: still in first aid" % id)
		if ui:
			ui.simulate(0.2 if id == "oiled" else 0.9)
		await frames(3)
		check(c.aided and not c.in_aid and player.carried == c, "%s: done, it's in your hands" % id)
		if id == "oiled":
			check(c.wriggle > 0.35, "a clumsy first aid leaves it wriggly (%.2f)" % c.wriggle)
		else:
			check(c.wriggle < 0.15, "a gentle first aid leaves it calm (%.2f)" % c.wriggle)
		check(not c.brain.pinned(), "%s: free to move once helped" % id)
		if IDB.get_case(id).cue_until == "aid":
			await frames(2)
			check(c.body_visual.get_node_or_null("InjuryCue") == null or c.body_visual.get_node("InjuryCue").is_queued_for_deletion(),
				"%s: the line or mud is gone after the first aid" % id)
		# The treatment table plays the case's game.
		if table:
			table.start(player, c, "intake")
			await frames(3)
			var tui = table.open_ui()
			check(tui != null and tui.game == IDB.get_case(id).table, "%s: the table plays %s (%s)" % [id, IDB.get_case(id).table,
				tui.game if tui else "none"])
			if tui:
				check(tui._title_text().begins_with(str(IDB.get_case(id).table_title)), "%s: table title '%s'" % [id, tui._title_text()])
				tui.simulate(0.8)
			await frames(3)
			check(c.treatments == 1, "%s: treated" % id)
			if player.carried == c:
				player.carried = null
		if id != "stuck":
			c.queue_free()
			await frames(2)
		else:
			# Keep one for the save check, out on the ground and not aided.
			c.on_dropped(scene, spot + Vector3(3, 0, 0), 0.0)
			c.treatments = 0
			c.injury = "stuck"
			c.aided = false
	await check_save()

func check_save():
	print("5. save and load")
	var keep = null
	for n in get_nodes_in_group("creature"):
		if n.injury == "stuck" and not n.aided:
			keep = n
	check(keep != null, "a stuck patient waits on the ground")
	if keep == null:
		return
	Saves.save()
	var text := FileAccess.get_file_as_string(Saves.save_path)
	var data = JSON.parse_string(text)
	var found := false
	for cd in data.creatures:
		if cd.get("injury", "") == "stuck" and not cd.get("aided", true):
			found = true
	check(found, "the save keeps each creature's case and first aid")
	Saves.load_into(scene)
	await frames(4)
	var back = null
	for n in get_nodes_in_group("creature"):
		if n.injury == "stuck" and not n.aided and n != keep:
			back = n
	check(back != null, "loading brings the stuck patient back, still stuck")
	if back:
		await frames(2)
		check(back.brain.pinned(), "and pinned again")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Saves.save_path))


# --- 6. On the real animal (push 1 part B) -------------------------------------------------

func wait(seconds: float) -> void:
	await create_timer(seconds).timeout

var _closeup_other = null

func check_closeup():
	print("6. on the real animal: close shot, kneel, reactions, calm, bandage, careful carry")
	var CC = load("res://scripts/care/care_closeup.gd")
	var c = spawn("puffin", world_spot + Vector3(4, 0, 0))
	await frames(2)
	c.injury = "hurt_wing"
	c.aided = false
	c.brain.settle()
	await frames(2)
	var bandage: Node3D = c.body_visual.find_child("Bandage", true, false)
	check(bandage != null and not bandage.visible, "no bandage on a hurt animal before the table")
	await goto(c.global_position + Vector3(0, 0.3, 1.9))
	c.global_position = player.global_position + Vector3(0, -0.3, -1.9)
	await frames(3)
	var before: float = Vector2(player.global_position.x - c.global_position.x, player.global_position.z - c.global_position.z).length()
	await press("interact")
	var ui = c.field_aid.open_ui()
	check(ui != null and ui.game == "splint", "E starts the splint first aid")
	if ui == null:
		return
	var cc = CC.current(self)
	check(cc != null and cc.camera() != null and cc.camera().current, "first aid: the close shot's camera takes over on this machine")
	if cc:
		# Round 6: it opens on its spot (not behind the head) and the player's
		# body and hat are not between the lens and the animal.
		var cam_now: Vector3 = cc.camera().global_position
		var shot_at: Vector3 = (cc._frame() * cc._shot_rel).origin
		check(cam_now.distance_to(shot_at) < 0.05, "first aid: the first frame is already the close shot (%.2f m off)" % cam_now.distance_to(shot_at))
		var feet: Vector3 = cc._player_spot
		var pts := Geometry3D.get_closest_points_between_segments(cam_now, c.global_position + Vector3.UP * 0.2,
			feet + Vector3.UP * 0.1, feet + Vector3.UP * CC.PLAYER_KNEEL_TOP)
		check(pts[0].distance_to(pts[1]) > CC.PLAYER_RADIUS * 0.8, "first aid: the player's head is not in the way (%.2f m clear)" % pts[0].distance_to(pts[1]))
		# Another animal walks into the shot: hidden here while it runs.
		var other = spawn("puffin", cam_now.lerp(c.global_position, 0.45) + Vector3.DOWN * 0.3)
		await frames(2)
		other.brain.settle()
		other.global_position = cam_now.lerp(c.global_position, 0.45) + Vector3.DOWN * 0.3
		await wait(0.3)
		check(not other.body_visual.visible, "first aid: another animal in front of the lens is hidden on this machine")
		_closeup_other = other
	check(player.has_meta("care_pose") and player.get_meta("care_pose").pose == "kneel", "first aid: the helper kneels by the animal")
	await wait(1.0)
	var after: float = Vector2(player.global_position.x - c.global_position.x, player.global_position.z - c.global_position.z).length()
	check(after < before - 0.3 and after > 0.3, "first aid: the player steps in beside it (%.2f -> %.2f m)" % [before, after])
	var model = player.get_node("Visual/Model")
	check(str(model.get("_clip")) == "idle_tend", "first aid: kneeling clip (%s)" % model.get("_clip"))
	if cc:
		var r: Rect2 = cc.screen_rect()
		var view: Vector2 = root.get_visible_rect().size
		check(r.size.y > view.y * 0.2 and r.size.y < view.y * 0.6, "the animal fills about a third of the screen height (%.0f of %.0f px)" % [r.size.y, view.y])
		check(r.get_center().x > 0.0 and r.get_center().x < view.x and r.end.y < view.y - ui._panel.size.y,
			"the animal is on screen, above the instruction strip")
		check(not ui._inset.get_rect().intersects(r.grow(-4.0)), "the little indicator sits beside the animal, not on it")
	ui.start_now()
	ui._tense_t = 0.25
	var rs: Dictionary = ui.react_state()
	check(float(rs.get("tense", 0.0)) > 0.3, "splint: it tenses before a flinch (react %.2f)" % float(rs.get("tense", 0.0)))
	await frames(3)
	check(c.body_visual.scale.y < 0.97, "splint: the animal itself squashes up, tense (%.3f)" % c.body_visual.scale.y)
	ui._tense_t = 0.0
	ui._flinch_t = 0.5
	check(float(ui.react_state().get("flinch", 0.0)) >= 1.0, "splint: a flinch pulls it away")
	ui._flinch_t = 0.0
	ui._fold = 1.0
	await frames(2)
	check(ui.is_calm() and c.in_aid and not c.aided, "done: a calm moment on the relieved animal before it is picked up")
	await wait(InjuryDB_calm() + 0.4)
	check(c.aided and player.carried == c, "after the calm moment it goes into your basket")
	await wait(0.9)
	check(CC.current(self) == null and player.camera.current, "the player's own camera is back")
	if _closeup_other and is_instance_valid(_closeup_other):
		check(_closeup_other.body_visual.visible, "the hidden animal shows again after the close shot")
		_closeup_other.queue_free()
	# Round 6: the carried puffin turns its face out of the basket.
	var turn: float = absf(angle_difference(0.0, c.body_visual.rotation.y))
	check(turn > 1.4 and turn < 2.4, "carry: the puffin shows its face and side, not its back (%.2f rad)" % turn)
	check(not player.has_meta("care_pose") or Engine.get_process_frames() - int(player.get_meta("care_pose").frame) > 3, "and they stand up")
	check(str(model.get("_clip")) != "idle_tend", "standing again (%s)" % model.get("_clip"))
	# Careful carry: held out in a deeper basket.
	var basket: Node3D = c.get_node("Basket")
	check(basket.visible and basket.scale.y > 1.4, "carry: the basket is deeper while carried (%.2f)" % basket.scale.y)
	check(c.position.y > 0.05, "carry: held up and out in both hands (%.2f above the carry point)" % c.position.y)
	# Treatment table: close shot, tending, the bandage goes on.
	var table = ship.get_node_or_null("TreatTableHead")
	if table:
		await goto(table.global_position + table.global_basis.x * 1.2 + Vector3(0, 0.3, 0))
		table.start(player, c, "intake")
		await frames(3)
		var tui = table.open_ui()
		check(tui != null and CC.current(self) != null and CC.current(self).mode == "table", "table: the close shot frames the patient")
		check(player.has_meta("care_pose") and player.get_meta("care_pose").pose == "tend", "table: the player leans over it")
		var rest_scale: Vector3 = bandage.scale
		if tui and tui.game == "bandage":
			tui._started = true
			for i in 6:
				tui._bandage_key(tui._step % 4)
				tui._t += 0.3
			await frames(2)
			check(bandage.visible and not bandage.scale.is_equal_approx(rest_scale),
				"table: the bandage goes on the wing as you wrap (%s)" % bandage.scale)
		if tui:
			tui.simulate(0.8)
		await frames(3)
		check(c.treatments == 1 and bandage.visible, "table: treated, the bandage stays on")
		check(bandage.scale.is_equal_approx(rest_scale), "table: the bandage is back to its own size after")
	if player.carried == c:
		# Turn away from the table (it's right in front) and put it down.
		player.get_node("Visual").global_rotation.y += PI
		await frames(2)
		player.drop()
		await frames(2)
		check(basket.scale.y < 1.2, "put down: the basket is back to its usual shape")
		check(player.carried == null, "put down gently")
	await wait(0.8)
	c.queue_free()
	await frames(2)

func InjuryDB_calm() -> float:
	return TreatUI.CALM_HOLD
