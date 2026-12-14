class_name CareChoiceIcon
extends Control
## A small picture drawn in code for a care picker choice (round 5 video
## review, 6.1): a cream bowl with a teal rim heaped with the food's colour, a
## bucket with the water's colour, or a heap in the nook kit's colour. Stand-in
## until there are painted ingredient pictures (concept v1/12_care_items).
## Looks only; mouse passes through to the button underneath.

## "food", "basin" or "nook".
var kind: String = "food"
var value: String = ""

const CREAM := Color("#f3e6c8")
const TEAL := Color("#2f6f6c")
const GOLD := Color("#c9a24a")
const WOOD := Color("#8a5a32")


func _init(k: String = "food", v: String = "") -> void:
	kind = k
	value = v
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(44, 36)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var cx := w * 0.5
	match kind:
		"basin":
			# A wooden bucket with the water showing at the top.
			var col := CareItem.fill_color(value)
			var top := h * 0.22
			var pts := PackedVector2Array([Vector2(cx - w * 0.34, top), Vector2(cx + w * 0.34, top),
				Vector2(cx + w * 0.26, h * 0.94), Vector2(cx - w * 0.26, h * 0.94)])
			draw_colored_polygon(pts, WOOD)
			draw_line(Vector2(cx - w * 0.31, h * 0.45), Vector2(cx + w * 0.31, h * 0.45), GOLD, 2.0)
			draw_line(Vector2(cx - w * 0.28, h * 0.78), Vector2(cx + w * 0.28, h * 0.78), GOLD, 2.0)
			_ellipse(Vector2(cx, top), Vector2(w * 0.34, h * 0.1), col)
			draw_arc(Vector2(cx, top), w * 0.34, PI, TAU, 16, Color(GOLD, 0.9), 1.5)
		"nook":
			var col: Color = CareItem.NOOK_COLORS.get(value, Color(0.6, 0.5, 0.4))
			_ellipse(Vector2(cx, h * 0.84), Vector2(w * 0.44, h * 0.12), Color(0, 0, 0, 0.15))
			var heap := PackedVector2Array()
			for i in 17:
				var a := PI + PI * i / 16.0
				heap.append(Vector2(cx + cos(a) * w * 0.4, h * 0.82 + sin(a) * h * 0.6))
			draw_colored_polygon(heap, col)
			draw_polyline(heap, col.darkened(0.35), 1.5)
		_:
			var col: Color = CareItem.FOOD_COLORS.get(value, Color(0.8, 0.6, 0.3))
			# The food heaped up, then the bowl in front of it.
			var r := minf(w * 0.13, h * 0.15)
			var spots := [Vector2(-0.25, 0.42), Vector2(0.0, 0.40), Vector2(0.25, 0.42), Vector2(-0.13, 0.28), Vector2(0.13, 0.28), Vector2(0.0, 0.17)]
			for i in spots.size():
				var p: Vector2 = spots[i]
				var shade := col.lightened(0.18) if i % 2 == 0 else col.darkened(0.12)
				draw_circle(Vector2(cx + p.x * w, p.y * h + r * 0.5), r, shade)
				draw_arc(Vector2(cx + p.x * w, p.y * h + r * 0.5), r, 0, TAU, 12, col.darkened(0.4), 1.0)
			var bowl := PackedVector2Array([Vector2(cx - w * 0.46, h * 0.52), Vector2(cx + w * 0.46, h * 0.52),
				Vector2(cx + w * 0.36, h * 0.96), Vector2(cx - w * 0.36, h * 0.96)])
			draw_colored_polygon(bowl, CREAM)
			draw_polyline(bowl + PackedVector2Array([bowl[0]]), Color(0.3, 0.22, 0.12, 0.6), 1.0)
			draw_line(Vector2(cx - w * 0.47, h * 0.53), Vector2(cx + w * 0.47, h * 0.53), TEAL, 3.5)
			draw_line(Vector2(cx - w * 0.37, h * 0.92), Vector2(cx + w * 0.37, h * 0.92), GOLD, 2.0)


func _ellipse(c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	draw_colored_polygon(pts, col)
