extends SceneTree
# Biscuit and the missing glove (scripts/ship/glove_story.gd): the routes stay
# on the deck and away from the helm and the rails; it never starts docked or
# during the guided opening, and does start on a voyage; Biscuit (the ship's
# cat) carries the glove, trots off when someone comes close and waits for
# them; the glove is hidden, can't be pulled out with full hands, goes in a
# pocket, only its owner takes it back (from that player), the spare glove
# then hangs over the workbench board; saves keep it (mid-chase loads as hidden).
#   godot --headless --path . --script res://tests/smoke_glove.gd
var scene
var ship: Node3D
var player: CharacterBody3D
var story: Node3D
var failures := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func _initialize() -> void:
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://glove_test_%d.json" % OS.get_process_id()
	root.get_node("Tutorial").reset()
	root.get_node("Tutorial").skipped = true
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func put_aboard(local: Vector3) -> void:
	player.global_position = ship.to_global(local + Vector3(0, 0.3, 0))
	player.velocity = Vector3.ZERO
	await frames(4)


func cat() -> Node3D:
	return scene.get_node_or_null("AmbientLife/ShipCat")


func run() -> void:
	root.get_node("Wildlife").enabled = false
	ship = scene.get_node("Pelicarn")
	player = scene.get_node("Player")
	await frames(30)
	story = ship.get_node_or_null("GloveStory")
	check(story != null, "glove story on the ship")
	if story == null:
		finish()
		return
	# Routes: on the deck, clear between corners, away from the helm and rails.
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var helm: Vector3 = ship.get_node("Helm").position
	for id in story.ORDER:
		var pts: Array = [story.START]
		pts.append_array(story.SPOTS[id].route)
		var on_deck := true
		var clear := true
		var safe := true
		for i in pts.size():
			var lp: Vector3 = pts[i]
			var g: Vector3 = ship.to_global(lp)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(g + Vector3(0, 1, 0), g - Vector3(0, 1, 0)))
			if hit.is_empty() or absf((hit.position as Vector3).y - g.y) > 0.3:
				on_deck = false
			if absf(lp.x) > 7.0 or Vector2(lp.x - helm.x, lp.z - helm.z).length() < 2.0:
				safe = false
			if i > 0:
				var q := PhysicsRayQueryParameters3D.create(ship.to_global(pts[i - 1] + Vector3(0, 0.35, 0)), ship.to_global(lp + Vector3(0, 0.35, 0)))
				q.exclude = [player.get_rid()]
				if not space.intersect_ray(q).is_empty():
					clear = false
		check(on_deck, "%s: every corner of the route is on the deck" % id)
		check(clear, "%s: nothing in the way between corners" % id)
		check(safe, "%s: away from the rails and the helm" % id)
		var at: Vector3 = story.SPOTS[id].at
		var g2 := ship.to_global(Vector3(at.x, 8.0, at.z))
		var hit2 := space.intersect_ray(PhysicsRayQueryParameters3D.create(g2 + Vector3(0, 1.2, 0), g2 - Vector3(0, 1, 0)))
		check(not hit2.is_empty(), "%s: the hiding place is over the deck" % id)
	# Never docked, never during the opening.
	await put_aboard(Vector3(0, 8, 2))
	check(not story._can_start(), "doesn't start while docked")
	ship.traveling = true
	check(story._can_start(), "can start on a voyage with someone aboard")
	var g := Node3D.new()
	g.add_to_group("wren_guide")
	scene.add_child(g)
	check(not story._can_start(), "not while Wren leads the opening")
	g.queue_free()
	await frames(2)
	story._fly = story.VOYAGE_DELAY - 0.05
	await frames(10)
	check(story.stage == "stolen", "Biscuit takes the glove some time into a voyage")
	ship.traveling = false
	story.start("boot")
	await put_aboard(Vector3(0, 8, -6))
	await frames(30)
	var c := cat()
	check(c != null, "the ship's cat is there")
	if c:
		var cl: Vector3 = ship.to_local(c.global_position)
		check(Vector2(cl.x - story.START.x, cl.z - story.START.z).length() < 0.4, "he waits mid-deck with it")
		check(c._glove.visible, "glove in his mouth")
	# Walk up: he trots off and waits at the first corner.
	await put_aboard(story.START + Vector3(1.2, 0, 1.0))
	await frames(5)
	check(story.stage == "fleeing", "getting close sends him off")
	await put_aboard(Vector3(4, 8, -6))
	await frames(240)
	check(story.stage == "fleeing" and story.leg == 0 and story.t >= 1.0, "he looks back and waits at the first corner")
	var route: Array = story._route()
	for k in 3:
		var p: Vector3 = route[mini(story.leg + 1, route.size() - 1)]
		await put_aboard(p + Vector3(0.8, 0, 0.8))
		await frames(240)
		if story.stage == "hidden":
			break
	check(story.stage == "hidden", "following him to the end: the glove is hidden")
	var hide: Node3D = story.get_node("Hide_boot")
	check(story._hides.boot.visible, "the glove sticks out of the boot")
	check(not story._hides.hammock.visible and not story._hides.basket.visible, "and nowhere else")
	await frames(20)
	if c:
		check(not c._glove.visible, "Biscuit no longer has it")
	# Hands full: can't pull it out.
	var box := Node3D.new()
	scene.add_child(box)
	player.carried = box
	check(not hide.can_interact(player), "hands full: can't pull it out")
	player.carried = null
	box.queue_free()
	check(hide.can_interact(player), "empty hands: can")
	# Save mid-story (hidden) and load.
	var saves = root.get_node("SaveGame")
	saves.save()
	hide.interact(player)
	check(story.stage == "pocketed" and story.holder == 1, "in your pocket")
	check(not story._hides.boot.visible, "gone from the boot")
	var nell: Node = ship.get_node("Nell")
	var bo: Node = ship.get_node("Galley/Bo")
	check(nell.get_prompt().contains("glove"), "Nell's prompt offers the glove")
	check(not bo.get_prompt().contains("glove"), "Bo's doesn't")
	bo.interact(player)
	check(story.stage == "pocketed", "talking to Bo keeps it")
	var ach := root.get_node("Achievements")
	ach.earned.erase("paws_off")
	nell.interact(player)
	check(story.stage == "done", "Nell gets it back")
	check(story._spare.visible, "her spare glove hangs over the workbench board")
	check(story._spare.global_position.y > ship.to_global(Vector3(0, 8, 0)).y + 1.5, "above the bench (%.1f m up)" % (story._spare.global_position.y - ship.to_global(Vector3(0, 8, 0)).y))
	check(ach.earned.has("paws_off"), "Paws Off earned")
	# Done stays done: no second story.
	ship.traveling = true
	story._fly = 999.0
	await frames(5)
	check(story.stage == "done", "only once per save")
	ship.traveling = false
	# Load the save from when it was hidden.
	story.from_dict((JSON.parse_string(FileAccess.get_file_as_string(saves.save_path)) as Dictionary).get("glove", {}))
	check(story.stage == "hidden" and story.spot == "boot", "the save brings it back hidden in the boot (%s, %s)" % [story.stage, story.spot])
	story.from_dict({"stage": "fleeing", "spot": "basket"})
	check(story.stage == "hidden" and story._hides.basket.visible, "mid-chase saves load with the glove hidden")
	story.from_dict({})
	check(story.stage == "idle", "an old save has no story yet")
	finish()


func finish() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(root.get_node("SaveGame").save_path))
	print("TOTAL FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
