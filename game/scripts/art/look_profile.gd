class_name LookProfile
extends Node
## The game's look (art round 5): "grounded, a bit friendlier" is the default.
##
## Grounded (default):
##   * shader global `pelicarn_look` = 1 (project.godot): every toon material
##     (ArtKit, LookToonify'd GLBs, island ground, ship, props, care/flight assets)
##     and foliage get soft natural sunlight (wrapped light, soft shadows, broad
##     soft specular, no rim; res://shaders/toon_light.gdshaderinc) and material
##     detail drawn in the shader (wood grain/boards/knots, brushed brass with
##     patina, stone with lichen and cracks, grass ground, sand with a wet band,
##     snow sparkle, earth pebbles, canvas weave; res://shaders/toon_surface.gdshader).
##   * no outlines (LookPost keeps a faint vignette only).
##   * contact shading: SSAO tighter and a little stronger (Forward+ only), softer
##     sun shadow edge; light and ambient retuned in day_night.gd (warm, not muddy).
##   * dense grass near the camera (LookGrass, scripts/art/look_grass.gd).
## Classic: the round 2-4 toon look (ramp, rim, outlines, facets, brush), no grass.
##
## Knobs (static; for the settings menu, none of them saved here):
##   LookProfile.set_grounded(tree, on)            grounded (true) / classic toon (false)
##   LookProfile.set_detail(tree, 0..1.5)          material detail strength (0 = flat colours)
##   LookProfile.set_detail_distance(tree, m)      fine detail fades out by this distance (default 45)
##   LookProfile.set_quality(tree, "low"|"medium"|"high")   detail + grass + SSAO in one go
##   LookGrass.set_enabled / set_density / set_range       grass alone (see look_grass.gd)
## Start options: `-- --look=classic` (or env PELICARN_LOOK=classic); F7 in debug
## builds flips grounded/classic. Attached once by day_night.gd.

const QUALITY := {
	"low": {"detail": 0.6, "detail_far": 25.0, "grass": true, "grass_density": 0.45, "grass_range": 32.0, "ssao": false},
	"medium": {"detail": 1.0, "detail_far": 38.0, "grass": true, "grass_density": 0.75, "grass_range": 48.0, "ssao": true},
	"high": {"detail": 1.0, "detail_far": 45.0, "grass": true, "grass_density": 1.0, "grass_range": 60.0, "ssao": true},
}

static var grounded := true
static var detail := 1.0
static var detail_far := 45.0
static var quality := "high"

var _defaults := {}


static func attach(world: Node) -> LookProfile:
	var existing := world.get_node_or_null("LookProfile") as LookProfile
	if existing:
		return existing
	var args := OS.get_cmdline_user_args()
	if "--look=classic" in args or OS.get_environment("PELICARN_LOOK") == "classic":
		grounded = false
	var lp := LookProfile.new()
	lp.name = "LookProfile"
	world.add_child(lp)
	return lp


static func set_grounded(tree: SceneTree, on: bool) -> void:
	grounded = on
	RenderingServer.global_shader_parameter_set("pelicarn_look", 1.0 if on else 0.0)
	for n in tree.get_nodes_in_group("look_profile"):
		(n as LookProfile).apply()


static func set_detail(_tree: SceneTree, amount: float) -> void:
	detail = clampf(amount, 0.0, 2.0)
	RenderingServer.global_shader_parameter_set("pelicarn_detail", detail)


static func set_detail_distance(_tree: SceneTree, metres: float) -> void:
	detail_far = clampf(metres, 10.0, 200.0)
	RenderingServer.global_shader_parameter_set("pelicarn_detail_far", detail_far)


static func set_quality(tree: SceneTree, level: String) -> void:
	if not QUALITY.has(level):
		return
	quality = level
	var q: Dictionary = QUALITY[level]
	set_detail(tree, q.detail)
	set_detail_distance(tree, q.detail_far)
	LookGrass.set_range(tree, q.grass_range)
	if not is_equal_approx(LookGrass.density_scale, q.grass_density):
		LookGrass.set_density(tree, q.grass_density)
	for n in tree.get_nodes_in_group("look_profile"):
		(n as LookProfile).apply()


func _ready() -> void:
	add_to_group("look_profile")
	RenderingServer.global_shader_parameter_set("pelicarn_look", 1.0 if grounded else 0.0)
	RenderingServer.global_shader_parameter_set("pelicarn_detail", detail)
	RenderingServer.global_shader_parameter_set("pelicarn_detail_far", detail_far)
	apply()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.keycode == KEY_F7 and OS.is_debug_build():
		set_grounded(get_tree(), not grounded)


## Applies the current profile to the world this node sits in.
func apply() -> void:
	var on := grounded
	var world := get_parent()
	# Post pass: no outlines, faint vignette.
	for n in get_tree().get_nodes_in_group("look_post"):
		var m := (n as GeometryInstance3D).material_override as ShaderMaterial
		if m == null:
			continue
		for p in ["strength", "crease_strength", "vignette"]:
			if not _defaults.has("post_" + p):
				var v: Variant = m.get_shader_parameter(p)
				_defaults["post_" + p] = v if v != null else {"strength": 0.42, "crease_strength": 0.35, "vignette": 0.22}[p]
		m.set_shader_parameter("strength", 0.0 if on else _defaults.post_strength)
		m.set_shader_parameter("crease_strength", 0.0 if on else _defaults.post_crease_strength)
		m.set_shader_parameter("vignette", 0.1 if on else _defaults.post_vignette)
	# Contact shading (Forward+; the OpenGL fallback has no SSAO) and softer sun shadows.
	var we: WorldEnvironment = world.get("world_environment") if "world_environment" in world else null
	if we and we.environment:
		var env := we.environment
		if not _defaults.has("ssao_radius"):
			_defaults.ssao_enabled = env.ssao_enabled
			_defaults.ssao_radius = env.ssao_radius
			_defaults.ssao_intensity = env.ssao_intensity
			_defaults.ssao_light_affect = env.ssao_light_affect
			_defaults.ssao_power = env.ssao_power
		var ssao_on: bool = QUALITY[quality].ssao
		env.ssao_enabled = (true if ssao_on else false) if on else _defaults.ssao_enabled
		env.ssao_radius = 0.8 if on else _defaults.ssao_radius
		env.ssao_intensity = 1.7 if on else _defaults.ssao_intensity
		env.ssao_power = 1.3 if on else _defaults.ssao_power
		env.ssao_light_affect = 0.18 if on else _defaults.ssao_light_affect
	var sun: DirectionalLight3D = world.get("sun") if "sun" in world else null
	if sun:
		if not _defaults.has("shadow_blur"):
			_defaults.shadow_blur = sun.shadow_blur
		sun.shadow_blur = 2.2 if on else _defaults.shadow_blur
	# Grass.
	LookGrass.set_enabled(get_tree(), on and QUALITY[quality].grass)
