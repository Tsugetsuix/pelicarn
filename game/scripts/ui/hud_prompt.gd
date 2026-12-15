extends Control
## The interaction prompt (UI overhaul): a key cap and a short verb on a
## small paper slip, floating just above the thing you would use, instead of
## a fixed box at the bottom of the screen. Falls back to the lower centre
## when the thing is off screen. "E: Pick up..." becomes a key cap with the
## key actually bound to interact.
## Round 6 (item 9): for people (NPCs, crew, other players) the slip sits
## beside them at chest height, screen right, never over the face.

var player: Node3D = null

var _slip: PanelContainer
var _key: PanelContainer
var _label: Label
var _text := ""
var _pos := Vector2.ZERO
var _placed := false
var _tween: Tween


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slip = HudStyle.chip(8, 6)
	_slip.visible = false
	add_child(_slip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_slip.add_child(row)
	_key = HudStyle.key_cap("E", 16)
	_key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_key)
	_label = HudStyle.ink_label("", 18, true)
	row.add_child(_label)


## Sets the prompt text (from the player's prompt_changed signal).
func set_text(text: String) -> void:
	var t := text.strip_edges()
	if t == _text:
		return
	_text = t
	var has_key := t.begins_with("E:")
	if has_key:
		t = t.substr(2).strip_edges()
		(_key.get_child(0) as Label).text = HudStyle.key_name("interact")
	_key.visible = has_key
	_label.text = t
	_label.add_theme_color_override("font_color", HudStyle.INK if has_key else HudStyle.INK_MUTED)
	_label.add_theme_font_size_override("font_size", 18 if has_key else 16)
	_slip.reset_size()
	if t == "":
		_hide()
	else:
		_show()


func text() -> String:
	return _label.text if _slip.visible else ""


func _show() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	var was := _slip.visible and _slip.modulate.a > 0.5
	_slip.visible = true
	_slip.pivot_offset = _slip.size * 0.5
	if not was:
		_slip.modulate.a = 0.0
		_slip.scale = Vector2.ONE * 0.85
		_placed = false
	_tween = _slip.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_slip, "modulate:a", 1.0, 0.12)
	_tween.tween_property(_slip, "scale", Vector2.ONE, 0.18)


func _hide() -> void:
	if not _slip.visible:
		return
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = _slip.create_tween()
	_tween.tween_property(_slip, "modulate:a", 0.0, 0.1)
	_tween.tween_callback(func() -> void: _slip.visible = false)


func _process(delta: float) -> void:
	var ev := get_node_or_null("/root/Events")
	visible = ev == null or not ev.ui_open
	if _key.visible:
		# Follows a switch between keyboard and controller.
		var cap := _key.get_child(0) as Label
		var k := HudStyle.key_name("interact")
		if cap.text != k:
			cap.text = k
			_slip.reset_size()
	if not _slip.visible:
		return
	var vp := get_viewport_rect().size
	var want := Vector2((vp.x - _slip.size.x) * 0.5, vp.y * 0.72)
	var anchor: Variant = _anchor_point()
	var cam := get_viewport().get_camera_3d()
	var person := _person_focus()
	if person != null and cam:
		# Beside the person: a point at chest height, a little to camera right.
		anchor = person.global_position + Vector3.UP * PERSON_CHEST + cam.global_basis.x * PERSON_SIDE
	if anchor != null and cam and not cam.is_position_behind(anchor):
		var sp := cam.unproject_position(anchor)
		var p := sp - Vector2(_slip.size.x * 0.5, _slip.size.y + 6)
		if person != null:
			p = sp + Vector2(10, -_slip.size.y * 0.5)
		if Rect2(Vector2(-40, -40), vp + Vector2(80, 80)).has_point(sp):
			want = Vector2(clampf(p.x, 16, vp.x - _slip.size.x - 16), clampf(p.y, 90, vp.y - _slip.size.y - 120))
	if not _placed:
		_pos = want
		_placed = true
	else:
		_pos = _pos.lerp(want, 1.0 - exp(-14.0 * delta))
	_slip.position = _pos.round()


## Where the prompt floats: above the focused thing, else above what you
## carry, else beside the player.
func _anchor_point() -> Variant:
	if player == null or not is_instance_valid(player):
		return null
	# Check is_instance_valid before `is`: the focused thing may have been
	# freed this frame ("is" on a freed instance is a script error).
	var f: Variant = player.get("_focused")
	if is_instance_valid(f) and f is Node3D and (f as Node3D).is_inside_tree():
		return (f as Node3D).global_position + Vector3.UP * _height_of(f)
	var held: Variant = player.get("carried")
	if is_instance_valid(held) and held is Node3D:
		return (held as Node3D).global_position + Vector3.UP * 0.9
	return player.global_position + Vector3.UP * 2.3


## Chest height (m above the feet) and how far beside a person the slip sits.
const PERSON_CHEST := 1.25
const PERSON_SIDE := 0.45


## The focused person (NPC, crew, another player), else null.
func _person_focus() -> Node3D:
	if player == null or not is_instance_valid(player):
		return null
	var f: Variant = player.get("_focused")
	if not is_instance_valid(f) or not (f is Node3D) or not (f as Node3D).is_inside_tree():
		return null
	var n := f as Node3D
	if n.is_in_group("npc") or n.is_in_group("player") or n.get("npc_id") != null or n.has_method("talk"):
		return n
	return null


func _height_of(n: Node3D) -> float:
	if n.is_in_group("npc") or n.get("npc_id") != null or n.has_method("talk"):
		return 2.25
	if n.get("kind") == "lamp":
		return 2.0
	if n.is_in_group("creature") or n is Carryable:
		return 0.9
	return 1.25
