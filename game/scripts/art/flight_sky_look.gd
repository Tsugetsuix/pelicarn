extends Node
## Keeps the flight art in step with this machine's view (art only): one node,
## "FlightArtLook" under Sky, added by FlightArt.dress_barrier / dress_stream.
## A few times a second it
##  - hands FlightArt's shared shader materials to LookAir so they fade into the haze,
##  - copies the cloud colours of the moment (day, dusk, night) onto the barrier
##    clouds (tinted per sea), the barrier walls and the wind ribbons,
##  - sorts the puffs of nearby barrier clouds back to front for the camera.

const TICK := 0.4

var _t := 0.0
var _air: Node = null
var _given: Dictionary = {}


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = TICK
	_colours()
	_sort()


func _colours() -> void:
	if not is_instance_valid(_air):
		_air = get_tree().get_first_node_in_group("look_air")
		_given.clear()
	var mats := FlightArt.materials()
	var src: ShaderMaterial = _air.get("_cloud_mat") if _air else null
	var light := Color(1, 1, 1)
	var dark := Color(0.7, 0.76, 0.92)
	if src:
		light = _col(src.get_shader_parameter("cloud_light"), light)
		dark = _col(src.get_shader_parameter("cloud_shade"), dark)
	for key: String in mats:
		var m := mats[key] as ShaderMaterial
		if m == null:
			continue
		if _air and _air.has_method("add_haze_material") and not _given.has(key):
			_given[key] = true
			_air.add_haze_material(m)
		if key.begins_with("cloud|"):
			m.set_shader_parameter("cloud_light", light * (m.get_meta("light_mul", Color.WHITE) as Color))
			m.set_shader_parameter("cloud_shade", dark * (m.get_meta("dark_mul", Color.WHITE) as Color))
			if src:
				m.set_shader_parameter("sun_direction", src.get_shader_parameter("sun_direction"))
				m.set_shader_parameter("glow_color", src.get_shader_parameter("glow_color"))
		elif key.begins_with("wall|") or key == "stream" or key.begins_with("updraft"):
			m.set_shader_parameter("sky_light", light)


static func _col(v: Variant, fallback: Color) -> Color:
	if v is Color:
		return v
	if v is Vector3:
		return Color(v.x, v.y, v.z)
	return fallback


func _sort() -> void:
	var cam := get_viewport().get_camera_3d() if get_viewport() else null
	if cam == null:
		return
	var at := cam.global_position
	var keep: Array = []
	for bank in FlightArt.banks:
		# FlightArt.banks is static, so it outlives a world (back to the title and
		# into a new game): check the node is still alive before casting it.
		var raw: Variant = bank.get("node")
		if not is_instance_valid(raw):
			continue
		var node := raw as MultiMeshInstance3D
		if node == null:
			continue
		keep.append(bank)
		if node.is_visible_in_tree() and node.global_position.distance_to(at) < 1400.0:
			FlightArt.write_bank(bank, at)
	FlightArt.banks = keep
