class_name PaintLocker
extends StaticBody3D
## The paint locker on deck: a tall cupboard of paint pots, brushes and brass
## odds and ends. E opens the "make the ship yours" picker
## (scripts/ui/livery_screen.gd) on the machine of the player who used it.
## Added by pelicarn_ship.gd (`PaintLocker.attach(ship)`); placeholder look built
## in code (nodes `Cabinet`, `Doors`, `Pots`, `Sign`), the art pass can restyle it.

## Ship-local spot and turn (the open front faces local -x: the deck's middle).
const SPOT := Vector3(7.2, 8.0, 11.1)
const YAW := PI / 2.0
## Round 7 (video 2:12): only usable from the front, where the doors are. The
## player must stand within FRONT_ARC_DEG of straight out from the doors and
## at least FRONT_MIN in front of the cupboard's middle (metres).
const FRONT_ARC_DEG := 60.0
const FRONT_MIN := 0.3


static func attach(ship: Node3D) -> PaintLocker:
	if ship.has_node("PaintLocker"):
		return ship.get_node("PaintLocker")
	var l := PaintLocker.new()
	l.name = "PaintLocker"
	l.position = SPOT
	l.rotation.y = YAW
	ship.add_child(l)
	return l


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("paint_locker")
	collision_layer = 1
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 2.3, 0.9)
	cs.shape = box
	cs.position = Vector3(0, 1.15, 0)
	add_child(cs)
	_build()


func get_prompt() -> String:
	return "E: Paint and dress up the ship"


func can_interact(player: Node3D) -> bool:
	return player != null and in_front(player.global_position)


## True when `point` (world) is in front of the doors (local -z), not beside
## or behind the cupboard.
func in_front(point: Vector3) -> bool:
	var p := to_local(point)
	if -p.z < FRONT_MIN:
		return false
	return Vector2(p.x, -p.z).normalized().dot(Vector2(0.0, 1.0)) >= cos(deg_to_rad(FRONT_ARC_DEG))


func interact(player: Node3D) -> void:
	if not can_interact(player):
		return
	InteractFX.press(self)
	var lv := get_node_or_null("/root/Livery")
	if lv:
		lv.open_locker_for(player)


func _box(parent: Node3D, n: String, at: Vector3, size: Vector3, col: Color, kind := "matte") -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = n
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = at
	m.material_override = ArtKit.material(col, kind)
	parent.add_child(m)
	return m


func _pot(parent: Node3D, n: String, at: Vector3, col: Color) -> void:
	var tin := MeshInstance3D.new()
	tin.name = n
	var c := CylinderMesh.new()
	c.top_radius = 0.13
	c.bottom_radius = 0.13
	c.height = 0.22
	c.radial_segments = 12
	c.rings = 1
	tin.mesh = c
	tin.position = at
	tin.material_override = ArtKit.material(Color(0.7, 0.72, 0.74), "metal")
	parent.add_child(tin)
	var paint := MeshInstance3D.new()
	paint.name = "Paint"
	var p := CylinderMesh.new()
	p.top_radius = 0.12
	p.bottom_radius = 0.12
	p.height = 0.02
	paint.mesh = p
	paint.position = Vector3(0, 0.11, 0)
	paint.material_override = ArtKit.material(col)
	tin.add_child(paint)
	# A drip down the side.
	_box(tin, "Drip", Vector3(0, 0.03, -0.13), Vector3(0.05, 0.16, 0.012), col)


func _build() -> void:
	var wood := Color(0.24, 0.47, 0.46)  # teal cabinets, as the deck cabins
	var trim := Color(0.93, 0.88, 0.74)
	var cab := Node3D.new()
	cab.name = "Cabinet"
	add_child(cab)
	_box(cab, "Back", Vector3(0, 1.15, 0.38), Vector3(1.8, 2.3, 0.08), wood)
	_box(cab, "SideL", Vector3(-0.86, 1.15, 0.0), Vector3(0.08, 2.3, 0.84), wood)
	_box(cab, "SideR", Vector3(0.86, 1.15, 0.0), Vector3(0.08, 2.3, 0.84), wood)
	_box(cab, "Top", Vector3(0, 2.33, 0.0), Vector3(1.96, 0.1, 0.96), trim)
	_box(cab, "Base", Vector3(0, 0.05, 0.0), Vector3(1.9, 0.1, 0.9), Color(0.4, 0.27, 0.17), "wood")
	for i in 3:
		_box(cab, "Shelf%d" % i, Vector3(0, 0.45 + i * 0.62, 0.0), Vector3(1.66, 0.05, 0.76), Color(0.66, 0.47, 0.3), "wood")
	# Doors swung open to either side.
	var doors := Node3D.new()
	doors.name = "Doors"
	cab.add_child(doors)
	var dl := _box(doors, "DoorL", Vector3(-1.25, 1.15, -0.4), Vector3(0.82, 2.1, 0.05), wood)
	dl.rotation.y = 1.25
	dl.position = Vector3(-1.05, 1.15, -0.55)
	var dr := _box(doors, "DoorR", Vector3(1.25, 1.15, -0.4), Vector3(0.82, 2.1, 0.05), wood)
	dr.rotation.y = -1.25
	dr.position = Vector3(1.05, 1.15, -0.55)
	# Paint pots on the shelves, in the hull and balloon colours.
	var pots := Node3D.new()
	pots.name = "Pots"
	cab.add_child(pots)
	var colours: Array[Color] = []
	for h in LiveryDB.HULLS:
		if h[1] != null:
			colours.append(h[1])
	for b in LiveryDB.BALLOON_PAINTS:
		colours.append(b[1][1])
	var k := 0
	for shelf in 3:
		for slot in 5:
			if k >= colours.size():
				break
			_pot(pots, "Pot%d" % k, Vector3(-0.62 + slot * 0.31, 0.59 + shelf * 0.62, -0.05 + (slot % 2) * 0.12), colours[k])
			k += 1
	# Brushes in a jar on the top shelf.
	for i in 3:
		var br := _box(pots, "Brush%d" % i, Vector3(0.62 + i * 0.05, 1.98, -0.1), Vector3(0.03, 0.4, 0.03), Color(0.66, 0.47, 0.3), "wood")
		br.rotation.z = (i - 1) * 0.2
	# A painted sign on top: a little ship silhouette with a brush stroke.
	var sign := Node3D.new()
	sign.name = "Sign"
	sign.position = Vector3(0, 2.62, -0.1)
	cab.add_child(sign)
	_box(sign, "Board", Vector3.ZERO, Vector3(1.4, 0.46, 0.05), trim)
	_box(sign, "StrokeA", Vector3(-0.3, 0.05, -0.03), Vector3(0.5, 0.12, 0.02), Color(0.89, 0.27, 0.23))
	_box(sign, "StrokeB", Vector3(0.12, -0.04, -0.03), Vector3(0.5, 0.12, 0.02), Color(0.17, 0.56, 0.55))
	_box(sign, "StrokeC", Vector3(0.42, 0.07, -0.03), Vector3(0.3, 0.12, 0.02), Color(0.96, 0.74, 0.25))
