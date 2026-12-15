extends StaticBody3D
## A hiding place of Biscuit's (scripts/ship/glove_story.gd): E pulls Nell's
## glove out while it is tucked in here. Interactable only then.

var story: Node
var spot_id := ""


func _ready() -> void:
	add_to_group("interactable")


func get_prompt() -> String:
	return "E: Pull out the glove"


func can_interact(player: Node3D) -> bool:
	return story != null and story.spot == spot_id and story.can_take(player)


func interact(player: Node3D) -> void:
	if can_interact(player):
		story.take(player)
