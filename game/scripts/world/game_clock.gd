extends Node
## Global in-game clock (autoload "GameClock").
##
## One clock for the whole game, so every system (sun, creatures' bedtimes,
## feeding, recovery) reads the same time. Kept as the single source of truth
## so a future co-op host can own it and sync it to other players.

signal hour_changed(hour: int)
signal day_started(day: int)

## Real-time minutes for one full in-game day.
@export var minutes_per_day: float = 20.0
## Hour the game starts at (0-24).
@export var start_hour: float = 8.0

var day: int = 1
## Current time of day in hours, 0.0 to 24.0.
var time_of_day: float = 8.0
var paused: bool = false

var _last_hour: int = -1


func _ready() -> void:
	time_of_day = start_hour
	_last_hour = int(time_of_day)


func _process(delta: float) -> void:
	if paused:
		return
	advance_hours(delta * 24.0 / (minutes_per_day * 60.0))


func _unhandled_input(event: InputEvent) -> void:
	# Debug helper: skip ahead one hour.
	if event.is_action_pressed("time_skip"):
		advance_hours(1.0)


## Moves the clock forward, firing hour and day signals along the way.
func advance_hours(hours: float) -> void:
	time_of_day += hours
	while time_of_day >= 24.0:
		time_of_day -= 24.0
		day += 1
		day_started.emit(day)
	var hour := int(time_of_day)
	if hour != _last_hour:
		_last_hour = hour
		hour_changed.emit(hour)


## 0.0 at midnight, 0.5 at noon.
func day_fraction() -> float:
	return time_of_day / 24.0


func is_night() -> bool:
	return time_of_day < 6.0 or time_of_day >= 20.0


## "Day 3, 14:05"
func describe() -> String:
	var h := int(time_of_day)
	var m := int((time_of_day - h) * 60.0)
	return "Day %d, %02d:%02d" % [day, h, m]
