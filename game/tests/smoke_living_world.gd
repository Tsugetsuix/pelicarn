extends SceneTree
# Headless check of nights, the lantern, daily happenings, crew cabins with
# keepsakes, and released animals that greet you on their island.
# From the game folder:
#   godot --headless --path . --script res://tests/smoke_living_world.gd
var scene; var player; var ship
var hap; var keep; var clock; var wildlife
var failures := 0
var messages: Array = []

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func _initialize():
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://living_test_%d.json" % OS.get_process_id()
	wildlife = root.get_node("Wildlife")
	wildlife.set("enabled", false)
	hap = root.get_node("Happenings")
	keep = root.get_node("Keepsakes")
	clock = root.get_node("GameClock")
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player")
	ship = scene.get_node("Pelicarn")
	root.get_node("Events").message.connect(func(t): messages.append(t); print("  [msg] ", t))
	run.call_deferred()

func physics(n):
	for i in n: await physics_frame

func frames(n):
	for i in n: await process_frame

func said(part: String) -> bool:
	for m in messages:
		if part in str(m):
			return true
	return false

func run():
	await physics(10)

	print("1. daily happenings")
	check(hap.today.get("day", -1) == clock.day, "today's happenings are rolled for day %d" % clock.day)
	check(hap.today.night == "moonlit" and hap.today.event == "", "day 1: a moonlit night and no event")
	var nights := {}
	var events := {}
	var sightings := 0
	for d in range(2, 60):
		hap.roll(d)
		nights[hap.today.night] = true
		if hap.today.event != "":
			events[hap.today.event] = true
		if not (hap.today.sighting as Dictionary).is_empty():
			sightings += 1
			var s: Dictionary = hap.today.sighting
			var a = ship.find_anchor(s.island)
			if sightings <= 2:
				check(a != null and a.is_reachable(), "sighting of %s is on a reachable island (%s)" % [s.species, s.island])
	check(nights.has("moonlit") and nights.has("cloudy"), "nights are both moonlit and cloudy over 58 days")
	check(events.size() >= 4, "several kinds of weather events come up: %s" % [events.keys()])
	check(sightings > 5, "rare sightings happen (%d in 58 days)" % sightings)
	hap.roll(7)
	var first: Dictionary = hap.today.duplicate(true)
	hap.roll(7)
	check(str(first) == str(hap.today), "rolling the same day gives the same happenings")

	print("2. night kinds and events at the right hours")
	hap.today = {"day": clock.day, "night": "cloudy", "event": "rainbow", "sighting": {}, "prev_event": ""}
	hap.last_night = "moonlit"
	check(hap.night_kind(22.0) == "cloudy" and hap.night_kind(3.0) == "moonlit", "evening uses tonight's kind, small hours last night's")
	check(hap.night_cloud(23.0) == 1.0, "a cloudy night hides the moon")
	check(hap.event_weather(12.0) == "drizzle" and hap.event_weather(15.0) == "", "rainbow day: a shower at noon")
	check(hap.active_event(15.0) == "rainbow" and hap.active_event(9.0) == "", "the rainbow shows in the afternoon")
	clock.time_of_day = 12.0
	await frames(3)
	check(LookWeather.get_weather(self) == "drizzle", "the shower forces the drizzle look")
	clock.time_of_day = 15.0
	await frames(3)
	check(LookWeather.is_auto(self), "after the shower the weather follows the clock again")
	var show = scene.get_node_or_null("SkyShow")
	check(show != null, "the world has a SkyShow")
	await frames(30)
	check(show.get_node("Rainbow").visible, "the rainbow is drawn")
	check(said("A rainbow over the islands"), "a toast announces the rainbow")
	hap.today.event = "meteors"
	clock.time_of_day = 23.0
	await frames(240)
	var streaks := 0
	for m in show.get_node("Meteors").get_children():
		if m.visible: streaks += 1
	check(hap.active_event() == "meteors", "shooting stars are on at 23:00")
	var lines: Array = hap.news_lines()
	check(lines.size() >= 1 and lines[0][0] == "weather", "the morning note gets a weather line")

	print("3. nights and the lantern")
	clock.time_of_day = 23.0
	hap.today.night = "cloudy"
	var dark: float = hap.sight_mult(player)
	hap.today.night = "moonlit"
	var moon: float = hap.sight_mult(player)
	check(dark < moon and moon < 1.0, "you see less far on a cloudy night (%.2f) than a moonlit one (%.2f)" % [dark, moon])
	check(player.get_node_or_null("Visual/Lantern") != null, "the player carries a lantern")
	check(InputMap.has_action("lantern"), "there is a lantern key")
	var ev := InputEventAction.new()
	ev.action = "lantern"
	ev.pressed = true
	Input.parse_input_event(ev)
	await frames(5)
	check(player.lantern_on, "the lantern key lights it")
	check(player.lantern.light.visible, "the lantern gives light")
	hap.today.night = "cloudy"
	check(hap.sight_mult(player) == 1.0, "a lit lantern gives back the daytime sight range")
	clock.time_of_day = 12.0
	check(hap.sight_mult(null) == 1.0, "by day sight is never shortened")
	player.lantern.toggle()
	await frames(3)
	check(not player.lantern_on and not player.lantern.light.visible, "toggling again puts it out")
	var dn = scene.get_node_or_null(".")
	check(dn.get("_night_cloud") != null, "day_night reads the cloudy-night state")

	print("4. crew cabins")
	await physics(70)
	var cabins = ship.get_node_or_null("CrewCabins")
	check(cabins != null and cabins.get_child_count() == 4, "four crew cabins on deck")
	var me: String = keep.name_of(player)
	var mine: int = keep.cabin_of(me)
	check(mine >= 0, "the player has a cabin (%d, '%s')" % [mine, me])
	var cab = cabins.get_node("Cabin%d" % mine)
	check(str(cab.get_node("NamePlate").text).begins_with(me), "the name plate says whose it is")
	var bunk = cab.get_node("Bunk")
	check(bunk.can_interact(player), "you can change your own cabin")
	var other = cabins.get_node("Cabin%d" % ((mine + 1) % 4)).get_node("Bunk")
	check(not other.can_interact(player), "you can't change someone else's (or a spare) cabin")
	var before: int = keep.touch(mine, "blanket")
	bunk.interact(player)
	check(keep.touch(mine, "blanket") != before, "E on the bunk changes the blanket")
	for i in 6:
		bunk.interact(player)
	var max_seen := 0
	for i in 8:
		bunk.interact(player)
		max_seen = maxi(max_seen, keep.touch(mine, "blanket"))
	check(max_seen <= 2, "locked blankets are skipped without keepsakes (highest %d)" % max_seen)
	for key in ["pennant", "rug", "lamp", "plant"]:
		var b = cab.get_node(key.capitalize())
		var t0: int = keep.touch(mine, key)
		b.interact(player)
		check(keep.touch(mine, key) != t0 and b.get_node_or_null("Look") != null, "E on the %s changes it" % key)
	check(cab.get_node("Shelf/Look").get_child_count() == 0, "the shelf starts empty")

	print("5. releasing: keepsakes and a friend")
	var spot := Vector3(12, 1.5, -8)
	var island: String = wildlife.island_at(spot)
	check(island != "", "release spot is on an island (%s)" % island)
	var fid: int = keep.on_release("puffin", spot, player, island)
	keep.on_release("hedgehog", spot, player, island)
	keep.on_release("puffin", spot, player, island)
	await frames(2)
	check(fid > 0 and keep.friends.size() == 3, "released animals become friends")
	check(keep.trophy_count(me) == 3, "the releaser earns a keepsake for each")
	check(said("keepsake for your cabin shelf"), "a message tells you about the keepsake")
	check(cab.get_node("Shelf/Look").get_child_count() == 2, "the shelf shows one keepsake per species (2)")
	# Trophies unlock more choices.
	var opts: Array = keep.unlocked("blanket", me)
	check(opts.has(3) and not opts.has(5), "three keepsakes unlock the sunflower blanket, not the patchwork")

	print("6. a friend recognises you on its island")
	keep.friends = keep.friends.slice(0, 1)
	var made: Array = wildlife.spawn_friends(scene, island, 0.0)
	check(made.size() == 1, "the friend turns up on its island")
	var f = made[0]
	await physics(5)
	check(f.has_meta("friend_id") and f.brain.is_friend(), "it knows it's a friend")
	player.global_position = f.global_position + Vector3(0, 0.2, 12)
	player.velocity = Vector3.ZERO
	var greeted := false
	var followed := false
	for i in 900:
		await physics_frame
		if f.brain.state == f.brain.S.GREET:
			greeted = true
		if f.brain.state == f.brain.S.FOLLOW:
			followed = true
			break
	check(greeted, "it trots over (GREET)")
	check(followed, "it says hello and tags along (FOLLOW)")
	check(said("remembers you"), "you get a 'remembers you' note")
	check(f.brain.alert == 0.0, "it isn't scared of you")
	var dist: float = f.global_position.distance_to(player.global_position)
	check(dist < 4.0, "it came close (%.1f m)" % dist)
	# Once per visit.
	messages.clear()
	await physics(120)
	check(not said("remembers you"), "it doesn't greet the same player twice in one visit")
	f.queue_free()

	print("7. save and load")
	hap.today = {"day": clock.day, "night": "cloudy", "event": "aurora", "sighting": {"species": "puffin", "island": island}, "prev_event": ""}
	keep.friends[0]["nature"] = "playful"
	clock.waited_today = 2
	root.get_node("SaveGame").save()
	clock.waited_today = 0
	clock._last_hour = -1
	var cabins_before := str(keep.cabins)
	keep.reset()
	hap.reset()
	root.get_node("SaveGame").load_into(scene)
	check(str(keep.cabins) == cabins_before, "cabins come back after loading")
	check(keep.friends.size() == 1 and keep.trophy_count(me) == 3, "friends and keepsakes come back")
	check(str(keep.friends[0].get("nature", "")) == "playful", "a released friend keeps its nature")
	check(clock.waited_today == 2, "the hours waited today come back")
	check(clock._last_hour == int(clock.time_of_day), "loading doesn't fire a stray hour change")
	check(hap.today.event == "aurora" and hap.is_sighted(island, "puffin"), "today's happenings come back")
	var morning: Array = load("res://scripts/world/morning_report.gd").lines(self)
	var has_weather := false
	var has_sighting := false
	for l in morning:
		if l[0] == "weather": has_weather = true
		if "seen around" in str(l[1]) and "puffin" in str(l[1]): has_sighting = true
	check(has_weather and has_sighting, "the morning note tells the weather and the sighting")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(root.get_node("SaveGame").save_path))

	print("FAILURES %d" % failures)
	quit(1 if failures > 0 else 0)
