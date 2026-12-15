extends Node3D
## A place in the habitat where the player can discover something.
##
## Shows a small sparkle while the clue can be found. Some clues only show
## at certain hours (for example dusk), set with active_from / active_to.

@export var species_id: String = "puffin"
@export var need_id: String = "shelter"
## Hours the clue can be found. Both -1 means always.
@export var active_from: float = -1.0
@export var active_to: float = -1.0
@export var reach: float = 3.0

@onready var marker: Node3D = $Marker


func _ready() -> void:
	add_to_group("interactable")


func is_active() -> bool:
	if active_from < 0.0:
		return true
	var t := GameClock.time_of_day
	if active_from <= active_to:
		return t >= active_from and t < active_to
	return t >= active_from or t < active_to


func is_found() -> bool:
	return Archive.has_note(species_id, need_id) or Archive.knows(species_id, need_id)


## Round 6: clues stay hidden and can't be used while Wren walks the first
## rescue, so E near the hurt animal always means first aid.
func _opening() -> bool:
	return is_inside_tree() and not get_tree().get_nodes_in_group("wren_guide").is_empty()


func _process(_delta: float) -> void:
	var active := is_active()
	marker.visible = active and not is_found() and not _opening()
	marker.position.y = 1.0 + sin(Time.get_ticks_msec() / 400.0) * 0.15
	if has_node("OnlyWhenActive"):
		$OnlyWhenActive.visible = active


func get_prompt() -> String:
	return "E: Look closely"


func can_interact(_player: Node3D) -> bool:
	return is_active() and not is_found() and not _opening()


func interact(_player: Node3D) -> void:
	Archive.add_note(species_id, need_id)
	Events.say("Field notes", [
		SpeciesDB.need(species_id, need_id).clue,
		"(Added to your field notes. Try it out in the enclosure to make it an archive entry.)",
	])
