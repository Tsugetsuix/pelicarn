extends SceneTree
# Headless check of how interactions feel and behave: the focus glow, easing
# pick up and put down, the drop marker, no dropping into walls, station
# feedback and people turning to face you. From the game folder:
#   godot --headless --path . --script res://tests/smoke_interactions.gd
var scene; var player; var ship; var hud
var Ev
var FX
var failures := 0
var events: Array = []

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func _initialize():
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://interact_test_%d.json" % OS.get_process_id()
	if saves.has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.save_path))
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn"); hud = scene.get_node("HUD")
	Ev = root.get_node("Events")
	FX = load("res://scripts/interaction/interact_fx.gd")
	run.call_deferred()

func frames(n):
	for i in n: await process_frame

func physics(n):
	for i in n: await physics_frame

func press(a):
	var e := InputEventAction.new(); e.action = a; e.pressed = true
	Input.parse_input_event(e)
	await frames(2)
	var e2 := InputEventAction.new(); e2.action = a; e2.pressed = false
	Input.parse_input_event(e2)
	await frames(2)

func goto(pos: Vector3, face_y: float):
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.get_node("Visual").global_rotation = Vector3(0, face_y, 0)
	await frames(6)

func close_dialogue():
	var n := 0
	while Ev.ui_open and n < 20:
		await press("interact"); n += 1

func creature(species := "puffin"):
	for c in get_nodes_in_group("creature"):
		if c.species_id == species:
			return c
	return null

func lit_count(node) -> int:
	var n := 0
	for g in FX.highlight_geometry(node):
		if g.material_overlay == FX.highlight_material():
			n += 1
	return n

func make_wall(at: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 2.5, 0.2)
	cs.shape = box
	wall.add_child(cs)
	scene.add_child(wall)
	wall.global_position = at
	return wall

func run():
	await frames(10)
	player.focus_changed.connect(func(t): events.append(["focus", t]))
	player.picked_up.connect(func(t): events.append(["picked_up", t]))
	player.put_down.connect(func(t): events.append(["put_down", t]))
	player.interacted.connect(func(t): events.append(["interacted", t]))
	var c = creature()
	# Picking up only: no injury case (its first aid is in smoke_injuries.gd).
	for n in get_nodes_in_group("creature"):
		n.injury = ""
	var carry_point = player.get_node("Visual/CarryPoint")

	print("1. focus glow")
	var geo = FX.highlight_geometry(c)
	var before := []
	for g in geo:
		before.append(g.material_overlay)
	check(geo.size() > 0, "creature has meshes to light (%d)" % geo.size())
	await goto(c.global_position + Vector3(0, 0.3, 1.4), 0.0)
	check(player._focused == c, "puffin in focus")
	check(lit_count(c) == geo.size(), "every mesh glows (%d of %d)" % [lit_count(c), geo.size()])
	check(events.any(func(e): return e[0] == "focus" and e[1] == c), "focus_changed(puffin) emitted")
	print("   prompt: ", player._prompt)
	var hm = FX.highlight_material()
	check(hm.shader == FX.OUTLINE_SHADER and hm.next_pass == null, "focus is a thin outline only: no glow washing over the thing")
	var people := 0
	for n in get_nodes_in_group("interactable"):
		if FX.is_person(n):
			people += 1
			if FX.highlight_geometry(n).size() > 0:
				people = -999
	check(people > 0, "people (NPCs, crew) never get an outline over their faces (%d checked)" % people)
	await goto(c.global_position + Vector3(12, 0.3, 1.4), 0.0)
	check(player._focused != c and lit_count(c) == 0, "glow removed when focus moves away")
	var restored := true
	for i in geo.size():
		restored = restored and geo[i].material_overlay == before[i]
	check(restored, "original overlays put back")
	check(events.back()[0] == "focus", "focus_changed emitted on losing focus")

	print("2. pick up and put down")
	await goto(c.global_position + Vector3(0, 0.3, 1.4), 0.0)
	events.clear()
	await press("interact")
	check(player.carried == c and c.get_parent() == carry_point, "carried, parented to the hands at once")
	check(events.any(func(e): return e[0] == "picked_up" and e[1] == c), "picked_up emitted")
	check(lit_count(c) == 0, "no glow while carried")
	# The lift follows the pickup bend. Render frame time varies by machine.
	await create_timer(load("res://scripts/interaction/carry_feel.gd").LIFT_TIME + 0.05).timeout
	# A small animal's basket is held a little up and out (careful carry, CarryFeel.BASKET_HOLD).
	var hold: Vector3 = load("res://scripts/interaction/carry_feel.gd").BASKET_HOLD
	check((c.position - hold).length() < 0.12, "eased into the hands (offset %.3f)" % (c.position - hold).length())
	check(Vector2(c.body_visual.position.x - c._rest_pos.x, c.body_visual.position.z - c._rest_pos.z).length() < 0.02, "the animal sits in its basket, not off to one side (%s)" % c.body_visual.position)
	await physics(3)
	check(player._drop_plan.get("ok", false), "room to put it down on open ground")
	await frames(3)
	var marker = player.get_node_or_null("DropMarker")
	check(marker != null and marker.visible, "ground marker shows while carrying")
	var expect: Vector3 = player._drop_plan.land
	print("   prompt: ", player._prompt, "  marker at ", marker.global_position if marker else null)
	events.clear()
	await press("interact")
	check(player.carried == null, "put down")
	check(events.any(func(e): return e[0] == "put_down" and e[1] == c), "put_down emitted")
	check(c.global_position.distance_to(expect) < 0.15, "landed where the marker was (%.3f off)" % c.global_position.distance_to(expect))
	var below: Vector3 = c.global_position + Vector3.UP * 0.5
	var ray := PhysicsRayQueryParameters3D.create(below, below + Vector3.DOWN * 2.0)
	ray.exclude = [c.get_rid(), player.get_rid()]
	var hit = player.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not hit.is_empty() and absf(hit.position.y - c.global_position.y) < 0.05, "sitting on the ground")
	# An animal is lowered gently (Carryable.PUT_DOWN_TIME), not dropped.
	await create_timer(load("res://scripts/interaction/carryable.gd").PUT_DOWN_TIME + 0.15).timeout
	var settled := true
	for n in FX.visual_children(c):
		settled = settled and not n.has_meta(&"_fx_pos_tween")
	check(settled, "drop easing finished")
	check(marker == null or not marker.visible, "marker hidden after putting down")
	if c.get("brain"):
		c.brain.settle()  # it had time to look about while it was lowered

	print("3. walls")
	await goto(c.global_position + Vector3(0, 0.3, 1.4), 0.0)
	# Mid-hop and pacing off to one side (a pen pose) when it is picked up.
	c.body_visual.position += Vector3(0.6, 0.0, 0.2)
	FX.hop(c.body_visual, 0.3, 0.6)
	await frames(5)
	await press("interact")
	check(player.carried == c, "picked up again")
	await frames(45)
	check(c.body_visual.position.distance_to(c._rest_pos) < 0.05, "picked up mid-hop off to one side: back in its basket (%s)" % c.body_visual.position)
	var p0: Vector3 = player.global_position
	# Wall face 1.05 in front: the usual spot is blocked, a closer one fits.
	var wall := make_wall(p0 + Vector3(0, 1.0, -1.15))
	await physics(3); await frames(2)
	print("   prompt with wall at 1.05: ", player._prompt)
	await press("interact")
	var flat: float = Vector2(c.global_position.x - p0.x, c.global_position.z - p0.z).length()
	check(player.carried == null and flat < 1.0, "nudged closer instead of into the wall (%.2f m)" % flat)
	check(c.global_position.z > p0.z - 1.05, "still on the player's side of the wall")
	# Wall face 0.75 in front: no room at all.
	await goto(c.global_position + Vector3(0, 0.3, 1.4), 0.0)
	await press("interact")
	check(player.carried == c, "picked up a third time")
	p0 = player.global_position
	wall.global_position = p0 + Vector3(0, 1.0, -0.85)
	await physics(3); await frames(2)
	check(player._prompt != "No room here", "no standing 'No room here' while walking: " + player._prompt)
	await press("interact")
	await physics(3); await frames(2)
	check(player._prompt == "No room here", "prompt says no room after E: " + player._prompt)
	check(player.carried == c and c.get_parent() == carry_point, "refused: still carrying")
	wall.queue_free()
	await physics(3); await frames(2)
	await press("interact")
	check(player.carried == null, "put down once the wall is gone")

	print("4. stations")
	var enc = ship.get_node("EnclosureA")
	var nook = enc.get_node("NookSpot")
	await goto(nook.global_position + Vector3(0, 0.3, 1.3), 0.0)
	check(player._focused == nook and lit_count(nook) > 0, "station in focus and glowing")
	events.clear()
	await press("interact")
	check(events.any(func(e): return e[0] == "interacted" and e[1] == nook), "interacted(station) emitted")
	enc.set_option("nook", "burrow")
	hud.close_options()
	var floats = nook.find_children("FloatText*", "Label3D", false, false)
	# Round 6 video review: a setting change only presses the station now.
	check(floats.is_empty(), "no floating words on a setting change (%d)" % floats.size())
	await create_timer(2.6).timeout
	await frames(2)
	check(nook.find_children("FloatText*", "Label3D", false, false).is_empty(), "floating text fades and goes away")

	print("5. people turn to face you")
	var wren = null
	await goto(Vector3(1.2, 8.2, 64), -PI / 2)
	wren = player._focused
	check(wren != null and wren.has_method("get_lines"), "archivist in focus")
	await press("interact")
	await frames(40)
	var to: Vector3 = player.global_position - wren.global_position
	to.y = 0.0
	var facing: Vector3 = -wren.global_basis.z
	check(facing.dot(to.normalized()) > 0.95, "archivist turned to face the player (%.2f)" % facing.dot(to.normalized()))
	await close_dialogue()

	print("6. reach up and down (round 3 playtest, B3)")
	var helm = ship.get_node("Helm")
	# On the sand right under the helm (ship-local y ~1.5 below a deck at 8).
	var under: Vector3 = helm.global_position
	under.y = 1.8
	await goto(under, ship.global_rotation.y)
	await physics(4)
	check(player._focused != helm, "no helm from the sand under the ship (focus: %s, %.1f m below)" % [player._focused, helm.global_position.y - player.global_position.y])
	check(not root.get_node("Net")._in_reach(player, helm), "and the host refuses an E from down there")
	var near_helm: Vector3 = helm.global_position + ship.global_basis.z * 1.3 + Vector3.UP * 0.3
	await goto(near_helm, ship.global_rotation.y)
	await physics(4)
	check(root.get_node("Net")._in_reach(player, helm), "standing at the wheel is in reach")
	check(player.in_vertical_reach(player.global_position + Vector3.UP * 2.0) and player.in_vertical_reach(player.global_position + Vector3.DOWN * 1.2),
		"a high shelf and an animal down a slope are still in reach")

	print("7. a focused thing that is freed (round 3 playtest, B10)")
	var prompt = hud.find_children("*", "", true, false).filter(func(n): return n.has_method("_anchor_point"))
	var gone := Node3D.new()
	scene.add_child(gone)
	player._focused = gone
	gone.free()  # freed this frame, as when a focused animal is removed
	if not prompt.is_empty():
		var at = prompt[0]._anchor_point()
		check(at is Vector3, "the prompt falls back to the player instead of a script error")
	else:
		check(false, "found the HUD prompt")

	print("FAILURES ", failures)
	quit()
