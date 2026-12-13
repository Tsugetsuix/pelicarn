extends CanvasLayer
## On-screen UI: clock, supplies and reputation, interaction prompt,
## location, messages, dialogue box, the archive screen (Tab), the world
## map (at the helm) and the workshop (at Nell's workbench).
## Also hosts the tutorial cards (scripts/ui/hud_tutorial.gd), the objective
## marker (scripts/ui/hud_marker.gd) and the morning summary card.
## Shared look: scripts/ui/hud_style.gd.

const MESSAGE_SECONDS := 6.0
const MAX_MESSAGES := 4
## Typewriter speed of the dialogue box, in characters per second.
const TYPE_SPEED := 55.0
## The controls line shows for this many seconds of play (with hints on).
const CONTROLS_SECONDS := 300.0
const MORNING_SECONDS := 12.0

@onready var clock_label: Label = $Clock
@onready var prompt_label: Label = $Prompt
@onready var location_label: Label = $Location

@onready var _full_controls: String = $Controls.text
var _messages: VBoxContainer
var _dialogue_panel: Control
var _dialogue_box: PanelContainer
var _dialogue_plate: PanelContainer
var _dialogue_speaker: Label
var _dialogue_text: Label
var _dialogue_next: HudIcon
var _dialogue_lines: Array = []
var _typing: bool = false
var _archive_panel: PanelContainer
var _archive_text: RichTextLabel
var _goal_label: Label
var _goal_panel: PanelContainer
var _map_panel: PanelContainer
var _map_list: VBoxContainer
var _counters_label: Label
var _workshop_panel: PanelContainer
var _workshop_list: VBoxContainer
var _options_panel: PanelContainer
var _options_list: VBoxContainer

var _clock_panel: PanelContainer
var _clock_icon: HudIcon
var _chips: HBoxContainer
var _chip_supplies: Label
var _chip_rep: Label
var _chip_home: Label
var _prompt_row: PanelContainer
var _prompt_key: PanelContainer
var _controls_row: HBoxContainer
var _controls_sig := ""
var _tutorial_cards: Control
var _marker: Control
var _morning_panel: PanelContainer
var _morning_list: VBoxContainer
var _morning_title: Label
var _morning_left: float = 0.0
var _morning_tween: Tween
var _goal_text := ""
var _headless := DisplayServer.get_name() == "headless"


func _ready() -> void:
	location_label.text = ""
	_build_top_bar()
	_build_goal()
	_build_messages()
	_build_prompt()
	_build_controls()
	_marker = preload("res://scripts/ui/hud_marker.gd").new()
	_marker.name = "ObjectiveMarker"
	add_child(_marker)
	move_child(_marker, 0)
	_tutorial_cards = preload("res://scripts/ui/hud_tutorial.gd").new()
	_tutorial_cards.name = "TutorialCards"
	add_child(_tutorial_cards)
	_build_morning()
	_build_dialogue()
	_build_archive()
	_build_map()
	_build_counters()
	_build_workshop()
	Events.map_requested.connect(_open_map)
	Events.workshop_requested.connect(_open_workshop)
	_build_options()
	Events.options_requested.connect(open_options)
	Events.ending_reached.connect(_on_ending)
	Progress.changed.connect(func() -> void:
		if _workshop_panel.visible:
			_fill_workshop())
	Events.message.connect(_on_message)
	Events.dialogue_requested.connect(_on_dialogue)
	GameClock.hour_changed.connect(_on_hour_changed)
	var settings := get_node_or_null("/root/Settings")
	if settings and settings.has_signal("changed"):
		settings.changed.connect(func() -> void: _controls_sig = "")
	# Follow the player this machine controls (co-op: Net says which one).
	await get_tree().process_frame
	var net := get_node_or_null("/root/Net")
	_follow_player(net.local_player() if net else get_tree().get_first_node_in_group("player"))
	if net:
		net.local_player_changed.connect(_follow_player)
	var ship := get_tree().get_first_node_in_group("ship")
	if ship:
		ship.player_boarded.connect(func(p: Node3D) -> void:
			if p == _player:
				location_label.text = "Aboard Pelicarn")
		ship.player_left.connect(func(p: Node3D) -> void:
			if p == _player:
				location_label.text = "")


var _player: Node3D = null


## Shows the prompt of this player (co-op: the local one changes on joining).
func _follow_player(p: Node3D) -> void:
	if _player and is_instance_valid(_player) and _player.prompt_changed.is_connected(_set_prompt):
		_player.prompt_changed.disconnect(_set_prompt)
	_player = p
	_set_prompt("")
	if p:
		p.prompt_changed.connect(_set_prompt)


func _process(delta: float) -> void:
	var night := GameClock.is_night()
	clock_label.text = GameClock.describe().replace(", ", "  ·  ")
	_clock_icon.set_kind("moon" if night else "sun")
	var show_world := not (_map_panel.visible or _archive_panel.visible or _workshop_panel.visible or _options_panel.visible)
	for widget in [_clock_panel, _chips, location_label, _messages, _tutorial_cards, _marker]:
		widget.visible = show_world
	_prompt_row.visible = not Events.ui_open and prompt_label.text != ""
	var text := Goals.current(get_tree())
	if text != _goal_text:
		_goal_text = text
		_goal_label.text = text
		_fit_goal()
	var tutorial := get_node_or_null("/root/Tutorial")
	var tutorial_on: bool = tutorial != null and tutorial.has_method("is_active") and tutorial.is_active()
	var hide_goal: bool = get_node_or_null("/root/Settings") != null and Settings.get("hide_goal") == true and not tutorial_on
	_goal_panel.visible = show_world and not hide_goal
	_chip_supplies.text = str(Progress.supplies)
	_chip_rep.text = "%d  ·  %s" % [Progress.reputation, UpgradesDB.rank_for(Progress.reputation)]
	_chip_home.text = "%d/%d%s" % [Progress.discovered_count(), SpeciesDB.all_ids().size(), "  ·  Notebook complete!" if Progress.completed else ""]
	_counters_label.text = "Supplies: %d    Reputation: %d (%s)    Discovered: %d of %d    Helped home: %d" % [
		Progress.supplies, Progress.reputation, UpgradesDB.rank_for(Progress.reputation),
		Progress.discovered_count(), SpeciesDB.all_ids().size(), Progress.released_count()]
	_layout()
	_update_controls(tutorial, show_world)
	_update_dialogue(delta)
	if _morning_panel.visible and not _morning_panel.has_meta("sliding"):
		_morning_panel.visible = show_world
	if _morning_left > 0.0 and not Events.ui_open:
		_morning_left -= delta
		if _morning_left <= 0.0:
			_fade_out(_morning_panel, Vector2(0, -16))


func _input(event: InputEvent) -> void:
	if _dialogue_panel.visible:
		if event.is_action_pressed("interact") or event.is_action_pressed("jump") \
				or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			if _typing:
				_finish_typing()
			else:
				_next_line()
			get_viewport().set_input_as_handled()
		return
	if _map_panel.visible:
		if event.is_action_pressed("ui_release_mouse") or event.is_action_pressed("open_archive"):
			_close_map()
			get_viewport().set_input_as_handled()
		return
	if _options_panel.visible:
		if event.is_action_pressed("ui_release_mouse") or event.is_action_pressed("open_archive") \
				or event.is_action_pressed("interact"):
			close_options()
			get_viewport().set_input_as_handled()
		return
	if _workshop_panel.visible:
		if event.is_action_pressed("ui_release_mouse") or event.is_action_pressed("open_archive") \
				or event.is_action_pressed("interact"):
			_close_workshop()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("open_archive"):
		_toggle_archive()
		get_viewport().set_input_as_handled()
	elif _archive_panel.visible and event.is_action_pressed("ui_release_mouse"):
		_toggle_archive()
		get_viewport().set_input_as_handled()


func _play_ui(sound: String) -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_ui"):
		audio.play_ui(sound)


# --- Layout -----------------------------------------------------------------

## Places the top bar, goal line, cards and toasts for the window size.
func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	_clock_panel.position = Vector2(16, 12)
	_clock_panel.size = _clock_panel.get_combined_minimum_size()
	_chips.size = _chips.get_combined_minimum_size()
	_chips.position = Vector2(vp.x - _chips.size.x - 16, 12)
	location_label.size = Vector2(400, 30)
	location_label.position = Vector2(vp.x - 416, _chips.position.y + _chips.size.y + 6)
	# Goal: in the top bar when there's room, otherwise on its own row.
	var side := maxf(_clock_panel.size.x, _chips.size.x) + 32
	var room := vp.x - side * 2
	var top := 12.0
	if room < 440:
		room = minf(760, vp.x - 60)
		top = _clock_panel.position.y + _clock_panel.size.y + 8
	var gp_size := _goal_panel.get_combined_minimum_size()
	var max_w := minf(room, 760)
	if _goal_label.custom_minimum_size.x != max_w - 32 and gp_size.x > max_w:
		_fit_goal()
		gp_size = _goal_panel.get_combined_minimum_size()
	_goal_panel.size = gp_size
	_goal_panel.position = Vector2((vp.x - gp_size.x) * 0.5, top)
	_goal_room = max_w
	var below_goal := _goal_panel.position.y + gp_size.y + 10 if _goal_panel.visible else 60.0
	_messages.position = Vector2(16, _clock_panel.position.y + _clock_panel.size.y + 12)
	_morning_panel.size = _morning_panel.get_combined_minimum_size()
	if not _morning_panel.has_meta("sliding"):
		# Centred, but clear of the tutorial cards on the right.
		var mx := (vp.x - _morning_panel.size.x) * 0.5
		if _tutorial_cards.get("_step_card") and _tutorial_cards._step_card.visible:
			mx = minf(mx, vp.x - 392 - 14 - _morning_panel.size.x)
		_morning_panel.position = Vector2(maxf(16, mx), below_goal + 6)
	# Tutorial cards on the right, below the chips and clear of the goal line.
	var cards_top := location_label.position.y + 34
	var goal_rect := Rect2(_goal_panel.position, gp_size)
	if goal_rect.end.x > vp.x - 392 and _goal_panel.visible:
		cards_top = maxf(cards_top, goal_rect.end.y + 10)
	_tutorial_cards.set("cards_top", cards_top)


var _goal_room := 760.0


func _fit_goal() -> void:
	var font := HudStyle.body_font()
	var want := font.get_string_size(_goal_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 6
	_goal_label.custom_minimum_size.x = minf(want, _goal_room - 32)
	_goal_label.size.x = _goal_label.custom_minimum_size.x
	_goal_panel.reset_size()


# --- Top bar: clock and counters ----------------------------------------------

func _build_top_bar() -> void:
	_clock_panel = HudStyle.panel(HudStyle.PANEL_BG, 14, 0, 7)
	add_child(_clock_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_clock_panel.add_child(row)
	_clock_icon = HudIcon.make("sun", 26)
	row.add_child(_clock_icon)
	clock_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	clock_label.reparent(row, false)
	_restyle(clock_label, 21, true, HudStyle.CREAM)

	_chips = HBoxContainer.new()
	_chips.add_theme_constant_override("separation", 8)
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chips)
	_chip_supplies = _chip("supplies", "Supplies")
	_chip_rep = _chip("reputation", "Reputation and rank")
	_chip_home = _chip("home", "Species helped home")

	location_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_restyle(location_label, 17, false, HudStyle.SKY)
	location_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _chip(icon: String, tip: String) -> Label:
	var p := HudStyle.panel(HudStyle.PANEL_BG, 13, 0, 6)
	p.tooltip_text = tip
	_chips.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	p.add_child(row)
	row.add_child(HudIcon.make(icon, 20))
	var l := HudStyle.label("", 18, true, HudStyle.CREAM)
	row.add_child(l)
	return l


func _restyle(l: Label, size: int, heading: bool, color: Color) -> void:
	l.add_theme_font_override("font", HudStyle.heading_font() if heading else HudStyle.body_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 0.9))
	l.add_theme_constant_override("outline_size", 4)


# --- Goal -------------------------------------------------------------------

func _build_goal() -> void:
	_goal_panel = HudStyle.panel(Color(0.14, 0.1, 0.07, 0.72), 16, 0, 8)
	add_child(_goal_panel)
	_goal_label = HudStyle.label("", 20, false, Color(1.0, 0.9, 0.62))
	_goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_goal_panel.add_child(_goal_label)


## The goal line's full text (also shown at the top of the archive).
func goal_text() -> String:
	return Goals.current(get_tree())


# --- Messages (toasts) -----------------------------------------------------------

func _build_messages() -> void:
	_messages = VBoxContainer.new()
	_messages.add_theme_constant_override("separation", 6)
	_messages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_messages)


func _on_message(text: String) -> void:
	var p := HudStyle.panel(Color(0.14, 0.1, 0.07, 0.8), 12, 0, 7)
	var l := HudStyle.label(text, 17)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var w := HudStyle.body_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 8
	l.custom_minimum_size = Vector2(minf(w, 460), 0)
	p.add_child(l)
	_messages.add_child(p)
	while _messages.get_child_count() > MAX_MESSAGES:
		_messages.get_child(0).free()
	l.position.x = -30
	p.modulate.a = 0.0
	var tween := p.create_tween()
	tween.tween_property(p, "modulate:a", 1.0, 0.25)
	tween.tween_interval(MESSAGE_SECONDS)
	tween.tween_property(p, "modulate:a", 0.0, 0.8)
	tween.tween_callback(p.queue_free)


# --- Prompt (key cap + text, lower centre) ------------------------------------------

func _build_prompt() -> void:
	_prompt_row = HudStyle.panel(Color(0.14, 0.1, 0.07, 0.72), 14, 0, 7)
	_prompt_row.anchor_left = 0.5
	_prompt_row.anchor_right = 0.5
	_prompt_row.anchor_top = 1.0
	_prompt_row.anchor_bottom = 1.0
	_prompt_row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt_row.offset_bottom = -150
	add_child(_prompt_row)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_prompt_row.add_child(row)
	_prompt_key = HudStyle.key_cap("E", 18)
	_prompt_key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_prompt_key)
	prompt_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	prompt_label.reparent(row, false)
	prompt_label.text = ""
	_restyle(prompt_label, 20, false, HudStyle.CREAM)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


## Shows an interaction prompt. "E: Pick up..." becomes a key cap (with the key
## actually bound to interact) and "Pick up...".
func _set_prompt(text: String) -> void:
	var t := text.strip_edges()
	var has_key := t.begins_with("E:")
	if has_key:
		t = t.substr(2).strip_edges()
		(_prompt_key.get_child(0) as Label).text = HudStyle.key_name("interact")
	_prompt_key.visible = has_key
	prompt_label.text = t
	_prompt_row.reset_size()
	_prompt_row.offset_left = 0
	_prompt_row.offset_right = 0


# --- Controls line ------------------------------------------------------------------

func _build_controls() -> void:
	$Controls.visible = false
	_controls_row = HBoxContainer.new()
	_controls_row.add_theme_constant_override("separation", 6)
	_controls_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_controls_row)


func _update_controls(tutorial: Node, show_world: bool) -> void:
	var early: bool = tutorial == null or float(tutorial.get("play_time")) < CONTROLS_SECONDS
	_controls_row.visible = show_world and early and HudStyle.hints_on() and not Events.ui_open
	if not _controls_row.visible:
		return
	var vp := get_viewport().get_visible_rect().size
	var compact := vp.x < 1400
	var pairs := [[HudStyle.move_keys(), "Move"], [HudStyle.look_name(), "Look"], [HudStyle.key_name("jump"), "Jump"],
		[HudStyle.key_name("sprint"), "Run"], [HudStyle.key_name("crouch"), "Sneak"], [HudStyle.key_name("interact"), "Use"],
		[HudStyle.key_name("toss"), "Treat"], [HudStyle.key_name("open_archive"), "Archive"]]
	if not compact:
		pairs.append([HudStyle.key_name("time_skip"), "Wait 1h"])
		pairs.append([HudStyle.key_name("toggle_camera"), "Camera"])
	var sig := str(pairs)
	if sig != _controls_sig:
		_controls_sig = sig
		for child in _controls_row.get_children():
			child.free()
		for pair in pairs:
			_controls_row.add_child(HudStyle.key_cap(pair[0], 15))
			var l := HudStyle.label(pair[1], 16, false, HudStyle.CREAM)
			l.custom_minimum_size.x = l.get_combined_minimum_size().x + 10
			_controls_row.add_child(l)
		_controls_row.reset_size()
	_controls_row.position = Vector2(18, vp.y - _controls_row.size.y - 16)


# --- Morning summary (the daily hook) --------------------------------------------------

func _build_morning() -> void:
	_morning_panel = HudStyle.panel(Color(0.14, 0.1, 0.07, 0.88), 18, 2, 14)
	_morning_panel.custom_minimum_size = Vector2(500, 0)
	_morning_panel.visible = false
	add_child(_morning_panel)
	_morning_list = VBoxContainer.new()
	_morning_list.add_theme_constant_override("separation", 6)
	_morning_panel.add_child(_morning_list)
	_morning_title = HudStyle.label("", 24, true, HudStyle.GOLD)
	_morning_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_morning_list.add_child(_morning_title)


func _on_hour_changed(hour: int) -> void:
	if hour != 7:
		return
	# Let the lookouts (creature spawners) do their 07:00 rounds first.
	await get_tree().process_frame
	await get_tree().process_frame
	show_morning_summary()


## Shows this morning's summary card: new patients, who's nearly ready, an
## affordable upgrade and a rumour. Hides by itself after a few seconds.
func show_morning_summary() -> void:
	var lines: Array = MorningReport.lines(get_tree())
	while _morning_list.get_child_count() > 1:
		_morning_list.get_child(1).free()
	_morning_title.text = "Good morning!  Day %d" % GameClock.day
	for line in lines.slice(0, 5):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(HudIcon.make(line[0], 22))
		var l := HudStyle.label(line[1], 18, false, HudStyle.CREAM if line[0] != "rumour" else Color(0.86, 0.82, 1.0))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(440, 0)
		row.add_child(l)
		_morning_list.add_child(row)
	_morning_panel.reset_size()
	_morning_left = MORNING_SECONDS
	_morning_panel.visible = true
	_morning_panel.modulate.a = 0.0
	_morning_panel.set_meta("sliding", true)
	_layout()
	var y := _morning_panel.position.y
	_morning_panel.position.y = y - 20
	if _morning_tween and _morning_tween.is_valid():
		_morning_tween.kill()
	var tw := _morning_panel.create_tween().set_parallel()
	_morning_tween = tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_morning_panel, "position:y", y, 0.45)
	tw.tween_property(_morning_panel, "modulate:a", 1.0, 0.4)
	tw.chain().tween_callback(func() -> void: _morning_panel.remove_meta("sliding"))
	_play_ui("open")


func morning_summary_visible() -> bool:
	return _morning_panel.visible


func _fade_out(p: Control, by: Vector2) -> void:
	p.set_meta("sliding", true)
	if _morning_tween and _morning_tween.is_valid():
		_morning_tween.kill()
	var tw := p.create_tween().set_parallel()
	_morning_tween = tw
	tw.tween_property(p, "position", p.position + by, 0.35)
	tw.tween_property(p, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(func() -> void:
		p.visible = false
		p.remove_meta("sliding"))


# --- Dialogue ---------------------------------------------------------------

func _build_dialogue() -> void:
	_dialogue_panel = Control.new()
	_dialogue_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_panel.anchor_left = 0.5
	_dialogue_panel.anchor_right = 0.5
	_dialogue_panel.anchor_top = 1.0
	_dialogue_panel.anchor_bottom = 1.0
	_dialogue_panel.offset_left = -440
	_dialogue_panel.offset_right = 440
	_dialogue_panel.offset_top = -200
	_dialogue_panel.offset_bottom = -44
	_dialogue_box = HudStyle.panel(HudStyle.PANEL_SOLID, 18, 3, 18)
	_dialogue_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dialogue_box.add_theme_stylebox_override("panel", _dialogue_style())
	_dialogue_panel.add_child(_dialogue_box)
	var box := VBoxContainer.new()
	_dialogue_box.add_child(box)
	_dialogue_text = HudStyle.label("", 22)
	_dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dialogue_text.add_theme_constant_override("line_spacing", 4)
	box.add_child(_dialogue_text)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_theme_constant_override("separation", 8)
	box.add_child(foot)
	_dialogue_next = HudIcon.make("next", 20)
	foot.add_child(_dialogue_next)
	# Name plate over the top-left corner.
	_dialogue_plate = HudStyle.panel(HudStyle.BRASS, 10, 0, 5)
	_dialogue_plate.position = Vector2(26, -20)
	_dialogue_panel.add_child(_dialogue_plate)
	_dialogue_speaker = HudStyle.label("", 20, true, Color(0.2, 0.12, 0.05))
	_dialogue_speaker.add_theme_constant_override("outline_size", 0)
	_dialogue_plate.add_child(_dialogue_speaker)
	_dialogue_panel.visible = false
	add_child(_dialogue_panel)


func _dialogue_style() -> StyleBoxFlat:
	var sb := HudStyle.panel_style(HudStyle.PANEL_SOLID, 18, 3, 18)
	sb.content_margin_top = 26
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	return sb


func _on_dialogue(speaker: String, lines: Array) -> void:
	_dialogue_lines = lines.duplicate()
	_dialogue_speaker.text = speaker
	_dialogue_plate.visible = speaker != ""
	_dialogue_plate.reset_size()
	_dialogue_panel.visible = true
	_archive_panel.visible = false
	Events.ui_open = true
	_play_ui("open")
	_next_line()


func _next_line() -> void:
	if _dialogue_lines.is_empty():
		_dialogue_panel.visible = false
		_typing = false
		Events.ui_open = false
		return
	_dialogue_text.text = str(_dialogue_lines.pop_front())
	_dialogue_text.visible_characters = 0
	_typing = not _headless
	if not _typing:
		_finish_typing()


func _finish_typing() -> void:
	_typing = false
	_dialogue_text.visible_characters = -1


func _update_dialogue(delta: float) -> void:
	if not _dialogue_panel.visible:
		return
	if _typing:
		_dialogue_text.visible_characters += maxi(1, int(TYPE_SPEED * delta + 0.5))
		if _dialogue_text.visible_characters >= _dialogue_text.get_total_character_count():
			_finish_typing()
	_dialogue_next.visible = not _typing
	_dialogue_next.position.y = sin(Time.get_ticks_msec() / 180.0) * 3.0


func is_dialogue_open() -> bool:
	return _dialogue_panel.visible


# --- Archive screen ---------------------------------------------------------

func _build_archive() -> void:
	_archive_panel = _make_panel()
	_archive_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_archive_panel.offset_left = 200
	_archive_panel.offset_right = -200
	_archive_panel.offset_top = 80
	_archive_panel.offset_bottom = -80
	_archive_text = RichTextLabel.new()
	_archive_text.bbcode_enabled = true
	_archive_text.add_theme_font_override("normal_font", HudStyle.body_font())
	_archive_text.add_theme_font_override("bold_font", HudStyle.heading_font())
	_archive_text.add_theme_font_override("italics_font", HudStyle.body_font())
	_archive_text.add_theme_font_size_override("normal_font_size", 19)
	_archive_text.add_theme_font_size_override("bold_font_size", 24)
	_archive_text.add_theme_font_size_override("italics_font_size", 19)
	_archive_text.add_theme_color_override("default_color", HudStyle.CREAM)
	_archive_panel.add_child(_archive_text)
	_archive_panel.visible = false
	add_child(_archive_panel)


func _toggle_archive() -> void:
	_archive_panel.visible = not _archive_panel.visible
	Events.ui_open = _archive_panel.visible
	if _archive_panel.visible:
		_archive_text.text = _archive_bbcode()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _archive_bbcode() -> String:
	var t := "[b]Field notebook[/b]   %d of %d species discovered, %d helped home" % [Progress.discovered_count(), SpeciesDB.all_ids().size(), Progress.released_count()] + "\n[color=#bbbbbb]Scroll to read more. Tab or Esc to close[/color]\n"
	t += "[color=#ffd36b]Goal:[/color] %s\n" % Goals.current(get_tree())
	t += "Seas: "
	for sea_id in IslandsDB.SEA_ORDER:
		var sea: Dictionary = UpgradesDB.SEAS[sea_id]
		var mark := "charted" if sea_id in Progress.charted else ("open" if Progress.can_enter_sea(sea_id) else "locked")
		t += "%s %d/%d (%s)   " % [sea.name, Progress.discovered_count(sea_id), Progress.species_in_sea(sea_id).size(), mark]
	var next := UpgradesDB.next_rank(Progress.reputation)
	t += "\nHonours: [b]%s[/b]%s\n" % [UpgradesDB.rank_for(Progress.reputation), "" if next.is_empty() else "   (next: %s at reputation %d)" % [next[1], next[0]]]
	t += "[color=#bbbbbb]Get close to wild animals to discover them. Stay quiet and watch them eat, shelter, bathe and sleep to fill their pages.[/color]\n\n"
	var found: Array = SpeciesDB.all_ids().filter(func(id): return Archive.is_discovered(id))
	if found.is_empty():
		return t + "No species discovered yet. Go ashore and look around."
	for id in found:
		var sp := SpeciesDB.get_species(id)
		var where: Array = IslandsDB.islands_of(id).map(func(i): return _island_label(i))
		t += "[b]%s[/b]   [color=#bbbbbb]%s · %d/%d needs known · helped home: %d[/color]\n%s\n" % [sp.name,
			", ".join(where) if not where.is_empty() else "?", Archive.needs_known(id), SpeciesDB.need_ids(id).size(),
			int(Archive.data[id].get("rescues", 0)), sp.get("intro", "")]
		for need_id in SpeciesDB.need_ids(id):
			var n := SpeciesDB.need(id, need_id)
			if Archive.knows(id, need_id):
				t += "[color=#9be37a]Known[/color]  %s: %s\n" % [n.label, n.archive]
			elif Archive.has_note(id, need_id):
				t += "[color=#f0c060]Field note[/color]  %s: %s [i](not tried in care yet)[/i]\n" % [n.label, n.clue if str(n.clue) != "" else n.archive]
			else:
				t += "[color=#888888]Unknown[/color]  %s: ???\n" % n.label
		t += "\n"
	return t


func _island_label(island_id: String) -> String:
	var ship := get_tree().get_first_node_in_group("ship")
	var a: Node = ship.find_anchor(island_id) if ship else null
	return a.island_name if a else island_id.capitalize()


# --- World map --------------------------------------------------------------

func _build_map() -> void:
	_map_panel = _make_panel()
	_map_panel.anchor_left = 0.5
	_map_panel.anchor_right = 0.5
	_map_panel.anchor_top = 0.5
	_map_panel.anchor_bottom = 0.5
	_map_panel.offset_left = -380
	_map_panel.offset_right = 380
	_map_panel.offset_top = -230
	_map_panel.offset_bottom = 230
	_map_list = VBoxContainer.new()
	_map_list.add_theme_constant_override("separation", 12)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_map_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_panel.add_child(scroll)
	scroll.add_child(_map_list)
	_map_panel.visible = false
	add_child(_map_panel)


func _open_map() -> void:
	var ship := get_tree().get_first_node_in_group("ship")
	if ship == null or ship.traveling:
		return
	for child in _map_list.get_children():
		child.queue_free()
	_map_list.get_parent().scroll_vertical = 0
	var title := _make_label("World map   ·   Scroll for more destinations", 23)
	title.add_theme_color_override("font_color", Color(1.0, 0.8, 0.4))
	_map_list.add_child(title)
	var lookout := Progress.is_built("crows_nest")
	var sorted: Array = ship.anchors()
	sorted.sort_custom(func(x, y): return IslandsDB.SEA_ORDER.find(x.sea_id) < IslandsDB.SEA_ORDER.find(y.sea_id))
	var last_sea := ""
	for a in sorted:
		if a.sea_id != last_sea:
			last_sea = a.sea_id
			var sea: Dictionary = UpgradesDB.SEAS.get(last_sea, {})
			var header := _make_label(sea.get("name", last_sea), 22)
			header.add_theme_color_override("font_color", Color(0.6, 0.85, 1.0) if Progress.can_enter_sea(last_sea) else Color(0.6, 0.6, 0.6))
			_map_list.add_child(header)
		var spotted := "  [Injured creature spotted!]" if lookout and a.has_injured_creature() else ""
		if a == ship.current_anchor:
			_map_list.add_child(_make_label("%s  (you are here)%s" % [a.island_name, spotted], 20))
			continue
		var b := Button.new()
		b.text = "Fly to %s%s" % [a.island_name, spotted]
		b.add_theme_font_size_override("font_size", 22)
		if not a.is_reachable():
			b.disabled = true
			b.text = "%s  (locked)" % a.island_name
			b.tooltip_text = a.locked_reason()
		b.pressed.connect(func() -> void:
			_close_map()
			ship.travel_to(a))
		_map_list.add_child(b)
		if not a.is_reachable():
			var r := _make_label(a.locked_reason(), 18)
			r.add_theme_color_override("font_color", Color(1.0, 0.6, 0.5))
			_map_list.add_child(r)
		elif a.description != "" or Progress.is_built("map_room"):
			var text: String = a.description
			if Progress.is_built("map_room"):
				var ids: Array = IslandsDB.species_of_island(a.island_id)
				var missing := ids.filter(func(id): return not Archive.is_registered(id)).size()
				text += ("  Juno's chart: %d species here not yet in the archive." % missing) if missing > 0 else "  Juno's chart: every species here is in the archive."
			var d := _make_label(text, 18)
			d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d.modulate = Color(1, 1, 1, 0.8)
			_map_list.add_child(d)
	var hint := _make_label("Click an island to fly there. Esc to close.", 16)
	hint.modulate = Color(1, 1, 1, 0.6)
	_map_list.add_child(hint)
	_map_panel.visible = true
	Events.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_map() -> void:
	_map_panel.visible = false
	Events.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# --- Workshop (Nell's workbench) ---------------------------------------------

func _build_counters() -> void:
	# Kept for older code that reads it; the chips at the top right replace it.
	_counters_label = _make_label("", 18)
	_counters_label.visible = false
	add_child(_counters_label)


func _build_workshop() -> void:
	_workshop_panel = _make_panel()
	_workshop_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_workshop_panel.anchor_left = 0.1
	_workshop_panel.anchor_right = 0.9
	_workshop_panel.offset_top = 70
	_workshop_panel.offset_bottom = -70
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_workshop_panel.add_child(scroll)
	_workshop_list = VBoxContainer.new()
	_workshop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_workshop_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_workshop_list)
	_workshop_panel.visible = false
	add_child(_workshop_panel)


func _open_workshop() -> void:
	_fill_workshop()
	_workshop_panel.visible = true
	_archive_panel.visible = false
	Events.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_workshop() -> void:
	_workshop_panel.visible = false
	Events.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _fill_workshop() -> void:
	for child in _workshop_list.get_children():
		child.queue_free()
	var title := _make_label("Workshop", 26)
	title.add_theme_color_override("font_color", Color(1.0, 0.8, 0.4))
	_workshop_list.add_child(title)
	_workshop_list.add_child(_make_label("You have %d supplies and %d reputation." % [Progress.supplies, Progress.reputation], 18))
	var section := ""
	for u in UpgradesDB.UPGRADES:
		var this_section: String = "Rescue tools" if u.get("kind", "") == "tool" else "Ship"
		if this_section != section:
			section = this_section
			var header := _make_label(section, 22)
			header.add_theme_color_override("font_color", Color(0.6, 0.85, 1.0))
			_workshop_list.add_child(header)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var b := Button.new()
		b.custom_minimum_size = Vector2(300, 0)
		b.add_theme_font_size_override("font_size", 20)
		var why := Progress.why_not(u.id)
		if why == "":
			b.text = "Build %s (%d supplies)" % [u.name, u.supplies]
			var id: String = u.id
			b.pressed.connect(func() -> void: Progress.build(id))
		else:
			b.text = u.name
			b.disabled = true
		row.add_child(b)
		var status := _make_label(why if why != "" else "Ready to build", 18)
		status.add_theme_color_override("font_color",
			Color(0.6, 0.9, 0.5) if why == "" or why == "Built" else Color(1.0, 0.75, 0.5))
		row.add_child(status)
		_workshop_list.add_child(row)
		var d := _make_label(u.text, 16)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.modulate = Color(1, 1, 1, 0.75)
		_workshop_list.add_child(d)
	var hint := _make_label("Earn supplies from releases, crew jobs and daily gathering. Esc to close.", 16)
	hint.modulate = Color(1, 1, 1, 0.6)
	_workshop_list.add_child(hint)


# --- Care option picker (food crate, nook, basin, lamp) ----------------------

const OPTION_TITLES := {"food": "Food crate: what goes in the bowl?", "nook": "Nook: where does it rest?",
	"basin": "Basin: what goes in it?", "lamp": "Lamp: when is the space dim?"}


func _build_options() -> void:
	_options_panel = _make_panel()
	_options_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_options_panel.anchor_left = 0.5
	_options_panel.anchor_right = 0.5
	_options_panel.offset_top = 90
	_options_panel.offset_bottom = -90
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_options_panel.add_child(scroll)
	_options_list = VBoxContainer.new()
	_options_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_options_list)
	_options_panel.visible = false
	add_child(_options_panel)


func open_options(enclosure: Node, setting: String) -> void:
	# Fit the window: two columns of options when there's room, else one.
	var vp := get_viewport().get_visible_rect().size
	var width := minf(880.0, vp.x - 120.0)
	_options_panel.offset_left = -width * 0.5
	_options_panel.offset_right = width * 0.5
	_options_panel.offset_top = 70 if vp.y < 800 else 90
	_options_panel.offset_bottom = -_options_panel.offset_top
	var columns := 2 if width >= 700 else 1
	var button_width := (width - 40 - 10 * (columns - 1)) / columns - 4
	for child in _options_list.get_children():
		child.queue_free()
	# Hands-on care: the node says what to list (pantry crate, pump, nook store,
	# or a pen's read-only record "view:<setting>"); see picker_spec().
	var spec: Dictionary = {}
	if enclosure.has_method("picker_spec"):
		spec = enclosure.picker_spec(setting)
	else:
		spec = {"title": OPTION_TITLES.get(setting, setting), "options": enclosure.OPTIONS[setting],
			"labels": enclosure.LABELS, "current": enclosure.settings.get(setting, ""), "hint": "",
			"read_only": false, "footer": "Click an option. Esc to close."}
	var read_only: bool = spec.get("read_only", false)
	var labels: Dictionary = spec.get("labels", {})
	var title := _make_label(str(spec.get("title", setting)), 24)
	title.add_theme_color_override("font_color", Color(1.0, 0.8, 0.4))
	_options_list.add_child(title)
	var hint_text := str(spec.get("hint", ""))
	if hint_text != "":
		var h := _make_label(hint_text, 17)
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.custom_minimum_size = Vector2(width - 50, 0)
		h.modulate = Color(1, 1, 1, 0.8)
		_options_list.add_child(h)
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 6)
	_options_list.add_child(grid)
	var current := str(spec.get("current", ""))
	for value in spec.get("options", []):
		var v: String = value
		if read_only:
			# The pen's record: a plain list, the current setting marked.
			var l := _make_label(("> " if v == current else "   ") + str(labels.get(v, v)) + ("  (now)" if v == current else ""), 19)
			l.custom_minimum_size = Vector2(button_width, 0)
			l.modulate = Color(1.0, 0.85, 0.45) if v == current else Color(1, 1, 1, 0.55)
			grid.add_child(l)
			continue
		var b := Button.new()
		b.text = str(labels.get(v, v))
		b.custom_minimum_size = Vector2(button_width, 0)
		b.add_theme_font_size_override("font_size", 19)
		if current != "" and current == v:
			b.text = "> " + b.text + " (now)"
		b.pressed.connect(func() -> void:
			if enclosure.has_method("picker_choose"):
				enclosure.picker_choose(setting, v)
			else:
				enclosure.set_option(setting, v)
			close_options())
		grid.add_child(b)
	var close := _make_label(str(spec.get("footer", "Click an option. Esc to close.")), 16)
	close.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	close.custom_minimum_size = Vector2(width - 50, 0)
	close.modulate = Color(1, 1, 1, 0.6)
	_options_list.add_child(close)
	_options_panel.visible = true
	_archive_panel.visible = false
	Events.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_options() -> void:
	_options_panel.visible = false
	Events.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# --- The ending --------------------------------------------------------------

func _on_ending() -> void:
	Events.notify("Every creature found. Every sea open. The Pelicarn Archive is complete!")
	Events.say("Archivist Wren", [
		"I... I've just written the last entry. Every creature in every sea. Do you know what that means?",
		"When we set out, the archive was a box of half-remembered notes. Now it's the finest record of wild things anywhere under the sky.",
		"The harbours are lighting lanterns for us tonight. Nell says it's the first time she's seen Bo cry over something that wasn't onions.",
		"From today, the crew calls you %s. And Pelicarn will keep flying: there are always more creatures that need a hand." % UpgradesDB.rank_for(Progress.reputation),
		"(You've found everything! Keep playing as long as you like: injured creatures still turn up every morning.)",
	])


# --- Helpers ----------------------------------------------------------------

func _make_label(text: String, size: int) -> Label:
	return HudStyle.label(text, size, size >= 22)


func _make_panel() -> PanelContainer:
	var p := HudStyle.panel(HudStyle.PANEL_SOLID, 16, 3, 18)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	return p
