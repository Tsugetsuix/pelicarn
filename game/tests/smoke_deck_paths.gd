extends SceneTree
# Round 6 (Romke couldn't reach the back deck): every place a player needs on
# Pelicarn's deck can be walked to from the foredeck, with and without the aft
# deck built. Flood-fills a 0.25 m grid of ship-local deck spots with a
# player-sized capsule, then checks each target has a reached spot nearby.
#   godot --headless --path . --script res://tests/smoke_deck_paths.gd [-- map]
var failures := 0
const STEP := 0.25
const NEAR := 1.3  # a target counts as reached with a walkable spot this close

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func _initialize() -> void:
	var saves: Node = root.get_node("SaveGame")
	saves.save_path = "user://deckpaths_%d.json" % OS.get_process_id()
	var scene: Node = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	run.call_deferred(scene)

func run(scene: Node) -> void:
	for i in 30: await physics_frame
	var ship: Node3D = scene.get_node("Pelicarn")
	var progress: Node = root.get_node("Progress")
	progress.supplies = 9999
	progress.reputation = 99
	progress.build("enclosure_2")
	progress.build("galley")
	for i in 20: await physics_frame
	var main_targets := {
		"helm": "Helm", "hammock": "Hammock", "pen A": "EnclosureA", "pen B": "EnclosureB",
		"pen A food crate": "EnclosureA/FoodCrate", "pen B food crate": "EnclosureB/FoodCrate",
		"workbench": "Workbench", "galley": "Galley", "pump": "Pump",
	}
	var reached := flood(ship, 56.5)
	for t in main_targets:
		check_target(ship, reached, t, main_targets[t])
	for cab in ["CrewCabins/Cabin0", "CrewCabins/Cabin1", "CrewCabins/Cabin2", "CrewCabins/Cabin3"]:
		check_target(ship, reached, cab, cab)
	for id in ["enclosure_3", "sick_bay", "map_room"]:
		progress.build(id)
	for i in 20: await physics_frame
	reached = flood(ship, 87.0)
	var aft_targets := {
		"pen C": "EnclosureC", "pen C food crate": "EnclosureC/FoodCrate",
		"sick bay": "SickBay", "map room": "MapRoom",
	}
	for t in aft_targets:
		check_target(ship, reached, t, aft_targets[t])
	var far := 0.0
	for k: Vector2i in reached:
		far = maxf(far, k.y * STEP)
	print("   furthest aft reached: ship z %.2f" % far)
	check(far > 83.0, "the aft rail can be reached with the aft deck built")
	print("FAILURES %d" % failures)
	quit(1 if failures > 0 else 0)

## Ship-local cells (x, z in STEP units) a player can stand in, flood-filled
## from the foredeck.
func flood(ship: Node3D, z_max: float) -> Dictionary:
	var space := ship.get_world_3d().direct_space_state
	var players: Array[RID] = []
	for p in get_nodes_in_group("player"):
		players.append((p as CollisionObject3D).get_rid())
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.4
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.exclude = players
	var free := {}
	var lines: Array[String] = []
	for zi in range(int(-6.0 / STEP), int(z_max / STEP)):
		var line := "%6.2f " % (zi * STEP)
		for xi in range(int(-10.0 / STEP), int(10.0 / STEP) + 1):
			var from := ship.to_global(Vector3(xi * STEP, 14.0, zi * STEP))
			var rq := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -10, 0))
			rq.exclude = players
			var hit := space.intersect_ray(rq)
			var ch := " "
			if not hit.is_empty() and ship.to_local(hit.position).y > 7.0:
				q.transform = Transform3D(Basis(), Vector3(from.x, (hit.position as Vector3).y + 1.05, from.z))
				if space.intersect_shape(q, 1).is_empty():
					free[Vector2i(xi, zi)] = true
					ch = "."
				else:
					ch = "#"
			line += ch
		lines.append(line)
	if "map" in OS.get_cmdline_user_args():
		for l in lines:
			print(l)
	var start := Vector2i(0, int(2.0 / STEP))
	var seen := {}
	if free.has(start):
		seen[start] = true
	var todo: Array[Vector2i] = []
	if free.has(start):
		todo.append(start)
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if free.has(n) and not seen.has(n):
				seen[n] = true
				todo.append(n)
	check(not seen.is_empty(), "the foredeck start spot is free (z %.1f)" % (z_max))
	return seen

func check_target(ship: Node3D, reached: Dictionary, label: String, path: String) -> void:
	var n := ship.get_node_or_null(path) as Node3D
	if n == null:
		check(false, "%s exists (%s)" % [label, path])
		return
	var at := ship.to_local(n.global_position)
	var best := INF
	var r := int(ceil(NEAR / STEP)) + 1
	var c := Vector2i(roundi(at.x / STEP), roundi(at.z / STEP))
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var k := c + Vector2i(dx, dz)
			if reached.has(k):
				best = minf(best, Vector2(k.x * STEP - at.x, k.y * STEP - at.z).length())
	check(best <= NEAR, "a player can walk to the %s (nearest spot %.2f m)" % [label, best])
