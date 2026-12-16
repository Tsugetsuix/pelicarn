class_name CameraFeel
extends Node
## Context camera (UI overhaul, "make it feel alive"). Child "CameraFeel" of
## the player this machine controls; only touches that player's camera
## through player.cam_fov_extra / cam_distance_extra / cam_shake_offset, so
## nothing here is game state and co-op is unaffected.
## - crouching pulls the camera in a little (you're sneaking),
## - carrying something or standing on deck gives a bit more room,
## - gliding widens the view,
## - in a dialogue the camera turns to frame the speaker,
## - catching an animal, a hard landing or an animal bolting right next to
##   you gives a small shake / punch.

var player: CharacterBody3D
var _trauma := 0.0
var _punch := 0.0
var _t := 0.0
var _scan := 0.0
var _fleeing := {}
var _speaker: Node3D = null
var _indoors := false

## Metres the camera comes in indoors (4.5 m -> about 2.8 m).
const INDOOR_PULL := 1.7
## A roof closer than this above the player's feet counts as indoors.
const ROOF_CHECK := 6.0
## Round 6 (item 10): talking to someone closer than this (m, flat) steps the
## player back a little (at most CLOSE_NUDGE m, NUDGE_SPEED m/s) and the camera
## stays wider, so it isn't chest to chest.
const CLOSE_TALK := 1.6
const CLOSE_NUDGE := 0.6
const NUDGE_SPEED := 1.4
var _nudged := 0.0
var _close := false
## Round 6 (video review, 4:55): the glider's canopy and brass handle filled
## the middle of the screen. While gliding the camera rises this far (metres)
## so it looks over the canopy (its top is about 3.1 m above the feet).
const GLIDE_RISE := 1.7
## Metres per second the rise eases in and out.
const RISE_SPEED := 2.5
var _rise := 0.0

## Round 8 (newcomer F5, B4): people (Wren, crew) between the camera and the
## player, or right at the lens, hide on this machine while they are in the way
## (a body filling the screen reads as a bug). Metres from the lens, and from
## the camera-to-player line, inside which someone is hidden; HIDE_SLACK keeps
## them hidden a little longer so they don't flicker.
const PEOPLE_LENS := 1.1
const PEOPLE_LINE := 0.7
const HIDE_SLACK := 0.3
var _hidden_people := {}
## Pen glass whose collider the camera ignores while the player stands inside
## that pen (the camera may sit outside the glass looking in; the glass is
## clear, so it is better than collapsing into the player's back).
var _glass_body: Object = null


static func attach(p: CharacterBody3D) -> void:
	if p.has_node("CameraFeel"):
		return
	var f := CameraFeel.new()
	f.name = "CameraFeel"
	f.player = p
	p.add_child(f)


func _ready() -> void:
	if player == null:
		player = get_parent() as CharacterBody3D
	if player.has_signal("picked_up"):
		player.picked_up.connect(_on_picked_up)
	if player.has_signal("landed"):
		player.landed.connect(func(impact: float) -> void:
			if impact > 9.0:
				shake(clampf((impact - 9.0) / 12.0, 0.1, 0.45)))


## Adds camera shake (0..1; it fades by itself).
func shake(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)
	# A controller in hand feels it too (this machine's player only).
	if player and player.is_multiplayer_authority():
		var s := get_node_or_null("/root/Settings")
		if s and s.has_method("rumble_pulse"):
			s.rumble_pulse(amount)


func _on_picked_up(item: Variant) -> void:
	if item is Node3D and (item as Node).is_in_group("creature"):
		shake(0.22)
		_punch = 1.0
		var fx := load("res://scripts/art/fx_kit.gd")
		if fx:
			fx.dust(get_tree(), (item as Node3D).global_position, "grass", 0.8)


func _process(delta: float) -> void:
	if player == null or not player.is_multiplayer_authority():
		return
	_t += delta
	var fov := 0.0
	var dist := 0.0
	var crouching: bool = player.get("crouching") == true
	var carrying: bool = player.get("carried") != null
	var gliding: bool = player.get("gliding") == true
	var ship := get_tree().get_first_node_in_group("ship")
	var aboard: bool = ship != null and ship.has_method("is_aboard") and ship.is_aboard(player)
	if crouching:
		fov -= 5.0
		dist -= 1.0
	if carrying:
		dist += 0.4
	# Round 5 video review: the camera got lost in pens and cabins. Indoors
	# (a pen, or a roof right overhead aboard) it comes in close; on the open
	# deck it stays a little nearer than on an island.
	if aboard and _indoors:
		dist -= INDOOR_PULL
	elif aboard and not crouching:
		dist -= 0.3
	if gliding:
		fov += 9.0
		dist += 1.2
	_rise = move_toward(_rise, GLIDE_RISE if gliding else 0.0, RISE_SPEED * delta)
	player.set("cam_height_extra", _rise)
	# Catch punch: a quick narrowing of the view that springs back.
	_punch = move_toward(_punch, 0.0, delta * 3.5)
	fov -= 6.0 * _punch * _punch
	if _frame_speaker(delta):
		if _close:
			dist += 0.5
		else:
			fov -= 6.0
			dist -= 1.0
	player.set("cam_fov_extra", lerpf(float(player.get("cam_fov_extra")), fov, 1.0 - exp(-6.0 * delta)))
	player.set("cam_distance_extra", dist)
	# Shake: smooth noise, scaled by trauma squared.
	_trauma = move_toward(_trauma, 0.0, delta * 1.6)
	var k := _trauma * _trauma * 0.16
	player.set("cam_shake_offset", Vector2(sin(_t * 37.0) + sin(_t * 23.0) * 0.6, cos(_t * 31.0) + sin(_t * 19.0) * 0.5) * k)
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.15
		_watch_creatures()
		_indoors = aboard and _is_indoors()
		_follow_pen_glass()
		_clear_the_view()


## In a dialogue, turn the camera so the speaker is in view. True while it does.
func _frame_speaker(delta: float) -> bool:
	var hud := get_tree().current_scene.get_node_or_null("HUD") if get_tree().current_scene else null
	if hud == null or not hud.has_method("is_dialogue_open") or not hud.is_dialogue_open():
		_speaker = null
		_nudged = 0.0
		_close = false
		return false
	if _speaker == null or not is_instance_valid(_speaker):
		_speaker = _find_speaker(str(hud.get("dialogue_speaker_name")))
		if _speaker == null:
			return false
	var pivot := player.get("camera_pivot") as Node3D
	if pivot == null or player.get("first_person") == true:
		return false
	# Look from behind the player's shoulder towards the speaker.
	var to := _speaker.global_position - player.global_position
	to.y = 0.0
	if to.length() < 0.2:
		return false
	_close = to.length() < CLOSE_TALK
	_step_back(to, delta)
	var want_yaw := atan2(-to.x, -to.z) + (0.5 if _close else 0.35)
	var rot := pivot.global_rotation
	rot.y = lerp_angle(rot.y, want_yaw, 1.0 - exp(-3.5 * delta))
	rot.x = lerpf(rot.x, deg_to_rad(-9.0), 1.0 - exp(-3.0 * delta))
	pivot.global_rotation = rot
	return true


## Too close to the speaker: ease this machine's player back a little.
func _step_back(to_speaker: Vector3, delta: float) -> void:
	var d := to_speaker.length()
	if d >= CLOSE_TALK or _nudged >= CLOSE_NUDGE or not player.is_on_floor() \
			or player.get("riding") == true:
		return
	var step := minf(minf(NUDGE_SPEED * delta, CLOSE_TALK - d), CLOSE_NUDGE - _nudged)
	if step <= 0.001:
		return
	var move := -to_speaker / d * step
	# Only onto ground (never back off a ledge or into the sea).
	var at := player.global_position + move * (0.35 / step)
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.6, 1, [player.get_rid()])
	if player.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		_nudged = CLOSE_NUDGE
		return
	player.move_and_collide(move)
	_nudged += step


func _find_speaker(speaker_name: String) -> Node3D:
	if speaker_name == "":
		return null
	var best: Node3D = null
	var best_d := 9.0
	for n in get_tree().get_nodes_in_group("interactable"):
		var n3 := n as Node3D
		if n3 == null or not n3.is_inside_tree():
			continue
		var dn: Variant = n3.get("display_name")
		if dn == null or not speaker_name.ends_with(str(dn)):
			continue
		var d := n3.global_position.distance_to(player.global_position)
		if d < best_d:
			best = n3
			best_d = d
	return best


## A wild animal bolting right next to you jolts the camera a touch.
func _watch_creatures() -> void:
	var now := {}
	for c in get_tree().get_nodes_in_group("creature"):
		var c3 := c as Node3D
		if c3 == null or c3.global_position.distance_to(player.global_position) > 9.0:
			continue
		var b := c3.get_node_or_null("NoticeBubble") as Label3D
		var fleeing := b != null and b.visible and b.text == "!"
		if fleeing:
			now[c3.get_instance_id()] = true
			if not _fleeing.has(c3.get_instance_id()):
				shake(0.12)
	_fleeing = now


## Inside a pen, or under a roof (cabin, head room) within ROOF_CHECK.
func _is_indoors() -> bool:
	for pen in get_tree().get_nodes_in_group("enclosure"):
		if pen.has_method("contains") and pen.contains(player.global_position):
			return true
	if not player.is_inside_tree():
		return false
	var from := player.global_position + Vector3.UP * 1.0
	var skip: Array[RID] = [player.get_rid()]
	var held := Held.of(player) as CollisionObject3D
	if held:
		skip.append(held.get_rid())
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * (ROOF_CHECK - 1.0), 1, skip)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty()


## While the player is inside a pen, the spring arm ignores that pen's glass
## colliders so the camera is not squeezed into the player's back (round 8,
## newcomer B4: "camera jams into my face inside the pen"). Other colliders
## (cabins, hull, other pens) still hold the camera.
func _follow_pen_glass() -> void:
	var arm := player.get("spring_arm") as SpringArm3D
	if arm == null:
		return
	var want: Object = null
	for pen in get_tree().get_nodes_in_group("enclosure"):
		if pen.has_method("contains") and pen.contains(player.global_position):
			want = pen.get_node_or_null("GlassWalls")
			break
	if want == _glass_body:
		return
	if _glass_body is CollisionObject3D and is_instance_valid(_glass_body):
		arm.remove_excluded_object((_glass_body as CollisionObject3D).get_rid())
	_glass_body = want
	var ignore: Array[RID] = []
	if want is CollisionObject3D:
		arm.add_excluded_object((want as CollisionObject3D).get_rid())
		ignore.append((want as CollisionObject3D).get_rid())
	player.set("cam_ignore", ignore)


## Hides people who stand between this machine's camera and its player, or
## right up at the lens, and shows them again once they are clear.
func _clear_the_view() -> void:
	var cam := player.get("camera") as Camera3D
	if cam == null or not player.is_inside_tree():
		return
	var eye := cam.global_position
	var chest: Vector3 = player.global_position + Vector3.UP * 1.0
	var line := chest - eye
	var line_len := line.length()
	var seen := {}
	for group in ["wren_guide", "interactable"]:
		for n in get_tree().get_nodes_in_group(group):
			var who := n as Node3D
			if who == null or who == player or not who.is_inside_tree():
				continue
			if group == "interactable" and not InteractFX.is_person(who):
				continue
			if who == _speaker:
				continue
			var id := who.get_instance_id()
			if seen.has(id):
				continue
			seen[id] = true
			var body := who.get_node_or_null("Model") as Node3D
			if body == null:
				body = who
			var slack := HIDE_SLACK if _hidden_people.has(id) else 0.0
			var mid := who.global_position + Vector3.UP * 1.0
			var in_way := false
			if player.get("first_person") != true:
				if mid.distance_to(eye) < PEOPLE_LENS + slack:
					in_way = true
				elif line_len > 0.3:
					var t := clampf((mid - eye).dot(line) / (line_len * line_len), 0.0, 1.0)
					var off := mid.distance_to(eye + line * t)
					in_way = t < 0.98 and off < PEOPLE_LINE + slack
			if in_way and body.visible and not _hidden_people.has(id):
				body.visible = false
				_hidden_people[id] = body
			elif not in_way and _hidden_people.has(id):
				_show_person(id)
	for id in _hidden_people.keys():
		if not seen.has(id):
			_show_person(id)


func _show_person(id: int) -> void:
	var body: Variant = _hidden_people.get(id)
	_hidden_people.erase(id)
	if body is Node3D and is_instance_valid(body):
		(body as Node3D).visible = true


func _exit_tree() -> void:
	for id in _hidden_people.keys():
		_show_person(id)
