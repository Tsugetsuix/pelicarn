extends StaticBody3D
## Something you use with E that does one job.
##
## kind "food", "nook", "basin", "lamp": care stations; they pass the job to
##   the enclosure they belong to (set `enclosure`).
## kind "sleep": a place to sleep until morning.
## kind "helm": opens the world map to fly somewhere.

@export var kind: String = "food"
@export var enclosure: Node3D


const NAMES := {"food": "Feeding bowl", "food_type": "Food crate", "nook": "Nook spot", "basin": "Basin", "lamp": "Lamp", "sleep": "Hammock", "helm": "Helm", "workbench": "Workbench"}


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


func get_prompt() -> String:
	if kind == "sleep":
		return "E: Sleep until morning"
	if kind == "helm":
		return "E: Take the helm (world map)"
	if kind == "workbench":
		return "E: Plan ship upgrades"
	return enclosure.station_prompt(kind) if enclosure else ""


func can_interact(_player: Node3D) -> bool:
	return true


func interact(player: Node3D) -> void:
	# A little press so it feels like you touched it (looks only).
	InteractFX.press(self)
	if kind == "helm":
		Events.request_map()
	elif kind == "workbench":
		Events.request_workshop()
	elif kind == "sleep":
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
	elif enclosure and kind in ["food_type", "nook", "basin", "lamp"]:
		# So many options now that a list to pick from beats cycling.
		Events.request_options(enclosure, "food" if kind == "food_type" else kind)
	elif enclosure:
		enclosure.use_station(kind)
