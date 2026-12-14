class_name PhotoMode
extends CanvasLayer
## The photo camera: {photo} (P / D-pad right) raises it, the HUD hides and a
## viewfinder shows; you keep walking and looking. {interact} or a click takes
## the picture (saved full size in user://photos, see PhotoAlbum), the mouse
## wheel or the triggers zoom, {photo} or Esc / B puts it away. Your newest photo
## can be pinned up in your cabin (the frame there, Livery.pin_photo).
##
## This machine only (nothing is synced): its own Camera3D follows the player's
## camera so the zoom never fights CameraFeel. Added to the world by Livery.

const FOV_MIN := 18.0
const FOV_MAX := 85.0
const ZOOM_STEP := 4.0
## Achievement "say_cheese": an animal this close and in frame.
const ANIMAL_RANGE := 30.0

var active := false
var _cam: Camera3D
var _old_cam: Camera3D
var _fov := 60.0
var _overlay: Control
var _hint: Label
var _flash: ColorRect
var _saved: Label
var _hud_was: Dictionary = {}
var _busy := false


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_build()


func _build() -> void:
	_overlay = Control.new()
	_overlay.name = "Viewfinder"
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_frame)
	add_child(_overlay)
	_hint = HudStyle.label("", 18)
	_hint.name = "Hint"
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.offset_top = -64
	_hint.offset_bottom = -34
	_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_hint.add_theme_constant_override("shadow_offset_y", 2)
	_overlay.add_child(_hint)
	_saved = HudStyle.label("", 20, true)
	_saved.name = "Saved"
	_saved.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_saved.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_saved.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_saved.offset_top = 46
	_saved.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_saved.add_theme_constant_override("shadow_offset_y", 2)
	_overlay.add_child(_saved)
	_flash = ColorRect.new()
	_flash.name = "Flash"
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_overlay.visible = false


func _draw_frame() -> void:
	var s := _overlay.size
	var m := Vector2(s.x * 0.06, s.y * 0.08)
	var l := minf(s.x, s.y) * 0.07
	var c := Color(1, 1, 1, 0.85)
	for corner in [[m, Vector2(1, 1)], [Vector2(s.x - m.x, m.y), Vector2(-1, 1)],
			[Vector2(m.x, s.y - m.y), Vector2(1, -1)], [s - m, Vector2(-1, -1)]]:
		var p: Vector2 = corner[0]
		var d: Vector2 = corner[1]
		_overlay.draw_line(p, p + Vector2(l * d.x, 0), c, 3.0)
		_overlay.draw_line(p, p + Vector2(0, l * d.y), c, 3.0)
	# Faint thirds.
	var g := Color(1, 1, 1, 0.14)
	for i in [1, 2]:
		_overlay.draw_line(Vector2(s.x * i / 3.0, m.y), Vector2(s.x * i / 3.0, s.y - m.y), g, 1.0)
		_overlay.draw_line(Vector2(m.x, s.y * i / 3.0), Vector2(s.x - m.x, s.y * i / 3.0), g, 1.0)
	_overlay.draw_arc(s * 0.5, 10.0, 0.0, TAU, 24, Color(1, 1, 1, 0.5), 1.5)
	# Zoom scale on the right.
	var top := Vector2(s.x - m.x - 18, s.y * 0.35)
	var bottom := Vector2(s.x - m.x - 18, s.y * 0.65)
	_overlay.draw_line(top, bottom, Color(1, 1, 1, 0.4), 2.0)
	var t := inverse_lerp(FOV_MAX, FOV_MIN, _fov)
	_overlay.draw_circle(top.lerp(bottom, 1.0 - t), 6.0, Color(1, 0.85, 0.45, 0.9))


func _player() -> Node3D:
	var net := get_node_or_null("/root/Net")
	return net.local_player() if net else null


func _player_cam() -> Camera3D:
	var p := _player()
	return p.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D if p else null


func _unhandled_input(event: InputEvent) -> void:
	if active or not InputMap.has_action("photo"):
		return
	if event.is_action_pressed("photo") and not Events.ui_open and _player() != null:
		get_viewport().set_input_as_handled()
		start()


func _input(event: InputEvent) -> void:
	if not active:
		return
	if Events.ui_open:
		stop()
		return
	var handled := true
	if event.is_action_pressed("photo") or event.is_action_pressed("ui_release_mouse") or event.is_action_pressed("pause") \
			or (event is InputEventJoypadButton and event.is_action_pressed("ui_cancel")):
		stop()
	elif event.is_action_pressed("interact") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		snap()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
		zoom(-ZOOM_STEP)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		zoom(ZOOM_STEP)
	elif InputMap.has_action("zoom_in") and event.is_action_pressed("zoom_in"):
		zoom(-ZOOM_STEP * 2.0)
	elif InputMap.has_action("zoom_out") and event.is_action_pressed("zoom_out"):
		zoom(ZOOM_STEP * 2.0)
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()


func start() -> void:
	if active:
		return
	var pc := get_viewport().get_camera_3d()
	if pc == null:
		return
	active = true
	_old_cam = pc
	_cam = Camera3D.new()
	_cam.name = "PhotoCamera"
	_cam.far = pc.far
	_cam.near = pc.near
	_fov = clampf(pc.fov, FOV_MIN, FOV_MAX)
	_cam.fov = _fov
	get_tree().current_scene.add_child(_cam)
	_cam.global_transform = pc.global_transform
	_cam.make_current()
	_hide_hud(true)
	_hint.text = HudStyle.keys_plain("{interact} take a photo      wheel zoom      {photo} put the camera away")
	if HudStyle.using_gamepad():
		_hint.text = HudStyle.keys_plain("{interact} take a photo      LT / RT zoom      {photo} put the camera away")
	_saved.text = ""
	_overlay.visible = true
	_overlay.queue_redraw()
	_play("ui_open")


func stop() -> void:
	if not active:
		return
	active = false
	_overlay.visible = false
	_hide_hud(false)
	if _old_cam and is_instance_valid(_old_cam):
		_old_cam.make_current()
	if _cam and is_instance_valid(_cam):
		_cam.queue_free()
	_cam = null
	_play("ui_close")


func zoom(by: float) -> void:
	_fov = clampf(_fov + by, FOV_MIN, FOV_MAX)
	_overlay.queue_redraw()


func _process(_delta: float) -> void:
	if not active:
		return
	if _old_cam == null or not is_instance_valid(_old_cam) or _player() == null:
		stop()
		return
	# Follow whatever camera the player looks through (third or first person).
	var pc := _player_cam()
	var src: Camera3D = pc if pc and pc.is_inside_tree() else _old_cam
	_cam.global_transform = src.global_transform
	_cam.fov = lerpf(_cam.fov, _fov, 0.25)


func _hide_hud(hide: bool) -> void:
	if hide:
		_hud_was.clear()
		for n in get_tree().get_nodes_in_group("hud"):
			if n is CanvasLayer:
				_hud_was[n] = (n as CanvasLayer).visible
				(n as CanvasLayer).visible = false
	else:
		for n in _hud_was:
			if is_instance_valid(n):
				(n as CanvasLayer).visible = _hud_was[n]
		_hud_was.clear()


## Takes the picture (without the viewfinder), saves it and flashes.
func snap() -> void:
	if _busy or not active:
		return
	_busy = true
	_overlay.visible = false
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	_overlay.visible = active
	var path := PhotoAlbum.save(img) if img and not img.is_empty() else ""
	_busy = false
	_flash.color = Color(1, 1, 1, 0.75)
	var tw := create_tween()
	tw.tween_property(_flash, "color:a", 0.0, 0.35)
	_play("ui_confirm")
	if path == "":
		_saved.text = "The photo could not be saved."
		return
	var n := PhotoAlbum.count()
	_saved.text = "Photo %d saved. Pin it up in your cabin." % n if n <= 3 else "Photo %d saved." % n
	var ach := get_node_or_null("/root/Achievements")
	if ach:
		if animal_in_frame():
			ach.unlock("say_cheese")
		if n >= 10:
			ach.unlock("shutterbug")


## True if a creature (wild or a patient) is close and in the picture.
func animal_in_frame() -> bool:
	if _cam == null:
		return false
	for g in ["wildlife", "creature"]:
		for n in get_tree().get_nodes_in_group(g):
			var a := n as Node3D
			if a == null or not a.is_visible_in_tree():
				continue
			var p := a.global_position + Vector3(0, 0.3, 0)
			if p.distance_to(_cam.global_position) <= ANIMAL_RANGE and _cam.is_position_in_frustum(p):
				return true
	return false


func _play(sound: String) -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_ui"):
		audio.play_ui(sound)
