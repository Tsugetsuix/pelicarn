extends Node
## Round 7 (item 8, "animals in the dark"): at night the animals near this
## machine's player get a soft moonlit edge (shaders/night_rim.gdshader as a
## material_overlay), so they read against the dark grass. Looks only, local,
## nothing synced; the models and their materials are untouched. Attached by
## day_night.gd. Wild animals (group "wildlife"), patients and loose hurt ones
## (group "creature") and the decorative island animals (group
## "ambient_animal") within RANGE metres get it, the nearest MAX_ANIMALS first.
## A mesh that already wears another overlay (the focus glow) is left alone.

const RIM_SHADER := preload("res://shaders/night_rim.gdshader")
## Metres from this machine's player, and how many animals at most.
const RANGE := 32.0
const MAX_ANIMALS := 14
## Edge brightness at full night (eased in over dusk with FxKit.night_amount).
## A guess.
const NIGHT_STRENGTH := 0.35
const TICK := 0.3
const GROUPS := ["wildlife", "creature", "ambient_animal"]

var _mat: ShaderMaterial
var _lit: Dictionary = {}   # GeometryInstance3D -> true
var _t := 0.0


static func attach(world: Node) -> Node:
	var existing := world.get_node_or_null("LookNightRim")
	if existing:
		return existing
	var n: Node = load("res://scripts/art/look_night_rim.gd").new()
	n.name = "LookNightRim"
	world.add_child(n)
	return n


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = RIM_SHADER


func _exit_tree() -> void:
	_clear_all()


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = TICK
	var clock := get_node_or_null("/root/GameClock")
	var night := FxKit.night_amount(float(clock.get("time_of_day"))) if clock else 0.0
	var crew_look: GDScript = load("res://scripts/art/crew_look.gd")
	crew_look.set_night_lift(night)
	if night < 0.05:
		_clear_all()
		return
	_mat.set_shader_parameter("strength", NIGHT_STRENGTH * night)
	var at := _viewer()
	if at == Vector3.INF:
		_clear_all()
		return
	var near: Array = []
	for g in GROUPS:
		for n in get_tree().get_nodes_in_group(g):
			var n3 := n as Node3D
			if n3 == null or not n3.is_visible_in_tree():
				continue
			var d := n3.global_position.distance_to(at)
			if d < RANGE:
				near.append([d, n3])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var want: Dictionary = {}
	for i in mini(near.size(), MAX_ANIMALS):
		for gi in _meshes_of(near[i][1]):
			want[gi] = true
	for gi in _lit.keys():
		if not want.has(gi):
			_unlight(gi)
	for gi in want:
		var g := gi as GeometryInstance3D
		if g.material_overlay == null and not g.has_meta(&"_fx_prev_overlay"):
			g.material_overlay = _mat
			_lit[g] = true


## This machine's player, else the camera.
func _viewer() -> Vector3:
	var net := get_node_or_null("/root/Net")
	var me: Node3D = net.local_player() if net else null
	if me:
		return me.global_position
	var cam := get_viewport().get_camera_3d() if get_viewport() else null
	return cam.global_position if cam else Vector3.INF


## The animal's drawn meshes: under its `Animal` node (creatures) or `Model`
## (decorative animals); cached on the animal.
func _meshes_of(animal: Node3D) -> Array:
	if animal.has_meta(&"_night_rim_meshes"):
		var cached: Array = animal.get_meta(&"_night_rim_meshes")
		if cached.all(func(m: Variant) -> bool: return is_instance_valid(m)):
			return cached
	var holder: Node = animal.get_node_or_null("Animal")
	if holder == null:
		holder = animal.get_node_or_null("Model")
	var out: Array = []
	if holder:
		for n in holder.find_children("*", "GeometryInstance3D", true, false):
			if n is MeshInstance3D and (n as MeshInstance3D).is_visible_in_tree():
				out.append(n)
	animal.set_meta(&"_night_rim_meshes", out)
	return out


func _unlight(gi: Variant) -> void:
	_lit.erase(gi)
	if not is_instance_valid(gi):
		return
	var g := gi as GeometryInstance3D
	if g.material_overlay == _mat:
		g.material_overlay = null
	elif g.has_meta(&"_fx_prev_overlay"):
		# Focused right now: the focus glow will put back what it found, so
		# make that "nothing" instead of the rim.
		var prev: Array = g.get_meta(&"_fx_prev_overlay")
		if not prev.is_empty() and prev[0] == _mat:
			g.set_meta(&"_fx_prev_overlay", [null])


func _clear_all() -> void:
	for gi in _lit.keys():
		_unlight(gi)
