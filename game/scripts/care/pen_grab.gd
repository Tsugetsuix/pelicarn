extends Node3D
## Stand-in for a patient that has walked off from where it was put down in
## its pen (care_mood.gd moves only its look): pressing E here does what E on
## the animal would. In group "interactable" only while the animal is away;
## every machine keeps it in the same place from the same synced state, so the
## host's reach check agrees with what the player saw.

var creature: Node3D = null


func get_prompt() -> String:
	return str(creature.call("get_prompt")) if is_instance_valid(creature) else ""


func can_interact(player: Node3D) -> bool:
	return is_instance_valid(creature) and bool(creature.call("can_interact", player))


func interact(player: Node3D) -> void:
	if is_instance_valid(creature):
		creature.call("interact", player)
