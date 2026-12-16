extends Node3D
## Daily offers. Only the host runs the clock and scores individual strokes.
## Durations, rewards, reach slack and odds are guesses until playtesting.

const SECONDS := 12.0
const STATIONS := {
	"coal": Vector3(7.05, 8, 32.1),
	"bellows": Vector3(-7.12, 8, 4.5),
	"patch": Vector3(7.12, 8, 3.35),
}
const TITLES := {"coal": "Shovel coal", "bellows": "Pump the bellows",
	"patch": "Patch the steam pipe", "catch": "Catch the patient"}
const Walk := preload("res://scripts/care/deck_walk.gd")

var save_key := "deck_jobs"
var day := 0
var offers: Array[String] = []
var done: Array[String] = []
var rounds: Dictionary = {}
var escape_pen := ""
var walking: Array[String] = []
var poses: Dictionary = {}
var received_at := 0
var talk: Dictionary = {}
var ui: CanvasLayer
@onready var ship: Node3D = get_parent()


func _ready() -> void:
	add_to_group("deck_jobs")
	add_to_group("saved_section")
	for id: String in STATIONS:
		var spot: Node3D = load("res://scripts/ship/chore_station.gd").new()
		spot.name = id
		spot.position = STATIONS[id]
		spot.rotation.y = signf(-spot.position.x) * PI / 2
		add_child(spot)
	var tree := get_tree()
	Net.register_section(save_key, func() -> Variant:
		var jobs := tree.get_first_node_in_group("deck_jobs")
		return jobs.snapshot() if jobs else {},
		func(v: Variant) -> void:
			var jobs := tree.get_first_node_in_group("deck_jobs")
			if jobs:
				jobs.apply_snapshot(v))


func reset() -> void:
	from_dict({})


func to_dict() -> Dictionary:
	return {"day": day, "offers": offers.duplicate(), "done": done.duplicate(), "pen": escape_pen, "talk": talk.duplicate(true)}


func from_dict(data: Dictionary) -> void:
	walking.clear()
	day = int(data.get("day", 0))
	offers.assign(data.get("offers", []))
	done.assign(data.get("done", []))
	escape_pen = str(data.get("pen", ""))
	talk = data.get("talk", {}).duplicate(true)
	for log: Dictionary in talk.values():
		log.day = int(log.day)
	rounds.clear() # Never restore a peer or a half-played turn.


func snapshot() -> Dictionary:
	var data := to_dict()
	data.rounds = rounds.duplicate(true)
	data.walking = walking.duplicate()
	data.poses = {}
	for pen: Node3D in get_tree().get_nodes_in_group("enclosure"):
		var c: Node3D = pen.patient()
		if c and c.has_meta("on_deck_walk"):
			data.poses[str(pen.name)] = [c.get_meta("on_deck_walk"), c.care_mood._off]
	return data


func apply_snapshot(data: Dictionary) -> void:
	from_dict(data)
	rounds = data.get("rounds", {})
	walking.assign(data.get("walking", []))
	poses = data.get("poses", {})
	received_at = Time.get_ticks_msec()


## Between snapshots the needle should sweep, not skip the whole green band.
func display_time(r: Dictionary) -> float:
	var extra := 0.0 if multiplayer.is_server() else clampf((Time.get_ticks_msec() - received_at) / 1000.0, 0, 0.3)
	return float(r.get("t", 0.0)) + extra


func roll(today: int) -> void:
	if not multiplayer.is_server() or today < 2 or today == day or Tutorial.guide_leading():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("deck/%d" % today)
	# Always something usable at the berth, even without rooms or a patient.
	var main := "coal" if rng.randi_range(0, 1) == 0 else "patch"
	if main in offers and not ("coal" in offers and "patch" in offers):
		main = "patch" if main == "coal" else "coal"
	var extras: Array[String] = [""]
	if "coal" not in offers or "patch" not in offers:
		extras.append("patch" if main == "coal" else "coal")
	if "bellows" not in offers:
		extras.append_array(["bellows", "bellows"])
	for id: String in UpgradesDB.JOBS:
		if Progress.crew_has_joined(id) and id not in offers and Progress.job(id).state in ["none", "done"]:
			extras.append(id)
	for c: Node in get_tree().get_nodes_in_group("creature"):
		if Walk.fit(c) and "catch" not in offers:
			extras = ["catch"] # Short window before release. Make the most of it.
			break
	day = today
	done.clear()
	rounds.clear()
	escape_pen = ""
	offers = [main]
	var extra := extras[rng.randi_range(0, extras.size() - 1)]
	if extra != "":
		offers.append(extra)


func open(id: String) -> bool:
	return id in offers and id not in done and day == GameClock.day and not Tutorial.guide_leading() \
		and (id != "bellows" or ship.traveling or ship.is_flying_free() or id in rounds)


func available(id: String, player: Node3D) -> bool:
	if not open(id) or id in rounds or player.carried != null or not ship.is_aboard(player):
		return false
	var peer := player.get_multiplayer_authority()
	for turn: Dictionary in rounds.values():
		if turn.peer == peer:
			return false
	return ship.flight.pilot_peer != peer


func begin(id: String, player: Node3D, spot: Node3D) -> void:
	if not multiplayer.is_server() or not available(id, player) or not Net._in_reach(player, spot):
		return
	rounds[id] = {"peer": player.get_multiplayer_authority(), "t": 0.0, "hits": 0, "last": -1.0,
		"loaded": false, "aim": 0, "beat": -1, "at": ship.to_local(spot.global_position)}
	Net.push_now()


func _near(turn: Dictionary, player: Node3D) -> bool:
	return player != null and player.carried == null and ship.is_aboard(player) \
		and ship.to_local(player.global_position).distance_to(turn.at) <= player.reach + 0.85


func _process(delta: float) -> void:
	if multiplayer.is_server():
		roll(GameClock.day)
		walking.clear()
		if day >= 2 and not Tutorial.guide_leading():
			for pen: Node3D in get_tree().get_nodes_in_group("enclosure"):
				if Walk.ready(pen.patient()) and Walk.stroll(pen) != Vector3.ZERO:
					walking.append(str(pen.name))
		if open("catch") and escape_pen == "":
			for c: Node in get_tree().get_nodes_in_group("creature"):
				if Walk.ready(c):
					escape_pen = str(c.enclosure.name)
					break
		for id: String in rounds.keys():
			var turn: Dictionary = rounds[id]
			if not open(id) or not _near(turn, Net.player_for_peer(turn.peer)) or (id == "catch" and not escaped()):
				rounds.erase(id)
				continue
			turn.t += delta
			if turn.t >= SECONDS:
				var reward := 3 if turn.hits >= 5 else 2
				rounds.erase(id)
				if turn.last < 0:
					continue # Nobody tried a stroke. Leave the offer open.
				done.append(id)
				Progress.add_supplies(reward)
				Audio.play_sfx("heart_chime", ship.to_global(turn.at))
				Net.push_now()
	if is_instance_valid(ui):
		if not rounds.has(ui.job) or rounds[ui.job].peer != Net.local_peer_id():
			ui.close()
			ui = null
	elif not Events.ui_open and Net.local_player():
		for id: String in rounds:
			if rounds[id].peer == Net.local_peer_id():
				ui = load("res://scripts/ui/chore_strip.gd").new()
				ui.job = id
				add_child(ui)
				break


func move_hand(id: String, key: int) -> void:
	if multiplayer.is_server():
		stroke(Net.local_peer_id(), id, key)
	else:
		_request_stroke.rpc_id(1, id, key)


@rpc("any_peer", "call_remote", "reliable")
func _request_stroke(id: String, key: int) -> void:
	if multiplayer.is_server():
		stroke(multiplayer.get_remote_sender_id(), id, key)


## 0..3 = DirInput, 4 = use, 5 = leave. Clients never send time, score or pay.
func stroke(peer: int, id: String, key: int) -> void:
	if not multiplayer.is_server() or not rounds.has(id) or key < 0 or key > 5:
		return
	var r: Dictionary = rounds[id]
	if r.peer != peer or not _near(r, Net.player_for_peer(peer)) or not open(id):
		return
	if key == 5:
		rounds.erase(id)
		Net.push_now()
		return
	var t: float = r.t
	if t - r.last < 0.18:
		return
	r.last = t
	var beat := int(t / 1.5)
	match id:
		"coal":
			if key == 2:
				r.loaded = true
			elif key == 0 and r.loaded:
				r.loaded = false
				if coal_phase(t) >= 0.47:
					r.hits += 1
		"bellows":
			if key in [2, 4] and absf(pressure(t)) < 0.46:
				r.hits += 1
		"patch":
			if key < 4:
				r.aim = key
			elif key == 4 and r.aim == leak(beat) and r.beat != beat:
				r.hits += 1
				r.beat = beat
		"catch":
			if key in [1, 3]:
				r.aim = clampi(r.aim + (1 if key == 1 else -1), -2, 2)
			elif key == 4 and absf(r.aim - scamper(t)) < 0.85 and r.beat != beat:
				r.hits += 1
				r.beat = beat
	Net.push_now()


func coal_phase(t: float) -> float:
	# A different pace on return visits. The gauge and scoring share one clock.
	return fmod(t / (1.3 + 0.1 * (day % 5)), 1.0)


func pressure(t: float) -> float:
	return cos(t * PI / (0.78 + 0.04 * (day % 5)))


func leak(beat: int) -> int:
	return [1, 3, 0, 2, 3, 1, 2, 0][(beat + day) % 8]


static func scamper(t: float) -> float:
	return 1.85 * sin(t * 1.65)


func escaped() -> Node3D:
	if escape_pen == "" or not open("catch"):
		return null
	var pen := ship.get_node_or_null(escape_pen)
	var c: Node3D = pen.patient() if pen else null
	# Let a scoop that started just before bedtime finish.
	return c if Walk.ready(c) or ("catch" in rounds and Walk.fit(c)) else null


func walk_patient(mood: Node, pen: Node3D, delta: float) -> bool:
	var c: Node3D = mood.creature
	if not multiplayer.is_server() and pen and poses.has(str(pen.name)):
		# A late joiner can already be several metres behind the host's walk.
		var pose: Array = poses[str(pen.name)]
		if not c.has_meta("on_deck_walk") or mood._off.distance_to(pose[1]) > 0.65:
			c.set_meta("on_deck_walk", pose[0])
			mood._off = pose[1]
	var out := pen != null and pen.name == escape_pen and escaped() == c
	var t: float = display_time(rounds.catch) if "catch" in rounds else Progress.clock_hours() * 50.0
	var goal := Vector3(-scamper(t) * 0.58, 0, -7.3) if out else Vector3.ZERO
	if not out and pen and pen.name in walking and Walk.ready(c) and not ("catch" in done and pen.name == escape_pen):
		goal = Walk.stroll(pen)
	return Walk.step(mood, pen, delta, goal, self if out else null)
