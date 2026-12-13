class_name MapChart
extends Control
## The drawn sea chart in the world map (UI overhaul): each sea as a soft
## wash of colour around its islands, locked seas greyed with their barrier
## named, a dotted course from where Pelicarn is to the island under the
## mouse, and the ship drawn where she is. Island pins are Buttons the HUD
## places as children (see place_pins()).

const SEA_COLORS := {
	"hearthwater": Color("#7fb8c9"), "greenmantle": Color("#8fbf8a"), "sunspill": Color("#e2b277"),
	"frostcrown": Color("#b9cfe6"), "skyreach": Color("#c9b8e6"),
}

## [{id, name, sea, world (Vector2 x/z), open, here, button}]
var islands: Array = []
var ship_point: Variant = null
var hover_id := ""
var _bounds := Rect2()
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	resized.connect(place_pins)


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_t += delta
		queue_redraw()


func set_data(list: Array, ship_xz: Variant) -> void:
	islands = list
	ship_point = ship_xz
	var r := Rect2()
	var first := true
	for i in islands:
		var p: Vector2 = i.world
		if first:
			r = Rect2(p, Vector2.ZERO)
			first = false
		else:
			r = r.expand(p)
	_bounds = r.grow(maxf(r.size.x, r.size.y) * 0.08 + 60.0)
	place_pins()
	queue_redraw()


## Island world x/z -> chart point (north up: -z is up).
func to_chart(world: Vector2) -> Vector2:
	if _bounds.size.x <= 0.0 or _bounds.size.y <= 0.0:
		return size * 0.5
	var pad := Vector2(70, 44)
	var area := size - pad * 2.0
	var s := minf(area.x / _bounds.size.x, area.y / _bounds.size.y)
	var used := _bounds.size * s
	var origin := pad + (area - used) * 0.5
	var rel := (world - _bounds.position) * s
	return origin + rel


func place_pins() -> void:
	for i in islands:
		var b: Control = i.get("button")
		if b == null or not is_instance_valid(b):
			continue
		b.reset_size()
		var at := to_chart(i.world)
		b.position = (at + Vector2(-b.size.x * 0.5, 14)).round()


func _draw() -> void:
	var paper := HudStyle.PAPER
	draw_rect(Rect2(Vector2.ZERO, size), paper.darkened(0.04))
	# Faint grid like a printed chart.
	var grid := Color(HudStyle.INK, 0.06)
	var step := 48.0
	var x := fmod(size.x * 0.5, step)
	while x < size.x:
		draw_line(Vector2(x, 0), Vector2(x, size.y), grid, 1.0)
		x += step
	var y := fmod(size.y * 0.5, step)
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), grid, 1.0)
		y += step
	# Seas: a soft wash around each island, coloured per sea.
	for pass_i in 2:
		for i in islands:
			var c: Color = SEA_COLORS.get(i.sea, Color(0.6, 0.75, 0.85))
			if not i.open:
				c = Color(0.62, 0.6, 0.58)
			var at := to_chart(i.world)
			if pass_i == 0:
				draw_circle(at, 64.0, Color(c, 0.22))
				draw_circle(at, 42.0, Color(c, 0.3))
			else:
				# The island itself: a small ink-edged blob.
				draw_circle(at, 9.0, HudStyle.INK)
				draw_circle(at, 7.0, Color("#d8c08a") if i.open else Color(0.7, 0.68, 0.64))
				if i.here:
					draw_arc(at, 15.0, 0, TAU, 28, HudStyle.BRASS_INK, 2.5, true)
	# Sea names once each, near the middle of their islands.
	var seas := {}
	for i in islands:
		if not seas.has(i.sea):
			seas[i.sea] = []
		seas[i.sea].append(to_chart(i.world))
	var font := HudStyle.heading_font()
	for sea_id in seas:
		var pts: Array = seas[sea_id]
		var mid := Vector2.ZERO
		for p in pts:
			mid += p
		mid /= pts.size()
		var sea: Dictionary = UpgradesDB.SEAS.get(sea_id, {})
		var open := Progress.can_enter_sea(sea_id)
		var label := str(sea.get("name", sea_id)).to_upper()
		var col := Color(HudStyle.INK, 0.42) if open else Color(HudStyle.SIGNAL, 0.55)
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string(font, mid + Vector2(-w * 0.5, -62), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)
	# Course to the hovered island.
	var from: Variant = ship_point
	for i in islands:
		if i.id == hover_id and from != null:
			var a := to_chart(from)
			var b := to_chart(i.world)
			var dist := a.distance_to(b)
			var n := int(dist / 12.0)
			for k in n:
				if k % 2 == 0:
					var f0 := float(k) / n
					var f1 := float(k + 1) / n
					var off := fmod(_t * 0.6, 2.0 / n)
					draw_line(a.lerp(b, clampf(f0 + off, 0, 1)), a.lerp(b, clampf(f1 + off, 0, 1)), Color(HudStyle.SIGNAL, 0.8), 2.5, true)
	# Pelicarn.
	if ship_point != null:
		var sp := to_chart(ship_point) + Vector2(0, -2)
		var bob := sin(_t * 2.0) * 1.5
		draw_circle(sp + Vector2(0, bob - 8), 7.0, HudStyle.INK)
		draw_circle(sp + Vector2(0, bob - 8), 5.5, Color("#f0f0ea"))
		draw_colored_polygon(PackedVector2Array([sp + Vector2(4, bob - 8), sp + Vector2(13, bob - 6), sp + Vector2(4, bob - 5)]), Color("#e8a33a"))
	# Compass rose, bottom right.
	var cr := Vector2(size.x - 46, size.y - 46)
	draw_arc(cr, 24, 0, TAU, 32, Color(HudStyle.INK, 0.35), 1.5, true)
	draw_colored_polygon(PackedVector2Array([cr + Vector2(0, -24), cr + Vector2(5, 0), cr + Vector2(-5, 0)]), Color(HudStyle.SIGNAL, 0.7))
	draw_colored_polygon(PackedVector2Array([cr + Vector2(0, 24), cr + Vector2(5, 0), cr + Vector2(-5, 0)]), Color(HudStyle.INK, 0.35))
	draw_string(font, cr + Vector2(-5, -28), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(HudStyle.INK, 0.6))
