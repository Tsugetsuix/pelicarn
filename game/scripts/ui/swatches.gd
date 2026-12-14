class_name Swatches
## Little pictures for the paint locker's buttons (scripts/ui/livery_screen.gd),
## drawn in code: a hull side in its paint, a pelican head in its feathers, the
## balloon in its pattern, two-colour chips, brass figureheads, a string of
## deck lights. Cached per option.

static var _cache: Dictionary = {}

const SKY := Color(0.78, 0.9, 0.97)
const SEA := Color(0.36, 0.7, 0.86)
const CANVAS := Color(0.93, 0.88, 0.76)
const BRASS := Color(0.86, 0.66, 0.3)
const BRASS_DARK := Color(0.6, 0.42, 0.16)
const WHITE := Color(0.97, 0.96, 0.92)


static func make(part: String, opt: Array, size: Vector2i) -> Texture2D:
	var key := "%s|%s|%s|%s" % [part, str(opt[0]), str(opt[1]), size]
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	match part:
		"hull":
			_hull(img, opt[1] if opt[1] != null else WHITE)
		"feathers":
			_head(img, opt[1] if opt[1] != null else WHITE)
		"balloon":
			_balloon(img, int(opt[1]), [Color(0.17, 0.56, 0.55), Color(0.89, 0.27, 0.23)])
		"balloon_paint":
			_balloon(img, 1, opt[1])
		"figurehead":
			_figure(img, str(opt[1]))
		"lights":
			_lights(img, str(opt[1]))
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func _round_bg(img: Image, col: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			var dx := maxf(0.0, maxf(6.0 - x, x - (w - 7.0)))
			var dy := maxf(0.0, maxf(6.0 - y, y - (h - 7.0)))
			if dx * dx + dy * dy <= 36.0:
				img.set_pixel(x, y, col)


static func _disc(img: Image, c: Vector2, r: float, col: Color) -> void:
	for y in range(maxi(0, int(c.y - r - 1)), mini(img.get_height(), int(c.y + r + 2))):
		for x in range(maxi(0, int(c.x - r - 1)), mini(img.get_width(), int(c.x + r + 2))):
			var cover := clampf(r - Vector2(x + 0.5, y + 0.5).distance_to(c) + 0.5, 0.0, 1.0)
			if cover > 0.0:
				img.set_pixel(x, y, img.get_pixel(x, y).blend(Color(col, col.a * cover)))


static func _hull(img: Image, paint: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_round_bg(img, SKY)
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a == 0.0:
				continue
			var fy := float(y) / h
			if fy > 0.78:
				img.set_pixel(x, y, SEA)
			# Hull: a boat side from 0.12..0.92 wide, 0.42..0.82 tall, narrowing below.
			var top := 0.4
			var bottom := 0.84
			if fy >= top and fy <= bottom:
				var inset := (fy - top) / (bottom - top) * 0.12
				var fx := float(x) / w
				if fx > 0.08 + inset and fx < 0.94 - inset * 0.5:
					var col := paint
					if fy > 0.7:
						col = Color(0.64, 0.42, 0.24)  # wooden keel band
					elif fy < 0.45:
						col = BRASS  # rail
					img.set_pixel(x, y, col)
	for i in 4:
		_disc(img, Vector2(w * (0.25 + i * 0.16), h * 0.56), 3.2, BRASS_DARK)
		_disc(img, Vector2(w * (0.25 + i * 0.16), h * 0.56), 2.0, Color(0.55, 0.8, 0.9))


static func _head(img: Image, feathers: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_round_bg(img, SKY)
	# Neck and head.
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a == 0.0:
				continue
			var p := Vector2(float(x) / w, float(y) / h)
			var neck := absf(p.x - 0.3) < 0.09 and p.y > 0.4
			var head := Vector2((p.x - 0.36) * 1.6, p.y - 0.34).length() < 0.2
			var beak := p.x > 0.4 and p.x < 0.9 and absf(p.y - (0.36 + (p.x - 0.4) * 0.12)) < 0.06 - (p.x - 0.4) * 0.05
			var pouch := p.x > 0.42 and p.x < 0.82 and p.y > 0.4 and p.y < 0.4 + (0.82 - p.x) * 0.45
			if pouch:
				img.set_pixel(x, y, Color(0.92, 0.62, 0.48))
			if beak:
				img.set_pixel(x, y, Color(0.95, 0.76, 0.48))
			if neck or head:
				img.set_pixel(x, y, feathers)
	_disc(img, Vector2(w * 0.38, h * 0.3), 3.0, BRASS_DARK)
	_disc(img, Vector2(w * 0.38, h * 0.3), 1.6, Color(0.1, 0.08, 0.06))


## The balloon (an ellipse) with a pattern as in balloon_pattern.gdshader.
static func _balloon(img: Image, pattern: int, paints: Array) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_round_bg(img, SKY)
	var a: Color = paints[0]
	var b: Color = paints[1]
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a == 0.0:
				continue
			var q := Vector2((x + 0.5 - w * 0.5) / (w * 0.44), (y + 0.5 - h * 0.48) / (h * 0.38))
			if q.length() > 1.0:
				continue
			var col := CANVAS
			var len := q.x * w * 0.44  # along, in pixels
			var around := asin(clampf(q.y / sqrt(maxf(1.0 - q.x * q.x, 0.001)), -1.0, 1.0))
			match pattern:
				1:
					if fposmod(around / PI * 6.0, 1.0) < 0.5 and absf(q.x) < 0.9:
						col = a
				2:
					var cell := Vector2i(floori(len / 12.0), floori(q.y * 3.0))
					var hsh := fposmod(sin(cell.x * 12.9898 + cell.y * 78.233) * 43758.5453, 1.0)
					var f := Vector2(fposmod(len / 12.0, 1.0), fposmod(q.y * 3.0, 1.0))
					if hsh > 0.55 and f.x > 0.15 and f.x < 0.85 and f.y > 0.15 and f.y < 0.85:
						col = b if hsh > 0.8 else a
				3:
					var cs := Vector2(14.0, 0.5)
					var cell := Vector2(floor(len / cs.x), floor(q.y / cs.y))
					var c := Vector2((cell.x + 0.5) * cs.x, (cell.y + 0.5) * cs.y)
					var d := Vector2(len - c.x, (q.y - c.y) * h * 0.38)
					var ang := atan2(d.y, d.x)
					var star_r := 3.2 * (0.55 + 0.45 * absf(cos(ang * 2.5)))
					if d.length() < star_r:
						col = b if int(cell.x + cell.y) % 3 == 0 else a
				4:
					var edge := 0.15 + sin(len * 0.25) * 0.12
					if q.y > edge:
						col = a
					elif absf(q.y - (edge - 0.22)) < 0.06:
						col = b
				5:
					var row := floorf(len / 8.0)
					var s := Vector2(len, q.y * h * 0.38 + fposmod(row, 2.0) * 4.0)
					var f := Vector2(fposmod(s.x / 8.0, 1.0), fposmod(s.y / 8.0, 1.0) - 0.5)
					var d := Vector2(f.x * 0.9, f.y).length()
					if d > 0.4 and d < 0.52:
						col = b
					elif d <= 0.4:
						col = CANVAS.lerp(a, 0.35)
				6:
					if absf(q.x) < 0.07:
						col = b
					elif q.x < -0.35 and fposmod(atan2(q.y, q.x + 1.0) * 8.0 / PI, 1.0) < 0.5:
						col = a
			# Light from above, darker underneath.
			col = col.darkened(clampf(q.y * 0.18, 0.0, 0.18))
			img.set_pixel(x, y, col)
	# The gondola rope hint below.
	for x in range(int(w * 0.35), int(w * 0.65)):
		img.set_pixel(x, int(h * 0.92), Color(0.5, 0.36, 0.22))


static func _figure(img: Image, kind: String) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_round_bg(img, Color(0.3, 0.42, 0.44))
	var c := Vector2(w * 0.5, h * 0.48)
	match kind:
		"none":
			_disc(img, c, 14.0, Color(0.4, 0.52, 0.54))
			for i in 20:
				var t := (i - 10) / 10.0 * 10.0
				_disc(img, c + Vector2(t, t), 1.4, Color(0.7, 0.74, 0.74))
		"sun":
			for i in 12:
				var a := TAU * i / 12.0
				for r in range(16, 24):
					_disc(img, c + Vector2(sin(a), -cos(a)) * r, 1.6 - (r - 16) * 0.15, BRASS)
			_disc(img, c, 13.0, BRASS)
			_disc(img, c + Vector2(-3, -3), 4.0, BRASS.lightened(0.35))
		"bell":
			for y in range(int(c.y - 16), int(c.y + 14)):
				var t := (y - (c.y - 16)) / 30.0
				var half := 6.0 + t * t * 12.0
				for x in range(int(c.x - half), int(c.x + half)):
					img.set_pixel(x, y, BRASS.darkened(0.15 * absf(x - c.x) / half))
			_disc(img, Vector2(c.x, c.y - 18), 4.0, BRASS_DARK)
			_disc(img, Vector2(c.x, c.y + 16), 3.0, BRASS_DARK)
		"star":
			for i in 8:
				var a := TAU * i / 8.0
				var length := 22.0 if i % 2 == 0 else 13.0
				for r in int(length):
					_disc(img, c + Vector2(sin(a), -cos(a)) * r, 4.0 * (1.0 - r / length) + 0.6, BRASS)
			_disc(img, c, 5.0, BRASS.lightened(0.3))
		_:
			# A brass animal: a medallion with a little bird/animal shape.
			_disc(img, c, 22.0, BRASS_DARK)
			_disc(img, c, 19.0, BRASS)
			_disc(img, c + Vector2(-3, 3), 9.0, BRASS_DARK)  # body
			_disc(img, c + Vector2(6, -6), 5.5, BRASS_DARK)  # head
			_disc(img, c + Vector2(11, -5), 2.2, BRASS_DARK)  # nose/beak
			_disc(img, c + Vector2(-6, 13), 2.0, BRASS_DARK)
			_disc(img, c + Vector2(2, 13), 2.0, BRASS_DARK)


static func _lights(img: Image, kind: String) -> void:
	var w := img.get_width()
	var h := img.get_height()
	_round_bg(img, Color(0.13, 0.15, 0.27))
	if kind == "none":
		for x in w:
			var y := int(h * 0.3 + sin(PI * x / w) * h * 0.25)
			if img.get_pixel(x, y).a > 0.0:
				img.set_pixel(x, y, Color(0.35, 0.3, 0.28))
		return
	var cols: Array[Color] = [Color(1.0, 0.82, 0.5)]
	var r := 3.0
	match kind:
		"lanterns":
			cols = [Color(0.95, 0.35, 0.25), Color(0.98, 0.88, 0.6), Color(0.25, 0.65, 0.62), Color(0.98, 0.75, 0.3)]
			r = 5.5
		"floats":
			cols = [Color(0.45, 0.8, 0.75), Color(0.5, 0.7, 0.95), Color(0.6, 0.9, 0.6)]
			r = 4.5
	for x in w:
		var y := int(h * 0.3 + sin(PI * x / w) * h * 0.25)
		if img.get_pixel(x, y).a > 0.0:
			img.set_pixel(x, y, Color(0.4, 0.34, 0.3))
	var n := 7
	for i in n:
		var x := w * (i + 0.5) / n
		var y := h * 0.3 + sin(PI * x / w) * h * 0.25 + r + 1.0
		_disc(img, Vector2(x, y), r * 2.2, Color(cols[i % cols.size()], 0.25))
		_disc(img, Vector2(x, y), r, cols[i % cols.size()])
