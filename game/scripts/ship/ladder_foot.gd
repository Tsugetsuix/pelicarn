extends Node3D
## The foot of a boarding ladder (scripts/ship/boarding_ladder.gd): E climbs
## aboard, from the water or standing below. An interactable like any other;
## interact() runs on the host.

var ladder: Node3D


func _ready() -> void:
	add_to_group("interactable")


func get_prompt() -> String:
	return "E: Climb aboard"


func can_interact(player: Node3D) -> bool:
	return ladder != null and bool(ladder.call("can_climb", player))


## You can climb up holding a creature.
func usable_while_carrying() -> bool:
	return true


func interact(player: Node3D) -> void:
	if can_interact(player):
		ladder.call("climb", player)
