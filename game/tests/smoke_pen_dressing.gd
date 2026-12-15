extends SceneTree
# Headless check of the pen dressing (round 7 fix 17, scripts/ship/pen_dressing.gd):
# every species maps to a ground cover, a puffin pen and a seal pen and a
# hedgehog pen differ, the nook and basin settings change their corners, an
# empty pen is dressed but plain, nothing tall stands on the stations, the
# doorway or the middle, there is no collision, the build is the same every
# time, and E still reaches the stations. Run from the game folder:
#   godot --headless --path . --script res://tests/smoke_pen_dressing.gd
var scene; var player; var ship
var failures := 0
var DB = load("res://scripts/data/pen_habitats_db.gd")


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func _initialize():
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://pelicarn_save.json"))
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn")
	run.call_deferred()


func frames(n):
	for i in n: await process_frame


func kinds(d: Node, part: String) -> Array:
	var out: Array = []
	for p: Dictionary in d.pieces:
		if p.part == part and p.has("what"):
			out.append(p.what)
	out.sort()
	return out


func looks(d: Node) -> Array:
	var out: Array = []
	for p: Dictionary in d.pieces:
		if p.part == "patch":
			out.append(p.look)
	return out


## A patient of `id` settled in `enc` (no catching: straight into care).
func admit(id: String, enc: Node3D) -> Node3D:
	var c = load("res://scenes/props/injured_%s.tscn" % id).instantiate()
	scene.add_child(c)
	await frames(2)
	c.global_position = enc.to_global(Vector3(0.5, 0.1, 0.5))
	c.enclosure = enc
	c.state = 1
	return c


## Every rule a built dressing must keep.
func check_layout(enc: Node3D, d: Node, label: String) -> void:
	check(d.skipped.is_empty(), "%s: nothing had to be left out %s" % [label, d.skipped])
	var stations := {}
	for n in ["FeedingBowl", "Basin", "NookSpot", "LampPost"]:
		var s: Node3D = enc.get_node(n)
		stations[n] = Vector2(s.position.x, s.position.z)
	var bad: Array = []
	for p: Dictionary in d.pieces:
		if p.part == "patch":
			continue
		var at: Vector2 = p.at
		if absf(at.x) > 5.3 or absf(at.y) > 5.2:
			bad.append("%s outside the glass" % p.name)
		if absf(at.x) < 2.3 and at.y < -2.5:
			bad.append("%s in the doorway" % p.name)
		if p.h <= DB.LOW or str(p.get("what", "")).begins_with("lily_pads"):
			continue
		for n in stations:
			if at.distance_to(stations[n]) < 0.6:
				bad.append("%s on the %s" % [p.name, n])
		if absf(at.x) < 2.6 and at.y > -2.6 and at.y < 3.0:
			bad.append("%s in the middle of the floor" % p.name)
		# Taller than a step: only in the nook or basin corner, or by the glass.
		if p.h > DB.WALK_MAX:
			var by_glass: bool = absf(at.x) > 4.5 or at.y > 4.3
			var corner: bool = at.distance_to(stations.Basin) < 1.7 or at.distance_to(Vector2(3.5, 3.6)) < 2.0
			if not (by_glass or corner):
				bad.append("%s is %.2f m high where people walk" % [p.name, p.h])
	check(bad.is_empty(), "%s: bowl, basin, nook, lamp, doorway and middle stay clear %s" % [label, bad])
	var bodies := d.find_children("*", "CollisionObject3D", true, false).size() + d.find_children("*", "CollisionShape3D", true, false).size()
	check(bodies == 0, "%s: the dressing has no collision" % label)
	var draws := d.find_children("*", "GeometryInstance3D", true, false).size()
	check(draws <= 40, "%s: cheap (%d mesh nodes)" % [label, draws])


func run():
	await frames(10)
	var t = root.get_node_or_null("Tutorial")
	if t and t.has_method("skip"):
		t.skip()
	root.get_node("Wildlife").enabled = false
	print("1. every species has a ground cover")
	var missing: Array = []
	for id in SpeciesDB.all_ids():
		if not DB.GROUNDS.has(DB.ground_for(id)):
			missing.append(id)
	check(missing.is_empty(), "all %d species map to a ground %s" % [SpeciesDB.all_ids().size(), missing])
	check(DB.ground_for("puffin") == "turf", "puffin: turf (Puffin Isle)")
	check(DB.ground_for("grey_seal") == "shingle", "grey seal: shingle (northern cliffs)")
	check(DB.ground_for("hedgehog") == "leaf_litter", "hedgehog: leaf litter (Bramble Isle)")
	check(DB.ground_for("eider") == "turf", "eider: turf (ground nester on the cliffs)")
	check(DB.ground_for("green_turtle") == "sand", "green turtle: sand")
	check(DB.ground_for("ibex_kid") == "snow", "ibex kid: snow")
	check(DB.ground_for("") == "straw", "empty pen: straw")
	for g in DB.GROUNDS:
		check(DB.PATCHES.has(DB.GROUNDS[g].patch), "ground %s has a patch look" % g)

	print("2. an empty pen is dressed, but plain")
	var enc: Node3D = ship.get_node("EnclosureA")
	var d = enc.get_node("PenDressing")
	for c in get_nodes_in_group("creature"):
		if c.enclosure == enc:
			c.enclosure = null
	d.refresh()
	check(d.ground_kind == "straw", "empty pen: straw bed")
	var empty_count: int = d.pieces.size()
	check(empty_count >= 4, "empty pen is not bare (%d pieces)" % empty_count)
	check_layout(enc, d, "empty")

	print("3. a puffin pen")
	enc.set_option("nook", "burrow", true)
	enc.set_option("basin", "sea", true)
	var puffin = await admit("puffin", enc)
	d.refresh()
	check(d.ground_kind == "turf" and "turf" in looks(d), "puffin pen: turf patch")
	check("turf_mound" in kinds(d, "nook"), "burrow nook: a turf mound beside it")
	check("earth" in looks(d), "burrow nook: an earth bed")
	check("kelp" in kinds(d, "basin") and "wet_pebbles" in looks(d), "seawater basin: wet pebbles and kelp")
	check("sea_thrift" in kinds(d, "ground") or "grass_tuft_a" in kinds(d, "ground"), "turf: tufts and thrift")
	check_layout(enc, d, "puffin")
	var puffin_kinds: Array = kinds(d, "ground") + kinds(d, "clutter") + kinds(d, "nook") + kinds(d, "basin")
	var puffin_looks: Array = looks(d)
	# The same build every time (every machine builds its own).
	var before: Array = []
	for p: Dictionary in d.pieces:
		before.append("%s %s %.3f" % [p.name, p.at, p.h])
	d.ground_kind = ""; d.nook_kind = ""; d.basin_kind = ""
	d.refresh()
	var after: Array = []
	for p: Dictionary in d.pieces:
		after.append("%s %s %.3f" % [p.name, p.at, p.h])
	before.sort(); after.sort()
	check(before == after, "rebuilding gives the same pen (%d pieces)" % after.size())
	var with_puffin: int = d.pieces.size()
	check(with_puffin > empty_count, "a patient's pen is fuller than an empty one (%d > %d)" % [with_puffin, empty_count])

	print("4. E still reaches the stations")
	for n in ["Basin", "NookSpot", "FeedingBowl"]:
		var s: Node3D = enc.get_node(n)
		var towards: Vector3 = (Vector3(0, 0, 0.5) - s.position).normalized()
		player.global_position = enc.to_global(s.position + towards * 1.1 + Vector3(0, 0.2, 0))
		player.velocity = Vector3.ZERO
		var look: Vector3 = enc.to_global(s.position) - player.global_position
		player.get_node("Visual").global_rotation = Vector3(0, atan2(-look.x, -look.z), 0)
		player.get_node("CameraPivot").global_rotation = Vector3(deg_to_rad(-25), atan2(-look.x, -look.z), 0)
		await frames(8)
		var f = player.get("_focused")
		check(f == s, "%s: E is on it (focused %s)" % [n, f.name if f else "nothing"])

	print("5. settings change the corners")
	enc.set_option("nook", "leaves", true)
	enc.set_option("basin", "fresh", true)
	d.refresh()
	check("leaf_heap" in kinds(d, "nook") and "leaves" in looks(d), "leaf pile nook: a heap and a leaf bed")
	check("reeds_clump" in kinds(d, "basin") and "lily_pads_small" in kinds(d, "basin") and "moss" in looks(d), "fresh water: reeds, lily pads, moss")
	enc.set_option("basin", "empty", true)
	d.refresh()
	check(kinds(d, "basin").is_empty() and enc.get_node("PenDressing/Basin").get_child_count() == 0, "empty basin: nothing round it")
	for n in enc.OPTIONS.nook:
		enc.set_option("nook", n, true)
		d.refresh()
		check(d.nook_kind == n and d.skipped.is_empty(), "nook %s builds cleanly %s" % [n, d.skipped])
	for b in enc.OPTIONS.basin:
		enc.set_option("basin", b, true)
		d.refresh()
		check(d.basin_kind == b and d.skipped.is_empty(), "basin %s builds cleanly %s" % [b, d.skipped])
	check_layout(enc, d, "every setting")

	print("6. a seal pen and a hedgehog pen look different")
	puffin.enclosure = null
	puffin.queue_free()
	await frames(2)
	var seal = await admit("grey_seal", enc)
	enc.set_option("nook", "sand_haulout", true)
	enc.set_option("basin", "pool_sea", true)
	d.refresh()
	check(d.ground_kind == "shingle" and "shingle" in looks(d), "seal pen: shingle")
	check("slab" in kinds(d, "nook") and "sand_bed" in looks(d), "sand haul-out: a slab on sand")
	var seal_kinds: Array = kinds(d, "ground") + kinds(d, "clutter") + kinds(d, "nook") + kinds(d, "basin")
	check(looks(d) != puffin_looks and seal_kinds != puffin_kinds, "seal pen differs from the puffin pen")
	check_layout(enc, d, "seal")
	seal.enclosure = null
	seal.queue_free()
	await frames(2)
	var hog = await admit("hedgehog", enc)
	enc.set_option("nook", "leaves", true)
	enc.set_option("basin", "fresh", true)
	d.refresh()
	check(d.ground_kind == "leaf_litter" and "log" in kinds(d, "clutter"), "hedgehog pen: leaf litter and a log")
	check_layout(enc, d, "hedgehog")
	print("7. every ground builds cleanly")
	for id in ["eider", "herring_gull", "green_turtle", "roadrunner", "ibex_kid", "cloudgrazer", "mallard"]:
		hog.species_id = id
		d.refresh()
		check(d.ground_kind == DB.ground_for(id), "%s: %s" % [id, d.ground_kind])
		check_layout(enc, d, id)
	hog.enclosure = null
	d.refresh()
	check(d.ground_kind == "straw", "patient gone: back to fresh straw")
	print("FAILURES ", failures)
	quit()
