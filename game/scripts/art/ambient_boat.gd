extends Node3D
## A little sailing boat drifting round an island far offshore (made by
## ambient_island.gd). Bobs and rolls on the swell. Decorative only.
## Model: res://assets/life/sailboat.glb (tools/art/life/); materials named
## boat_hull / boat_sail are recoloured per boat.

const MODEL := "res://assets/life/sailboat.glb"

var life: Node3D
var center := Vector3.ZERO
var radius := 160.0
## Metres per second along the circle (negative = the other way round).
var speed := 2.5
var angle := 0.0
var hull_color := Color("c0433a")
var sail_color := Color("f6f1e4")

var _t := 0.0


func _ready() -> void:
	var model: Node3D
	if ResourceLoader.exists(MODEL):
		model = (load(MODEL) as PackedScene).instantiate()
		_tint(model)
	else:
		model = ArtKit.prop("rowboat")
	if model == null:
		return
	model.name = "Model"
	add_child(model)
	for gi in model.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).visibility_range_end = 700.0
	_t = randf() * 10.0
	_place(0.0)


func _tint(model: Node3D) -> void:
	var tints := {"boat_hull": hull_color, "boat_sail": sail_color}
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			if src and tints.has(src.resource_name):
				mi.set_surface_override_material(s, ArtKit.material(tints[src.resource_name], "canvas" if src.resource_name == "boat_sail" else "wood"))


func _process(delta: float) -> void:
	_t += delta
	angle += speed / radius * delta
	_place(delta)


func _place(_delta: float) -> void:
	var p := center + Vector3(sin(angle), 0, cos(angle)) * radius
	p.y = sin(_t * 0.9) * 0.18 - 0.05
	position = p - get_parent().global_position if get_parent() is Node3D else p
	# Heading along the circle; the boat's bow is its -Z.
	var tangent := Vector3(cos(angle), 0, -sin(angle)) * signf(speed)
	rotation = Vector3(sin(_t * 0.7) * 0.04, atan2(-tangent.x, -tangent.z), sin(_t * 0.55) * 0.07 + 0.06 * signf(speed))
