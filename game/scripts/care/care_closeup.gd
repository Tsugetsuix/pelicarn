class_name CareCloseup
extends Node
## The close shot while this machine's player helps an animal (push 1 part B,
## round 5 video review tier 4 #14): first aid in the field and the treatment
## table. Made by treatment_ui.gd (and so field_aid_ui.gd) when its mini-game
## opens, released when it closes. Local only: its own Camera3D under the
## current scene, never synced, so co-op is unaffected (other players see the
## kneeling pose from synced state, see field_aid.gd / treatment_table.gd).
##
## - Blends from the player's camera into a low shot (field) or a slightly
##   raised one (table) that frames the animal at about SCREEN_SHARE of the
##   screen height with the player beside it, and back out when released.
## - Field: walks this machine's player up to kneel beside the animal and
##   turns them to face it (only when the way is clear and the ground flat).
## - The animal reacts in place: `react` (a Callable returning a Dictionary,
##   the UI's react_state()) drives small offsets of its `Animal` node: tense
##   (squash and tremble), flinch (pulls away), sway (towel), breath (scale),
##   shiver, rise (lever), relief (a small hop), straighten (a drooping wing
##   comes back), bandage (0..1: the model's own `Bandage` node grows on).
##   Offsets are added on top of whatever the creature set this frame and
##   taken off again at the end; the model itself is never edited.
## - screen_rect() / player_screen_x() tell the UI where to put its little
##   indicator next to the animal.

## Seconds to blend in and out.
const BLEND_IN := 0.7
const BLEND_OUT := 0.6
## Vertical field of view of the close shot (degrees).
const FIELD_FOV := 50.0
const TABLE_FOV := 46.0
## The animal's height as a share of the screen height (about a third).
const SCREEN_SHARE := 0.33
## How far the camera swings from straight beside the animal towards its far
## side (radians): the player kneels behind it in the shot, like concept 05.
const FIELD_ORBIT := 0.55
const TABLE_ORBIT := 0.4
## Camera height above the animal's middle: field (as a share of its height,
## plus metres) and table (as a share of the distance: looks down a little).
const FIELD_EYE := 0.7
const FIELD_EYE_ADD := 0.12
const TABLE_EYE := 0.5
## How far the animal turns from its helper towards the camera (share of the
## angle between them): a three-quarter view of its face, like concept 05.
const TURN_TO_CAMERA := 0.5
## Room the player's body needs beyond where they stop (metres).
const BODY_ROOM := 0.3
## Table: how far from the patient the player stands (metres, flat).
const TABLE_STAND := 0.85
## Room the camera wants round it (metres): nothing solid this close.
const CAMERA_ROOM := 0.45
## Table: how much of the way the patient turns its bandaged side to the camera.
const BANDAGE_TURN := 1.0
## Table: how thick the bandage grows across its thin side while it is wrapped
## (the models' bandage rings sit almost inside the limb, so at 1 the close
## shot barely shows them). Only during the close shot; back to 1 after.
const BANDAGE_PUFF := 3.2
## Metres between the animal's side and the kneeling player's origin.
const KNEEL_GAP := 0.42
## The player only steps in when the ground there is within this height.
const KNEEL_STEP := 0.6
## Nearest and furthest the camera may be from the animal (metres).
const MIN_DIST := 0.8
const MAX_DIST := 7.0
## Round 6 (video review): the shot opened behind the player's own head and
## hat. Players count as blocking the view: a capsule this wide (metres) from
## their feet up to PLAYER_TOP (standing, hat included) or PLAYER_KNEEL_TOP
## (this machine's player kneeling in the field).
const PLAYER_RADIUS := 0.42
const PLAYER_TOP := 2.05
const PLAYER_KNEEL_TOP := 1.4
## The shot now starts on the chosen spot (no blend that passes the head); the
## view settles in from this many degrees wider instead.
const SETTLE_FOV := 7.0
## Other animals that wander into the shot are hidden on this machine while it
## runs (looks only): within this distance of the camera (metres), or this
## close (plus their own size) to the line from the camera to the patient.
const HIDE_NEAR_CAMERA := 1.5
const HIDE_NEAR_LINE := 0.35
## Seconds between checks for animals in the way.
const HIDE_SCAN := 0.1

var subject: Node3D = null
var player: Node3D = null
## "field" or "table".
var mode: String = "field"
## Returns the UI's react_state() Dictionary (see above). May be unset.
var react: Callable

var _cam: Camera3D
var _player_cam: Camera3D
var _from := Transform3D()
var _from_fov := 70.0
var _shot := Transform3D()
var _shot_fov := FIELD_FOV
var _t := 0.0
var _out := false
## The start and the shot, relative to the animal: the table may be aboard a
## flying ship, so both move with it.
var _from_rel := Transform3D()
var _shot_rel := Transform3D()
var _box := AABB()
var _was_first_person := false
var _move_from := Vector3.ZERO
var _move_to := Vector3.ZERO
var _move := false
var _face_yaw := 0.0
var _face_from := 0.0
# What we last added to the Animal node, and what it then was.
var _off_pos := Vector3.ZERO
var _off_rot := Vector3.ZERO
var _off_scale := Vector3.ONE
var _wrote_pos := Vector3.INF
var _wrote_rot := Vector3.INF
var _wrote_scale := Vector3.INF
var _bandage: Node3D = null
var _bandage_scale := Vector3.ONE
var _bandage_grown := false
## The bandage's thinnest axis (its own frame), the one that puffs up.
var _bandage_axis := 0
## Where the wrap sits on the patient, flat, in its own frame (table only).
var _bandage_local := Vector3.ZERO
## Where this machine's player will be during the shot (for the body check).
var _player_spot := Vector3.ZERO
## Other animals' visuals hidden while the shot runs: instance id -> Node3D.
var _hidden := {}
var _hide_t := 0.0


## Opens the close shot on `subject` for this machine's `player` (null if it can't).
static func open(the_subject: Node3D, the_player: Node3D, the_mode: String) -> CareCloseup:
	if the_subject == null or the_player == null or not the_subject.is_inside_tree() \
			or not the_player.is_inside_tree() or the_player.get("camera") == null:
		return null
	var tree := the_subject.get_tree()
	for old in tree.get_nodes_in_group("care_closeup"):
		(old as CareCloseup)._end_now()
	var c := CareCloseup.new()
	c.name = "CareCloseup"
	c.subject = the_subject
	c.player = the_player
	c.mode = the_mode
	var host: Node = tree.current_scene if tree.current_scene else tree.root
	host.add_child(c)
	return c


## The close shot open on this machine (null if none).
static func current(tree: SceneTree) -> CareCloseup:
	for c in tree.get_nodes_in_group("care_closeup"):
		var cc := c as CareCloseup
		if cc and not cc._out:
			return cc
	return null


func _ready() -> void:
	add_to_group("care_closeup")
	# After the creature has set its own pose this frame (see _apply_react).
	process_priority = 50
	_player_cam = player.get("camera") as Camera3D
	_from = _player_cam.global_transform
	_from_fov = _player_cam.fov
	if player.get("first_person") == true and player.has_method("set_first_person"):
		_was_first_person = true
		player.call("set_first_person", false)
	_box = _measure()
	_anchor_at_measure = subject.global_position
	_find_bandage_side()
	_plan_kneel()
	_compute_shot(_move_to if _move else player.global_position)
	_cam = Camera3D.new()
	_cam.name = "CloseupCamera"
	_cam.near = 0.05
	# Round 6: open straight on the chosen spot; easing from the player's own
	# camera passed right behind their head (and hat) for most of a second.
	# Only the view settles in a little (SETTLE_FOV).
	_from = _shot
	_from_fov = _shot_fov + SETTLE_FOV
	_cam.fov = _from_fov
	add_child(_cam)
	_cam.global_transform = _shot
	_cam.make_current()
	var frame := _frame()
	_from_rel = frame.affine_inverse() * _from
	_shot_rel = frame.affine_inverse() * _shot
	_hide_in_the_way()
	_move_from = frame.affine_inverse() * _move_from
	_move_to = frame.affine_inverse() * _move_to
	var visual := player.get("visual") as Node3D
	if visual:
		_face_from = visual.global_rotation.y


## The animal's frame (position and turn), for the shot to move with it.
func _frame() -> Transform3D:
	return subject.global_transform.orthonormalized()


## Blend back to the player's own camera and go.
func release() -> void:
	if _out:
		return
	_out = true
	_t = 0.0
	if _cam:
		_from = _cam.global_transform
		_from_fov = _cam.fov
	_restore_animal()
	_show_hidden()


## True while it is blending in or holding the shot.
func is_holding() -> bool:
	return not _out


## The close-up camera (for tests and the UI).
func camera() -> Camera3D:
	return _cam


func _process(delta: float) -> void:
	if _cam == null:
		return
	var subject_ok := subject != null and is_instance_valid(subject) and subject.is_inside_tree()
	var player_ok := player != null and is_instance_valid(player) and player.is_inside_tree()
	if not player_ok:
		_end_now()
		return
	if not subject_ok and not _out:
		release()
	if not _out:
		_t = minf(1.0, _t + delta / BLEND_IN)
		var k := smoothstep(0.0, 1.0, _t)
		var frame := _frame()
		_cam.global_transform = (frame * _from_rel).interpolate_with(frame * _shot_rel, k)
		_cam.fov = lerpf(_from_fov, _shot_fov, k)
		_step_player(k)
		_apply_react()
		_hide_t -= delta
		if _hide_t <= 0.0:
			_hide_t = HIDE_SCAN
			_hide_in_the_way()
		return
	_t = minf(1.0, _t + delta / BLEND_OUT)
	var k_out := smoothstep(0.0, 1.0, _t)
	_cam.global_transform = _from.interpolate_with(_player_cam.global_transform, k_out)
	_cam.fov = lerpf(_from_fov, _player_cam.fov, k_out)
	if _t >= 1.0:
		_end_now()


## Gone now: the player's camera is current again.
func _end_now() -> void:
	_restore_animal()
	_show_hidden()
	_out = true
	if player and is_instance_valid(player):
		if _player_cam and is_instance_valid(_player_cam) and player.is_multiplayer_authority():
			_player_cam.make_current()
		if _was_first_person and player.has_method("set_first_person"):
			player.call("set_first_person", true)
		_was_first_person = false
	if is_in_group("care_closeup"):
		remove_from_group("care_closeup")
	if _cam:
		_cam.current = false
	queue_free()


# --- The shot -------------------------------------------------------------------------

## The animal's meshes (global), for its size on screen. Measured in the
## model's own frame and placed at its resting spot, so a model still easing
## down from someone's hands (put on the table) is measured where it lands.
func _measure() -> AABB:
	var body := subject.get("body_visual") as Node3D
	var root: Node3D = body if body else subject
	var inv := root.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or str(mi.name).begins_with("bandage"):
			continue
		var b := (inv * mi.global_transform) * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first or box.size.y < 0.05:
		box = AABB(Vector3(-0.2, 0.0, -0.2), Vector3(0.4, 0.45, 0.4))
	var rest: Variant = subject.get("_rest_pos") if body else null
	var at := Transform3D(Basis(), rest if rest is Vector3 else root.position) if body else Transform3D()
	var place := subject.global_transform.orthonormalized() * at
	var out := AABB()
	for i in 8:
		var p := place * box.get_endpoint(i)
		out = AABB(p, Vector3.ZERO) if i == 0 else out.expand(p)
	return out


func _height() -> float:
	return clampf(_box.size.y, 0.2, 3.0)


## Table: which side of the patient its bandage goes on (the hurt wing or leg).
func _find_bandage_side() -> void:
	var body := subject.get("body_visual") as Node3D
	var bandage := body.find_child("Bandage", true, false) as Node3D if body and mode != "field" else null
	if bandage == null:
		return
	# The wrap itself (its node sits at the wing's pivot).
	var at_b := bandage.global_position
	for m in bandage.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh:
			at_b = mi.global_transform * mi.get_aabb().get_center()
			break
	# In the body's own frame: the patient may still be easing down from the
	# hands (turned any way), but at rest the body sits square in the creature.
	var local := body.global_transform.affine_inverse() * at_b
	local.y = 0.0
	_bandage_local = local.normalized() if local.length() > 0.02 else Vector3.ZERO


## Field: step in to kneel beside it, when the way there is clear and flat.
func _plan_kneel() -> void:
	_move = false
	_move_from = player.global_position
	_move_to = player.global_position
	if player.get("_swimming") == true:
		return
	var a := subject.global_position
	var u := player.global_position - a
	u.y = 0.0
	if u.length() < 0.05:
		return
	u = u.normalized()
	var radius := maxf(_box.size.x, _box.size.z) * 0.5
	var want := radius + KNEEL_GAP if mode == "field" else TABLE_STAND
	var now := Vector2(player.global_position.x - a.x, player.global_position.z - a.z).length()
	if absf(now - want) < 0.15 or (mode != "field" and now < want):
		return
	var to := a + u * want
	to.y = player.global_position.y
	var space := player.get_world_3d().direct_space_state
	var skip := _skip_rids()
	if mode != "field":
		# The table is in the way of TABLE_STAND: step up to its edge instead.
		var hip := Vector3.UP * 0.4
		var edge := space.intersect_ray(PhysicsRayQueryParameters3D.create(player.global_position + hip, to + hip, 1, skip))
		if not edge.is_empty():
			var stop := Vector3(edge.position) + u * (BODY_ROOM + 0.05)
			var gain := now - Vector2(stop.x - a.x, stop.z - a.z).length()
			if gain < 0.08:
				return
			to = Vector3(stop.x, player.global_position.y, stop.z)
	# Nothing in the way at knee and chest height (with room for the body).
	var reach_to := to - u * BODY_ROOM
	for h in [0.4, 1.0]:
		var q := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * h, reach_to + Vector3.UP * h, 1, skip)
		var blocked := space.intersect_ray(q)
		if not blocked.is_empty():
			return
	# Ground there, at about the same height.
	var down := PhysicsRayQueryParameters3D.create(to + Vector3.UP * 1.0, to + Vector3.DOWN * 1.0, 1, skip)
	var hit := space.intersect_ray(down)
	if hit.is_empty() or absf(float((hit.position as Vector3).y) - player.global_position.y) > KNEEL_STEP:
		return
	_move = true
	_move_to = Vector3(to.x, maxf(player.global_position.y, float((hit.position as Vector3).y) + 0.03), to.z)


func _step_player(k: float) -> void:
	if _move:
		# Relative to the animal (a table aboard a flying ship moves).
		var frame := _frame()
		var p := frame * _move_from.lerp(_move_to, k)
		var rise := (frame * _move_to).y > (frame * _move_from).y
		player.global_position = Vector3(p.x, maxf(player.global_position.y, p.y) if rise else player.global_position.y, p.z)
		if player is CharacterBody3D:
			(player as CharacterBody3D).velocity = Vector3.ZERO
		if k >= 1.0:
			_move = false
	var visual := player.get("visual") as Node3D
	if visual:
		var to := subject.global_position - player.global_position
		if Vector2(to.x, to.z).length() > 0.05:
			_face_yaw = atan2(-to.x, -to.z)
		visual.global_rotation = Vector3(0.0, lerp_angle(_face_from, _face_yaw, k), 0.0)


func _skip_rids() -> Array[RID]:
	var skip: Array[RID] = []
	for p in subject.get_tree().get_nodes_in_group("player"):
		if p is CollisionObject3D:
			skip.append((p as CollisionObject3D).get_rid())
	if subject is CollisionObject3D:
		skip.append((subject as CollisionObject3D).get_rid())
	return skip


func _compute_shot(player_pos: Vector3) -> void:
	_player_spot = player_pos
	var a := subject.global_position
	var h := _height()
	var mid := Vector3(a.x, _box.position.y + h * 0.5, a.z)
	var u := player_pos - a
	u.y = 0.0
	if u.length() < 0.05:
		u = subject.global_basis.z
		u.y = 0.0
	u = u.normalized()
	# Swing round from the side the camera already looks from (no long pan).
	var side := Vector3.UP.cross(u).normalized()
	if side.dot(_from.origin - a) < 0.0:
		side = -side
	var field := mode == "field"
	_shot_fov = FIELD_FOV if field else TABLE_FOV
	var dist := clampf(h / (SCREEN_SHARE * 2.0 * tan(deg_to_rad(_shot_fov) * 0.5)), MIN_DIST, MAX_DIST)
	var orbit := FIELD_ORBIT if field else TABLE_ORBIT
	# Look a little towards the player, so the animal sits off centre with
	# the helper beside it.
	var look := mid + u * (h * 0.55)
	var up := (h * FIELD_EYE + FIELD_EYE_ADD) if field else dist * TABLE_EYE
	# A few places round the animal; the first with a clear view wins (the
	# side the camera already looks from first: no long pan).
	var best := Vector3.ZERO
	var best_score := INF
	var i := 0
	# Round 6: two higher spots last (looking down past heads and hats).
	var spots: Array[Array] = []
	for s in [side, -side]:
		for o in [orbit, orbit * 0.3, orbit + 0.45]:
			spots.append([s, o, up])
	for s in [side, -side]:
		spots.append([s, orbit + 0.2, up + dist * 0.6])
	for spot in spots:
		var s: Vector3 = spot[0]
		var o: float = spot[1]
		var dir: Vector3 = (s * cos(o) - u * sin(o)).normalized()
		var pos: Vector3 = mid + dir * dist + Vector3.UP * float(spot[2])
		var score := _blocked(look, mid, player_pos, pos) + 0.05 * i
		i += 1
		if score < best_score:
			best_score = score
			best = pos
	var at := _clear(look, best)
	_shot = Transform3D(Basis.looking_at(look - at, Vector3.UP), at)


## How much is in the way of a camera at `pos` (0 = a clear view of the
## animal and its helper, with room round the lens).
func _blocked(look: Vector3, mid: Vector3, player_pos: Vector3, pos: Vector3) -> float:
	var space := subject.get_world_3d().direct_space_state
	var skip := _skip_rids()
	var score := 0.0
	for target in [look, mid, player_pos + Vector3.UP * 1.0]:
		var q := PhysicsRayQueryParameters3D.create(target, pos, 1, skip)
		if not space.intersect_ray(q).is_empty():
			score += 2.0 if target == look else 1.0
	# Something big right beside the lens (a tree, a wall) fills the picture.
	var ball := SphereShape3D.new()
	ball.radius = CAMERA_ROOM
	var shape := PhysicsShapeQueryParameters3D.new()
	shape.shape = ball
	shape.transform = Transform3D(Basis(), pos)
	shape.collision_mask = 1
	shape.exclude = skip
	for hit in space.intersect_shape(shape, 4):
		# The ground under a low camera doesn't count.
		var body := hit.get("collider") as Node
		if body and (str(body.name).contains("Ground") or str(body.name).contains("Terrain")):
			continue
		score += 1.5
	score += _players_in_way(pos, [look, mid])
	return score


## Players (this machine's own included, with their heads and hats) between
## the camera at `pos` and what it looks at, or right beside the lens. The
## physics rays skip players (their capsules are not the whole look), so
## they are checked as simple upright capsules here.
func _players_in_way(pos: Vector3, targets: Array) -> float:
	var score := 0.0
	for p in subject.get_tree().get_nodes_in_group("player"):
		var p3 := p as Node3D
		if p3 == null or not p3.is_inside_tree() or not p3.is_visible_in_tree():
			continue
		var feet := _player_spot if p3 == player else p3.global_position
		var top := PLAYER_KNEEL_TOP if p3 == player and mode == "field" else PLAYER_TOP
		var a := feet + Vector3.UP * 0.1
		var b := feet + Vector3.UP * top
		# The lens inside (or brushing) someone.
		var near := Geometry3D.get_closest_point_to_segment(pos, a, b)
		if near.distance_to(pos) < PLAYER_RADIUS + CAMERA_ROOM:
			score += 3.0
			continue
		for t: Vector3 in targets:
			var pts := Geometry3D.get_closest_points_between_segments(pos, t, a, b)
			if pts[0].distance_to(pts[1]) < PLAYER_RADIUS:
				score += 3.0
				break
	return score


## Keeps the camera out of walls, rocks and the ground.
func _clear(look: Vector3, pos: Vector3) -> Vector3:
	var space := subject.get_world_3d().direct_space_state
	var skip := _skip_rids()
	var q := PhysicsRayQueryParameters3D.create(look, pos, 1, skip)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		var at: Vector3 = hit.position
		pos = at + (look - pos).normalized() * 0.15
	var down := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.8, pos + Vector3.DOWN * 0.4, 1, skip)
	var ground := space.intersect_ray(down)
	if not ground.is_empty():
		pos.y = maxf(pos.y, float((ground.position as Vector3).y) + 0.12)
	return pos


# --- Other animals in the way (looks only, this machine) ---------------------------

## Hides the `Animal` visuals of other creatures and wildlife that come between
## the camera and the patient or right up to the lens; shows them again once
## they are clear (with a little slack, so they don't flicker).
func _hide_in_the_way() -> void:
	if _cam == null or subject == null or not is_instance_valid(subject):
		return
	var eye := _cam.global_position
	var target := subject.global_position + Vector3.UP * _height() * 0.5
	var seen := {}
	for group in ["creature", "wildlife"]:
		for n in subject.get_tree().get_nodes_in_group(group):
			var c := n as Node3D
			if c == null or c == subject or not c.is_inside_tree():
				continue
			var id := c.get_instance_id()
			if seen.has(id):
				continue
			seen[id] = true
			var body := c.get("body_visual") as Node3D
			if body == null:
				body = c.get_node_or_null("Animal") as Node3D
			if body == null:
				continue
			var slack := 0.3 if _hidden.has(id) else 0.0
			if _in_the_way(c, eye, target, slack):
				if not _hidden.has(id) and body.visible:
					body.visible = false
					_hidden[id] = body
			elif _hidden.has(id):
				_show_one(id)
	# Gone meanwhile (despawned): forget them.
	for id in _hidden.keys():
		if not is_instance_valid(_hidden[id]):
			_hidden.erase(id)


func _in_the_way(c: Node3D, eye: Vector3, target: Vector3, slack: float) -> bool:
	# About a small animal's half height and girth (metres).
	var size := 0.35
	var mid := c.global_position + Vector3.UP * size
	if mid.distance_to(eye) < HIDE_NEAR_CAMERA + slack:
		return true
	var line := target - eye
	var len2 := line.length_squared()
	if len2 < 0.0001:
		return false
	var t := (mid - eye).dot(line) / len2
	if t <= 0.0 or t >= 0.95:
		return false
	var on_line := eye + line * t
	return mid.distance_to(on_line) < size + HIDE_NEAR_LINE + slack


func _show_one(id: int) -> void:
	var body: Variant = _hidden.get(id)
	_hidden.erase(id)
	if body is Node3D and is_instance_valid(body):
		(body as Node3D).visible = true


## Every animal hidden for the shot shows again.
func _show_hidden() -> void:
	for id in _hidden.keys():
		_show_one(id)
	_hidden.clear()


# --- Where things are on screen ------------------------------------------------------

## The animal's box on screen (viewport pixels). Empty when behind the camera.
func screen_rect() -> Rect2:
	if _cam == null or subject == null or not is_instance_valid(subject):
		return Rect2()
	var box := _box
	box.position += subject.global_position - _box_anchor()
	# Room for its reactions (a towel sway, pulling away).
	var g := clampf(_height() * 0.25, 0.05, 0.4)
	box.position -= Vector3(g, 0.0, g)
	box.size += Vector3(g, 0.0, g) * 2.0
	var r := Rect2()
	var first := true
	for i in 8:
		var p := box.get_endpoint(i)
		if _cam.is_position_behind(p):
			continue
		var s := _cam.unproject_position(p)
		r = Rect2(s, Vector2.ZERO) if first else r.expand(s)
		first = false
	return r


## The player's horizontal place on screen (viewport pixels), or -1.
func player_screen_x() -> float:
	if _cam == null or player == null or not is_instance_valid(player):
		return -1.0
	var p := player.global_position + Vector3.UP * 0.8
	if _cam.is_position_behind(p):
		return -1.0
	return _cam.unproject_position(p).x


var _anchor_at_measure := Vector3.INF


func _box_anchor() -> Vector3:
	if _anchor_at_measure == Vector3.INF:
		_anchor_at_measure = subject.global_position
	return _anchor_at_measure


# --- The animal reacts -------------------------------------------------------------------

func _apply_react() -> void:
	if subject == null or not is_instance_valid(subject):
		return
	var body := subject.get("body_visual") as Node3D
	if body == null:
		return
	var r: Dictionary = react.call() if react.is_valid() else {}
	var time := Time.get_ticks_msec() / 1000.0
	var s := clampf(_height() / 0.45, 0.5, 3.0)
	var tense := clampf(float(r.get("tense", 0.0)), 0.0, 1.0)
	var flinch := clampf(float(r.get("flinch", 0.0)), 0.0, 1.0)
	var sway := clampf(float(r.get("sway", 0.0)), -1.0, 1.0)
	var breath := clampf(float(r.get("breath", 0.0)), -1.0, 1.0)
	var shiver := clampf(float(r.get("shiver", 0.0)), 0.0, 1.0)
	var rise := clampf(float(r.get("rise", 0.0)), 0.0, 1.0)
	var relief := clampf(float(r.get("relief", 0.0)), 0.0, 1.0)
	var straighten := clampf(float(r.get("straighten", 0.0)), 0.0, 1.0)
	# The model faces -Z towards the helper: pulling away is +Z.
	var hop := relief * 0.05 * s
	var tremble := sin(time * 47.0) * (0.05 * tense + 0.04 * shiver)
	var pos := Vector3(sway * 0.11 * s + sin(time * 61.0) * 0.008 * s * shiver,
		hop + rise * _height() * 0.3 - tense * 0.01 * s,
		flinch * 0.07 * s)
	var rot := Vector3(flinch * 0.22 - relief * 0.05, sway * -0.25 + _turn_to_camera(), tremble + sway * 0.12 - straighten * 0.14)
	var squash := 0.08 * tense + 0.05 * flinch
	var sc := Vector3(1.0 + squash * 0.6, (1.0 - squash) * (1.0 + 0.035 * breath), 1.0 + squash * 0.6)
	_write(body, pos, rot, sc)
	_apply_bandage(body, r)
	if r.has("cue_progress"):
		var aid: Node = subject.get("field_aid")
		if aid and aid.has_method("set_cue_progress"):
			aid.call("set_cue_progress", float(r.get("cue_progress", 0.0)))


## Yaw (in the animal's frame) that turns it towards the camera, eased in
## with the blend: in the field part way (a three-quarter view of its face);
## at the table so the side its bandage goes on faces the camera.
func _turn_to_camera() -> float:
	var local := subject.global_transform.affine_inverse() * _cam.global_position
	if Vector2(local.x, local.z).length() < 0.1:
		return 0.0
	var k := smoothstep(0.0, 1.0, _t)
	var to_cam := atan2(local.x, local.z)
	if mode == "field":
		# It faces -Z (its helper).
		return wrapf(to_cam - atan2(0.0, -1.0), -PI, PI) * TURN_TO_CAMERA * k
	if _bandage_local == Vector3.ZERO:
		return 0.0
	return wrapf(to_cam - atan2(_bandage_local.x, _bandage_local.z), -PI, PI) * BANDAGE_TURN * k


## Adds the offsets on top of what the creature set this frame (or, where it
## left a value alone since our last write, on top of the value before it).
func _write(body: Node3D, pos: Vector3, rot: Vector3, sc: Vector3) -> void:
	var base_pos := body.position
	var base_rot := body.rotation
	var base_scale := body.scale
	for i in 3:
		if is_equal_approx(body.position[i], _wrote_pos[i]):
			base_pos[i] -= _off_pos[i]
		if is_equal_approx(body.rotation[i], _wrote_rot[i]):
			base_rot[i] -= _off_rot[i]
		if is_equal_approx(body.scale[i], _wrote_scale[i]) and absf(_off_scale[i]) > 0.001:
			base_scale[i] /= _off_scale[i]
	body.position = base_pos + pos
	body.rotation = base_rot + rot
	body.scale = base_scale * sc
	_off_pos = pos
	_off_rot = rot
	_off_scale = sc
	_wrote_pos = body.position
	_wrote_rot = body.rotation
	_wrote_scale = body.scale


func _apply_bandage(body: Node3D, r: Dictionary) -> void:
	if not r.has("bandage"):
		return
	if _bandage == null:
		_bandage = body.find_child("Bandage", true, false) as Node3D
		if _bandage == null:
			return
		_bandage_scale = _bandage.scale
		_bandage_grown = true
		_bandage_axis = _thin_axis(_bandage)
	var g := clampf(float(r.get("bandage", 0.0)), 0.0, 1.0)
	subject.set_meta("bandage_grow", g)
	_bandage.visible = g > 0.02
	var grow := Vector3.ONE * lerpf(0.8, 1.0, g)
	grow[_bandage_axis] = lerpf(0.8, BANDAGE_PUFF, g)
	_bandage.scale = _bandage_scale * grow


## The axis (in `node`'s own frame) along which its meshes are thinnest.
func _thin_axis(node: Node3D) -> int:
	var inv := node.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	for m in node.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var b := (inv * mi.global_transform) * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		return 0
	var axis := 0
	for i in 3:
		if box.size[i] < box.size[axis]:
			axis = i
	return axis


## Takes our offsets off the animal again (and the growing bandage).
func _restore_animal() -> void:
	if subject == null or not is_instance_valid(subject):
		return
	var body := subject.get("body_visual") as Node3D
	if body and _wrote_pos != Vector3.INF:
		_write(body, Vector3.ZERO, Vector3.ZERO, Vector3.ONE)
		_wrote_pos = Vector3.INF
		_wrote_rot = Vector3.INF
		_wrote_scale = Vector3.INF
	if _bandage_grown and _bandage and is_instance_valid(_bandage):
		_bandage.scale = _bandage_scale
		_bandage_grown = false
	if subject.has_meta("bandage_grow"):
		subject.remove_meta("bandage_grow")
	var aid: Node = subject.get("field_aid")
	if aid and aid.has_method("set_cue_progress"):
		aid.call("set_cue_progress", 0.0)
