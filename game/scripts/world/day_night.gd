extends Node3D
## Turns the sun and tints the sky, fog, ambient light and sea to match GameClock.
## Works with the stylized sky shader (res://shaders/stylized_sky.gdshader) and still
## supports a plain ProceduralSkyMaterial. At night the Sun light becomes soft moonlight.

@export var sun: DirectionalLight3D
@export var world_environment: WorldEnvironment

@export_group("Sun")
@export var day_sun_color: Color = Color(1.0, 0.94, 0.82)
@export var golden_sun_color: Color = Color(1.0, 0.82, 0.6)
@export var dusk_sun_color: Color = Color(1.0, 0.58, 0.32)
@export var moon_color: Color = Color(0.62, 0.72, 1.0)
@export var sun_energy: float = 1.25
@export var moon_energy: float = 0.15

@export_group("Sky")
@export var day_sky_top: Color = Color(0.30, 0.58, 0.93)
@export var day_sky_horizon: Color = Color(0.74, 0.88, 0.99)
@export var dusk_sky_top: Color = Color(0.36, 0.30, 0.62)
@export var dusk_sky_horizon: Color = Color(1.0, 0.62, 0.42)
@export var night_sky_top: Color = Color(0.03, 0.05, 0.15)
@export var night_sky_horizon: Color = Color(0.11, 0.15, 0.32)

@export_group("Ambient light")
@export var day_ambient: Color = Color(0.64, 0.72, 0.88)
@export var dusk_ambient: Color = Color(0.72, 0.56, 0.66)
@export var night_ambient: Color = Color(0.20, 0.25, 0.44)

@export_group("Sea")
@export var day_sea_deep: Color = Color(0.04, 0.30, 0.55)
@export var night_sea_deep: Color = Color(0.02, 0.07, 0.14)
@export var day_sea_shallow: Color = Color(0.30, 0.84, 0.80)
@export var night_sea_shallow: Color = Color(0.06, 0.20, 0.26)

var _sea_material: ShaderMaterial


func _ready() -> void:
	add_to_group("world")
	var sea := get_node_or_null("Sea") as MeshInstance3D
	if sea and sea.mesh:
		_sea_material = sea.mesh.surface_get_material(0) as ShaderMaterial
	# Wait until everything in the scene is ready, then load the save.
	await get_tree().process_frame
	SaveGame.load_into(self)


func _process(_delta: float) -> void:
	if sun == null:
		return
	var t: float = GameClock.time_of_day
	# Sun rises at 6, peaks at 12, sets at 18. Negative height = below the horizon.
	var angle: float = (t - 6.0) / 12.0 * PI
	var sun_height: float = sin(angle)

	# 1 at full day, 0 once the sun is just below the horizon.
	var daylight: float = smoothstep(-0.05, 0.35, sun_height)
	# Twilight colours peak around sunrise/sunset and linger for about an hour after sunset.
	var dusk: float = exp(-pow((sun_height + 0.08) / 0.22, 2.0))
	# 1 at deep night (stars, moonlight).
	var night: float = 1.0 - smoothstep(-0.45, -0.05, sun_height)

	var sun_rot := Vector3(-sun_height * deg_to_rad(80.0) - deg_to_rad(5.0), deg_to_rad(-30.0), 0.0)
	var sun_dir := Basis.from_euler(sun_rot).z
	# The moon sits roughly opposite the sun.
	var moon_rot := Vector3(sun_height * deg_to_rad(70.0) - deg_to_rad(8.0), deg_to_rad(150.0), 0.0)
	var moon_dir := Basis.from_euler(moon_rot).z

	# One DirectionalLight: sun by day, moon by night (so nights stay readable with soft shadows).
	if daylight > 0.0 or night < 0.3:
		sun.rotation = sun_rot
		sun.light_energy = sun_energy * daylight
		# Golden mornings/afternoons, orange at sunrise and sunset.
		var golden: float = 1.0 - smoothstep(0.15, 0.75, sun_height)
		sun.light_color = day_sun_color.lerp(golden_sun_color, golden).lerp(dusk_sun_color, clampf(dusk * 1.3, 0.0, 1.0))
	else:
		sun.rotation = moon_rot
		sun.light_energy = moon_energy * smoothstep(0.3, 0.8, night)
		sun.light_color = moon_color
	sun.visible = sun.light_energy > 0.01

	if world_environment == null or world_environment.environment == null:
		return
	var env := world_environment.environment
	var top := night_sky_top.lerp(day_sky_top, daylight).lerp(dusk_sky_top, dusk * 0.85)
	var horizon := night_sky_horizon.lerp(day_sky_horizon, daylight).lerp(dusk_sky_horizon, dusk)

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
		sm.set_shader_parameter("sun_color", day_sun_color.lerp(dusk_sun_color, dusk))
		sm.set_shader_parameter("glow_color", Color(1.0, 0.86, 0.62).lerp(Color(1.0, 0.5, 0.3), dusk))
		var cloud_lit := Color(1.0, 0.98, 0.94).lerp(Color(1.0, 0.72, 0.58), dusk).lerp(Color(0.24, 0.28, 0.42), night)
		var cloud_dark := Color(0.70, 0.75, 0.90).lerp(Color(0.55, 0.42, 0.62), dusk).lerp(Color(0.10, 0.12, 0.22), night)
		sm.set_shader_parameter("cloud_light", cloud_lit)
		sm.set_shader_parameter("cloud_shade", cloud_dark)
		# Thinner clouds at night so the stars show.
		sm.set_shader_parameter("cloud_coverage", lerpf(0.46, 0.34, night))
	elif sky_material is ProceduralSkyMaterial:
		var psm := sky_material as ProceduralSkyMaterial
		psm.sky_top_color = top
		psm.sky_horizon_color = horizon
		psm.ground_horizon_color = horizon

	# Ambient light: cool fill by day, warm-pink at dusk, blue moonlit nights (never pitch black).
	if env.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR:
		env.ambient_light_color = night_ambient.lerp(day_ambient, daylight).lerp(dusk_ambient, dusk * 0.6)
		env.ambient_light_energy = lerpf(0.8, 0.75, daylight)
	else:
		env.ambient_light_energy = lerpf(0.35, 1.0, daylight)
	# Distant islands fade into the horizon colour.
	env.fog_light_color = horizon.lerp(top, 0.15)

	if _sea_material:
		var dark := 1.0 - daylight
		_sea_material.set_shader_parameter("deep_color", day_sea_deep.lerp(night_sea_deep, dark))
		_sea_material.set_shader_parameter("shallow_color", day_sea_shallow.lerp(night_sea_shallow, dark))
		_sea_material.set_shader_parameter("far_color", horizon.lerp(day_sea_deep.lerp(night_sea_deep, dark), 0.6))
		_sea_material.set_shader_parameter("foam_color", Color(0.97, 0.98, 0.95).lerp(Color(0.55, 0.62, 0.78), night))
