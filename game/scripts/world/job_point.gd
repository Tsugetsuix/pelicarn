extends Node3D
## A spot for a crew job (for example a loose fitting for Nell).
## Shows a blue sparkle while the job is active and this spot isn't done.

@export var crew_id: String = "nell"

@onready var marker: Node3D = $Marker


func _ready() -> void:
	add_to_group("interactable")


func _is_open() -> bool:
	var j := Progress.job(crew_id)
	return j.state == "active" and name not in j.points


func _process(_delta: float) -> void:
	marker.visible = _is_open()
	marker.position.y = 1.0 + sin(Time.get_ticks_msec() / 300.0) * 0.12


func get_prompt() -> String:
	return "E: Tighten the fitting"


func can_interact(_player: Node3D) -> bool:
	return _is_open()


func interact(_player: Node3D) -> void:
	Progress.mark_point(crew_id, name)
	var left := Progress.job_points_left(crew_id)
	if left > 0:
		Events.notify("Tightened. %d more to go." % left)
	else:
		Events.notify("All fittings tight. Go tell Nell!")
