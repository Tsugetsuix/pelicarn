extends StaticBody3D
## Something you use with E that does one job.
##
## kind "food", "nook", "basin", "lamp": care stations; they pass the job to
##   the enclosure they belong to (set `enclosure`).
## kind "sleep": a place to sleep until morning.

@export var kind: String = "food"
@export var enclosure: Node3D


func _ready() -> void:
	add_to_group("interactable")


func get_prompt() -> String:
	if kind == "sleep":
		return "E: Sleep until morning"
	return enclosure.station_prompt(kind) if enclosure else ""


func can_interact(_player: Node3D) -> bool:
	return true


func interact(_player: Node3D) -> void:
	if kind == "sleep":
		GameClock.skip_to_hour(7.0)
		Events.notify("You sleep in the hammock and wake up rested. " + GameClock.describe())
	elif enclosure:
		enclosure.use_station(kind)
