extends StaticBody3D
## Something you use with E that does one job.
##
## kind "food", "nook", "basin", "lamp": care stations; they pass the job to
##   the enclosure they belong to (set `enclosure`).
## kind "sleep": a place to sleep until morning.
## kind "helm": take the wheel and fly Pelicarn by hand (scripts/ship/ship_flight.gd);
##   the world map (autopilot) opens from there.

@export var kind: String = "food"
@export var enclosure: Node3D


const NAMES := {"food": "Feeding bowl", "food_type": "Pantry crate", "nook": "Nook spot", "basin": "Basin", "lamp": "Lamp", "sleep": "Hammock", "helm": "Helm", "workbench": "Workbench"}


func _ready() -> void:
	add_to_group("interactable")
	# Small floating name so you can tell the stations apart.
	var label := Label3D.new()
	label.text = NAMES.get(kind, "")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 32
	label.outline_size = 8
	label.pixel_size = 0.004
	label.visibility_range_end = 10.0
	label.position = Vector3(0, 1.4 if kind != "lamp" else 2.8, 0)
	add_child(label)


# --- Hands-on care: what each care station does with what you hold ---------------

## Care stations can be used with something in your hands (food, a bucket, a
## nook kit), see can_interact.
func usable_while_carrying() -> bool:
	return kind in ["food", "food_type", "nook", "basin"]


## The care item `held` fits this station (null = empty hands).
func accepts(held: Node3D) -> bool:
	if held == null:
		return true
	var item := held as CareItem
	if item == null:
		return false
	match kind:
		"food", "food_type":
			return item.kind == "food"
		"nook":
			return item.kind == "nook"
		"basin":
			return item.kind == "bucket"
	return false


func _local_held() -> Node3D:
	var net := get_node_or_null("/root/Net")
	var p: Node3D = net.local_player() if net else null
	return Held.of(p) as Node3D if p else null


## The pantry crate: a picker of foods (see care_source.gd for the others).
func picker_spec(_setting: String) -> Dictionary:
	var options: Array = enclosure.OPTIONS.food
	var spec := {"title": "Pantry crate: which food?", "options": options, "labels": CareSource.fresh_labels(enclosure.LABELS), "current": "",
		"hint": CareSource.hint_for(get_tree(), "food", enclosure), "read_only": false,
		"footer": "Click a food to carry it, then put it in the bowl. Esc to close."}
	return CareSource.with_known(spec, get_tree(), "food", enclosure)


func picker_choose(setting: String, value: String) -> void:
	if not multiplayer.is_server():
		get_node("/root/Net").request_pick(self, setting, value)
		return
	var net := get_node_or_null("/root/Net")
	var player: Node3D = net.local_player() if net else get_tree().get_first_node_in_group("player")
	if player:
		pick_for(player, setting, value)


## Host: `player` picked a food at the pantry crate.
func pick_for(player: Node3D, _setting: String, value: String) -> void:
	if kind == "food_type" and player.get("carried") == null and value in enclosure.OPTIONS.food:
		CareSource.give_food(player, value)


func _care_prompt() -> String:
	var held := _local_held() as CareItem
	var labels: Dictionary = enclosure.LABELS
	match kind:
		"food":
			var p: Node3D = enclosure.patient()
			if held:
				if p and p.fed_today and p.ate_right_food:
					return "E: Put %s in the bowl (it's full today)" % held.describe()
				return "E: Put %s in the bowl" % held.describe()
			if p and not p.fed_today:
				return "Bowl is empty: bring food from the pantry crate"
			return "Feeding bowl (%s)" % labels[enclosure.settings.food]
		"food_type":
			return "E: Put the food back" if held else "E: Take food from the pantry crate"
		"nook":
			if held:
				return "E: Set down the " + held.describe()
			# Round 7 video review: "now: no nook" read badly, and didn't say
			# where a nook comes from.
			if str(enclosure.settings.nook) == "none":
				return "Empty nook spot: bring a nook kit from the nook store by the workshop"
			return "E: Look at the nook (%s)" % labels[enclosure.settings.nook]
		"basin":
			if held:
				if held.value == "":
					return "E: Scoop the basin out" if enclosure.settings.basin != "empty" else "Empty bucket: fill it at the water pump"
				return "E: Pour in the " + held.describe()
			if str(enclosure.settings.basin) == "empty":
				return "Empty basin: fill a bucket at the water pump"
			return "E: Look at the basin (%s)" % labels[enclosure.settings.basin]
		"lamp":
			return "E: Turn the lamp dial (now: %s)" % labels[enclosure.settings.lamp]
	return enclosure.station_prompt(kind)


## Round 9 (B11): the hammock is long, so standing anywhere beside it counts,
## whichever way you face.
func focus_close_range() -> float:
	return 2.2 if kind == "sleep" else 0.8


func get_prompt() -> String:
	if kind == "sleep":
		if not GameClock.can_sleep_now():
			return "Hammock: for sleeping from %02d:00" % int(GameClock.SLEEP_FROM)
		return "E: Sleep until morning"
	if kind == "helm":
		var flight := _ship_flight()
		if flight and flight.is_piloted():
			return "%s is at the helm" % flight.pilot_name() if flight.pilot_name() != "You" else ""
		return "E: Take the helm"
	if kind == "workbench":
		return "E: Plan ship upgrades"
	return _care_prompt() if enclosure else ""


func _ship_flight() -> Node:
	var ship := get_tree().get_first_node_in_group("ship")
	return ship.get_node_or_null("Flight") if ship else null


func can_interact(player: Node3D) -> bool:
	if enclosure and player:
		return accepts(Held.of(player))
	return true


func interact(player: Node3D) -> void:
	# A little press so it feels like you touched it (looks only).
	InteractFX.press(self)
	if kind == "helm":
		var flight := _ship_flight()
		if flight:
			flight.take_helm(player)
		else:
			Events.request_map()
	elif kind == "workbench":
		Events.request_workshop()
	elif kind == "sleep":
		# Only from dusk: a gentle word otherwise, nothing else happens.
		if not GameClock.can_sleep_now():
			InteractFX.float_text(self, "Not sleepy", 1.2)
			Events.notify("You're not sleepy yet. The hammock's for after %02d:00; the day is still yours." % int(GameClock.SLEEP_FROM))
			return
		# Co-op: the night is skipped only once every player aboard lies in a
		# hammock (always at once with one player).
		var net := get_node_or_null("/root/Net")
		if net and player and not net.lie_down(player, self):
			var counts: Array = net.sleepers_aboard()
			InteractFX.float_text(self, "Zzz", 1.2)
			Events.notify("You lie down in the hammock. Waiting for the crew: %d of %d asleep." % [counts[0], counts[1]])
			return
		if net:
			net.wake_all()
			net.route_peer = 0  # everyone wakes up: tell the whole crew
		GameClock.skip_to_hour(7.0)
		InteractFX.float_text(self, "Rested", 1.6)
		Events.notify("You sleep in the hammock and wake up rested. " + GameClock.describe())
	elif enclosure:
		_care_interact(player)


## Host: hands-on care. Holding the right thing does the job; empty hands
## show the pen's record (the old picker, read-only).
func _care_interact(player: Node3D) -> void:
	var held: CareItem = null
	if player:
		held = Held.of(player) as CareItem
	match kind:
		"food":
			if held:
				enclosure.put_food(held)
			else:
				var p: Node3D = enclosure.patient()
				if p and not p.fed_today:
					Events.notify("The bowl is empty. Take food from the pantry crate beside the pen and put it in here.")
				else:
					Events.notify("In the bowl: %s." % enclosure.LABELS.get(enclosure.settings.food, enclosure.settings.food))
				InteractFX.press(self)
		"food_type":
			if held:
				CareSource.return_fresh(held)
				held.consume()
				InteractFX.float_text(self, "Put back", 1.2)
			else:
				Events.request_options(self, "pick")
		"nook":
			if held:
				enclosure.place_nook(held)
			else:
				Events.request_options(enclosure, "view:nook")
		"basin":
			if held:
				enclosure.pour(held)
			else:
				Events.request_options(enclosure, "view:basin")
		"lamp":
			# One click of the dial per press.
			enclosure.use_station("lamp")
			var audio := get_node_or_null("/root/Audio")
			if audio and audio.has_method("play_sfx"):
				audio.play_sfx("ratchet", global_position)
		_:
			enclosure.use_station(kind)
