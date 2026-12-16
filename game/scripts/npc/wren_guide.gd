extends Node3D
## Archivist Wren walking the first rescue with you: the guided opening.
##
## The Tutorial autoload makes her on the host at the start of a new game
## (beside the player at the foot of the beak ramp) or when a save is loaded
## part way through the opening (near the player). She then goes through
## "beats", each worked out from the shared game state so saves and
## out-of-order play just move on:
##   GREET   says hello, then "walk with me"
##   LEAD    walks to the hurt animal, waiting when nobody keeps up
##   SNEAK   crouches a few metres off and whispers: creep up (C)
##   TREAT   toss a treat (F)
##   AID     first aid with E (the animal's injury case)
##   RETURN  walks back up the beak ramp with whoever carries it, adds it to
##           the archive once aboard
##   TABLE   stands by the treatment table: lay it there first (one line and
##           the marker; skipped if you go straight to a pen), then shows a
##           free pen
##   PEN     stands by the pen: feed it
##   HANDOFF says goodbye, walks to the head room and is gone; the ship's
##           own Archivist (hidden while she exists) is back at the desk.
## Lines are crew subtitles (Tutorial.chatter), heard only by players near her.
## Numbers and lines live in scripts/data/opening_db.gd.
##
## Co-op: only the host thinks and moves her. Net section "guide" (registered
## by tutorial.gd) sends position, facing, animation, beat, waiting and the
## line being said; clients build a puppet copy (`puppet = true`) that only
## smooths and shows. She is not interactable, so there are no requests.
##
## She walks on the ground with raycasts (no physics body, so she never
## pushes anyone), avoids the sea, walls and drops, follows fixed waypoints on
## the ramp and deck, and catches up out of sight when stuck or left behind.

## Fires on the host when she moves on to a new beat.
signal beat_changed(beat: int)
## Fires on the host when her goodbye walk ends, just before she is removed.
signal handed_off

const Enclosure := preload("res://scripts/ship/enclosure.gd")

enum Beat { GREET, LEAD, SNEAK, TREAT, AID, RETURN, TABLE, PEN, HANDOFF }
## Beats that start because the player just finished something (see _forget_old_lines).
const DONE_BEATS := [Beat.AID, Beat.RETURN, Beat.PEN, Beat.HANDOFF]

const NPC_MODEL := preload("res://assets/characters/npc/npc.glb")
const LOOK_SCRIPT := preload("res://scripts/npc/wren_guide_look.gd")
const SELF_PATH := "res://scripts/npc/wren_guide.gd"
const SPEAKER := "Archivist Wren"
## Ground below this is sea (the sea surface is at y 0).
const WATER_Y := 0.15
## Ship-local height of the deck and head room floor.
const DECK_Y := 8.0
## Waypoints on the ship (ship-local): ramp foot, ramp, head room, deck.
const ROUTE := {
	"foot": Vector3(0, 1.5, -44.0), "ramp_low": Vector3(0, 2.1, -38.0), "ramp_top": Vector3(0, 7.7, -21.0),
	"head": Vector3(0, 8, -14.0), "front": Vector3(0, 8, -5.0),
	"pen_b": Vector3(2.8, 8, 8.7), "side_r": Vector3(6.4, 8, 7.0), "aft_r": Vector3(6.4, 8, 20.6),
	"gap_r": Vector3(4.3, 8, 21.0), "pen_a": Vector3(2.6, 8, 23.4),
}
const LINKS := [["foot", "ramp_low"], ["ramp_low", "ramp_top"], ["ramp_top", "head"], ["head", "front"],
	["front", "pen_b"], ["front", "side_r"], ["side_r", "aft_r"], ["aft_r", "gap_r"], ["gap_r", "pen_a"]]
## How far from the treatment table she stands, towards the deck path (m).
const TABLE_STAND := 1.6
## Where she stands beside a pen (pen-local: outside its front, to the right).
const PEN_SPOT := Vector3(2.8, 0, -6.3)
## The hello at the foot of the beak ramp (ship-local): her spot and the player's.
const GREET_WREN := Vector3(1.5, 1.5, -45.0)
const GREET_PLAYER := Vector3(-0.9, 1.5, -46.0)

# Read by npc_look.gd (same look as the ship's Archivist Wren).
var npc_id: String = ""
var display_name: String = SPEAKER
var coat_color: Color = Color(0.45, 0.2, 0.45)
var hat_color: Color = Color(0, 0, 0, 0)

## True on clients: a copy that only shows what the host sends.
var puppet: bool = false
var beat: int = Beat.GREET
## "idle", "walk", "crouch", "talk" or "wave" (read by wren_guide_look.gd).
var anim: String = "idle"
var move_speed: float = 0.0
## Stopped because nobody keeps up.
var waiting: bool = false
var say_serial: int = 0
var say_line: String = ""
## The hurt animal this opening is about.
var patient: Node3D = null

var _beat_time: float = 0.0
var _think_t: float = 0.0
var _queue: Array[String] = []
var _say_t: float = 0.0
var _talk_t: float = 0.0
var _wave_t: float = 0.0
var _heard: int = 0
## Path points: {p: Vector3, ship: bool} (ship-local when ship is true).
var _path: Array[Dictionary] = []
var _path_key: String = ""
var _path_anchor: Vector3 = Vector3.INF
var _side: float = 1.0
var _stuck_t: float = 0.0
var _stuck_from: Vector3 = Vector3.ZERO
var _last_ship_xf: Transform3D
var _ship_xf_known: bool = false
var _wait_call_t: float = 0.0
var _said: Dictionary = {}
var _scares: int = 0
var _scared_t: float = 0.0
var _pen: Node3D = null
var _excl: Array[RID] = []
var _excl_t: float = 0.0
var _finished: bool = false
var _net_pos: Vector3 = Vector3.ZERO
var _net_yaw: float = 0.0
var _net_has: bool = false
var _puppet_t: float = 0.0
var _crouch_wanted: bool = false
var _face_target: Vector3 = Vector3.INF


func _ready() -> void:
	add_to_group("wren_guide")
	var model := NPC_MODEL.instantiate() as Node3D
	model.name = "Model"
	model.set_script(LOOK_SCRIPT)
	add_child(model)
	_hide_ship_wren(true)
	tree_exiting.connect(func() -> void: _hide_ship_wren(false))


# --- Starting (host) ----------------------------------------------------------------

## Host: start at `start_beat` with `hurt` as the patient. GREET puts her and
## this machine's player at the foot of the beak ramp; any other beat puts
## her near the player closest to the patient.
func begin(start_beat: int, hurt: Node3D) -> void:
	patient = hurt
	if hurt and hurt.get("brain") != null:
		_scares = int(hurt.brain.get("scares"))
	var ship := _ship()
	if start_beat == Beat.GREET and ship:
		global_position = _snap(ship.to_global(GREET_WREN))
		var me := _local_player()
		if me:
			me.global_position = _snap(ship.to_global(GREET_PLAYER)) + Vector3.UP * 0.05
			if me is CharacterBody3D:
				(me as CharacterBody3D).velocity = Vector3.ZERO
			var yaw := ship.global_rotation.y
			var vis := me.get_node_or_null("Visual") as Node3D
			if vis:
				vis.global_rotation = Vector3(0, yaw, 0)
			var pivot := me.get_node_or_null("CameraPivot") as Node3D
			if pivot:
				pivot.global_rotation = Vector3(pivot.global_rotation.x, yaw, 0)
			_face_now(me.global_position)
		beat = Beat.GREET
		_wave_t = 1.8
		_say("greet")
	else:
		var near := _nearest_player_to(hurt.global_position if hurt else global_position)
		if near:
			_catch_up(near)
		beat = Beat.LEAD
		_say("lead")
	_beat_time = 0.0
	beat_changed.emit(beat)


# --- Every frame -------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if puppet or _finished:
		return
	_follow_ship()
	_refresh_exclusions(delta)
	_think_t -= delta
	if _think_t <= 0.0:
		_think_t = 0.2
		_think(0.2)
	_move(delta)
	_speak(delta)


func _process(delta: float) -> void:
	if puppet:
		_puppet_step(delta)
	_hear()


# --- Beats (host) -------------------------------------------------------------------

func _think(dt: float) -> void:
	_beat_time += dt
	_wait_call_t = maxf(0.0, _wait_call_t - dt)
	_scared_t = maxf(0.0, _scared_t - dt)
	if patient != null and not is_instance_valid(patient):
		patient = null
	if patient == null and beat < Beat.HANDOFF:
		_set_beat(Beat.HANDOFF)
	var implied := _implied_beat()
	if implied > beat:
		_set_beat(implied)
	var nearest := _nearest_player_to(global_position)
	var near_d := nearest.global_position.distance_to(global_position) if nearest else INF
	if near_d > OpeningDB.CATCH_UP_DIST:
		if beat == Beat.HANDOFF:
			_finish()
			return
		if nearest:
			_catch_up(_follower())
	_watch_scares()
	match beat:
		Beat.GREET:
			if (_beat_time > OpeningDB.GREET_SECONDS and not is_talking()) or near_d > 8.0:
				_set_beat(Beat.LEAD)
		Beat.LEAD:
			if _players_near(patient.global_position, OpeningDB.SNEAK_RANGE) \
					or (_path.is_empty() and _path_key == "lead" and _flat_d(global_position, patient.global_position) < OpeningDB.APPROACH_DIST + 1.5):
				_set_beat(Beat.SNEAK)
		Beat.SNEAK:
			if _crouched_near():
				# A treat already lying by it: no "toss it a treat" (round 5).
				_set_beat(Beat.AID if _treat_near() else Beat.TREAT)
		Beat.TREAT:
			if _treat_near():
				_set_beat(Beat.AID)
		Beat.RETURN:
			var carrier: Node3D = patient.get("carrier")
			if carrier != null and _said.has("pickup"):
				_say_once("aided")
			var ship := _ship()
			if carrier and ship and ship.is_aboard(carrier) and not bool(patient.get("registered")):
				_register()
			# Aboard and never treated: the treatment table first (if there is one).
			if bool(patient.get("registered")) and int(patient.get("treatments")) == 0 and _table() != null:
				_set_beat(Beat.TABLE)
			elif carrier and _pen and ship and ship.is_aboard(carrier) \
					and carrier.global_position.distance_to(_pen.global_position) < 9.0:
				_say_once("pen")
		Beat.TABLE:
			var carrier: Node3D = patient.get("carrier")
			if carrier and _pen and int(patient.get("treatments")) > 0 \
					and carrier.global_position.distance_to(_pen.global_position) < 9.0:
				_say_once("pen")
		Beat.PEN:
			if not bool(patient.get("registered")):
				_register()
			if bool(patient.get("fed_today")) and not _water_done():
				if not _said.has("water"):
					_beat_time = 0.0
				if not _said.has("water"):
					_say_water()
				# Never keep her forever: she trusts you with it after a while.
				if _beat_time > OpeningDB.WATER_WAIT_MAX:
					_set_beat(Beat.HANDOFF)
		Beat.HANDOFF:
			if (_path.is_empty() and _path_key == "desk") or _beat_time > OpeningDB.HANDOFF_MAX:
				_finish()
	_check_stuck(dt)


## Round 8 (B8): the water line names the water this patient needs, and the
## need goes into the notebook so the pump's picker shows it first.
func _say_water() -> void:
	_said["water"] = true
	var named := _note_water()
	var lines: Array = OpeningDB.LINES.get("water", [])
	_queue.append(str(lines[0]))
	if named != "" and patient and patient.has_method("species_short_name"):
		_queue.append("A %s wants %s in its basin. It's in the pump's list." % [patient.species_short_name(), named])
	elif lines.size() > 1:
		_queue.append(str(lines[1]))


## Writes the patient's basin need into the notebook; returns the water's name.
func _note_water() -> String:
	var id := str(patient.get("species_id")) if patient else ""
	var named := ""
	for need_id in SpeciesDB.need_ids(id):
		var n: Dictionary = SpeciesDB.need(id, need_id)
		if str(n.get("setting", "")) == "basin":
			var archive := get_node_or_null("/root/Archive")
			if archive and multiplayer.is_server():
				archive.add_note(id, need_id)
			named = str(Enclosure.LABELS.get(str(n.get("value", "")), ""))
	return named


## True when the patient's basin holds what it needs (or it needs none).
func _water_done() -> bool:
	if patient == null:
		return true
	var pen: Node = patient.get("enclosure")
	if pen == null:
		return false
	var id := str(patient.get("species_id"))
	for need_id in SpeciesDB.need_ids(id):
		var n: Dictionary = SpeciesDB.need(id, need_id)
		if str(n.get("setting", "")) == "basin":
			return bool(pen.call("meets", "basin", n.get("value")))
	return true


## The furthest beat the game state says we have reached.
func _implied_beat() -> int:
	if patient == null:
		return Beat.HANDOFF
	if int(patient.get("state")) == 2:  # ready to go home
		return Beat.HANDOFF
	if patient.get("enclosure") != null or int(patient.get("state")) != 0:
		# Round 6 video review: she left while the pen still had no water.
		# Now she stays until it is fed and its basin is right.
		if float(patient.get("recovery")) > 0.0 \
				or (bool(patient.get("fed_today")) and _water_done()):
			return Beat.HANDOFF
		return Beat.PEN
	if bool(patient.get("registered")) and (int(patient.get("treatments")) > 0 or bool(patient.get("in_treatment"))):
		return Beat.TABLE
	if bool(patient.get("aided")) or patient.get("carrier") != null or bool(patient.get("registered")):
		return Beat.RETURN
	if bool(patient.get("in_aid")):
		return Beat.AID
	return Beat.GREET


func _set_beat(b: int) -> void:
	if b == beat:
		return
	if b in DONE_BEATS:
		_forget_old_lines()
		# A friend joining now must not replay a line that is no longer true.
		say_line = ""
		_talk_t = 0.0
	beat = b
	_beat_time = 0.0
	_path.clear()
	_path_key = ""
	_queue.clear()
	waiting = false
	match b:
		Beat.SNEAK:
			_say("sneak")
		Beat.TREAT:
			_say("treat")
		Beat.AID:
			var case_key := "aid_" + str(patient.get("injury")) if patient else ""
			_say(case_key if OpeningDB.LINES.has(case_key) else "aid")
		Beat.RETURN:
			# Round 8 (B2): never "up the beak ramp" while nobody holds it.
			if patient and patient.get("carrier") == null and not bool(patient.get("registered")):
				_say("pickup")
			else:
				_say("aided")
		Beat.TABLE:
			# Not while it is already on the table (never ask for what's done).
			if patient and int(patient.get("treatments")) == 0 and not bool(patient.get("in_treatment")):
				_say("table")
		Beat.PEN:
			_say("feed")
			_note_water()
		Beat.HANDOFF:
			_say("handoff")
	beat_changed.emit(b)


func _register() -> void:
	if patient == null or bool(patient.get("registered")):
		return
	patient.set("registered", true)
	var archive := get_node_or_null("/root/Archive")
	if archive:
		archive.register(str(patient.get("species_id")))
	var short_name: String = patient.species_short_name() if patient.has_method("species_short_name") else "patient"
	for line in OpeningDB.LINES["register"]:
		_queue.append(str(line) % short_name if "%s" in str(line) else str(line))
	var net := get_node_or_null("/root/Net")
	if net and net.is_online():
		net.push_now()


func _watch_scares() -> void:
	if patient == null or beat < Beat.LEAD or beat > Beat.AID:
		return
	var brain: Node = patient.get("brain")
	if brain == null:
		return
	var s := int(brain.get("scares"))
	if s > _scares:
		_scares = s
		if _scared_t <= 0.0:
			_scared_t = 20.0
			_queue.clear()
			_say("scared")


func _crouched_near() -> bool:
	for p in get_tree().get_nodes_in_group("player"):
		if bool(p.get("crouching")) and (p as Node3D).global_position.distance_to(patient.global_position) < OpeningDB.CROUCH_NEAR:
			return true
	return false


func _treat_near() -> bool:
	for t in get_tree().get_nodes_in_group("treat"):
		if (t as Node3D).global_position.distance_to(patient.global_position) < OpeningDB.TREAT_NEAR:
			return true
	return false


func _finish() -> void:
	if _finished:
		return
	_finished = true
	handed_off.emit()
	var tut := get_node_or_null("/root/Tutorial")
	if tut and tut.has_method("guide_finished"):
		tut.guide_finished()
	queue_free()


# --- Talking --------------------------------------------------------------------------

func _say(key: String) -> void:
	_said[key] = true
	for line in OpeningDB.LINES.get(key, []):
		_queue.append(str(line))


func _say_once(key: String) -> void:
	if not _said.has(key):
		_say(key)


func _speak(delta: float) -> void:
	_say_t -= delta
	_talk_t -= delta
	_wave_t -= delta
	if _say_t <= 0.0 and not _queue.is_empty():
		say_line = _queue.pop_front()
		say_serial += 1
		# Round 5 video review: each line gets its reading time; she stands
		# and faces whoever listens meanwhile (_move), and the next line waits
		# until this one's subtitle is gone.
		_talk_t = OpeningDB.line_seconds(say_line)
		_say_t = _talk_t + OpeningDB.LINE_HOLD + OpeningDB.LINE_PAUSE


## Every machine: show a new line as a subtitle when this machine's player is near.
func _hear() -> void:
	if say_serial == _heard:
		return
	_heard = say_serial
	var me := _local_player()
	if say_line == "" or me == null or me.global_position.distance_to(global_position) > OpeningDB.HEAR_RANGE:
		return
	var tut := get_node_or_null("/root/Tutorial")
	if tut:
		tut.chatter.emit(SPEAKER, say_line)


## Round 5 video review: a line about the last beat ("put it down inside")
## must not show after the player already did it. When a beat starts because
## the player just did the thing (DONE_BEATS: first aid started, the patient
## is in a pen, it has eaten), this machine's subtitle queue drops her lines
## still waiting (the one showing finishes). Other beats keep them, so "walk
## with me" still shows after the hello.
func _forget_old_lines() -> void:
	var hud := get_tree().get_first_node_in_group("hud") if is_inside_tree() else null
	var feed: Variant = hud.get("feed") if hud else null
	if feed is Object and (feed as Object).has_method("forget"):
		(feed as Object).call("forget", SPEAKER)


## True while lines are still waiting to be said (or the last one shows).
func is_talking() -> bool:
	return not _queue.is_empty() or _talk_t > 0.0


# --- Where to go (host) ---------------------------------------------------------------

func _move(delta: float) -> void:
	_plan()
	var follower := _follower()
	# Wait for whoever we are walking with.
	if follower and beat in [Beat.LEAD, Beat.RETURN, Beat.TABLE] and not _path.is_empty():
		var fd := follower.global_position.distance_to(global_position)
		var ahead := _follower_ahead(follower)
		if waiting and (fd < OpeningDB.RESUME_DIST or ahead):
			waiting = false
		elif not waiting and fd > OpeningDB.WAIT_DIST and not ahead:
			waiting = true
		if waiting and _wait_call_t <= 0.0 and _queue.is_empty():
			_wait_call_t = OpeningDB.WAIT_CALL_GAP
			var calls: Array = OpeningDB.LINES["wait"]
			_queue.append(str(calls[randi() % calls.size()]))
	else:
		waiting = false
	var crouch := beat in [Beat.SNEAK, Beat.TREAT, Beat.AID]
	# Round 5 video review: she talked and ran off. While a line is being
	# read she stands and turns to the nearest player (the goodbye walk to
	# the desk goes on: by then the lines are done).
	var talking := _talk_t > 0.0 and beat != Beat.HANDOFF
	if _path.is_empty() or waiting or talking:
		move_speed = 0.0
		var look := _face_target
		var listener := _nearest_player_to(global_position)
		if talking and listener:
			look = listener.global_position
		elif waiting or beat in [Beat.GREET, Beat.PEN, Beat.RETURN, Beat.TABLE, Beat.LEAD]:
			look = follower.global_position if follower else look
		elif crouch and patient:
			look = patient.global_position
		# Round 6 video review: she stood right in the camera. Standing, she
		# keeps a step back from the nearest player (islands only).
		if listener and not crouch and not _on_ship_part(global_position):
			var away := global_position - listener.global_position
			away.y = 0.0
			if away.length() < OpeningDB.PERSONAL_DIST and away.length() > 0.01:
				_steer_step(global_position + away.normalized() * 0.8, OpeningDB.WALK_SPEED * 0.5, delta)
				move_speed = 0.0
		if look != Vector3.INF:
			_face_towards(look, delta)
		_stuck_t = 0.0
		_stuck_from = global_position
	else:
		var speed := OpeningDB.WALK_SPEED
		if follower and follower.global_position.distance_to(global_position) < 5.0:
			speed = OpeningDB.HURRY_SPEED
		if crouch and _path.size() == 1 and _flat_d(global_position, _point_of(_path[0])) < 12.0:
			speed = OpeningDB.CREEP_SPEED
		var pt: Dictionary = _path[0]
		var arrived := _scripted_step(_point_of(pt), speed, delta) if bool(pt.ship) else _steer_step(_point_of(pt), speed, delta)
		if arrived:
			_path.pop_front()
	if move_speed > 0.3:
		anim = "crouch" if crouch else "walk"
	elif crouch:
		anim = "crouch"
	elif _wave_t > 0.0:
		anim = "wave"
	elif _talk_t > 0.0:
		anim = "talk"
	else:
		anim = "idle"


## Builds the path for this beat when it changes (or its goal moved).
func _plan() -> void:
	match beat:
		Beat.LEAD, Beat.SNEAK, Beat.TREAT, Beat.AID:
			if patient == null:
				return
			var key := "lead" if beat == Beat.LEAD else "near"
			var dist := OpeningDB.APPROACH_DIST if beat == Beat.LEAD else OpeningDB.APPROACH_DIST - 1.0
			if _path_key != key or _path_anchor.distance_to(patient.global_position) > 3.0:
				_path_key = key
				_path_anchor = patient.global_position
				_route_to(_approach_point(dist), null)
		Beat.RETURN:
			_plan_to_pen()
		Beat.TABLE:
			var table := _table()
			if patient and int(patient.get("treatments")) == 0 and table:
				if _path_key != "table":
					_path_key = "table"
					var spot := _table_spot(table)
					_route_to(spot, _ship().to_local(spot) if _ship() else null)
				return
			if patient and bool(patient.get("in_treatment")):
				return
			_plan_to_pen()
		Beat.PEN:
			var pen: Node3D = patient.get("enclosure") if patient else null
			if pen and _path_key != "pen_in":
				_path_key = "pen_in"
				_pen = pen
				_route_to(pen.to_global(PEN_SPOT), _ship().to_local(pen.to_global(PEN_SPOT)))
		Beat.HANDOFF:
			if _path_key != "desk" and not is_talking():
				_path_key = "desk"
				var ship := _ship()
				var arch: Node3D = ship.get_node_or_null("Archivist") as Node3D if ship else null
				if ship:
					var spot: Vector3 = ship.to_local(arch.global_position) if arch else Vector3(3, 8, -16)
					_route_to(ship.to_global(spot), spot)


## RETURN (and TABLE once treated): walk with the carrier to a free pen, or
## wait by the patient if it was put down on the way.
func _plan_to_pen() -> void:
	var carrier: Node3D = patient.get("carrier") if patient else null
	if carrier == null:
		# Put down somewhere on the way: wait by it.
		if patient and (_path_key != "by_patient" or _path_anchor.distance_to(patient.global_position) > 3.0):
			_path_key = "by_patient"
			_path_anchor = patient.global_position
			_route_to(_approach_point(2.5), _ship_local_if_aboard(patient.global_position))
		return
	if _pen == null or not is_instance_valid(_pen) or (_pen.has_method("patient") and _pen.patient() != null):
		_pen = _free_pen(carrier.global_position)
		_path_key = ""
	if _pen and _path_key != "pen":
		_path_key = "pen"
		_route_to(_pen.to_global(PEN_SPOT), _ship().to_local(_pen.to_global(PEN_SPOT)))


## The treatment table in use (the stand-in in the head room, or the sick
## bay's once built), nearest the patient; null if there is none.
func _table() -> Node3D:
	var best: Node3D = null
	var from := patient.global_position if patient else global_position
	for t in get_tree().get_nodes_in_group("treatment_table"):
		if not t.is_in_group("interactable"):
			continue
		if best == null or (t as Node3D).global_position.distance_to(from) < best.global_position.distance_to(from):
			best = t as Node3D
	return best


## Where she stands by the table: a step from it towards the nearest waypoint.
func _table_spot(table: Node3D) -> Vector3:
	var ship := _ship()
	if ship == null:
		return table.global_position
	var local := ship.to_local(table.global_position)
	var node: Vector3 = ROUTE[_nearest_node(local)]
	var dir := Vector3(node.x - local.x, 0, node.z - local.z)
	if dir.length() < 0.1:
		dir = Vector3.RIGHT
	var spot := local + dir.normalized() * minf(TABLE_STAND, dir.length())
	spot.y = DECK_Y
	return ship.to_global(spot)

## A point `dist` metres from the patient on our side of it, on dry ground.
func _approach_point(dist: float) -> Vector3:
	var at := patient.global_position
	var away := Vector3(global_position.x - at.x, 0, global_position.z - at.z)
	if away.length() < 0.1:
		away = Vector3.BACK
	away = away.normalized()
	for a in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.4, -2.4, PI]:
		var cand := at + away.rotated(Vector3.UP, a) * dist
		var g := _ground_free(cand, at.y)
		if bool(g.ok):
			return Vector3(cand.x, float(g.y), cand.z)
	return at + away * minf(dist, 2.0)


func _follower() -> Node3D:
	if beat in [Beat.RETURN, Beat.TABLE] and patient:
		var carrier: Node3D = patient.get("carrier")
		if carrier:
			return carrier
	return _nearest_player_to(global_position)


## The follower is closer to where we are going than we are.
func _follower_ahead(follower: Node3D) -> bool:
	if _path.is_empty():
		return false
	var goal := _point_of(_path[-1])
	return follower.global_position.distance_to(goal) + 2.0 < global_position.distance_to(goal)


func _free_pen(from: Vector3) -> Node3D:
	var best: Node3D = null
	for pen in get_tree().get_nodes_in_group("enclosure"):
		if pen.has_method("patient") and pen.patient() != null:
			continue
		if best == null or (pen as Node3D).global_position.distance_to(from) < best.global_position.distance_to(from):
			best = pen
	return best


# --- Paths ---------------------------------------------------------------------------------

## Path to `target`; `ship_local` is the same point in ship space when it is aboard.
func _route_to(target: Vector3, ship_local: Variant) -> void:
	_path.clear()
	var ship := _ship()
	var me_on := ship != null and _on_ship_part(global_position)
	if ship_local != null and ship:
		var start := "foot"
		if me_on:
			start = _nearest_node(ship.to_local(global_position))
		else:
			_path.append({"p": ship.to_global(ROUTE["foot"]), "ship": false})
		for n in _graph_path(start, _nearest_node(ship_local)):
			_path.append({"p": ROUTE[n], "ship": true})
		_path.append({"p": ship_local, "ship": true})
	else:
		if me_on:
			for n in _graph_path(_nearest_node(ship.to_local(global_position)), "foot"):
				_path.append({"p": ROUTE[n], "ship": true})
		_path.append({"p": target, "ship": false})


func _point_of(pt: Dictionary) -> Vector3:
	var ship := _ship()
	return ship.to_global(pt.p) if bool(pt.ship) and ship else pt.p


func _nearest_node(local: Vector3) -> String:
	var best := "foot"
	var best_d := INF
	for n in ROUTE:
		var d := (ROUTE[n] as Vector3).distance_to(local)
		if d < best_d:
			best_d = d
			best = n
	return best


## Waypoint names from a to b (breadth first over LINKS).
func _graph_path(a: String, b: String) -> Array[String]:
	var prev := {a: ""}
	var todo: Array[String] = [a]
	while not todo.is_empty():
		var n: String = todo.pop_front()
		if n == b:
			break
		for l in LINKS:
			for i in 2:
				if l[i] == n and not prev.has(l[1 - i]):
					prev[l[1 - i]] = n
					todo.append(l[1 - i])
	var out: Array[String] = []
	if not prev.has(b):
		return out
	var cur := b
	while cur != "":
		out.push_front(cur)
		cur = prev[cur]
	return out


## On the ramp or aboard (walked by waypoints, moved with the ship).
func _on_ship_part(pos: Vector3) -> bool:
	var ship := _ship()
	if ship == null:
		return false
	if ship.has_method("is_aboard_point") and ship.is_aboard_point(pos):
		return true
	var l := ship.to_local(pos)
	return absf(l.x) < 3.2 and l.z > -41.0 and l.z < 60.0 and l.y > 1.9


func _ship_local_if_aboard(pos: Vector3) -> Variant:
	var ship := _ship()
	return ship.to_local(pos) if ship and _on_ship_part(pos) else null


# --- Walking -----------------------------------------------------------------------------------

## Fixed waypoints on the ramp and deck. Returns true on arrival.
func _scripted_step(to: Vector3, speed: float, delta: float) -> bool:
	var pos := global_position
	var flat := Vector3(to.x - pos.x, 0, to.z - pos.z)
	if flat.length() < 0.3:
		return true
	var dir := flat.normalized()
	var step := minf(speed * delta, flat.length())
	var next := pos + dir * step
	var ship := _ship()
	var local := ship.to_local(next)
	if local.z > -19.8 and local.y > 5.0:
		local.y = DECK_Y
		next = ship.to_global(local)
	else:
		var g := _ray(next + Vector3.UP * 1.2, 3.5)
		next.y = float(g.y) if bool(g.hit) else lerpf(pos.y, to.y, step / flat.length())
	global_position = next
	move_speed = speed
	_face_towards(pos + dir, delta)
	return false


## Free walking on an island. Returns true on arrival.
func _steer_step(to: Vector3, speed: float, delta: float) -> bool:
	var pos := global_position
	var flat := Vector3(to.x - pos.x, 0, to.z - pos.z)
	if flat.length() < 0.5:
		move_speed = 0.0
		return true
	var step := minf(speed * delta, flat.length())
	var base := flat.normalized()
	for a in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5, 2.1, -2.1]:
		var ang: float = a * _side
		var dir := base.rotated(Vector3.UP, ang)
		var look := _ground(pos + dir * maxf(step, 0.4), pos.y)
		if not bool(look.ok) or _wall(pos, dir):
			continue
		var g := _ground(pos + dir * step, pos.y)
		if not bool(g.ok):
			continue
		var next := pos + dir * step
		next.y = float(g.y)
		global_position = next
		move_speed = speed
		if ang != 0.0:
			_side = signf(ang)
		_face_towards(pos + dir, delta)
		return false
	move_speed = 0.0
	return false


func _check_stuck(dt: float) -> void:
	if _path.is_empty() or waiting:
		_stuck_t = 0.0
		_stuck_from = global_position
		return
	if global_position.distance_to(_stuck_from) > 0.6:
		_stuck_t = 0.0
		_stuck_from = global_position
		return
	_stuck_t += dt
	if _stuck_t < OpeningDB.STUCK_SECONDS:
		return
	_stuck_t = 0.0
	var pt: Dictionary = _path[0]
	var to := _point_of(pt)
	# Hop to where she was going when nobody sees it, else catch up out of sight.
	if bool(pt.ship) or (bool(_ground_free(to, to.y).ok) and not _seen(to)):
		global_position = _snap(to) if not bool(pt.ship) else to
		_path.pop_front()
	else:
		var f := _follower()
		if f:
			_catch_up(f)
	_stuck_from = global_position


## Puts her a few metres behind `p`, out of this machine's view if possible.
func _catch_up(p: Node3D) -> void:
	if p == null:
		return
	var ship := _ship()
	_path.clear()
	_path_key = ""
	_stuck_t = 0.0
	if ship and ship.is_aboard(p):
		var head: Vector3 = ship.to_global(ROUTE["head"])
		global_position = head if head.distance_to(p.global_position) > 6.0 else ship.to_global(ROUTE["front"])
		_stuck_from = global_position
		return
	var vis := p.get_node_or_null("Visual") as Node3D
	var behind := (vis.global_basis.z if vis else p.global_basis.z)
	behind.y = 0.0
	behind = behind.normalized() if behind.length() > 0.01 else Vector3.BACK
	var fallback := Vector3.INF
	for a in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9, PI]:
		for d in [6.0, 4.0]:
			var cand: Vector3 = p.global_position + behind.rotated(Vector3.UP, a) * d
			var g := _ground_free(cand, p.global_position.y)
			if not bool(g.ok):
				continue
			cand.y = float(g.y)
			if not _seen(cand):
				global_position = cand
				_stuck_from = cand
				return
			if fallback == Vector3.INF:
				fallback = cand
	global_position = fallback if fallback != Vector3.INF else p.global_position + behind * 1.5
	_stuck_from = global_position


## Inside this machine's camera view.
func _seen(point: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam != null and cam.is_position_in_frustum(point + Vector3.UP)


## Ground under `at` for a step from height `from_y`: {ok, y}.
func _ground(at: Vector3, from_y: float) -> Dictionary:
	var g := _ray(Vector3(at.x, from_y + 1.0, at.z), 4.5)
	if not bool(g.hit):
		return {"ok": false, "y": from_y}
	var y: float = g.y
	var ok: bool = y > WATER_Y and (g.normal as Vector3).y > 0.5 and y - from_y < 0.75 and from_y - y < 1.5
	return {"ok": ok, "y": y}


## Any dry, flat-enough ground under `at` near height `near_y` (for placing).
func _ground_free(at: Vector3, near_y: float) -> Dictionary:
	var g := _ray(Vector3(at.x, near_y + 4.0, at.z), 12.0)
	if not bool(g.hit):
		return {"ok": false, "y": near_y}
	var y: float = g.y
	return {"ok": y > WATER_Y and (g.normal as Vector3).y > 0.6 and absf(y - near_y) < 4.0, "y": y}


func _ray(from: Vector3, length: float) -> Dictionary:
	if not is_inside_tree():
		return {"hit": false}
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * length)
	q.exclude = _excl
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return {"hit": false}
	return {"hit": true, "y": (hit.position as Vector3).y, "normal": hit.normal}


func _wall(pos: Vector3, dir: Vector3) -> bool:
	var from := pos + Vector3.UP * 0.6
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 0.7)
	q.exclude = _excl
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and (hit.normal as Vector3).y < 0.5


func _snap(p: Vector3) -> Vector3:
	var g := _ground_free(p, p.y)
	return Vector3(p.x, float(g.y), p.z) if bool(g.ok) else p


## Players, animals, treats and care items aren't ground.
func _refresh_exclusions(delta: float) -> void:
	_excl_t -= delta
	if _excl_t > 0.0:
		return
	_excl_t = 1.0
	_excl.clear()
	for group in ["player", "creature", "wildlife", "treat", "care_item"]:
		for n in get_tree().get_nodes_in_group(group):
			if n is CollisionObject3D:
				_excl.append((n as CollisionObject3D).get_rid())


## Riding along aboard: move with the ship like the deck carries players.
func _follow_ship() -> void:
	var ship := _ship()
	if ship == null:
		return
	var xf := ship.global_transform
	if _ship_xf_known and xf != _last_ship_xf:
		var local := _last_ship_xf.affine_inverse() * global_position
		if _on_ship_part(xf * local):
			global_position = xf * local
			rotation.y += xf.basis.get_euler().y - _last_ship_xf.basis.get_euler().y
	_last_ship_xf = xf
	_ship_xf_known = true


func _face_towards(point: Vector3, delta: float) -> void:
	var to := point - global_position
	if Vector2(to.x, to.z).length() < 0.05:
		return
	var want := atan2(-to.x, -to.z)
	rotation.y = lerp_angle(rotation.y, want, 1.0 - exp(-8.0 * delta))


func _face_now(point: Vector3) -> void:
	var to := point - global_position
	if Vector2(to.x, to.z).length() > 0.05:
		rotation.y = atan2(-to.x, -to.z)


# --- Helpers ------------------------------------------------------------------------------

func _ship() -> Node3D:
	return get_tree().get_first_node_in_group("ship") as Node3D if is_inside_tree() else null


func _local_player() -> Node3D:
	var net := get_node_or_null("/root/Net")
	var p: Node3D = net.local_player() if net else null
	return p if p else get_tree().get_first_node_in_group("player") as Node3D


func _nearest_player_to(point: Vector3) -> Node3D:
	var best: Node3D = null
	for p in get_tree().get_nodes_in_group("player"):
		var n := p as Node3D
		if best == null or n.global_position.distance_to(point) < best.global_position.distance_to(point):
			best = n
	return best


func _players_near(point: Vector3, dist: float) -> bool:
	for p in get_tree().get_nodes_in_group("player"):
		if (p as Node3D).global_position.distance_to(point) < dist:
			return true
	return false


func _flat_d(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## While she exists the ship's own Archivist Wren is hidden and can't be used,
## so there are never two Wrens.
func _hide_ship_wren(hide: bool) -> void:
	var ship := get_tree().get_first_node_in_group("ship") if is_inside_tree() else null
	var arch := ship.get_node_or_null("Archivist") as CollisionObject3D if ship else null
	if arch == null or not is_instance_valid(arch):
		return
	if hide:
		if arch.has_meta("guide_hidden"):
			return
		arch.set_meta("guide_hidden", arch.collision_layer)
		arch.visible = false
		arch.collision_layer = 0
		arch.remove_from_group("interactable")
		arch.process_mode = Node.PROCESS_MODE_DISABLED
	elif arch.has_meta("guide_hidden"):
		# Another guide still here (a client swapping its own for the host's
		# puppet): keep the ship's Wren hidden.
		for g in get_tree().get_nodes_in_group("wren_guide"):
			if g != self and not g.is_queued_for_deletion():
				return
		arch.collision_layer = int(arch.get_meta("guide_hidden"))
		arch.remove_meta("guide_hidden")
		arch.visible = true
		arch.add_to_group("interactable")
		arch.process_mode = Node.PROCESS_MODE_INHERIT


## For Goals: [priority, text, target] while she leads, else [].
func goal() -> Array:
	var hurt := patient if patient and is_instance_valid(patient) else find_patient(get_tree(), true)
	match beat:
		Beat.GREET, Beat.LEAD:
			return [3, "Walk with Wren. She heard something hurt.", self if waiting else null]
		Beat.SNEAK, Beat.TREAT:
			# Round 8 (B1): the marker sits on the hurt animal itself.
			if hurt and hurt.get("carrier") == null and not bool(hurt.get("aided")):
				var sn: String = hurt.species_short_name() if hurt.has_method("species_short_name") else "animal"
				return [3, "The hurt %s is right there. Crouch and creep closer." % sn, hurt]
		Beat.RETURN:
			if hurt and hurt.get("carrier") == null and bool(hurt.get("aided")) and not bool(hurt.get("registered")):
				var pn: String = hurt.species_short_name() if hurt.has_method("species_short_name") else "animal"
				return [2, "Pick up the %s gently, then carry it aboard." % pn, hurt]
			if hurt and hurt.get("carrier") != null and not bool(hurt.get("registered")):
				var short_name: String = hurt.species_short_name() if hurt.has_method("species_short_name") else "animal"
				return [2, "Carry the %s aboard with Wren." % short_name, self]
		Beat.TABLE:
			var table := _table()
			if hurt and table and hurt.get("carrier") != null and int(hurt.get("treatments")) == 0:
				var short_name: String = hurt.species_short_name() if hurt.has_method("species_short_name") else "animal"
				return [2, "Lay the %s on the treatment table first (heals faster)." % short_name, table]
	return []


## The hurt animal the opening is about: a wild, hurt (not healthy) animal
## near the ship, a puffin first. With `any_state`, also one already caught.
static func find_patient(tree: SceneTree, any_state: bool = false) -> Node3D:
	var ship := tree.get_first_node_in_group("ship") as Node3D
	var best: Node3D = null
	var best_d := 200.0
	for c in tree.get_nodes_in_group("creature"):
		if c.get("wild_healthy") == true:
			continue
		if not any_state and (int(c.get("state")) != 0 or bool(c.get("registered")) or c.get("enclosure") != null):
			continue
		var d := (c as Node3D).global_position.distance_to(ship.global_position) if ship else 0.0
		if str(c.get("species_id")) == "puffin":
			d -= 60.0
		if d < best_d:
			best_d = d
			best = c
	return best


# --- Co-op ----------------------------------------------------------------------------------

## Host: what clients need to show her.
func to_net() -> Dictionary:
	var p := global_position
	return {"p": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)], "y": snappedf(rotation.y, 0.01),
		"a": anim, "v": snappedf(move_speed, 0.1), "b": beat, "w": waiting, "s": say_serial, "l": say_line}


## Client: take the host's state.
func net_apply_state(d: Dictionary) -> void:
	var a: Array = d.get("p", [0, 0, 0])
	_net_pos = Vector3(float(a[0]), float(a[1]), float(a[2]))
	_net_yaw = float(d.get("y", 0.0))
	if not _net_has:
		global_position = _net_pos
		rotation.y = _net_yaw
		_heard = int(d.get("s", 0)) - 1
	_net_has = true
	anim = str(d.get("a", "idle"))
	move_speed = float(d.get("v", 0.0))
	var new_beat := int(d.get("b", 0))
	if new_beat != beat and new_beat in DONE_BEATS:
		_forget_old_lines()
	beat = new_beat
	waiting = bool(d.get("w", false))
	say_line = str(d.get("l", ""))
	say_serial = int(d.get("s", 0))


func _puppet_step(delta: float) -> void:
	if not _net_has:
		return
	if global_position.distance_to(_net_pos) > 8.0:
		global_position = _net_pos
	else:
		global_position = global_position.lerp(_net_pos, 1.0 - exp(-10.0 * delta))
	rotation.y = lerp_angle(rotation.y, _net_yaw, 1.0 - exp(-10.0 * delta))
	_puppet_t -= delta
	if _puppet_t <= 0.0:
		_puppet_t = 0.5
		var hurt := find_patient(get_tree(), true)
		patient = hurt


## Host: the "guide" section ({} when there is no guide).
static func net_state(tree: SceneTree) -> Dictionary:
	for g in tree.get_nodes_in_group("wren_guide"):
		if not bool(g.get("puppet")) and not bool(g.get("_finished")) and not g.is_queued_for_deletion():
			return g.to_net()
	return {}


## Client: build, update or remove the puppet.
static func net_apply(tree: SceneTree, v: Variant) -> void:
	var d: Dictionary = v if v is Dictionary else {}
	var have: Node3D = null
	for g in tree.get_nodes_in_group("wren_guide"):
		if bool(g.get("puppet")) and not g.is_queued_for_deletion():
			have = g
	if d.is_empty():
		if have:
			have.queue_free()
		return
	if have == null:
		var world := tree.current_scene
		if world == null:
			return
		have = (load(SELF_PATH) as GDScript).new()
		have.set("puppet", true)
		have.name = "WrenGuide"
		world.add_child(have)
	have.net_apply_state(d)
