extends SceneTree
# Creature natures (personalities) and wild group life. Run from game/:
#   godot --headless --path . --script res://tests/smoke_natures.gd
# Prints PASS/FAIL lines and "FAILURES N".
var scene; var player; var ship
var Ev; var Clock; var Wild; var Keep
var failures := 0
var Natures; var DB

func check(ok: bool, what: String) -> void:
	print("%s %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		failures += 1

func _initialize():
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://natures_test_%d.json" % OS.get_process_id()
	Wild = root.get_node("Wildlife")
	Wild.enabled = false
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn")
	Ev = root.get_node("Events"); Clock = root.get_node("GameClock"); Keep = root.get_node("Keepsakes")
	Natures = load("res://scripts/data/creature_natures.gd")
	DB = load("res://scripts/data/species_db.gd")
	Ev.message.connect(func(t): print("  [msg] ", t))
	run.call_deferred()

func physics(n: int):
	for i in n:
		await physics_frame

func seconds(s: float):
	await physics(int(s * 60.0))

func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func ground_y(x: float, z: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 40, z), Vector3(x, -10, z))
	var excl: Array[RID] = []
	for g in ["creature", "wildlife", "player"]:
		for n in get_nodes_in_group(g):
			excl.append(n.get_rid())
	q.exclude = excl
	var hit = scene.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else 0.0

## A healthy wild animal of a species at (x, z), with a nature.
func wild(species: String, x: float, z: float, nature: String):
	var c = load("res://scenes/props/injured_%s.tscn" % species).instantiate()
	c.wild_healthy = true
	c.position = Vector3(x, ground_y(x, z), z)
	scene.add_child(c)
	c.found_position = c.global_position
	c.nature = nature
	c.brain._social_cd = 0.0
	c.brain.settle(0.0)
	c.brain.calm_timer = 0.0
	return c

func puffin():
	for n in get_nodes_in_group("creature"):
		if n.species_id == "puffin":
			return n
	return null

func run():
	await physics(10)
	Clock.skip_to_hour(10.0)
	await physics(3)

	print("1. every creature gets a nature")
	var counts := {}
	for i in 300:
		var n: String = Natures.pick("puffin")
		counts[n] = int(counts.get(n, 0)) + 1
	check(counts.size() == Natures.NATURES.size() and not counts.has(""), "all natures turn up: " + str(counts))
	check(Natures.pick("hollowhorn") == "", "legendaries have no nature")
	var c = puffin()
	check(c != null and c.nature in Natures.NATURES, "the puffin patient has a nature: " + str(c.nature if c else ""))
	for fam in load("res://scripts/data/creature_families.gd").FAMILIES:
		check(Natures.SOCIAL.has(fam), "family %s has group behaviour data" % fam)

	print("2. natures change the wild numbers")
	c.nature = ""
	var base: Dictionary = c.brain.p.duplicate()
	c.nature = "shy"
	check(c.brain.p.notice_radius > base.notice_radius, "shy hears you from further (%.1f > %.1f)" % [c.brain.p.notice_radius, base.notice_radius])
	c.nature = "greedy"
	check(c.brain.p.lure >= 0.6 and c.brain.p.lure > base.lure, "greedy comes for treats (lure %.2f)" % c.brain.p.lure)
	c.nature = "brave"
	check(c.brain.p.notice_radius < base.notice_radius, "curious lets you closer")
	c.nature = "grumpy"
	c.brain.settle()
	var w_grumpy: float = c.brain.wriggle_on_pickup()
	c.nature = "sleepy"
	var w_sleepy: float = c.brain.wriggle_on_pickup()
	check(w_grumpy > w_sleepy, "grumpy squirms more than sleepy (%.2f vs %.2f)" % [w_grumpy, w_sleepy])

	print("3. care: what helps each nature heal")
	var enc = ship.get_node("EnclosureA")
	c.brain.settle()
	player.pick_up(c)
	await physics(3)
	player.global_position = enc.global_position + Vector3(0, 0.3, 2.0)
	await physics(4)
	player.drop()
	await physics(4)
	if c.enclosure != enc:
		c.reparent(ship)
		c.global_position = enc.global_position + Vector3(0, 0.2, 0)
		c.enclosure = enc
		c.state = 1
	for need_id in DB.need_ids("puffin"):
		var n = DB.need("puffin", need_id)
		if n.setting != "food":
			enc.set_option(n.setting, n.value)
	c.feed(DB.need("puffin", "food").value)
	var met: Array = c.needs_met()
	c.nature = "brave"
	var plain: float = c.nightly_recovery(met)
	c.nature = "shy"
	check(c.nightly_recovery(met) > plain, "shy heals better with its right nook (%.1f > %.1f)" % [c.nightly_recovery(met), plain])
	var nook_val: String = enc.settings.nook
	enc.set_option("nook", "none" if nook_val != "none" else "burrow")
	var met2: Array = c.needs_met()
	c.nature = "brave"
	var plain2: float = c.nightly_recovery(met2)
	c.nature = "shy"
	check(c.nightly_recovery(met2) < plain2, "shy heals worse without it")
	enc.set_option("nook", nook_val)
	c.nature = "playful"
	c.company = 0.0
	var lonely: float = c.nightly_recovery(met)
	c.company = Natures.COMPANY_GOAL
	check(c.nightly_recovery(met) > lonely and lonely < plain, "playful heals best with company")
	c.nature = "greedy"
	c.treat_today = false
	var no_treat: float = c.nightly_recovery(met)
	c.treat_today = true
	check(c.nightly_recovery(met) > no_treat, "greedy heals better after its treat")
	# Grumpy: a pen with no droppings yet is neutral, droppings cost, swept helps.
	c.nature = "grumpy"
	enc.settings.mess = 0
	enc.settings.swept = false
	check(is_equal_approx(Natures.care_mult(c), 1.0), "grumpy: no droppings yet is no penalty")
	enc.settings.mess = 1
	check(Natures.care_mult(c) < 1.0, "grumpy: droppings slow it")
	enc.settings.mess = 0
	enc.settings.swept = true
	check(Natures.care_mult(c) > 1.0, "grumpy: a swept pen helps")
	enc.settings.swept = false

	print("4. pen behaviour and wishes")
	player.global_position = enc.global_position + Vector3(8, 0.3, 8)
	c.nature = "greedy"
	c.treat_today = false
	c.company = 0.0
	Clock.skip_to_hour(11.0)
	await seconds(0.8)
	check("treat" in c.care_mood.issues, "greedy begs for a treat: " + str(c.care_mood.issues))
	var treat: Node3D = load("res://scripts/creatures/treat.gd").new()
	treat.set("net_id", 9999)
	scene.add_child(treat)
	treat.launch(enc.global_position + Vector3(0, 3, 0), c.global_position + Vector3(0.4, 0.05, 0))
	await seconds(1.6)
	check(c.treat_today, "a treat in its pen gets gobbled")
	await seconds(0.4)
	check(not ("treat" in c.care_mood.issues), "and the begging stops")
	c.nature = "playful"
	await seconds(0.6)
	check("lonely" in c.care_mood.issues, "playful mopes without company: " + str(c.care_mood.issues))
	c.company = Natures.COMPANY_GOAL - 0.5
	player.global_position = c.global_position + Vector3(1.5, 0.3, 0)
	await seconds(1.5)
	check(c.company >= Natures.COMPANY_GOAL, "company counts while you're close (%.1f)" % c.company)
	await seconds(0.6)
	check(not ("lonely" in c.care_mood.issues), "and it cheers up")
	# Shy: shrinks back from a close player whatever else is going on.
	c.nature = "shy"
	await seconds(2.5)  # let the happy hop finish
	player.global_position = c.global_position + Vector3(1.0, 0.3, 0)
	await seconds(0.5)
	var vis: Node3D = c.body_visual
	check(vis.scale.y < 0.9, "shy shrinks back when you're close (scale y %.2f)" % vis.scale.y)
	player.global_position = c.global_position + Vector3(9.0, 0.3, 0)
	await seconds(0.5)
	check(vis.scale.y > 0.9 or c.care_mood.issue != "", "and relaxes when you step away")
	# The record names it (only when you look).
	var spec: Dictionary = enc.picker_spec("view:nook")
	check(str(spec.hint).find("Shy") >= 0, "the pen's record names its nature")
	# Treatment table: a curious one lies stiller than a grumpy one.
	var table = ship.get_node("TreatTableHead")
	c.nature = "brave"
	var easy: float = table._calm_of(c)
	c.nature = "grumpy"
	check(easy > table._calm_of(c), "curious is easier on the table than grumpy")

	print("5. save and load keep the nature and today's wishes")
	c.nature = "sleepy"
	c.treat_today = true
	c.company = 12.0
	var saves = root.get_node("SaveGame")
	saves.save()
	saves.load_into(scene)
	await physics(5)
	var c2 = puffin()
	check(c2 != null and c2.nature == "sleepy" and c2.treat_today and is_equal_approx(c2.company, 12.0), "restored: " + str([c2.nature, c2.treat_today, c2.company] if c2 else []))
	Clock.day_started.emit(Clock.day + 1)
	check(c2 and not c2.treat_today and c2.company == 0.0, "wishes reset each morning")

	print("6. wild groups: groom, squabble, play")
	player.global_position = Vector3(0, ground_y(0, 30) + 0.5, 30)
	var spot := _open_ground()
	print("   ground at ", spot)
	var a = wild("puffin", spot.x, spot.z, "brave")
	var b = wild("puffin", spot.x + 3.0, spot.z, "shy")
	player.global_position = spot + Vector3(0, 0.5, 25)
	await physics(10)
	check(a.is_in_group("wildlife") and a.brain.can_socialize() and b.brain.can_socialize(), "calm wild puffins are free to socialise")
	Wild.start_pair(a, b, "groom")
	check(a.brain.state == a.brain.S.SOCIAL and b.brain.social_kind == "groom", "a groom starts")
	await seconds(4.0)
	check(a.brain.social_on and b.brain.social_on, "they meet up")
	check(flat(a.global_position, b.global_position) < 1.6, "face to face (%.2f m)" % flat(a.global_position, b.global_position))
	check(a.brain.net_state()[11] == "groom", "clients are told what they're doing")
	await seconds(11.0)
	check(a.brain.state != a.brain.S.SOCIAL and b.brain.state != b.brain.S.SOCIAL, "and get on with their day")
	check(not a.brain.can_socialize(), "a rest before the next one")
	a.brain._social_cd = 0.0
	b.brain._social_cd = 0.0
	a.brain.settle(0.0)
	b.brain.settle(0.0)
	a.nature = "grumpy"
	Wild.start_pair(a, b, "squabble")
	var loser = a if a.brain._loses else b
	check(a.brain._loses != b.brain._loses, "a squabble has one loser")
	var saw_hop := false
	for i in 9 * 6:
		await physics(10)
		if a.brain.hop_y > 0.05 or b.brain.hop_y > 0.05:
			saw_hop = true
		if loser.brain.state == loser.brain.S.FLEE:
			break
	check(saw_hop, "they hop at each other")
	check(loser.brain.state == loser.brain.S.FLEE, "the loser gives way and scurries off")
	await seconds(3.0)
	a.brain._social_cd = 0.0
	b.brain._social_cd = 0.0
	a.brain.settle(0.0)
	b.brain.settle(0.0)
	await physics(5)
	Wild.start_pair(a, b, "play")
	await seconds(3.0)
	var p0: Vector3 = a.global_position
	await seconds(1.5)
	check(a.brain.social_kind == "play" and a.global_position.distance_to(p0) > 0.3, "they chase about while playing")
	# A scare breaks it up.
	a.brain.alert = a.brain.ALERT_MAX
	await physics(5)
	check(a.brain.state != a.brain.S.SOCIAL and b.brain.state != b.brain.S.SOCIAL, "a fright ends the game for both")

	print("7. flocks take fright together")
	for x in [a, b]:
		x.brain.settle(0.0)
		x.brain._social_cd = 99.0
	await physics(5)
	a.brain._threat = player.global_position
	a.brain.alert = a.brain.ALERT_MAX
	a.brain._heard_noise = 1.0  # a loud player (a sneaking one only scares the one)
	await physics(3)
	check(b.brain.state == b.brain.S.FLEE, "when one puffin takes off, its mate does too")
	await seconds(6.0)

	print("8. pairing up by itself, and sleeping in a huddle")
	for x in [a, b]:
		x.brain.settle(30.0)  # stays put (no routine or wander) while we wait
		x.brain._social_cd = 0.0
		x.global_position = spot + Vector3(randf_range(-1, 1), 0.0, 0.0)
		x.found_position = spot
	await physics(5)
	var started := 0
	print("   before pairing: ", [a.brain.state_name(), a.brain.alert, a.brain._social_cd, b.brain.state_name(), b.brain.alert, flat(a.global_position, b.global_position)])
	for i in 20:
		started += Wild.pair_up(1.0)
		if started > 0:
			break
		await physics(5)
	check(started == 1, "Wildlife pairs calm group mates up")
	await seconds(1.0)
	for x in [a, b]:
		x.brain._end_social()
		x.brain.settle(0.0)
	a.global_position = spot
	b.global_position = spot + Vector3(5.0, 0, 0)
	b.global_position.y = ground_y(b.global_position.x, b.global_position.z)
	await physics(3)
	a.brain._nap_t = 30.0
	a.brain._set_state(a.brain.S.REST)
	a.brain._huddled = true
	b.brain._nap_t = 12.0
	b.brain._huddled = false
	await physics(3)
	print("   huddle: ", [a.brain.state_name(), b.brain.state_name(), b.brain.social_kind])
	check(b.brain.social_kind == "huddle" or b.brain.state == b.brain.S.REST, "a sleepy one heads for its sleeping mate")
	await seconds(5.0)
	check(b.brain.state == b.brain.S.REST and flat(a.global_position, b.global_position) < 1.5, "and curls up beside it (%.2f m)" % flat(a.global_position, b.global_position))

	print("9. released animals keep their nature as friends")
	var c3 = puffin()
	c3.nature = "playful"
	c3.state = 2
	c3.brain.settle()
	if c3.get_parent() == ship:
		c3.reparent(scene)
	player.global_position = c3.found_position + Vector3(0, 0.5, 2)
	await physics(4)
	player.pick_up(c3)
	await physics(3)
	var freed: bool = c3.try_release(player)
	await physics(3)
	var last: Dictionary = Keep.friends[-1] if Keep.friends.size() > 0 else {}
	check(freed and str(last.get("nature", "")) == "playful", "the friend record keeps its nature: " + str(last))

	print("FAILURES %d" % failures)
	quit(1 if failures > 0 else 0)


## Flat, dry ground on the island away from the landing (searches a grid).
func _open_ground() -> Vector3:
	var space = scene.get_world_3d().direct_space_state
	for r in [20.0, 30.0, 40.0, 15.0]:
		for k in 16:
			var ang := TAU * k / 16.0
			var x: float = sin(ang) * r
			var z: float = cos(ang) * r - 20.0
			var ok := true
			var ys: Array = []
			for off in [Vector2(0, 0), Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3), Vector2(5, 0), Vector2(-5, 0)]:
				var q := PhysicsRayQueryParameters3D.create(Vector3(x + off.x, 60, z + off.y), Vector3(x + off.x, -10, z + off.y))
				var hit = space.intersect_ray(q)
				if hit.is_empty() or hit.position.y < 0.3 or hit.normal.y < 0.9:
					ok = false
					break
				ys.append(hit.position.y)
			if ok and ys.max() - ys.min() < 0.6:
				return Vector3(x, ys[0], z)
	return Vector3(0, ground_y(0, 0), 0)
