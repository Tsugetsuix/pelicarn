extends PanelContainer
## A small co-op panel (F8): host a game, join one by address, see who is
## aboard, leave. Net adds it to the HUD. A stand-in until the real menus
## (another thread) replace it; it only calls Net's public functions.

var _status: Label
var _address: LineEdit
var _players: Label
var _host_button: Button
var _join_button: Button
var _leave_button: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -380
	offset_right = -20
	offset_top = 100
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.08, 0.06, 0.88)
	style.border_color = Color(1.0, 0.78, 0.42, 0.85)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(14)
	add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	var title := _label("Play together (F8 to close)", 20)
	title.add_theme_color_override("font_color", Color(1.0, 0.8, 0.4))
	box.add_child(title)
	_status = _label("", 16)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)
	_host_button = Button.new()
	_host_button.text = "Host a game"
	_host_button.pressed.connect(func() -> void: Net.host())
	box.add_child(_host_button)
	var row := HBoxContainer.new()
	_address = LineEdit.new()
	_address.text = "127.0.0.1"
	_address.placeholder_text = "Host address"
	_address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_address)
	_join_button = Button.new()
	_join_button.text = "Join"
	_join_button.pressed.connect(_on_join)
	row.add_child(_join_button)
	box.add_child(row)
	_players = _label("", 16)
	box.add_child(_players)
	_leave_button = Button.new()
	_leave_button.text = "Leave (back to single player)"
	_leave_button.pressed.connect(func() -> void: Net.leave())
	box.add_child(_leave_button)
	visible = false
	Net.status_changed.connect(func(_t: String) -> void: _refresh())
	Net.roster_changed.connect(_refresh)
	_refresh()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_F8:
		_toggle()
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("ui_release_mouse"):
		_toggle()
		get_viewport().set_input_as_handled()


func _toggle() -> void:
	visible = not visible
	Events.ui_open = visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED
	if visible:
		_refresh()


func _on_join() -> void:
	var text := _address.text.strip_edges()
	var port := Net.DEFAULT_PORT
	if ":" in text:
		port = int(text.get_slice(":", 1))
		text = text.get_slice(":", 0)
	Net.join(text if text != "" else "127.0.0.1", port)


func _refresh() -> void:
	_status.text = Net.status
	var online := Net.is_online()
	_host_button.disabled = online
	_join_button.disabled = online
	_leave_button.disabled = not online
	if not online:
		_players.text = "Single player. Friends on your network can join your address once you host."
		return
	var lines: Array = []
	var ids: Array = Net.slots.keys()
	ids.sort_custom(func(a: Variant, b: Variant) -> bool: return Net.slot_of(int(a)) < Net.slot_of(int(b)))
	for id in ids:
		var peer := int(id)
		lines.append("%s%s%s" % [Net.player_label(peer), "  (host)" if peer == 1 else "",
			"  (you)" if peer == Net.local_peer_id() else ""])
	_players.text = "Crew (%d of %d):\n" % [ids.size(), Net.MAX_PLAYERS] + "\n".join(lines)
	if Net.is_host():
		_players.text += "\n\nFriends join with: " + ", ".join(_lan_addresses())


## This computer's network addresses (IPv4, not the loopback one).
func _lan_addresses() -> Array:
	var out: Array = []
	for a in IP.get_local_addresses():
		var addr := str(a)
		if addr.count(".") == 3 and not addr.begins_with("127.") and not addr.begins_with("169.254."):
			out.append(addr)
	return out if not out.is_empty() else ["127.0.0.1 (this PC)"]


func _label(text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	return l
