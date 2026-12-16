class_name HullGuard
extends RefCounted
## Round 7 (Romke's video 2:10-2:18, the quit point): by the paint locker the
## player hopped onto the deck crates beside the starboard rail (`Col003`, top
## 1 m above the deck, just forward of the old rail guards), stepped over the
## 1.2 m rail and fell down the ship's side. The hull model is wider than the
## deck's collider (its skin is at |x| 8.32, the rail's outer face at 8.0) and
## had no collision, so the player and the third-person camera slid down
## *inside* the wooden hull, deck lights on both sides, until the sea.
##
## attach(ship) (one line in pelicarn_ship.gd _ready, after the aft deck is
## built) now adds:
## - `RailGuards` (ship, and one under `AftDeck`): invisible walls GUARD_H above
##   the deck along both side rails, the whole length, except the glide-off
##   gaps GLIDE_GAPS on the forward deck (by the bow crates).
## - `RailCaps` (ship, and under `AftDeck`): a solid sloped cap over each rail
##   top that reaches out to CAP_OUT_X, just past the hull's skin. Too steep to
##   stand on, so whoever jumps from a glide-off gap slides off outward and
##   drops clear of the hull. `SternCap` does the same over the stern rail
##   (under `Deck/RailBack` for the main deck, under `AftDeck` for the aft one),
##   the aft end's jump-off.
## - `GlideSpots/GlideSpot<L|R>`: a little umbrella sign on the rail marking
##   each glide-off gap (looks only).
## - Camera-only collision (CameraKeepOut.LAYER) copied from the hull, wing,
##   engine and aft deck meshes (`CameraKeepOut.cover_mesh`), so the spring
##   arm stops outside the ship's skin instead of entering the hull.
## Every machine builds the same; nothing is synced.

## Rail centre and inner face (ship-local |x|); the deck's top.
const RAIL_X := 7.85
const RAIL_INNER := 7.7
const DECK_Y := 8.0
## Invisible guards: height above the deck (tall enough that nothing standing
## by the rail, e.g. the paint locker's 2.3 m top, gets a jump over it).
const GUARD_H := 3.8
const GUARD_THICK := 0.3
## Side rails, ship-local z: main deck and aft deck (built with the aft rooms).
const MAIN_Z := Vector2(-8.0, 55.85)
const AFT_Z := Vector2(55.85, 85.85)
## Glide-off gaps (ship-local z, both sides): no guard, the bow crates (top
## 0.9 m) are the step up. Keep them on the open forward deck.
const GLIDE_GAPS: Array[Vector2] = [Vector2(-8.0, -5.4)]
## Rail cap profile (|x|, y): straight up from CAP_LOW at the rail's inner
## face to CAP_TOP, sloping down outwards to CAP_EDGE at CAP_OUT_X (past the
## hull skin at 8.32, over the bulwark's top; ~53 degrees, steeper than the
## player's floor_max_angle 45, and above the 1.2 m rail's flat top at 9.2
## all the way across it), then down again.
const CAP_LOW := 3.5
const CAP_TOP := 9.75
const CAP_EDGE := 8.75
const CAP_OUT_X := 8.45
## Stern caps (z, y) over the stern rails: main deck (hull ends at z 56.4,
## the back rail's model at 56.8) and aft deck (overhang to z 87.8 low down).
const STERN_MAIN: Array[Vector2] = [Vector2(55.7, 3.5), Vector2(55.7, 9.75), Vector2(56.75, 8.4), Vector2(56.95, 3.5)]
const STERN_AFT: Array[Vector2] = [Vector2(85.7, 3.0), Vector2(85.7, 9.75), Vector2(86.85, 8.3), Vector2(88.2, 3.5), Vector2(88.2, 3.0)]
const STERN_HALF_X := 8.45
## Camera keep-out from the hull mesh: only triangles below HULL_CAM_TOP
## (hull sides and bulwarks, not rigging), aft of HULL_CAM_FRONT (not the beak
## and pouch over the gangway), and above the deck only along the sides
## (|x| >= HULL_CAM_SIDE_X), so nothing in the middle of the deck stops it.
const HULL_CAM_TOP := 9.0
const HULL_CAM_FRONT := -20.5
const HULL_CAM_SIDE_X := 7.4


static func attach(ship: Node3D) -> void:
	if ship.has_node("RailCaps"):
		return
	_add_guards(ship, ship, MAIN_Z)
	_add_caps(ship, ship, MAIN_Z)
	var back := ship.get_node_or_null("Deck/RailBack") as Node3D
	_add_stern(ship, back if back else ship, STERN_MAIN)
	var aft := ship.get_node_or_null("AftDeck") as Node3D
	if aft:
		_add_guards(ship, aft, AFT_Z)
		_add_caps(ship, aft, AFT_Z)
		_add_stern(ship, aft, STERN_AFT)
	_add_head_roof_cap(ship)
	_add_glide_signs(ship)
	_cover_camera(ship)
	# Looks only: pots, lanterns, washing lines, crates on the deck (no collision).
	load("res://scripts/ship/deck_dressing.gd").attach(ship)


## A body under `parent` whose shapes are placed in ship space.
static func _body(ship: Node3D, parent: Node3D, body_name: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.collision_layer = 1
	body.collision_mask = 0
	parent.add_child(body)
	# Shapes are given in ship space: undo the parent's offset from the ship.
	body.transform = (ship.global_transform.affine_inverse() * parent.global_transform).affine_inverse() \
		if parent != ship and parent.is_inside_tree() else Transform3D()
	return body


## The z spans of a side rail that get a guard (MAIN_Z minus the glide gaps).
static func guard_spans(span: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = [span]
	for gap in GLIDE_GAPS:
		var next: Array[Vector2] = []
		for s in out:
			if gap.y <= s.x or gap.x >= s.y:
				next.append(s)
				continue
			if gap.x > s.x:
				next.append(Vector2(s.x, gap.x))
			if gap.y < s.y:
				next.append(Vector2(gap.y, s.y))
		out = next
	return out


static func _add_guards(ship: Node3D, parent: Node3D, span: Vector2) -> void:
	var body := _body(ship, parent, "RailGuards")
	var i := 0
	for s in guard_spans(span):
		for side in [-1.0, 1.0]:
			var cs := CollisionShape3D.new()
			cs.name = "Guard%s%d" % ["L" if side < 0.0 else "R", i]
			var box := BoxShape3D.new()
			box.size = Vector3(GUARD_THICK, GUARD_H, s.y - s.x)
			cs.shape = box
			cs.position = Vector3(side * RAIL_X, DECK_Y + GUARD_H * 0.5, (s.x + s.y) * 0.5)
			body.add_child(cs)
		i += 1


static func _add_caps(ship: Node3D, parent: Node3D, span: Vector2) -> void:
	var body := _body(ship, parent, "RailCaps")
	for side in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		for z in [span.x, span.y]:
			for p in [Vector2(RAIL_INNER, CAP_LOW), Vector2(RAIL_INNER, CAP_TOP), Vector2(CAP_OUT_X, CAP_EDGE), Vector2(CAP_OUT_X, CAP_LOW)]:
				pts.append(Vector3(side * p.x, p.y, z))
		var cs := CollisionShape3D.new()
		cs.name = "Cap" + ("L" if side < 0.0 else "R")
		var shape := ConvexPolygonShape3D.new()
		shape.points = pts
		cs.shape = shape
		body.add_child(cs)


## Round 8 (explorer B2): the head room's flat roof (ship-local y 15, x +-6,
## z -20..-8) is inside the chest and neck of the hull model; someone who
## glided onto it stood inside the model and the camera was inside the
## canvas ("a huge pale green object"). A steep invisible ridge over it
## (HEAD_ROOF_RIDGE m high, steeper than 45 degrees) makes it unstandable:
## they slide off onto the deck.
const HEAD_ROOF := Rect2(-6.0, -20.0, 12.0, 12.0)
const HEAD_ROOF_Y := 15.0
const HEAD_ROOF_RIDGE := 6.8


static func _add_head_roof_cap(ship: Node3D) -> void:
	var body := _body(ship, ship, "HeadRoofCap")
	var pts := PackedVector3Array()
	var x0 := HEAD_ROOF.position.x
	var x1 := HEAD_ROOF.end.x
	var z0 := HEAD_ROOF.position.y
	var z1 := HEAD_ROOF.end.y
	for z in [z0, z1]:
		pts.append(Vector3(x0, HEAD_ROOF_Y - 0.1, z))
		pts.append(Vector3(x1, HEAD_ROOF_Y - 0.1, z))
		pts.append(Vector3(0.5 * (x0 + x1), HEAD_ROOF_Y + HEAD_ROOF_RIDGE, z))
	var cs := CollisionShape3D.new()
	cs.name = "Ridge"
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	cs.shape = shape
	body.add_child(cs)


static func _add_stern(ship: Node3D, parent: Node3D, profile: Array[Vector2]) -> void:
	var body := _body(ship, parent, "SternCap")
	var pts := PackedVector3Array()
	for x in [-STERN_HALF_X, STERN_HALF_X]:
		for p in profile:
			pts.append(Vector3(x, p.y, p.x))
	var cs := CollisionShape3D.new()
	cs.name = "Cap"
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	cs.shape = shape
	body.add_child(cs)


## A small brass post with a striped umbrella on the rail at each glide-off
## gap: "you can glide from here".
static func _add_glide_signs(ship: Node3D) -> void:
	var root := Node3D.new()
	root.name = "GlideSpots"
	ship.add_child(root)
	var brass := ArtKit.material(Color(0.82, 0.62, 0.3), "metal")
	var red := ArtKit.material(Color(0.84, 0.27, 0.22))
	var cream := ArtKit.material(Color(0.95, 0.9, 0.78))
	for gap in GLIDE_GAPS:
		for side in [-1.0, 1.0]:
			var spot := Node3D.new()
			spot.name = "GlideSpot" + ("L" if side < 0.0 else "R")
			spot.position = Vector3(side * RAIL_X, DECK_Y + 1.2, gap.y - 0.35)
			root.add_child(spot)
			var post := MeshInstance3D.new()
			post.name = "Post"
			var c := CylinderMesh.new()
			c.top_radius = 0.035
			c.bottom_radius = 0.045
			c.height = 0.75
			post.mesh = c
			post.position = Vector3(0, 0.37, 0)
			post.material_override = brass
			spot.add_child(post)
			for k in 2:
				var canopy := MeshInstance3D.new()
				canopy.name = "Canopy" if k == 0 else "Stripe"
				var cone := CylinderMesh.new()
				cone.top_radius = 0.02
				cone.bottom_radius = 0.38 if k == 0 else 0.2
				cone.height = 0.2 if k == 0 else 0.106
				cone.radial_segments = 8
				cone.rings = 1
				canopy.mesh = cone
				canopy.position = Vector3(0, 0.82 + (0.0 if k == 0 else 0.05), 0)
				canopy.material_override = red if k == 0 else cream
				spot.add_child(canopy)
			# Tilted out over the side, like someone about to step off.
			spot.rotation.z = -side * 0.25


## Camera-only copies of the ship's outer skin (see the constants above).
static func _cover_camera(ship: Node3D) -> void:
	var model := ship.get_node_or_null("Model")
	if model:
		var hull := model.find_child("Pelicarn_mesh", true, false) as MeshInstance3D
		if hull:
			CameraKeepOut.cover_mesh(hull, ship, _hull_keeps)
		for n in ["WingL_mesh", "WingR_mesh"]:
			var wing := model.find_child(n, true, false) as MeshInstance3D
			if wing:
				CameraKeepOut.cover_mesh(wing, ship, Callable(), true)  # thin canvas: both sides
		for n in ["PropEngineL_mesh", "PropEngineR_mesh"]:
			var eng := model.find_child(n, true, false) as MeshInstance3D
			if eng:
				CameraKeepOut.cover_mesh(eng, ship)
	var aft := ship.get_node_or_null("AftDeck")
	if aft:
		var aft_mesh := aft.find_child("AftDeck_mesh", true, false) as MeshInstance3D
		if aft_mesh:
			CameraKeepOut.cover_mesh(aft_mesh, ship, _hull_keeps)


## Which hull triangles (ship-local corners) the camera keeps out of.
static func _hull_keeps(a: Vector3, b: Vector3, c: Vector3) -> bool:
	var top := maxf(a.y, maxf(b.y, c.y))
	if top >= HULL_CAM_TOP or minf(a.z, minf(b.z, c.z)) < HULL_CAM_FRONT:
		return false
	return top <= DECK_Y + 0.1 or minf(absf(a.x), minf(absf(b.x), absf(c.x))) >= HULL_CAM_SIDE_X
