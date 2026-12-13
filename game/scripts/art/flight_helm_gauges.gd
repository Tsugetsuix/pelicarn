extends Control
## Two brass dials beside the helm panel (art only; added by FlightArt.style_helm):
## a compass card that turns with the heading (left) and an engine-order telegraph
## that points at the throttle (right). It reads the helm each frame and shows only
## while the helm panel does; it never changes anything.

const DIAL := 124.0
const GAP := 14.0
const BRASS := Color(0.86, 0.66, 0.3)
const BRASS_DARK := Color(0.55, 0.38, 0.16)
const FACE := Color(0.98, 0.93, 0.8)
const INK := Color(0.24, 0.16, 0.08)
const RED := Color(0.78, 0.25, 0.2)
## Throttle -1..3 as telegraph sectors.
const ORDERS := ["◄", "0", "1", "2", "3"]

var panel: Control
var helm: Node
var _heading := 0.0
var _throttle := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	var on := panel != null and is_instance_valid(panel) and panel.visible
	visible = on
	if not on:
		return
	var flight: Node = helm.call("_flight") if helm and helm.has_method("_flight") else null
	if flight and flight.has_method("heading"):
		var want: float = flight.heading()
		_heading += wrapf(want - _heading, -180.0, 180.0) * (1.0 - exp(-6.0 * delta))
	var thr: Variant = helm.get("_throttle") if helm else 0
	_throttle = lerpf(_throttle, float(thr if thr != null else 0), 1.0 - exp(-8.0 * delta))
	queue_redraw()


func _draw() -> void:
	var r := panel.get_global_rect()
	var mine := get_global_rect()
	var cy := r.get_center().y - mine.position.y
	_compass(Vector2(r.position.x - mine.position.x - GAP - DIAL * 0.5, cy))
	_telegraph(Vector2(r.end.x - mine.position.x + GAP + DIAL * 0.5, cy))


func _bezel(c: Vector2) -> float:
	var rad := DIAL * 0.5
	draw_circle(c + Vector2(0, 4), rad + 2, Color(0, 0, 0, 0.35))
	draw_circle(c, rad, BRASS_DARK)
	draw_circle(c, rad - 3, BRASS)
	draw_circle(c, rad - 10, FACE)
	for k in 8:
		var a := TAU * k / 8.0
		draw_circle(c + Vector2(cos(a), sin(a)) * (rad - 6.5), 2.0, BRASS_DARK)
	return rad - 10


func _compass(c: Vector2) -> void:
	var rad := _bezel(c)
	var font := _font()
	var card := deg_to_rad(-_heading)
	for k in 32:
		var a := card + TAU * k / 32.0 - PI / 2.0
		var dir := Vector2(cos(a), sin(a))
		var long := k % 4 == 0
		draw_line(c + dir * (rad - (9.0 if long else 5.0)), c + dir * (rad - 1.0), INK, 2.0 if long else 1.0, true)
	var names := ["N", "E", "S", "W"]
	for k in 4:
		var a := card + TAU * k / 4.0 - PI / 2.0
		var p := c + Vector2(cos(a), sin(a)) * (rad - 21.0)
		var col := RED if k == 0 else INK
		_text(font, p, names[k], 18, col)
	# Lubber line: the ship's bow, always up.
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -rad + 2), c + Vector2(-7, -rad + 16), c + Vector2(7, -rad + 16)]), RED)
	draw_circle(c, 6, BRASS)
	draw_circle(c, 3, BRASS_DARK)


func _telegraph(c: Vector2) -> void:
	var rad := _bezel(c)
	var font := _font()
	# A half dial: astern on the left, full ahead on the right.
	var a0 := PI * 0.97
	var a1 := PI * 2.03
	var n := ORDERS.size()
	for k in n:
		var t0 := lerpf(a0, a1, float(k) / n)
		var t1 := lerpf(a0, a1, float(k + 1) / n)
		var col := Color(0.86, 0.36, 0.28, 0.35) if k == 0 else (Color(0.4, 0.66, 0.36, 0.3) if k >= 2 else Color(0.7, 0.6, 0.4, 0.3))
		var pts := PackedVector2Array([c])
		for s in 7:
			var a := lerpf(t0, t1, s / 6.0)
			pts.append(c + Vector2(cos(a), sin(a)) * (rad - 2.0))
		draw_colored_polygon(pts, col)
		var mid := (t0 + t1) * 0.5
		draw_line(c + Vector2(cos(t0), sin(t0)) * (rad * 0.35), c + Vector2(cos(t0), sin(t0)) * (rad - 2.0), INK, 1.0, true)
		var lp := c + Vector2(cos(mid), sin(mid)) * (rad - 17.0)
		_text(font, lp, ORDERS[k], 13, INK)
	# The lever.
	var t := clampf((_throttle + 1.0 + 0.5) / n, 0.0, 1.0)
	var a := lerpf(a0, a1, t)
	var tip := c + Vector2(cos(a), sin(a)) * (rad - 8.0)
	draw_line(c, tip, BRASS_DARK, 6.0, true)
	draw_line(c, tip, BRASS, 3.0, true)
	draw_circle(tip, 5, RED)
	draw_circle(c, 9, BRASS)
	draw_circle(c, 4, BRASS_DARK)
	_text(font, c + Vector2(0, rad * 0.5), "ENGINE", 11, INK)


func _font() -> Font:
	var f: Font = HudStyle.bold_font()
	return f if f else get_theme_default_font()


## Text centred on `at`.
func _text(font: Font, at: Vector2, text: String, size: int, col: Color) -> void:
	var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	draw_string(font, at + Vector2(-sz.x * 0.5, sz.y * 0.32), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
