extends SceneTree
# Round 9 playtest fixes (Gemini, `playtests/round9_gemini-4-hydrogen.md`):
# feeding reach (B1), pen name boards (B2), hidden pen parts stay hidden (B3),
# the check-up goal (B4), the "set it free" hint (B5), the pen basket (B6),
# the workbench goal (B7), line words at the table (B8), picked driftwood
# (B9), a carried bucket survives a save (B10), the hammock (B11), the washing
# line and the camera (B14).
#   godot --headless --path game --script res://tests/smoke_round9.gd
var scene; var player; var ship
var failures := 0

func _initialize():
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://round9_test_%d.json" % OS.get_process_id()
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

func goto(pos: Vector3, face_y := 0.0):
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.get_node("Visual").global_rotation = Vector3(0, face_y, 0)
	await frames(6)

func puffin():
	for c in get_nodes_in_group("creature"):
		if c.species_id == "puffin":
			return c
	return null

func run():
	await frames(12)
	ship = get_first_node_in_group("ship")
	var pen_a = ship.get_node("EnclosureA")
	var pen_b = ship.get_node("EnclosureB")
	var goals = load("res://scripts/world/goals.gd")
	var CareSource = load("res://scripts/care/care_source.gd")

	# B3: switching the second pen on keeps its hidden placeholder bowl hidden.
	var placeholder = pen_b.get_node_or_null("FeedingBowl/Bowl")
	var was_hidden: bool = placeholder != null and not placeholder.visible
	var Prog = root.get_node("Progress")
	Prog.set_node_active(pen_b, false)
	Prog.set_node_active(pen_b, true)
	check(pen_b.visible, "the pen itself is shown again")
	check(placeholder == null or not was_hidden or not placeholder.visible, "its hidden placeholder bowl stays hidden")

	# B2: name boards.
	var sign_a = pen_a.get_node_or_null("PenSign")
	check(sign_a != null, "pen A has a name board")
	check(sign_a != null and sign_a.text_now() == "Empty pen", "an empty pen says so (%s)" % (sign_a.text_now() if sign_a else ""))

	# B1: holding food, the bowl is found from further and from the side.
	var bowl = pen_a.get_node("FeedingBowl")
	var away: Vector3 = bowl.global_basis.x
	await goto(bowl.global_position + away * 3.0 + Vector3(0, 0.2, 0), atan2(away.x, away.z))
	check(player._focused != bowl, "empty-handed, a bowl 3 m away isn't the target")
	var food = CareSource.give(player, "food", "fish")
	check(food != null and player.carried == food, "holding sand eels")
	await frames(4)
	check(player._focused == bowl, "holding food, the bowl 3 m away (facing it) is the target (focused %s)" % player._focused)
	check("bowl" in str(player._prompt).to_lower(), "and the prompt says so: %s" % player._prompt)
	var net = root.get_node("Net")
	check(net._in_reach(player, bowl), "the host's reach check agrees")
	# From the side, close by: no need to face it.
	await goto(bowl.global_position + bowl.global_basis.x * 2.0 + Vector3(0, 0.2, 0), PI)
	check(player._focused == bowl, "holding food, the bowl 2 m to the side is the target (focused %s)" % player._focused)
	# Walking with it: no "Put down" floating mid-screen.
	await goto(pen_a.global_position + Vector3(0, 0.2, -12.0), 0.0)
	player.velocity = Vector3(0, 0, -3.0)
	player._update_focus()
	check(not ("Put down" in str(player._prompt)), "no put-down prompt while walking (%s)" % player._prompt)

	# B10: a carried bucket comes back after save and load. Swap the food first.
	player.carried = null
	food.queue_free()
	await frames(2)
	await goto(pen_a.global_position + Vector3(0, 0.2, -8.0))
	var bucket = CareSource.give(player, "bucket", "seawater")
	check(bucket != null and player.carried == bucket, "holding a bucket of seawater")
	root.get_node("SaveGame").save()
	player.carried = null
	bucket.queue_free()
	await frames(3)
	root.get_node("SaveGame").load_into(scene)
	await frames(6)
	var back = player.carried
	check(back != null and back.get("kind") == "bucket" and back.get("value") == "seawater", "the bucket of seawater is back in hand after loading")
	if back:
		player.carried = null
		back.queue_free()
	await frames(3)

	# B4/B5/B6: a patient in care, carried to its check-up.
	var c = puffin()
	c.brain.settle()
	c.state = 1  # IN_CARE
	c.registered = true
	c.enclosure = pen_a
	c.treatments = 1
	c.recovery = 70.0
	c.global_position = pen_a.global_position + Vector3(0, 0.3, 0)
	await frames(8)
	check(not c.get_node("Basket").visible, "settled in its pen, the basket isn't left on the floor")
	check(sign_a.text_now() == "Puffin", "the board names the patient (%s)" % sign_a.text_now())
	c.carrier = player
	var g: Array = goals._goal_for(c, root.get_node("Archive"), ship, "puffin_isle")
	check("check-up" in str(g[1]) and g[2] != null, "carrying it to its check-up: %s" % g[1])
	c.carrier = null
	var tut = root.get_node("Tutorial")
	var hurt = c  # pretend another animal is ready while we carry a hurt one
	c.state = 2
	var other = load("res://scenes/props/injured_hedgehog.tscn").instantiate()
	scene.add_child(other)
	other.global_position = player.global_position + Vector3(20, 0, 0)
	await frames(4)
	player.carried = other
	check(not tut._when_ready(), "carrying a hurt animal: no 'set it free' hint because another is ready")
	player.carried = null
	check(tut._when_ready(), "empty-handed, a ready patient still gives the hint")
	c.state = 1

	# B7: all pens full names the workbench.
	var src := FileAccess.get_file_as_string("res://scripts/world/goals.gd")
	check("at Nell's workbench" in src, "the full-pens goal names Nell's workbench")

	# B8: the line game's words.
	var ui = load("res://scripts/care/treatment_ui.gd").new()
	ui.game = "thorns"
	ui.bit_word = "bit of line"
	check("line" in ui._status_text().to_lower(), "the fishing-line game counts bits of line: %s" % ui._status_text())
	check(not ("Ada" in ui._footer_text()) or Prog.is_built("sick_bay"), "no Ada before the sick bay: %s" % ui._footer_text())
	ui.free()

	# B9: a collected driftwood pile no longer blocks the way.
	var pile = null
	for n in scene.find_children("*", "Node3D", true, false):
		if n.get_script() and str(n.get_script().resource_path).ends_with("gather_spot.gd"):
			pile = n
			break
	if pile:
		await frames(40)  # Solidify + the pile's late refresh
		var solid_before: bool = pile.is_solid()
		Prog.gather(pile.spot_id, 1)
		pile._refresh()
		check(not pile.is_solid(), "a collected pile isn't solid any more (was %s)" % solid_before)
	else:
		check(false, "found a gather pile")

	# B11: the hammock is found from anywhere beside it.
	var hammock = ship.get_node("Hammock")
	check(hammock.focus_close_range() >= 2.0, "the hammock is found from any side close by")

	# B14: the camera inside the washing hides it on this machine.
	var dd = ship.get_node_or_null("DeckDressing")
	var cam = root.get_viewport().get_camera_3d()
	if dd and cam:
		cam.global_position = dd.to_global(Vector3(0.0, 8.0 + 2.2, 36.45))
		dd._hide_laundry_near_camera()
		check(dd.laundry_hidden(), "camera in the washing: it hides")
		cam.global_position = dd.to_global(Vector3(0.0, 8.0 + 2.2, 30.0))
		dd._hide_laundry_near_camera()
		check(not dd.laundry_hidden(), "camera clear of it: it shows")
	else:
		check(false, "deck dressing and camera present")
	other.queue_free()
	print("TOTAL FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
