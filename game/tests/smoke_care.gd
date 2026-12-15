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
	# The pantry crate stands outside the pen's front glass (round 6): from the front.
	var front: bool = node.name == "FoodCrate"
	await goto(node.global_position + Vector3(0, 0.3, -1.2 if front else 1.2), PI if front else 0.0)
	print("   at ", node.name, ": ", player._prompt)
	await press("interact")
	await frames(2)

func flat_d(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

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
	# Pen life: a hungry patient goes to wait by the empty bowl, hunched up.
	await wait(5.0)
	var bowl_node: Node3D = enc.get_node("FeedingBowl")
	var vis: Node3D = c.body_visual
	check(c.care_mood.activity == "wait_bowl" and flat_d(vis.global_position, bowl_node.global_position) < 1.0,
		"hungry: waits by the bowl (%s, %.2f m)" % [c.care_mood.activity, flat_d(vis.global_position, bowl_node.global_position)])
	check(c.care_mood._hunch > 0.3 and vis.scale.y < 0.95, "unhappy: hunched and fluffed up low (hunch %.2f, scale y %.2f)" % [c.care_mood._hunch, vis.scale.y])
	check(not enc._food_heap.visible and not enc.get_node("FeedingBowl/Model/food_0").visible, "the empty bowl looks empty")
	var grab: Node3D = c.get_node_or_null("PenGrab")
	check(grab != null and grab.is_in_group("interactable") and grab.get_prompt().begins_with("E: Pick up"),
		"away from where it was put down, E still picks it up where it stands")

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
	# The meal shows in the bowl and goes down bite by bite as it eats.
	check(enc._food_heap.visible and absf(enc.meal_left() - 1.0) < 0.01, "the food shows in the bowl, untouched")
	await wait(10.0)
	check(c.care_mood.activity == "eat" and flat_d(c.body_visual.global_position, bowl.global_position) < 1.0,
		"it goes to the bowl and eats (%s, %.2f m, off %s rest %s)" % [c.care_mood.activity, flat_d(c.body_visual.global_position, bowl.global_position), c.care_mood._off, c.care_mood._rest_pos])
	var mid_left: float = enc.meal_left()
	check(mid_left < 0.95 and mid_left > c.care_mood.MEAL_LEFT + 0.01, "a few bites gone (%.2f left)" % mid_left)
	await wait(10.5)
	check(absf(enc.meal_left() - c.care_mood.MEAL_LEFT) < 0.01 and enc._food_heap.visible and c.care_mood.activity != "eat",
		"done eating: a little left for later (%.2f, %s)" % [enc.meal_left(), c.care_mood.activity])
	check(enc._food_heap.get_node("FoodModel").scale.y < 1.8 * 0.8, "the heap in the bowl is smaller")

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
	check(enc.water_visual.visible and float(enc._water_mat.get_shader_parameter("wet")) > 0.9, "water shows in the basin, rippling")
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
	# The lamp's light follows its setting: on by day for a dusk lamp, off
	# for a lamp that is fully dark now, dim otherwise.
	check(enc.lamp_level() == 1.0, "dusk lamp is on at %s" % Clock.describe())
	enc.set_option("lamp", "late_dark", true)
	await wait(1.2)
	check(enc.lamp_level() == 0.0 and enc.lamp.light_energy < 0.2 and not enc._lamp_pool.visible, "a dark lamp goes out (energy %.2f)" % enc.lamp.light_energy)
	enc.set_option("lamp", "day", true)
	await wait(1.2)
	check(absf(enc.lamp.light_energy - enc.LAMP_ENERGY * enc.LAMP_DIM) < 0.1 and enc._lamp_pool.visible, "dimmed by day: a soft glow (energy %.2f)" % enc.lamp.light_energy)
	enc.set_option("lamp", DB.need("puffin", "bedtime").get("value", "dusk"), true)
	await wait(1.6)
	check(enc.lamp.light_energy > enc.LAMP_ENERGY * 0.9, "and back on")
	# Everything right: content, standing tall; visits to the basin and nook.
	print("   needs met: ", c.needs_met(), " issues ", c.care_mood.issues)
	check(c.care_mood._hunch < 0.05 and c.body_visual.scale.y > 1.0, "content: stands tall (hunch %.2f)" % c.care_mood._hunch)
	var hour := floorf(Clock.time_of_day)
	Clock.skip_to_hour(hour + 1.0 + 0.07)
	await wait(7.0)
	var basin_node: Node3D = enc.get_node("Basin")
	check(c.care_mood.activity == "basin" and c.care_mood.bathes(), "bath time by the clock (%s)" % c.care_mood.activity)
	check(flat_d(c.body_visual.global_position, basin_node.global_position) < 0.3 and c.care_mood._bath_lift(enc) > 0.15,
		"a puffin hops into its seawater bath (%.2f m)" % flat_d(c.body_visual.global_position, basin_node.global_position))
	Clock.skip_to_hour(floorf(Clock.time_of_day) + 0.52)
	await wait(11.0)
	var nook_node: Node3D = enc.get_node("Burrow")
	check(c.care_mood.activity == "nook" and nook_node.visible and flat_d(c.body_visual.global_position, nook_node.global_position) < 1.2,
		"and sits by its burrow now and then (%s, %.2f m)" % [c.care_mood.activity, flat_d(c.body_visual.global_position, nook_node.global_position)])
	Clock.skip_to_hour(floorf(Clock.time_of_day) + 1.35)
	await wait(7.0)
	check(c.care_mood.activity == "" and c.care_mood._off.length() < 0.1 and not grab.is_in_group("interactable"), "then back where it was put down")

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
	if player.carried != null:
		player.drop()
		await frames(3)
	await goto(Vector3(-6, 1.6, 31.5), 0.0)
	var Ar = root.get_node("Archive")
	var rescues_before: int = int(Ar.data.get("puffin", {}).get("rescues", 0))
	var rep_before: int = prog.reputation
	c3._release(player)
	await frames(3)
	var freed = null
	for a in wild.animals():
		if a.has_meta("released") and a.species_id == "puffin":
			freed = a
	check(freed != null and not is_instance_valid(c3) or (freed != null and c3.is_queued_for_deletion()),
		"a healthy wild puffin takes its place and heads home")
	check(freed != null and freed.wild_healthy and not freed.is_in_group("creature"), "it counts as wildlife, not a patient")
	check(int(Ar.data.puffin.rescues) == rescues_before + 1 and prog.reputation > rep_before, "rescue and reputation counted at once")
	var rep_after: int = prog.reputation
	# The release moment: basket down and tipped, out it steps, a look back, home.
	check(freed != null and freed.brain.state == freed.brain.S.RELEASE, "the release moment starts")
	var moment = freed.get_node_or_null("ReleaseMoment") if freed else null
	var basket = scene.find_child("ReleaseBasket", true, false)
	check(moment != null and basket != null, "a basket is set down on the grass")
	var spot: Vector3 = freed.brain.release_spot if freed else Vector3.ZERO
	await wait(2.0)
	check(basket != null and absf(basket.get_node("Tilt").rotation.x) > 1.3, "the basket has tipped open (%.2f)" % (basket.get_node("Tilt").rotation.x if basket else 0.0))
	await wait(2.2)
	check(freed.brain.state == freed.brain.S.RELEASE and flat_d(freed.global_position, spot) > 1.0,
		"it has stepped out (%.2f m) and stops to look back" % flat_d(freed.global_position, spot))
	var to_me: Vector3 = player.global_position - freed.global_position
	var look: Vector3 = -freed.global_basis.z
	await wait(1.0)
	look = -freed.global_basis.z
	check(Vector2(look.x, look.z).normalized().dot(Vector2(to_me.x, to_me.z).normalized()) > 0.6, "it looks back at you")
	await wait(4.0)
	check(freed.brain.state != freed.brain.S.RELEASE and not is_instance_valid(moment), "after a few seconds it is off to its group (%s)" % freed.brain.state_name())
	check(int(Ar.data.puffin.rescues) == rescues_before + 1 and prog.reputation == rep_after, "nothing counted twice")
	# Skipping: E or jump by the releaser (or walking away) ends it at once.
	var c4 = load("res://scenes/props/injured_puffin.tscn").instantiate()
	scene.add_child(c4)
	await frames(2)
	c4.global_position = Vector3(-6, 1.6, 30)
	c4.state = 2
	var rep_mid: int = prog.reputation
	c4._release(player)
	await frames(3)
	var freed2 = null
	for a in wild.animals():
		if a.has_meta("released") and a != freed and a.brain.state == a.brain.S.RELEASE:
			freed2 = a
	check(freed2 != null, "second release moment")
	await wait(1.0)
	if freed2:
		freed2.get_node("ReleaseMoment").skip()
		await frames(3)
		check(freed2.brain.state != freed2.brain.S.RELEASE, "pressing E or jump skips it")
	check(prog.reputation > rep_mid, "and the rescue still counts")

	print("13. a pen stays kept while its patient is carried (co-op)")
	if player.carried != null:
		player.drop()
		await frames(3)
	var kept = null
	var kept_pen = null
	for pen in get_nodes_in_group("enclosure"):
		if pen.patient() != null:
			kept_pen = pen
			kept = pen.patient()
			break
	check(kept != null, "a pen with a patient")
	if kept:
		kept.brain.settle()
		player.pick_up(kept)
		await frames(3)
		check(kept.enclosure == null and kept.pen_home == kept_pen, "carried patient remembers its pen")
		check(kept_pen.held_for_other(null) and not kept_pen.is_free(), "the pen is kept for it")
		var other = load("res://scenes/props/injured_puffin.tscn").instantiate()
		scene.add_child(other)
		await frames(2)
		other.state = 1
		other.on_dropped(kept_pen.get_parent(), kept_pen.global_position + Vector3(0, 0.3, 0), 0.0)
		await frames(3)
		check(other.enclosure == null, "a second patient can't move into the kept pen")
		other.queue_free()
		await goto(kept_pen.global_position + Vector3(0, 0.2, 2.0))
		await press("interact")
		await frames(3)
		check(kept.enclosure == kept_pen and kept_pen.is_free() == false, "back in its own pen")

	print("14. release works anywhere on its island, not only near where it was found")
	var c7 = load("res://scenes/props/injured_puffin.tscn").instantiate()
	scene.add_child(c7)
	await frames(2)
	var home_a = c7.home_anchor()
	check(home_a != null, "it has a home island")
	c7.state = 2
	c7.found_position = home_a.global_position - Vector3(0, 0, 80) + Vector3(100, 0, -60)
	var stand := Node3D.new()
	scene.add_child(stand)
	stand.global_position = home_a.global_position - Vector3(0, 0, 80) + Vector3(-60, 0, 30)
	check(stand.global_position.distance_to(c7.found_position) > c7.RELEASE_RADIUS, "standing far from where it was found")
	check(c7.can_release(stand), "can still set it free on the same island")
	stand.global_position = home_a.global_position + Vector3(0, 0, -900)
	if c7._nearest_anchor(stand.global_position) != home_a:
		check(not c7.can_release(stand), "not on another island")
	check(c7.release_hint().contains(str(home_a.island_name)), "hint names its island: " + c7.release_hint())
	stand.queue_free()
	c7.queue_free()

	print("FAILURES ", failures)
	quit()
