extends Node3D
## Decorative (non-gameplay) animal: put this on the root of an instanced creature
## .glb (e.g. res://assets/creatures/puffin/puffin.glb). Plays one looping clip,
## hides the bandage, and can bob on the water or wander in a slow circle.
## Used by clue scenes (bobbing puffins, homecoming puffins, foraging hedgehog).

## Animation to loop: idle, walk, fly or sleep.
@export var clip: String = "idle"
@export var speed_scale: float = 1.0
## Up-and-down bob (metres), e.g. for floating on the sea.
@export var bob_height: float = 0.0
@export var bob_speed: float = 1.6
## Circle around the starting spot (metres); 0 = stay put.
@export var orbit_radius: float = 0.0
## Radians per second; negative goes the other way round.
@export var orbit_speed: float = 0.5
## Extra height wave while circling (for flying birds swooping).
@export var orbit_dip: float = 0.0

var _home: Vector3
var _phase: float


func _ready() -> void:
	_home = position
	_phase = randf() * TAU
	var bandage := find_child("Bandage", true, false)
	if bandage is Node3D:
		bandage.visible = false
	var players := find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return
	var player: AnimationPlayer = players[0]
	if not player.has_animation(clip):
		return
	player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	player.speed_scale = speed_scale
	player.play(clip)
	player.seek(randf() * player.current_animation_length, true)
	set_process(bob_height != 0.0 or orbit_radius > 0.0)


func _process(delta: float) -> void:
	_phase += delta
	var pos := _home
	if orbit_radius > 0.0:
		var a := _phase * orbit_speed
		var offset := Vector3(cos(a), 0.0, sin(a)) * orbit_radius
		pos += offset + Vector3.UP * sin(a * 2.0) * orbit_dip
		var heading := Vector3(-sin(a), 0.0, cos(a)) * signf(orbit_speed)
		rotation.y = atan2(-heading.x, -heading.z)
	if bob_height != 0.0:
		pos.y += sin(_phase * bob_speed) * bob_height
		rotation.z = sin(_phase * bob_speed * 0.5) * 0.08
	position = pos
