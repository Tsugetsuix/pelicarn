extends SceneTree
## Run with --headless --path game --script res://tests/smoke_every_day.gd
var world: Node
var ship: Node3D
var player: Node3D
var jobs: Node
var clock: Node
var progress: Node
var saves: Node
var failures := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func _initialize() -> void:
	saves = root.get_node("SaveGame")
	saves.save_path = "user://every_day_%d.json" % OS.get_process_id()
	root.get_node("Wildlife").enabled = false
	world = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	ship = world.get_node("Pelicarn")
	clock = root.get_node("GameClock")
	progress = root.get_node("Progress")
	run.call_deferred()


func run() -> void:
	for i in 12:
		await physics_frame
	clock.paused = true
	player = root.get_node("Net").local_player()
	jobs = ship.get_node("DeckJobs")
	check(jobs.offers.is_empty(), "no extra chores on the opening day")
	var prev: Array = []
	var sets: Array = []
	for day in range(2, 12):
		clock.day = day
		jobs.roll(day)
		var picked: Array = jobs.offers.duplicate()
		jobs.roll(day)
		var ordered: Array = picked.duplicate()
		ordered.sort()
		check(picked == jobs.offers and ordered != prev and picked.size() in [1, 2], "day %d stable, different offers %s" % [day, picked])
		if ordered not in sets:
			sets.append(ordered)
		prev = ordered
	check(sets.size() >= 4, "at least four different sets even with no patients")
	await chores()
	flocks()
	crew()
	clock.time_of_day = 10.65
	jobs.offers.assign(["patch", "catch"])
	jobs.done.assign(["patch"])
	jobs._process(0.01)
	var walker: Node3D = jobs.escaped()
	for i in 90:
		walker.care_mood._behave(0.1)
	check(walker.has_meta("on_deck_walk"), "save during a walk")
	saves.save()
	var saved: Dictionary = jobs.to_dict()
	jobs.reset()
	saves.load_into(world)
	check(jobs.to_dict() == saved and jobs.rounds.is_empty(), "real save and load keep the roll and paid chores")
	var restored: Node3D = ship.get_node("EnclosureA").patient()
	check(restored != null and restored.fed_today and restored.recovery == 70, "the walking patient still belongs to the same pen after loading")
	check(get_first_node_in_group("guide_flock").note().contains("Saltmere"), "gull trail survives save and load")
	var legacy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(saves.save_path))
	legacy.erase("deck_jobs")
	legacy.erase("guide_flock")
	saves.save_path = "user://legacy_every_day_%d.json" % OS.get_process_id()
	var file := FileAccess.open(saves.save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy))
	file.close()
	saves.load_into(world)
	check(jobs.day == 0 and get_first_node_in_group("guide_flock").noted.is_empty(), "old save resets missing sections")
	jobs.roll(clock.day)
	check("catch" in jobs.offers and jobs.done.is_empty(), "old save rolls a catch for a recovering patient")
	await workshop()
	var c: Node3D = jobs.escaped()
	for i in 90:
		c.care_mood._behave(0.1)
	var grab: Node3D = c.care_mood._grab
	player.global_position = grab.global_position + Vector3.UP * 0.1
	player.crouching = true
	grab.interact(player)
	check(player.carried == c and c.pen_home == ship.get_node("EnclosureA") and jobs.rounds.is_empty(), "crouch to carry for treatment without playing catch")
	print("TOTAL FAILURES: ", failures)
	quit(1 if failures else 0)


func workshop() -> void:
	var hud := world.get_node("HUD")
	progress.supplies = 30
	progress.reputation = 18
	hud._open_workshop()
	for i in 4:
		await process_frame
	var all: Array = load("res://scripts/data/upgrades_db.gd").UPGRADES
	var pics: Array = hud._workshop_list.find_children("Picture_*", "Control", true, false)
	check(pics.size() == all.size(), "every workshop upgrade has a drawing")
	for pic: Control in pics:
		check(pic.size.y >= 90 and pic.USE.has(pic.part) and pic.USE[pic.part].length() < 36, "short illustrated card for " + pic.part)
	hud._close_workshop()


func flocks() -> void:
	var gulls := get_first_node_in_group("guide_flock")
	var f: Node = ship.flight
	var origin := ship.global_transform
	var dest: Node3D = ship.find_anchor("saltmere")
	var home: Node3D = ship.find_anchor("puffin_isle")
	var locked: Node3D = ship.find_anchor("bramble_isle")
	var rest := root.get_node("Restoration")
	rest.visited = ["puffin_isle", "gullrock"]
	ship.global_position = home.global_position + Vector3.UP * 65
	ship.look_at(Vector3(dest.global_position.x, ship.global_position.y, dest.global_position.z))
	check(not gulls.clear_route(ship.global_position, locked.global_position), "reject a course through the Mistbank")
	gulls.advance(8)
	check(gulls.target == "", "no flock at anchor")
	f.free_flight = true
	f.pilot_peer = 1
	f.speed = 16
	gulls.advance(8)
	check(gulls.target == "saltmere", "hand flight finds only an unvisited, open island")
	var before: int = progress.supplies
	f.speed = 0
	gulls.advance(0.5)
	check(gulls.near_time == 0, "hovering does not count")
	f.speed = 16
	for i in 80:
		ship.global_position += gulls.course * 1.6
		gulls.advance(0.1)
	check(progress.supplies == before + 2 and gulls.note().contains("Saltmere"), "following pays once and adds a notebook lead (%s, %.1fs, %s, %d)" % [gulls.target, gulls.near_time, gulls.note(), progress.supplies - before])
	f.pilot_peer = 0
	f.free_flight = false
	f.speed = 0
	gulls.advance(0.1)
	ship.global_transform = origin
	gulls.choose()
	check(gulls.target == "", "no farming an already noted island")


func crew() -> void:
	var lines: GDScript = load("res://scripts/npc/voyage_lines.gd")
	var keeps := root.get_node("Keepsakes")
	keeps.trophies.append({"species": "puffin", "day": clock.day, "by": []})
	progress.finished_day = clock.day
	progress.finished = "fog_lantern"
	progress.crossed = ["greenmantle"]
	var restoration := root.get_node("Restoration")
	restoration.visited = ["puffin_isle"]
	for site: Dictionary in load("res://scripts/data/restore_db.gd").sites_of("puffin_isle"):
		restoration.sites[site.id].done = true
	var pool: Array = lines.topics(jobs, "nell")
	check(pool.size() == 6 and pool[0].contains("fog lantern") and pool[1].contains("puffin") and pool[2].contains("1") and pool[3].contains("Greenmantle") and pool[4].contains("Puffin Isle"), "actual part, last species, count, new sea, thriving island and weather")
	var last: Dictionary = {}
	for d in 10:
		var unique := true
		for who: String in lines.CREW:
			var words: Array = lines.chat(jobs, who)
			for line: String in words:
				if line in last.get(who, []):
					unique = false
			last[who] = words
		check(unique, "all five crew avoid yesterday's lines, day %d" % clock.day)
		clock.day += 1
	clock.day -= 10


func patient() -> Node3D:
	var c: Node3D = load("res://scenes/props/injured_puffin.tscn").instantiate()
	ship.add_child(c)
	c.position = Vector3(0, 8, 29)
	c.state = 1
	c.enclosure = ship.get_node("EnclosureA")
	c.recovery = 70
	c.fed_today = true
	c.ate_right_food = true
	c.fed_at = (clock.day - 1) * 24 + 8
	clock.time_of_day = 11
	return c


func chores() -> void:
	var c := patient()
	await process_frame
	jobs.offers.assign(["catch", "bellows"])
	check(not jobs.open("bellows"), "bellows only offered aloft")
	c.recovery = 10
	jobs._process(0.1)
	check(jobs.escaped() == null, "weak patients stay in their pen")
	c.recovery = 70
	jobs._process(0.1)
	for i in 64:
		c.care_mood._behave(0.1)
	check(c.care_mood._grab.has_meta("catch_job") and c.enclosure.patient() == c, "escape is a walk through the gate, same patient")
	for id: String in ["catch", "coal", "patch", "bellows"]:
		jobs.offers.assign([id])
		ship.traveling = id == "bellows"
		var spot: Node3D = c.care_mood._grab if id == "catch" else jobs.get_node(id)
		player.global_position = spot.to_global(Vector3(0, 0.1, 1))
		var before: int = progress.supplies
		spot.interact(player)
		jobs._process(0.01)
		check(jobs.rounds.has(id) and is_instance_valid(jobs.ui), id + " opens at its real spot")
		if not jobs.rounds.has(id):
			continue
		var r: Dictionary = jobs.rounds[id]
		jobs.stroke(777, id, 5)
		check(jobs.rounds.has(id), id + " refuses a different peer")
		if id == "coal":
			jobs._process(12)
			check(id not in jobs.done and progress.supplies == before, "walking away without a stroke keeps the offer open")
			await process_frame
			spot.interact(player)
			jobs._process(0.01)
			r = jobs.rounds[id]
			var down := InputEventJoypadButton.new()
			down.button_index = JOY_BUTTON_DPAD_DOWN
			down.pressed = true
			jobs.ui._input(down)
			check(r.loaded, "pad down scoops a load")
			var up := InputEventKey.new()
			up.keycode = KEY_UP
			up.pressed = true
			r.t = 0.3
			jobs.ui._input(up)
			check(not r.loaded and r.hits == 0, "keyboard up tips early")
		for i in 8:
			r.t = i * 1.5 + 0.3
			match id:
				"coal":
					jobs.stroke(1, id, 0) # tip empty every time
				"bellows":
					r.t = 0.425 + i * 0.85
					jobs.stroke(1, id, 4)
				"patch":
					jobs.stroke(1, id, jobs.leak(i))
					r.t += 0.3
					jobs.stroke(1, id, 4)
				"catch":
					jobs.stroke(1, id, 1 if jobs.scamper(r.t) > r.aim else 3)
					r.t += 0.25
					jobs.stroke(1, id, 4)
		check(r.hits == 0 if id == "coal" else r.hits > 0, id + " scores actual moves")
		jobs._process(12)
		check(id in jobs.done and progress.supplies - before == (3 if r.hits >= 5 else 2), id + " pays even when clumsy")
		spot.interact(player)
		check(not jobs.rounds.has(id) and not root.get_node("Events").ui_open, id + " cannot pay twice")
		ship.traveling = false
		await process_frame
	check(c.enclosure.patient() == c and c.recovery == 70 and c.fed_today, "catch changes no care")
	jobs.done.clear()
	jobs.escape_pen = ""
	jobs.offers.assign(["patch"])
	var pen: Node3D = c.enclosure
	for hour: float in [20.0, 10.65, 11.0, 11.7, 19.0]:
		clock.time_of_day = hour
		c.fed_at = (clock.day - 1) * 24 + (hour if hour == 11 else 8.0)
		jobs._process(0.01)
		for i in 130:
			c.care_mood._behave(0.1)
		var at := pen.to_local(c.body_visual.global_position)
		if hour in [10.65, 11.7]:
			check(at.z < -6.4 and at.z > -8.1 and absf(at.x) < 3 and c.care_mood._grab.can_interact(player), "walks outside, within the safe strip, with a working pickup")
		else:
			check(at.z > -5.3 and not c.has_meta("on_deck_walk"), "back inside at meal or night %s" % hour)
		check(pen.patient() == c and c.get_parent() == ship and not pen.is_free(), "the patient still owns its pen")
