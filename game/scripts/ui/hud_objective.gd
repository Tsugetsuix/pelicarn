extends Control
## Top-left of the HUD (UI overhaul, see "Pelicarn UI overhaul.md"):
## - the time dial (small sun/moon and the time, always on, no panel),
## - the objective line (plain text, shows for a while when the goal changes,
##   when a screen closes or when you stand still, then fades away),
## - the hint line (one key cap and a few words, from the tutorial and tips).
## Top-right: status chips (supplies, reputation, notebook) that only appear
## for a few seconds when a number changes.

const GOAL_SECONDS := 6.5
const IDLE_REVEAL := 7.0
const HINT_SECONDS := 9.0
const CHIP_SECONDS := 4.0

var _dial: HBoxContainer
var _dial_icon: HudIcon
var _dial_label: Label

var _goal: Label
var _goal_text := ""
var _goal_left := 0.0
var _goal_seen := false

var _hint: HBoxContainer
var _hint_text: RichTextLabel
var _hint_left := 0.0
var _hint_sticky := false
var _hint_value := ""
var _pad_mode := false

var _chips: HBoxContainer
var _chip_supplies: Label
var _chip_rep: Label
var _chip_book: Label
var _chip_left := 0.0
var _last_values: Array = []

## Set by the HUD while a toast, subtitle or stamp shows: the goal and hint
## lines fade back and their timers wait (one text line at a time).
var quiet := false
var _quiet_a := 1.0
var _idle := 0.0
var _idle_revealed := false
var _tweens := {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dial = HBoxContainer.new()
	_dial.add_theme_constant_override("separation", 7)
	_dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dial.position = Vector2(26, 20)
	add_child(_dial)
	_dial_icon = HudIcon.make("sun", 24)
	_dial_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dial.add_child(_dial_icon)
	_dial_label = HudStyle.bare_label("", 18, true)
	_dial.add_child(_dial_label)
	_dial.modulate.a = 0.85

	_goal = HudStyle.bare_label("", 21, false, Color(1.0, 0.93, 0.78))
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal.custom_minimum_size = Vector2(520, 0)
	_goal.position = Vector2(28, 56)
	_goal.visible = false
	add_child(_goal)

	_hint = HBoxContainer.new()
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.visible = false
	add_child(_hint)
	_hint_text = HudStyle.rich(18, 520)
	_hint_text.add_theme_color_override("default_color", Color(0.86, 0.95, 1.0))
	_hint_text.add_theme_constant_override("outline_size", 4)
	_hint.add_child(_hint_text)

	_chips = HBoxContainer.new()
	_chips.add_theme_constant_override("separation", 8)
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chips.visible = false
	add_child(_chips)
	_chip_supplies = _chip("supplies")
	_chip_rep = _chip("reputation")
	_chip_book = _chip("notebook")


func _chip(icon: String) -> Label:
	var p := HudStyle.chip(14, 6)
	_chips.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	p.add_child(row)
	row.add_child(HudIcon.make(icon, 20))
	var l := HudStyle.ink_label("", 17, true)
	row.add_child(l)
	return l


# --- Called by the HUD and the tutorial ---------------------------------------------

## Shows the objective line again for a while (screen closed, asked for).
func reveal(seconds := GOAL_SECONDS) -> void:
	if _goal_text == "":
		return
	_goal_left = maxf(_goal_left, seconds)
	_fade(_goal, true)


## One short hint with key caps ({interact} style text). sticky = stays until
## replaced or cleared (tutorial steps), otherwise it fades by itself.
func show_hint(text: String, sticky := false, seconds := HINT_SECONDS) -> void:
	if not HudStyle.hints_on():
		return
	_hint_value = text
	_hint_sticky = sticky
	_hint_left = seconds
	_hint_text.text = HudStyle.keyify(text)
	_fade(_hint, true)


func clear_hint(text := "") -> void:
	if text != "" and text != _hint_value:
		return
	_hint_value = ""
	_hint_sticky = false
	_fade(_hint, false)


func hint_text() -> String:
	return _hint_value if _hint.visible else ""


func goal_visible() -> bool:
	return _goal.visible and _goal.modulate.a > 0.05 and _quiet_a > 0.05


# --- Every frame -----------------------------------------------------------------------

func _process(delta: float) -> void:
	# Keyboard <-> controller: redraw the hint's key caps.
	if HudStyle.using_gamepad() != _pad_mode:
		_pad_mode = HudStyle.using_gamepad()
		if _hint_value != "":
			_hint_text.text = HudStyle.keyify(_hint_value)
	var vp := get_viewport_rect().size
	var ui_open := _ui_open()
	var night := GameClock.is_night()
	_dial_icon.set_kind("moon" if night else "sun")
	var t := fposmod(GameClock.time_of_day, 24.0)
	_dial_label.text = "Day %d   %02d:%02d" % [GameClock.day, int(t), int(fmod(t, 1.0) * 60.0)]
	_dial.visible = not ui_open

	# Objective line.
	var text := Goals.current(get_tree())
	if text != _goal_text:
		var first := _goal_text == "" and not _goal_seen
		_goal_text = text
		_goal.text = text
		_goal_seen = true
		if text != "":
			_goal_left = GOAL_SECONDS + (2.0 if first else 0.0)
			_goal.modulate.a = 0.0 if not _goal.visible else _goal.modulate.a
			_fade(_goal, true)
			_pop(_goal)
		else:
			_fade(_goal, false)
	var hide_goal: bool = get_node_or_null("/root/Settings") != null and Settings.get("hide_goal") == true
	if ui_open or hide_goal:
		_goal.visible = false
	elif _goal_left > 0.0 and not quiet:
		_goal_left -= delta
		if _goal_left <= 0.0:
			_fade(_goal, false)
	_track_idle(delta)
	_goal.position = Vector2(28, 56)

	# Hint line under the objective (or under the dial when the goal is hidden).
	_hint.position = Vector2(28, (_goal.position.y + _goal.size.y + 8) if _goal.visible else 56.0)
	if ui_open:
		_hint.modulate.a = 0.0
	elif _hint.visible and _hint.modulate.a < 0.01 and not _hint.has_meta("fading"):
		_hint.modulate.a = 1.0
	_quiet_a = move_toward(_quiet_a, 0.0 if quiet else 1.0, delta * 4.0)
	_goal.self_modulate.a = _quiet_a
	_hint_text.self_modulate.a = _quiet_a
	if _hint.visible and not _hint_sticky and not ui_open and not quiet:
		_hint_left -= delta
		if _hint_left <= 0.0:
			clear_hint()

	# Status chips: only when a number changes.
	var progress := get_node_or_null("/root/Progress")
	if progress:
		var values := [progress.supplies, progress.reputation, progress.discovered_count()]
		if _last_values.is_empty():
			_last_values = values
		elif values != _last_values:
			for i in values.size():
				if values[i] != _last_values[i]:
					_pop([_chip_supplies, _chip_rep, _chip_book][i].get_parent().get_parent(), 1.2)
			_last_values = values
			_chip_left = CHIP_SECONDS
			_fade(_chips, true)
		_chip_supplies.text = str(progress.supplies)
		_chip_rep.text = "%d  %s" % [progress.reputation, UpgradesDB.rank_for(progress.reputation)]
		_chip_book.text = "%d/%d" % [progress.discovered_count(), SpeciesDB.all_ids().size()]
	if _chip_left > 0.0 and not ui_open:
		_chip_left -= delta
		if _chip_left <= 0.0:
			_fade(_chips, false)
	_chips.visible = _chips.visible and not ui_open
	_chips.reset_size()
	_chips.position = Vector2(vp.x - _chips.size.x - 24, 18)


## Standing still for a while brings the objective back for a moment.
func _track_idle(delta: float) -> void:
	var net := get_node_or_null("/root/Net")
	var p: Node3D = net.local_player() if net else get_tree().get_first_node_in_group("player")
	if p == null or _ui_open():
		_idle = 0.0
		return
	var v: Variant = p.get("velocity")
	var moving: bool = v is Vector3 and (v as Vector3).length() > 0.4
	if moving or Input.is_anything_pressed():
		_idle = 0.0
		_idle_revealed = false
		return
	_idle += delta
	if _idle > IDLE_REVEAL and not _idle_revealed:
		_idle_revealed = true
		reveal(5.0)


func show_chips(seconds := CHIP_SECONDS) -> void:
	_chip_left = seconds
	_fade(_chips, true)


func _pop(c: Control, amount := 1.06) -> void:
	c.pivot_offset = Vector2(0, c.size.y * 0.5) if c == _goal else c.size * 0.5
	var t := c.create_tween()
	c.scale = Vector2.ONE * amount
	t.tween_property(c, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _fade(c: Control, show: bool) -> void:
	var old: Tween = _tweens.get(c)
	if show:
		if c.visible and not c.has_meta("fading") and c.modulate.a > 0.99:
			return
		if old and old.is_valid():
			old.kill()
		c.remove_meta("fading")
		c.visible = true
		var t := c.create_tween()
		_tweens[c] = t
		t.tween_property(c, "modulate:a", 1.0, 0.3).set_trans(Tween.TRANS_SINE)
	else:
		if not c.visible or c.has_meta("fading"):
			return
		if old and old.is_valid():
			old.kill()
		c.set_meta("fading", true)
		var t := c.create_tween()
		_tweens[c] = t
		t.tween_property(c, "modulate:a", 0.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		t.tween_callback(func() -> void:
			c.visible = false
			c.remove_meta("fading"))


func _ui_open() -> bool:
	var ev := get_node_or_null("/root/Events")
	return ev != null and ev.ui_open
