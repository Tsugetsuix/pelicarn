extends Node
## Saving and loading (autoload "SaveGame").
##
## Three save slots: user://slot_1.json .. slot_3.json. The title screen picks a
## slot (start_new / load_slot), then the world scene loads it after its first
## frame (day_night.gd calls load_into). Autosaves every in-game hour and when
## the window closes.
##
## slot 0 means "no slot picked": that happens when the island scene is started
## directly (editor F6, tests). It then uses the old single file
## user://pelicarn_save.json, so tests never touch a player's slots.
## F9 (debug builds only) wipes the current save and starts fresh.

const SLOTS := 3
const WORLD_SCENE := "res://scenes/world/test_island.tscn"
const LEGACY_PATH := "user://pelicarn_save.json"

## Folder the slot files live in (tests point this somewhere else).
var slot_dir := "user://"
## Old single-save file; moved into slot 1 by migrate_legacy().
var legacy_path := LEGACY_PATH
## 0 = no slot (scratch file), 1..SLOTS = a save slot.
var slot := 0
## File the current game saves to. Follows `slot`; tests may set it directly.
var save_path := LEGACY_PATH
## Seconds played in the current game (only counts while in the world, unpaused).
var play_time := 0.0
## True while this machine is joining someone else's game: the world opens
## without loading or writing a save (the host's state arrives through Net).
var joining := false


func _ready() -> void:
	GameClock.hour_changed.connect(func(_h: int) -> void: save())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()


func _process(delta: float) -> void:
	var scene := get_tree().current_scene
	if scene and scene.is_in_group("world"):
		play_time += delta


func _unhandled_input(event: InputEvent) -> void:
	# Co-op: the save is the host's; clients can't start a new game.
	if OS.is_debug_build() and event.is_action_pressed("new_game") and multiplayer.is_server():
		new_game()


# --- Slots ----------------------------------------------------------------------

func slot_path(i: int) -> String:
	if i <= 0:
		return legacy_path
	return slot_dir.path_join("slot_%d.json" % i)


func set_slot(i: int) -> void:
	joining = false
	slot = i
	save_path = slot_path(i)


## Moves the old single save (from before save slots) into slot 1, once.
## Returns true when something was moved.
func migrate_legacy() -> bool:
	if not FileAccess.file_exists(legacy_path) or FileAccess.file_exists(slot_path(1)):
		return false
	var text := FileAccess.get_file_as_string(legacy_path)
	if text.is_empty():
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(slot_dir))
	var f := FileAccess.open(slot_path(1), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(legacy_path),
		ProjectSettings.globalize_path(legacy_path + ".migrated"))
	return true


func _read(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY or int(data.get("version", 0)) < 2:
		return null
	return data


## What the slot picker shows for a slot:
## {exists, day, time, released, rank, play_time, saved_at, location}.
func slot_info(i: int) -> Dictionary:
	var info := {"exists": false, "slot": i, "day": 0, "time": 0.0, "released": 0, "rank": "",
		"play_time": 0.0, "saved_at": 0, "location": ""}
	var data = _read(slot_path(i))
	if data == null:
		return info
	info.exists = true
	info.day = int(data.clock.day)
	info.time = float(data.clock.time)
	var meta: Dictionary = data.get("meta", {})
	info.play_time = float(meta.get("play_time", 0.0))
	info.saved_at = int(meta.get("saved_at", FileAccess.get_modified_time(slot_path(i))))
	info.location = str(meta.get("location", ""))
	if meta.has("released"):
		info.released = int(meta.released)
	else:
		var n := 0
		for id in data.get("archive", {}):
			if int(data.archive[id].get("rescues", 0)) > 0:
				n += 1
		info.released = n
	info.rank = str(meta.get("rank", UpgradesDB.rank_for(int(data.get("progress", {}).get("reputation", 0)))))
	return info


## The slot saved most recently, or 0 if there are none.
func latest_slot() -> int:
	var best := 0
	var best_time := -1
	for i in range(1, SLOTS + 1):
		var info := slot_info(i)
		if info.exists and int(info.saved_at) > best_time:
			best_time = int(info.saved_at)
			best = i
	return best


func delete_slot(i: int) -> void:
	var path := slot_path(i)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Wipes the game state held in autoloads (clock, archive, progress, tutorial).
func reset_state() -> void:
	GameClock.day = 1
	GameClock.time_of_day = GameClock.start_hour
	GameClock._last_hour = int(GameClock.time_of_day)
	GameClock.waited_today = 0
	GameClock.paused = false
	Archive.data = {}
	Progress.reset()
	for auto in ["Happenings", "Keepsakes", "Restoration", "Livery", "Forage"]:
		var n := get_node_or_null("/root/" + auto)
		if n and n.has_method("reset"):
			n.reset()
	play_time = 0.0
	var tutorial := get_node_or_null("/root/Tutorial")
	if tutorial and tutorial.has_method("reset"):
		tutorial.reset()


## Starts a fresh game in a slot (wiping what was there) and opens the world.
func start_new(i: int, change_scene := true) -> void:
	delete_slot(i)
	set_slot(i)
	reset_state()
	if change_scene:
		_go_to_world()


## Continues the game in a slot: the world loads it after its first frame.
func load_slot(i: int, change_scene := true) -> void:
	set_slot(i)
	reset_state()
	var data = _read(save_path)
	if data:
		play_time = float(data.get("meta", {}).get("play_time", 0.0))
	if change_scene:
		_go_to_world()


func _go_to_world() -> void:
	var menus := get_node_or_null("/root/Menus")
	if menus and menus.has_method("change_scene"):
		menus.change_scene(WORLD_SCENE)
	else:
		get_tree().change_scene_to_file(WORLD_SCENE)


func has_save() -> bool:
	return FileAccess.file_exists(save_path)


## F9: wipe the current save and restart the island (debug builds).
func new_game() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	reset_state()
	get_tree().reload_current_scene()
	await get_tree().process_frame
	Events.notify("Started a new game.")


func save() -> void:
	# Co-op: only the host (or single player) ever writes the save.
	if not multiplayer.is_server() or joining:
		return
	var scene := get_tree().current_scene
	if scene == null or not scene.is_in_group("world"):
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var data := {
		"version": 2,
		"clock": {"day": GameClock.day, "time": GameClock.time_of_day, "waited_today": GameClock.waited_today},
		"archive": Archive.data,
		"progress": Progress.to_dict(),
		"player": _vec(_host_player().global_position),
		"enclosures": [],
		"creatures": [],
		"ship_anchor": "",
		"meta": {},
	}
	var ship := get_tree().get_first_node_in_group("ship")
	var location := ""
	# Flying free (by hand): save her at the nearest island she can reach,
	# and anyone aboard on the same spot of her deck.
	var anchor: Node3D = null
	if ship:
		anchor = ship.save_anchor() if ship.has_method("save_anchor") else ship.current_anchor
	if anchor:
		data.ship_anchor = anchor.island_id
		location = str(anchor.get("island_name"))
		if (anchor != ship.current_anchor or ship.traveling) and ship.is_aboard(_host_player()):
			var local: Vector3 = ship.global_transform.affine_inverse() * _host_player().global_position
			data.player = _vec(anchor.global_transform * local)
	data.meta = {
		"play_time": play_time,
		"saved_at": int(Time.get_unix_time_from_system()),
		"released": Progress.released_count(),
		"rank": UpgradesDB.rank_for(Progress.reputation),
		"location": location,
	}
	var tutorial := get_node_or_null("/root/Tutorial")
	if tutorial and tutorial.has_method("to_dict"):
		data["tutorial"] = tutorial.to_dict()
	# Daily happenings, cabins, keepsakes and released friends.
	for pair in [["happenings", "Happenings"], ["keepsakes", "Keepsakes"], ["restoration", "Restoration"], ["livery", "Livery"]]:
		var n := get_node_or_null("/root/" + pair[1])
		if n and n.has_method("to_dict"):
			data[pair[0]] = n.to_dict()
	# Round 9 (B10): a bucket, food or kit in the host's hands comes back on load.
	var hp := _host_player()
	var held: Variant = hp.get("carried") if hp else null
	if held is CareItem and is_instance_valid(held) and not ((held as CareItem).kind in ["junk", "seedling"]):
		var ci := held as CareItem
		data["carried_item"] = {"kind": ci.kind, "value": ci.value, "fresh": ci.fresh}
	# Small world systems keep their own sections (group "saved_section", key
	# `save_key`, to_dict / from_dict / reset), e.g. Biscuit's glove story.
	for n in get_tree().get_nodes_in_group("saved_section"):
		if n.has_method("to_dict"):
			data[str(n.save_key)] = n.to_dict()
	for e in get_tree().get_nodes_in_group("enclosure"):
		data.enclosures.append(e.settings.duplicate())
	var enclosures := get_tree().get_nodes_in_group("enclosure")
	for c in get_tree().get_nodes_in_group("creature"):
		var on_ship: bool = ship != null and c.get_parent() == ship
		var local: Vector3 = c.position
		var at: Vector3 = c.global_position
		var by: Node3D = c.carrier
		if by and is_instance_valid(by):
			at = by.global_position
			if ship and ship.is_aboard(by):
				on_ship = true
				local = ship.global_transform.affine_inverse() * at
				if anchor and (anchor != ship.current_anchor or ship.traveling):
					at = anchor.global_transform * local
		data.creatures.append({
			"species": c.species_id,
			"state": c.state,
			"registered": c.registered,
			"recovery": c.recovery,
			"fed_today": c.fed_today,
			"fresh_meal": c.fresh_meal,
			"fed_at": c.fed_at,
			"ate_right_food": c.ate_right_food,
			"on_ship": on_ship,
			"local_position": _vec(local),
			"days_unfed": c.days_unfed,
			"slow_nights": c.slow_nights,
			"found": _vec(c.found_position),
			"position": _vec(at),
			"enclosure": enclosures.find(c.enclosure),
			"treatments": c.treatments,
			"treat_bonus": c.treat_bonus,
			"injury": c.injury,
			"aided": c.aided,
			"aid_score": c.aid_score,
			"nature": c.nature,
			"treat_today": c.treat_today,
			"company": c.company,
		})
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(save_path.get_base_dir()))
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "  "))


## Called by the world scene once it is ready.
func load_into(world: Node) -> void:
	# Co-op: clients get the host's world from Net instead of a save.
	if joining or not has_save() or not multiplayer.is_server():
		return
	var data = _read(save_path)
	if data == null:
		return
	GameClock.day = int(data.clock.day)
	GameClock.time_of_day = float(data.clock.time)
	GameClock.waited_today = int(data.clock.get("waited_today", 0))
	GameClock._last_hour = int(GameClock.time_of_day)
	Archive.data = data.archive
	for id in Archive.data:
		Archive.data[id].rescues = int(Archive.data[id].rescues)
	play_time = float(data.get("meta", {}).get("play_time", play_time))
	# Saves from before the tutorial existed have no "tutorial" key: leave it as is.
	var tutorial := get_node_or_null("/root/Tutorial")
	if tutorial and tutorial.has_method("from_dict") and data.has("tutorial"):
		tutorial.from_dict(data.tutorial)
	for pair in [["happenings", "Happenings"], ["keepsakes", "Keepsakes"], ["restoration", "Restoration"], ["livery", "Livery"]]:
		var n := get_node_or_null("/root/" + pair[1])
		if n and n.has_method("from_dict"):
			if data.has(pair[0]):
				n.from_dict(data[pair[0]])
			elif n.has_method("reset"):
				n.reset()
	for n in get_tree().get_nodes_in_group("saved_section"):
		if data.has(str(n.save_key)) and n.has_method("from_dict"):
			n.from_dict(data[str(n.save_key)])
		elif n.has_method("reset"):
			n.reset()
	# Progress first: it switches built rooms (like the second enclosure) on.
	Progress.from_dict(data.get("progress", {}))
	var ship := get_tree().get_first_node_in_group("ship")
	if ship and data.get("ship_anchor", "") != "":
		var a = ship.find_anchor(data.ship_anchor)
		if a:
			ship.place_at(a)
	var player := _host_player()
	if player:
		player.global_position = _unvec(data.player) + Vector3.UP * 0.2
		_restore_carried_item(player, data.get("carried_item", {}))
	var enclosures := get_tree().get_nodes_in_group("enclosure")
	for i in mini(enclosures.size(), data.enclosures.size()):
		var e = enclosures[i]
		var saved: Dictionary = data.enclosures[i]
		for key in e.settings:
			if saved.has(key):
				e.settings[key] = saved[key]
		e.refresh()
	for c in get_tree().get_nodes_in_group("creature"):
		c.remove_from_group("creature")
		c.queue_free()
	for cd in data.creatures:
		var scene_path: String = SpeciesDB.get_species(cd.species).get("scene", "")
		if scene_path.is_empty():
			continue
		var c: Node3D = load(scene_path).instantiate()
		if cd.get("on_ship", false) and ship:
			ship.add_child(c)
			c.position = _unvec(cd.local_position)
		else:
			world.add_child(c)
			c.global_position = _unvec(cd.position)
		c.found_position = _unvec(cd.found)
		c.state = int(cd.state)
		c.registered = cd.registered
		c.recovery = float(cd.recovery)
		c.fed_today = cd.fed_today
		c.fresh_meal = bool(cd.get("fresh_meal", false))
		c.fed_at = float(cd.get("fed_at", -1.0))
		c.ate_right_food = cd.get("ate_right_food", true)
		c.days_unfed = int(cd.days_unfed)
		c.slow_nights = int(cd.get("slow_nights", 0))
		c.treatments = int(cd.get("treatments", 0))
		c.treat_bonus = float(cd.get("treat_bonus", 0.0))
		# Injury case (saves from before cases get one picked by the creature).
		c.injury = str(cd.get("injury", ""))
		c.aided = bool(cd.get("aided", int(cd.state) != 0))
		c.aid_score = float(cd.get("aid_score", 0.5))
		# Older saves had no natures: keep the one it rolled on arrival.
		if str(cd.get("nature", "")) != "" or CreatureFamilies.family_of(str(cd.species)) == "legendary":
			c.nature = str(cd.get("nature", ""))
		c.treat_today = bool(cd.get("treat_today", false))
		c.company = float(cd.get("company", 0.0))
		var ei := int(cd.enclosure)
		if ei >= 0 and ei < enclosures.size():
			c.enclosure = enclosures[ei]


## The host's own player (the save keeps where the host stood).
func _host_player() -> Node3D:
	for p in get_tree().get_nodes_in_group("player"):
		if p.is_multiplayer_authority():
			return p
	return get_tree().get_first_node_in_group("player") as Node3D


func _vec(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


func _unvec(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


## Round 9 (B10): put the care item the host held when saving back in their
## hands (only when they hold nothing else).
func _restore_carried_item(player: Node3D, rec: Variant) -> void:
	if not (rec is Dictionary) or (rec as Dictionary).is_empty():
		return
	var d: Dictionary = rec
	var cur: Variant = player.get("carried")
	if cur != null and is_instance_valid(cur):
		return
	var item := CareItem.make(str(d.get("kind", "")), str(d.get("value", "")))
	item.fresh = bool(d.get("fresh", false))
	var ship := get_tree().get_first_node_in_group("ship") as Node3D
	var parent: Node = ship if ship and ship.has_method("is_aboard") and ship.is_aboard(player) else player.get_parent()
	parent.add_child(item)
	item.display_name = item.describe()
	item.global_position = player.global_position
	player.call("pick_up", item)
