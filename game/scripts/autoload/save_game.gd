extends Node
## Saving and loading (autoload "SaveGame").
##
## Autosaves every in-game hour and when the window closes. Loads the save
## when the island scene starts. F9 deletes the save and starts fresh.

var save_path := "user://pelicarn_save.json"


func _ready() -> void:
	GameClock.hour_changed.connect(func(_h: int) -> void: save())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()


func _unhandled_input(event: InputEvent) -> void:
	# Co-op: the save is the host's; clients can't start a new game.
	if event.is_action_pressed("new_game") and multiplayer.is_server():
		new_game()


func has_save() -> bool:
	return FileAccess.file_exists(save_path)


func new_game() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	GameClock.day = 1
	GameClock.time_of_day = GameClock.start_hour
	Archive.data = {}
	Progress.reset()
	get_tree().reload_current_scene()
	await get_tree().process_frame
	Events.notify("Started a new game.")


func save() -> void:
	# Co-op: only the host (or single player) ever writes the save.
	if not multiplayer.is_server():
		return
	var scene := get_tree().current_scene
	if scene == null or not scene.is_in_group("world"):
		return
	var data := {
		"version": 2,
		"clock": {"day": GameClock.day, "time": GameClock.time_of_day},
		"archive": Archive.data,
		"progress": Progress.to_dict(),
		"player": _vec(_host_player().global_position),
		"enclosures": [],
		"creatures": [],
		"ship_anchor": "",
	}
	var ship := get_tree().get_first_node_in_group("ship")
	if ship and ship.current_anchor:
		data.ship_anchor = ship.current_anchor.island_id
	for e in get_tree().get_nodes_in_group("enclosure"):
		data.enclosures.append(e.settings.duplicate())
	var enclosures := get_tree().get_nodes_in_group("enclosure")
	for c in get_tree().get_nodes_in_group("creature"):
		data.creatures.append({
			"species": c.species_id,
			"state": c.state,
			"registered": c.registered,
			"recovery": c.recovery,
			"fed_today": c.fed_today,
			"ate_right_food": c.ate_right_food,
			"on_ship": ship != null and c.get_parent() == ship,
			"local_position": _vec(c.position),
			"days_unfed": c.days_unfed,
			"found": _vec(c.found_position),
			"position": _vec(c.global_position),
			"enclosure": enclosures.find(c.enclosure),
		})
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "  "))


## Called by the world scene once it is ready.
func load_into(world: Node) -> void:
	# Co-op: clients get the host's world from Net instead of a save.
	if not has_save() or not multiplayer.is_server():
		return
	var f := FileAccess.open(save_path, FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text()) if f else null
	if typeof(data) != TYPE_DICTIONARY or int(data.get("version", 0)) < 2:
		return
	GameClock.day = int(data.clock.day)
	GameClock.time_of_day = float(data.clock.time)
	Archive.data = data.archive
	for id in Archive.data:
		Archive.data[id].rescues = int(Archive.data[id].rescues)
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
		c.ate_right_food = cd.get("ate_right_food", true)
		c.days_unfed = int(cd.days_unfed)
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
