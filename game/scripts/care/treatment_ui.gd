extends CanvasLayer
## The treatment mini-games (design 1.5), built in code. About 15 seconds each,
## and you can't fail: the score (0..1) only sets how big the recovery bonus is.
##
##   "bandage"  - wrap the bandage: press the move keys in the turning order
##                shown (up, right, down, left...), or circle the mouse.
##   "thorns"   - pull thorns: hold E (or the mouse button) and keep the
##                meter in the green. Too hard and the patient flinches.
##   "medicine" - give medicine: press E (or click) when the breathing circle
##                is at its smallest, three times.
##   "wash"     - wash off oil or mud: scrub the dirty spot that shows (press
##                its direction key a few times, or rub the mouse over it).
##                Scrubbing too fast is "too rough".
##
## It opens only on the machine of the player who is treating (see
## treatment_table.gd), never pauses the world, and blocks only that player's
## own controls (Events.ui_open). `table.ease_now()` (calm patient, a helper
## holding it) makes every game easier while it runs. When done it emits
## `finished(score)`; the table sends that to the host.
##
## Push 1 part B (round 5 video review tier 4 #14): it happens on the real
## animal. A close shot (CareCloseup, local to this machine) frames the patient
## at about a third of the screen height; the old big panel is a slim strip at
## the bottom (title, what to do, how it goes, the time bar) plus a small
## indicator card (the old drawing at BOARD_SCALE) beside the animal on
## screen; the animal itself tenses, flinches, breathes and hops with relief
## from react_state(). When a game ends by itself the shot holds CALM_HOLD
## seconds on the relieved animal before `finished` (Esc skips it). Rules,
## timing and scoring are unchanged.
##
## Tests: `simulate(score)` ends at once with that score; `begin_calm(score)`
## starts the calm moment.
##
## field_aid_ui.gd extends this for the first-aid games in the field: it
## overrides the per-game hooks (_game_step, _game_input, score, _complete,
## _status_text, _instructions, _draw_board, _is_hold_game, _title_text,
## _footer_text, _duration).

signal finished(score: float)

const DURATION := 15.0
const TITLES := {"bandage": "Wrap the bandage", "thorns": "Pull the thorns", "medicine": "Give the medicine",
	"wash": "Wash it clean"}
const STEPS := ["move_forward", "move_right", "move_back", "move_left"]
const ARROWS := ["^", ">", "v", "<"]
const THORNS := 3
const DOSES := 3
const BREATH := 2.4

var table: Node = null
var game: String = "bandage"
var creature_name: String = "patient"
## Set by the table from the injury case (e.g. "Wrap the wing"); "" = TITLES.
var title_override: String = ""
## What the "thorns" game pulls out (round 9, B8): "thorn" or "bit of line".
var bit_word: String = "thorn"

## Seconds the close shot rests on the relieved animal after a game ends by itself.
const CALM_HOLD := 1.1
## Size of the indicator card's drawing (the old 580x270 board) beside the animal.
const BOARD_SCALE := 0.6
## Width of the instruction strip at the bottom (pixels at 1600x900).
const STRIP_WIDTH := 980.0
## Seconds a relief hop or a startle shows on the animal.
const RELIEF_TIME := 0.55
const STARTLE_TIME := 0.5
## Sounds that mean it went well (a little relief) or badly (it startles).
const RELIEF_SOUNDS := {"thorn_pop": 1.0, "bandage_wrap": 1.0, "heart_chime": 1.0, "medicine_gulp": 1.0,
	"bucket_pour": 1.0, "bush_rustle": 0.5}
const STARTLE_SOUNDS := {"creature_eep": 1.0}

var _t: float = 0.0
var _done: bool = false
## The strip at the bottom (title, instructions, status, bar, footer).
var _panel: PanelContainer
## The small indicator card next to the animal on screen.
var _inset: Control
var _flash_label: Label
var _closeup: CareCloseup = null
## The calm moment after a game ended by itself (-1 = not yet).
var _calm_t: float = -1.0
var _calm_score: float = 0.0
## Relief hop / startle on the animal (seconds left, and how strong).
var _relief_t: float = 0.0
var _relief_amount: float = 1.0
var _startle_t: float = 0.0
var _closeup_wait: float = 0.0
## Screenshots: the clock stands still (the close shot and the card keep going).
var hold_for_test: bool = false
var _board: Control
var _info: Label
var _status: Label
var _bar: ProgressBar
var _flash: String = ""
var _flash_t: float = 0.0
var _mouse_before: int = Input.MOUSE_MODE_CAPTURED
## The clock starts with your first move, not while you read the rules.
var _started: bool = false
var _wait_t: float = 0.0
## The hold key has been up since the panel opened (see _process).
var _hold_fresh: bool = false
## Presses while the last one is still settling (mashing): each costs a little.
var _rushed: int = 0
## Score lost per rushed press, and at most.
const RUSH_COST := 0.1
const RUSH_MAX := 0.4
## Seconds of reading time before the clock starts anyway (20 + 15 s game < 60 s table timeout).
const AUTO_START := 20.0
# bandage
var _step: int = 0
var _last_wrap_t: float = -1.0
var _tight: int = 0
var _wraps: int = 0
var _spin: float = 0.0
var _last_angle: float = INF
# thorns
var _meter: float = 0.0
var _pull: float = 0.0
var _pulled: int = 0
var _jerks: int = 0
var _twitch_t: float = 1.0
var _hold_override: int = -1
## Keys, d-pad and stick as single direction taps.
var _dirs := DirInput.new()
var _foot: Label
## Keyboard or controller when the texts were written (they follow a switch).
var _pad_mode: bool = false
# medicine
var _doses: Array = []
var _cool: float = 0.0
# wash
## Dirty spots to clean, and how many scrubs each takes.
const WASH_SPOTS := 5
const SCRUBS_PER_SPOT := 3
## Seconds a scrub needs; faster ones are too rough.
const SCRUB_PACE := 0.15
var _spot_dir: int = 0
var _spot_dirt: float = 1.0
var _spots_done: int = 0
var _rough: int = 0
var _last_scrub_t: float = -1.0
var _rub: float = 0.0


func _ready() -> void:
	layer = 20
	add_to_group("care_strip")
	_mouse_before = Input.mouse_mode
	Events.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build()
	_open_closeup()
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_ui"):
		audio.play_ui("open")


## The close shot on the animal, for this machine's player.
func _open_closeup() -> void:
	var net := get_node_or_null("/root/Net")
	var me: Node3D = net.local_player() if net else null
	var subject := _subject()
	if me == null or subject == null:
		return
	_closeup = CareCloseup.open(subject, me, _closeup_mode())
	if _closeup:
		_closeup.react = react_state


## The animal being helped (the patient on the table here).
func _subject() -> Node3D:
	if table and is_instance_valid(table) and table.has_method("patient_node"):
		return table.call("patient_node") as Node3D
	return null


func _closeup_mode() -> String:
	return "table"


func _ease() -> float:
	return float(table.call("ease_now")) if table and is_instance_valid(table) else 0.3


# --- Scoring ----------------------------------------------------------------------

func _target_wraps() -> int:
	return int(round(lerpf(20.0, 12.0, _ease())))


func _green() -> Vector2:
	var half := 0.1 + 0.08 * _ease()
	return Vector2(0.6 - half, 0.6 + half)


## How well it's going so far (0..1).
func score() -> float:
	match game:
		"bandage":
			# Rushed wraps go on too tight: a careful, even pace scores best.
			var got := float(_wraps) / float(_target_wraps())
			return clampf(got * (1.0 - minf(0.5, 0.06 * _tight)), 0.0, 1.0)
		"thorns":
			var got := (float(_pulled) + _pull) / float(THORNS)
			return clampf(got * (1.0 - minf(0.4, 0.06 * _jerks)), 0.0, 1.0)
		"medicine":
			var total := 0.0
			for q in _doses:
				total += float(q)
			# Doses not given in time: Ada gives the rest, a bit less well.
			total += 0.3 * float(DOSES - _doses.size())
			return clampf(total / float(DOSES) * _rush_mult(), 0.0, 1.0)
		"wash":
			var got := (float(_spots_done) + (1.0 - _spot_dirt)) / float(WASH_SPOTS)
			return clampf(got * (1.0 - minf(0.4, 0.06 * _rough)), 0.0, 1.0)
	return 0.5


## Mashing costs: 1 for a calm hand, down to 1 - RUSH_MAX.
func _rush_mult() -> float:
	return 1.0 - minf(RUSH_MAX, RUSH_COST * float(_rushed))


## A press that came while the last one was still settling.
func _rush() -> void:
	_rushed += 1
	_say("Easy... one at a time.")
	_startle(0.4)


func _complete() -> bool:
	match game:
		"bandage":
			return _wraps >= _target_wraps()
		"thorns":
			return _pulled >= THORNS
		"medicine":
			return _doses.size() >= DOSES
		"wash":
			return _spots_done >= WASH_SPOTS
	return false


## How long the game runs once its clock starts.
func _duration() -> float:
	return DURATION


## Games you play by holding a button start their clock when you first hold it.
func _is_hold_game() -> bool:
	return game == "thorns"


## Games where moving the mouse is already playing.
func _mouse_starts() -> bool:
	return game == "bandage" or game == "wash"


## True while E (or the mouse button) is held, or the test override says so.
func _holding() -> bool:
	if _hold_override >= 0:
		return _hold_override == 1
	return Input.is_action_pressed("interact") or Input.is_action_pressed("jump") \
		or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)


# --- Play -----------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _done:
		return
	_flash_t = maxf(0.0, _flash_t - delta)
	_relief_t = maxf(0.0, _relief_t - delta)
	_startle_t = maxf(0.0, _startle_t - delta)
	# Co-op client: the patient's record may land a moment after the table's.
	if _closeup == null and _closeup_wait < 2.0:
		_closeup_wait += delta
		if fmod(_closeup_wait, 0.25) < delta:
			_open_closeup()
	_place_inset()
	_update_flash()
	if hold_for_test:
		_status.text = _status_text()
		_board.queue_redraw()
		return
	if _calm_t >= 0.0:
		_calm_t -= delta
		if _calm_t <= 0.0:
			_finish(_calm_score)
		return
	if HudStyle.using_gamepad() != _pad_mode and _info and _foot:
		_pad_mode = HudStyle.using_gamepad()
		_info.text = _instructions()
		_foot.text = _footer_text()
	if not _started:
		# Waits for your first move, but not for ever: the table gives up on a
		# session after TreatmentTable.TIMEOUT, so the clock starts by itself.
		_wait_t += delta
		if _wait_t > AUTO_START:
			_started = true
	if not _started:
		# A hold game starts when you press and hold, but not with the E still
		# held from opening the panel: that one has to come up first.
		if not _holding():
			_hold_fresh = true
		if _is_hold_game() and _holding() and (_hold_fresh or _hold_override >= 0):
			_started = true
		else:
			_status.text = "Ready when you are: press a button to begin." if HudStyle.using_gamepad() else "Ready when you are: press a key to begin."
			_board.queue_redraw()
			return
	_t += delta
	_game_step(delta)
	if _complete() or _t >= _duration():
		begin_calm(score())
		return
	_bar.value = 100.0 * (1.0 - _t / _duration())
	_status.text = _status_text()
	_board.queue_redraw()


## One frame of the running game.
func _game_step(delta: float) -> void:
	match game:
		"thorns":
			_thorns_step(delta)
		"medicine":
			_cool = maxf(0.0, _cool - delta)


func _status_text() -> String:
	var helped := "   (held steady: easier!)" if table and is_instance_valid(table) and int(table.get("helper_peer")) != 0 else ""
	match game:
		"bandage":
			return "Wraps: %d / %d%s" % [_wraps, _target_wraps(), helped]
		"thorns":
			return "%s out: %d / %d%s" % ["Thorns" if bit_word == "thorn" else "Bits of line", _pulled, THORNS, helped]
		"medicine":
			return "Doses: %d / %d%s" % [_doses.size(), DOSES, helped]
		"wash":
			return "Clean spots: %d / %d%s" % [_spots_done, WASH_SPOTS, helped]
	return ""


func _input(event: InputEvent) -> void:
	if _done:
		return
	if event.is_action_pressed("ui_release_mouse") or event.is_action_pressed("ui_cancel"):
		# Stepping back is fine: Ada finishes up and it still counts.
		_finish(_calm_score if _calm_t >= 0.0 else score())
		get_viewport().set_input_as_handled()
		return
	if _calm_t >= 0.0:
		# The calm moment: nothing more to do, the keys just rest.
		if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton \
				or event is InputEventJoypadMotion:
			get_viewport().set_input_as_handled()
		return
	if not _started:
		# The first press (or mouse move in a mouse game) only starts the clock:
		# it never counts as a move, so it can't land on a frozen board as a
		# miss (playtest round 3, B2). A hold game reads the key in _process.
		var pressed := (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton \
			or event is InputEventAction) and event.is_pressed() and not event.is_echo()
		var stick := event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > DirInput.PRESS_AT \
			and (event as InputEventJoypadMotion).axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]
		if stick:
			_dirs.pressed(event)  # arms the stick, so this push isn't counted as a move
		if pressed or stick or (_mouse_starts() and event is InputEventMouseMotion):
			_started = true
			if pressed:
				_hold_fresh = true
		if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton \
				or event is InputEventJoypadMotion:
			get_viewport().set_input_as_handled()
		return
	_game_input(event)
	# Keep keys away from the rest of the game (Tab, E, movement...).
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton \
			or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


## One input event for the running game.
func _game_input(event: InputEvent) -> void:
	match game:
		"bandage":
			var d := _dirs.pressed(event)
			if d >= 0:
				_bandage_key(d)
			if event is InputEventMouseMotion:
				_bandage_mouse((event as InputEventMouseMotion).position)
		"medicine":
			var click := event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
				and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
			if event.is_action_pressed("interact") or event.is_action_pressed("jump") or click:
				give_dose()
		"wash":
			var d := _dirs.pressed(event)
			if d >= 0:
				scrub(d)
			if event is InputEventMouseMotion:
				_wash_mouse(event as InputEventMouseMotion)


func _bandage_key(i: int) -> void:
	if i == _step % STEPS.size():
		_advance_wrap()
	else:
		_say("Other way round!")


func _bandage_mouse(pos: Vector2) -> void:
	var centre := _board.get_global_rect().get_center()
	var d := pos - centre
	if d.length() < 30.0:
		_last_angle = INF
		return
	var a := d.angle()
	if _last_angle != INF:
		_spin += absf(wrapf(a - _last_angle, -PI, PI))
		while _spin >= PI / 2.0:
			_spin -= PI / 2.0
			_advance_wrap()
	_last_angle = a


## Seconds a wrap needs to sit right; faster ones go on too tight.
const WRAP_PACE := 0.18


func _advance_wrap() -> void:
	if _last_wrap_t >= 0.0 and _t - _last_wrap_t < WRAP_PACE:
		_tight += 1
		_last_wrap_t = _t
		_say("Gently! Too tight.")
		_startle(0.6)
		return
	_last_wrap_t = _t
	_step += 1
	_wraps += 1
	if _wraps % 4 == 0:
		_say("Nice and snug!")
		_sfx("bandage_wrap")


func _thorns_step(delta: float) -> void:
	var holding := _holding()
	_meter += (0.75 if holding else -0.6) * delta
	# The patient twitches now and then (less when calm or held).
	_twitch_t -= delta
	if _twitch_t <= 0.0:
		_twitch_t = randf_range(0.7, 1.4)
		_meter += randf_range(-0.12, 0.12) * (1.0 - _ease())
	_meter = clampf(_meter, 0.0, 1.0)
	var g := _green()
	if _meter >= g.x and _meter <= g.y:
		_pull += delta / 1.5
		if _pull >= 1.0:
			_pull = 0.0
			_pulled += 1
			_say("Pop! Thorn out." if bit_word == "thorn" else "Snip! A bit of line out.")
			_sfx("thorn_pop")
	elif _meter > g.y + 0.08:
		_jerks += 1
		_meter = g.x - 0.1
		_pull = maxf(0.0, _pull - 0.15)
		_say("Ouch! Gently...")
		_sfx("creature_eep")


## Press for a dose of medicine now. Returns its quality (0..1).
func give_dose() -> float:
	if _doses.size() >= DOSES:
		return 0.0
	if _cool > 0.0:
		_rush()
		return 0.0
	_cool = 0.6
	var cyc := fmod(_t, BREATH) / BREATH
	var d := absf(cyc - 0.75)
	d = minf(d, 1.0 - d)
	var q := clampf(1.0 - d / (0.12 + 0.1 * _ease()), 0.0, 1.0)
	_doses.append(q)
	_say("Gulp! Perfect." if q > 0.75 else ("Gulp." if q > 0.3 else "Pfft! Most of it went down anyway."))
	_sfx("medicine_gulp" if q > 0.3 else "creature_eep")
	return q


## Wash: one scrub towards direction `dir` (0 up, 1 right, 2 down, 3 left).
## Returns true if it hit the dirty spot.
func scrub(dir: int) -> bool:
	if _spots_done >= WASH_SPOTS:
		return false
	if dir != _spot_dir:
		_say("The dirty spot is over there!")
		return false
	if _last_scrub_t >= 0.0 and _t - _last_scrub_t < SCRUB_PACE:
		_rough += 1
		_last_scrub_t = _t
		_say("Too rough! Gently.")
		_sfx("creature_eep")
		return false
	_last_scrub_t = _t
	_scrub_amount(1.0 / float(SCRUBS_PER_SPOT) * (1.0 + 0.5 * _ease()))
	return true


func _scrub_amount(amount: float) -> void:
	_spot_dirt -= amount
	_sfx("bush_rustle")
	if _spot_dirt <= 0.0:
		_spots_done += 1
		_spot_dirt = 1.0
		_say("Sparkling!" if _spots_done < WASH_SPOTS else "All clean!")
		_sfx("bucket_pour")
		# The next spot is somewhere else.
		_spot_dir = (_spot_dir + 1 + randi() % (STEPS.size() - 1)) % STEPS.size()


func _wash_mouse(e: InputEventMouseMotion) -> void:
	var centre := _board.get_global_rect().get_center()
	var ang := -PI / 2.0 + _spot_dir * PI / 2.0
	var spot := centre + Vector2(cos(ang), sin(ang)) * 70.0 * _board.scale.x
	if e.position.distance_to(spot) < 45.0 * _board.scale.x:
		_rub += e.relative.length()
		# Very fast rubbing is too rough too.
		if e.relative.length() > 90.0:
			_rough += 1
			_say("Too rough! Gently.")
			_rub = 0.0
		elif _rub > 160.0:
			_rub = 0.0
			_scrub_amount(1.0 / float(SCRUBS_PER_SPOT))


func _say(text: String) -> void:
	_flash = text
	_flash_t = 1.0


func _sfx(sound_name: String) -> void:
	if RELIEF_SOUNDS.has(sound_name):
		_relief(float(RELIEF_SOUNDS[sound_name]))
	elif STARTLE_SOUNDS.has(sound_name):
		_startle(float(STARTLE_SOUNDS[sound_name]))
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx(sound_name)


# --- The animal on screen -------------------------------------------------------------

## Went well: the animal relaxes with a little hop (0..1 how much).
func _relief(amount: float = 1.0) -> void:
	_relief_t = RELIEF_TIME
	_relief_amount = clampf(amount, 0.0, 1.0)


## Went badly: it startles and pulls away.
func _startle(amount: float = 1.0) -> void:
	_startle_t = STARTLE_TIME * clampf(amount, 0.2, 1.0)


## The game is over: rest the shot on the relieved animal, then finish.
func begin_calm(s: float) -> void:
	if _done or _calm_t >= 0.0:
		return
	_calm_score = clampf(s, 0.0, 1.0)
	_calm_t = CALM_HOLD
	_relief(1.0)
	_flash = "It relaxes." if _calm_score >= 0.5 else "There. It's done."
	_flash_t = CALM_HOLD
	_status.text = "Done!"
	_bar.value = 0.0
	if _inset:
		_inset.visible = false
	_hearts()
	_sfx("heart_chime")


## True during the calm moment after the game.
func is_calm() -> bool:
	return _calm_t >= 0.0


func _hearts() -> void:
	var subject := _subject()
	if subject == null or not subject.is_inside_tree():
		return
	var top := 0.5
	if _closeup:
		top = maxf(0.3, _closeup._height() * 0.9)
	for i in 3:
		var h := Sprite3D.new()
		h.texture = CareIcons.texture("heart")
		h.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		h.pixel_size = 0.0011
		h.no_depth_test = true
		h.position = Vector3(randf_range(-0.2, 0.2), top, randf_range(-0.12, 0.12))
		subject.add_child(h)
		var tw := h.create_tween()
		tw.tween_interval(0.18 * i)
		tw.tween_property(h, "position:y", top + 0.45, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(h, "modulate:a", 0.0, 1.1).set_delay(0.4)
		tw.tween_callback(h.queue_free)


## How the animal should look right now (read by CareCloseup every frame):
## tense, flinch, sway, breath, shiver, rise, relief, straighten (0..1 or
## -1..1), bandage (0..1, how far the bandage is on), cue_progress.
func react_state() -> Dictionary:
	var r := _game_react() if _started and _calm_t < 0.0 else {}
	if _relief_t > 0.0:
		r["relief"] = sin((1.0 - _relief_t / RELIEF_TIME) * PI) * _relief_amount
	if _startle_t > 0.0:
		r["flinch"] = maxf(float(r.get("flinch", 0.0)), _startle_t / STARTLE_TIME)
	if _calm_t >= 0.0:
		# Settled: slow, easy breaths.
		r["breath"] = sin(Time.get_ticks_msec() / 1000.0 * 2.2) * 0.6
		r.erase("tense")
		var keep := _game_react()
		for k in ["bandage", "rise", "straighten", "cue_progress"]:
			if keep.has(k):
				r[k] = 1.0 if k != "cue_progress" else keep[k]
	return r


## Per game: how the animal looks while it runs.
func _game_react() -> Dictionary:
	match game:
		"bandage":
			return {"bandage": clampf(float(_wraps) / float(_target_wraps()), 0.0, 1.0)}
		"thorns":
			var g := _green()
			return {"tense": smoothstep(g.y - 0.06, g.y + 0.08, _meter)}
		"medicine":
			# It breathes with the circle: press when it is smallest.
			return {"breath": sin(fmod(_t, BREATH) / BREATH * TAU)}
		"wash":
			return {"shiver": 0.15}
	return {}


# --- Test hooks ---------------------------------------------------------------------

## Ends now with `s` (tests and screenshots).
func simulate(s: float) -> void:
	_finish(clampf(s, 0.0, 1.0))


## Thorns: force holding (1), not holding (0) or read the keys (-1).
func set_hold(v: int) -> void:
	_hold_override = v


# --- Close ------------------------------------------------------------------------------

func _finish(s: float) -> void:
	if _done:
		return
	_done = true
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_ui"):
		audio.play_ui("confirm")
	_release_closeup()
	_restore()
	finished.emit(s)
	queue_free()


## Closed from outside (the host ended it).
func close() -> void:
	if _done:
		return
	_done = true
	_release_closeup()
	_restore()
	queue_free()


func _release_closeup() -> void:
	if _closeup and is_instance_valid(_closeup):
		_closeup.release()
	_closeup = null


func _restore() -> void:
	Events.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _mouse_before == Input.MOUSE_MODE_CAPTURED else _mouse_before


# --- Layout and drawing --------------------------------------------------------------------

func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# The slim strip at the bottom: what this is, what to do, how it goes.
	_panel = HudStyle.chip(10, 12)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -STRIP_WIDTH * 0.5
	_panel.offset_right = STRIP_WIDTH * 0.5
	_panel.offset_bottom = -22.0
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	_panel.add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	box.add_child(top)
	var title := HudStyle.ink_label(_title_text(), 21, true, HudStyle.BRASS_INK)
	top.add_child(title)
	_status = HudStyle.ink_label("", 18, true, HudStyle.VERDIGRIS)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(_status)
	_info = HudStyle.ink_label(_instructions(), 17)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(STRIP_WIDTH - 30.0, 0)
	box.add_child(_info)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(STRIP_WIDTH - 30.0, 6)
	_bar.show_percentage = false
	_bar.value = 100.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = HudStyle.BRASS_INK
	fill.set_corner_radius_all(3)
	var back := StyleBoxFlat.new()
	back.bg_color = HudStyle.PAPER_DARK
	back.set_corner_radius_all(3)
	_bar.add_theme_stylebox_override("fill", fill)
	_bar.add_theme_stylebox_override("background", back)
	box.add_child(_bar)
	_foot = HudStyle.ink_label(_footer_text(), 14, false, HudStyle.INK_MUTED)
	box.add_child(_foot)
	# The small indicator card that sits beside the animal on screen.
	_inset = Control.new()
	_inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inset.size = Vector2(580.0, 270.0) * BOARD_SCALE + Vector2(16, 16)
	root.add_child(_inset)
	var card := Panel.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", HudStyle.panel_style(Color(0.13, 0.09, 0.06, 0.62), 14, 0, 0))
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_inset.add_child(card)
	_board = Control.new()
	_board.size = Vector2(580, 270)
	_board.scale = Vector2.ONE * BOARD_SCALE
	_board.position = Vector2(8, 8)
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.draw.connect(_draw_board)
	_inset.add_child(_board)
	_inset.position = Vector2(1600.0 * 0.62, 900.0 * 0.3)
	# Its words of the moment ("Snug!", "Ow!") float over the card.
	_flash_label = HudStyle.label("", 24, true, Color(1.0, 0.9, 0.55))
	_flash_label.add_theme_constant_override("outline_size", 8)
	_flash_label.add_theme_color_override("font_outline_color", Color(0.1, 0.07, 0.04, 0.9))
	_flash_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_flash_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_flash_label)
	_pad_mode = HudStyle.using_gamepad()


## Screen pixels the strip takes at the bottom, so the HUD's toasts and
## subtitles sit above it (hud.gd, like the helm panel).
func screen_gap() -> float:
	if _panel == null or _done:
		return 0.0
	return _panel.size.y + 40.0


## Keeps the indicator card beside the animal on screen (on the side away from
## the player), above the strip and inside the screen.
func _place_inset() -> void:
	if _inset == null:
		return
	var view := _inset.get_viewport_rect().size
	var size := _inset.size
	var at := Vector2(view.x * 0.62, view.y * 0.3)
	if _closeup and is_instance_valid(_closeup):
		var r := _closeup.screen_rect()
		if r.size.x > 4.0:
			var px := _closeup.player_screen_x()
			var left := px >= 0.0 and px > r.get_center().x
			var gap := 28.0
			at.x = r.position.x - gap - size.x if left else r.end.x + gap
			at.y = r.get_center().y - size.y * 0.5
			# No room on that side: the other one.
			if at.x < 10.0 or at.x + size.x > view.x - 10.0:
				at.x = r.end.x + gap if left else r.position.x - gap - size.x
	var strip_top := view.y - 22.0 - _panel.size.y
	at.x = clampf(at.x, 10.0, view.x - size.x - 10.0)
	at.y = clampf(at.y, 70.0, strip_top - size.y - 10.0)
	_inset.position = _inset.position.lerp(at, 0.25) if _inset.position.distance_to(at) < 400.0 else at


func _update_flash() -> void:
	if _flash_label == null:
		return
	var show := _flash_t > 0.0 and _flash != ""
	_flash_label.visible = show
	if not show:
		return
	_flash_label.text = _flash
	_flash_label.modulate.a = minf(1.0, _flash_t * 2.0)
	_flash_label.size = Vector2(_inset.size.x + 120.0, 34.0)
	var r := _closeup.screen_rect() if _closeup and is_instance_valid(_closeup) else Rect2()
	if _inset.visible:
		_flash_label.position = _inset.position + Vector2(-60.0, -40.0)
	elif r.size.x > 4.0:
		# Over the animal itself.
		_flash_label.position = Vector2(r.get_center().x - _flash_label.size.x * 0.5, maxf(70.0, r.position.y - 120.0))
	else:
		var view := _flash_label.get_viewport_rect().size
		_flash_label.position = Vector2(view.x * 0.5 - _flash_label.size.x * 0.5, view.y * 0.2)


func _title_text() -> String:
	var t: String = title_override if title_override != "" else str(TITLES.get(game, "Treatment"))
	return "%s: %s" % [t, creature_name]


func _footer_text() -> String:
	var who := "Ada" if _ada_aboard() else "the crew"
	return HudStyle.keys_plain("You can't get this wrong: better work just heals faster. {back}: let %s finish." % who)


## Ada only joins once the sick bay is built (round 9, B8).
func _ada_aboard() -> bool:
	var root: Node = get_tree().root if is_inside_tree() else (Engine.get_main_loop() as SceneTree).root
	var progress := root.get_node_or_null("Progress")
	return progress == null or bool(progress.call("is_built", "sick_bay"))


func _instructions() -> String:
	match game:
		"bandage":
			if HudStyle.using_gamepad():
				return "Push the stick (or d-pad) the way that lights up, round and round (up, right, down, left...)."
			return "Press the keys in the order they light up, round and round (up, right, down, left...), or circle the mouse round the %s." % creature_name
		"thorns":
			if HudStyle.using_gamepad():
				return HudStyle.keys_plain("Hold {interact} to pull. Keep the needle in the green: too hard and it flinches.")
			return HudStyle.keys_plain("Hold {interact} (or the mouse button) to pull. Keep the needle in the green: too hard and it flinches.")
		"medicine":
			if HudStyle.using_gamepad():
				return HudStyle.keys_plain("Press {interact} when the breathing circle is at its smallest. Three doses.")
			return HudStyle.keys_plain("Press {interact} (or click) when the breathing circle is at its smallest. Three doses.")
		"wash":
			if HudStyle.using_gamepad():
				return "Scrub the dark spot: push the stick (or d-pad) the way it lights up, not too fast."
			return "Scrub the dark spot: press the key it lights up (or rub the mouse over it), not too fast."
	return ""


func _draw_board() -> void:
	var r := _board_rect()
	var c := r.size * 0.5
	var cream := Color(1.0, 0.96, 0.86)
	var green := Color(0.45, 0.85, 0.5)
	var font := HudStyle.heading_font()
	match game:
		"bandage":
			# The patient in the middle, bandage turns around it.
			_board.draw_circle(c, 46.0, Color(0.85, 0.7, 0.5))
			var wrapped := clampf(float(_wraps) / float(_target_wraps()), 0.0, 1.0)
			_board.draw_arc(c, 62.0, -PI / 2.0, -PI / 2.0 + TAU * wrapped, 48, cream, 12.0)
			for i in STEPS.size():
				var ang := -PI / 2.0 + i * PI / 2.0
				var at := c + Vector2(cos(ang), sin(ang)) * 112.0
				var next := i == _step % STEPS.size()
				_board.draw_circle(at, 26.0, green if next else Color(0.3, 0.22, 0.15))
				# The bound key (W, D, S, A by default), or an arrow if it has no short name.
				var key := HudStyle.key_name(STEPS[i])
				if key.length() > 2:
					key = ARROWS[i]
				_board.draw_string(font, at + Vector2(-26, 10), key, HORIZONTAL_ALIGNMENT_CENTER, 52, 28,
					Color(0.1, 0.08, 0.05) if next else cream)
		"thorns":
			var x0 := 70.0
			var w := r.size.x - 140.0
			var y := c.y + 30.0
			_board.draw_rect(Rect2(x0, y - 16, w, 32), Color(0.3, 0.22, 0.15))
			var g := _green()
			_board.draw_rect(Rect2(x0 + w * g.x, y - 16, w * (g.y - g.x), 32), green)
			_board.draw_rect(Rect2(x0 + w * (g.y + 0.08), y - 16, w * (1.0 - g.y - 0.08), 32), Color(0.85, 0.35, 0.3, 0.7))
			var nx := x0 + w * _meter
			_board.draw_line(Vector2(nx, y - 30), Vector2(nx, y + 30), cream, 6.0)
			# Thorns still in, and the one being pulled.
			for i in THORNS:
				var tx := c.x - 80.0 + i * 80.0
				var out := i < _pulled
				var lift := _pull * 30.0 if i == _pulled else 0.0
				var col := Color(0.4, 0.75, 0.4, 0.35) if out else Color(0.55, 0.35, 0.2)
				_board.draw_colored_polygon(PackedVector2Array([Vector2(tx - 10, 80 - lift), Vector2(tx + 10, 80 - lift), Vector2(tx, 30 - lift)]), col)
		"medicine":
			var phase := fmod(_t, BREATH) / BREATH
			var rad := 70.0 * (1.0 + 0.4 * sin(phase * TAU))
			_board.draw_arc(c, 70.0 * 0.6, 0, TAU, 48, green, 4.0)
			_board.draw_circle(c, rad, Color(0.55, 0.75, 0.95, 0.75))
			_board.draw_arc(c, rad, 0, TAU, 48, cream, 3.0)
			for i in DOSES:
				var at := Vector2(c.x - 40.0 + i * 40.0, r.size.y - 18.0)
				var given := i < _doses.size()
				_board.draw_circle(at, 12.0, green if given and float(_doses[i]) > 0.5 else (Color(0.9, 0.7, 0.3) if given else Color(0.3, 0.22, 0.15)))
		"wash":
			_board.draw_circle(c, 52.0, Color(0.85, 0.7, 0.5))
			for i in STEPS.size():
				var ang := -PI / 2.0 + i * PI / 2.0
				var at := c + Vector2(cos(ang), sin(ang)) * 70.0
				if i == _spot_dir and _spots_done < WASH_SPOTS:
					_board.draw_circle(at, 30.0 * (0.5 + 0.5 * _spot_dirt), Color(0.12, 0.1, 0.12, 0.85))
					var key := HudStyle.key_name(STEPS[i])
					if key.length() > 2:
						key = ARROWS[i]
					var kat := c + Vector2(cos(ang), sin(ang)) * 125.0
					_board.draw_circle(kat, 22.0, green)
					_board.draw_string(font, kat + Vector2(-22, 9), key, HORIZONTAL_ALIGNMENT_CENTER, 44, 24, Color(0.1, 0.08, 0.05))
			# Soap bubbles for every clean spot.
			for i in _spots_done:
				_board.draw_circle(Vector2(c.x - 80.0 + i * 40.0, r.size.y - 18.0), 11.0, Color(0.8, 0.92, 1.0, 0.9))
	_draw_flash()


## The drawing's own area (unscaled: the card draws it at BOARD_SCALE).
func _board_rect() -> Rect2:
	return Rect2(Vector2.ZERO, _board.size)


func _draw_flash() -> void:
	# The words float over the card now (_flash_label), larger than the drawing.
	if _flash_label:
		return
	var r := _board_rect()
	var font := HudStyle.heading_font()
	if _flash_t > 0.0:
		_board.draw_string(font, Vector2(0, 30), _flash, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 26, Color(1, 0.9, 0.5, minf(1.0, _flash_t * 2.0)))
