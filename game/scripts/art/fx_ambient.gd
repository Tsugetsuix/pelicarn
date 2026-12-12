extends Node3D
## Holder for an island's ambient effects (made by FxKit.ambient). A few times a second
## it switches its effects on only while a camera is near, follows the clock for effects
## tagged with meta "night_only" (fireflies), "day_only" (butterflies) or "dawn_only"
## (morning mist), and moves effects tagged "follow" (leaves, snow...) to stay round the
## camera (inside the island's radius); their particles live in world space.

@export var active_range := 230.0
## Set these to use it straight in a scene (scenes/fx/ambience.tscn): the effects of
## FxKit.THEME_AMBIENCE[theme] round this node (its origin = island centre at sea level).
@export var theme := ""
@export var radius := 40.0
## Ground height above this node's origin.
@export var ground := 1.5

var _t := 0.0
var _was_near := false


func _ready() -> void:
	if theme != "" and get_child_count() == 0:
		FxKit.populate(self, theme, radius, ground)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	var cam := get_viewport().get_camera_3d()
	var near := cam != null and cam.global_position.distance_to(global_position) < active_range
	var clock := get_node_or_null("/root/GameClock")
	var night: bool = clock != null and clock.is_night()
	var hour: float = clock.time_of_day if clock else 12.0
	var cam_local := Vector3.ZERO
	if cam:
		cam_local = to_local(cam.global_position)
		cam_local.y = 0.0
		if cam_local.length() > radius:
			cam_local = cam_local.normalized() * radius
	for c in get_children():
		if near and c.has_meta("follow") and c is Node3D:
			(c as Node3D).position = Vector3(cam_local.x, (c as Node3D).position.y, cam_local.z)
		var on := near
		if c.has_meta("night_only"):
			on = on and night
		if c.has_meta("day_only"):
			on = on and not night
		if c.has_meta("dawn_only"):
			on = on and hour >= 4.5 and hour < 9.5
		if c is Node3D:
			(c as Node3D).visible = near
		if c.has_method("set_emitting"):
			c.set_emitting(on)
			if on and near and not _was_near:
				for p in c.get_children():
					if p is GPUParticles3D:
						(p as GPUParticles3D).restart()
	_was_near = near
