class_name CareIcons
extends RefCounted
## Little picture bubbles for creatures in care (placeholder icons drawn in
## code, so no art files are needed). Each icon is a cream speech bubble with
## a simple coloured symbol: what the creature is unhappy about, or a heart.
##
##   var tex := CareIcons.texture("food")
##
## Icons: "food" (empty bowl), "yuck" (bowl with a cross), "nook" (little
## house), "cold" (snowflake: wrong light), "water" (drop), "mess" (stink
## lines), "heart", "sparkle", "sleep" (z), "treat" (a biscuit: a greedy one
## begging), "play" (a striped ball: a playful one wants company).
## Hand-drawn icons: game/assets/ui/care_icons/<name>.png (drawn by
## tools/art/care/icons.py) are used when they exist, scaled to SIZE so the
## bubble keeps its size; the code-drawn ones below are the fallback.

const SIZE := 96
const BUBBLE := Color(1.0, 0.97, 0.9)
const EDGE := Color(0.32, 0.22, 0.14)
const COLORS := {
	"food": Color(0.85, 0.55, 0.2), "yuck": Color(0.45, 0.62, 0.2), "nook": Color(0.62, 0.4, 0.22),
	"cold": Color(0.35, 0.65, 0.95), "water": Color(0.2, 0.55, 0.9), "mess": Color(0.5, 0.38, 0.22),
	"heart": Color(0.95, 0.3, 0.42), "sparkle": Color(1.0, 0.75, 0.15), "sleep": Color(0.45, 0.5, 0.85),
	"medic": Color(0.85, 0.25, 0.3), "treat": Color(0.82, 0.5, 0.22), "play": Color(0.25, 0.6, 0.85),
}

static var _cache: Dictionary = {}


static func texture(icon: String) -> Texture2D:
	if _cache.has(icon):
		return _cache[icon]
	var art := "res://assets/ui/care_icons/%s.png" % icon
	if ResourceLoader.exists(art):
		var src := (load(art) as Texture2D).get_image()
		if src:
			src.decompress()
			src.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
			src.generate_mipmaps()
			var art_tex := ImageTexture.create_from_image(src)
			_cache[icon] = art_tex
			return art_tex
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var col: Color = COLORS.get(icon, EDGE)
	for y in SIZE:
		for x in SIZE:
			# Bubble coordinates: centre (0, -0.1), radius 0.8; tail at the bottom.
			var u := (float(x) + 0.5) / SIZE * 2.0 - 1.0
			var v := (float(y) + 0.5) / SIZE * 2.0 - 1.0
			var d_bubble := Vector2(u, v + 0.1).length() - 0.78
			var d_tail := _tail(u, v)
			var d := minf(d_bubble, d_tail)
			var c := Color(0, 0, 0, 0)
			if d < 0.0:
				c = EDGE if d > -0.07 else BUBBLE
				# Symbol in the middle of the bubble (its own -1..1 space).
				var s := _symbol(icon, u / 0.55, (v + 0.1) / 0.55)
				if s:
					c = col
			elif d < 0.03:
				c = Color(EDGE, 1.0 - d / 0.03)
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	_cache[icon] = tex
	return tex


static func _tail(u: float, v: float) -> float:
	# A small triangle under the bubble, pointing down.
	if v < 0.55 or v > 0.98:
		return 1.0
	var half := (0.98 - v) * 0.45
	return absf(u + 0.05) - half


## True where the symbol is drawn. x, y run -1..1 (y down).
static func _symbol(icon: String, x: float, y: float) -> bool:
	match icon:
		"heart":
			var hx := x * 1.15
			var hy := -y * 1.15 + 0.15
			var a := hx * hx + hy * hy - 1.0
			return a * a * a - hx * hx * hy * hy * hy <= 0.0
		"food", "yuck":
			# A bowl: lower half of a disc, with a rim.
			var bowl := y > 0.05 and Vector2(x, y - 0.05).length() < 0.85
			var rim := absf(y - 0.05) < 0.1 and absf(x) < 0.95
			if icon == "yuck":
				# A cross above the bowl.
				var cx := x
				var cy := y + 0.45
				var cross := absf(cy) < 0.45 and absf(cx) < 0.45 and (absf(cx - cy) < 0.13 or absf(cx + cy) < 0.13)
				return bowl or rim or cross
			# Three crumbs above an empty bowl.
			var crumbs := Vector2(x + 0.45, y + 0.4).length() < 0.13 or Vector2(x, y + 0.6).length() < 0.13 \
				or Vector2(x - 0.45, y + 0.4).length() < 0.13
			return bowl or rim or crumbs
		"nook":
			var walls := absf(x) < 0.6 and y > -0.1 and y < 0.85
			var door := absf(x) < 0.2 and y > 0.35 and y < 0.85
			var roof := y <= -0.1 and y > -0.85 and absf(x) < (y + 0.85) * 1.1
			return (walls and not door) or roof
		"cold":
			# A snowflake: three crossing bars with dots at the ends.
			var p := Vector2(x, y)
			if p.length() > 0.9:
				return false
			for k in 3:
				var dir := Vector2.from_angle(PI / 3.0 * k)
				var along := p.dot(dir)
				var across := absf(p.dot(dir.orthogonal()))
				if across < 0.1 and absf(along) < 0.85:
					return true
			return p.length() < 0.2
		"water":
			# A drop: a disc with a point on top.
			if Vector2(x, y - 0.25).length() < 0.55:
				return true
			return y < 0.25 and y > -0.85 and absf(x) < (y + 0.85) * 0.5
		"mess":
			# Three wavy stink lines.
			for k in 3:
				var cx := -0.5 + 0.5 * k
				var wx := cx + sin(y * 5.0 + k) * 0.15
				if absf(x - wx) < 0.09 and absf(y) < 0.8:
					return true
			return false
		"sparkle":
			var ax := absf(x)
			var ay := absf(y)
			return sqrt(ax) + sqrt(ay) < 0.95
		"medic":
			# A plus: the vet's cross.
			return (absf(x) < 0.22 and absf(y) < 0.75) or (absf(y) < 0.22 and absf(x) < 0.75)
		"treat":
			# A round biscuit with three holes.
			var biscuit := Vector2(x, y).length() < 0.75
			var holes := Vector2(x + 0.3, y + 0.2).length() < 0.11 or Vector2(x - 0.3, y + 0.15).length() < 0.11 \
				or Vector2(x, y - 0.3).length() < 0.11
			return biscuit and not holes
		"play":
			# A ball with a band round it.
			var ball := Vector2(x, y).length() < 0.78
			var band := absf(y + x * 0.4) < 0.14
			return ball and not band
		"sleep":
			# A big Z.
			if absf(x) > 0.6 or absf(y) > 0.65:
				return false
			return y < -0.5 or y > 0.5 or absf(y + x * 1.08) < 0.17
	return false
