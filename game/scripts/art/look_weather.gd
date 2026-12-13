class_name LookWeather
extends RefCounted
## Cozy weather moods (visual only): "clear", "mist" (morning mist banks, soft low fog
## on the sea) and "drizzle" (light rain, softer grey-lilac sky, more cloud).
## scripts/art/look_air.gd draws it and day_night.gd softens the light for it.
##
## By default the weather follows the clock: some mornings are misty and now and then
## an afternoon has a few hours of drizzle (a fixed pattern from the day number, so
## every machine in co-op that has the same clock shows the same weather).
##
##   LookWeather.set_weather(get_tree(), "drizzle")   # force a mood (host decides in co-op)
##   LookWeather.set_weather(get_tree(), "mist", true) # ...and snap to it straight away
##   LookWeather.set_auto(get_tree())                 # back to the clock's pattern
##   LookWeather.get_weather(get_tree())              # what is showing (or blending to) now
##   LookWeather.scheduled(day, hour)                 # the clock's pattern, for the host to send
##
## Co-op later: the host reads get_weather() and sends it; clients call set_weather().
## Nothing here is saved: the clock pattern comes back by itself after loading.

const KINDS := ["clear", "mist", "drizzle"]

## How each mood looks (LookAir blends between these).
##   mist: low sea fog + mist banks; rain: drizzle streaks; cover: overcast sky;
##   dim: softer sun; haze: extra distance haze.
const LOOKS := {
	"clear": {"mist": 0.0, "rain": 0.0, "cover": 0.0, "dim": 0.0, "haze": 0.0},
	"mist": {"mist": 1.0, "rain": 0.0, "cover": 0.15, "dim": 0.3, "haze": 1.2},
	"drizzle": {"mist": 0.3, "rain": 1.0, "cover": 0.8, "dim": 0.45, "haze": 0.9},
}

const _META := "look_weather_forced"
const _SNAP := "look_weather_snap"


## Forces a weather mood. `instant` skips the slow blend (tests, loading).
static func set_weather(tree: SceneTree, kind: String, instant := false) -> void:
	if not kind in KINDS:
		push_warning("LookWeather: unknown weather '%s'" % kind)
		return
	tree.root.set_meta(_META, kind)
	if instant:
		tree.root.set_meta(_SNAP, true)


## Back to the clock's weather pattern.
static func set_auto(tree: SceneTree, instant := false) -> void:
	if tree.root.has_meta(_META):
		tree.root.remove_meta(_META)
	if instant:
		tree.root.set_meta(_SNAP, true)


static func is_auto(tree: SceneTree) -> bool:
	return not tree.root.has_meta(_META)


## The weather to show now: the forced one, else the clock's pattern.
static func get_weather(tree: SceneTree) -> String:
	if tree.root.has_meta(_META):
		return tree.root.get_meta(_META)
	var clock := tree.root.get_node_or_null("GameClock")
	if clock == null:
		return "clear"
	return scheduled(int(clock.get("day")), float(clock.get("time_of_day")))


## True once after set_weather(..., true): LookAir then jumps to the new look.
static func take_snap(tree: SceneTree) -> bool:
	if tree.root.has_meta(_SNAP):
		tree.root.remove_meta(_SNAP)
		return true
	return false


## The clock's weather pattern: day 1 is always clear; about 2 mornings in 5 are misty
## (until mid-morning) and about 1 day in 4 has 2-4 hours of drizzle in the afternoon.
static func scheduled(day: int, hour: float) -> String:
	if day <= 1:
		return "clear"
	if _roll(day, 1) < 0.4:
		var mist_end := 8.5 + _roll(day, 2) * 1.5
		if hour >= 4.0 and hour < mist_end:
			return "mist"
	if _roll(day, 3) < 0.25:
		var start := 11.0 + _roll(day, 4) * 5.0
		if hour >= start and hour < start + 2.0 + _roll(day, 5) * 2.0:
			return "drizzle"
	return "clear"


## Repeatable 0..1 number for (day, k).
static func _roll(day: int, k: int) -> float:
	var h := hash("pelicarn-weather-%d-%d" % [day, k])
	return float(h & 0xFFFF) / 65535.0
