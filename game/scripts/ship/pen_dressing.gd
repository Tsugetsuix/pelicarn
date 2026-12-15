class_name PenDressing
extends Node3D
## Habitat dressing inside a pen's glass house (round 7 fix 17: "pens that
## look like a home"). Looks only: no collision, nothing synced. Every machine
## builds the same thing from the patient's species and the pen's synced
## settings, so a puffin pen (turf, thrift, a turf burrow mound, wet shingle
## round a seawater basin) reads differently from a seal pen (grey shingle,
## driftwood, kelp, a sand haul-out slab, a deep pool ringed with wet stones).
##
## Parts (rebuilt only when what they follow changes, checked twice a second):
##   Ground  - a ragged patch of the habitat's ground cover over the back of
##             the floor (the doorway lane stays bare wood), with scattered
##             bits (one MultiMesh), low plants and clutter along the glass.
##             Follows the patient's species (PenHabitatsDB.ground_for); an
##             empty pen gets a fresh straw bed.
##   Nook    - a bed under the nook corner and pieces beside the nook prop,
##             from the nook setting (burrow: earth and a turf mound...).
##   Basin   - a ring under the basin and pieces on its wall side, from the
##             basin setting (seawater: wet pebbles and kelp; fresh: moss and
##             reeds, lily pads on the water...).
## Everything taller than PenHabitatsDB.LOW stays off the stations, the
## doorway lane and the middle of the floor (`is_clear`). Data and numbers:
## scripts/data/pen_habitats_db.gd. Test: tests/smoke_pen_dressing.gd.

const DB := preload("res://scripts/data/pen_habitats_db.gd")

## Seconds between checks of the patient and the settings.
const POLL := 0.5
## Half sizes of the floor inside the glass (pen-local; glass at x 5.4, z 5.3):
## no piece reaches past it, and patches stop at PATCH_HALF.
const FLOOR_HALF := Vector2(5.3, 5.2)
const PATCH_HALF := Vector2(5.2, 5.1)
## Doorway lane (pen-local x half width, z from the front glass to this z):
## nothing but the bare floor.
const DOOR_HALF := 2.3
const DOOR_TO_Z := -2.5
## The middle of the floor, where the patient is put down and walks from:
## only flat pieces (x half width, z from..to).
const MIDDLE_HALF_X := 2.6
const MIDDLE_Z := Vector2(-2.6, 3.0)
## Clearance (m) round each station for anything taller than LOW.
const STATION_CLEAR := {"FeedingBowl": 1.0, "Basin": 0.95, "NookSpot": 0.75, "LampPost": 0.6}
## The greenhouse's potted plants in the back corners (greenhouse.py).
const POTS := [Vector2(-4.45, 4.45), Vector2(4.45, 4.45)]
const POT_CLEAR := 0.5
## Where the nook props stand (enclosure.tscn Burrow/Leaves/...), and how far
## round it the prop itself reaches.
const NOOK_PROP := Vector2(3.5, 3.6)
const NOOK_PROP_CLEAR := 1.0
## Patch heights: the middle rises to this, the rim to RIM_Y (m above the floor).
const PATCH_Y := 0.02
const RIM_Y := 0.011
const FRINGE_Y := 0.006
## The fringe under a patch's rim is this much bigger than the patch.
const FRINGE_GROW := 1.06

var pen: Node3D = null
## What was built: one entry per piece {name, part, at (pen-local x, z), r, h}.
var pieces: Array[Dictionary] = []
## Pieces the data asked for that would have stood in the way (left out).
var skipped: Array[String] = []
var ground_kind: String = ""
var nook_kind: String = ""
var basin_kind: String = ""

var _poll: float = 0.0
## The ground's banks (PenHabitatsDB.BANKS, or none for a flat pen).
var _banks: Array = []
var _stations: Dictionary = {}

static var _vc_mat: ShaderMaterial = null
static var _bit_meshes: Dictionary = {}
static var _built_meshes: Dictionary = {}


## Adds the dressing to a pen (one line in enclosure.gd _ready).
static func attach(enclosure: Node3D) -> PenDressing:
	var d := PenDressing.new()
	d.name = "PenDressing"
	d.pen = enclosure
	enclosure.add_child(d)
	return d


func _ready() -> void:
	if pen == null:
		pen = get_parent() as Node3D
	for n: String in STATION_CLEAR:
		var s := pen.get_node_or_null(n) as Node3D
		if s:
			_stations[n] = Vector2(s.position.x, s.position.z)
	refresh()


func _process(delta: float) -> void:
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = POLL
	refresh()


## The patient's species ("" when the pen is empty).
func patient_species() -> String:
	var p: Node = pen.call("patient") if pen and pen.has_method("patient") else null
	return str(p.get("species_id")) if p else ""


## Rebuilds whichever parts changed since the last look.
func refresh() -> void:
	if pen == null:
		return
	var settings: Dictionary = pen.get("settings")
	var g := DB.ground_for(patient_species())
	var n := str(settings.get("nook", "none"))
	var b := str(settings.get("basin", "empty"))
	if g != ground_kind:
		ground_kind = g
		_build_ground()
	if n != nook_kind:
		nook_kind = n
		_build_nook()
	if b != basin_kind:
		basin_kind = b
		_build_basin()


# --- Parts ---------------------------------------------------------------------

func _build_ground() -> void:
	var part := _fresh_part("Ground")
	var spec: Dictionary = DB.GROUNDS[ground_kind]
	var shape: Dictionary = DB.EMPTY_PATCH if ground_kind == DB.EMPTY_GROUND and patient_species() == "" else DB.GROUND_PATCH
	var rng := _rng("ground|" + ground_kind)
	var at: Vector2 = shape.at
	_patch(part, "Patch", str(spec.patch), at, shape.half, float(shape.ragged), rng)
	_banks = DB.BANKS if bool(spec.get("banks", true)) else []
	for i in _banks.size():
		_bank(part, "Bank%d" % i, str(spec.patch), _banks[i], rng)
	# Low plants: random spots on the patch that pass the tall-piece rules.
	for t: Array in spec.get("tufts", []):
		for i in int(t[1]):
			for _try in 14:
				var p := at + Vector2(rng.randf_range(-1.0, 1.0) * shape.half.x, rng.randf_range(-1.0, 1.0) * shape.half.y) * 0.95
				if _inside_patch(p - at, shape.half, float(shape.ragged), rng.seed) and is_clear(p, 0.4, true):
					_piece(part, "ground", str(t[0]), p, float(t[2]) * rng.randf_range(0.85, 1.15), rng.randf_range(0.0, 360.0))
					break
	for sp: Array in spec.get("sprigs", []):
		_sprigs(part, str(sp[0]), int(sp[1]), sp[2], at, shape.half, float(shape.ragged), rng)
	for c: Array in spec.get("clutter", []):
		var spot: Vector2 = DB.WALL_SPOTS[int(c[1])]
		_piece(part, "clutter", str(c[0]), spot, float(c[2]), float(c[3]))


func _build_nook() -> void:
	var part := _fresh_part("Nook")
	var spec: Dictionary = DB.NOOK_DRESS.get(nook_kind, DB.NOOK_DRESS["none"])
	var rng := _rng("nook|" + nook_kind)
	var r := float(spec.r)
	# The bed leans towards the corner, so it shows round the prop's sides.
	_patch(part, "Bed", str(spec.bed), NOOK_PROP + Vector2(-0.2, 0.1), Vector2(r * 1.15, r), 0.2, rng)
	for pc: Array in spec.pieces:
		_piece(part, "nook", str(pc[0]), NOOK_PROP + (pc[1] as Vector2), float(pc[2]), float(pc[3]))


func _build_basin() -> void:
	var part := _fresh_part("Basin")
	var spec: Dictionary = DB.BASIN_DRESS.get(basin_kind, DB.BASIN_DRESS["empty"])
	if str(spec.bed) == "":
		return
	var at: Vector2 = _stations.get("Basin", Vector2(-3.5, 3.0))
	var rng := _rng("basin|" + basin_kind)
	var r := float(spec.r)
	_patch(part, "Ring", str(spec.bed), at, Vector2(r, r), 0.16, rng)
	for pc: Array in spec.pieces:
		_piece(part, "basin", str(pc[0]), at + (pc[1] as Vector2), float(pc[2]), float(pc[3]))


## Empties (or makes) one part. Old pieces leave the tree at once, so a
## check right after a change sees only the new ones.
func _fresh_part(part_name: String) -> Node3D:
	var part_id := part_name.to_lower()
	for i in range(pieces.size() - 1, -1, -1):
		if pieces[i].part_node == part_id:
			pieces.remove_at(i)
	for i in range(skipped.size() - 1, -1, -1):
		if skipped[i].begins_with(part_id + ":"):
			skipped.remove_at(i)
	var old := get_node_or_null(part_name)
	if old:
		remove_child(old)
		old.queue_free()
	var part := Node3D.new()
	part.name = part_name
	add_child(part)
	return part


func _rng(what: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s|%s" % [pen.name, what]).hash()
	return rng


# --- Where things may stand ------------------------------------------------------

## Height of the dressed ground at `p` (pen-local x, z): the patch, or the top
## of a bank.
func ground_y(p: Vector2) -> float:
	var y := PATCH_Y
	for b: Array in _banks:
		y = maxf(y, RIM_Y + float(b[2]) * _bank_shape(p, b[0], b[1]))
	return y


## 0..1: how far up a bank `p` is (a soft, slightly lumpy hump).
static func _bank_shape(p: Vector2, centre: Vector2, half: Vector2) -> float:
	var q := (p - centre) / half
	var d := q.length()
	if d >= 1.0:
		return 0.0
	var lump := 1.0 + 0.12 * sin(p.x * 4.1 + p.y * 2.3) * sin(p.y * 3.7 - p.x * 1.3)
	return smoothstep(1.0, 0.15, d) * lump


## True if a piece of footprint radius `r` may stand at `p` (pen-local x, z).
## Tall pieces (more than PenHabitatsDB.LOW high) also keep off the stations,
## the nook prop, the pots and the middle of the floor; nothing at all goes in
## the doorway lane or through the glass.
func is_clear(p: Vector2, r: float, tall: bool) -> bool:
	if absf(p.x) > FLOOR_HALF.x - r or absf(p.y) > FLOOR_HALF.y - r:
		return false
	if absf(p.x) < DOOR_HALF + r and p.y < DOOR_TO_Z + r:
		return false
	if not tall:
		return true
	if absf(p.x) < MIDDLE_HALF_X + r and p.y > MIDDLE_Z.x - r and p.y < MIDDLE_Z.y + r:
		return false
	for n: String in _stations:
		if p.distance_to(_stations[n]) < float(STATION_CLEAR[n]) + r:
			return false
	for pot: Vector2 in POTS:
		if p.distance_to(pot) < POT_CLEAR + r:
			return false
	return p.distance_to(NOOK_PROP) >= NOOK_PROP_CLEAR + r


# --- Building blocks ----------------------------------------------------------------

## A flat ragged patch of `look` centred at `at` (pen-local), with its bits.
func _patch(part: Node3D, node_name: String, look: String, at: Vector2, half: Vector2, ragged: float, rng: RandomNumberGenerator) -> void:
	var spec: Dictionary = DB.PATCHES.get(look, {})
	if spec.is_empty():
		return
	# A darker, rougher fringe just under the rim, so the patch fades into the
	# planks like trodden earth instead of ending on a clean line.
	var fringe := MeshInstance3D.new()
	fringe.name = node_name + "Fringe"
	var dark := Color(str(spec.edge)).darkened(0.18)
	fringe.mesh = _patch_mesh(at, half * FRINGE_GROW, ragged * 1.3, dark, dark.lerp(Color(str(spec.base)), 0.3), rng.seed + 7, FRINGE_Y, FRINGE_Y * 0.6)
	fringe.material_override = _material()
	fringe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fringe.add_to_group("no_rock")
	part.add_child(fringe)
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _patch_mesh(at, half, ragged, Color(str(spec.base)), Color(str(spec.edge)), rng.seed)
	mi.material_override = _material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("no_rock")
	part.add_child(mi)
	pieces.append({"name": node_name, "part": "patch", "part_node": str(part.name).to_lower(), "look": look,
		"at": at, "r": maxf(half.x, half.y), "h": PATCH_Y})
	var kind := str(spec.get("bits", ""))
	if kind == "":
		return
	var count := mini(int(float(spec.density) * PI * half.x * half.y), DB.MAX_BITS)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _bit_mesh(kind)
	var xforms: Array[Transform3D] = []
	var cols: Array[Color] = []
	var colors: Array = spec.colors
	var size: Vector2 = spec.size
	for i in count * 2:
		if xforms.size() >= count:
			break
		var q := Vector2(rng.randf_range(-1.0, 1.0) * half.x, rng.randf_range(-1.0, 1.0) * half.y)
		if not _inside_patch(q, half, ragged, rng.seed, 1.04):
			continue
		var p := at + q
		if not is_clear(p, 0.0, false):
			continue
		var s := rng.randf_range(size.x, size.y)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, rng.randf_range(-0.12, 0.12))
		basis = basis * Basis.from_scale(_bit_scale(kind, s))
		xforms.append(Transform3D(basis, Vector3(p.x, ground_y(p) - PATCH_Y * 0.4, p.y)))
		cols.append(Color(str(colors[rng.randi() % colors.size()])).lightened(rng.randf_range(-0.06, 0.06)))
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, cols[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name + "Bits"
	mmi.multimesh = mm
	mmi.material_override = _material()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.add_to_group("no_rock")
	part.add_child(mmi)


## A hummock of the ground's look against the glass (no collision).
func _bank(part: Node3D, node_name: String, look: String, b: Array, rng: RandomNumberGenerator) -> void:
	var spec: Dictionary = DB.PATCHES.get(look, {})
	if spec.is_empty():
		return
	var centre: Vector2 = b[0]
	var half: Vector2 = b[1]
	var base := Color(str(spec.base))
	var edge := Color(str(spec.edge))
	var nx := 16
	var nz := 8
	if half.y > half.x:
		nx = 8
		nz = 16
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var k0 := float(rng.seed % 17)
	var pts: Array = []
	for j in nz + 1:
		for i in nx + 1:
			var p := centre + Vector2(lerpf(-half.x, half.x, float(i) / nx), lerpf(-half.y, half.y, float(j) / nz))
			p.x = clampf(p.x, -PATCH_HALF.x, PATCH_HALF.x)
			p.y = clampf(p.y, -PATCH_HALF.y, PATCH_HALF.y)
			var f := _bank_shape(p, centre, half)
			var y := RIM_Y * 0.5 + float(b[2]) * f
			var c := edge.lerp(base, smoothstep(0.0, 0.5, f)).lerp(base.lightened(0.12), smoothstep(0.5, 1.0, f) * 0.6)
			c = c.darkened(0.07 * sin(p.x * 6.3 + k0) * sin(p.y * 5.1))
			pts.append([Vector3(p.x, y, p.y), c])
	for j in nz:
		for i in nx:
			var a: int = j * (nx + 1) + i
			var quad := [pts[a], pts[a + 1], pts[a + nx + 2], pts[a + nx + 1]]
			for idx: int in [0, 1, 2, 0, 2, 3]:
				st.set_color(quad[idx][1])
				st.add_vertex(quad[idx][0])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = _material()
	mi.add_to_group("no_rock")
	part.add_child(mi)
	pieces.append({"name": node_name, "part": "bank", "part_node": str(part.name).to_lower(), "look": look,
		"at": centre, "r": maxf(half.x, half.y), "h": float(b[2])})


## Many tiny copies of a plant prop over the patch (one MultiMesh), low
## enough (scale range `sizes`) to sit anywhere the floor is free.
func _sprigs(part: Node3D, what: String, count: int, sizes: Vector2, at: Vector2, half: Vector2, ragged: float, rng: RandomNumberGenerator) -> void:
	var mesh := _prop_mesh(what)
	if mesh == null:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var xforms: Array[Transform3D] = []
	var top := mesh.get_aabb().end.y
	for i in count * 3:
		if xforms.size() >= count:
			break
		var q := Vector2(rng.randf_range(-1.0, 1.0) * half.x, rng.randf_range(-1.0, 1.0) * half.y)
		if not _inside_patch(q, half, ragged, rng.seed, 0.97):
			continue
		var p := at + q
		var s := rng.randf_range(sizes.x, sizes.y)
		# Taller sprigs only where tall pieces may stand.
		if not is_clear(p, 0.05, top * s > DB.LOW):
			s = minf(s, DB.LOW / maxf(top, 0.01))
			if not is_clear(p, 0.05, false):
				continue
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis.from_scale(Vector3.ONE * s)
		xforms.append(Transform3D(basis, Vector3(p.x, ground_y(p) - PATCH_Y * 0.5, p.y)))
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Sprigs_" + what
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.add_child(mmi)


## A prop's mesh with toon materials (for MultiMeshes; built once).
static func _prop_mesh(what: String) -> Mesh:
	if _built_meshes.has("prop:" + what):
		return _built_meshes["prop:" + what]
	var mesh: Mesh = null
	var inst := ArtKit.prop(what, false)
	if inst:
		var found := inst.find_children("*", "MeshInstance3D", true, false)
		var mi := (inst as MeshInstance3D) if inst is MeshInstance3D else (found[0] as MeshInstance3D if not found.is_empty() else null)
		if mi and mi.mesh:
			mesh = mi.mesh.duplicate()
			for si in mesh.get_surface_count():
				var toon: Material = LookToonify.toon_for(mesh.surface_get_material(si), "")
				if toon:
					mesh.surface_set_material(si, toon)
		inst.free()
	_built_meshes["prop:" + what] = mesh
	return mesh


## Places one piece (a prop from assets/props or a built-in) at `p`
## (pen-local x, z). Skips it when it would stand somewhere it shouldn't.
func _piece(part: Node3D, part_id: String, what: String, p: Vector2, s: float, yaw_deg: float) -> void:
	var node := _make_piece(what, s)
	if node == null:
		return
	node.name = "%s_%d" % [what.capitalize().replace(" ", ""), part.get_child_count()]
	node.position = Vector3(p.x, node.position.y + (ground_y(p) - PATCH_Y if part_id == "ground" else 0.0), p.y)
	if what == "turf_mound":
		yaw_deg = rad_to_deg(atan2(-p.x, -p.y))  # its hole looks into the pen
	node.rotation.y = deg_to_rad(yaw_deg)
	var box := _measure(node)
	var r := maxf(box.size.x, box.size.z) * 0.5
	var h := box.end.y
	if part_id in ["ground", "clutter"] and h > DB.WALK_MAX:
		# Plants and clutter out on the floor stay below a step.
		node.scale *= DB.WALK_MAX * 0.95 / h
		box = _measure(node)
		r = maxf(box.size.x, box.size.z) * 0.5
		h = box.end.y
	var floats := what.begins_with("lily_pads")
	if not floats and not is_clear(p, minf(r, 0.4), h > DB.LOW):
		skipped.append("%s: %s %s at %s" % [str(part.name).to_lower(), part_id, what, p])
		node.free()  # never entered the tree
		return
	part.add_child(node)
	pieces.append({"name": str(node.name), "part": part_id, "part_node": str(part.name).to_lower(), "what": what,
		"at": p, "r": r, "h": h})


func _make_piece(what: String, s: float) -> Node3D:
	match what:
		"rock_cluster":
			var rocks: Array[ArrayMesh] = PuffinShore.boulder_meshes()
			var root := Node3D.new()
			_mesh_child(root, rocks[0], Vector3(0, s * 0.12, 0), Vector3(s, s * 0.65, s * 0.85), null)
			_mesh_child(root, rocks[1], Vector3(s * 0.5, s * 0.06, s * 0.35), Vector3(s, s * 0.6, s) * 0.55, null)
			_mesh_child(root, rocks[2], Vector3(-s * 0.35, s * 0.05, s * 0.5), Vector3(s, s * 0.5, s * 0.9) * 0.42, null)
			return root
		"boulder", "slab", "rock_stack":
			var rocks: Array[ArrayMesh] = PuffinShore.boulder_meshes()
			var root := Node3D.new()
			var shape := Vector3(s, s * (0.32 if what == "slab" else 0.7), s * (0.8 if what == "slab" else 0.9))
			_mesh_child(root, rocks[what.length() % rocks.size()], Vector3(0, shape.y * 0.2, 0), shape, null)
			if what == "rock_stack":
				_mesh_child(root, rocks[1], Vector3(s * 0.55, shape.y * 0.15, -s * 0.1), shape * 0.7, null)
				_mesh_child(root, rocks[2], Vector3(s * 0.2, shape.y * 0.72, 0.0), shape * 0.6, null)
			return root
		"turf_mound":
			var root := Node3D.new()
			# Its hole faces +z: turn it towards the middle of the pen once placed.
			_mesh_child(root, PuffinShore.burrow_mesh(), Vector3.ZERO, Vector3.ONE * s, null)
			return root
		"leaf_heap":
			var heap := _prop("clue_leaf_pile")
			if heap:
				heap.scale = Vector3(s, s * 0.8, s)
			return heap
		"feathers":
			var root := Node3D.new()
			for i in 2:
				var f := _prop("clue_feather")
				if f:
					f.scale = Vector3.ONE * 0.32
					f.position = Vector3(0.18 * i, 0.005, -0.12 * i)
					f.rotation.y = 0.9 * i
					root.add_child(f)
			return root
		"kelp", "twigs", "bale", "snow_lump", "puddle":
			var root := Node3D.new()
			_mesh_child(root, _built(what), Vector3.ZERO, Vector3.ONE * s, null)
			return root
	var prop := _prop(what)
	if prop:
		prop.scale = Vector3.ONE * s
		if what.begins_with("lily_pads"):
			prop.position.y = 0.39  # floats on the basin's water
	return prop


## A prop from assets/props that Solidify leaves alone: dressing is walk-through
## (Solidify only gives colliders to nodes whose scene file is a prop).
func _prop(what: String) -> Node3D:
	var prop := ArtKit.prop(what)
	if prop:
		prop.scene_file_path = ""
	return prop


func _mesh_child(root: Node3D, mesh: Mesh, pos: Vector3, sc: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.scale = sc
	if mat:
		mi.material_override = mat
	root.add_child(mi)


## Box round a piece (pen-local, before it is in the tree).
func _measure(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for gi in node.find_children("*", "GeometryInstance3D", true, false) + [node]:
		var vi := gi as VisualInstance3D
		if vi == null:
			continue
		var xf := Transform3D.IDENTITY
		var cur: Node = vi
		while cur != null:
			xf = (cur as Node3D).transform * xf
			if cur == node:
				break
			cur = cur.get_parent()
		var b: AABB = xf * vi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


# --- Meshes -------------------------------------------------------------------------

## One shared toon material that takes the vertex (and MultiMesh) colours.
static func _material() -> ShaderMaterial:
	if _vc_mat == null:
		_vc_mat = ArtKit.material_unique(Color.WHITE, "ground") as ShaderMaterial
		_vc_mat.set_shader_parameter("use_vertex_color", 1.0)
		_vc_mat.set_shader_parameter("two_tone", 0.0)
		_vc_mat.set_shader_parameter("noise_strength", 0.05)
	return _vc_mat


## Edge wobble of a patch at angle `a` (0..1 times `ragged`), the same on every machine.
static func _wobble(a: float, ragged: float, seed_value: int) -> float:
	var k := float(seed_value % 997)
	return 1.0 + ragged * (0.5 * sin(a * 3.0 + k) + 0.28 * sin(a * 7.0 + k * 1.7) + 0.14 * sin(a * 13.0 + k * 0.3) + 0.08 * sin(a * 29.0 + k * 2.3))


static func _inside_patch(q: Vector2, half: Vector2, ragged: float, seed_value: int, margin := 1.0) -> bool:
	var n := Vector2(q.x / half.x, q.y / half.y)
	return n.length() <= _wobble(atan2(n.y, n.x), ragged, seed_value) * margin


func _patch_mesh(at: Vector2, half: Vector2, ragged: float, base: Color, edge: Color, seed_value: int, y_mid := PATCH_Y, y_rim := RIM_Y) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 72
	var rings := 7
	var grid: Array = []  # rings+1 rows of segs points (row 0 = the middle)
	for ri in rings + 1:
		var t := float(ri) / rings
		var row: Array = []
		for k in segs:
			var a := TAU * k / segs
			var w := _wobble(a, ragged, seed_value)
			var q := Vector2(cos(a) * half.x, sin(a) * half.y) * w * t
			var p := at + q
			p.x = clampf(p.x, -PATCH_HALF.x, PATCH_HALF.x)
			p.y = clampf(p.y, -PATCH_HALF.y, PATCH_HALF.y)
			var y := lerpf(y_mid, y_rim, t * t)
			var k0 := float(seed_value % 31)
			var tone := 0.5 + 0.5 * sin(p.x * 2.3 + p.y * 1.7 + k0) * cos(p.y * 3.1 - p.x * 0.7)
			var fine := sin(p.x * 7.3 + k0) * sin(p.y * 6.1 - k0 * 0.5)
			var c := base.lerp(edge, smoothstep(0.35, 1.0, t)).lerp(base.lightened(0.14), tone * 0.45)
			c = c.darkened(0.1 * fine) if fine > 0.0 else c.lightened(-0.06 * fine)
			row.append([Vector3(p.x, y, p.y), c])
		grid.append(row)
	for ri in rings:
		for k in segs:
			var k2 := (k + 1) % segs
			var quad := [grid[ri][k], grid[ri + 1][k], grid[ri + 1][k2], grid[ri][k2]]
			for idx: int in [0, 1, 2, 0, 2, 3]:  # clockwise from above = facing up
				st.set_normal(Vector3.UP)
				st.set_color(quad[idx][1])
				st.add_vertex(quad[idx][0])
	return st.commit()


## Mesh of one scattered bit (unit size; scaled per instance).
static func _bit_mesh(kind: String) -> Mesh:
	if _bit_meshes.has(kind):
		return _bit_meshes[kind]
	var mesh: Mesh
	match kind:
		"leaf":
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var pts := [Vector3(-0.5, 0.0, 0.0), Vector3(0.0, 0.03, -0.27), Vector3(0.5, 0.0, 0.0), Vector3(0.0, 0.03, 0.27)]
			for idx: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(Vector3.UP)
				st.add_vertex(pts[idx])
			mesh = st.commit()
		"straw":
			var b := BoxMesh.new()
			b.size = Vector3(1.0, 0.04, 0.06)
			mesh = b
		"sett":
			var b := BoxMesh.new()
			b.size = Vector3(1.0, 0.22, 0.72)
			mesh = b
		"lump":
			var sp := SphereMesh.new()
			sp.radius = 0.5
			sp.height = 1.0
			sp.radial_segments = 8
			sp.rings = 4
			mesh = sp
		_:  # pebble, crumb
			var sp := SphereMesh.new()
			sp.radius = 0.5
			sp.height = 1.0
			sp.radial_segments = 7
			sp.rings = 3
			mesh = sp
	_bit_meshes[kind] = mesh
	return mesh


static func _bit_scale(kind: String, s: float) -> Vector3:
	match kind:
		"leaf":
			return Vector3(s, s, s)
		"straw":
			return Vector3(s, 1.0, 1.0)
		"sett":
			return Vector3(s, s, s)
		"lump":
			return Vector3(s, s * 0.28, s * 0.85)
		"crumb":
			return Vector3(s, s * 0.4, s * 0.8)
	return Vector3(s, s * 0.45, s * 0.8)  # pebble


## Small built-in pieces with vertex colours (built once, shared).
static func _built(what: String) -> Mesh:
	if _built_meshes.has(what):
		return _built_meshes[what]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match what:
		"kelp":
			# Three wavy ribbons lying on the floor.
			for r in 3:
				var len := 0.75 - r * 0.15
				var off := Vector3(r * 0.09 - 0.09, 0.0, r * 0.07)
				var prev_l := Vector3.ZERO
				var prev_r := Vector3.ZERO
				for i in 9:
					var t := float(i) / 8.0
					var x := t * len - len * 0.5
					var z := sin(t * 7.0 + r) * 0.07
					var w := 0.045 * (1.0 - t * 0.6)
					var y := 0.012 + 0.008 * r
					var l := off + Vector3(x, y, z - w)
					var rr := off + Vector3(x, y, z + w)
					if i > 0:
						var c := Color("4f5a2a").lerp(Color("6f6a30"), t)
						for v: Vector3 in [prev_l, l, rr, prev_l, rr, prev_r]:
							st.set_normal(Vector3.UP)
							st.set_color(c)
							st.add_vertex(v)
					prev_l = l
					prev_r = rr
		"twigs":
			var b := BoxMesh.new()
			b.size = Vector3(1.0, 0.035, 0.035)
			for i in 5:
				var xf := Transform3D(Basis(Vector3.UP, i * 1.13).scaled(Vector3(0.35 + 0.08 * (i % 3), 1.0, 1.0)),
					Vector3(0.08 * (i % 2) - 0.04, 0.02 + 0.015 * (i % 2), 0.05 * i - 0.1))
				_append_box(st, b, xf, Color("6b4a2e").lerp(Color("8a6a44"), (i % 3) * 0.4))
		"bale":
			var body := BoxMesh.new()
			body.size = Vector3(0.75, 0.36, 0.45)
			_append_box(st, body, Transform3D(Basis(), Vector3(0, 0.18, 0)), Color("d4b465"))
			var band := BoxMesh.new()
			band.size = Vector3(0.035, 0.37, 0.46)
			for x: float in [-0.2, 0.2]:
				_append_box(st, band, Transform3D(Basis(), Vector3(x, 0.18, 0)), Color("7a5a30"))
		"snow_lump":
			var sp := SphereMesh.new()
			sp.radius = 0.5
			sp.height = 1.0
			sp.radial_segments = 10
			sp.rings = 5
			_append_box(st, sp, Transform3D(Basis().scaled(Vector3(0.7, 0.32, 0.55)), Vector3(0, 0.02, 0)), Color("f2f6f9"))
			_append_box(st, sp, Transform3D(Basis().scaled(Vector3(0.45, 0.24, 0.4)), Vector3(0.25, 0.02, 0.18)), Color("e4ebf1"))
		"puddle":
			var steps := 16
			for i in steps:
				var a0 := TAU * i / steps
				var a1 := TAU * (i + 1) / steps
				var r0 := 0.42 + 0.06 * sin(a0 * 3.0)
				var r1 := 0.42 + 0.06 * sin(a1 * 3.0)
				for v: Vector3 in [Vector3(0, 0.02, 0), Vector3(cos(a0) * r0, 0.018, sin(a0) * r0 * 0.7), Vector3(cos(a1) * r1, 0.018, sin(a1) * r1 * 0.7)]:
					st.set_normal(Vector3.UP)
					st.set_color(Color("2e2118"))
					st.add_vertex(v)
	var mesh := st.commit()
	mesh.surface_set_material(0, _material())
	_built_meshes[what] = mesh
	return mesh


static func _append_box(st: SurfaceTool, prim: PrimitiveMesh, xf: Transform3D, color: Color) -> void:
	var arr := prim.get_mesh_arrays()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var ids: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for i in ids:
		st.set_normal((xf.basis * ns[i]).normalized())
		st.set_color(color)
		st.add_vertex(xf * vs[i])
