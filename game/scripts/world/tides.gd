class_name Tides
extends RefCounted
## The tide (content plan after round 7, feature 5, 2026-12-15). Only local
## water uses it (the tide pool in Gullrock's Seal Cove, tide_pool.gd); the
## sea, docking and every coastline stay as they are.
##
## Worked out from the shared clock (day and hour), so every machine agrees
## with nothing sent; sleeping and waiting just move it on. High water comes
## every PERIOD hours, so it comes about 0.8 h earlier each day and an evening
## player sees both low and high water over a few days. Guesses.

## Hours from one high water to the next (the real one is 12 h 25 min).
const PERIOD := 12.4
## Hour of the first high water on day 0.
const OFFSET := 3.0
## Below this level (0 = low, 1 = high) the tide counts as low.
const LOW_BELOW := 0.3


## 0 (low water) .. 1 (high water) on `day` at `hour`.
static func level_at(day: int, hour: float) -> float:
	var t := float(day) * 24.0 + hour
	return 0.5 + 0.5 * cos(TAU * (t - OFFSET) / PERIOD)


## Rising (true) or falling at `day`/`hour`.
static func rising_at(day: int, hour: float) -> bool:
	return level_at(day, hour + 0.05) > level_at(day, hour)


## The tide now (from GameClock), 0..1.
static func level(tree: SceneTree) -> float:
	var clock: Node = tree.root.get_node_or_null("GameClock") if tree else null
	if clock == null:
		return 0.5
	return level_at(int(clock.day), float(clock.time_of_day))


static func is_low(tree: SceneTree) -> bool:
	return level(tree) < LOW_BELOW
