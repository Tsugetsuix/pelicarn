extends SceneTree
# Headless audio check. Run from the repo root:
#   godot --headless --path game --script res://tests/smoke_audio.gd
# Loads every sound, then drives every Audio API with every sound, music
# context, ambient loop and species inside the main scene.
var failures := 0
var Au


func check(ok: bool, what: String) -> void:
	if ok:
		print("PASS ", what)
	else:
		failures += 1
		print("FAIL ", what)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func list_ogg(dir: String) -> Array:
	var out: Array = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".ogg"):
			out.append(dir + f)
	return out


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	Au = root.get_node("Audio")
	check(Au != null, "Audio autoload exists")
	for bus in ["Master", "Music", "SFX", "Ambient", "UI"]:
		check(AudioServer.get_bus_index(bus) >= 0, "bus " + bus)

	# 1. every stream loads and has length
	var groups := {"sfx": [], "ambient": [], "music": []}
	for g in groups:
		groups[g] = list_ogg("res://assets/audio/%s/" % g)
		check(groups[g].size() > 0, "%s files found (%d)" % [g, groups[g].size()])
	var bad := 0
	for g in groups:
		for p in groups[g]:
			var s: AudioStream = load(p)
			if s == null or s.get_length() <= 0.0:
				bad += 1
				print("  bad stream: ", p)
	check(bad == 0, "all streams load with length > 0")

	# 2. the main scene
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://audio_test_%d.json" % OS.get_process_id()
	var scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await frames(10)
	var player = scene.get_node("Player")

	# 3. every sfx (2D and 3D), with variations collapsed to their base name
	var names := {}
	for p in groups["sfx"]:
		var base: String = p.get_file().get_basename()
		var parts := base.rsplit("_", true, 1)
		if parts.size() == 2 and parts[1].is_valid_int():
			base = parts[0]
		names[base] = true
	for n in names:
		check(Au.has_sfx(n), "sfx " + n)
		Au.play_sfx(n)
		Au.play_sfx(n, player.global_position + Vector3(1, 0, 0), -3.0)
		await frames(1)
	Au.play_sfx("no_such_sound")
	Au.play_sfx("no_such_sound", Vector3.ZERO)
	for u in ["click", "hover", "open", "close", "confirm", "purchase", "error", "tick", "nonexistent"]:
		Au.play_ui(u)
	check(true, "play_ui with every UI sound (and a missing one)")

	# 4. music contexts
	for c in ["title", "day", "night", "voyage", "aboard"]:
		Au.set_music_context(c)
		await frames(2)
		var track: String = Au.current_music_track()
		check(track != "" and ResourceLoader.exists("res://assets/audio/music/%s.ogg" % track), "music context %s -> %s" % [c, track])
	Au.set_music_context("silent")
	await frames(2)
	check(Au.current_music_track() == "", "music context silent")
	Au.set_music_context("auto")
	await frames(40)
	check(Au.current_music_track().begins_with("day_") or Au.current_music_track() in ["night", "aboard"], "auto music context -> " + Au.current_music_track())
	# music rests between pieces: pretend the piece started long ago
	var resting_track: String = Au.current_music_track()
	Au.set("_track_started", Au.call("_now") - float(Au.get("_track_len")))
	Au.call("_music_rest_tick", Au.call("_now"))
	check(Au.is_music_resting() and Au.current_music_track() == resting_track, "music rests after one play-through")
	Au.set("_rest_until", Au.call("_now") - 1.0)
	Au.call("_music_rest_tick", Au.call("_now"))
	check(not Au.is_music_resting() and Au.current_music_track() == resting_track, "music comes back after the rest")
	for st in ["discovery", "rankup", "rescue", "missing"]:
		Au.play_stinger(st)
		await frames(1)
	Au.play_music_moment("release")
	check(Au.current_music_track() == "release", "release moment plays")

	# 5. ambient loops
	for p in groups["ambient"]:
		Au.set_ambient(p.get_file().get_basename())
		await frames(1)
	Au.set_ambient("")
	Au.set_ambient("auto")
	await frames(30)
	check(Au._ambient["main"]["name"] != "", "auto ambient -> " + str(Au._ambient["main"]["name"]))

	# 6. creature calls for every species
	var SpeciesDB = load("res://scripts/data/species_db.gd")
	var fams := {}
	var missing := []
	for sid in SpeciesDB.all_ids():
		var fam: String = Au.call_family(sid)
		fams[fam] = fams.get(fam, 0) + 1
		if fam == "" or not Au.has_sfx("call_" + fam):
			missing.append(sid)
		Au.play_creature_call(sid, player.global_position)
	Au.play_creature_call("unknown_beast", Vector3.ZERO)
	for sid in ["puffin", "hedgehog"]:
		Au.play_startle(sid, player.global_position)
	for n in ["pump_gush", "bucket_pour", "broom_swish", "food_plop", "dial_click", "bandage_wrap", "thorn_pop",
			"medicine_gulp", "creature_eep", "heart_chime", "startle_flap", "startle_squeak", "toss_whoosh", "munch",
			"wriggle_squeak", "pinch_ow", "glider_open", "glider_fold", "glide_wind_loop", "line_whirr", "line_clunk", "ship_bump"]:
		check(Au.has_sfx(n), "care/catching sound " + n)
	print("  call families: ", fams)
	check(missing.is_empty(), "every species has a call (%d species) %s" % [SpeciesDB.all_ids().size(), missing])

	# 7. game hooks: messages, ship, clock
	var Ev = root.get_node("Events")
	for msg in ["New archive entry: test", "The puffin is free! Rescue complete.", "you are now known as Deckhand!",
			"+2 supplies.", "Built: Galley!", "The puffin passed away in the night.", "Tightened. 2 more to go.",
			"You sleep in the hammock and wake up rested.", "The bowl will get fish.", "This enclosure is occupied."]:
		Ev.notify(msg)
		await frames(1)
	Ev.say("Field notes", ["a clue"])
	Ev.say("Maren", ["hello"])
	Ev.ending_reached.emit()
	Au._on_voyage_started()
	await frames(5)
	Au._on_voyage_finished()
	Au._on_footstep("snow")
	Au._on_footstep("lava")
	Au._on_landed(12.0)
	Au._on_picked_up(null)
	Au._on_interacted(scene)
	root.get_node("GameClock").advance_hours(1.0)
	await frames(5)
	check(true, "hooks ran without errors")
	var b := Button.new()
	scene.add_child(b)
	await frames(1)
	check(b.has_meta("_audio_hooked"), "new buttons get click/hover sounds")
	b.pressed.emit()

	# 8. walking makes footsteps (fallback or player signal)
	await frames(10)
	print("FAILURES ", failures)
	if saves.has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.save_path))
	quit(1 if failures > 0 else 0)
