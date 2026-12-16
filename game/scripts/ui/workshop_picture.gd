extends Control
## Ink, enamel and brass miniatures for Nell's catalogue. 144 x 92 drawing units.
const INK := Color("#563525")
const GOLD := Color("#e5a545")
const LIGHT := Color("#ffe39a")
const TEAL := Color("#387978")
const SEA := Color("#83c7bd")
const OAK := Color("#a65c32")
const RED := Color("#be5036")
const PAPER := Color("#fff1ce")
const STEEL := Color("#82959c")
const USE := {
	"enclosure_2": "Keep two patients aboard",
	"enclosure_3": "Keep three patients aboard",
	"galley": "Bo feeds patients at ten",
	"crows_nest": "Spot patients on the map",
	"fog_lantern": "Light the way to Greenmantle",
	"steam_boiler": "Full steam to Sunspill",
	"brass_plating": "Soften bumps in Frostcrown",
	"storm_sails": "Climb faster into Skyreach",
	"sick_bay": "Ada speeds up recovery",
	"map_room": "Juno charts missing species",
	"binoculars": "Spot hurt animals from afar",
	"carry_crate": "Carry medium animals",
	"rescue_cart": "Carry large animals",
	"lure_satchel": "Befriend legendary animals",
	"rigging_knife": "Cut tangled ropes",
	"chain_cutters": "Snip rusty chains",
	"pry_bar": "Lift fallen rocks",
}
var part: String


func _ready() -> void:
	custom_minimum_size.y = 92
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _box(x: float, y: float, w: float, h: float, colour: Color) -> void:
	var r := Rect2(x, y, w, h)
	draw_rect(r, colour)
	draw_rect(r, INK, false, 2, true)


func _pin(x: float, y: float, r: float, colour := GOLD) -> void:
	var p := Vector2(x, y)
	draw_circle(p, r + 1.5, INK, true, -1, true)
	draw_circle(p, r, colour, true, -1, true)
	draw_circle(p - Vector2.ONE * r * 0.32, r * 0.23, Color(PAPER, 0.85), true, -1, true)


func _rod(a: Vector2, b: Vector2, w: float, colour: Color) -> void:
	draw_line(a, b, INK, w + 3, true)
	draw_line(a, b, colour, w, true)


func _shape(points: PackedVector2Array, colour: Color) -> void:
	draw_colored_polygon(points, colour)
	points.append(points[0])
	draw_polyline(points, INK, 2, true)


func _draw() -> void:
	draw_set_transform(Vector2(size.x / 2 - 72, 0))
	draw_circle(Vector2(72, 45), 43, Color(GOLD, 0.13), true, -1, true)
	draw_arc(Vector2(72, 45), 42, -PI, PI, 64, Color(GOLD, 0.48), 1.5, true)
	draw_line(Vector2(28, 82), Vector2(116, 82), Color(INK, 0.16), 5, true)
	match part:
		"enclosure_2", "enclosure_3":
			_box(26, 47, 92, 31, SEA)
			draw_arc(Vector2(72, 48), 45, PI, TAU, 40, INK, 3, true)
			for i in (3 if part == "enclosure_3" else 2):
				var x: float = 72 + (i - (1.0 if part == "enclosure_3" else 0.5)) * 30
				_pin(x, 58, 11, TEAL)
				_pin(x, 55, 6, PAPER)
				_pin(x + 2, 55, 1, INK)
				_box(x + 5, 57, 6, 3, GOLD)
			_box(22, 72, 100, 8, GOLD)
			for x: int in [47, 72, 97]:
				_rod(Vector2(x, 47), Vector2(x, 6 if x == 72 else 12), 3, GOLD)
		"galley":
			_box(35, 40, 74, 36, TEAL)
			_box(27, 38, 90, 8, GOLD)
			_box(44, 30, 56, 8, TEAL)
			_pin(72, 27, 5)
			for x: int in [52, 70, 88]:
				draw_arc(Vector2(x, 14), 7, -1.5, 1.5, 16, STEEL, 3, true)
		"crows_nest", "storm_sails":
			_rod(Vector2(44, 81), Vector2(44, 8), 7, OAK)
			if part == "storm_sails":
				_shape([Vector2(50, 16),Vector2(101, 24),Vector2(118, 45),Vector2(108, 65),Vector2(50, 76),Vector2(60, 46)], PAPER)
				for x: int in [62, 79]:
					draw_arc(Vector2(x - 26, 45), 40, -0.65, 0.65, 24, GOLD, 2, true)
				_rod(Vector2(37, 14), Vector2(111, 23), 4, OAK)
			else:
				_shape([Vector2(45, 9),Vector2(107, 21),Vector2(45, 31)], RED)
				_shape([Vector2(22, 39),Vector2(84, 39),Vector2(75, 64),Vector2(31, 64)], OAK)
				_box(20, 38, 66, 6, GOLD)
				_pin(52, 53, 5)
		"fog_lantern":
			_pin(72, 23, 15, GOLD)
			_pin(72, 23, 10, PAPER)
			_box(46, 28, 52, 47, LIGHT)
			_pin(72, 52, 13, PAPER)
			for x: int in [48, 96]:
				_box(x - 3, 29, 6, 43, OAK)
			for y: int in [24, 70]:
				_box(39, y, 66, 9, GOLD)
			_box(40, 49, 64, 5, GOLD)
		"steam_boiler":
			for x: int in [69, 97]:
				_box(x, 13, 14, 33, OAK)
				_box(x - 3, 12, 20, 7, GOLD)
			_box(41, 32, 77, 43, TEAL)
			_box(87, 32, 8, 43, GOLD)
			_pin(45, 54, 25, STEEL)
			_pin(45, 54, 14, INK)
			_pin(45, 54, 8)
			_pin(38, 20, 10, PAPER)
			_rod(Vector2(38, 20), Vector2(42, 15), 2, RED)
			_box(21, 76, 103, 6, TEAL)
			for x: int in [78, 105]: _pin(x, 54, 3)
		"brass_plating":
			_shape([Vector2(17, 26),Vector2(127, 13),Vector2(105, 66),Vector2(39, 81)], OAK)
			for j in 2:
				for i in 3:
					var p := Vector2(21 + i * 33 + 4 * j, 28 + j * 20 - i * 5)
					_shape([p, p + Vector2(33,-5), p + Vector2(29,15), p + Vector2(3,20)], LIGHT if i == 1 else GOLD)
					_pin(p.x + 7, p.y + 5, 2)
		"sick_bay", "map_room", "lure_satchel", "carry_crate", "rescue_cart":
			_case()
		"binoculars":
			_box(48, 35, 48, 17, GOLD)
			for x: int in [45, 99]:
				_box(x - 14, 18, 28, 45, TEAL)
				_box(x - 16, 15, 32, 8, GOLD)
				_pin(x, 59, 21)
				_pin(x, 59, 15, TEAL)
			_pin(72, 39, 6, OAK)
		"chain_cutters":
			for s: int in [-1, 1]:
				_rod(Vector2(72 - s * 10, 54), Vector2(72 + s * 14, 12), 10, STEEL)
				_rod(Vector2(72 - s * 9, 48), Vector2(72 - s * 31, 79), 10, RED)
			_pin(72, 37, 7)
		"rigging_knife", "pry_bar":
			_rod(Vector2(32, 74), Vector2(99, 22), 10, STEEL)
			if part == "rigging_knife":
				_shape([Vector2(52, 52),Vector2(109, 9),Vector2(101, 36),Vector2(68, 61)], STEEL)
				_rod(Vector2(49, 43), Vector2(71, 67), 6, GOLD)
			else:
				_rod(Vector2(94, 26), Vector2(121, 31), 10, STEEL)
			_rod(Vector2(28, 77), Vector2(59, 53), 15, OAK)
			_pin(39, 69, 3)


func _case() -> void:
	_pin(72, 28, 17, OAK)
	_pin(72, 28, 10, PAPER)
	_box(31, 27, 82, 45, OAK if part != "sick_bay" else TEAL)
	match part:
		"sick_bay":
			draw_rect(Rect2(54, 44, 36, 11), PAPER)
			draw_rect(Rect2(67, 33, 11, 33), PAPER)
		"map_room":
			_box(25, 21, 94, 56, PAPER)
			draw_polyline([Vector2(40,60),Vector2(60,39),Vector2(81,56),Vector2(102,34)], TEAL, 4, true)
			_pin(102, 34, 6, RED)
			_pin(40, 60, 5)
		"lure_satchel":
			_box(28, 26, 88, 23, RED)
			_box(63, 39, 18, 21, GOLD)
			_pin(72, 49, 4, INK)
		_:
			for x: int in [40, 57, 74, 91]: _box(x, 35, 8, 22, INK)
			_box(25, 64, 94, 8, GOLD)
			if part == "rescue_cart":
				for x: int in [46, 99]: _pin(x, 75, 10, STEEL)
				_rod(Vector2(111, 64), Vector2(134, 30), 5, OAK)
