extends Node
## Achievements (autoload "Achievements").
##
## The list itself is plain data in scripts/data/achievements_db.gd. This file
## keeps what this player has earned and shows the "Achievement unlocked" card.
##
## Achievements belong to the player, not to a save slot (like on Steam): they
## are kept in user://achievements.cfg and survive a new game.
##
## How they are earned:
##   - "crew" achievements are read from the shared game state (Archive,
##     Progress, the pens) about once a second, so they need no code elsewhere.
##     The host (and single player) earns what the save already shows. A friend
##     who joins earns them when the crew reaches the goal while they are aboard,
##     so joining a finished save doesn't hand out everything at once.
##   - "you" achievements come from what this player does: some are watched here
##     (gliding, the helm, islands, the winch line, 3 a.m.), others are reported
##     by the game with award(id, player) / count(stat, n, player). Those calls
##     run on the host and are sent to the player who did it.
##
## Steam: every achievement has a `steam` API name and counters a `stat`. When
## GodotSteam is added, _platform_unlock() / _platform_stat() already call it;
## nothing else has to change. sync_platform() re-sends everything at start.

signal unlocked(id: String)
signal changed

const FILE := "user://achievements.cfg"
const CHECK_EVERY := 1.0
const LOCAL_EVERY := 0.25
## A friend's machine waits this long after joining before it reads the crew's
## state, so the host's first sync has arrived.
const CLIENT_SETTLE := 6.0
const LONG_GLIDE := 30.0
const CARD_SECONDS := 4.5

## id -> unix time it was earned
var earned: Dictionary = {}
## counter name -> int (e.g. "salvage")
var stats: Dictionary = {}
## set name -> Array of strings (e.g. "islands", "treatments")
var sets: Dictionary = {}
## When false nothing is shown or saved (tests may turn it off).
var enabled: bool = true

var _check_left := 0.0
var _local_left := 0.0
var _client_since := -1.0
## Client only: crew values when we joined (id -> value); null until taken.
var _baseline: Variant = null
var _glide_time := 0.0
var _free_pilot_at := -100.0
var _ship: Node = null
var _player: Node = null
var _card: PanelContainer
var _card_title: Label
var _card_name: Label
var _card_queue: Array = []
var _card_left := 0.0
## The guided opening (Wren walking the first rescue) shows at most one card;
## the rest wait in _held and come as one "+N more" card once she has gone
## (playtest round 3, B7).
var _held: Array = []
var _quiet_shown := 0
var _was_quiet := false
var _last_card_at := -100.0
## Cards sit below the status chips (top right), never over them.
const CARD_TOP := 88.0
## Unlocked within this many seconds of each other = one card (round 4, B8).
const MERGE_SECONDS := 1.5


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()
	_build_card()
	var clock := get_node_or_null("/root/GameClock")
	if clock:
		clock.hour_changed.connect(_on_hour_changed)
	sync_platform.call_deferred()


# --- Public API ------------------------------------------------------------------------

func is_unlocked(id: String) -> bool:
	return earned.has(id)


func unlocked_count() -> int:
	return earned.size()


func total() -> int:
	return AchievementsDB.LIST.size()


## Earns an achievement for the player on this machine. Returns true if new.
func unlock(id: String) -> bool:
	if not enabled or earned.has(id):
		return false
	var def := AchievementsDB.get_def(id)
	if def.is_empty():
		push_warning("Achievements: unknown id " + id)
		return false
	earned[id] = int(Time.get_unix_time_from_system())
	_save()
	_platform_unlock(def)
	_show_card(def)
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_ui"):
		audio.play_ui("confirm")
	unlocked.emit(id)
	changed.emit()
	return true


## Host: `player` did something worth an achievement. Earned on that player's
## own machine (here if it's ours, else sent to them).
func award(id: String, player: Node) -> void:
	var peer := _peer_of(player)
	if peer == _my_peer():
		unlock(id)
	elif peer > 0 and _can_send():
		_net_unlock.rpc_id(peer, id)


## Host: adds to a counter of `player` (or of this machine's player when null).
func count(stat: String, n: int = 1, player: Node = null) -> void:
	var peer := _my_peer() if player == null else _peer_of(player)
	if peer == _my_peer():
		_add_stat(stat, n)
	elif peer > 0 and _can_send():
		_net_count.rpc_id(peer, stat, n)


## Adds `value` to a named set of this machine's player (islands, treatments).
func add_to_set(set_name: String, value: String) -> void:
	var s: Array = sets.get(set_name, [])
	if value in s:
		return
	s.append(value)
	sets[set_name] = s
	_save()
	_platform_stat_for(set_name)
	_check_counters()
	changed.emit()


## Host: a treatment finished. `peer` treated, `helper` held the patient.
func on_treatment(peer: int, helper: int, game: String, score: float) -> void:
	_for_peer(peer, "_net_treatment", [game, score])
	if helper != 0 and helper != peer:
		_for_peer(helper, "_net_unlock", ["helping_hand"])


## [value, goal] for a progress bar (goal 0 = no bar, just earned or not).
func progress(id: String) -> Array:
	var def := AchievementsDB.get_def(id)
	if not def.has("goal"):
		return [1 if earned.has(id) else 0, 0]
	var goal := _goal(def)
	var value := mini(_value(def), goal)
	if earned.has(id):
		value = goal
	return [value, goal]


## Forget every achievement on this machine (debug / tests only).
func reset_all() -> void:
	earned = {}
	stats = {}
	sets = {}
	_baseline = null
	_save()
	changed.emit()


# --- Network ---------------------------------------------------------------------------

@rpc("authority", "call_remote", "reliable")
func _net_unlock(id: String) -> void:
	unlock(id)


@rpc("authority", "call_remote", "reliable")
func _net_count(stat: String, n: int) -> void:
	_add_stat(stat, n)


@rpc("authority", "call_remote", "reliable")
func _net_treatment(game: String, score: float) -> void:
	_treatment_done(game, score)


func _treatment_done(game: String, score: float) -> void:
	if game != "":
		add_to_set("treatments", game)
	if score >= 0.85:
		unlock("steady_hands")


func _for_peer(peer: int, method: String, args: Array) -> void:
	if peer == _my_peer():
		match method:
			"_net_treatment":
				_treatment_done(args[0], args[1])
			"_net_unlock":
				unlock(args[0])
	elif peer > 0 and _can_send():
		callv("rpc_id", [peer, method] + args)


func _my_peer() -> int:
	return multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1


func _peer_of(player: Node) -> int:
	if player == null or not is_instance_valid(player):
		return 0
	return player.get_multiplayer_authority()


func _can_send() -> bool:
	return multiplayer.has_multiplayer_peer() and multiplayer.is_server() and _online()


func _online() -> bool:
	var net := get_node_or_null("/root/Net")
	return net != null and net.is_online()


func _is_client() -> bool:
	return _online() and not multiplayer.is_server()


# --- Counters and crew state -------------------------------------------------------------

func _add_stat(stat: String, n: int) -> void:
	stats[stat] = int(stats.get(stat, 0)) + n
	_save()
	_platform_stat_for(stat)
	_check_counters()
	changed.emit()


func _goal(def: Dictionary) -> int:
	var goal := int(def.get("goal", 1))
	if goal >= 0:
		return goal
	var all := 1
	match str(def.check):
		"discovered":
			all = SpeciesDB.all_ids().size()
		"upgrades":
			all = UpgradesDB.UPGRADES.size()
		"set:islands":
			all = AchievementsDB.island_ids().size()
		"islands_thriving":
			all = RestoreDB.SITES.size()
	return ceili(all / 2.0) if goal == -2 else all


## How far along this achievement is right now.
func _value(def: Dictionary) -> int:
	var check := str(def.get("check", "event"))
	if check.begins_with("stat:"):
		return int(stats.get(check.trim_prefix("stat:"), 0))
	if check.begins_with("set:"):
		return (sets.get(check.trim_prefix("set:"), []) as Array).size()
	var archive := get_node_or_null("/root/Archive")
	var prog := get_node_or_null("/root/Progress")
	if archive == null or prog == null:
		return 0
	match check:
		"discovered":
			return archive.discovered_count()
		"legend_seen":
			return SpeciesDB.all_ids().filter(func(s): return _rarity(s) == "legendary" and archive.is_discovered(s)).size()
		"charted":
			return prog.charted.size()
		"releases":
			var n := 0
			for s in archive.data:
				n += int(archive.data[s].get("rescues", 0))
			return n
		"families_released":
			var fams := {}
			for s in _released_ids(archive):
				var f: String = CreatureFamilies.FAMILY_OF.get(s, "")
				if f != "":
					fams[f] = true
			return fams.size()
		"rare_released":
			return _released_ids(archive).filter(func(s): return _rarity(s) == "rare").size()
		"legend_released":
			return _released_ids(archive).filter(func(s): return _rarity(s) == "legendary").size()
		"full_pens":
			var n := 0
			for e in get_tree().get_nodes_in_group("enclosure"):
				if e.has_method("patient") and e.patient() != null:
					n += 1
			return n
		"upgrades":
			return prog.built.filter(func(u): return not UpgradesDB.upgrade(u).is_empty()).size()
		"seas_open":
			return prog.seas_open()
		"crossed":
			return prog.crossed.size()
		"overnight":
			return 1 if str(prog.finished) != "" else 0
		"reputation":
			return prog.reputation
		"completed":
			return 1 if prog.completed else 0
		"patches_mended", "islands_thriving", "legends_freed":
			var rest := get_node_or_null("/root/Restoration")
			if rest == null:
				return 0
			match check:
				"patches_mended":
					return rest.mended_total()
				"islands_thriving":
					return rest.thriving_count()
			return rest.legends_freed()
		"players_online":
			var net := get_node_or_null("/root/Net")
			return net.player_count() if _online() else 1
	return 0


func _rarity(species_id: String) -> String:
	return str(SpeciesDB.get_species(species_id).get("rarity", "common"))


func _released_ids(archive: Node) -> Array:
	return archive.data.keys().filter(func(s): return int(archive.data[s].get("rescues", 0)) > 0)


## Earns every counter achievement whose goal is reached.
func _check_counters() -> void:
	if not enabled:
		return
	var client := _is_client()
	if not client:
		_client_since = -1.0
		_baseline = null
	else:
		if _client_since < 0.0:
			_client_since = _now()
		if _baseline == null and _now() - _client_since >= CLIENT_SETTLE:
			_baseline = {}
			for def in AchievementsDB.LIST:
				if def.get("scope") == "crew" and def.has("goal"):
					_baseline[def.id] = _value(def)
	for def in AchievementsDB.LIST:
		if earned.has(def.id) or not def.has("goal"):
			continue
		var crew: bool = def.get("scope") == "crew"
		if crew and client and _baseline == null:
			continue  # still waiting for the host's state
		var goal := _goal(def)
		if _value(def) < goal:
			continue
		# A friend only earns crew goals the crew reaches while they're aboard.
		if crew and client and int(_baseline.get(def.id, 0)) >= goal:
			continue
		unlock(def.id)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


# --- Watching this machine's player ------------------------------------------------------

func _process(delta: float) -> void:
	_tick_card(delta)
	if not enabled:
		return
	_check_left -= delta
	if _check_left <= 0.0:
		_check_left = CHECK_EVERY
		_hook_players()
		_check_counters()
	_local_left -= delta
	if _local_left <= 0.0:
		_watch_local(LOCAL_EVERY - _local_left)
		_local_left = LOCAL_EVERY


func _local_player() -> Node3D:
	var net := get_node_or_null("/root/Net")
	if net and net.has_method("local_player"):
		return net.local_player()
	return get_tree().get_first_node_in_group("player") as Node3D


func _watch_local(dt: float) -> void:
	if get_tree().paused:
		return
	var p := _local_player()
	if p == null or not p.is_inside_tree():
		_glide_time = 0.0
		return
	if p != _player:
		_player = p
		if p.has_signal("line_ride_finished") and not p.is_connected("line_ride_finished", _on_line_ride):
			p.connect("line_ride_finished", _on_line_ride)
	# The umbrella.
	var glider: Node = p.get("glider")
	if glider and glider.has_method("is_gliding") and glider.is_gliding():
		if _glide_time == 0.0:
			unlock("umbrella_weather")
		_glide_time += dt
		if _glide_time >= LONG_GLIDE:
			unlock("riding_the_breeze")
	else:
		_glide_time = 0.0
	# The ship: the helm, its ceiling, islands you set foot on.
	var ship := get_tree().get_first_node_in_group("ship")
	if ship == null:
		return
	if ship != _ship:
		_ship = ship
		if ship.has_signal("voyage_finished") and not ship.is_connected("voyage_finished", _on_voyage_finished):
			ship.connect("voyage_finished", _on_voyage_finished)
	var flight := ship.get_node_or_null("Flight")
	if flight and int(flight.get("pilot_peer")) == _my_peer() and int(flight.get("pilot_peer")) != 0:
		unlock("hands_on_the_wheel")
		if bool(flight.get("free_flight")) or flight.get("docking") != null:
			_free_pilot_at = _now()
		var ceiling: float = float(flight.get_script().get_script_constant_map().get("MAX_Y", 300.0))
		if (ship as Node3D).global_position.y >= ceiling - 3.0:
			unlock("top_of_the_sky")
	var anchor: Node = ship.get("current_anchor")
	if anchor and ship.has_method("is_aboard") and not ship.is_aboard(p) and not bool(ship.get("traveling")):
		var island := str(anchor.get("island_id"))
		if island != "" and island != "<null>":
			add_to_set("islands", island)


func _on_voyage_finished(anchor: Node) -> void:
	if anchor == null:
		return
	if _now() - _free_pilot_at < 4.0:
		unlock("smooth_landing")
	var island := str(anchor.get("island_id"))
	if island != "" and island != "<null>":
		add_to_set("islands", island)


func _on_line_ride(up: bool) -> void:
	if up:
		unlock("up_the_rope")


func _on_hour_changed(hour: int) -> void:
	if hour != 3 or not enabled:
		return
	var p := _local_player()
	var ship := get_tree().get_first_node_in_group("ship")
	if p == null or ship == null or not p.is_inside_tree():
		return
	if ship.has_method("is_aboard") and not ship.is_aboard(p) and not bool(p.get("is_swimming")):
		unlock("night_owl")


## Host: listens to every player's pick-ups (catching happens on the host).
func _hook_players() -> void:
	for p in get_tree().get_nodes_in_group("player"):
		if p.has_signal("picked_up") and not p.is_connected("picked_up", _on_picked_up):
			p.connect("picked_up", _on_picked_up.bind(p))


func _on_picked_up(item: Node, player: Node) -> void:
	if not multiplayer.is_server() or item == null:
		return
	if item.get("species_id") == null or bool(item.get("wild_healthy")):
		return
	if int(item.get("state")) != 0:  # Creature.State.WILD: caught from the wild
		return
	award("gently_does_it", player)
	if _rarity(str(item.get("species_id"))) == "legendary":
		award("legend_in_hand", player)


# --- Saving --------------------------------------------------------------------------------

func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) != OK:
		return
	for id in cfg.get_section_keys("earned") if cfg.has_section("earned") else []:
		earned[id] = int(cfg.get_value("earned", id, 0))
	for k in cfg.get_section_keys("stats") if cfg.has_section("stats") else []:
		stats[k] = int(cfg.get_value("stats", k, 0))
	for k in cfg.get_section_keys("sets") if cfg.has_section("sets") else []:
		sets[k] = Array(cfg.get_value("sets", k, []))


func _save() -> void:
	var cfg := ConfigFile.new()
	for id in earned:
		cfg.set_value("earned", id, earned[id])
	for k in stats:
		cfg.set_value("stats", k, stats[k])
	for k in sets:
		cfg.set_value("sets", k, sets[k])
	cfg.save(FILE)


# --- Steam (or another store) --------------------------------------------------------------

func _steam() -> Object:
	return Engine.get_singleton("Steam") if Engine.has_singleton("Steam") else null


func _platform_unlock(def: Dictionary) -> void:
	var steam := _steam()
	if steam == null:
		return
	steam.call("setAchievement", def.steam)
	steam.call("storeStats")


## Sends the counter behind `name` ("salvage", "islands") to its Steam stat.
func _platform_stat_for(name: String) -> void:
	var steam := _steam()
	if steam == null:
		return
	for def in AchievementsDB.LIST:
		if not def.has("stat"):
			continue
		var check := str(def.check)
		if check == "stat:" + name or check == "set:" + name:
			steam.call("setStatInt", def.stat, _value(def))
			return


## At start: anything earned while Steam wasn't running is sent again.
func sync_platform() -> void:
	var steam := _steam()
	if steam == null:
		return
	for id in earned:
		var def := AchievementsDB.get_def(id)
		if not def.is_empty():
			steam.call("setAchievement", def.steam)
	steam.call("storeStats")


# --- "Achievement unlocked" card -----------------------------------------------------------

func _build_card() -> void:
	var layer := CanvasLayer.new()
	layer.name = "AchievementCard"
	layer.layer = 95
	add_child(layer)
	_card = HudStyle.chip(8, 12)
	_card.visible = false
	layer.add_child(_card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_card.add_child(row)
	var icon := HudIcon.make("seal", 44)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	_card_title = HudStyle.ink_label("", 14, true, HudStyle.BRASS_INK)
	col.add_child(_card_title)
	_card_name = HudStyle.ink_label("", 22, true)
	col.add_child(_card_name)


func _show_card(def: Dictionary) -> void:
	if DisplayServer.get_name() == "headless":
		print("ACHIEVEMENT: ", def.title)
	var d := def.duplicate()
	d["_at"] = _now()
	_card_queue.append(d)


## True while Wren's guided opening is on (any machine: clients have her puppet).
func opening_quiet() -> bool:
	return is_inside_tree() and not get_tree().get_nodes_in_group("wren_guide").is_empty()


## Cards waiting for the opening to end (tests).
func held_cards() -> int:
	return _held.size()


func _tick_card(delta: float) -> void:
	if _card == null:
		return
	var quiet := opening_quiet()
	if quiet and not _was_quiet:
		# A card shown just before she turned up counts as the opening's one.
		_quiet_shown = 1 if _now() - _last_card_at < CARD_SECONDS * 2.0 else 0
	_was_quiet = quiet
	if quiet:
		# Round 6 video review: even one card during Wren's walk was noise
		# ("First Page" over her lines). Every card waits for her goodbye.
		var allowed := 0
		while _card_queue.size() > allowed:
			_held.append(_card_queue.pop_at(allowed))
	elif not _held.is_empty():
		_card_queue.push_front(_merged(_held))
		_held.clear()
	var note := _morning_note()
	if _card.visible:
		_card_left -= delta
		if note.has_area():
			# The morning note came up while a card shows: step below it.
			_card.position.y = maxf(_card.position.y, note.end.y + 12.0)
		if _card_left > 0.0:
			return
		_card.visible = false
	if _card_queue.is_empty():
		return
	# Never over the morning note or the wake-up fade (round 4, B8): wait.
	if note.has_area() or _hud_moment():
		return
	# Unlocked at the same moment (e.g. Shipwright and Overnight Delivery for
	# one finished part): one card for all of them.
	var def: Dictionary = _card_queue.pop_front()
	if def.has("_at"):
		var same: Array = [def]
		while not _card_queue.is_empty() and _card_queue[0].has("_at") \
				and absf(float(_card_queue[0]._at) - float(def._at)) <= MERGE_SECONDS:
			same.append(_card_queue.pop_front())
		def = _merged(same)
	var n := int(def.get("count", 1))
	if n > 1:
		_card_title.text = "%d ACHIEVEMENTS UNLOCKED" % n
	else:
		_card_title.text = ("SECRET ACHIEVEMENT" if def.get("hidden", false) else "ACHIEVEMENT UNLOCKED")
	_card_name.text = def.title
	_card.reset_size()
	var vp := get_viewport().get_visible_rect().size
	_card.position = Vector2(vp.x - _card.size.x - 28.0, CARD_TOP)
	HudStyle.open_anim(_card)
	_card_left = CARD_SECONDS
	_last_card_at = _now()
	if quiet:
		_quiet_shown += 1


## One card for several held ones: "Shipwright and Overnight Delivery",
## "Gently Does It +2 more".
func _merged(defs: Array) -> Dictionary:
	if defs.size() == 1:
		return defs[0]
	var first: Dictionary = defs[0]
	var n := 0
	for d in defs:
		n += int(d.get("count", 1))
	if defs.size() == 2 and n == 2:
		return {"title": "%s and %s" % [first.title, defs[1].title], "count": 2, "hidden": false}
	return {"title": "%s +%d more" % [first.title, n - 1], "count": n, "hidden": false}


## The HUD's morning note on screen (empty when it isn't up, or no HUD).
func _morning_note() -> Rect2:
	var hud := get_tree().get_first_node_in_group("hud") if is_inside_tree() else null
	return hud.call("morning_note_rect") if hud and hud.has_method("morning_note_rect") else Rect2()


func _hud_moment() -> bool:
	var hud := get_tree().get_first_node_in_group("hud") if is_inside_tree() else null
	return hud != null and hud.has_method("moment_showing") and bool(hud.call("moment_showing"))
