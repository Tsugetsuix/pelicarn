class_name LiveryScreen
extends CanvasLayer
## "Make the ship yours": the paint locker's picker. A paper page on the left
## with a row of little pictures per part (hull paint, feathers, balloon pattern
## and colours, figurehead, deck lights); the camera swings outside the ship so
## every pick shows on the real Pelicarn at once, and moves to the part you are
## looking at (the figurehead close up, the deck lights from above...).
##
## This machine only: opened by Livery.locker_opened; picks go through
## Livery.choose (the host decides). Esc / B closes. Built in code; added to the
## world by the Livery autoload.

## Ship-space camera views per part: [eye, look at].
const VIEWS := {
	"hull": [Vector3(-78, 20, -30), Vector3(0, 13, 6)],
	"feathers": [Vector3(-46, 24, -64), Vector3(0, 17, -20)],
	"balloon": [Vector3(-84, 44, -18), Vector3(0, 30, 10)],
	"balloon_paint": [Vector3(-84, 44, -18), Vector3(0, 30, 10)],
	"figurehead": [Vector3(-13, 27, -50), Vector3(0, 23, -37.6)],
	"lights": [Vector3(-14, 26, -26), Vector3(0, 10, 12)],
}
const SWATCH := Vector2i(112, 64)
const PANEL_WIDTH := 560.0

var panel: PanelContainer
var _list: VBoxContainer
var _count_label: Label
var _foot: Label
var _cam: Camera3D
var _old_cam: Camera3D
var _view_part := "hull"
var _buttons: Dictionary = {}  # part -> Array[Button]
var _open := false


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	var lv := get_node_or_null("/root/Livery")
	if lv:
		lv.locker_opened.connect(open)
		lv.changed.connect(_on_changed)


func is_open() -> bool:
	return _open


func _build() -> void:
	panel = HudStyle.page(22)
	panel.name = "LiveryPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 40
	panel.offset_top = 40
	panel.offset_bottom = -40
	panel.offset_right = 40 + PANEL_WIDTH
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	col.add_child(HudStyle.ink_label("Make the ship yours", 30, true))
	_count_label = HudStyle.ink_label("", 17, false, HudStyle.INK_MUTED)
	_count_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_count_label)
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	col.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)
	_foot = HudStyle.ink_label("", 16, false, HudStyle.INK_MUTED)
	col.add_child(_foot)
	panel.visible = false


# --- Open and close -------------------------------------------------------------------

func open() -> void:
	if _open:
		return
	_open = true
	Events.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_fill()
	_foot.text = HudStyle.device_words("Pick a picture to paint it on.   Esc to close")
	HudStyle.open_anim(panel)
	_start_camera()
	await get_tree().process_frame
	if HudStyle.using_gamepad():
		var first := _first_enabled()
		if first:
			first.grab_focus()


func close() -> void:
	if not _open:
		return
	_open = false
	panel.visible = false
	_end_camera()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# Next frame, so the same Esc doesn't also open the pause menu.
	await get_tree().process_frame
	Events.ui_open = false


func _input(event: InputEvent) -> void:
	if not _open:
		return
	var back := event.is_action_pressed("ui_release_mouse") or event.is_action_pressed("pause") \
		or (event is InputEventJoypadButton and event.is_action_pressed("ui_cancel"))
	if back:
		get_viewport().set_input_as_handled()
		close()


func _first_enabled() -> Button:
	for part in LiveryDB.PART_KEYS:
		for b in _buttons.get(part, []):
			if not (b as Button).disabled:
				return b
	return null


# --- The list -----------------------------------------------------------------------------

func _on_changed() -> void:
	if _open:
		_refresh_marks()


func _fill() -> void:
	for c in _list.get_children():
		c.queue_free()
	_buttons.clear()
	var lv := get_node_or_null("/root/Livery")
	if lv == null:
		return
	var freed: int = lv.released_count()
	_count_label.text = ("Every animal you set free unlocks more. The crew has set %d free so far." % freed) \
		if freed != 1 else "Every animal you set free unlocks more. The crew has set 1 free so far."
	for part in LiveryDB.PART_KEYS:
		var title := HudStyle.ink_label(str(LiveryDB.PARTS[part][0]).to_upper(), 17, true, HudStyle.BRASS_INK)
		_list.add_child(title)
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		_list.add_child(grid)
		var opts: Array = lv.options(part)
		var arr: Array[Button] = []
		for i in opts.size():
			var b := _swatch_button(part, i, opts[i], lv)
			grid.add_child(b)
			arr.append(b)
		_buttons[part] = arr
	_refresh_marks()


func _swatch_button(part: String, i: int, opt: Array, lv: Node) -> Button:
	var b := Button.new()
	b.name = "%s_%d" % [part, i]
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(122, 104)
	b.icon = Swatches.make(part, opt, SWATCH)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.expand_icon = false
	b.clip_text = true
	b.add_theme_font_override("font", HudStyle.body_font())
	b.add_theme_font_size_override("font_size", 15)  # round 6: labels one size up (was 13)
	var unlocked: bool = lv.is_unlocked(part, i)
	b.disabled = not unlocked
	if unlocked:
		b.text = str(opt[0])
	else:
		var need := int(opt[2]) - int(lv.released_count())
		b.text = "%d more" % need
		b.tooltip_text = "%s: set %d more animal%s free" % [str(opt[0]), need, "" if need == 1 else "s"]
	for c in ["font_color", "font_focus_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, HudStyle.INK)
	b.add_theme_color_override("font_disabled_color", Color(HudStyle.INK_MUTED, 0.8))
	b.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.3))
	b.pressed.connect(func() -> void: _pick(part, i))
	b.focus_entered.connect(func() -> void: _look_at(part))
	b.mouse_entered.connect(func() -> void: _look_at(part))
	return b


func _style(selected: bool, enabled: bool) -> Dictionary:
	var out := {}
	for k in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 4
		sb.content_margin_right = 4
		sb.content_margin_top = 6
		sb.content_margin_bottom = 4
		sb.bg_color = Color(1, 1, 1, 0.45) if enabled else Color(HudStyle.PAPER_DARK, 0.3)
		if k in ["hover", "pressed", "hover_pressed"]:
			sb.bg_color = Color("#f7d99a")
		if selected:
			sb.border_color = HudStyle.VERDIGRIS
			sb.set_border_width_all(3)
			sb.bg_color = Color(HudStyle.VERDIGRIS, 0.18) if k == "normal" else sb.bg_color
		elif k == "focus":
			sb.draw_center = false
			sb.border_color = HudStyle.BRASS_INK
			sb.set_border_width_all(3)
		else:
			sb.border_color = Color(HudStyle.INK, 0.15)
			sb.set_border_width_all(1)
		out[k] = sb
	return out


func _refresh_marks() -> void:
	var lv := get_node_or_null("/root/Livery")
	if lv == null:
		return
	for part in _buttons:
		var cur: int = lv.current(part)
		var arr: Array = _buttons[part]
		for i in arr.size():
			var b: Button = arr[i]
			var st := _style(i == cur, not b.disabled)
			for k in st:
				b.add_theme_stylebox_override(k, st[k])


func _pick(part: String, i: int) -> void:
	var lv := get_node_or_null("/root/Livery")
	if lv == null:
		return
	lv.choose(part, i)
	_look_at(part)
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_ui"):
		audio.play_ui("click")


# --- Camera -----------------------------------------------------------------------------

func _ship() -> Node3D:
	return get_tree().get_first_node_in_group("ship") as Node3D


func _start_camera() -> void:
	var ship := _ship()
	if ship == null:
		return
	_old_cam = get_viewport().get_camera_3d()
	_cam = Camera3D.new()
	_cam.name = "LiveryCamera"
	_cam.fov = 50.0
	_cam.far = 4000.0
	ship.add_child(_cam)
	_view_part = "hull"
	_place_camera(1.0)
	_cam.make_current()


func _end_camera() -> void:
	if _cam and is_instance_valid(_cam):
		_cam.queue_free()
	_cam = null
	if _old_cam and is_instance_valid(_old_cam):
		_old_cam.make_current()
	_old_cam = null


func _look_at(part: String) -> void:
	_view_part = part


func _process(delta: float) -> void:
	if _open and _cam and is_instance_valid(_cam):
		_place_camera(1.0 - exp(-delta * 2.5))


## Eases the camera towards the view of `_view_part` (t = 1 jumps there).
func _place_camera(t: float) -> void:
	var v: Array = VIEWS.get(_view_part, VIEWS.hull)
	var eye: Vector3 = v[0]
	var at: Vector3 = v[1]
	# Keep the ship clear of the page: look a little to the left of the target.
	var vp := get_viewport().get_visible_rect().size
	var page_share := (PANEL_WIDTH + 40.0) / maxf(vp.x, 1.0)
	var want := Transform3D.IDENTITY.looking_at(at - eye, Vector3.UP)
	want.origin = eye
	_cam.h_offset = lerpf(_cam.h_offset, -eye.distance_to(at) * page_share * 0.55, t)
	_cam.transform = _cam.transform.interpolate_with(want, t) if t < 1.0 else want
