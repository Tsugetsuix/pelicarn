extends "res://scripts/art/npc_look.gd"
## Animates the walking Archivist Wren of the guided opening (wren_guide.gd).
## Reads the guide's `anim` ("idle", "walk", "crouch", "talk", "wave") and
## `move_speed`; walks or jogs while she moves, bends low (squashed body,
## spine leaning forward, like the player's crouch) while creeping, talks
## while a line shows, otherwise the usual NPC idles from npc_look.gd.
## Looks only: never changes the guide.

## How low she gets when crouching (1 = no change).
const CROUCH_SQUASH := 0.72
## Forward lean of the spine when fully crouched (radians).
const CROUCH_LEAN := -0.7

var _crouch: float = 0.0


func _choose(delta: float) -> Array:
	var g := _npc
	if g == null:
		return ["idle", 1.0]
	var a := str(g.get("anim"))
	var sp := float(g.get("move_speed"))
	_crouch = move_toward(_crouch, 1.0 if a.begins_with("crouch") else 0.0, delta * 4.0)
	scale = Vector3(_rest_scale.x, _rest_scale.y * lerpf(1.0, CROUCH_SQUASH, _crouch), _rest_scale.z)
	if sp > 0.3:
		if sp > RUN_FROM and _crouch < 0.5:
			return ["run", _gait_rate("run", sp)]
		return ["walk", _gait_rate("walk", maxf(sp, 0.6))]
	if a == "talk":
		return [_talk_clip, 1.0]
	if a == "wave":
		return ["wave", 1.0]
	if _crouch > 0.5:
		return ["idle", 0.7]
	return super._choose(delta)


func _procedural(delta: float) -> void:
	super._procedural(delta)
	if _skel and _crouch > 0.01:
		_turn_bone("spine", 0.0, CROUCH_LEAN * _crouch)
