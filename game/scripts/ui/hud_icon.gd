class_name HudIcon
extends Control
## Small hand-drawn HUD icons, so no icon font is needed.
## kind: "sun", "moon", "supplies", "reputation", "home", "check", "tip",
## "patient", "heart", "upgrade", "rumour", "weather".

@export var kind: String = "sun"
## 0..1: how far the check mark is drawn (animated by hint cards).
var fill: float = 1.0:
	set(v):
		fill = v
		queue_redraw()
var tint := Color.WHITE


static func make(icon_kind: String, size := 22.0) -> HudIcon:
	var i := HudIcon.new()
	i.kind = icon_kind
	i.custom_minimum_size = Vector2(size, size)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return i


func set_kind(k: String) -> void:
	if k != kind:
		kind = k
		queue_redraw()


func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size * 0.5
	var r := s * 0.5
	var outline := Color(0.1, 0.06, 0.03, 0.85)
	match kind:
		"sun":
			var col := Color(1.0, 0.8, 0.3) * tint
			for i in 8:
				var a := TAU * i / 8.0
				draw_line(c + Vector2.from_angle(a) * r * 0.62, c + Vector2.from_angle(a) * r * 0.98, col, maxf(2.0, s * 0.09), true)
			draw_circle(c, r * 0.48, outline)
			draw_circle(c, r * 0.42, col)
		"moon":
			draw_circle(c, r * 0.8, outline)
			draw_circle(c, r * 0.74, Color(0.92, 0.93, 1.0) * tint)
			draw_circle(c + Vector2(r * 0.38, -r * 0.28), r * 0.62, Color(0.16, 0.2, 0.36))
		"supplies":
			var box := Rect2(c - Vector2(r * 0.8, r * 0.62), Vector2(r * 1.6, r * 1.3))
			draw_rect(box.grow(1.5), outline)
			draw_rect(box, Color(0.78, 0.55, 0.3) * tint)
			draw_line(box.position, box.end, Color(0.5, 0.33, 0.16), 2.0, true)
			draw_line(Vector2(box.position.x, box.end.y), Vector2(box.end.x, box.position.y), Color(0.5, 0.33, 0.16), 2.0, true)
		"reputation", "upgrade":
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI / 2 + TAU * i / 10.0
				pts.append(c + Vector2.from_angle(a) * (r * 0.95 if i % 2 == 0 else r * 0.42))
			var col := (Color(1.0, 0.84, 0.35) if kind == "reputation" else Color(0.6, 0.9, 1.0)) * tint
			draw_colored_polygon(pts, col)
			pts.append(pts[0])
			draw_polyline(pts, outline, 1.5, true)
		"home", "patient":
			# A little feather.
			var col := (Color(0.55, 0.88, 0.45) if kind == "home" else Color(1.0, 0.62, 0.48)) * tint
			var pts := PackedVector2Array([c + Vector2(-r * 0.7, r * 0.8), c + Vector2(-r * 0.2, -r * 0.2),
				c + Vector2(r * 0.6, -r * 0.85), c + Vector2(r * 0.25, r * 0.05), c + Vector2(-r * 0.7, r * 0.8)])
			draw_colored_polygon(pts, col)
			draw_polyline(pts, outline, 1.5, true)
			draw_line(c + Vector2(-r * 0.8, r * 0.9), c + Vector2(r * 0.4, -r * 0.5), outline, 1.5, true)
		"heart":
			var col := Color(1.0, 0.5, 0.55) * tint
			draw_circle(c + Vector2(-r * 0.32, -r * 0.15), r * 0.38, col)
			draw_circle(c + Vector2(r * 0.32, -r * 0.15), r * 0.38, col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.68, -r * 0.02), c + Vector2(r * 0.68, -r * 0.02), c + Vector2(0, r * 0.78)]), col)
		"weather":
			# A small cloud (the day's weather news).
			var col := Color(0.92, 0.95, 1.0) * tint
			for b in [[Vector2(-0.38, 0.12), 0.34], [Vector2(0.05, -0.12), 0.44], [Vector2(0.45, 0.14), 0.3]]:
				draw_circle(c + (b[0] as Vector2) * r, r * float(b[1]) + 1.5, outline)
			for b in [[Vector2(-0.38, 0.12), 0.34], [Vector2(0.05, -0.12), 0.44], [Vector2(0.45, 0.14), 0.3]]:
				draw_circle(c + (b[0] as Vector2) * r, r * float(b[1]), col)
			draw_rect(Rect2(c + Vector2(-r * 0.38, r * 0.12), Vector2(r * 0.83, r * 0.32)), col)
		"tip", "rumour":
			var col := (Color(1.0, 0.9, 0.45) if kind == "tip" else Color(0.8, 0.7, 1.0)) * tint
			draw_circle(c + Vector2(0, -r * 0.15), r * 0.6, outline)
			draw_circle(c + Vector2(0, -r * 0.15), r * 0.53, col)
			draw_rect(Rect2(c + Vector2(-r * 0.25, r * 0.4), Vector2(r * 0.5, r * 0.4)), Color(0.7, 0.6, 0.5))
		"notebook":
			# A closed field notebook with a band and a ribbon.
			var book := Rect2(c - Vector2(r * 0.68, r * 0.86), Vector2(r * 1.36, r * 1.72))
			draw_rect(book.grow(1.5), outline)
			draw_rect(book, Color(0.42, 0.26, 0.16) * tint)
			draw_rect(Rect2(book.position + Vector2(book.size.x * 0.12, 0), Vector2(book.size.x * 0.88, book.size.y * 0.08)), Color(0.95, 0.9, 0.78) * tint)
			draw_line(Vector2(book.end.x - r * 0.3, book.position.y), Vector2(book.end.x - r * 0.3, book.end.y), Color(0.85, 0.62, 0.25) * tint, maxf(2.0, s * 0.08))
			draw_colored_polygon(PackedVector2Array([Vector2(c.x - r * 0.2, book.end.y - 1), Vector2(c.x, book.end.y - 1),
				Vector2(c.x - r * 0.1, book.end.y + r * 0.22)]), Color(0.78, 0.3, 0.24) * tint)
		"seal":
			# A brass stamp ring with a star (new species).
			draw_circle(c, r * 0.95, outline)
			draw_circle(c, r * 0.88, Color(0.8, 0.58, 0.22) * tint)
			draw_arc(c, r * 0.68, 0, TAU, 32, Color(0.98, 0.9, 0.7) * tint, maxf(1.5, s * 0.06), true)
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI / 2 + TAU * i / 10.0
				pts.append(c + Vector2.from_angle(a) * (r * 0.48 if i % 2 == 0 else r * 0.2))
			draw_colored_polygon(pts, Color(0.98, 0.9, 0.7) * tint)
		"quill":
			var col := Color(0.25, 0.55, 0.48) * tint
			var pts := PackedVector2Array([c + Vector2(-r * 0.75, r * 0.85), c + Vector2(-r * 0.1, -r * 0.1),
				c + Vector2(r * 0.75, -r * 0.9), c + Vector2(r * 0.25, r * 0.15)])
			draw_colored_polygon(pts, col)
			draw_line(c + Vector2(-r * 0.85, r * 0.95), c + Vector2(r * 0.5, -r * 0.55), outline, 1.5, true)
		"next":
			var col := HudStyle.GOLD * tint
			var pts := PackedVector2Array([c + Vector2(-r * 0.6, -r * 0.35), c + Vector2(r * 0.6, -r * 0.35), c + Vector2(0, r * 0.45)])
			draw_colored_polygon(pts, col)
		"check":
			var ring := Color(0.55, 0.88, 0.45)
			if fill > 0.0:
				draw_circle(c, r * 0.95, ring.lerp(Color(1, 1, 1, 0.15), 1.0 - minf(1.0, fill * 2.0)))
			else:
				draw_arc(c, r * 0.85, 0, TAU, 32, Color(1, 1, 1, 0.75), 2.5, true)
			if fill > 0.3:
				var t := clampf((fill - 0.3) / 0.7, 0.0, 1.0)
				var a := c + Vector2(-r * 0.45, 0.0)
				var b := c + Vector2(-r * 0.1, r * 0.35)
				var d := c + Vector2(r * 0.5, -r * 0.35)
				var white := Color(1, 1, 1)
				if t < 0.4:
					draw_line(a, a.lerp(b, t / 0.4), white, s * 0.13, true)
				else:
					draw_line(a, b, white, s * 0.13, true)
					draw_line(b, b.lerp(d, (t - 0.4) / 0.6), white, s * 0.13, true)
