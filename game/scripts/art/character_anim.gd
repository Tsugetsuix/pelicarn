extends Node3D
## Animates the player model (assets/characters/player/player.glb).
##
## Sits on Player/Visual/Model. Only reads the player (velocity, is_on_floor,
## carried, riding, first_person) and picks a clip: idle, walk, run, carry,
## carry_idle, jump, talk. Also follows the first-person rule from player.gd:
## in first person the model only casts its shadow.

## Ground speed (m/s) that one playback of each clip matches.
const WALK_STRIDE := 1.15
const RUN_STRIDE := 1.75
## Above this speed the run clip is used.
const RUN_FROM := 6.5

var _body: CharacterBody3D
var _anim: AnimationPlayer
var _air_time: float = 0.0
var _talking: bool = false
var _first_person: bool = false


func _ready() -> void:
	var n := get_parent()
	while n and not (n is CharacterBody3D):
		n = n.get_parent()
	_body = n as CharacterBody3D
	_anim = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim:
		for clip in _anim.get_animation_list():
			_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	var events := get_node_or_null("/root/Events")
	if events and events.has_signal("dialogue_requested"):
		# Dialogue opens for the player on this machine only (co-op).
		events.dialogue_requested.connect(func(_s, _l): _talking = _body != null and _body.is_multiplayer_authority())
	_play("idle", 1.0)


func _process(delta: float) -> void:
	if _body == null or _anim == null:
		return
	_update_first_person()
	var v := _body.velocity
	var speed := Vector2(v.x, v.z).length()
	# Co-op: other players' bodies aren't simulated here; use what they sent.
	var on_floor: bool = _body.is_on_floor() if _body.is_multiplayer_authority() else bool(_body.get("net_on_floor"))
	_air_time = 0.0 if on_floor else _air_time + delta
	var carried = _body.get("carried")
	var carrying: bool = carried != null and is_instance_valid(carried)
	var events := get_node_or_null("/root/Events")
	if _talking and (events == null or not events.get("ui_open")):
		_talking = false

	if _body.get("riding"):
		_play("carry_idle" if carrying else "idle", 1.0)
	elif _air_time > 0.15:
		_play("jump", 1.0)
	elif carrying:
		if speed > 0.3:
			_play("carry", clampf(speed / WALK_STRIDE, 0.6, 5.0))
		else:
			_play("carry_idle", 1.0)
	elif _talking:
		_play("talk", 1.0)
	elif speed > RUN_FROM:
		_play("run", clampf(speed / RUN_STRIDE, 0.6, 5.5))
	elif speed > 0.3:
		_play("walk", clampf(speed / WALK_STRIDE, 0.6, 5.0))
	else:
		_play("idle", 1.0)


func _play(clip: String, speed_scale: float) -> void:
	if not _anim.has_animation(clip):
		return
	_anim.speed_scale = speed_scale
	if _anim.current_animation != clip:
		_anim.play(clip, 0.15)


## player.gd hides direct children of Visual in first person by switching
## them to shadows-only; do the same for every mesh inside this model.
func _update_first_person() -> void:
	# Co-op: someone else in first person still shows their body to us.
	var fp: bool = bool(_body.get("first_person")) and _body.is_multiplayer_authority()
	if fp == _first_person:
		return
	_first_person = fp
	var mode := (GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if fp
		else GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	for m in find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).cast_shadow = mode
