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
## The wait key (time_skip) waits one hour, at most WAIT_HOURS_PER_DAY times a
## day, so feed, wait x10, sleep stops being the loop (playtest round 4, B4).
## A guess. Sleeping and skip_to_hour are not limited.
const WAIT_HOURS_PER_DAY := 3
var waited_today: int = 0


func _ready() -> void:
	time_of_day = start_hour
	_last_hour = int(time_of_day)


func _process(delta: float) -> void:
	# Co-op: only the host moves the clock; clients get it from Net.
	if paused or not multiplayer.is_server():
		return
	advance_hours(delta * 24.0 / (minutes_per_day * 60.0))


func _unhandled_input(event: InputEvent) -> void:
	# The wait key: one hour ahead, a few times a day (host only).
	if event.is_action_pressed("time_skip") and multiplayer.is_server():
		wait_hour()


## Waits one hour if today's waits aren't used up; false (with a gentle
## message) when they are.
func wait_hour() -> bool:
	var ev := get_node_or_null("/root/Events")
	if waited_today >= WAIT_HOURS_PER_DAY:
		if ev:
			var msg := "You've waited enough for one day. The rest of it is yours; the hammock is for after 18:00."
			var net := get_node_or_null("/root/Net")
			if net != null and net.has_method("run_for_peer"):
				net.run_for_peer(1, func() -> void: ev.notify(msg))
			else:
				ev.notify(msg)
		return false
	waited_today += 1
	advance_hours(1.0)
	return true


## Moves the clock forward one hour boundary at a time, so every hour and
## day signal fires even when skipping ahead (for example when sleeping).
func advance_hours(hours: float) -> void:
	while hours > 0.0:
		var to_next_hour: float = floor(time_of_day) + 1.0 - time_of_day
		var step: float = minf(hours, to_next_hour)
		time_of_day += step
		hours -= step
		if time_of_day >= 24.0 - 0.00001:
			time_of_day = 0.0
			day += 1
			waited_today = 0
			day_started.emit(day)
		var hour := int(time_of_day + 0.00001)
		if hour != _last_hour:
			_last_hour = hour
			hour_changed.emit(hour)


## Co-op clients: the host's day and time arrived (see Net). Sets the clock
## without running it and fires the hour/day signals for anything that shows
## them (game logic listening to them only acts on the host).
func set_from_host(new_day: int, new_time: float) -> void:
	var new_hour := int(new_time + 0.00001)
	var day_changed := new_day != day
	day = new_day
	time_of_day = new_time
	if day_changed:
		day_started.emit(day)
	if new_hour != _last_hour:
		_last_hour = new_hour
		hour_changed.emit(new_hour)


## Skips ahead to the next time the clock shows this hour.
func skip_to_hour(hour: float) -> void:
	var diff := hour - time_of_day
	if diff <= 0.0:
		diff += 24.0
	advance_hours(diff)


## 0.0 at midnight, 0.5 at noon.
func day_fraction() -> float:
	return time_of_day / 24.0


## The hammock works from dusk until dawn: SLEEP_FROM .. SLEEP_UNTIL (hours).
## Before that the day is there to be used (playtest round 3, B11). Guesses.
const SLEEP_FROM := 18.0
const SLEEP_UNTIL := 6.0


func can_sleep_now() -> bool:
	return time_of_day >= SLEEP_FROM or time_of_day < SLEEP_UNTIL


func is_night() -> bool:
	return time_of_day < 6.0 or time_of_day >= 20.0


## "Day 3, 14:05"
func describe() -> String:
	var h := int(time_of_day)
	var m := int((time_of_day - h) * 60.0)
	return "Day %d, %02d:%02d" % [day, h, m]
