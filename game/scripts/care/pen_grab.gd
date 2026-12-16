extends Node3D
## Stand-in for a patient that has walked off from where it was put down in
## its pen (care_mood.gd moves only its look): pressing E here does what E on
## the animal would. In group "interactable" only while the animal is away;
## every machine keeps it in the same place from the same synced state, so the
## host's reach check agrees with what the player saw.

var creature: Node3D = null


func get_prompt() -> String:
	if has_meta("catch_job"):
		var player := Net.local_player()
		if player == null or not player.crouching:
			return "E: Catch the %s (crouch to carry)" % creature.species_short_name()
	return str(creature.call("get_prompt")) if is_instance_valid(creature) else ""


func can_interact(player: Node3D) -> bool:
	if has_meta("catch_job"):
		return get_meta("catch_job").available("catch", player)
	if is_instance_valid(creature) and creature.has_meta("on_deck_walk"):
		return creature.carrier == null and creature.enclosure != null and not creature.in_treatment
	return is_instance_valid(creature) and bool(creature.call("can_interact", player))


func interact(player: Node3D) -> void:
	if has_meta("catch_job"):
		if not can_interact(player):
			return
		if not player.crouching:
			get_meta("catch_job").begin("catch", player, self)
			return
	if is_instance_valid(creature):
		creature.call("interact", player)
