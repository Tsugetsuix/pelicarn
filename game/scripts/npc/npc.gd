extends StaticBody3D
## A person you can talk to with E. Override get_lines() for smarter talk.

@export var display_name: String = "Someone"
@export_multiline var lines: Array[String] = []
@export var coat_color: Color = Color(0.3, 0.4, 0.6)


func _ready() -> void:
	add_to_group("interactable")
	var body := get_node_or_null("Body") as MeshInstance3D
	if body:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = coat_color
		mat.roughness = 0.8
		body.material_override = mat
	if has_node("NameLabel"):
		$NameLabel.text = display_name


func get_prompt() -> String:
	return "E: Talk to " + display_name


func can_interact(_player: Node3D) -> bool:
	return true


## You can talk to people while carrying something.
func usable_while_carrying() -> bool:
	return true


func interact(player: Node3D) -> void:
	Events.say(display_name, get_lines(player))


func get_lines(_player: Node3D) -> Array:
	return lines
