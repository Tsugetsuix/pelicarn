extends SceneTree
# Headless check of hands-on care (design 1.3-1.5): need bubbles and behaviour,
# food / bucket / nook kit / lamp dial / broom, the treatment table mini-games
# and midnight care scoring. Run from the game folder:
#   godot --headless --path . --script res://tests/smoke_care.gd
var scene; var player; var ship; var hud
var Ev; var Clock
var failures := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func _initialize():
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://pelicarn_save.json"))
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn"); hud = scene.get_node("HUD")
	Ev = root.get_node("Events"); Clock = root.get_node("GameClock")
	Ev.message.connect(func(t): print("  [msg] ", t))
	run.call_deferred()

func frames(n):
	for i in n: await process_frame

func wait(s: float):
	await create_timer(s).timeout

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

## Walk up to a node (from +z, facing it) and press E.
func use(node: Node3D):
	await goto(node.global_position + Vector3(0, 0.3, 1.2))
	print("   at ", node.name, ": ", player._prompt)
	await press("interact")
	await frames(2)

func held_kind() -> String:
	var it = player.carried
	return str(it.get("kind")) if it != null and it.get("kind") != null else ""

## The choices the open picker shows (values, in order).
func choices_shown() -> Array:
	var out: Array = []
	for b in hud._options_list.find_children("*", "Button", true, false):
		if b.has_meta("choice") and not b.is_queued_for_deletion():
			out.append(str(b.get_meta("choice")))
	return out


func browse_button():
	for b in hud._options_list.find_children("*", "Button", true, false):
		if b.has_meta("browse") and not b.is_queued_for_deletion():
			return b
	return null


func run():
	await frames(10)
	var DB = load("res://scripts/data/species_db.gd")
	Clock.skip_to_hour(10.0)
	await frames(3)
	var c = null
	for n in get_nodes_in_group("creature"):
		if n.species_id == "puffin":
			c = n
	var enc = ship.get_node("EnclosureA")
	var right_food: String = DB.need("puffin", "food").value
	var wrong_food := "berries" if right_food != "berries" else "nuts"

	print("1. treatment at intake (no sick bay: the table near Wren)")
	c.brain.settle()
	player.pick_up(c)
	await frames(3)
	var table = ship.get_node("TreatTableHead")
	check(table.is_in_group("interactable") and table.visible, "stand-in table is out without a sick bay")
	check(c.treatment_due() == "intake", "a new patient is due its intake treatment")
	await use(table)
	check(table.is_busy() and c.in_treatment, "patient lies on the table")
	var ui = table.open_ui()
	check(ui != null and Ev.ui_open, "mini-game opens for this player")
	if ui:
		print("   game: ", ui.game, " ease: ", table.ease_now())
		await frames(5)
		check(ui.score() >= 0.0 and ui.score() <= 1.0, "score in range while playing")
		ui.simulate(1.0)
	await frames(3)
	check(not table.is_busy() and not c.in_treatment, "table free again")
	check(c.treatments == 1 and absf(c.treat_bonus - 0.25) < 0.001, "good result gives +25%% (bonus %.3f)" % c.treat_bonus)
	check(player.carried == c, "patient handed back")
	check(not Ev.ui_open, "UI closed, controls back")

	print("2. into the pen")
	await goto(enc.global_position + Vector3(0, 0.2, 2.0))
	await press("interact")
	await frames(3)
	check(c.enclosure == enc and c.state == 1, "settled in EnclosureA")
	await wait(0.6)
	check("hungry" in c.care_mood.issues, "hungry shows: " + str(c.care_mood.issues))

	print("3. food from the pantry crate into the bowl")
	var crate = enc.get_node("FoodCrate")
	var bowl = enc.get_node("FeedingBowl")
	await use(crate)
	check(hud._options_panel.visible, "pantry crate opens a food picker")
	# Round 5 video review (6.1): the known food first, the rest behind a button.
	await frames(2)
	var shown: Array = choices_shown()
	check(shown == [right_food], "the picker shows only the known food first (%s)" % [shown])
	var browse = browse_button()
	check(browse != null and browse.text == "Browse other foods", "with a 'Browse other foods' button")
	if browse:
		browse.pressed.emit()
		await frames(2)
	shown = choices_shown()
	check(shown.size() == enc.OPTIONS.food.size() and shown[0] == right_food, "browsing lists every food, the known one first (%d)" % shown.size())
	hud.close_options()
	# Notebook opens on the patient (round 5 video review).
	var nb = hud._archive_panel
	root.get_node("Archive").discover("puffin")  # (no walk in this test to see it)
	nb._selected = "herring_gull"
	hud._toggle_archive()
	await frames(2)
	check(nb._selected == "puffin", "the notebook opens on the patient in care (%s)" % nb._selected)
	hud._toggle_archive()
	crate.pick_for(player, "food", wrong_food)
	check(held_kind() == "food" and player.carried.value == wrong_food, "carrying " + wrong_food)
	await use(bowl)
	check(player.carried == null and c.fed_today and not c.ate_right_food, "wrong food went in the bowl")
	await wait(0.6)
	check("wrong_food" in c.care_mood.issues, "sniffs and turns away: " + str(c.care_mood.issues))
	c.care_mood._cycle_i = c.care_mood.issues.find("wrong_food")
	c.care_mood._cycle_t = 10.0
	await wait(0.2)
	check(c.care_mood.issue == "wrong_food" and c.care_mood._bubble.visible, "yuck bubble shows")
	crate.pick_for(player, "food", right_food)
	await use(bowl)
	check(c.ate_right_food and enc.settings.food == right_food, "right food put right the same day")
	await wait(0.6)
	check(c.care_mood.happy_t > 0.0 and c.care_mood.issue == "happy", "happy hop and hearts (" + c.care_mood.last_happy + ")")

	print("4. bucket: fill at the pump, pour in the basin")
	var pump = ship.get_node("Pump")
	var basin = enc.get_node("Basin")
	await use(pump)
	check(hud._options_panel.visible, "pump opens a fill picker")
	hud.close_options()
	pump.pick_for(player, "basin", "dust_bath")
	check(held_kind() == "bucket" and player.carried.value == "dust_bath", "bucket of dust")
	await use(basin)
	check(enc.settings.basin == "dust_bath" and player.carried.value == "", "poured: basin holds dust")
	await use(basin)
	check(enc.settings.basin == "empty" and player.carried.value == "dust_bath", "empty bucket scoops a wrong fill back out")
	pump.pick_for(player, "basin", "sea")
	await use(basin)
	check(enc.settings.basin == "sea", "seawater poured in")
	# Round 4, B12: the empty bucket goes back at the pump.
	check(pump.can_interact(player), "the pump takes the empty bucket")
	await use(pump)
	await frames(3)
	check(player.carried == null and not hud._options_panel.visible, "E at the pump put the empty bucket back")
	hud.close_options()

	print("5. nook kit from Nell's store")
	var store = ship.get_node("NookStore")
	store.pick_for(player, "nook", "burrow")
	check(held_kind() == "nook", "carrying a nook kit")
	await use(enc.get_node("NookSpot"))
	check(enc.settings.nook == "burrow" and player.carried == null, "nook set by putting the kit down")

	print("6. lamp dial")
	var before: String = enc.settings.lamp
	var dial_before: int = enc._dial_index
	await use(enc.get_node("LampPost"))
	check(enc.settings.lamp != before and enc._dial_index != dial_before, "dial stepped: %s -> %s" % [before, enc.settings.lamp])
	while enc.settings.lamp != DB.need("puffin", "bedtime").get("value", "dusk"):
		enc.use_station("lamp")
	print("   needs met: ", c.needs_met())

	print("7. the picker is a read-only record")
	enc.get_node("NookSpot").interact(player)
	await frames(2)
	check(hud._options_panel.visible and hud._options_list.find_children("*", "Button", true, false).is_empty(), "nook readout has no buttons")
	hud.close_options()

	print("8. midnight scoring, mess overnight, sweeping")
	var r0: float = c.recovery
	Clock.skip_to_hour(6.0)
	await frames(3)
	check(c.recovery > r0, "recovery rose at midnight: %.1f -> %.1f" % [r0, c.recovery])
	check(enc.mess_count() > 0, "mess appeared overnight (%d)" % enc.mess_count())
	await use(ship.get_node("BroomRack"))
	check(held_kind() == "broom", "took a broom")
	for i in enc.MESS_SPOTS.size():
		var m = enc.get_node("Mess%d" % i)
		if m.dirty:
			await use(m)
	check(enc.mess_count() == 0 and enc.is_clean(), "swept clean")
	await use(ship.get_node("BroomRack"))
	check(player.carried == null, "broom hung back on the rack")
	# Feed right and score another night: with the clean bonus and the treatment bonus.
	crate.pick_for(player, "food", right_food)
	await use(bowl)
	c.recovery = 0.0
	c.state = 1
	var met: Array = c.needs_met()
	var pace: float = 2.0 / maxf(1.0, float(DB.get_species("puffin").get("care_days", 2))) * (1.0 + c.treat_bonus)
	var expect: float = minf(100.0, c.recovery + c.nightly_recovery(met))
	Clock.skip_to_hour(6.0)
	await frames(3)
	check(absf(c.recovery - expect) < 0.01, "clean pen and treatment bonus counted: %.2f (expected %.2f)" % [c.recovery, expect])

	print("9. mid-recovery check-up")
	Clock.skip_to_hour(10.0)
	await frames(3)
	c.recovery = maxf(c.recovery, 40.0)
	c.state = 1
	await wait(0.6)
	check(c.treatment_due() == "mid" and "checkup" in c.care_mood.issues, "check-up due shows a bubble")
	c.brain.settle()
	await goto(c.global_position + Vector3(0, 0.3, 1.2))
	await press("interact")
	check(player.carried == c, "picked the patient up")
	await use(table)
	ui = table.open_ui()
	check(ui != null, "mid-recovery mini-game opens")
	if ui:
		print("   game: ", ui.game)
		ui.simulate(0.0)
	await frames(3)
	check(c.treatments == 2 and absf(c.treat_bonus - 0.125) < 0.001, "a clumsy try still finishes (bonus %.3f)" % c.treat_bonus)
	check(c.treatment_due() == "", "no more treatments due")

	print("10. mini-game rules")
	var UI = load("res://scripts/care/treatment_ui.gd")
	var t2 = UI.new()
	t2.game = "medicine"
	root.add_child(t2)
	await frames(2)
	for i in 3:
		t2._t = 2.4 * 0.75 + 2.4 * i
		t2._cool = 0.0
		t2.give_dose()
	check(t2.score() > 0.95, "medicine timed on the out-breath scores high (%.2f)" % t2.score())
	t2.close()
	var t3 = UI.new()
	t3.game = "thorns"
	root.add_child(t3)
	await frames(2)
	t3._meter = 0.6
	t3.set_hold(1)
	await wait(0.1)
	check(t3._pull > 0.0 or t3._pulled > 0, "holding E in the green pulls the thorn")
	t3.close()
	var t4 = UI.new()
	t4.game = "bandage"
	root.add_child(t4)
	await frames(2)
	check(not t4._started and t4._t == 0.0, "the clock waits for the first move")
	t4._started = true
	for i in 8:
		t4._t += 0.25
		t4._bandage_key(i % 4)
	t4._t += 0.25
	t4._bandage_key(3)  # out of order: no wrap
	check(t4._wraps == 8, "move keys in the turning order wrap the bandage (%d)" % t4._wraps)
	var before_score: float = t4.score()
	t4._bandage_key(0)  # no time since the last one: too tight, no wrap
	check(t4._wraps == 9 and t4._tight == 0, "an unhurried wrap counts (%d)" % t4._wraps)
	t4._bandage_key(1)
	check(t4._wraps == 9 and t4._tight == 1 and t4.score() < before_score + 0.1, "a rushed wrap goes on too tight")
	t4.close()
	await frames(2)
	check(not Ev.ui_open, "closing gives controls back")

	print("11. food put out before the patient arrives")
	var prog = root.get_node("Progress")
	if not prog.built.has("enclosure_2"):
		prog.built.append("enclosure_2")
		prog.changed.emit()
	await frames(3)
	var enc_b = ship.get_node("EnclosureB")
	if player.carried != null:
		await goto(enc.global_position + Vector3(0, 0.5, 0))
		player.drop()
		await frames(3)
	enc_b.get_node("FoodCrate").pick_for(player, "food", right_food)
	enc_b.put_food(player.carried)
	await frames(2)
	check(player.carried == null and enc_b.settings.get("bowl", false), "food waits in an empty pen's bowl")
	var c2 = load("res://scenes/props/injured_puffin.tscn").instantiate()
	scene.add_child(c2)
	await frames(2)
	c2.brain.settle()
	player.pick_up(c2)
	await frames(3)
	await goto(enc_b.global_position + Vector3(0, 0.2, 2.0))
	await press("interact")
	await frames(3)
	check(c2.enclosure == enc_b and c2.fed_today and c2.ate_right_food and not enc_b.settings.bowl,
		"the new patient eats what was waiting (fed %s)" % c2.fed_today)

	print("12. a released patient goes back to its wild group")
	var wild = root.get_node("Wildlife")
	wild.enabled = true
	var c3 = load("res://scenes/props/injured_puffin.tscn").instantiate()
	scene.add_child(c3)
	await frames(2)
	c3.global_position = Vector3(-6, 1.6, 30)
	c3.state = 2
	c3._release(player)
	await frames(3)
	var freed = null
	for a in wild.animals():
		if a.has_meta("released") and a.species_id == "puffin":
			freed = a
	check(freed != null and not is_instance_valid(c3) or (freed != null and c3.is_queued_for_deletion()),
		"a healthy wild puffin takes its place and heads home")
	check(freed != null and freed.wild_healthy and not freed.is_in_group("creature"), "it counts as wildlife, not a patient")

	print("FAILURES ", failures)
	quit()
