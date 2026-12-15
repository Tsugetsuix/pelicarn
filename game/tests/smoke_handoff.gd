extends SceneTree
# Pass the patient (scripts/player/handoff.gd, scripts/ship/basket_stand.gd):
# the basket stand aboard takes a carried small patient and frees your hands,
# one at a time, never makes it a pen patient, keeps it through a save; a
# friend (a second player here, peer 2) is offered the animal, only they can
# take it, only after it was offered, and only while in range; walking apart
# cancels; exactly one animal remains, with its injury intact.
#   godot --headless --path . --script res://tests/smoke_handoff.gd
var scene
var ship: Node3D
var player: CharacterBody3D
var failures := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func _initialize() -> void:
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://handoff_test_%d.json" % OS.get_process_id()
	root.get_node("Tutorial").reset()
	root.get_node("Tutorial").skipped = true
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func place(p: CharacterBody3D, at: Vector3) -> void:
	p.net_on_ship = false
	p.net_pos = at
	p.global_position = at


func puffins() -> Array:
	return get_nodes_in_group("creature").filter(func(c): return c.species_id == "puffin" and not c.is_queued_for_deletion())


func run() -> void:
	root.get_node("Wildlife").enabled = false
	ship = scene.get_node("Pelicarn")
	player = scene.get_node("Player")
	await frames(30)
	var stand: Node3D = ship.get_node_or_null("BasketStand")
	check(stand != null, "basket stand aboard")
	var c = puffins()[0]
	c.brain.settle()
	c.aided = true
	var injury: String = c.injury
	player.global_position = stand.global_position + ship.global_basis * Vector3(0, 0.3, 1.4)
	await frames(5)
	check(not stand.can_interact(player), "empty hands: nothing to rest")
	player.pick_up(c)
	await frames(3)
	check(player.carried == c, "carrying the puffin")
	check(stand.can_interact(player) and stand.get_prompt().contains("puffin"), "the stand offers to take it")
	stand.interact(player)
	await frames(30)
	check(player.carried == null, "hands free")
	check(stand.occupant() == c, "the puffin rests on the cushion")
	check(c.get_parent() == ship, "it travels with the ship")
	check(c.enclosure == null and c.state == c.State.WILD, "it is not a pen patient")
	# A second one can't go on top.
	var other := Node3D.new()
	other.add_to_group("creature")
	check(not stand.can_interact(player), "one at a time")
	other.queue_free()
	# Save and load: still on the stand.
	var saves = root.get_node("SaveGame")
	saves.save()
	saves.load_into(scene)
	await frames(20)
	var after: Array = puffins()
	check(after.size() == 1, "exactly one puffin after loading (%d)" % after.size())
	if after.size() >= 1:
		c = after[0]
		check(stand.occupant() == c, "loaded back onto the stand")
		check(c.injury == injury, "its injury is intact (%s)" % c.injury)
	# Pick it up again as usual.
	c.brain.settle()
	c.interact(player)
	await frames(3)
	check(player.carried == c, "picked up from the stand with E")

	# --- Handing over to a friend ---
	var friend: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	friend.name = "Player2"
	friend.set_multiplayer_authority(2)
	scene.add_child(friend)
	place(friend, player.global_position + ship.global_basis * Vector3(1.6, 0, 0))
	await frames(10)
	var hand_friend: Node3D = friend.get_node("Handoff")
	var hand_me: Node3D = player.get_node("Handoff")
	var H = load("res://scripts/player/handoff.gd")
	check(not hand_me.can_interact(player), "you can't hand it to yourself")
	check(hand_friend.can_interact(player), "carrying: E on an empty-handed friend")
	check(not hand_me.can_interact(friend), "the friend can't just grab it")
	hand_me.interact(friend)
	check(player.carried == c, "grabbing does nothing")
	hand_friend.interact(player)
	check(H.is_offered(player, friend), "offered to the friend")
	check(hand_me.can_interact(friend), "the friend can now take it")
	# A third player nearby can't take it.
	var third: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	third.name = "Player3"
	third.set_multiplayer_authority(3)
	scene.add_child(third)
	place(third, player.global_position + ship.global_basis * Vector3(-1.4, 0, 0))
	await frames(5)
	check(not hand_me.can_interact(third), "someone else can't take an offer meant for another")
	# Walking apart cancels.
	place(friend, player.global_position + ship.global_basis * Vector3(6.0, 0, 0))
	await frames(5)
	check(not H.is_offered(player, friend), "walking apart cancels the offer")
	place(friend, player.global_position + ship.global_basis * Vector3(1.6, 0, 0))
	await frames(5)
	hand_friend.interact(player)
	var ach := root.get_node("Achievements")
	hand_me.interact(friend)
	await frames(5)
	check(player.carried == null and friend.carried == c and c.carrier == friend, "the friend takes it in one step")
	check(puffins().size() == 1, "still exactly one puffin")
	check(c.injury == injury, "injury intact after the hand-over")
	check(not H.is_offered(player, friend), "the offer is used up")
	# While at the table it can't be handed over.
	c.in_treatment = true
	check(not hand_me.can_interact(friend), "not while it is being treated")
	c.in_treatment = false
	third.queue_free()
	friend.carried = null
	c.on_dropped(ship, friend.global_position, 0.0)
	friend.queue_free()
	await frames(5)
	finish()


func finish() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(root.get_node("SaveGame").save_path))
	print("TOTAL FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
