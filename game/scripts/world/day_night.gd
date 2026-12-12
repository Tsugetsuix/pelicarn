extends Node3D
## Turns the sun and tints the sky, fog, ambient light and sea to match GameClock,
## and blends in each island's colour mood (scripts/art/look_grading.gd) by the
## camera's distance to the islands. Also adds the look extras at start-up:
## the outline post pass (LookPost) and toon materials for imported models (LookToonify).
## Works with the stylized sky shader (res://shaders/stylized_sky.gdshader) and still
## supports a plain ProceduralSkyMaterial. At night the Sun light becomes soft moonlight.
##
## Moods: morning = fresh (peach-pink horizon, clean cool light), noon = bright and
## clear, dusk = warm and golden, night = readable moonlit blue.

@export var sun: DirectionalLight3D
@export var world_environment: WorldEnvironment

@export_group("Sun")
@export var day_sun_color: Color = Color(1.0, 0.95, 0.85)
@export var morning_sun_color: Color = Color(1.0, 0.86, 0.74)
@export var golden_sun_color: Color = Color(1.0, 0.80, 0.52)
@export var dusk_sun_color: Color = Color(1.0, 0.60, 0.34)
@export var moon_color: Color = Color(0.58, 0.70, 1.0)
@export var sun_energy: float = 1.2
@export var moon_energy: float = 0.22

@export_group("Sky")
@export var day_sky_top: Color = Color(0.28, 0.56, 0.93)
@export var day_sky_horizon: Color = Color(0.74, 0.88, 0.99)
@export var dawn_sky_top: Color = Color(0.42, 0.52, 0.82)
@export var dawn_sky_horizon: Color = Color(1.0, 0.78, 0.70)
@export var dusk_sky_top: Color = Color(0.34, 0.32, 0.64)
@export var dusk_sky_horizon: Color = Color(1.0, 0.64, 0.36)
@export var night_sky_top: Color = Color(0.035, 0.06, 0.18)
@export var night_sky_horizon: Color = Color(0.12, 0.19, 0.38)

@export_group("Ambient light")
@export var day_ambient: Color = Color(0.64, 0.72, 0.88)
@export var dawn_ambient: Color = Color(0.70, 0.70, 0.86)
@export var dusk_ambient: Color = Color(0.80, 0.64, 0.66)
@export var night_ambient: Color = Color(0.20, 0.28, 0.56)

@export_group("Sea")
@export var day_sea_deep: Color = Color(0.04, 0.30, 0.55)
@export var night_sea_deep: Color = Color(0.02, 0.08, 0.17)
@export var day_sea_shallow: Color = Color(0.30, 0.84, 0.80)
@export var night_sea_shallow: Color = Color(0.07, 0.22, 0.30)

const LookGradingScript := preload("res://scripts/art/look_grading.gd")

var _sea_material: ShaderMaterial
var _post: LookPost
var _grading: LookGrading = LookGradingScript.new()
var _mood: Dictionary = {}
var _mood_target: Dictionary = {}
var _mood_timer := 0.0
var _base_saturation := 1.12
var _base_contrast := 1.05
var _base_fog_density := 0.0011


func _ready() -> void:
	add_to_group("world")
	_post = LookPost.attach(self)
	LookToonify.attach(self)
	var sea := get_node_or_null("Sea") as MeshInstance3D
	if sea and sea.mesh:
		_sea_material = sea.mesh.surface_get_material(0) as ShaderMaterial
	if world_environment and world_environment.environment:
		var env := world_environment.environment
		_base_saturation = env.adjustment_saturation
		_base_contrast = env.adjustment_contrast
		_base_fog_density = env.fog_density
	# Wait until everything in the scene is ready, then load the save.
	await get_tree().process_frame
	SaveGame.load_into(self)


## Island mood at the active camera (blended, eased so it never snaps).
func _update_mood(delta: float) -> void:
	_mood_timer -= delta
	if _mood_timer <= 0.0 or _mood_target.is_empty():
		var cam := get_viewport().get_camera_3d()
		var pos := cam.global_position if cam else Vector3.ZERO
		_mood_target = _grading.sample(get_tree(), pos, 0.25)
		_mood_timer = 0.25
	if _mood.is_empty():
		_mood = _mood_target.duplicate()
		return
	var k := 1.0 - exp(-delta * 1.5)
	for key in _mood_target:
		var v: Variant = _mood_target[key]
		if v is Color:
			_mood[key] = (_mood[key] as Color).lerp(v, k)
		else:
			_mood[key] = lerpf(_mood[key], v, k)


func _process(delta: float) -> void:
	if sun == null:
		return
	_update_mood(delta)
	var m_light: Color = _mood.light
	var m_amb: Color = _mood.ambient
	var m_sky: Color = _mood.sky

	var t: float = GameClock.time_of_day
	# Sun rises at 6, peaks at 12, sets at 18. Negative height = below the horizon.
	var angle: float = (t - 6.0) / 12.0 * PI
	var sun_height: float = sin(angle)
	var morning: bool = t < 12.0

	# 1 at full day, 0 once the sun is just below the horizon (a long golden hour).
	var daylight: float = smoothstep(-0.08, 0.2, sun_height)
	# Twilight colours peak around sunrise/sunset and linger for about an hour after sunset.
	var dusk: float = exp(-pow((sun_height + 0.04) / 0.24, 2.0))
	# 1 at deep night (stars, moonlight).
	var night: float = 1.0 - smoothstep(-0.4, -0.04, sun_height)
	# Fresh morning: a soft peach-lilac cast that lasts into the early morning.
	var fresh: float = (1.0 - smoothstep(0.1, 0.6, sun_height)) * daylight if morning else 0.0

	var sun_rot := Vector3(-sun_height * deg_to_rad(80.0) - deg_to_rad(5.0), deg_to_rad(-30.0), 0.0)
	var sun_dir := Basis.from_euler(sun_rot).z
	# The moon sits roughly opposite the sun.
	var moon_rot := Vector3(sun_height * deg_to_rad(70.0) - deg_to_rad(8.0), deg_to_rad(150.0), 0.0)
	var moon_dir := Basis.from_euler(moon_rot).z

	# One DirectionalLight: sun by day, moon by night (so nights stay readable with soft shadows).
	if daylight > 0.0 or night < 0.3:
		sun.rotation = sun_rot
		sun.light_energy = sun_energy * daylight * lerpf(1.0, 0.9, dusk)
		var golden: float = 1.0 - smoothstep(0.12, 0.7, sun_height)
		var low_col := morning_sun_color if morning else golden_sun_color
		var edge_col := morning_sun_color.lerp(dusk_sun_color, 0.4) if morning else dusk_sun_color
		var c := day_sun_color.lerp(low_col, golden).lerp(edge_col, clampf(dusk * 1.3, 0.0, 1.0))
		sun.light_color = c * m_light
	else:
		sun.rotation = moon_rot
		sun.light_energy = moon_energy * smoothstep(0.3, 0.8, night)
		sun.light_color = moon_color * m_light.lerp(Color(1, 1, 1), 0.5)
	sun.visible = sun.light_energy > 0.01

	if _post:
		_post.set_param("night", night)

	if world_environment == null or world_environment.environment == null:
		return
	var env := world_environment.environment
	var twi_top := dawn_sky_top if morning else dusk_sky_top
	var twi_hor := dawn_sky_horizon if morning else dusk_sky_horizon
	var top := night_sky_top.lerp(day_sky_top, daylight).lerp(twi_top, dusk * 0.8)
	var horizon := night_sky_horizon.lerp(day_sky_horizon, daylight).lerp(twi_hor, maxf(dusk, fresh * 0.45))
	top = top.lerp(dawn_sky_top, fresh * 0.25)
	var fog_mood: Color = _mood.fog
	top *= m_sky
	horizon *= m_sky
	horizon = horizon.lerp(fog_mood, 0.2 * daylight * (1.0 - dusk))

	var sky_material: Material = env.sky.sky_material if env.sky else null
	if sky_material is ShaderMaterial:
		var sm := sky_material as ShaderMaterial
		sm.set_shader_parameter("top_color", top)
		sm.set_shader_parameter("horizon_color", horizon)
		sm.set_shader_parameter("ground_color", horizon.lerp(day_sea_deep.lerp(night_sea_deep, night), 0.5))
		sm.set_shader_parameter("sun_direction", sun_dir)
		sm.set_shader_parameter("moon_direction", moon_dir)
		sm.set_shader_parameter("night", night)
		sm.set_shader_parameter("dusk", dusk)
		sm.set_shader_parameter("sun_color", day_sun_color.lerp(twi_hor, dusk * 0.6))
		var glow_twi := Color(1.0, 0.62, 0.55) if morning else Color(1.0, 0.52, 0.26)
		sm.set_shader_parameter("glow_color", Color(1.0, 0.88, 0.66).lerp(glow_twi, dusk))
		var lit_twi := Color(1.0, 0.80, 0.76) if morning else Color(1.0, 0.74, 0.50)
		var shade_twi := Color(0.62, 0.52, 0.72) if morning else Color(0.58, 0.42, 0.58)
		var cloud_lit := Color(1.0, 0.99, 0.96).lerp(lit_twi, dusk).lerp(Color(0.30, 0.36, 0.54), night)
		var cloud_dark := Color(0.68, 0.74, 0.90).lerp(shade_twi, dusk).lerp(Color(0.10, 0.13, 0.25), night)
		sm.set_shader_parameter("cloud_light", cloud_lit * m_sky)
		sm.set_shader_parameter("cloud_shade", cloud_dark * m_sky)
		# Thinner clouds at night so the stars show; a bit more texture at dusk.
		sm.set_shader_parameter("cloud_coverage", lerpf(0.46, 0.32, night) + dusk * 0.04)
	elif sky_material is ProceduralSkyMaterial:
		var psm := sky_material as ProceduralSkyMaterial
		psm.sky_top_color = top
		psm.sky_horizon_color = horizon
		psm.ground_horizon_color = horizon

	# Ambient light: cool fill by day, fresh lilac at dawn, warm at dusk, blue moonlit nights.
	var twi_amb := dawn_ambient if morning else dusk_ambient
	var amb := night_ambient.lerp(day_ambient, daylight).lerp(twi_amb, maxf(dusk * 0.6, fresh * 0.5))
	if env.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR:
		env.ambient_light_color = amb * m_amb
		env.ambient_light_energy = lerpf(0.85, 0.75, daylight)
	else:
		env.ambient_light_energy = lerpf(0.45, 1.0, daylight)
	# Distant islands fade into a haze: horizon colour mixed with the island's mood.
	var haze_col := horizon.lerp(top, 0.15).lerp(fog_mood * lerpf(0.25, 1.0, daylight), 0.3 * (1.0 - night * 0.6))
	env.fog_light_color = haze_col
	env.fog_density = _base_fog_density * float(_mood.haze) * lerpf(1.0, 1.25, dusk)
	env.adjustment_saturation = _base_saturation * float(_mood.sat) * lerpf(1.0, 0.72, night)
	env.adjustment_contrast = _base_contrast * float(_mood.contrast)

	if _sea_material:
		var dark := 1.0 - daylight
		_sea_material.set_shader_parameter("deep_color", day_sea_deep.lerp(night_sea_deep, dark))
		_sea_material.set_shader_parameter("shallow_color", day_sea_shallow.lerp(night_sea_shallow, dark))
		_sea_material.set_shader_parameter("far_color", horizon.lerp(day_sea_deep.lerp(night_sea_deep, dark), 0.6))
		_sea_material.set_shader_parameter("foam_color", Color(0.97, 0.98, 0.95).lerp(Color(0.55, 0.62, 0.78), night))
