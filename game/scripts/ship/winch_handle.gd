extends Node3D
## One end of the winch line (scripts/ship/winch_line.gd): the hook at the
## bottom ("RopeEnd", up = true: ride up) or the handle by the davit on deck
## ("DeckHandle", up = false: slide down). An interactable like any other.

var line: Node3D
var up: bool = true


func _ready() -> void:
	add_to_group("interactable")


func get_prompt() -> String:
	return "E: Ride the winch line up" if up else "E: Slide down the winch line"


func can_interact(player: Node3D) -> bool:
	return line != null and bool(line.call("can_ride", player, up))


## You can ride up holding a creature (that's the point).
func usable_while_carrying() -> bool:
	return true


func interact(player: Node3D) -> void:
	if can_interact(player):
		line.call("ride", player, up)
