extends Node3D
## One end of the winch line (scripts/ship/winch_line.gd): the hook at the
## bottom ("RopeEnd", up = true: ride up) or the handle by the davit on deck
## ("DeckHandle", up = false: slide down). An interactable like any other.

var line: Node3D
var up: bool = true


func _ready() -> void:
	add_to_group("interactable")


func get_prompt() -> String:
	if not up and line != null and bool(line.call("too_high", _local_player())):
		return "E: Check the winch line"
	return "E: Ride the winch line up" if up else "E: Slide down the winch line"


func can_interact(player: Node3D) -> bool:
	if line == null:
		return false
	if not up and bool(line.call("too_high", player)):
		return true
	return bool(line.call("can_ride", player, up))


## You can ride up holding a creature (that's the point).
func usable_while_carrying() -> bool:
	return true


func interact(player: Node3D) -> void:
	if not up and line != null and bool(line.call("too_high", player)):
		Events.notify("The line can't reach the ground from up here. Fly lower first.")
		return
	if can_interact(player):
		line.call("ride", player, up)


func _local_player() -> Node3D:
	var net := get_tree().root.get_node_or_null("Net")
	if net and net.has_method("local_player"):
		return net.local_player() as Node3D
	return get_tree().get_first_node_in_group("player") as Node3D
