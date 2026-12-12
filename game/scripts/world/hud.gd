extends CanvasLayer
## On-screen UI: clock, interaction prompt, location, messages,
## dialogue box and the archive screen (Tab).

const MESSAGE_SECONDS := 6.0
const MAX_MESSAGES := 4

@onready var clock_label: Label = $Clock
@onready var prompt_label: Label = $Prompt
@onready var location_label: Label = $Location

var _messages: VBoxContainer
var _dialogue_panel: PanelContainer
var _dialogue_speaker: Label
var _dialogue_text: Label
var _dialogue_lines: Array = []
var _archive_panel: PanelContainer
var _archive_text: RichTextLabel
var _goal_label: Label
var _map_panel: PanelContainer
var _map_list: VBoxContainer


func _ready() -> void:
	prompt_label.text = ""
	location_label.text = ""
	_build_goal()
	_build_messages()
	_build_dialogue()
	_build_archive()
	_build_map()
	Events.map_requested.connect(_open_map)
	Events.message.connect(_on_message)
	Events.dialogue_requested.connect(_on_dialogue)
	# Follow the first player; a co-op version would follow the local player.
	await get_tree().process_frame
	var player := get_tree().get_first_node_in_group("player")
	if player:
		player.prompt_changed.connect(func(t: String) -> void: prompt_label.text = t)
	var ship := get_tree().get_first_node_in_group("ship")
	if ship:
		ship.player_boarded.connect(func(_p: Node3D) -> void: location_label.text = "Aboard Pelicarn")
		ship.player_left.connect(func(_p: Node3D) -> void: location_label.text = "")


func _process(_delta: float) -> void:
	clock_label.text = GameClock.describe() + ("  (night)" if GameClock.is_night() else "")
	prompt_label.visible = not Events.ui_open
	_goal_label.text = "Goal: " + Goals.current(get_tree())


func _input(event: InputEvent) -> void:
	if _dialogue_panel.visible:
		if event.is_action_pressed("interact") or event.is_action_pressed("jump") \
				or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			_next_line()
			get_viewport().set_input_as_handled()
		return
	if _map_panel.visible:
		if event.is_action_pressed("ui_release_mouse") or event.is_action_pressed("open_archive"):
			_close_map()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("open_archive"):
		_toggle_archive()
		get_viewport().set_input_as_handled()
	elif _archive_panel.visible and event.is_action_pressed("ui_release_mouse"):
		_toggle_archive()
		get_viewport().set_input_as_handled()


# --- Goal -------------------------------------------------------------------

func _build_goal() -> void:
	_goal_label = _make_label("", 22)
	_goal_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.55))
	_goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_goal_label.anchor_left = 0.5
	_goal_label.anchor_right = 0.5
	_goal_label.offset_left = -420
	_goal_label.offset_right = 420
	_goal_label.offset_top = 14
	add_child(_goal_label)


# --- Messages ---------------------------------------------------------------

func _build_messages() -> void:
	_messages = VBoxContainer.new()
	_messages.position = Vector2(20, 110)
	_messages.custom_minimum_size = Vector2(700, 0)
	add_child(_messages)


func _on_message(text: String) -> void:
	var l := _make_label(text, 20)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(700, 0)
	_messages.add_child(l)
	while _messages.get_child_count() > MAX_MESSAGES:
		_messages.get_child(0).free()
	var tween := l.create_tween()
	tween.tween_interval(MESSAGE_SECONDS)
	tween.tween_property(l, "modulate:a", 0.0, 1.0)
	tween.tween_callback(l.queue_free)


# --- Dialogue ---------------------------------------------------------------

func _build_dialogue() -> void:
	_dialogue_panel = _make_panel()
	_dialogue_panel.anchor_left = 0.5
	_dialogue_panel.anchor_right = 0.5
	_dialogue_panel.anchor_top = 1.0
	_dialogue_panel.anchor_bottom = 1.0
	_dialogue_panel.offset_left = -450
	_dialogue_panel.offset_right = 450
	_dialogue_panel.offset_top = -260
	_dialogue_panel.offset_bottom = -70
	var box := VBoxContainer.new()
	_dialogue_panel.add_child(box)
	_dialogue_speaker = _make_label("", 24)
	_dialogue_speaker.add_theme_color_override("font_color", Color(1.0, 0.8, 0.4))
	box.add_child(_dialogue_speaker)
	_dialogue_text = _make_label("", 22)
	_dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_dialogue_text)
	var hint := _make_label("E to continue", 16)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.modulate = Color(1, 1, 1, 0.6)
	box.add_child(hint)
	_dialogue_panel.visible = false
	add_child(_dialogue_panel)


func _on_dialogue(speaker: String, lines: Array) -> void:
	_dialogue_lines = lines.duplicate()
	_dialogue_speaker.text = speaker
	_dialogue_panel.visible = true
	_archive_panel.visible = false
	Events.ui_open = true
	_next_line()


func _next_line() -> void:
	if _dialogue_lines.is_empty():
		_dialogue_panel.visible = false
		Events.ui_open = false
		return
	_dialogue_text.text = str(_dialogue_lines.pop_front())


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
	_archive_text.add_theme_font_size_override("normal_font_size", 20)
	_archive_text.add_theme_font_size_override("bold_font_size", 26)
	_archive_panel.add_child(_archive_text)
	_archive_panel.visible = false
	add_child(_archive_panel)


func _toggle_archive() -> void:
	_archive_panel.visible = not _archive_panel.visible
	Events.ui_open = _archive_panel.visible
	if _archive_panel.visible:
		_archive_text.text = _archive_bbcode()


func _archive_bbcode() -> String:
	var t := "[b]Pelicarn Archive[/b]\n[color=#bbbbbb]Tab or Esc to close[/color]\n\n"
	var seen := Archive.species_seen()
	if seen.is_empty():
		return t + "No species registered yet. Bring a rescued creature to the archivist."
	for id in seen:
		var sp := SpeciesDB.get_species(id)
		t += "[b]%s[/b]   [color=#bbbbbb](released: %d)[/color]\n%s\n\n" % [sp.name, Archive.data[id].rescues, sp.intro]
		for need_id in SpeciesDB.need_ids(id):
			var n := SpeciesDB.need(id, need_id)
			if Archive.knows(id, need_id):
				t += "[color=#9be37a]Known[/color]  %s: %s\n" % [n.label, n.archive]
			elif Archive.has_note(id, need_id):
				t += "[color=#f0c060]Field note[/color]  %s: %s [i](not tried yet)[/i]\n" % [n.label, n.clue]
			else:
				t += "[color=#888888]Unknown[/color]  %s: ???\n" % n.label
		t += "\n"
	return t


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
	_map_panel.add_child(_map_list)
	_map_panel.visible = false
	add_child(_map_panel)


func _open_map() -> void:
	var ship := get_tree().get_first_node_in_group("ship")
	if ship == null or ship.traveling:
		return
	for child in _map_list.get_children():
		child.queue_free()
	var title := _make_label("World map", 26)
	title.add_theme_color_override("font_color", Color(1.0, 0.8, 0.4))
	_map_list.add_child(title)
	for a in ship.anchors():
		if a == ship.current_anchor:
			_map_list.add_child(_make_label("%s  (you are here)" % a.island_name, 20))
			continue
		var b := Button.new()
		b.text = "Fly to %s" % a.island_name
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(func() -> void:
			_close_map()
			ship.travel_to(a))
		_map_list.add_child(b)
		if a.description != "":
			var d := _make_label(a.description, 18)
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


# --- Helpers ----------------------------------------------------------------

func _make_label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	return l


func _make_panel() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.08, 0.05, 0.88)
	sb.border_color = Color(0.85, 0.65, 0.25)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(18)
	p.add_theme_stylebox_override("panel", sb)
	return p
