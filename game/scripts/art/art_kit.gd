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
##   "pond"   - flat pond patches with no depth below them (the generated islands' ponds):
##              ripples, edge foam and sparkles from the mesh's UV.x (0 centre .. 1 rim).
##
## Grounded look (default, see scripts/art/look_profile.gd): every kind also gets
## its material detail in the shader (`detail_kind`: wood grain, brushed brass with
## patina, stone, ground/sand/snow, canvas weave, fine paint) and soft natural light.
##
## Wind (foliage.gdshader): plants sway, more at the top, grass ripples in gusts.
##   ArtKit.foliage(color, "tree")       - toon material with wind (profiles in WIND)
##   ArtKit.wind_profile("palm_a")       - "palm" ("" = not a plant)
##   ArtKit.apply_wind(node)             - swaps the materials of every plant prop under
##                                         node (GLB instances placed in a scene) for wind ones.
##   ArtKit.prop(name) already returns plants with wind materials.
##   Scenes: add a Node with res://scripts/art/fx_wind.gd under the props' parent.

const TOON_SHADER := preload("res://shaders/toon_surface.gdshader")
const WATER_SHADER := preload("res://shaders/stylized_water.gdshader")
const FOLIAGE_SHADER := preload("res://shaders/foliage.gdshader")
const POND_SHADER := preload("res://shaders/stylized_pond.gdshader")
const KINDS := ["matte", "grass", "ground", "rock", "wood", "metal", "brass", "canvas", "glow", "water", "pond"]

## Wind profiles: sway_height (m where sway is full), sway_amount (m), sway_speed,
## flutter (leaf jitter, m), gust_strength (how much the rolling gusts push).
const WIND := {
	"tree": {"sway_height": 7.0, "sway_amount": 0.16, "sway_speed": 1.1, "flutter": 0.05, "gust_strength": 0.7},
	"pine": {"sway_height": 8.0, "sway_amount": 0.12, "sway_speed": 0.9, "flutter": 0.015, "gust_strength": 0.6},
	"palm": {"sway_height": 6.5, "sway_amount": 0.3, "sway_speed": 0.9, "flutter": 0.07, "gust_strength": 0.8},
	"bush": {"sway_height": 1.6, "sway_amount": 0.05, "sway_speed": 1.7, "flutter": 0.025, "gust_strength": 0.6},
	"grass": {"sway_height": 0.7, "sway_amount": 0.14, "sway_speed": 2.0, "flutter": 0.01, "gust_strength": 1.2},
	"flower": {"sway_height": 0.6, "sway_amount": 0.08, "sway_speed": 2.2, "flutter": 0.01, "gust_strength": 0.9},
	"tall_flower": {"sway_height": 2.0, "sway_amount": 0.16, "sway_speed": 1.6, "flutter": 0.02, "gust_strength": 0.9},
	"reed": {"sway_height": 2.4, "sway_amount": 0.26, "sway_speed": 1.5, "flutter": 0.02, "gust_strength": 1.1},
}
## Prop name (prefix) -> wind profile.
const WIND_PROPS := {
	"tree_pine": "pine", "pine_": "pine", "tree_": "tree", "willow": "tree", "palm_": "palm",
	"bush_": "bush", "fern": "bush", "dry_shrub": "bush", "marsh_tussock": "grass", "tumbleweed": "",
	"grass_tuft": "grass", "flowers_": "flower", "sea_thrift": "flower", "alpine_flowers": "flower",
	"sky_flower": "tall_flower", "sky_bells": "flower", "sky_puffball": "flower",
	"reeds_": "reed", "reed_bed": "reed", "cattails": "reed",
}

## toon_surface.gdshader `detail_kind` values (grounded look material detail).
const DETAIL := {"auto": 0, "paint": 1, "wood": 2, "metal": 3, "stone": 4, "ground": 5, "canvas": 6, "none": 7}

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
		m.set_shader_parameter("detail_kind", DETAIL.ground)
		_materials[key] = m
	return _materials[key]


## Sets material_override on a MeshInstance3D / CSG shape (and returns the material).
static func paint(node: GeometryInstance3D, color: Color, kind := "matte") -> Material:
	var m := material(color, kind)
	if node:
		node.material_override = m
	return m


## Instances res://assets/props/<name>.glb (or .tscn) if it exists, else null.
## Plants come with wind materials (wind = false keeps the prop's own materials).
static func prop(name: String, wind := true) -> Node3D:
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
	var inst := packed.instantiate() as Node3D
	if wind and inst and wind_profile(name) != "":
		apply_wind(inst, wind_profile(name))
	return inst


## Wind profile for a prop name ("" for things that don't sway).
static func wind_profile(prop_name: String) -> String:
	var best := ""
	var best_len := -1
	for pre: String in WIND_PROPS:
		if prop_name.begins_with(pre) and pre.length() > best_len:
			best = WIND_PROPS[pre]
			best_len = pre.length()
	return best


## Shared toon material that sways in the wind (profile: a key of WIND).
## kind "wood" adds grain, "glow" lights it from inside; anything else is matte.
static func foliage(color: Color, profile := "tree", kind := "matte") -> Material:
	var key := "foliage|%s|%s|%s" % [profile, kind, color.to_html()]
	if not _materials.has(key):
		var m := ShaderMaterial.new()
		m.shader = FOLIAGE_SHADER
		m.set_shader_parameter("albedo", color)
		var w: Dictionary = WIND.get(profile, WIND.tree)
		for p in w:
			m.set_shader_parameter(p, w[p])
		match kind:
			"wood":
				m.set_shader_parameter("grain_strength", 0.1)
				m.set_shader_parameter("rim_strength", 0.3)
			"glow":
				m.set_shader_parameter("emission_strength", 1.2)
				m.set_shader_parameter("rim_strength", 0.0)
				m.set_shader_parameter("instance_tint", 0.0)
		_materials[key] = m
	return _materials[key]


## Gives every plant prop under `root` wind materials (keeping its colours).
## A prop is recognised by the file name of its scene (tree_round_a.glb ...);
## pass `profile` to force one for everything under root.
static func apply_wind(root: Node, profile := "") -> void:
	if root == null:
		return
	var p := profile
	if p == "" and root.scene_file_path != "":
		p = wind_profile(root.scene_file_path.get_file().get_basename())
	if p != "" and root is MeshInstance3D:
		_wind_mesh(root as MeshInstance3D, p)
	for c in root.get_children():
		apply_wind(c, p)


static func _wind_mesh(mi: MeshInstance3D, profile: String) -> void:
	if mi.mesh == null:
		return
	if mi.material_override:
		var m := wind_material(mi.material_override, profile)
		if m:
			mi.material_override = m
		return
	for s in mi.mesh.get_surface_count():
		var src: Material = mi.get_surface_override_material(s)
		if src == null:
			src = mi.mesh.surface_get_material(s)
		var m := wind_material(src, profile)
		if m:
			mi.set_surface_override_material(s, m)


## The wind version of a prop's material (StandardMaterial3D or toon), or null.
static func wind_material(src: Material, profile: String) -> Material:
	if src is BaseMaterial3D:
		var b := src as BaseMaterial3D
		if b.emission_enabled:
			return foliage(b.emission if b.emission.v > 0.1 else b.albedo_color, profile, "glow")
		if b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return null
		return foliage(Color(b.albedo_color, 1.0), profile)
	if src is ShaderMaterial:
		var sm := src as ShaderMaterial
		if sm.shader == FOLIAGE_SHADER:
			return sm
		if sm.shader == TOON_SHADER:
			var c: Variant = sm.get_shader_parameter("albedo")
			var col: Color = c if c is Color else Color(c.x, c.y, c.z) if c is Vector3 else Color(0.8, 0.8, 0.8)
			var e: Variant = sm.get_shader_parameter("emission_strength")
			var g: Variant = sm.get_shader_parameter("grain_strength")
			var kind := "glow" if e != null and float(e) > 0.0 else ("wood" if g != null and float(g) > 0.0 else "matte")
			return foliage(col, profile, kind)
	return null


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
			m.set_shader_parameter("detail_kind", DETAIL.ground)
			return m
		"ground":
			var m := _toon(color)
			var side := Color.from_hsv(fposmod(color.h - 0.02, 1.0), minf(color.s * 1.15, 1.0), color.v * 0.78)
			m.set_shader_parameter("side_color", side)
			m.set_shader_parameter("two_tone", 1.0)
			m.set_shader_parameter("noise_strength", 0.08)
			m.set_shader_parameter("noise_scale", 0.07)
			m.set_shader_parameter("rim_strength", 0.08)
			m.set_shader_parameter("detail_kind", DETAIL.ground)
			return m
		"rock":
			var m := _toon(color)
			m.set_shader_parameter("faceted", 1.0)
			m.set_shader_parameter("noise_strength", 0.12)
			m.set_shader_parameter("noise_scale", 0.25)
			m.set_shader_parameter("band_softness", 0.15)
			m.set_shader_parameter("rim_strength", 0.2)
			m.set_shader_parameter("detail_kind", DETAIL.stone)
			return m
		"wood":
			var m := _toon(color)
			m.set_shader_parameter("grain_strength", 0.1)
			m.set_shader_parameter("rim_strength", 0.3)
			m.set_shader_parameter("roughness", 0.8)
			m.set_shader_parameter("detail_kind", DETAIL.wood)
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
			m.set_shader_parameter("detail_kind", DETAIL.metal)
			return m
		"canvas":
			var m := _toon(color)
			m.set_shader_parameter("band_softness", 0.45)
			m.set_shader_parameter("shade_level", 0.3)
			m.set_shader_parameter("rim_strength", 0.4)
			m.set_shader_parameter("detail_kind", DETAIL.canvas)
			return m
		"glow":
			var m := _toon(color)
			m.set_shader_parameter("emission_strength", 1.2)
			m.set_shader_parameter("rim_strength", 0.0)
			m.set_shader_parameter("detail_kind", DETAIL.none)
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
			w.set_shader_parameter("whitecap_strength", 0.0)
			w.set_shader_parameter("shore_lines", 0.4)
			w.set_shader_parameter("tint_strength", 0.0)
			return w
		"pond":
			var pm := ShaderMaterial.new()
			pm.shader = POND_SHADER
			pm.set_shader_parameter("shallow_color", Color.from_hsv(color.h, color.s * 0.9, minf(color.v * 1.08, 1.0)))
			pm.set_shader_parameter("deep_color", Color.from_hsv(color.h + 0.02, minf(color.s * 1.3, 1.0), color.v * 0.55))
			return pm
		_:
			if kind != "matte":
				push_warning("ArtKit: unknown material kind '%s', using matte" % kind)
			var m := _toon(color)
			m.set_shader_parameter("detail_kind", DETAIL.paint)
			return m
