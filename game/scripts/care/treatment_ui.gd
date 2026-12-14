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
## Tests: `simulate(score)` ends at once with that score.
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

var _t: float = 0.0
var _done: bool = false
var _panel: PanelContainer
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
	_mouse_before = Input.mouse_mode
	Events.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build()
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_ui"):
		audio.play_ui("open")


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
		_finish(score())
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
			return "Thorns out: %d / %d%s" % [_pulled, THORNS, helped]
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
		_finish(score())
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
			_say("Pop! Thorn out.")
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
	var spot := centre + Vector2(cos(ang), sin(ang)) * 70.0
	if e.position.distance_to(spot) < 45.0:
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
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx(sound_name)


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
	_restore()
	finished.emit(s)
	queue_free()


## Closed from outside (the host ended it).
func close() -> void:
	if _done:
		return
	_done = true
	_restore()
	queue_free()


func _restore() -> void:
	Events.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _mouse_before == Input.MOUSE_MODE_CAPTURED else _mouse_before


# --- Layout and drawing --------------------------------------------------------------------

func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_panel = HudStyle.panel(HudStyle.PANEL_SOLID, 18, 3, 20)
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(620, 0)
	_panel.position = Vector2(-310, -250)
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	var shift := _panel_shift()
	_panel.offset_left = -310 + shift.x
	_panel.offset_right = 310 + shift.x
	_panel.offset_top = -250 + shift.y
	_panel.offset_bottom = 250 + shift.y
	root.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)
	var title := HudStyle.label(_title_text(), 28, true, Color(1.0, 0.8, 0.4))
	box.add_child(title)
	_info = HudStyle.label(_instructions(), 18)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(580, 0)
	box.add_child(_info)
	_board = Control.new()
	_board.custom_minimum_size = Vector2(580, 270)
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.draw.connect(_draw_board)
	box.add_child(_board)
	_status = HudStyle.label("", 20, true)
	box.add_child(_status)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(580, 14)
	_bar.show_percentage = false
	_bar.value = 100.0
	box.add_child(_bar)
	_foot = HudStyle.label(_footer_text(), 15)
	_foot.modulate = Color(1, 1, 1, 0.6)
	box.add_child(_foot)
	_pad_mode = HudStyle.using_gamepad()


## Where the panel sits, from the middle of the screen (pixels at 1600x900).
func _panel_shift() -> Vector2:
	return Vector2.ZERO


func _title_text() -> String:
	var t: String = title_override if title_override != "" else str(TITLES.get(game, "Treatment"))
	return "%s: %s" % [t, creature_name]


func _footer_text() -> String:
	return HudStyle.keys_plain("You can't get this wrong: better work just heals faster. {back}: let Ada finish.")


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
	var r := _board.get_rect()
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


func _draw_flash() -> void:
	var r := _board.get_rect()
	var font := HudStyle.heading_font()
	if _flash_t > 0.0:
		_board.draw_string(font, Vector2(0, 30), _flash, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 26, Color(1, 0.9, 0.5, minf(1.0, _flash_t * 2.0)))
