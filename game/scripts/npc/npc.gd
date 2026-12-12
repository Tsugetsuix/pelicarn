extends StaticBody3D
## A person you can talk to with E. Override get_lines() for smarter talk.

## Short id other systems use to refer to this person (e.g. "maren").
@export var npc_id: String = ""
@export var display_name: String = "Someone"
@export_multiline var lines: Array[String] = []
@export var coat_color: Color = Color(0.3, 0.4, 0.6)
## Optional hat; leave transparent for no hat.
@export var hat_color: Color = Color(0, 0, 0, 0)


func _ready() -> void:
	add_to_group("interactable")
	var body := get_node_or_null("Body") as MeshInstance3D
	if body:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = coat_color
		mat.roughness = 0.8
		body.material_override = mat
	var hat := get_node_or_null("Hat") as MeshInstance3D
	if hat and hat_color.a > 0.0:
		var hat_mat := StandardMaterial3D.new()
		hat_mat.albedo_color = hat_color
		hat.material_override = hat_mat
		hat.visible = true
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
	# Someone's errand comes first: hand over what a crewmate asked for.
	var crew_id := Progress.fetch_job_from(npc_id) if npc_id != "" else ""
	if crew_id != "":
		Progress.job(crew_id).state = "ready"
		Progress.changed.emit()
		Events.say(display_name, UpgradesDB.JOBS[crew_id].handover)
		return
	Events.say(display_name, get_lines(player))


func get_lines(_player: Node3D) -> Array:
	return lines
