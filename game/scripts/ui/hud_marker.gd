extends Control
## Objective marker: a bobbing pin above whatever the current goal is about
## (Goals.target_point), with the distance in metres. When the target is off
## screen or behind you, an arrow at the screen edge points the way.
## Hidden when hints are off (Settings.show_hints), in menus and in flight.

const GoalsScript := preload("res://scripts/world/goals.gd")
## Height of the pin above the target's origin.
const LIFT := 1.9
## Closer than this, the pin fades out: you're there.
const NEAR := 2.2
## Screen margins for the edge arrows (clear of the top bar and bottom rows).
const MARGIN_SIDE := 64.0
const MARGIN_TOP := 110.0
const MARGIN_BOTTOM := 130.0

var _point: Variant = null
var _refresh: float = 0.0
var _alpha: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_refresh -= delta
	if _refresh <= 0.0:
		_refresh = 0.25
		var tutorial := get_node_or_null("/root/Tutorial")
		_point = tutorial.target_point() if tutorial and tutorial.has_method("target_point") else null
		if _point == null:
			_point = GoalsScript.target_point(get_tree())
	var want := _wanted()
	_alpha = move_toward(_alpha, 1.0 if want else 0.0, delta * 4.0)
	queue_redraw()


func _wanted() -> bool:
	if _point == null or not HudStyle.hints_on() or _events_ui_open():
		return false
	var cam := get_viewport().get_camera_3d()
	var player: Node3D = get_tree().get_first_node_in_group("player")
	if cam == null or player == null:
		return false
	var ship := get_tree().get_first_node_in_group("ship")
	if ship and ship.get("traveling"):
		return false
	var flat: Vector3 = _point - player.global_position
	flat.y *= 0.35
	return flat.length() > NEAR


func _events_ui_open() -> bool:
	var ev := get_node_or_null("/root/Events")
	return ev != null and ev.ui_open


func distance() -> float:
	var player: Node3D = get_tree().get_first_node_in_group("player")
	if _point == null or player == null:
		return -1.0
	return player.global_position.distance_to(_point)


## Where the pin is drawn this frame, and whether it's on screen (for tests).
func screen_state() -> Dictionary:
	var cam := get_viewport().get_camera_3d()
	if _point == null or cam == null:
		return {}
	var bob := sin(Time.get_ticks_msec() / 260.0) * 0.18
	var world: Vector3 = _point + Vector3.UP * (LIFT + bob)
	var rect := get_viewport_rect()
	var behind := cam.is_position_behind(world)
	var pos := cam.unproject_position(world)
	var inner := Rect2(rect.position + Vector2(MARGIN_SIDE, MARGIN_TOP),
		rect.size - Vector2(MARGIN_SIDE * 2, MARGIN_TOP + MARGIN_BOTTOM))
	if inner.size.x <= 0 or inner.size.y <= 0:
		return {}
	if not behind and rect.grow(-24).has_point(pos):
		return {"on_screen": true, "pos": pos}
	# Off screen: point from the centre towards the target, clamped to the edge.
	var centre := inner.get_center()
	var dir := pos - centre
	if behind:
		# Behind you: point left or right (whichever way is shorter to turn).
		var local := cam.global_transform.affine_inverse() * world
		dir = Vector2(local.x, maxf(-local.y, 0.0) + 0.35 * absf(local.x))
		if dir.length() < 0.01:
			dir = Vector2(0, 1)
	dir = dir.normalized()
	var half := inner.size * 0.5
	var t := minf(half.x / maxf(absf(dir.x), 0.0001), half.y / maxf(absf(dir.y), 0.0001))
	return {"on_screen": false, "pos": centre + dir * t, "dir": dir}


func _draw() -> void:
	if _alpha <= 0.01 or _point == null:
		return
	var st := screen_state()
	if st.is_empty():
		return
	var a := _alpha
	var gold := Color(1.0, 0.8, 0.32, a)
	var dark := Color(0.12, 0.07, 0.03, 0.85 * a)
	var pos: Vector2 = st.pos
	var dist := "%d m" % int(round(distance()))
	var font := HudStyle.heading_font()
	if st.on_screen:
		# A pin: rounded head with a point at the bottom.
		var head := pos + Vector2(0, -18)
		draw_colored_polygon(PackedVector2Array([head + Vector2(-11, 6), head + Vector2(11, 6), pos + Vector2(0, 4)]), dark)
		draw_circle(head, 15, dark)
		draw_colored_polygon(PackedVector2Array([head + Vector2(-8.5, 5), head + Vector2(8.5, 5), pos]), gold)
		draw_circle(head, 12.5, gold)
		draw_circle(head, 5, Color(1, 0.97, 0.88, a))
		_text(font, pos + Vector2(0, 26), dist, 17, a)
	else:
		var dir: Vector2 = st.dir
		var tip := pos + dir * 20
		var side := dir.orthogonal() * 15
		var back := pos - dir * 8
		draw_colored_polygon(PackedVector2Array([tip + dir * 4, back + side * 1.25 - dir * 3, back - side * 1.25 - dir * 3]), dark)
		draw_colored_polygon(PackedVector2Array([tip, back + side, back - side]), gold)
		_text(font, pos - dir * 30 + Vector2(0, 6), dist, 17, a)


func _text(font: Font, centre: Vector2, text: String, size: int, a: float) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := centre - Vector2(w * 0.5, 0)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0.1, 0.06, 0.03, 0.9 * a))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(1, 0.96, 0.86, a))
