class_name ArtKit
extends RefCounted
## Shared stylized materials and prop loading for the art pass.
##
##   mesh.material_override = ArtKit.material(Color("6cbf4a"), "grass")
##   ArtKit.paint($Island/GrassHill, Color("6cbf4a"), "grass")
##   var palm := ArtKit.prop("palm_tree")   # null when the GLB doesn't exist yet
##
## Materials are cached: the same colour + kind returns the same Material, so many
## props share one material (cheap to draw). Don't change a returned material's
## parameters, it is shared; use material_unique() for a private copy.
##
## Kinds:
##   "matte"  - plain chunky toon surface (soft two-band light + rim). Default.
##   "grass"  - colour on top faces, warm earth on the sides, large soft noise tint.
##   "ground" - like grass but the sides are a darker, warmer shade of the colour (sand, paths, dirt).
##   "rock"   - faceted low-poly look, mottled tint, small rim.
##   "wood"   - warm, soft grain streaks.
##   "metal"  - brass/copper/iron: slightly metallic with a crisp toon glint and stronger rim.
##   "brass"  - same as "metal".
##   "canvas" - soft cloth / sails / cushions (extra-soft banding).
##   "glow"   - lit from inside (lamps, windows, crystals); not affected by night.
##   "water"  - ponds and pools: the stylized sea shader with depth colour and foam, small waves.

const TOON_SHADER := preload("res://shaders/toon_surface.gdshader")
const WATER_SHADER := preload("res://shaders/stylized_water.gdshader")
const KINDS := ["matte", "grass", "ground", "rock", "wood", "metal", "brass", "canvas", "glow", "water"]

static var _materials: Dictionary = {}
static var _props: Dictionary = {}


## Shared cached stylized material for this colour and kind (see the list above).
static func material(color: Color, kind := "matte") -> Material:
	var key := "%s|%s" % [kind, color.to_html()]
	if not _materials.has(key):
		_materials[key] = _make(color, kind)
	return _materials[key]


## A fresh (not shared) copy, for things that animate their own colour.
static func material_unique(color: Color, kind := "matte") -> Material:
	return _make(color, kind)


## Two-tone ground: `top` on up-facing faces, `side` on cliffs and edges.
static func two_tone(top: Color, side: Color, noise := 0.1) -> Material:
	var key := "two_tone|%s|%s|%s" % [top.to_html(), side.to_html(), noise]
	if not _materials.has(key):
		var m := _toon(top)
		m.set_shader_parameter("side_color", side)
		m.set_shader_parameter("two_tone", 1.0)
		m.set_shader_parameter("noise_strength", noise)
		m.set_shader_parameter("rim_strength", 0.1)
		_materials[key] = m
	return _materials[key]


## Sets material_override on a MeshInstance3D / CSG shape (and returns the material).
static func paint(node: GeometryInstance3D, color: Color, kind := "matte") -> Material:
	var m := material(color, kind)
	if node:
		node.material_override = m
	return m


## Instances res://assets/props/<name>.glb (or .tscn) if it exists, else null.
static func prop(name: String) -> Node3D:
	if not _props.has(name):
		var scene: PackedScene = null
		for path in ["res://assets/props/%s.glb" % name, "res://assets/props/%s.tscn" % name,
				"res://assets/props/%s/%s.glb" % [name, name]]:
			if ResourceLoader.exists(path):
				scene = load(path) as PackedScene
				if scene:
					break
		_props[name] = scene
	var packed: PackedScene = _props[name]
	if packed == null:
		return null
	return packed.instantiate() as Node3D


## True when a prop model exists (without instancing it).
static func has_prop(name: String) -> bool:
	return ResourceLoader.exists("res://assets/props/%s.glb" % name) \
		or ResourceLoader.exists("res://assets/props/%s.tscn" % name) \
		or ResourceLoader.exists("res://assets/props/%s/%s.glb" % [name, name])


static func _toon(color: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TOON_SHADER
	m.set_shader_parameter("albedo", color)
	return m


static func _make(color: Color, kind: String) -> Material:
	match kind:
		"grass":
			var m := _toon(color)
			var soil := Color(0.55, 0.38, 0.24).lerp(color.darkened(0.4), 0.2)
			m.set_shader_parameter("side_color", soil)
			m.set_shader_parameter("two_tone", 1.0)
			m.set_shader_parameter("top_threshold", 0.55)
			m.set_shader_parameter("noise_strength", 0.12)
			m.set_shader_parameter("noise_scale", 0.06)
			m.set_shader_parameter("rim_strength", 0.1)
			return m
		"ground":
			var m := _toon(color)
			var side := Color.from_hsv(fposmod(color.h - 0.02, 1.0), minf(color.s * 1.15, 1.0), color.v * 0.78)
			m.set_shader_parameter("side_color", side)
			m.set_shader_parameter("two_tone", 1.0)
			m.set_shader_parameter("noise_strength", 0.08)
			m.set_shader_parameter("noise_scale", 0.07)
			m.set_shader_parameter("rim_strength", 0.08)
			return m
		"rock":
			var m := _toon(color)
			m.set_shader_parameter("faceted", 1.0)
			m.set_shader_parameter("noise_strength", 0.12)
			m.set_shader_parameter("noise_scale", 0.25)
			m.set_shader_parameter("band_softness", 0.15)
			m.set_shader_parameter("rim_strength", 0.2)
			return m
		"wood":
			var m := _toon(color)
			m.set_shader_parameter("grain_strength", 0.1)
			m.set_shader_parameter("rim_strength", 0.3)
			m.set_shader_parameter("roughness", 0.8)
			return m
		"metal", "brass":
			var m := _toon(color)
			m.set_shader_parameter("metallic", 0.45)
			m.set_shader_parameter("roughness", 0.35)
			m.set_shader_parameter("glint_strength", 1.6)
			m.set_shader_parameter("glint_size", 0.35)
			m.set_shader_parameter("rim_strength", 0.6)
			m.set_shader_parameter("rim_width", 0.4)
			m.set_shader_parameter("shade_level", 0.3)
			return m
		"canvas":
			var m := _toon(color)
			m.set_shader_parameter("band_softness", 0.45)
			m.set_shader_parameter("shade_level", 0.3)
			m.set_shader_parameter("rim_strength", 0.4)
			return m
		"glow":
			var m := _toon(color)
			m.set_shader_parameter("emission_strength", 1.2)
			m.set_shader_parameter("rim_strength", 0.0)
			return m
		"water":
			var w := ShaderMaterial.new()
			w.shader = WATER_SHADER
			w.set_shader_parameter("shallow_color", color.lightened(0.25))
			w.set_shader_parameter("deep_color", color.darkened(0.45))
			w.set_shader_parameter("far_color", color.lightened(0.1))
			w.set_shader_parameter("depth_range", 1.5)
			w.set_shader_parameter("foam_width", 0.2)
			w.set_shader_parameter("wave_height", 0.02)
			w.set_shader_parameter("wave_scale", 4.0)
			w.set_shader_parameter("streak_strength", 0.0)
			return w
		_:
			if kind != "matte":
				push_warning("ArtKit: unknown material kind '%s', using matte" % kind)
			return _toon(color)
