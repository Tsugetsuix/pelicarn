extends Node
## Guided first hour (autoload "Tutorial"). Saved by SaveGame (to_dict/from_dict).
##
## The tutorial never blocks anything: it watches the game's state and shows
## short hint cards (drawn by the HUD) that tick off as you do things.
##
## STEPS is the guided first rescue, in order. Each step is plain data:
##   id      unique name (saved, so don't rename lightly)
##   title   short heading on the hint card
##   text    one or two short sentences. {action} is replaced by the key bound
##           to that input action (e.g. {interact} -> E), {move} by the move keys.
##   done    name of a function in this file that returns true once the step is
##           done. Functions also return true once the game is *past* the step,
##           so loading a save or doing things out of order just moves on.
##   say     optional [speaker, line] the crew says when the step starts.
##   progress optional function name returning "1/2"-style progress text.
##   target  optional function name returning a Node3D for the objective
##           marker (otherwise the marker follows Goals.target_point).
##   hold    optional seconds the card stays before it can complete (reward cards).
## To add or swap a step: add a dictionary here and a `_done_<name>` function.
##
## TIPS are one-off cards shown the first time they become relevant
## (id, title, text, when = function name).

signal step_started(step: Dictionary)
signal step_completed(step: Dictionary)
signal tip_requested(tip: Dictionary)
## A crew member says something, without opening a dialogue box.
signal chatter(speaker: String, line: String)
signal finished

const INTRO := [
	["Archivist Wren", "Ahoy, new hand! Welcome to Pelicarn, the flying archive. I'm Wren."],
	["Archivist Wren", "We fly from island to island, patch up injured wild creatures and send them home."],
	["Archivist Wren", "And every creature we help teaches us something for the archive."],
	["Archivist Wren", "The lookout spotted a hurt puffin on this beach. Let's go and find it!"],
]

const STEPS := [
	{"id": "move", "title": "Find your feet", "text": "Walk with {move} and look around with the mouse.",
		"done": "_done_move"},
	{"id": "jump", "title": "Hop to it", "text": "Jump with {jump}. Hold {sprint} to run.",
		"done": "_done_jump"},
	{"id": "find", "title": "An injured puffin", "text": "Follow the marker to the injured puffin. It's skittish!",
		"done": "_done_find", "say": ["Archivist Wren", "Can you hear it? Over by the rocks, along the beach!"]},
	{"id": "pick_up", "title": "Gently does it", "text": "Hold {crouch} to sneak up slowly, then press {interact} to scoop it up.",
		"done": "_done_pick_up"},
	{"id": "to_wren", "title": "Bring it aboard", "text": "Carry it up Pelicarn's beak to Wren. Press {interact} to talk.",
		"done": "_done_to_wren", "say": ["Archivist Wren", "Up the beak ramp, I'm in the head room. Mind the steps!"]},
	{"id": "enclosure", "title": "A safe place", "text": "Put the basket down inside an enclosure on deck with {interact}.",
		"done": "_done_enclosure", "say": ["Archivist Wren", "The enclosures are behind the mast. Any free one will do."]},
	{"id": "feed", "title": "Dinner time", "text": "Take food from the pantry crate by the pen and put it in the feeding bowl.",
		"done": "_done_feed", "say": ["Archivist Wren", "Hungry patients heal slowly. Not sure what it eats? Tab opens the archive."]},
	{"id": "clues", "title": "Be a detective", "text": "Look for sparkles on the island and press {interact} to take field notes.",
		"done": "_done_clues", "progress": "_progress_clues",
		"say": ["Archivist Wren", "We don't know everything puffins need yet. The island will tell us, if we look."]},
	{"id": "stations", "title": "Make it feel at home", "text": "Fix what its bubble shows: a nook kit from Nell's store, a bucket from the pump, the lamp dial. {open_archive} shows your notes.",
		"done": "_done_stations", "progress": "_progress_stations"},
	{"id": "sleep", "title": "Rest and recover", "text": "Patients heal overnight. Sleep in the hammock on deck.",
		"done": "_done_sleep", "target": "_target_hammock", "say": ["Nell", "Long day? The hammock by the helm is the comfiest spot on the ship."]},
	{"id": "care", "title": "Every day counts", "text": "Feed it each day and watch its mood. When it's ready, it'll say so.",
		"done": "_done_care", "progress": "_progress_care",
		"say": ["Archivist Wren", "Good morning! Look how much perkier it is. A few more days of care."]},
	{"id": "release", "title": "Going home", "text": "Carry it back to the beach where you found it and press {interact}.",
		"done": "_done_release", "say": ["Archivist Wren", "It's ready! Take it home, back where you found it."]},
	{"id": "reward", "title": "Rescue complete!", "text": "You earned supplies and reputation. Spend them at Nell's workbench.",
		"done": "_done_reward", "hold": 9.0,
		"say": ["Archivist Wren", "Our first entry together! I think you're going to fit right in."]},
]

const TIPS := [
	{"id": "archive", "title": "Your archive", "text": "Press {open_archive} any time to read what you've learned.",
		"when": "_tip_archive"},
	{"id": "wait", "title": "In a hurry?", "text": "{time_skip} waits one hour. Some clues only show at certain times.",
		"when": "_tip_wait"},
	{"id": "night", "title": "Night falls", "text": "Creatures sleep and some clues come out. The hammock skips to morning.",
		"when": "_tip_night"},
	{"id": "workbench", "title": "Nell's workbench", "text": "Turn supplies into upgrades: new rooms, tools and seas. Back of the deck.",
		"when": "_tip_workbench"},
	{"id": "gather", "title": "Gathering", "text": "Driftwood, honey and salvage can be collected once a day for supplies.",
		"when": "_tip_gather"},
	{"id": "crew", "title": "Crew jobs", "text": "Your crewmates have daily jobs. Talk to them: jobs pay supplies.",
		"when": "_tip_crew"},
	{"id": "helm", "title": "The helm", "text": "Take the helm to open the world map and fly to other islands.",
		"when": "_tip_helm"},
]

## Seconds between two tip cards.
const TIP_GAP := 25.0
## How many clue spots the first rescue asks you to find.
const CLUES_NEEDED := 2

var index: int = 0
var done_ids: Array = []
var tips_seen: Array = []
var skipped: bool = false
## Seconds played (for showing the controls line in the first minutes).
var play_time: float = 0.0

var _moved: float = 0.0
var _looked: float = 0.0
var _jumped: bool = false
var _step_time: float = 0.0
var _tip_cooldown: float = 8.0
var _tick: float = 0.0
## Seconds since a world scene appeared: lets a save load before we look.
var _world_time: float = 0.0
var _world_id: int = 0
var _caught_up: bool = false
var _last_player_pos := Vector3.INF
var _intro_said: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func reset() -> void:
	index = 0
	done_ids = []
	tips_seen = []
	skipped = false
	play_time = 0.0
	_moved = 0.0
	_looked = 0.0
	_jumped = false
	_step_time = 0.0
	_tip_cooldown = 8.0
	_caught_up = false
	_world_time = 0.0
	_intro_said = false


func to_dict() -> Dictionary:
	return {"index": index, "done": done_ids, "tips": tips_seen, "skipped": skipped, "play_time": play_time}


func from_dict(d: Dictionary) -> void:
	reset()
	done_ids = d.get("done", [])
	tips_seen = d.get("tips", [])
	skipped = d.get("skipped", false)
	play_time = float(d.get("play_time", 0.0))
	index = clampi(int(d.get("index", 0)), 0, STEPS.size())
	_intro_said = index > 0
	_caught_up = false


# --- Public -----------------------------------------------------------------

## True while the guided first rescue is still running.
func is_active() -> bool:
	return not skipped and index < STEPS.size()


## The step being taught, or {} when the tutorial is over.
func current_step() -> Dictionary:
	return STEPS[index] if is_active() else {}


## Progress text for the current step ("1/2"), or "".
func current_progress() -> String:
	var step := current_step()
	if step.has("progress") and _world() != null:
		return str(call(step.progress))
	return ""


## Where the objective marker should point for this step, or null to let
## Goals decide.
func target_point() -> Variant:
	var step := current_step()
	if step.has("target") and _world() != null:
		var n = call(step.target)
		if n is Node3D and is_instance_valid(n) and n.is_inside_tree():
			return n.global_position
	return null


func skip() -> void:
	if skipped:
		return
	skipped = true
	Events.notify("Tutorial skipped. The goal line and the archive (Tab) still show what to do next.")
	finished.emit()


func step_ids() -> Array:
	return STEPS.map(func(s): return s.id)


# --- Watching the game --------------------------------------------------------

func _world() -> Node:
	var scene := get_tree().current_scene
	return scene if scene and scene.is_in_group("world") else null


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player")


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_looked += event.relative.length() * 0.003
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F1 \
			and is_active() and _world() != null:
		skip()


func _process(delta: float) -> void:
	var world := _world()
	if world == null:
		_world_time = 0.0
		return
	if world.get_instance_id() != _world_id:
		_world_id = world.get_instance_id()
		_world_time = 0.0
		_caught_up = false
		_last_player_pos = Vector3.INF
	_world_time += delta
	if not Events.ui_open:
		play_time += delta
	_track_player(delta)
	# Let SaveGame load the world first.
	if _world_time < 0.6:
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.2
	if not _caught_up:
		_catch_up()
	_update_steps(0.2)
	_update_tips(0.2)


func _track_player(_delta: float) -> void:
	var p := _player()
	if p == null:
		return
	var move := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down") if InputMap.has_action("look_left") else Vector2.ZERO
	_looked += look.length() * _delta * 2.0
	if _last_player_pos != Vector3.INF and move.length() > 0.1 and not Events.ui_open:
		var step := p.global_position - _last_player_pos
		step.y = 0.0
		if step.length() < 2.0:
			_moved += step.length()
	_last_player_pos = p.global_position
	if Input.is_action_just_pressed("jump") and not Events.ui_open:
		_jumped = true


## A save that is already past some steps (or past the whole first rescue)
## skips them quietly.
func _catch_up() -> void:
	_caught_up = true
	if not is_active():
		return
	if _rescued_any() and index < STEPS.size():
		for s in STEPS:
			if s.id not in done_ids:
				done_ids.append(s.id)
		index = STEPS.size()
		return
	while index < STEPS.size() and not STEPS[index].has("hold") and call(STEPS[index].done):
		if STEPS[index].id not in done_ids:
			done_ids.append(STEPS[index].id)
		index += 1
	if index == 0 and not _intro_said:
		# A fresh start: Wren says hello.
		_say_intro()
	elif index > 0:
		_intro_said = true
	_step_time = 0.0
	if is_active():
		step_started.emit(STEPS[index])


func _say_intro() -> void:
	_intro_said = true
	for i in INTRO.size():
		get_tree().create_timer(0.5 + i * 4.2, false).timeout.connect(func() -> void:
			if _world() != null:
				chatter.emit(INTRO[i][0], INTRO[i][1]))


func _update_steps(dt: float) -> void:
	if not is_active():
		return
	_step_time += dt
	var completed := []
	while is_active():
		var step: Dictionary = STEPS[index]
		if _step_time < float(step.get("hold", 0.0)) or not call(step.done):
			break
		completed.append(step)
		if step.id not in done_ids:
			done_ids.append(step.id)
		index += 1
		_step_time = 0.0
		# Steps the player skipped past complete together; check the next too.
	if completed.is_empty():
		return
	step_completed.emit(completed[-1])
	_play("discovery")
	if not is_active():
		finished.emit()
		return
	var next: Dictionary = STEPS[index]
	step_started.emit(next)
	if next.has("say"):
		var say: Array = next.say
		get_tree().create_timer(1.2, false).timeout.connect(func() -> void: chatter.emit(say[0], say[1]))


func _update_tips(dt: float) -> void:
	_tip_cooldown -= dt
	if _tip_cooldown > 0.0 or Events.ui_open or skipped:
		return
	for tip in TIPS:
		if tip.id in tips_seen:
			continue
		if call(tip.when):
			tips_seen.append(tip.id)
			_tip_cooldown = TIP_GAP
			tip_requested.emit(tip)
			_play("open")
			return


func _play(sound: String) -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio == null:
		return
	if sound == "discovery" and audio.has_method("play_stinger"):
		audio.play_stinger("discovery")
	elif audio.has_method("play_ui"):
		audio.play_ui(sound)


# --- Game state helpers ---------------------------------------------------------

func _creatures() -> Array:
	return get_tree().get_nodes_in_group("creature")


func _rescued_any() -> bool:
	var progress := get_node_or_null("/root/Progress")
	if progress and progress.released_count() > 0:
		return true
	var archive := get_node_or_null("/root/Archive")
	if archive:
		for id in archive.data:
			if int(archive.data[id].get("rescues", 0)) > 0:
				return true
	return false


## The creature the tutorial is about: the most advanced one.
func _patient() -> Node:
	var best: Node = null
	var best_rank := -1
	for c in _creatures():
		var rank := 0
		if c.registered:
			rank = 1
		if c.enclosure != null:
			rank = 2 + int(c.state)
		if rank > best_rank:
			best_rank = rank
			best = c
	return best


func _any(f: Callable) -> bool:
	return _creatures().any(f)


func _in_care(c) -> bool:
	return c.state != 0 or c.enclosure != null


# --- Step checks (true once the step is done or the game is past it) ----------------

func _done_move() -> bool:
	return (_moved > 5.0 and _looked > 0.6) or _moved > 14.0 or _done_find()


func _done_jump() -> bool:
	return _jumped or _done_find()


func _done_find() -> bool:
	var p := _player()
	if p and _any(func(c): return c.state == 0 and not c.registered and c.global_position.distance_to(p.global_position) < 5.0):
		return true
	return _done_pick_up()


func _done_pick_up() -> bool:
	return _any(func(c): return c.carrier != null or c.registered) or _done_to_wren()


func _done_to_wren() -> bool:
	return _any(func(c): return c.registered) or _done_enclosure()


func _done_enclosure() -> bool:
	return _any(func(c): return _in_care(c)) or _rescued_any()


func _done_feed() -> bool:
	return _any(func(c): return _in_care(c) and (c.fed_today or c.recovery > 0.0)) or _rescued_any()


func _clue_counts() -> Array:
	var c := _patient()
	var archive := get_node_or_null("/root/Archive")
	if c == null or archive == null:
		return [0, CLUES_NEEDED]
	var found := 0
	var findable := 0
	for need_id in SpeciesDB.need_ids(c.species_id):
		if SpeciesDB.need(c.species_id, need_id).get("known_at_start", false):
			continue
		findable += 1
		if archive.has_note(c.species_id, need_id) or archive.knows(c.species_id, need_id):
			found += 1
	return [found, mini(CLUES_NEEDED, findable)]


func _progress_clues() -> String:
	var n := _clue_counts()
	return "%d/%d" % [mini(n[0], n[1]), n[1]]


func _done_clues() -> bool:
	var n := _clue_counts()
	return n[0] >= n[1] or _done_care()


func _stations_counts() -> Array:
	var c := _patient()
	if c == null or c.enclosure == null:
		return [0, 1]
	var archive := get_node_or_null("/root/Archive")
	var met: Array = c.needs_met()
	var have := 0
	var want := 0
	for need_id in SpeciesDB.need_ids(c.species_id):
		var need: Dictionary = SpeciesDB.need(c.species_id, need_id)
		if need.setting == "food":
			continue
		if archive and (archive.has_note(c.species_id, need_id) or archive.knows(c.species_id, need_id)):
			want += 1
			if need_id in met:
				have += 1
	return [have, maxi(want, 1)]


func _progress_stations() -> String:
	var n := _stations_counts()
	return "%d/%d" % n


func _done_stations() -> bool:
	var n := _stations_counts()
	return n[0] >= n[1] or _done_sleep()


func _done_sleep() -> bool:
	return _any(func(c): return _in_care(c) and c.recovery > 0.0) or _done_care()


func _progress_care() -> String:
	var c := _patient()
	return "%d%%" % int(c.recovery) if c and _in_care(c) else ""


func _done_care() -> bool:
	return _any(func(c): return c.state == 2) or _rescued_any()


func _done_release() -> bool:
	return _rescued_any()


func _done_reward() -> bool:
	return true


func _target_hammock() -> Node3D:
	var ship := get_tree().get_first_node_in_group("ship")
	return ship.get_node_or_null("Hammock") if ship else null


# --- Tip checks ---------------------------------------------------------------------

func _past(step_id: String) -> bool:
	return step_id in done_ids or not is_active()


func _tip_archive() -> bool:
	return _past("to_wren")


func _tip_wait() -> bool:
	return _past("feed")


func _tip_night() -> bool:
	return GameClock.is_night() and _past("move")


func _tip_workbench() -> bool:
	return _past("reward") or not get_node("/root/Progress").affordable_upgrade().is_empty()


func _tip_gather() -> bool:
	if not _past("reward"):
		return false
	var p := _player()
	for n in get_tree().get_nodes_in_group("interactable"):
		if n.get("spot_id") != null and p and n.global_position.distance_to(p.global_position) < 10.0:
			return true
	return false


func _tip_crew() -> bool:
	return _past("reward") and get_node("/root/Progress").crew_with_open_job() != ""


func _tip_helm() -> bool:
	if _past("reward"):
		return true
	var p := _player()
	var ship := get_tree().get_first_node_in_group("ship")
	var helm: Node3D = ship.get_node_or_null("Helm") if ship else null
	return p != null and helm != null and _past("enclosure") and helm.global_position.distance_to(p.global_position) < 4.0
