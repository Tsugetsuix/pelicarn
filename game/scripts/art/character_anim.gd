extends Node3D
## Brings a skinned Pelicarn person (assets/characters/*/*.glb) to life.
##
## Sits on Player/Visual/Model (and, through npc_look.gd which extends this,
## on NPC/Model). Only READS the gameplay node (velocity, is_on_floor, carried,
## riding, first_person, swimming): it never changes gameplay state.
##
## - Picks a clip (idle, idle_fidget, walk, run, sprint, jump_up, fall, land,
##   carry_idle, carry_walk, talk, wave, pickup, swim_idle, swim, sit, sleep)
##   and cross-fades between them; playback speed follows ground speed.
## - The AnimationPlayer runs in manual mode: after each step this script adds
##   procedural touches on the skeleton: random blinks, the head turning toward
##   the nearest interesting thing, a lean into turns, squash on landing.
## - Footstep dust through FxKit (res://scripts/art/fx_kit.gd) when it exists.
## - First person (player.gd `first_person`): every mesh only casts its shadow.
## - Crew looks (player model only): `set_crew_look(i)`, or a `crew_look` (int)
##   property on the body, which is followed when it changes (see crew_look.gd).
## - Emotes: `play_emote(name)`, or `emote` (String) + `emote_serial` (int, bump
##   it to replay) on the body so the network can sync them. One-shots play once;
##   looping ones (dance, sit) run until the player moves. Any movement, a jump,
##   swimming, carrying or talking cancels an emote.
## - Care poses (push 1 part B): a `care_pose` meta on the body ({pose, at,
##   frame}, set every frame by field_aid.gd / treatment_table.gd from
##   synced state) makes the person kneel by an animal ("kneel": idle_tend
##   held in its kneeling stretch) or lean over the treatment table ("tend":
##   the pickup bend held), turned to face `at`.
## - Careful carry: an animal in its basket is held forward in both hands
##   (two-bone reach of each arm to the basket's sides, after the clip), and
##   putting something down bends down for it (the pickup clip).

## Clips that play once (others loop).
const ONE_SHOTS := ["land", "pickup", "point", "shrug"]
## Emote names for menus / the network.
const EMOTES := ["wave", "cheer", "point", "clap", "dance", "shrug", "sit"]
## Emote name -> clip (when they differ).
const EMOTE_CLIPS := {"sit": "sit_ground"}
## Seconds a looping emote plays (one-shots play their clip once; absent = until moving).
const EMOTE_TIME := {"wave": 2.0, "cheer": 2.25, "clap": 2.5}
const CrewLook := preload("res://scripts/art/crew_look.gd")
## Quaternius bone names (art round 7) -> the names this script looks up.
const BONE_ALIAS := {"Head": "head", "neck_01": "neck", "spine_03": "chest", "spine_01": "spine", "pelvis": "hips",
	"foot_l": "foot_L", "foot_r": "foot_R", "hand_l": "hand_L", "hand_r": "hand_R"}
## Ground speed (m/s) at playback speed 1 for each gait clip (stride per cycle / cycle time).
## From the planted ankle's travel in the in-place clips (see screenshot_people_feel).
const GAIT_SPEED := {"walk": 1.03, "carry_walk": 1.03, "run": 5.65, "sprint": 6.25}
var motion: RefCounted
var _rising := false
## Speeds where the gaits change over.
const RUN_FROM := 3.2
const SPRINT_FROM := 7.2
## How far the head may turn toward a look target (radians).
const LOOK_YAW_MAX := 1.1
const LOOK_PITCH_MAX := 0.45
const LOOK_RANGE := 5.0
const FX_PATH := "res://scripts/art/fx_kit.gd"
## Beyond this distance from the camera NPCs update ~8 times a second.
const FAR_DIST := 35.0

static var _fx: Script = null
static var _fx_checked: bool = false

var _body: Node3D
var _anim: AnimationPlayer
var _skel: Skeleton3D
var _bone := {}
var _clip: String = ""
var _speed: float = 1.0
var _phase_prev: float = 0.0

# Face / look.
var _blink_left: float = 2.0
var _blink_t: float = -1.0
var _eye_axis: int = 1
var _look_target: Node3D = null
var _look_scan: float = 0.0
var _look := Vector2.ZERO  # current yaw, pitch (smoothed)
var _look_enabled: bool = true

# Player feel.
var _air_time: float = 0.0
var _was_on_floor: bool = true
var _fall_speed: float = 0.0
var _squash: float = 0.0
var _squash_v: float = 0.0
var _lean: float = 0.0
var _prev_yaw: float = 0.0
var _talking: bool = false
var _first_person: bool = false
var _fidget_left: float = 9.0
var _oneshot: String = ""
var _was_carrying: bool = false
var _rest_scale := Vector3.ONE
var _far_acc: float = 0.0

# Crew look + emotes.
var _crew_look: int = 0
var _has_looks: bool = false
var _emote: String = ""
var _emote_t: float = 0.0
var _emote_serial: int = -1  # last emote_serial seen on the body (-1 = not yet)
## The care pose now ("", "kneel", "tend") and where it faces.
var _care: String = ""
var _care_at := Vector3.ZERO
var _care_rest_yaw: float = 0.0
var _care_turn: float = 0.0

## idle_tend: kneels down by KNEEL_FROM of the clip and stands up after KNEEL_TO;
## a kneel loops in between (shares of the clip's length, read off a pose sheet).
const KNEEL_START := 0.0
const KNEEL_FROM := 0.22
const KNEEL_TO := 0.74
## Tending at the table: the upper back leans over the patient (radians) and
## the hands rest either side of it (metres apart, and above where it lies).
const TEND_LEAN := 1.0
const TEND_HANDS := Vector2(0.15, 0.18)


func _ready() -> void:
	_rest_scale = scale
	_care_rest_yaw = rotation.y
	_body = _find_body()
	if _body is CharacterBody3D:
		motion = preload("res://scripts/art/person_motion.gd").new(self, _body)
	# Deferred: switching materials inside _ready upset co-op sync timing in tests.
	CrewLook.use_vertex_colors.call_deferred(self)
	_anim = find_child("AnimationPlayer", true, false) as AnimationPlayer
	refresh_skeleton()
	if _anim:
		_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for clip in _anim.get_animation_list():
			_anim.get_animation(clip).loop_mode = (Animation.LOOP_NONE if clip in ONE_SHOTS
				else Animation.LOOP_LINEAR)
	var events := get_node_or_null("/root/Events")
	if events and events.has_signal("dialogue_requested"):
		events.dialogue_requested.connect(_on_dialogue)
	_blink_left = randf_range(1.0, 4.0)
	_prev_yaw = global_rotation.y
	_has_looks = CrewLook.has_looks(self)
	if _has_looks:
		CrewLook.apply(self, _crew_look)
		refresh_skeleton()
	_setup()
	if _anim:
		_play("idle", 1.0)


## Pick one of the crew looks (0-3; see crew_look.gd LOOKS). Does nothing on
## models without looks (NPCs).
## Menu look from the Social profile (see CrewLook.apply_profile): "hat" picks
## one of the four crew looks, other parts recolour single materials.
func apply_look(look: Dictionary, palettes: Dictionary) -> void:
	if not _has_looks:
		return
	_crew_look = wrapi(int(look.get("hat", 0)), 0, CrewLook.count())
	CrewLook.apply_profile(self, look, palettes)
	refresh_skeleton()


## The skeleton the procedural touches work on: the one under the shown rig
## (art round 7: a model holds a RigM and a RigF, see crew_look.gd / npc_look.gd).
## Call after showing or hiding a rig. Bones get our names too (BONE_ALIAS).
func refresh_skeleton() -> void:
	var skels := find_children("*", "Skeleton3D", true, false)
	var pick: Skeleton3D = null
	for s in skels:
		if _shown_here(s as Node3D):
			pick = s as Skeleton3D
			break
	if pick == null and skels.size() > 0:
		pick = skels[0] as Skeleton3D
	if pick == _skel and not _bone.is_empty():
		return
	_skel = pick
	_bone = {}
	if _skel:
		for i in _skel.get_bone_count():
			var n := _skel.get_bone_name(i)
			_bone[n] = i
			if BONE_ALIAS.has(n):
				_bone[BONE_ALIAS[n]] = i
		_eye_axis = _up_axis("eye_L")


## True when `n` and its parents up to this node are all visible.
func _shown_here(n: Node3D) -> bool:
	var c: Node = n
	while c and c != self:
		if c is Node3D and not (c as Node3D).visible:
			return false
		c = c.get_parent()
	return true


func set_crew_look(i: int) -> void:
	i = wrapi(i, 0, CrewLook.count())
	if i == _crew_look and is_node_ready():
		return
	_crew_look = i
	if is_node_ready() and _has_looks:
		CrewLook.apply(self, i)
		refresh_skeleton()


func get_crew_look() -> int:
	return _crew_look


## Play an emote from EMOTES once (dance and sit loop until the player moves).
## An empty or unknown name stops the current emote.
func play_emote(emote_name: String) -> void:
	if not (emote_name in EMOTES):
		_emote = ""
		return
	_emote = emote_name
	_emote_t = 0.0
	_oneshot = ""
	# Restart even when the same clip is already showing.
	if _anim and _clip == _emote_clip(emote_name):
		_clip = ""


## The emote playing now, or "".
func current_emote() -> String:
	return _emote


func _emote_clip(emote_name: String) -> String:
	return str(EMOTE_CLIPS.get(emote_name, emote_name))


## Follow crew_look / emote / emote_serial on the body (set by gameplay or the network).
func _read_body_state(b: Node) -> void:
	var look = b.get("crew_look")
	if look is int and look != _crew_look:
		set_crew_look(look)
	var serial = b.get("emote_serial")
	if serial is int and serial != _emote_serial:
		var first := _emote_serial == -1
		_emote_serial = serial
		var e = b.get("emote")
		var ename := str(e) if e != null else ""
		# Joining late: only pick up an emote that is still going (dance, sit).
		if not first or (serial > 0 and ename in EMOTES and not EMOTE_TIME.has(ename)
				and not (_emote_clip(ename) in ONE_SHOTS)):
			play_emote(ename)


## The emote clip to show this frame, or "" when there is none (or it ended).
func _emote_step(delta: float, speed: float, on_floor: bool, swimming: bool, carrying: bool) -> String:
	if _emote == "":
		return ""
	var clip := _emote_clip(_emote)
	_emote_t += delta
	var stop := speed > 0.5 or not on_floor or swimming or carrying or _talking or not _anim.has_animation(clip)
	if not stop and clip in ONE_SHOTS:
		stop = _clip == clip and _emote_t > 0.1 and not _anim.is_playing()
	elif not stop and EMOTE_TIME.has(_emote):
		stop = _emote_t >= float(EMOTE_TIME[_emote])
	if stop:
		_emote = ""
		return ""
	return clip


## Hook for subclasses (npc_look.gd).
func _setup() -> void:
	pass


func _find_body() -> Node3D:
	var n := get_parent()
	while n and not (n is CharacterBody3D):
		n = n.get_parent()
	return n as Node3D


func _on_dialogue(_speaker: String, _lines: Array) -> void:
	# Dialogue opens for the player on this machine only (co-op).
	_talking = _body != null and _body.is_multiplayer_authority()


func _process(delta: float) -> void:
	if _anim == null:
		return
	# Far away people animate at a lower rate and skip the fine touches.
	var cam := get_viewport().get_camera_3d()
	var far := cam != null and cam.global_position.distance_squared_to(global_position) > FAR_DIST * FAR_DIST
	if far and _body == null:
		_far_acc += delta
		if _far_acc < 0.12:
			return
		delta = _far_acc
	_far_acc = 0.0
	var pick: Array = _choose(delta)
	_play(pick[0], pick[1])
	_anim.advance(delta * _speed)
	_hold_care_clip()
	_face_care(delta)
	if motion:
		motion.use_time += delta  # A distant actor's gesture must still expire on the host.
	if _skel and not far:
		_procedural(delta)
		if motion:
			motion.pose(delta)
		_carry_hands()
		_tend_hands()
	_footsteps()


# ---------------------------------------------------------------------------
# Clip choice (player)
# ---------------------------------------------------------------------------

func _choose(delta: float) -> Array:
	var b := _body as CharacterBody3D
	if b == null:
		return ["idle", 1.0]
	_update_first_person()
	_read_body_state(b)
	var v := b.velocity
	var speed := Vector2(v.x, v.z).length()
	var on_floor := _on_floor(b)
	var carried = b.get("carried")
	var carrying: bool = carried != null and is_instance_valid(carried)
	var events := get_node_or_null("/root/Events")
	if _talking and (events == null or not events.get("ui_open")):
		_talking = false
	var swimming := _is_swimming()
	# Riders walk the deck like anyone else now (Romke's playtest), so a
	# voyage no longer forces the idle pose.
	if swimming:
		on_floor = true

	# Landing: squash and a short knee bend.
	if on_floor and not _was_on_floor:
		var hit := clampf(-_fall_speed / 12.0, 0.0, 1.0)
		if _air_time > 0.25 and not swimming:
			_squash_v -= 3.0 + 6.0 * hit
			_dust(true)
			if speed < 3.0 and not carrying:
				_oneshot = "land"
	if not on_floor:
		_fall_speed = v.y
	_air_time = 0.0 if on_floor else _air_time + delta
	_was_on_floor = on_floor
	# Picking up (and putting down, gently): a quick bend.
	if carrying != _was_carrying and speed < 2.0:
		_oneshot = "pickup"
	_was_carrying = carrying
	_read_care_pose(b)

	_lean_and_squash(delta, speed, on_floor)

	# Finish the authored stand-up, yielding instantly to movement. Timing guesses.
	if _clip == "idle_tend" and _care == "" and speed < 0.3 and on_floor and not swimming:
		if not _rising:
			_rising = true
			_oneshot = ""
			_anim.seek(maxf(_anim.current_animation_position, _anim.current_animation_length * 0.79), true)
		if _anim.current_animation_position > 2.0 and _anim.current_animation_position < _anim.current_animation_length - 0.08:
			return ["idle_tend", 1.85]
	_rising = false
	if _care != "" and on_floor and not swimming and not carrying:
		_oneshot = ""
		return ["idle_tend" if _care == "kneel" else "carry_idle", 1.0]

	if _oneshot != "":
		if _clip == _oneshot and not _anim.is_playing():
			_oneshot = ""
		elif speed > 3.0 or not on_floor or swimming:
			_oneshot = ""
		else:
			return [_oneshot, 1.0]

	var emote_clip := _emote_step(delta, speed, on_floor and _air_time <= 0.12, swimming, carrying)
	if emote_clip != "":
		return [emote_clip, 1.0]

	if swimming:
		if speed > 0.6:
			return ["swim", clampf(speed / 2.2, 0.7, 2.2)]
		return ["swim_idle", 1.0]
	if _air_time > 0.12:
		return ["jump_up" if v.y > 0.5 else "fall", 1.0]
	if carrying and speed <= RUN_FROM:
		if speed > 0.3:
			return ["carry_walk", _gait_rate("carry_walk", speed)]
		return ["carry_idle", 1.0]
	if _talking:
		return ["talk", 1.0]
	if speed > SPRINT_FROM:
		return ["sprint", _gait_rate("sprint", speed)]
	if speed > RUN_FROM:
		return ["run", _gait_rate("run", speed)]
	if speed > 0.3:
		return ["walk", _gait_rate("walk", speed)]
	return [_idle_clip(delta), 1.0]


func _gait_rate(clip: String, speed: float) -> float:
	# Match the feet to the ground, but keep fast speeds from looking frantic.
	var r := speed / float(GAIT_SPEED[clip])
	return clampf(r, 0.25, 3.2)


## Idle, with a fidget now and then.
func _idle_clip(delta: float) -> String:
	if _clip == "idle_fidget":
		if _anim.current_animation_position < _anim.current_animation_length - 0.25:
			return "idle_fidget"
		_fidget_left = randf_range(8.0, 16.0)
		return "idle"
	if _clip == "idle":
		_fidget_left -= delta
	if _fidget_left <= 0.0 and _anim.has_animation("idle_fidget"):
		return "idle_fidget"
	return "idle"


## Co-op: other players' bodies aren't simulated here; use what they sent.
func _on_floor(b: CharacterBody3D) -> bool:
	var sent = b.get("net_on_floor")
	if b.is_multiplayer_authority() or sent == null:
		return b.is_on_floor()
	return bool(sent)


func _is_swimming() -> bool:
	if _body == null:
		return false
	for key in ["swimming", "is_swimming", "in_water"]:
		var s = _body.get(key)
		if s is bool:
			return s
	if _body.has_method("is_swimming"):
		return bool(_body.call("is_swimming"))
	return false


func _play(clip: String, speed_scale: float) -> void:
	if not _anim.has_animation(clip):
		clip = "idle"
	_speed = speed_scale
	if clip == _clip:
		return
	var gaits := ["walk", "run", "sprint", "carry_walk"]
	var blend := 0.2
	if clip in ["land", "jump_up"]:
		blend = 0.08
	elif _clip in gaits and clip in gaits:
		blend = 0.11  # guess, keep the planted foot through acceleration
	elif clip.begins_with("swim") or _clip.begins_with("swim"):
		blend = 0.35
	elif clip.begins_with("idle") and _clip.begins_with("idle"):
		blend = 0.5
	if _clip == "idle_tend" or (_clip == "carry_idle" and _care == "" and clip != "carry_walk"):
		blend = 0.45  # getting up from a kneel or the table: unhurried
	# Keep the step phase when changing gait so the feet don't skip.
	var phase := 0.0
	if _clip in gaits and clip in gaits and _anim.current_animation_length > 0.0:
		phase = _anim.current_animation_position / _anim.current_animation_length
	_anim.play(clip, blend)
	if phase > 0.0:
		_anim.seek(phase * _anim.current_animation_length, false)
	_clip = clip
	_phase_prev = phase


# ---------------------------------------------------------------------------
# Care poses and the careful carry (push 1 part B)
# ---------------------------------------------------------------------------

func _read_care_pose(b: Node) -> void:
	var pose := ""
	if b.has_meta("care_pose"):
		var m: Dictionary = b.get_meta("care_pose")
		if Engine.get_process_frames() - int(m.get("frame", -100)) <= 3:
			pose = str(m.get("pose", ""))
			_care_at = m.get("at", _care_at)
	if pose != _care and pose == "kneel" and _anim and _anim.has_animation("idle_tend"):
		# Kneel down from the start of the clip.
		_clip = ""
	_care = pose


## Keeps the clip inside the held part of a care pose.
func _hold_care_clip() -> void:
	if _care == "" or _anim == null or _anim.current_animation_length <= 0.0:
		return
	var length := _anim.current_animation_length
	var at := _anim.current_animation_position
	if _clip == "idle_tend" and _care == "kneel" and at > KNEEL_TO * length:
		_anim.seek(KNEEL_FROM * length, true)


## Turns the body to the animal while in a care pose, and back after.
func _face_care(delta: float) -> void:
	var parent := get_parent() as Node3D
	if parent == null:
		return
	if _care == "" and absf(_care_turn) < 0.002:
		if _care_turn != 0.0:
			_care_turn = 0.0
			rotation.y = _care_rest_yaw
		return
	var want := 0.0
	if _care != "":
		var to := _care_at - global_position
		if Vector2(to.x, to.z).length() > 0.05:
			want = angle_difference(parent.global_rotation.y, atan2(-to.x, -to.z))
	_care_turn = lerp_angle(_care_turn, want, 1.0 - exp(-6.0 * delta))
	rotation.y = _care_rest_yaw + _care_turn


## Careful carry: both hands to the sides of an animal's basket.
func _carry_hands() -> void:
	if _body == null or _first_person:
		return
	var item = _body.get("carried")
	if item == null or not is_instance_valid(item) or not (item as Node).is_in_group("creature"):
		return
	var feel := (item as Node).get_node_or_null("CarryFeel")
	if not feel or feel.grip == Vector3.ZERO:
		return
	var grip: Vector3 = feel.grip
	var frame: Transform3D = (item as Node3D).global_transform.orthonormalized()
	var inv := _skel.global_transform.affine_inverse()
	_reach("upperarm_l", "lowerarm_l", "hand_l", inv * (frame * Vector3(-grip.x, grip.y, grip.z)))
	_reach("upperarm_r", "lowerarm_r", "hand_r", inv * (frame * grip))


## Tending at the table: lean over the patient, hands either side of it.
func _tend_hands() -> void:
	if _care != "tend" or _body == null or _first_person or _clip != "carry_idle":
		return
	# A positive pitch bends this rig forward (its skeleton faces +Z; checked
	# by measuring the head, push 1 part B).
	# Bend mostly low in the back, so the shoulders come out over the table.
	_turn_bone("spine", 0.0, TEND_LEAN * 0.45)
	_turn_bone("spine_02", 0.0, TEND_LEAN * 0.35)
	_turn_bone("chest", 0.0, TEND_LEAN * 0.2)
	var right := global_basis.x.normalized()
	var inv := _skel.global_transform.affine_inverse()
	# On the near side of the patient, steadying it.
	var near := global_position - _care_at
	near.y = 0.0
	var mid := _care_at + Vector3.UP * TEND_HANDS.y + near.normalized() * 0.15
	_reach("upperarm_l", "lowerarm_l", "hand_l", inv * (mid - right * TEND_HANDS.x))
	_reach("upperarm_r", "lowerarm_r", "hand_r", inv * (mid + right * TEND_HANDS.x))


## Two-bone reach (skeleton space): turns the upper and lower arm so the hand
## lands on `target`, keeping the elbow on the side the clip bent it.
func _reach(upper: String, lower: String, hand: String, target: Vector3) -> void:
	if not (_bone.has(upper) and _bone.has(lower) and _bone.has(hand)):
		return
	var iu: int = _bone[upper]
	var il: int = _bone[lower]
	var ih: int = _bone[hand]
	var s := _skel.get_bone_global_pose(iu).origin
	var e := _skel.get_bone_global_pose(il).origin
	var h := _skel.get_bone_global_pose(ih).origin
	var a := s.distance_to(e)
	var b := e.distance_to(h)
	if a < 0.01 or b < 0.01:
		return
	var to := target - s
	var c := clampf(to.length(), absf(a - b) + 0.01, a + b - 0.005)
	var dir := to.normalized()
	# Where the elbow points: away from the shoulder-hand line, as the clip had it.
	var pole := (e - s) - dir * (e - s).dot(dir)
	if hand.begins_with("foot"):
		# The rig faces +Z. Bend each knee forward and a little out.
		var front := Vector3(0.32 if hand == "foot_l" else -0.32,0,1)
		pole = front - dir * front.dot(dir)
	elif _was_carrying:
		# Keep elbows down and out even on the running clip's backswing.
		var down := Vector3(0.5 if hand == "hand_l" else -0.5,-1,-0.65)
		pole = down - dir * down.dot(dir)
	if pole.length() < 0.001:
		pole = Vector3.DOWN - dir * Vector3.DOWN.dot(dir)
	pole = pole.normalized()
	var cos_a := clampf((a * a + c * c - b * b) / (2.0 * a * c), -1.0, 1.0)
	var elbow := s + dir * (a * cos_a) + pole * (a * sqrt(1.0 - cos_a * cos_a))
	_aim_bone(iu, (e - s).normalized(), (elbow - s).normalized())
	var e2 := _skel.get_bone_global_pose(il).origin
	var h2 := _skel.get_bone_global_pose(ih).origin
	_aim_bone(il, (h2 - e2).normalized(), (s + dir * c - e2).normalized())


## Turns bone `i` (in skeleton space) so direction `from` points along `to`.
func _aim_bone(i: int, from: Vector3, to: Vector3) -> void:
	if from.length() < 0.5 or to.length() < 0.5 or from.is_equal_approx(to):
		return
	var turn := Quaternion(from, to)
	var parent := _skel.get_bone_parent(i)
	var pg := (_skel.get_bone_global_pose(parent).basis if parent >= 0 else Basis()).orthonormalized()
	var g := _skel.get_bone_global_pose(i).basis.orthonormalized()
	var turned := Basis(turn) * g
	_skel.set_bone_pose_rotation(i, (pg.inverse() * turned).get_rotation_quaternion())


# ---------------------------------------------------------------------------
# Procedural layer
# ---------------------------------------------------------------------------

func _lean_and_squash(delta: float, speed: float, on_floor: bool) -> void:
	# Lean into turns: yaw rate of the Visual (player.gd turns it to face movement).
	var yaw := global_rotation.y
	var rate := angle_difference(_prev_yaw, yaw) / maxf(delta, 0.001)
	_prev_yaw = yaw
	var want := clampf(rate * speed * 0.016, -0.28, 0.28) if on_floor else 0.0
	_lean = lerpf(_lean, want, 1.0 - exp(-8.0 * delta))
	# Squash: a damped spring around 0, in small steps so a slow frame (low fps)
	# can't make it overshoot and stick at full stretch.
	var left := minf(delta, 0.25)
	while left > 0.0:
		var h := minf(left, 1.0 / 60.0)
		left -= h
		_squash_v += (-_squash * 180.0 - _squash_v * 14.0) * h
		_squash = clampf(_squash + _squash_v * h, -0.3, 0.3)
	var s := _squash
	scale = _rest_scale * Vector3(1.0 - s * 0.5, 1.0 + s, 1.0 - s * 0.5)
	rotation = Vector3(0.0, rotation.y, _lean)


func _procedural(delta: float) -> void:
	_blink(delta)
	_head_look(delta)


func _up_axis(bone_name: String) -> int:
	if not _bone.has(bone_name):
		return 1
	var b := _skel.get_bone_global_rest(_bone[bone_name]).basis
	var best := 0
	var best_d := 0.0
	for i in 3:
		var d := absf(b[i].normalized().dot(Vector3.UP))
		if d > best_d:
			best_d = d
			best = i
	return best


func _blink(delta: float) -> void:
	_blink_left -= delta
	if _blink_left <= 0.0 and _blink_t < 0.0:
		_blink_t = 0.0
		# Sometimes a double blink.
		_blink_left = randf_range(2.0, 5.5) if randf() > 0.2 else 0.28
	var k := 1.0
	if _blink_t >= 0.0:
		_blink_t += delta
		var x := _blink_t / 0.16
		k = 1.0 - sin(clampf(x, 0.0, 1.0) * PI) * 0.92
		if x >= 1.0:
			_blink_t = -1.0
	if k >= 0.999:
		return
	for e in ["eye_L", "eye_R"]:
		if _bone.has(e):
			var idx: int = _bone[e]
			var sc := _skel.get_bone_pose_scale(idx)
			sc[_eye_axis] *= k
			_skel.set_bone_pose_scale(idx, sc)


## Something worth looking at, or null. The player looks at what it could use,
## or at people nearby; npc_look.gd overrides this to watch the player.
func _find_look_target() -> Node3D:
	if _body == null:
		return null
	var f = _body.get("_focused")
	if is_instance_valid(f) and f is Node3D:
		return f
	var best: Node3D = null
	var best_d := LOOK_RANGE
	for n in get_tree().get_nodes_in_group("npc_look"):
		var n3 := n as Node3D
		if n3 == null or n3 == self or not n3.is_visible_in_tree():
			continue
		var d := n3.global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = n3
	return best


func _head_look(delta: float) -> void:
	if not _bone.has("head"):
		return
	_look_scan -= delta
	if _look_scan <= 0.0:
		_look_scan = 0.35 + randf() * 0.1
		_look_target = _find_look_target() if _look_enabled else null
	var want := Vector2.ZERO
	if (_look_target and is_instance_valid(_look_target) and not _clip.begins_with("swim")
			and _clip != "sleep" and _clip != "sprint"):
		var aim := _look_target.global_position + Vector3(0, _target_height(_look_target), 0)
		var local := global_transform.affine_inverse() * aim - Vector3(0, 1.35, 0)
		var dist := local.length()
		if dist > 0.3 and dist < LOOK_RANGE * 1.4:
			var yaw := atan2(-local.x, -local.z)
			if absf(yaw) < 2.2:
				want.x = clampf(yaw, -LOOK_YAW_MAX, LOOK_YAW_MAX)
				want.y = clampf(atan2(local.y, Vector2(local.x, local.z).length()), -LOOK_PITCH_MAX, LOOK_PITCH_MAX)
	_look = _look.lerp(want, 1.0 - exp(-5.0 * delta))
	if _look.length() < 0.005:
		return
	# Most of the turn in the head, a bit in the neck and chest.
	_turn_bone("chest", _look.x * 0.15, 0.0)
	_turn_bone("neck", _look.x * 0.25, _look.y * 0.3)
	_turn_bone("head", _look.x * 0.6, _look.y * 0.7)


func _target_height(n: Node3D) -> float:
	if n.is_in_group("npc_look") or n.is_in_group("player"):
		return 1.35
	return 0.5


## Rotate a bone about the model's up axis (yaw) and sideways axis (pitch).
func _turn_bone(bone_name: String, yaw: float, pitch: float) -> void:
	if not _bone.has(bone_name):
		return
	var idx: int = _bone[bone_name]
	var parent := _skel.get_bone_parent(idx)
	var pb := (_skel.get_bone_global_pose(parent).basis if parent >= 0 else Basis()).orthonormalized()
	var g := pb * Basis(_skel.get_bone_pose_rotation(idx))
	var turned := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * g
	_skel.set_bone_pose_rotation(idx, (pb.inverse() * turned).get_rotation_quaternion())


# ---------------------------------------------------------------------------
# Footsteps
# ---------------------------------------------------------------------------

func _footsteps() -> void:
	if not (_clip in GAIT_SPEED) or _anim.current_animation_length <= 0.0:
		return
	var b := _body as CharacterBody3D
	if b == null or not _on_floor(b):
		return
	var ph := _anim.current_animation_position / _anim.current_animation_length
	for contact in [0.04, 0.54]:
		var crossed := false
		if ph >= _phase_prev:
			crossed = _phase_prev < contact and ph >= contact
		else:  # wrapped around
			crossed = contact > _phase_prev or contact <= ph
		if crossed and (_clip != "walk" or _speed > 1.5):
			_dust_at("foot_L" if contact < 0.5 else "foot_R")
	_phase_prev = ph


func _dust(both: bool) -> void:
	_dust_at("foot_L", true)
	if both:
		_dust_at("foot_R", true)


## Round 5 video review: the player "smoked" with every step. Footstep dust
## now depends on the ground: none on wood, stone or the ship, a light puff
## now and then on sand, snow and dirt, hardly any on grass. [chance, scale]
const STEP_DUST := {"sand": [0.3, 0.6], "snow": [0.35, 0.6], "dirt": [0.25, 0.55], "grass": [0.12, 0.45]}
## Landing after a fall still kicks up some (not on wood or stone).
const LAND_DUST := {"sand": 0.9, "snow": 0.9, "dirt": 0.8, "grass": 0.6}


func _ground_kind() -> String:
	var b := _body
	if b == null or not b.has_method("_surface_of"):
		return "grass"
	var floor_node: Variant = b.get("_floor_node")
	if floor_node == null and b.is_inside_tree():
		# A friend's puppet never sets _floor_node: look down for the ground.
		var from := b.global_position + Vector3.UP * 0.3
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 0.8, 1)
		if b is CollisionObject3D:
			q.exclude = [(b as CollisionObject3D).get_rid()]
		var hit := b.get_world_3d().direct_space_state.intersect_ray(q)
		floor_node = hit.get("collider") if not hit.is_empty() else null
	return str(b.call("_surface_of", floor_node))


func _dust_at(bone_name: String, landing := false) -> void:
	if _skel == null or not _bone.has(bone_name) or _first_person:
		return
	var ground := _ground_kind()
	var dust_scale := 1.0
	if landing:
		if not LAND_DUST.has(ground):
			return
		dust_scale = float(LAND_DUST[ground])
	else:
		if not STEP_DUST.has(ground) or randf() > float(STEP_DUST[ground][0]):
			return
		dust_scale = float(STEP_DUST[ground][1])
	if not _fx_checked:
		_fx_checked = true
		if ResourceLoader.exists(FX_PATH):
			var s := load(FX_PATH) as Script
			if s:
				for m in s.get_script_method_list():
					if m.name == "spawn":
						_fx = s
						break
	if _fx == null:
		return
	var pos := _skel.global_transform * _skel.get_bone_global_pose(_bone[bone_name]).origin
	pos.y = global_position.y + 0.03
	_fx.call("dust", get_tree(), pos, ground, dust_scale)


## player.gd hides direct children of Visual in first person by switching
## them to shadows-only; do the same for every mesh inside this model.
func _update_first_person() -> void:
	if _body == null:
		return
	# Co-op: someone else in first person still shows their body to us.
	var fp: bool = _body.get("first_person") == true and _body.is_multiplayer_authority()
	if fp == _first_person:
		return
	_first_person = fp
	var mode := (GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if fp
		else GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	for m in find_children("*", "GeometryInstance3D", true, false):
		(m as GeometryInstance3D).cast_shadow = mode
