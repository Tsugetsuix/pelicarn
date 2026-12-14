class_name DirInput
extends RefCounted
## Turns input events into single "direction pressed" taps for the mini-games:
## the move keys, the arrow keys, the d-pad and the left stick all count.
##
## A stick sends many motion events while it is held over, and Godot reports
## each of them as "pressed"; this only answers once per push, with a little
## give (it has to come back towards the middle before it counts again).
##
## Directions: 0 up, 1 right, 2 down, 3 left (the mini-games' turning order).

const ACTIONS := [
	["move_forward", "ui_up"],
	["move_right", "ui_right"],
	["move_back", "ui_down"],
	["move_left", "ui_left"],
]
## How far the stick must lean to count, and how far back to re-arm.
const PRESS_AT := 0.6
const RELEASE_AT := 0.35

var _held: Array[bool] = [false, false, false, false]


## The direction this event pressed (0..3), or -1.
func pressed(event: InputEvent) -> int:
	if event is InputEventJoypadMotion:
		return _stick(event as InputEventJoypadMotion)
	if event is InputEventMouseMotion:
		return -1
	if not event.is_pressed() or event.is_echo():
		return -1
	for i in ACTIONS.size():
		for a in ACTIONS[i]:
			if InputMap.has_action(a) and event.is_action_pressed(a):
				return i
	return -1


func _stick(e: InputEventJoypadMotion) -> int:
	var pairs := {}
	match e.axis:
		JOY_AXIS_LEFT_X:
			pairs = {1: maxf(e.axis_value, 0.0), 3: maxf(-e.axis_value, 0.0)}
		JOY_AXIS_LEFT_Y:
			pairs = {0: maxf(-e.axis_value, 0.0), 2: maxf(e.axis_value, 0.0)}
		_:
			return -1
	var out := -1
	for dir in pairs:
		var v: float = pairs[dir]
		if _held[dir]:
			if v < RELEASE_AT:
				_held[dir] = false
		elif v >= PRESS_AT:
			_held[dir] = true
			out = dir
	return out


func reset() -> void:
	_held = [false, false, false, false]
