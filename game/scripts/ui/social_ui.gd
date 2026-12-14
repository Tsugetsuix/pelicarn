extends Control
## Chat log, chat box and the emote wheel (added to the HUD by Social).
##
## Chat (Enter): a line box opens bottom-left; Enter sends, Esc cancels.
## Emotes: hold G (or LB) for the wheel, point with the mouse or stick, let
## go to send; a quick tap repeats the last emote. While it is up this player
## stands still (Events.ui_open), and it sits below a big island title.

const LOG_LINES := 7
const LINE_SECONDS := 12.0
const WHEEL_RADIUS := 215.0

var _log: VBoxContainer
var _chat_edit: LineEdit
var _input_panel: PanelContainer
var _wheel: Control
var _wheel_open := false
var _wheel_choice := ""
var _wheel_pressed_at := 0.0
var _wheel_items := {}
var _last_emote := "wave"
var _mouse_was_captured := false
var _held_ui := false
var _wheel_hint: Label
## The wheel holds Events.ui_open while it is up (the left stick doesn't walk).
var _wheel_held_ui := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_log()
	_build_input()
	_build_wheel()
	Social.chat_received.connect(_on_chat)
	Social.chat_notice.connect(func(t: String) -> void: _add_line("[color=#c8b89a][i]%s[/i][/color]" % _esc(t)))


func _style(alpha: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.08, 0.05, alpha)
	sb.border_color = Color(0.85, 0.65, 0.25, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(10)
	return sb


func _build_log() -> void:
	_log = VBoxContainer.new()
	_log.name = "ChatLog"
	_log.anchor_top = 1.0
	_log.anchor_bottom = 1.0
	_log.offset_left = 20
	_log.offset_right = 560
	_log.offset_top = -480
	_log.offset_bottom = -250
	_log.alignment = BoxContainer.ALIGNMENT_END
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log.add_theme_constant_override("separation", 2)
	add_child(_log)


func _build_input() -> void:
	_input_panel = PanelContainer.new()
	_input_panel.add_theme_stylebox_override("panel", _style(0.92))
	_input_panel.anchor_top = 1.0
	_input_panel.anchor_bottom = 1.0
	_input_panel.offset_left = 20
	_input_panel.offset_right = 560
	_input_panel.offset_top = -242
	_input_panel.offset_bottom = -192
	_input_panel.visible = false
	add_child(_input_panel)
	_chat_edit = LineEdit.new()
	_chat_edit.name = "ChatInput"
	_chat_edit.max_length = Social.MAX_CHAT
	_chat_edit.placeholder_text = "Say something to the crew…  (Enter sends, Esc cancels)"
	_chat_edit.text_submitted.connect(_submit)
	_input_panel.add_child(_chat_edit)


func _build_wheel() -> void:
	_wheel = Control.new()
	_wheel.name = "EmoteWheel"
	_wheel.set_anchors_preset(Control.PRESET_CENTER)
	_wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wheel.visible = false
	add_child(_wheel)
	var ids: Array = Social.EMOTES.keys()
	for i in ids.size():
		var id: String = ids[i]
		var a := -PI / 2.0 + TAU * i / ids.size()
		# Paper slips with ink words and a stripe of the emote's colour, so
		# they read on any sky (playtest round 4, B5).
		var p := HudStyle.chip(8, 8)
		var sb := HudStyle.chip_style(8, 8)
		sb.border_color = (Social.EMOTES[id][2] as Color).darkened(0.25)
		sb.border_width_left = 6
		p.add_theme_stylebox_override("panel", sb)
		var l := HudStyle.ink_label(str(Social.EMOTES[id][0]), 22, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		p.add_child(l)
		_wheel.add_child(p)
		p.reset_size()
		p.custom_minimum_size = Vector2(170, 0)
		p.pivot_offset = Vector2(85, 22)
		p.position = Vector2(cos(a), sin(a)) * WHEEL_RADIUS - Vector2(85, 22)
		p.set_meta("angle", a)
		_wheel_items[id] = p
	var hint_box := HudStyle.chip(8, 6)
	hint_box.custom_minimum_size = Vector2(190, 0)
	_wheel_hint = HudStyle.ink_label("Point and let go", 18, false, HudStyle.INK_MUTED)
	_wheel_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_box.add_child(_wheel_hint)
	hint_box.reset_size()
	hint_box.position = -hint_box.get_combined_minimum_size() * 0.5
	_wheel.add_child(hint_box)


## The wheel's hint in the words of the device in hand.
func wheel_hint() -> String:
	return "Tilt and let go" if HudStyle.using_gamepad() else "Point and let go"


# --- Input ------------------------------------------------------------------------------

func _blocked() -> bool:
	var menus := get_node_or_null("/root/Menus")
	return get_tree().paused or (menus != null and menus.is_open())


func _unhandled_input(event: InputEvent) -> void:
	if _input_panel.visible or _blocked():
		return
	if event.is_action_pressed("chat") and not Events.ui_open:
		open_chat()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("emote") and not Events.ui_open and not _wheel_open:
		_open_wheel()
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if _input_panel.visible and event.is_action_pressed("ui_cancel"):
		close_chat()
		get_viewport().set_input_as_handled()
	elif _wheel_open and event.is_action_released("emote"):
		_close_wheel(true)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _wheel_open:
		_update_wheel_choice()
	for line in _log.get_children():
		var age: float = line.get_meta("age", 0.0) + delta
		line.set_meta("age", age)
		# Lines fade after a while, but stay while the chat box is open.
		line.modulate.a = 1.0 if _input_panel.visible else clampf((LINE_SECONDS - age) / 2.0, 0.0, 1.0)


# --- Chat -------------------------------------------------------------------------------

func open_chat() -> void:
	_input_panel.visible = true
	_chat_edit.text = ""
	_mouse_was_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if not Events.ui_open:
		Events.ui_open = true
		_held_ui = true
	_chat_edit.grab_focus()


func close_chat() -> void:
	_input_panel.visible = false
	_chat_edit.release_focus()
	if _held_ui:
		_held_ui = false
		Events.ui_open = false
	if _mouse_was_captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _submit(text: String) -> void:
	close_chat()
	if text.strip_edges() != "":
		Social.send_chat(text)


func _on_chat(_peer: int, who: String, color: Color, text: String) -> void:
	_add_line("[color=#%s][b]%s:[/b][/color] %s" % [color.to_html(false), _esc(who), _esc(text)])


func _esc(t: String) -> String:
	return t.replace("[", "[lb]")


func _add_line(bbcode: String) -> void:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("normal_font_size", 19)
	l.add_theme_font_size_override("bold_font_size", 19)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02))
	l.add_theme_constant_override("outline_size", 6)
	l.text = bbcode
	l.set_meta("age", 0.0)
	_log.add_child(l)
	while _log.get_child_count() > LOG_LINES:
		var old := _log.get_child(0)
		_log.remove_child(old)
		old.queue_free()


func log_lines() -> Array:
	return _log.get_children().map(func(l: RichTextLabel) -> String: return l.get_parsed_text())


# --- Emote wheel ------------------------------------------------------------------------

func _open_wheel() -> void:
	_wheel_open = true
	_wheel_choice = ""
	_wheel_pressed_at = Time.get_ticks_msec() / 1000.0
	_wheel.visible = true
	_wheel_hint.text = wheel_hint()
	_wheel.position = wheel_centre()
	# While it is up this player stands still (the stick picks, it doesn't walk).
	if not Events.ui_open:
		Events.ui_open = true
		_wheel_held_ui = true
	_wheel.modulate.a = 0.0
	_wheel.create_tween().tween_property(_wheel, "modulate:a", 1.0, 0.12)
	_mouse_was_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	# Show the cursor so the mouse can point; the camera stops while it's free.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Input.warp_mouse(get_viewport_rect().size * 0.5)


func _close_wheel(send: bool) -> void:
	_wheel_open = false
	_wheel.visible = false
	if _wheel_held_ui:
		_wheel_held_ui = false
		Events.ui_open = false
	if _mouse_was_captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if not send:
		return
	var choice := _wheel_choice
	# A quick tap repeats the last emote.
	if choice == "" and Time.get_ticks_msec() / 1000.0 - _wheel_pressed_at < 0.25:
		choice = _last_emote
	if choice != "":
		_last_emote = choice
		Social.send_emote(choice)


## Where the wheel sits: the middle of the screen, or lower down while a big
## island title is showing, so it never covers it.
func wheel_centre() -> Vector2:
	var vp := get_viewport_rect().size
	var c := vp * 0.5
	var hud := get_tree().get_first_node_in_group("hud")
	var title: Rect2 = hud.call("title_rect") if hud and hud.has_method("title_rect") else Rect2()
	if title.has_area():
		c.y = minf(maxf(c.y, title.end.y + WHEEL_RADIUS + 34.0), vp.y - WHEEL_RADIUS - 30.0)
	return c


func _update_wheel_choice() -> void:
	var dir := Input.get_vector("look_left", "look_right", "look_up", "look_down") \
		if InputMap.has_action("look_left") else Vector2.ZERO
	if dir.length() < 0.4:
		dir = get_viewport().get_mouse_position() - get_viewport_rect().size * 0.5
		if dir.length() < 40.0:
			dir = Vector2.ZERO
	var best := ""
	if dir != Vector2.ZERO:
		var a := dir.angle()
		var best_d := INF
		for id in _wheel_items:
			var d := absf(angle_difference(a, _wheel_items[id].get_meta("angle")))
			if d < best_d:
				best_d = d
				best = id
	_wheel_choice = best
	for id in _wheel_items:
		var p: Control = _wheel_items[id]
		p.scale = Vector2.ONE * (1.12 if id == best else 1.0)
		p.modulate = Color.WHITE if id == best or best == "" else Color(1, 1, 1, 0.6)
