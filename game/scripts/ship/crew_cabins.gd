extends Node3D
## The crew cabins: four small open-fronted cabins on Pelicarn's deck, two on
## each side between the rear pen and the workshop/galley (ship z 36.5-42.3).
## One per player (Keepsakes.assign_cabins), each with light personal touches
## and a keepsake shelf. Placeholder look built in code; added by
## pelicarn_ship.gd (`CrewCabins.attach(ship)`).
##
## For the art thread: move cabins with SPOTS (ship-local position and turn;
## local -z is the open front). Nodes: CrewCabins/Cabin<n>/Walls (collision +
## Shell meshes), Bunk, Pennant, Rug, Lamp, Plant, Shelf (each a CabinTouch with
## a rebuilt child "Look"), NamePlate, Curtain. A cabin model can replace
## Walls/Shell; the touches only need their node positions.

const TouchScript := preload("res://scripts/ship/cabin_touch.gd")

## Ship-local [position, yaw] of each cabin.
## Round 7: 0.8 m further aft and 0.2 m narrower, so a 1 m gap opens between
## the rear pen's back glass (z 35.38) and the first cabins: the walkways
## beside the pens were dead ends and the back deck (workshop, galley,
## cabins) couldn't be walked to (tests/smoke_deck_paths.gd).
const SPOTS := [
	[Vector3(-6.5, 8.0, 37.9), -PI / 2.0],
	[Vector3(6.5, 8.0, 37.9), PI / 2.0],
	[Vector3(-6.5, 8.0, 40.9), -PI / 2.0],
	[Vector3(6.5, 8.0, 40.9), PI / 2.0],
]
const WIDTH := 2.8
const DEPTH := 2.6
const HEIGHT := 2.7

const WOOD := Color(0.66, 0.47, 0.3)
const WOOD_DARK := Color(0.45, 0.3, 0.19)
const BRASS := Color(0.82, 0.62, 0.3)

const BLANKETS := [Color(0.25, 0.45, 0.72), Color(0.72, 0.3, 0.22), Color(0.36, 0.55, 0.3),
	Color(0.95, 0.76, 0.25), Color(0.62, 0.52, 0.82), Color(0.8, 0.5, 0.4)]
const LAMPS := [Color(1.0, 0.74, 0.42), Color(1.0, 0.55, 0.62), Color(0.5, 0.95, 0.82), Color(0.7, 0.8, 1.0)]
const RUGS := [Color(0.82, 0.72, 0.55), Color(0.7, 0.42, 0.3), Color(0.32, 0.45, 0.62), Color(0.55, 0.62, 0.4)]

var _cabins: Array[Node3D] = []
var _touches: Array = []  # per cabin: key -> CabinTouch


static func attach(ship: Node3D) -> Node3D:
	if ship.has_node("CrewCabins"):
		return ship.get_node("CrewCabins")
	var c: Node3D = load("res://scripts/ship/crew_cabins.gd").new()
	c.name = "CrewCabins"
	ship.add_child(c)
	return c


func _ready() -> void:
	for i in SPOTS.size():
		_build_cabin(i)
	var k := get_node_or_null("/root/Keepsakes")
	if k:
		k.changed.connect(refresh)
	var lv := get_node_or_null("/root/Livery")
	if lv:
		lv.changed.connect(refresh)
	refresh()


func _mat(c: Color, kind := "matte") -> Material:
	return ArtKit.material(c, kind)


func _box(parent: Node3D, n: String, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = n
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.material_override = mat
	m.position = at
	parent.add_child(m)
	return m


func _cyl(parent: Node3D, n: String, at: Vector3, r: float, h: float, mat: Material, top := -1.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = n
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r if top < 0.0 else top
	c.height = h
	c.radial_segments = 14
	c.rings = 1
	m.mesh = c
	m.material_override = mat
	m.position = at
	parent.add_child(m)
	return m


func _ball(parent: Node3D, n: String, at: Vector3, r: float, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = n
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 12
	s.rings = 6
	m.mesh = s
	m.material_override = mat
	m.position = at
	parent.add_child(m)
	return m


func _solid(body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = at
	body.add_child(cs)


func _build_cabin(i: int) -> void:
	var cab := Node3D.new()
	cab.name = "Cabin%d" % i
	cab.position = SPOTS[i][0]
	cab.rotation.y = SPOTS[i][1]
	add_child(cab)
	_cabins.append(cab)
	var hw := WIDTH / 2.0
	var hd := DEPTH / 2.0
	# Walls, roof and the bunk frame: solid.
	var walls := StaticBody3D.new()
	walls.name = "Walls"
	cab.add_child(walls)
	var shell := Node3D.new()
	shell.name = "Shell"
	walls.add_child(shell)
	var wood := _mat(WOOD, "wood")
	var dark := _mat(WOOD_DARK, "wood")
	for part in [["Back", Vector3(0, HEIGHT / 2.0, hd), Vector3(WIDTH, HEIGHT, 0.12)],
			["SideL", Vector3(-hw, HEIGHT / 2.0, 0), Vector3(0.12, HEIGHT, DEPTH)],
			["SideR", Vector3(hw, HEIGHT / 2.0, 0), Vector3(0.12, HEIGHT, DEPTH)],
			["Roof", Vector3(0, HEIGHT + 0.06, 0.05), Vector3(WIDTH + 0.3, 0.12, DEPTH + 0.3)]]:
		_box(shell, part[0], part[1], part[2], wood if part[0] != "Roof" else dark)
		_solid(walls, part[1], part[2])
	_box(shell, "Lintel", Vector3(0, HEIGHT - 0.14, -hd), Vector3(WIDTH, 0.28, 0.14), dark)
	_box(shell, "PostL", Vector3(-hw, HEIGHT / 2.0, -hd), Vector3(0.18, HEIGHT, 0.18), dark)
	_box(shell, "PostR", Vector3(hw, HEIGHT / 2.0, -hd), Vector3(0.18, HEIGHT, 0.18), dark)
	_box(shell, "BunkFrame", Vector3(-0.45, 0.22, 0.8), Vector3(2.0, 0.44, 0.92), dark)
	_solid(walls, Vector3(-0.45, 0.22, 0.8), Vector3(2.0, 0.44, 0.92))
	_box(shell, "Mattress", Vector3(-0.45, 0.5, 0.8), Vector3(1.9, 0.14, 0.82), _mat(Color(0.93, 0.9, 0.82), "canvas"))
	_box(shell, "Pillow", Vector3(-1.2, 0.62, 0.8), Vector3(0.36, 0.12, 0.6), _mat(Color(0.98, 0.97, 0.93), "canvas"))
	# Keepsake shelf boards on the right-hand wall.
	for y in [1.05, 1.5]:
		_box(shell, "Board%d" % int(y * 100), Vector3(hw - 0.17, y, 0.25), Vector3(0.26, 0.05, 1.5), dark)
	# Curtain drawn back to the right post.
	var curtain := _box(cab, "Curtain", Vector3(hw - 0.3, 1.25, -hd + 0.05), Vector3(0.45, 2.2, 0.05), _mat(Color(0.78, 0.36, 0.3), "canvas"))
	curtain.rotation.y = 0.15
	_box(cab, "CurtainRod", Vector3(0, HEIGHT - 0.32, -hd + 0.05), Vector3(WIDTH - 0.2, 0.04, 0.04), _mat(BRASS, "metal"))
	# Name plate on the lintel, facing out.
	var plate := Label3D.new()
	plate.name = "NamePlate"
	plate.position = Vector3(0, HEIGHT - 0.14, -hd - 0.08)
	plate.rotation.y = PI
	plate.font_size = 40
	plate.outline_size = 8
	plate.pixel_size = 0.006
	plate.modulate = Color(1.0, 0.92, 0.75)
	plate.outline_modulate = Color(0.2, 0.12, 0.06)
	plate.visibility_range_end = 18.0
	cab.add_child(plate)
	# The touches (each one a CabinTouch that E can use).
	var t := {}
	for spec in [["blanket", "Bunk", Vector3(-0.25, 0.0, 0.75)], ["pennant", "Pennant", Vector3(-hw + 0.12, 0.0, -0.1)],
			["rug", "Rug", Vector3(0.1, 0.0, -0.35)], ["lamp", "Lamp", Vector3(0.95, 0.0, 1.0)],
			["plant", "Plant", Vector3(-1.1, 0.0, -0.9)], ["shelf", "Shelf", Vector3(hw - 0.2, 0.0, 0.1)],
			["photo", "Photo", Vector3(-0.45, 1.5, hd - 0.1)]]:
		var body: StaticBody3D = TouchScript.new()
		body.name = spec[1]
		body.cabin = i
		body.key = spec[0]
		body.position = spec[2]
		cab.add_child(body)
		t[spec[0]] = body
	_touches.append(t)
	# A soft lamp light (its colour is a touch).
	var light := OmniLight3D.new()
	light.name = "Light"
	light.position = Vector3(0.95, 1.2, 1.0)
	light.omni_range = 3.6
	light.light_energy = 0.9
	light.shadow_enabled = false
	cab.add_child(light)


## Redraws every cabin from Keepsakes (every machine).
func refresh() -> void:
	var k := get_node_or_null("/root/Keepsakes")
	if k == null:
		return
	for i in _cabins.size():
		var cab := _cabins[i]
		var owner: String = k.owner_of(i)
		(cab.get_node("NamePlate") as Label3D).text = "%s's cabin" % owner if owner != "" else "Spare cabin"
		var t: Dictionary = _touches[i]
		_draw_blanket(_look(t.blanket), k.touch(i, "blanket"))
		_draw_pennant(_look(t.pennant), k.touch(i, "pennant"))
		_draw_rug(_look(t.rug), k.touch(i, "rug"))
		var lamp_col: Color = LAMPS[clampi(k.touch(i, "lamp"), 0, LAMPS.size() - 1)]
		_draw_lamp(_look(t.lamp), lamp_col)
		(cab.get_node("Light") as OmniLight3D).light_color = lamp_col
		_draw_plant(_look(t.plant), k.touch(i, "plant"))
		_draw_shelf(_look(t.shelf), k.trophies_of(owner) if owner != "" else [])
		var lv := get_node_or_null("/root/Livery")
		_draw_photo(_look(t.photo), lv.cabin_photo(owner) if lv and owner != "" else null)


## The photo pinned on the back wall over the bunk (a blank card until one is
## pinned with the photo camera, see Livery.pin_photo).
func _draw_photo(look: Node3D, tex: Texture2D) -> void:
	_box(look, "Frame", Vector3(0, 0, 0.02), Vector3(1.0, 0.64, 0.04), _mat(WOOD_DARK, "wood"))
	var q := MeshInstance3D.new()
	q.name = "Picture"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 0.506)
	q.mesh = quad
	q.rotation.y = PI
	q.position = Vector3(0, 0, -0.005)
	var m := StandardMaterial3D.new()
	m.roughness = 0.6
	if tex:
		m.albedo_texture = tex
	else:
		m.albedo_color = Color(0.93, 0.88, 0.76)
	q.material_override = m
	look.add_child(q)
	if tex == null:
		# A pencil sketch of the ship on the blank card: two strokes and a dot.
		_box(look, "SketchHull", Vector3(0.05, -0.08, -0.012), Vector3(0.42, 0.06, 0.005), _mat(Color(0.55, 0.47, 0.38)))
		_box(look, "SketchBag", Vector3(0.05, 0.08, -0.012), Vector3(0.5, 0.14, 0.005), _mat(Color(0.65, 0.57, 0.47)))
	# Brass pins in the top corners.
	_ball(look, "PinL", Vector3(-0.4, 0.26, -0.03), 0.025, _mat(BRASS, "metal"))
	_ball(look, "PinR", Vector3(0.4, 0.26, -0.03), 0.025, _mat(BRASS, "metal"))


## A fresh "Look" child under a touch (the old one goes).
func _look(body: Node3D) -> Node3D:
	var old := body.get_node_or_null("Look")
	if old:
		body.remove_child(old)
		old.queue_free()
	var look := Node3D.new()
	look.name = "Look"
	body.add_child(look)
	return look


func _draw_blanket(look: Node3D, i: int) -> void:
	var col: Color = BLANKETS[clampi(i, 0, BLANKETS.size() - 1)]
	# Folded over the foot end of the bunk (touch origin is at the bunk's middle).
	_box(look, "Blanket", Vector3(0.05, 0.6, 0.05), Vector3(1.3, 0.07, 0.86), _mat(col, "canvas"))
	_box(look, "Fold", Vector3(-0.58, 0.65, 0.05), Vector3(0.18, 0.06, 0.86), _mat(col.lightened(0.25), "canvas"))
	if i == 5:  # patchwork squares
		for n in 4:
			var c: Color = BLANKETS[n]
			_box(look, "Patch%d" % n, Vector3(-0.35 + n * 0.3, 0.64, 0.05 + (0.2 if n % 2 == 0 else -0.2)), Vector3(0.28, 0.01, 0.38), _mat(c, "canvas"))


func _draw_pennant(look: Node3D, i: int) -> void:
	# A banner on the left wall (facing into the cabin, along local +x).
	var base := [Color(0.16, 0.22, 0.42), Color(0.95, 0.92, 0.84), Color(0.2, 0.42, 0.68), Color(0.12, 0.14, 0.32),
		Color(0.15, 0.15, 0.17), Color(0.92, 0.5, 0.2)][clampi(i, 0, 5)] as Color
	var root := Node3D.new()
	root.name = "Banner"
	root.position = Vector3(0.0, 1.75, 0.0)
	look.add_child(root)
	_box(root, "Cloth", Vector3.ZERO, Vector3(0.03, 0.85, 0.7), _mat(base, "canvas"))
	_box(root, "Pole", Vector3(0.02, 0.45, 0), Vector3(0.04, 0.04, 0.8), _mat(BRASS, "metal"))
	var front := Vector3(0.025, 0, 0)
	match i:
		0:  # Pelicarn crest: a gold disc with a beak
			var d := _cyl(root, "Disc", front, 0.2, 0.02, _mat(Color(0.95, 0.78, 0.3), "metal"))
			d.rotation.z = PI / 2.0
			_box(root, "Beak", front + Vector3(0.01, -0.02, 0.08), Vector3(0.02, 0.07, 0.2), _mat(Color(0.95, 0.55, 0.2)))
		1:  # Stripes
			for n in 3:
				_box(root, "Stripe%d" % n, front + Vector3(0, 0.25 - n * 0.25, 0), Vector3(0.01, 0.1, 0.7), _mat([Color(0.8, 0.25, 0.22), Color(0.25, 0.45, 0.75), Color(0.95, 0.75, 0.25)][n]))
		2:  # Wave
			for n in 3:
				var w := _box(root, "Wave%d" % n, front + Vector3(0, -0.12, -0.22 + n * 0.22), Vector3(0.01, 0.08, 0.24), _mat(Color(0.95, 0.97, 1.0)))
				w.rotation.x = 0.4 if n % 2 == 0 else -0.4
		3:  # Star
			for a in 2:
				var s := _box(root, "Star%d" % a, front, Vector3(0.01, 0.3, 0.3), _mat(Color(1.0, 0.85, 0.35)))
				s.rotation.x = PI / 4.0 * a
		4:  # Puffin: white face, orange beak
			_box(root, "Face", front + Vector3(0, 0.05, 0), Vector3(0.01, 0.3, 0.26), _mat(Color(0.96, 0.96, 0.94)))
			_box(root, "PBeak", front + Vector3(0.01, -0.02, 0.17), Vector3(0.01, 0.12, 0.12), _mat(Color(0.95, 0.45, 0.15)))
			_ball(root, "Eye", front + Vector3(0.01, 0.1, 0.05), 0.03, _mat(Color(0.1, 0.1, 0.1)))
		5:  # Golden sun
			var sun := _cyl(root, "Sun", front, 0.18, 0.02, _mat(Color(1.0, 0.86, 0.3), "glow"))
			sun.rotation.z = PI / 2.0
			for n in 8:
				var r := _box(root, "Ray%d" % n, front + Vector3(0, sin(n * PI / 4.0) * 0.27, cos(n * PI / 4.0) * 0.27), Vector3(0.01, 0.06, 0.06), _mat(Color(1.0, 0.86, 0.3), "glow"))
				r.rotation.x = n * PI / 4.0


func _draw_rug(look: Node3D, i: int) -> void:
	var col: Color = RUGS[clampi(i, 0, RUGS.size() - 1)]
	match i:
		1:  # braided: round, rings
			for n in 3:
				_cyl(look, "Ring%d" % n, Vector3(0, 0.012 + n * 0.002, 0), 0.75 - n * 0.22, 0.02, _mat(col if n % 2 == 0 else col.lightened(0.3), "canvas"))
		2:  # striped
			_box(look, "Rug", Vector3(0, 0.012, 0), Vector3(1.5, 0.02, 0.95), _mat(col, "canvas"))
			for n in 3:
				_box(look, "Stripe%d" % n, Vector3(-0.5 + n * 0.5, 0.024, 0), Vector3(0.16, 0.01, 0.95), _mat(Color(0.95, 0.9, 0.78), "canvas"))
		3:  # checked
			for x in 3:
				for z in 2:
					_box(look, "Check%d%d" % [x, z], Vector3(-0.5 + x * 0.5, 0.012, -0.24 + z * 0.48), Vector3(0.5, 0.02, 0.48), _mat(col if (x + z) % 2 == 0 else Color(0.95, 0.9, 0.78), "canvas"))
		_:
			_box(look, "Rug", Vector3(0, 0.012, 0), Vector3(1.5, 0.02, 0.95), _mat(col, "canvas"))


func _draw_lamp(look: Node3D, col: Color) -> void:
	_box(look, "Stand", Vector3(0, 0.35, 0), Vector3(0.5, 0.7, 0.5), _mat(WOOD_DARK, "wood"))
	_cyl(look, "Base", Vector3(0, 0.74, 0), 0.12, 0.06, _mat(BRASS, "metal"))
	_cyl(look, "Glass", Vector3(0, 0.9, 0), 0.1, 0.26, _mat(col, "glow"))
	_cyl(look, "Cap", Vector3(0, 1.06, 0), 0.08, 0.06, _mat(BRASS, "metal"), 0.03)


func _draw_plant(look: Node3D, i: int) -> void:
	_cyl(look, "Pot", Vector3(0, 0.16, 0), 0.17, 0.32, _mat(Color(0.75, 0.42, 0.3)), 0.21)
	_cyl(look, "Soil", Vector3(0, 0.32, 0), 0.19, 0.02, _mat(Color(0.3, 0.2, 0.12)))
	var green := _mat(Color(0.35, 0.62, 0.3))
	match i:
		1:  # fern
			for n in 6:
				var f := _box(look, "Frond%d" % n, Vector3(0, 0.55, 0), Vector3(0.06, 0.5, 0.16), green)
				f.rotation = Vector3(0.6, n * TAU / 6.0, 0)
				f.position += f.basis.y * 0.12
		2:  # flowers
			for n in 5:
				var a := n * TAU / 5.0
				_cyl(look, "Stem%d" % n, Vector3(cos(a) * 0.08, 0.5, sin(a) * 0.08), 0.012, 0.36, green)
				_ball(look, "Bloom%d" % n, Vector3(cos(a) * 0.08, 0.7, sin(a) * 0.08), 0.06,
					_mat([Color(0.95, 0.4, 0.5), Color(1.0, 0.85, 0.3), Color(0.65, 0.5, 0.95)][n % 3]))
		3:  # herbs
			for n in 4:
				_ball(look, "Herb%d" % n, Vector3(-0.07 + (n % 2) * 0.14, 0.42 + (n / 2) * 0.08, -0.05 + (n / 2) * 0.1), 0.1, _mat(Color(0.4, 0.68, 0.35).lightened(n * 0.05)))
		4:  # little tree
			_cyl(look, "Trunk", Vector3(0, 0.55, 0), 0.03, 0.45, _mat(WOOD_DARK, "wood"))
			_ball(look, "Crown", Vector3(0, 0.88, 0), 0.24, _mat(Color(0.3, 0.55, 0.28)))


## The owner's keepsakes on the two shelf boards (newest first, one per species).
func _draw_shelf(look: Node3D, mine: Array) -> void:
	var shown: Array = []
	for t in mine:
		if str(t.species) not in shown:
			shown.append(str(t.species))
		if shown.size() >= 8:
			break
	for n in shown.size():
		var row := n / 4
		var spot := Vector3(0.03, (1.08 if row == 0 else 1.53), -0.45 + (n % 4) * 0.36)
		_keepsake(look, "Keepsake%d" % n, spot, shown[n])


func _keepsake(parent: Node3D, n: String, at: Vector3, species_id: String) -> void:
	var k := Node3D.new()
	k.name = n
	k.position = at
	parent.add_child(k)
	var lookdef: Array = get_node("/root/Keepsakes").keepsake_look(species_id)
	var shape: String = lookdef[0]
	var col: Color = lookdef[1]
	var m := _mat(col)
	match shape:
		"feather":
			var q := _box(k, "Quill", Vector3(0, 0.15, 0), Vector3(0.02, 0.3, 0.09), m)
			q.rotation.x = 0.3
		"acorn":
			_ball(k, "Nut", Vector3(0, 0.08, 0), 0.06, m)
			_cyl(k, "Cup", Vector3(0, 0.13, 0), 0.065, 0.04, _mat(col.darkened(0.35)))
		"pawprint":
			var d := _cyl(k, "Token", Vector3(0, 0.1, 0), 0.08, 0.02, m)
			d.rotation.z = PI / 2.0
		"shell":
			_ball(k, "Shell", Vector3(0, 0.06, 0), 0.07, m).scale = Vector3(1.0, 0.7, 1.3)
		"pinecone":
			_cyl(k, "Cone", Vector3(0, 0.09, 0), 0.06, 0.16, m, 0.01)
		"moon":
			var mo := _cyl(k, "Moon", Vector3(0, 0.1, 0), 0.08, 0.02, _mat(col, "glow"))
			mo.rotation.z = PI / 2.0
		"star":
			for a in 2:
				var s := _box(k, "Star%d" % a, Vector3(0, 0.12, 0), Vector3(0.03, 0.14, 0.14), _mat(col, "glow"))
				s.rotation.x = PI / 4.0 * a

