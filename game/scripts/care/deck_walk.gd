extends RefCounted
## Pen-local waypoints through the open front door. No body leaves the pen.
## Threshold, hours, positions and walking speeds are playtest guesses.
const DOOR := Vector3(0, 0, -4.4)


static func fit(c: Node3D) -> bool:
	return is_instance_valid(c) and c.enclosure != null and c.state == 1 and c.recovery >= 50.0 \
		and c.carrier == null and not c.in_treatment and c.size() != "huge"


static func ready(c: Node3D) -> bool:
	return fit(c) and c.fed_today and c.ate_right_food and c.care_mood.seconds_since_fed() >= c.care_mood.EAT_TILL \
		and GameClock.time_of_day >= 7 and GameClock.time_of_day < 18 and not c.is_sleep_time(GameClock.time_of_day)


static func clear(mood: Node) -> void:
	mood.creature.remove_meta("on_deck_walk")
	if mood._grab and mood._grab.has_meta("catch_job"):
		mood._grab.remove_meta("catch_job")


## Take a turn on the open strip between pens, pause to look about, then
## head back through the door. Same phase everywhere from the shared clock.
static func stroll(pen: Node3D) -> Vector3:
	var phase := fmod(GameClock.time_of_day + pen.position.z * 0.02, 1.0)
	if phase >= 0.64:
		return Vector3.ZERO
	var x := 1.0 + 1.5 * sin(TAU * phase / 0.64)
	return Vector3(x, 0, -7.5 + 0.32 * cos(phase * TAU * 3))


static func step(mood: Node, pen: Node3D, delta: float, goal: Vector3, catch_job: Node) -> bool:
	var c: Node3D = mood.creature
	if goal == Vector3.ZERO and not c.has_meta("on_deck_walk"):
		return false
	var here := pen.to_local(c.to_global(mood._off))
	here.y = 0
	if goal == Vector3.ZERO and here.z >= DOOR.z - 0.1:
		clear(mood)
		return false
	var stage := str(c.get_meta("on_deck_walk", "door"))
	if stage == "door" and here.distance_to(DOOR) < 0.12:
		stage = "outside"
	c.set_meta("on_deck_walk", stage)
	var target := DOOR if stage == "door" or goal == Vector3.ZERO else goal
	if here.z > -6.3 and target == goal and here.z <= DOOR.z + 0.12:
		target.x = 0
	elif here.z < -6.4 and target == DOOR and absf(here.x) > 0.15:
		target = Vector3(0, 0, -6.4)
	var diff: Vector3 = c.to_local(pen.to_global(target)) - mood._off
	diff.y = 0
	mood._off += diff.limit_length(delta * (2.1 if catch_job else 1.15))
	mood._update_grab()
	if catch_job and here.z < -6.2:
		mood._grab.set_meta("catch_job", catch_job)
	elif mood._grab.has_meta("catch_job"):
		mood._grab.remove_meta("catch_job")
	mood.activity = "deck"
	mood._bubble.visible = false
	mood.anim_name = "walk" if diff.length() > 0.08 else "idle"
	if mood.anim_name == "walk":
		mood._yaw = lerp_angle(mood._yaw, atan2(-diff.x, -diff.z), 1.0 - exp(-10.0 * delta))
	c.body_visual.rotation = Vector3(0, mood._yaw, 0)
	c.body_visual.position = mood._off + Vector3.UP * c.brain.LOOSE_BODY_Y
	return true
