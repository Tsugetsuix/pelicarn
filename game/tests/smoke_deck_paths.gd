extends SceneTree
# Round 6 (Romke couldn't reach the back deck): every place a player needs on
# Pelicarn's deck can be walked to from the foredeck, with and without the aft
# deck built. Flood-fills a 0.125 m grid of ship-local deck spots with a
# player-sized capsule, then checks each target has a reached spot nearby.
# Round 7 (video 2:10-2:18, the player got over the rail by the paint locker
# and the camera went inside the hull): no reachable spot may be on or over
# the rail line (|x| past the rail's inner face, or past the stern rail), and
# the third-person camera of a player at the rail by the locker never ends up
# inside the hull, whichever way they look.
#   godot --headless --path . --script res://tests/smoke_deck_paths.gd [-- map]
var failures := 0
## Grid step (m). Round 7: finer than before (0.25), since the walkways past
## the cabins are only ~0.96 m wide and the flood no longer crosses roofs.
const STEP := 0.125
const NEAR := 1.3  # a target counts as reached with a walkable spot this close
## Highest step up between neighbouring spots a player can make (a jump is
## ~1.27 m); anything taller only connects downwards.
const MAX_RISE := 1.3
## A spot is standable when the ground under it is flatter than this (the
## player's floor_max_angle is 45 degrees).
const FLOOR_NORMAL_Y := 0.7
## The rail's inner face (ship-local |x|); nothing reachable may stand past it.
const RAIL_INNER := 7.7
## How far past the rail's inner face the side check looks (to just past the
## hull's skin at 8.32; the wings' colliders start beyond it), and past the
## stern rail.
const SIDE_BAND := 0.75
const STERN_BAND := 1.6
## Rays start this high (ship-local y), under the pen and cabin roofs but over
## anything a player could climb onto from the deck (deck 8 + jump + step).
const RAY_TOP := 10.7

## Every spot a player could stand on (flat enough, room for the capsule),
## reached or not, from the last flood: cell -> standing height.
var standable := {}

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func _initialize() -> void:
	var saves: Node = root.get_node("SaveGame")
	saves.save_path = "user://deckpaths_%d.json" % OS.get_process_id()
	root.get_node("Wildlife").set("enabled", false)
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
		"workbench": "Workbench", "galley": "Galley", "pump": "Pump", "paint locker": "PaintLocker",
	}
	var reached := flood(ship, 56.5)
	for t in main_targets:
		check_target(ship, reached, t, main_targets[t])
	for cab in ["CrewCabins/Cabin0", "CrewCabins/Cabin1", "CrewCabins/Cabin2", "CrewCabins/Cabin3"]:
		check_target(ship, reached, cab, cab)
	check_rail_line(reached, 55.7, "main deck")
	await check_camera(scene, ship)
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
	check_rail_line(reached, 85.7, "with the aft deck")
	print("FAILURES %d" % failures)
	quit(1 if failures > 0 else 0)

## Ship-local cells (x, z in STEP units) a player can stand in, flood-filled
## from the foredeck. Values are the standing height (ship-local y).
func flood(ship: Node3D, z_max: float) -> Dictionary:
	var space := ship.get_world_3d().direct_space_state
	var players: Array[RID] = []
	for p in get_nodes_in_group("player"):
		players.append((p as CollisionObject3D).get_rid())
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4  # the player's own capsule (player.tscn)
	cap.height = 1.4
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.exclude = players
	var free := {}
	var lines: Array[String] = []
	for zi in range(int(-8.0 / STEP), int(z_max / STEP) + 4):
		var line := "%6.2f " % (zi * STEP)
		for xi in range(int(-10.0 / STEP), int(10.0 / STEP) + 1):
			var from := ship.to_global(Vector3(xi * STEP, RAY_TOP, zi * STEP))
			var rq := PhysicsRayQueryParameters3D.create(from, from + ship.global_basis.y * -6.0)
			rq.exclude = players
			var hit := space.intersect_ray(rq)
			var ch := " "
			if not hit.is_empty() and ship.to_local(hit.position).y > 7.0:
				var up := (ship.global_basis.inverse() * (hit.normal as Vector3)).y
				q.transform = Transform3D(Basis(), Vector3(from.x, (hit.position as Vector3).y + 1.05, from.z))
				if up < FLOOR_NORMAL_Y:
					ch = "/"  # too steep to stand on (a rail cap)
				elif space.intersect_shape(q, 1).is_empty():
					free[Vector2i(xi, zi)] = ship.to_local(hit.position).y
					ch = "."
				else:
					ch = "#"
			line += ch
		lines.append(line)
	standable = free
	var start := Vector2i(0, int(2.0 / STEP))
	var seen := {}
	var todo: Array[Vector2i] = []
	if free.has(start):
		seen[start] = free[start]
		todo.append(start)
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if free.has(n) and not seen.has(n) and float(free[n]) - float(free[c]) <= MAX_RISE:
				seen[n] = free[n]
				todo.append(n)
	if "map" in OS.get_cmdline_user_args():
		# The map: "o" reached, "." free but not reached (too high, cut off),
		# "#" blocked, "/" too steep.
		var zi0 := int(-8.0 / STEP)
		for li in lines.size():
			var l := lines[li]
			var chars := l.substr(7)
			var out := l.substr(0, 7)
			for ci in chars.length():
				var k := Vector2i(ci + int(-10.0 / STEP), li + zi0)
				out += "o" if seen.has(k) else chars[ci]
			print(out)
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

## Round 7: nothing a player could stand on is on or past the side rails or
## the stern rail (any standable spot, not only the flood's: from a crate top a
## player steps across onto the rail, which the 2D flood can't follow).
func check_rail_line(reached: Dictionary, stern_z: float, label: String) -> void:
	var over: Array[String] = []
	for k: Vector2i in standable:
		var x := k.x * STEP
		var z := k.y * STEP
		var side := absf(x) > RAIL_INNER - 0.01 and absf(x) < RAIL_INNER + SIDE_BAND
		var stern := z > stern_z and z < stern_z + STERN_BAND and absf(x) < RAIL_INNER + SIDE_BAND
		if side or stern:
			over.append("(%.2f, %.2f, %.2f)%s" % [x, float(standable[k]), z, " reached" if reached.has(k) else ""])
	over.sort()
	var sample: Array[String] = over.slice(0, 5)
	if over.size() > 10:
		sample.append_array(over.slice(over.size() / 2, over.size() / 2 + 3))
		sample.append_array(over.slice(over.size() - 3))
	check(over.is_empty(), "%s: nowhere to stand on or over the rail line (%d: %s)" % [label, over.size(), ", ".join(sample)])

## Round 7: a player at the starboard rail by the paint locker (and on the
## crates beside it) turns the camera all round; the camera must never be
## inside the hull. Inside = below the deck and an odd number of hull
## surfaces between the camera and the open air beside the ship (a copy of
## the hull mesh on a test-only physics layer).
func check_camera(scene: Node, ship: Node3D) -> void:
	var player: CharacterBody3D = scene.get_node("Player")
	var mi := ship.get_node("Model").find_child("Pelicarn_mesh", true, false) as MeshInstance3D
	check(mi != null, "found the hull mesh")
	if mi == null:
		return
	const TEST_LAYER := 1 << 26
	var body := StaticBody3D.new()
	body.name = "TestHullVolume"
	body.collision_layer = TEST_LAYER
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := mi.mesh.create_trimesh_shape() as ConcavePolygonShape3D
	shape.backface_collision = true
	cs.shape = shape
	body.add_child(cs)
	mi.add_child(body)
	for i in 3: await physics_frame
	var space := ship.get_world_3d().direct_space_state
	var arm := player.get_node("CameraPivot/SpringArm3D") as SpringArm3D
	var cam := arm.get_node("Camera3D") as Camera3D
	var pivot := player.get_node("CameraPivot") as Node3D
	# [label, ship-local spot, stands on the deck]. The last two are a player
	# dropping past the ship's side (a glide-off, or gliding by): the camera
	# behind them must stop at the hull's skin.
	var spots := [
		["at the rail aft of the locker", Vector3(7.2, 8.3, 12.6), true],
		["at the rail forward of the crates", Vector3(7.2, 8.3, 6.3), true],
		["on the crates beside the locker", Vector3(7.0, 9.3, 8.3), true],
		["at the port rail", Vector3(-7.2, 8.3, 12.0), true],
		["dropping past the side below the locker", Vector3(8.95, 6.5, 11.0), false],
		["dropping past the bow glide-off gap", Vector3(-8.95, 6.5, -6.6), false],
	]
	for spec in spots:
		var label: String = spec[0]
		var at: Vector3 = spec[1]
		var on_deck: bool = spec[2]
		player.global_position = ship.to_global(at)
		player.velocity = Vector3.ZERO
		for i in 20: await physics_frame
		var inside: Array[String] = []
		for yaw_i in 12:
			for pitch in [-1.1, -0.6, -0.2, 0.2, 0.6, 1.0]:
				var yaw := ship.global_rotation.y + yaw_i * TAU / 12.0
				if not on_deck:
					player.global_position = ship.to_global(at)
					player.velocity = Vector3.ZERO
				pivot.global_rotation = Vector3(pitch, yaw, 0.0)
				for i in (4 if not on_deck else 8): await physics_frame
				var p := ship.to_local(cam.global_position)
				if _inside_hull(space, ship, p, TEST_LAYER):
					inside.append("yaw %d pitch %.1f at %s" % [yaw_i * 30, pitch, str(p.snapped(Vector3.ONE * 0.05))])
		check(inside.is_empty(), "camera %s stays outside the hull (%d inside: %s)" % [label, inside.size(), "; ".join(inside.slice(0, 3))])
		if on_deck:
			check(ship.is_aboard(player) and absf(ship.to_local(player.global_position).x) < RAIL_INNER,
				"the player %s is still on deck (%s)" % [label, str(ship.to_local(player.global_position).snapped(Vector3.ONE * 0.05))])
	pivot.rotation = Vector3.ZERO
	body.queue_free()

## Counts the hull mesh's surfaces crossed going straight out sideways from
## ship-local `p` to open air: odd = inside. Only below the deck's top.
func _inside_hull(space: PhysicsDirectSpaceState3D, ship: Node3D, p: Vector3, layer: int) -> bool:
	if p.y > 7.95:
		return false
	var side := 1.0 if p.x >= 0.0 else -1.0
	var from := ship.to_global(p)
	var to := ship.to_global(Vector3(side * 25.0, p.y, p.z))
	var crossings := 0
	for i in 12:
		var rq := PhysicsRayQueryParameters3D.create(from, to, layer)
		rq.hit_back_faces = true
		var hit := space.intersect_ray(rq)
		if hit.is_empty():
			break
		crossings += 1
		from = (hit.position as Vector3) + (to - from).normalized() * 0.01
	return crossings % 2 == 1
