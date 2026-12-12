extends Node3D
## Turns the sun and tints the sky to match GameClock.

@export var sun: DirectionalLight3D
@export var world_environment: WorldEnvironment

@export var day_sun_color: Color = Color(1.0, 0.95, 0.85)
@export var dusk_sun_color: Color = Color(1.0, 0.55, 0.3)
@export var day_sky_top: Color = Color(0.32, 0.6, 0.95)
@export var day_sky_horizon: Color = Color(0.75, 0.88, 1.0)
@export var dusk_sky_top: Color = Color(0.45, 0.3, 0.6)
@export var dusk_sky_horizon: Color = Color(1.0, 0.6, 0.4)
@export var night_sky_top: Color = Color(0.03, 0.05, 0.14)
@export var night_sky_horizon: Color = Color(0.1, 0.12, 0.25)


func _ready() -> void:
	add_to_group("world")
	# Wait until everything in the scene is ready, then load the save.
	await get_tree().process_frame
	SaveGame.load_into(self)


func _process(_delta: float) -> void:
	if sun == null:
		return
	var t: float = GameClock.time_of_day
	# Sun rises at 6, peaks at 12, sets at 18.
	var angle: float = (t - 6.0) / 12.0 * PI
	sun.rotation = Vector3(-sin(angle) * deg_to_rad(80.0) - deg_to_rad(5.0), deg_to_rad(-30.0), 0.0)

	# 1 at full day, 0 at night, smooth around sunrise and sunset.
	var daylight: float = clampf(sin(angle) * 3.0, 0.0, 1.0)
	# 1 near sunrise and sunset.
	var dusk: float = clampf(1.0 - absf(sin(angle)) * 4.0, 0.0, 1.0) if t > 4.5 and t < 19.5 else 0.0

	sun.light_energy = lerpf(0.0, 1.2, daylight)
	sun.light_color = day_sun_color.lerp(dusk_sun_color, dusk)
	sun.visible = daylight > 0.01

	if world_environment and world_environment.environment:
		var env := world_environment.environment
		var sky_mat := env.sky.sky_material as ProceduralSkyMaterial if env.sky else null
		var top := night_sky_top.lerp(day_sky_top, daylight).lerp(dusk_sky_top, dusk)
		var horizon := night_sky_horizon.lerp(day_sky_horizon, daylight).lerp(dusk_sky_horizon, dusk)
		if sky_mat:
			sky_mat.sky_top_color = top
			sky_mat.sky_horizon_color = horizon
			sky_mat.ground_horizon_color = horizon
		# Keep nights cozy and readable, never pitch black.
		env.ambient_light_energy = lerpf(0.35, 1.0, daylight)
