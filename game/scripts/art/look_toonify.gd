class_name LookToonify
extends Node
## Gives imported models (ship, props, characters, stations: GLBs with plain
## StandardMaterial3D colours) the same toon surface as the islands
## (res://shaders/toon_surface.gdshader): soft ramp, cool shadows, brush finish,
## rim light, foliage backlight, brass glints.
## Added once by day_night.gd: `LookToonify.attach(world_root)`.
##
## How it works: one pass over the world at start, then any MeshInstance3D added
## later is queued and converted on the next frame (no per-frame loops).
## Each GLB colour becomes a shared toon material (cached by colour + kind).
## Left alone:
##   - material_override (scripts change those at runtime), textured, see-through,
##     glowing (emission) and glossy (eyes, glass) materials;
##   - anything under a node named "Animal" (creature art keeps its own look);
##   - anything in group "no_toon" (or below a node in it).

const TOON := preload("res://shaders/toon_surface.gdshader")
const SKIP_UNDER := ["Animal"]

static var _cache: Dictionary = {}
var _queue: Array[MeshInstance3D] = []


static func attach(parent: Node) -> LookToonify:
	var t := LookToonify.new()
	t.name = "LookToonify"
	parent.add_child(t)
	return t


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)
	for n in get_parent().find_children("*", "MeshInstance3D", true, false):
		_queue.append(n)
	set_process(true)


func _on_node_added(n: Node) -> void:
	if n is MeshInstance3D:
		_queue.append(n)
		set_process(true)


func _process(_delta: float) -> void:
	if _queue.is_empty():
		set_process(false)
		return
	var batch := _queue
	_queue = []
	for mi in batch:
		if is_instance_valid(mi) and mi.is_inside_tree():
			convert_mesh(mi)


static func convert_mesh(mi: MeshInstance3D) -> void:
	if mi.mesh == null or mi.material_override != null or mi.has_meta("toonified"):
		return
	var n: Node = mi
	while n:
		if n.name in SKIP_UNDER or n.is_in_group("no_toon"):
			return
		n = n.get_parent()
	mi.set_meta("toonified", true)
	for s in mi.mesh.get_surface_count():
		var src: Material = mi.get_surface_override_material(s)
		if src == null:
			src = mi.mesh.surface_get_material(s)
		var m := toon_for(src)
		if m:
			mi.set_surface_override_material(s, m)


## Shared toon material for a plain StandardMaterial3D (null = keep the original).
static func toon_for(src: Material) -> Material:
	if not (src is BaseMaterial3D):
		return null
	var b := src as BaseMaterial3D
	if b.albedo_texture != null or b.vertex_color_use_as_albedo:
		return null
	if b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or b.emission_enabled:
		return null
	if b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return null
	var kind := _kind_of(b)
	if kind == "":
		return null
	var col := Color(b.albedo_color, 1.0)
	var key := "%s|%s|%d" % [kind, col.to_html(false), b.cull_mode]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = TOON
	m.set_shader_parameter("albedo", col)
	match kind:
		"metal":
			m.set_shader_parameter("metallic", clampf(b.metallic * 0.55, 0.3, 0.5))
			m.set_shader_parameter("roughness", 0.35)
			m.set_shader_parameter("glint_strength", 1.6)
			m.set_shader_parameter("glint_size", 0.35)
			m.set_shader_parameter("rim_strength", 0.6)
			m.set_shader_parameter("rim_width", 0.4)
			m.set_shader_parameter("shade_level", 0.3)
			m.set_shader_parameter("brush_strength", 0.015)
		"wood":
			m.set_shader_parameter("grain_strength", 0.1)
			m.set_shader_parameter("rim_strength", 0.3)
			m.set_shader_parameter("roughness", 0.8)
			m.set_shader_parameter("brush_strength", 0.03)
		"canvas":
			m.set_shader_parameter("band_softness", 0.45)
			m.set_shader_parameter("shade_level", 0.3)
			m.set_shader_parameter("rim_strength", 0.4)
			m.set_shader_parameter("brush_strength", 0.025)
		"skin":
			m.set_shader_parameter("band_softness", 0.4)
			m.set_shader_parameter("shade_level", 0.32)
			m.set_shader_parameter("rim_strength", 0.35)
			m.set_shader_parameter("brush_strength", 0.0)
			m.set_shader_parameter("shadow_tint", Color(1.0, 0.8, 0.8))
		_:
			m.set_shader_parameter("rim_strength", 0.3)
			m.set_shader_parameter("roughness", clampf(b.roughness, 0.4, 1.0))
	if b.cull_mode == BaseMaterial3D.CULL_DISABLED:
		# Same shader, both sides (leaves, sails): a copy with cull_disabled.
		m.shader = _double_sided_shader()
	_cache[key] = m
	return m


static func _kind_of(b: BaseMaterial3D) -> String:
	var name := b.resource_name.to_lower()
	# Shiny bits (eyes, glass, lacquer) keep their real reflections.
	if b.roughness < 0.2 and b.metallic < 0.3:
		return ""
	if b.metallic >= 0.35:
		return "metal"
	for w in ["wood", "plank", "log", "bark", "deck", "crate", "barrel"]:
		if w in name:
			return "wood"
	for w in ["canvas", "cloth", "sail", "feather", "rope", "paper", "fabric", "cushion", "wool", "coat"]:
		if w in name:
			return "canvas"
	for w in ["skin", "face", "hand"]:
		if w in name:
			return "skin"
	return "matte"


static var _ds_shader: Shader
static func _double_sided_shader() -> Shader:
	if _ds_shader == null:
		_ds_shader = Shader.new()
		_ds_shader.code = TOON.code.replace("cull_back;", "cull_disabled;")
	return _ds_shader
