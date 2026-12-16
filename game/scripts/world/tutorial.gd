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
##   hesitate optional seconds before its key hint shows (default HudTutorial.HESITATE).
##   solo    true: "say" is only said when Wren isn't walking with you (the
##           guided opening's Wren speaks for herself then).
## To add or swap a step: add a dictionary here and a `_done_<name>` function.
##
## TIPS are one-off cards shown the first time they become relevant
## (id, title, text, when = function name).
##
## The guided opening: on the host, while the first rescue is still ahead,
## Archivist Wren walks it with you (scripts/npc/wren_guide.gd, lines and
## numbers in OpeningDB). This autoload starts her (`_update_guide`), removes
## her on skip, and registers her Net section "guide" so clients see her.

signal step_started(step: Dictionary)
signal step_completed(step: Dictionary)
signal tip_requested(tip: Dictionary)
## A crew member says something, without opening a dialogue box.
signal chatter(speaker: String, line: String)
signal finished

const GuideScript := preload("res://scripts/npc/wren_guide.gd")

## The first hour only points the way; it doesn't hand you the answers.
## Catching tips and the like come as TIPS after you've had a go yourself.
const STEPS := [
	{"id": "move", "title": "Find your feet", "text": "{move} walk    {look} look    {jump} jump    {sprint} run",
		"done": "_done_move"},
	{"id": "find", "title": "Something's hurt", "text": "Walk with Wren and find the hurt animal.",
		"done": "_done_find", "progress": "_progress_find"},
	{"id": "sneak", "title": "Creep up", "text": "{crouch} crouch and creep closer",
		"done": "_done_sneak", "when": "_when_near_hurt", "hesitate": 3.0},
	{"id": "treat", "title": "A little treat", "text": "{toss} toss a treat near it",
		"done": "_done_treat", "when": "_when_near_hurt", "hesitate": 3.0},
	{"id": "pick_up", "title": "First aid", "text": "{interact} help it, gently",
		"done": "_done_pick_up", "when": "_when_near_hurt", "hesitate": 4.0},
	{"id": "to_wren", "title": "Bring it aboard", "text": "Carry it up Pelicarn's beak ramp.",
		"done": "_done_to_wren", "solo": true, "say": ["Archivist Wren", "Got one? Up the beak ramp, I'm in the head room!"]},
	{"id": "enclosure", "title": "A safe place", "text": "{interact} put it down inside a pen on deck",
		"done": "_done_enclosure", "when": "_when_pen_next"},
	{"id": "feed", "title": "Dinner time", "text": "Take food from the pantry crate, choose it yourself, and put it in the feeding bowl.",
		"done": "_done_feed"},
	{"id": "clues", "title": "Watch and learn", "text": "What does it need? Sit quietly near wild ones of its kind and watch them eat, shelter, bathe and sleep.",
		"done": "_done_clues", "progress": "_progress_clues", "solo": true,
		"say": ["Archivist Wren", "Its friends out there know best. Watch them, and your notebook fills itself."]},
	{"id": "stations", "title": "Make it feel at home", "text": "{open_archive} your notebook shows what you have learned",
		"done": "_done_stations", "progress": "_progress_stations"},
	{"id": "release", "title": "Going home", "text": "{interact} set it free anywhere on its island",
		"done": "_done_release", "when": "_when_ready"},
	{"id": "reward", "title": "Rescue complete!", "text": "Supplies and reputation build the ship. Now: find every creature there is.",
		"done": "_done_reward", "hold": 9.0,
		"say": ["Archivist Wren", "Our first patient home! Now, how many creatures are out there, I wonder?"]},
]

const TIPS := [
	{"id": "archive", "title": "Your notebook", "text": "{open_archive} your field notebook",
		"when": "_tip_archive"},
	{"id": "wait", "title": "In a hurry?", "text": "{time_skip} wait an hour (a few times a day): animals do different things at different times",
		"when": "_tip_wait"},
	{"id": "lantern", "title": "A dark night", "text": "{lantern} light your lantern: you'll make out animals from further away",
		"when": "_tip_lantern"},
	{"id": "night", "title": "Night falls", "text": "Night: some animals sleep, others wake. The hammock skips to morning.",
		"when": "_tip_night"},
	{"id": "cabin", "title": "Your cabin", "text": "{interact} on your blanket, pennant, rug, lamp or plant to make your cabin yours",
		"when": "_tip_cabin"},
	{"id": "workbench", "title": "Nell's workbench", "text": "Nell's workbench turns supplies into rooms, tools and new seas",
		"when": "_tip_workbench"},
	{"id": "forage", "title": "Living off the land", "text": "{interact} on bushes, herbs, rock pools and fishing spots: fresh food heals faster, herbs help Ada",
		"when": "_tip_forage"},
	{"id": "helm", "title": "The helm", "text": "{interact} take the helm    {helm_map} map and autopilot",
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
## Wren walks the first rescue with you (the guided opening). Off by default
## in `--script` test runs, so other tests keep the ship's own Wren; tests of
## the opening switch it on.
var guide_enabled: bool = not ("--script" in OS.get_cmdline_args())
## The opening is over (or not needed) in this world: don't start Wren again.
var _guide_closed: bool = false
## Someone crept up on / tossed a treat near the hurt animal (opening steps).
var _sneaked: bool = false
var _treated: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_register_net.call_deferred()


## Co-op: clients see the host's Wren (Net is loaded after this autoload).
func _register_net() -> void:
	var net := get_node_or_null("/root/Net")
	if net and net.has_method("register_section"):
		net.register_section("guide", func() -> Variant: return GuideScript.net_state(get_tree()),
			func(v: Variant) -> void: GuideScript.net_apply(get_tree(), v))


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
	_sneaked = false
	_treated = false
	_guide_closed = false
	_remove_guides()


func to_dict() -> Dictionary:
	return {"index": index, "done": done_ids, "tips": tips_seen, "skipped": skipped, "play_time": play_time}


func from_dict(d: Dictionary) -> void:
	reset()
	done_ids = d.get("done", [])
	tips_seen = d.get("tips", [])
	skipped = d.get("skipped", false)
	play_time = float(d.get("play_time", 0.0))
	index = clampi(int(d.get("index", 0)), 0, STEPS.size())
	# Steps can be added over time: resume at the first step not yet done.
	if not done_ids.is_empty():
		for i in STEPS.size():
			if STEPS[i].id not in done_ids:
				index = mini(index, i)
				break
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
	dismiss_guide()
	Events.notify(HudStyle.keys_plain("Tutorial skipped. The goal line and the archive ({open_archive}) still show what to do next."))
	finished.emit()


func step_ids() -> Array:
	return STEPS.map(func(s): return s.id)


# --- The guided opening (Wren walks the first rescue with you) ------------------

## Wren while she walks with you (the host's guide or a client's copy), or null.
func guide() -> Node3D:
	for g in get_tree().get_nodes_in_group("wren_guide"):
		if not g.is_queued_for_deletion() and not bool(g.get("_finished")):
			return g as Node3D
	return null


## Her beat (WrenGuide.Beat), or -1 when she isn't here.
func guide_beat() -> int:
	var g := guide()
	return int(g.beat) if g else -1


## True while Wren walks the first rescue (any beat before her goodbye).
## Wildlife holds field notes back meanwhile.
func guide_leading() -> bool:
	var b := guide_beat()
	return b >= 0 and b < GuideScript.Beat.HANDOFF


## Round 5 video review: no free discoveries. While Wren greets and leads
## (GREET, LEAD) nothing is found; after that, until her patient's species
## is in the notebook, only that species can be (so the hurt animal is the
## first one you find). False once she is gone (skipped or finished).
func discovery_held(species_id: String) -> bool:
	var g := guide()
	if g == null:
		return false
	if int(g.beat) <= GuideScript.Beat.LEAD:
		return true
	var p: Variant = g.get("patient")
	if p == null or not is_instance_valid(p) or not (p is Node3D) or int(g.beat) >= GuideScript.Beat.HANDOFF:
		return false
	var psid := str((p as Node3D).get("species_id"))
	var archive := get_node_or_null("/root/Archive")
	return psid != species_id and archive != null and not bool(archive.is_discovered(psid))


## Host: Wren leaves at once (skip, tests). She won't come back in this world.
func dismiss_guide() -> void:
	_guide_closed = true
	_remove_guides()


## Called by the guide when her goodbye walk is over.
func guide_finished() -> void:
	_guide_closed = true


func _joining() -> bool:
	var saves := get_node_or_null("/root/SaveGame")
	return saves != null and bool(saves.get("joining"))


func _remove_guides() -> void:
	if not is_inside_tree():
		return
	for g in get_tree().get_nodes_in_group("wren_guide"):
		if not bool(g.get("puppet")):
			g.queue_free()


## Host: start Wren when a new game (or a save part way through the opening)
## needs her; take her away when the tutorial ends or is switched off.
func _update_guide() -> void:
	# Only the host ever has the real Wren. A machine that started her while
	# still offline and then joined someone loses its own copy at once (it
	# gets the host's as a puppet); one joining from the menus never starts
	# her (playtest round 3, B6).
	if not multiplayer.is_server() or _joining():
		_remove_guides()
		return
	var g := guide()
	if g and (not is_active() or not guide_enabled):
		dismiss_guide()
		return
	if g or _guide_closed or not is_active() or not guide_enabled:
		return
	var start := _guide_start_beat()
	if start < 0:
		_guide_closed = true
		return
	var world := _world()
	var hurt := GuideScript.find_patient(get_tree())
	var w: Node3D = GuideScript.new()
	w.name = "WrenGuide"
	world.add_child(w)
	w.begin(start, hurt)


## The beat to start Wren at, or -1 when the game is past the first aid
## (the ship's own Wren takes it from there) or there is nobody to help.
func _guide_start_beat() -> int:
	if GuideScript.find_patient(get_tree()) == null:
		return -1
	for c in _creatures():
		if c.registered or c.aided or c.carrier != null or _in_care(c):
			return -1
	if index == 0 and play_time < OpeningDB.GREET_WINDOW:
		return GuideScript.Beat.GREET
	return GuideScript.Beat.LEAD


func _guide_past(b: int) -> bool:
	return guide_beat() > b


## Any machine: someone crouched near / tossed a treat near the hurt animal.
func _watch_opening() -> void:
	if (_sneaked and _treated) or not is_active():
		return
	var players := get_tree().get_nodes_in_group("player")
	for c in _creatures():
		if c.state != 0 or c.carrier != null:
			continue
		var at: Vector3 = (c as Node3D).global_position
		for p in players:
			if bool(p.get("crouching")) and (p as Node3D).global_position.distance_to(at) < OpeningDB.CROUCH_NEAR:
				_sneaked = true
		for t in get_tree().get_nodes_in_group("treat"):
			if (t as Node3D).global_position.distance_to(at) < OpeningDB.TREAT_NEAR:
				_treated = true


# --- Watching the game --------------------------------------------------------

func _world() -> Node:
	var scene := get_tree().current_scene
	return scene if scene and scene.is_in_group("world") else null


func _player() -> Node3D:
	# Co-op: this machine's player (on a client the first one is the host's).
	var net := get_node_or_null("/root/Net")
	var p: Node3D = net.local_player() if net else null
	return p if p else get_tree().get_first_node_in_group("player") as Node3D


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
		_guide_closed = false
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
	_watch_opening()
	_update_guide()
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
	_step_time = 0.0
	if is_active():
		step_started.emit(STEPS[index])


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
	if next.has("say") and not (next.get("solo", false) and guide() != null):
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
	if _any(func(c): return c.state == 0 and not c.registered and c.has_meta("spotted")):
		return true
	return _done_sneak()


func _done_sneak() -> bool:
	return _sneaked or _guide_past(GuideScript.Beat.SNEAK) or _done_treat()


func _done_treat() -> bool:
	return _treated or _guide_past(GuideScript.Beat.TREAT) or _aid_started()


## First aid started or done (or the game is past it).
func _aid_started() -> bool:
	return _any(func(c): return c.get("in_aid") == true or c.get("aided") == true) or _done_pick_up()


func _progress_find() -> String:
	var archive := get_node_or_null("/root/Archive")
	return "%d found" % archive.discovered_count() if archive else ""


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


## A step with "when" only shows its key hint while this is true (and the
## hint goes away again when it stops being true).
func step_relevant(step: Dictionary) -> bool:
	var f := str(step.get("when", ""))
	return f == "" or not has_method(f) or bool(call(f))


## Not while Wren waits at the treatment table for an untreated patient
## (her TABLE beat): the pen hint waits until it has been treated.
func _when_pen_next() -> bool:
	var g := guide()
	if g == null or int(g.beat) != GuideScript.Beat.TABLE:
		return true
	var p: Variant = g.get("patient")
	return is_instance_valid(p) and int((p as Node).get("treatments")) > 0


## Standing on land near a hurt animal that is still loose.
func _when_near_hurt() -> bool:
	var p := _player()
	if p == null or not p.is_on_floor() or p.get("is_swimming") == true:
		return false
	for c in _creatures():
		if c.state == 0 and c.carrier == null and (c as Node3D).global_position.distance_to(p.global_position) < 20.0:
			return true
	return false


## A patient is ready to go home.
func _when_ready() -> bool:
	# Round 9 (B5): while this machine's player carries a patient, only that
	# one counts: no "set it free" hint over a hurt kittiwake because the
	# puffin in its pen happens to be ready.
	var p := _player()
	var held: Variant = p.get("carried") if p else null
	if held != null and is_instance_valid(held) and (held as Node).is_in_group("creature"):
		return int(held.get("state")) == 2
	return _any(func(c): return c.state == 2)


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


func _tip_sneak() -> bool:
	return _any(func(c): return c.brain != null and int(c.brain.scares) > 0 and c.state == 0 and c.carrier == null)


func _tip_archive() -> bool:
	return _past("to_wren")


func _tip_wait() -> bool:
	return _past("feed")


func _tip_night() -> bool:
	return GameClock.is_night() and _past("move")


## The first dark night (cloudy, wherever you are), or a night out on an
## island, with the lantern still dark. Hint line only, once.
func _tip_lantern() -> bool:
	if not GameClock.is_night() or not _past("move"):
		return false
	var me := _player()
	if me == null or bool(me.get("lantern_on")):
		return false
	var hap := get_node_or_null("/root/Happenings")
	if hap and hap.has_method("night_kind") and str(hap.night_kind()) == "cloudy":
		return true
	var ship := get_tree().get_first_node_in_group("ship")
	return ship == null or not ship.is_aboard(me)


## Close to your own cabin (Keepsakes; scripts/ship/crew_cabins.gd).
func _tip_cabin() -> bool:
	var me := _player()
	var k := get_node_or_null("/root/Keepsakes")
	var cabins := get_tree().get_first_node_in_group("ship")
	if me == null or k == null or cabins == null or not _past("enclosure"):
		return false
	var i: int = k.cabin_of(k.name_of(me))
	var cab: Node3D = cabins.get_node_or_null("CrewCabins/Cabin%d" % i)
	return cab != null and cab.global_position.distance_to(me.global_position) < 4.0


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


## Near a ripe forage spot once the first patient is in a pen.
func _tip_forage() -> bool:
	var p := _player()
	if p == null or not _past("enclosure"):
		return false
	for n in get_tree().get_nodes_in_group("forage_spot"):
		if n.call("is_ripe") and (n as Node3D).global_position.distance_to(p.global_position) < 8.0:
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
