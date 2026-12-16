extends RefCounted
## One landmark per generated island, plus flowers and clutter near the
## landing and paths, to bring the islands toward their concept pictures
## (v1 art push, same style as puffin_shore.gd: chunky, bright, warm).
## Looks only: nothing is synced, the RNG is seeded per island id so every
## machine builds the same thing. Big landmarks have simple collision; small
## clutter has none. Built by wild_island.gd after the tide pool.
##
## Node "Landmarks" under the island; children are named by feature.
## All numbers are guesses.

const LANDING := Vector3(0, 0, 28)
## Nothing big within this distance of the landing / a path / a gameplay spot.
const LANDING_CLEAR := 16.0
const PATH_CLEAR := 6.0
const SPOT_CLEAR := 5.0

static var _mats: Dictionary = {}

var _island: Node3D
var _terrain: Node
var _id := ""
var _theme := ""
var _root: Node3D
var _rng := RandomNumberGenerator.new()
var _avoid: Array = []  # [island-local point, radius]
var _areas: Dictionary = {}


static func attach(island: Node3D, terrain: Node, island_id: String) -> void:
	if terrain == null or not terrain.has_method("get_areas"):
		return
	if OS.get_environment("PELICARN_NO_LANDMARKS") != "":  # before/after screenshots
		return
	var b = load("res://scripts/world/island_landmarks.gd").new()
	b._build(island, terrain, island_id)


func _build(island: Node3D, terrain: Node, island_id: String) -> void:
	_island = island
	_terrain = terrain
	_id = island_id
	_theme = str(terrain.get("theme"))
	_areas = terrain.get_areas()
	_rng.seed = hash("landmarks_" + island_id)
	_root = Node3D.new()
	_root.name = "Landmarks"
	island.add_child(_root)
	_collect_avoid()
	match island_id:
		"gullrock": _gullrock()
		"saltmere": _saltmere()
		"hollowwood": _hollowwood()
		"reedmarsh": _reedmarsh()
		"coral_isles": _coral()
		"dune_spur": _dunes()
		"eagle_crags": _crags()
		"cloudreach": _cloudreach()
	LookRock.apply(_root, LookRock.theme_of(island))


# --- Helpers -------------------------------------------------------------------

func _collect_avoid() -> void:
	_avoid.append([LANDING, LANDING_CLEAR])
	for n in _island.get_children():
		if n is Node3D and n != _root and n != _terrain and (n.is_in_group("interactable") or n.is_in_group("clue_spot")
				or n.is_in_group("forage_spot") or n.is_in_group("anchor") or n.has_method("get_prompt")):
			_avoid.append([(n as Node3D).position, SPOT_CLEAR])
	for n in _island.get_tree().get_nodes_in_group("forage_spot"):
		if n is Node3D and _island.is_ancestor_of(n):
			_avoid.append([_island.to_local((n as Node3D).global_position), SPOT_CLEAR])
	var hab: Variant = _island.get("habitats")
	if hab is Dictionary:
		for k in hab:
			_avoid.append([hab[k].center, 6.0])


func _path_d(p: Vector3) -> float:
	var best := 999.0
	var paths: Variant = _terrain.get("paths")
	if paths is Array:
		for line: PackedVector3Array in paths:
			for q in line:
				best = minf(best, Vector2(q.x - p.x, q.z - p.z).length())
	return best


var _path_clear := PATH_CLEAR


func _ok(p: Vector3, clear: float, max_slope := 0.5, big := true) -> bool:
	if _terrain.is_water(p) or _terrain.call("_land_d", p) > -2.0 or _terrain.call("_slope", p) > max_slope:
		return false
	if big and _path_d(p) < _path_clear:
		return false
	for a in _avoid:
		if Vector2(a[0].x - p.x, a[0].z - p.z).length() < float(a[1]) + clear * 0.5:
			return false
	return bool(_terrain.call("_free", p, clear))


## A good spot for a big thing in/near a named area (null when none).
func _site(area: String, clear: float, max_slope := 0.45, spread := 1.0) -> Variant:
	if not _areas.has(area):
		return null
	var ar: Dictionary = _areas[area]
	# Relax the demands step by step when the area is crowded.
	for lvl in 4:
		_path_clear = PATH_CLEAR - 1.2 * lvl
		for k in 120:
			var a := _rng.randf() * TAU
			var d := sqrt(_rng.randf()) * float(ar.radius) * spread * (1.0 + 0.35 * lvl)
			var p: Vector3 = ar.center + Vector3(sin(a), 0, cos(a)) * d
			p.y = _terrain.ground_y(p)
			if _ok(p, clear * (1.0 - 0.25 * lvl), max_slope * (1.0 + 0.4 * lvl)):
				_path_clear = PATH_CLEAR
				return p
	_path_clear = PATH_CLEAR
	return null


func _g(p: Vector3) -> Vector3:
	return Vector3(p.x, _terrain.ground_y(p), p.z)


## A prop node. solid keeps Solidify's collider (it reads collision.json).
func _prop(nm: String, p: Vector3, s: Variant = 1.0, yaw := 0.0, solid := false, parent: Node = null) -> Node3D:
	var n := ArtKit.prop(nm)
	if n == null:
		return null
	if not solid:
		n.scene_file_path = ""
	n.position = p
	n.scale = s if s is Vector3 else Vector3.ONE * float(s)
	n.rotation.y = yaw
	(parent if parent else _root).add_child(n)
	return n


func _mat(col: Color, kind := "matte") -> Material:
	var key := "%s|%s" % [col.to_html(), kind]
	if not _mats.has(key):
		_mats[key] = ArtKit.material(col, kind)
	return _mats[key]


func _mesh(parent: Node, m: Mesh, col: Color, p: Vector3, kind := "matte", rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = _mat(col, kind)
	mi.position = p
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _box(parent: Node, size: Vector3, col: Color, p: Vector3, kind := "matte") -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mesh(parent, b, col, p, kind)


func _cyl(parent: Node, r_top: float, r_bot: float, h: float, col: Color, p: Vector3, kind := "matte", sides := 12) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	return _mesh(parent, c, col, p, kind)


## Static collision for a landmark (cylinder or box), at a local point.
func _solid_cyl(parent: Node, r: float, h: float, p: Vector3) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = h
	cs.shape = sh
	body.position = p + Vector3(0, h * 0.5, 0)
	body.add_child(cs)
	parent.add_child(body)


func _solid_box(parent: Node, size: Vector3, p: Vector3, yaw := 0.0) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.position = p + Vector3(0, size.y * 0.5, 0)
	body.rotation.y = yaw
	body.add_child(cs)
	parent.add_child(body)


## Many small blooms in one MultiMesh (one draw call per colour): clumps of
## `per` blobs scattered `spread` m round each of `n` centres inside an area.
func _blooms(area: String, cols: Array, n: int, per: int, spread := 1.6, size := 0.3, lift := 0.2, near := 0.0) -> void:
	if not _areas.has(area):
		return
	var ar: Dictionary = _areas[area]
	var pts: Array = []
	var tries := 0
	while pts.size() < n and tries < n * 30:
		tries += 1
		var a := _rng.randf() * TAU
		var d := sqrt(_rng.randf()) * float(ar.radius)
		var c: Vector3 = ar.center + Vector3(sin(a), 0, cos(a)) * d
		if _ok(c, 0.0, 0.6, false):
			pts.append(c)
	_scatter_blooms(pts, cols, per, spread, size, lift)


## Second pass: blooms are bigger (eye-level flowers read as blobs otherwise).
const BLOOM_SIZE := 1.25
const BLOOM_DENSITY := 2.0


func _scatter_blooms(pts: Array, cols: Array, per: int, spread: float, size: float, lift: float, absolute := false) -> void:
	var xf: Array = [[], [], [], []]
	if per > 1:
		per = int(ceil(per * BLOOM_DENSITY))
		size *= BLOOM_SIZE
		spread *= 0.85
	for c: Vector3 in pts:
		var ci := _rng.randi() % cols.size()
		for k in per:
			var a := _rng.randf() * TAU
			var p: Vector3 = c + Vector3(sin(a), 0, cos(a)) * spread * sqrt(_rng.randf())
			if _terrain.is_water(p) or _path_d(p) < 0.6:
				continue
			p.y = (p.y if absolute else _terrain.ground_y(p)) + lift
			var s := size * _rng.randf_range(0.7, 1.4)
			xf[ci % 4].append(Transform3D(Basis.from_scale(Vector3(s, s * 0.8, s)), p))
	for i in mini(cols.size(), 4):
		if xf[i].is_empty():
			continue
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		sm.radial_segments = 6
		sm.rings = 3
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = sm
		mm.instance_count = xf[i].size()
		for k in xf[i].size():
			mm.set_instance_transform(k, xf[i][k])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Blooms%d" % i
		mmi.multimesh = mm
		mmi.material_override = _mat(cols[i], "matte")
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(mmi)


## Blooms along the landing path and beside the landing (clutter near where
## everyone walks): a few clumps either side of the first stretch of path.
func _path_blooms(cols: Array, n: int) -> void:
	n = int(n * 1.6)
	var paths: Variant = _terrain.get("paths")
	if not (paths is Array) or paths.is_empty():
		return
	var pts: Array = []
	for k in n * 6:
		var line: PackedVector3Array = paths[_rng.randi() % paths.size()]
		if line.size() < 3:
			continue
		var q: Vector3 = line[_rng.randi() % line.size()]
		var a := _rng.randf() * TAU
		var p := q + Vector3(sin(a), 0, cos(a)) * _rng.randf_range(2.0, 4.0)
		if _ok(p, 0.0, 0.6, false) and Vector2(p.x, p.z - 28).length() < 55.0:
			pts.append(p)
		if pts.size() >= n:
			break
	_scatter_blooms(pts, cols, 8, 1.3, 0.3, 0.2)
	_landing_blooms(cols)


## Wide drifts of bloom on the meadow round the landing, where everyone stands
## (the landing's own disc stays bare).
func _landing_blooms(cols: Array) -> void:
	var pts: Array = []
	for k in 120:
		var a := _rng.randf() * TAU
		var p := LANDING + Vector3(sin(a), 0, cos(a)) * _rng.randf_range(LANDING_CLEAR + 1.0, LANDING_CLEAR + 12.0)
		p.y = _terrain.ground_y(p)
		if _ok(p, 0.0, 0.6, false):
			pts.append(p)
		if pts.size() >= 12:
			break
	_scatter_blooms(pts, cols, 9, 1.6, 0.3, 0.2)



## A flat strip that hugs the ground (path, trail): painted, no collision.
func _strip(pts: Array, width: float, col: Color, nm: String, lift := 0.1) -> void:
	# Subdivide so it follows the ground.
	var dense: Array = []
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var n := maxi(1, int(ceil(a.distance_to(b) / 1.5)))
		for k in n:
			dense.append(a.lerp(b, float(k) / n))
	dense.append(pts[pts.size() - 1])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left: Array = []
	var right: Array = []
	for i in dense.size():
		var t: Vector3 = (dense[mini(i + 1, dense.size() - 1)] - dense[maxi(i - 1, 0)])
		t.y = 0.0
		t = t.normalized()
		var nrm := Vector3(-t.z, 0, t.x)
		var w := width * 0.5 * (1.0 + 0.12 * sin(i * 1.7))
		var c: Vector3 = dense[i]
		var l := c + nrm * w
		var r := c - nrm * w
		l.y = _terrain.ground_y(l) + lift
		r.y = _terrain.ground_y(r) + lift
		left.append(l)
		right.append(r)
	for i in dense.size() - 1:
		for tri in [[left[i], right[i], right[i + 1]], [left[i], right[i + 1], left[i + 1]]]:
			var a: Vector3 = tri[0]
			var b: Vector3 = tri[1]
			var c: Vector3 = tri[2]
			if (b - a).cross(c - a).y > 0.0:
				var tmp := b
				b = c
				c = tmp
			for v in [a, b, c]:
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = st.commit()
	mi.material_override = _mat(col, "ground")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(mi)


## Grey boulders with orange lichen crusts on top (two MultiMeshes in all):
## points are island-local ground points, `s` is the scale range.
func _lichen_rocks(pts: Array, smin: float, smax: float, grey := Color("8d939a"), lichen := Color("f08a22")) -> void:
	var rocks: Array = []
	var blobs: Array = []
	var info: Array = _terrain.call("_mesh_of", "rock_large_a", grey)
	var mesh: Mesh = info[0]
	if mesh == null:
		return
	var aabb := mesh.get_aabb()
	for p: Vector3 in pts:
		var sc := _rng.randf_range(smin, smax)
		var yaw := _rng.randf() * TAU
		var pos := Vector3(p.x, _terrain.ground_y(p) - 0.3 * sc, p.z)
		var xf := Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(sc, sc * _rng.randf_range(0.9, 1.3), sc)), pos) * (info[1] as Transform3D)
		rocks.append(xf)
		for j in 38:
			var az := _rng.randf() * TAU
			var el := _rng.randf_range(0.2, 1.35)
			var dir := Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el))
			var q := xf * (aabb.get_center() + dir * aabb.size * 0.5 * 0.8)
			var up := (xf.basis * dir).normalized()
			var bx := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
			var bz := bx.cross(up)
			var z := _rng.randf_range(0.3, 0.75) * sc
			blobs.append(Transform3D(Basis(bx * z, up * z * 0.3, bz * z * 1.15), q))
	_multi(mesh, _mat(grey, "matte"), rocks, "LichenBoulders", true)
	var blob := SphereMesh.new()
	blob.radius = 0.5
	blob.height = 1.0
	blob.radial_segments = 8
	blob.rings = 4
	_multi(blob, _mat(lichen, "matte"), blobs, "LichenCrust", true)


func _multi(mesh: Mesh, mat: Material, xforms: Array, nm: String, shadow := false) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nm
	mmi.multimesh = mm
	mmi.material_override = mat
	if not shadow:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(mmi)


## Points on dry land near the coast (island-local, ground height filled in).
func _coast_points(n: int, dmin := -7.0, dmax := -2.5, clear := 2.5) -> Array:
	var out: Array = []
	for k in n * 40:
		var a := _rng.randf() * TAU
		var p := Vector3(sin(a), 0, cos(a)) * _rng.randf_range(25.0, 115.0)
		if _terrain.is_water(p):
			continue
		var d: float = _terrain.call("_land_d", p)
		if d < dmin or d > dmax:
			continue
		p.y = _terrain.ground_y(p)
		if p.y < 0.2 or not _ok(p, clear, 0.7, false):
			continue
		var near := false
		for q: Vector3 in out:
			if q.distance_to(p) < 6.0:
				near = true
				break
		if not near:
			out.append(p)
			if out.size() >= n:
				break
	return out


# --- Gullrock: lighthouse knoll, cottage, seal rocks ---------------------------

func _gullrock() -> void:
	if _areas.has("Lighthouse Point"):
		var ar: Dictionary = _areas["Lighthouse Point"]
		var c: Vector3 = ar.center
		var out := Vector3(c.x, 0, c.z).normalized()
		var side := Vector3(out.z, 0, -out.x)
		# The path: from the nearest bit of the island's own paths (or the landing) up to the lighthouse door.
		var from := LANDING
		var best := 1e9
		var paths: Variant = _terrain.get("paths")
		if paths is Array:
			for line: PackedVector3Array in paths:
				for q in line:
					var d := Vector2(q.x - c.x, q.z - c.z).length()
					if d < best and d > 8.0:
						best = d
						from = q
		var dirp := (Vector3(from.x, 0, from.z) - Vector3(c.x, 0, c.z)).normalized()
		var door := Vector3(c.x, 0, c.z) + dirp * 2.9
		var perp := Vector3(dirp.z, 0, -dirp.x)
		var route: Array = []
		var span := Vector3(from.x - door.x, 0, from.z - door.z).length()
		for k in 9:
			var t := float(k) / 8.0
			var q := door.lerp(Vector3(from.x, 0, from.z), t) + perp * sin(t * 7.0) * 2.2 * minf(t * 3.0, 1.0)
			route.append(Vector3(q.x, 0, q.z))
		_strip(route, 2.6, Color("e3cf9e"), "LighthousePath", 0.12)
		# The keeper's cottage right beside the lighthouse, door towards the path.
		var cot := _g(c + side * 7.0 + dirp * 1.5)
		var h := _prop("house_c", cot, 1.2, atan2(dirp.x, dirp.z), true)
		if h:
			h.name = "KeeperCottage"
		_avoid.append([cot, 5.0])
		# Rocky knoll round the lighthouse: lichen boulders.
		var knoll: Array = []
		for k in 9:
			var a := TAU * k / 9.0 + 0.3
			var q := c + Vector3(sin(a), 0, cos(a)) * _rng.randf_range(5.5, 11.0)
			if absf(Vector2(q.x - door.x, q.z - door.z).length()) > 3.5 and _ok(q, 1.5, 0.9, false) \
					and Vector2(q.x - cot.x, q.z - cot.z).length() > 5.0:
				knoll.append(_g(q))
		_lichen_rocks(knoll, 1.4, 2.4)
		_blooms("Lighthouse Point", [Color("e9c46a"), Color("f2f0e6"), Color("d98ab0")], 5, 6, 2.0)
	# Boulders along the whole coast, like the orange-crusted skerries.
	_lichen_rocks(_coast_points(18), 1.0, 1.9)
	# Seal rocks: flat low slabs in the cove.
	if _areas.has("Seal Cove"):
		var cv: Vector3 = _areas["Seal Cove"].center
		var outc := Vector3(cv.x, 0, cv.z).normalized()
		for k in 4:
			var a := (k - 1.5) * 0.55
			var p := cv + outc.rotated(Vector3.UP, a) * (7.0 + _rng.randf() * 3.0)
			if _terrain.ground_y(p) > -1.4:
				p.y = maxf(_terrain.ground_y(p), -0.2)
				_prop("rock_large_a", p, Vector3(1.3, 0.45, 1.1) * _rng.randf_range(0.9, 1.3), _rng.randf() * TAU)
	_blooms("Clifftop Meadow", [Color("e8d44d"), Color("f4f1e8"), Color("e58fa5")], 9, 7)
	_path_blooms([Color("e8d44d"), Color("f4f1e8"), Color("e58fa5")], 7)


# --- Saltmere: clock tower, bollards, bunting of colour -----------------------

func _saltmere() -> void:
	var p: Variant = _site("Clock Tower Hill", 7.0, 0.6, 0.6)
	if p == null:
		p = _site("Market Square", 7.0, 0.6, 1.4)
	if p != null:
		var t := Node3D.new()
		t.name = "ClockTower"
		t.position = p
		t.scale = Vector3.ONE * 1.35  # reads from the approach
		_root.add_child(t)
		var stone := Color("e8d3ae")
		var red := Color("b8553a")
		_box(t, Vector3(4.2, 9.0, 4.2), stone, Vector3(0, 4.5, 0))
		_box(t, Vector3(4.6, 0.5, 4.6), Color("a68c6c"), Vector3(0, 9.2, 0))
		_box(t, Vector3(3.4, 3.2, 3.4), stone, Vector3(0, 11.0, 0))
		var roof := _mesh(t, _pyramid(2.9, 3.6), red, Vector3(0, 14.0, 0))
		roof.rotation.y = PI / 4.0
		for s in [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
			var face := _cyl(t, 1.05, 1.05, 0.15, Color("f4ecd8"), Vector3(0, 11.0, 0) + s * 1.72)
			face.rotation = Vector3(PI / 2, 0, 0) if absf(s.z) > 0.5 else Vector3(0, 0, PI / 2)
			var hand := _box(t, Vector3(0.12, 0.8, 0.1), Color("3a3028"), Vector3(0, 11.15, 0) + s * 1.82)
			if absf(s.x) > 0.5:
				hand.rotation.y = PI / 2
		_cyl(t, 0.08, 0.08, 2.0, Color("c99a3c"), Vector3(0, 16.6, 0), "brass", 6)
		_solid_box(t, Vector3(4.2, 9.0, 4.2), Vector3.ZERO)
		_avoid.append([p, 10.0])
	_tint_town()
	# Bollards and bunting posts along the quay.
	if _areas.has("The Quay"):
		var line := PackedVector3Array()
		for a in _terrain.get("areas_list"):
			if a.name == "The Quay" and a.get("quay") is PackedVector3Array:
				line = a.quay
		for k in range(0, line.size(), 4):
			var out := Vector3(line[k].x, 0, line[k].z).normalized()
			var bp := line[k] + out * 1.3
			if bp.distance_to(LANDING) < 12.0:
				continue
			bp.y = maxf(_terrain.ground_y(bp), 0.4)
			_cyl(_root, 0.22, 0.28, 0.7, Color("3d3a3a"), bp + Vector3(0, 0.35, 0), "matte", 8)
		_quay_stock(line)
	_blooms("Market Square", [Color("d94f4f"), Color("f0c24b"), Color("f2f0e6"), Color("d27fb0")], 8, 7, 2.2, 0.3, 0.22)
	_blooms("Old Town", [Color("d94f4f"), Color("f0c24b"), Color("d27fb0")], 8, 6, 2.0, 0.3, 0.22)
	_path_blooms([Color("d94f4f"), Color("f0c24b"), Color("f2f0e6")], 8)


## Pastel walls and terracotta roofs: the houses are batched props (HouseA/B/C
## MultiMeshes in the terrain), so rebuild each batch as a few colour groups
## and hide the grey-white original. Looks only; their colliders are untouched.
const WALL_SURFACES := {"HouseA": [0, 9], "HouseB": [0, 2], "HouseC": [0, 2]}
const ROOF_SURFACES := {"HouseA": [3], "HouseB": [3], "HouseC": [3]}
const PASTELS := ["f4b7a0", "f7d98f", "a8d8c5", "9fc8ec", "eba9bb", "f3e6a0", "c9b6e4"]
const TERRACOTTAS := ["c9573a", "d4703f", "b94a32", "cf6244"]


func _tint_town() -> void:
	var groups := {}
	for n in _terrain.get_children():
		if not (n is MultiMeshInstance3D or n is MeshInstance3D):
			continue
		var base := String(n.name)
		if not WALL_SURFACES.has(base):
			continue
		var mesh: Mesh = (n as MultiMeshInstance3D).multimesh.mesh if n is MultiMeshInstance3D else (n as MeshInstance3D).mesh
		var xfs: Array = []
		if n is MultiMeshInstance3D:
			var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
			for i in mm.instance_count:
				xfs.append(mm.get_instance_transform(i))
		else:
			xfs.append((n as MeshInstance3D).transform)
		var buckets: Array = []
		for i in PASTELS.size():
			buckets.append([])
		for xf: Transform3D in xfs:
			var h := absi(hash("%s%d" % [_id, int(roundf(xf.origin.x * 2.0)) * 977 + int(roundf(xf.origin.z * 2.0))]))
			buckets[h % PASTELS.size()].append(xf)
		for i in PASTELS.size():
			if buckets[i].is_empty():
				continue
			var m: Mesh = mesh.duplicate()
			for sidx in m.get_surface_count():
				if sidx in WALL_SURFACES[base]:
					m.surface_set_material(sidx, _mat(Color(PASTELS[i]), "matte"))
				elif sidx in ROOF_SURFACES[base]:
					m.surface_set_material(sidx, _mat(Color(TERRACOTTAS[i % TERRACOTTAS.size()]), "matte"))
			_multi(m, null, buckets[i], "Tinted%s_%d" % [base, i], true)
		(n as Node3D).visible = false


## Crates, barrels, nets and pots stacked along the quay.
func _quay_stock(line: PackedVector3Array) -> void:
	var names := ["crate", "barrel_group", "fishing_net", "lobster_pot", "crate", "barrel_group"]
	var k := 2
	var i := 0
	while k < line.size():
		var q := line[k]
		var out := Vector3(q.x, 0, q.z).normalized()
		var p := q + out * 1.1
		p.y = maxf(_terrain.ground_y(p), 0.4)
		if p.distance_to(LANDING) > 13.0 and _terrain.call("_land_d", p) < -0.5 and _ok(p, 0.0, 0.8, false):
			_prop(names[i % names.size()], p, _rng.randf_range(0.95, 1.2), atan2(out.x, out.z) + _rng.randf_range(-0.4, 0.4))
			if names[i % names.size()] == "crate":
				_prop("crate", p + Vector3(0, 0.95, 0), 0.9, _rng.randf() * TAU)
			i += 1
		k += 3


func _pyramid(r: float, h: float) -> Mesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 4
	c.rings = 1
	return c


# --- Hollowwood: a hollow giant oak you walk through ---------------------------

func _hollowwood() -> void:
	var p: Variant = _site("Old Oak Wood", 11.0, 0.35, 0.7)
	if p != null:
		var t := Node3D.new()
		t.name = "HollowOak"
		t.position = p
		_root.add_child(t)
		var yaw := _rng.randf() * TAU
		t.rotation.y = yaw
		_prop("tree_oak_big", Vector3.ZERO, 3.4, 0.0, false, t)
		# Trunk collision as two bulks left and right of a walk-through gap (x).
		_solid_cyl(t, 0.9 * 3.4 * 0.5, 10.0, Vector3(-1.96, 0, 0))
		_solid_cyl(t, 0.9 * 3.4 * 0.5, 10.0, Vector3(1.96, 0, 0))
		# Root arch: a half torus of bark you can walk under, plus mossy roots.
		var tor := TorusMesh.new()
		tor.inner_radius = 1.7
		tor.outer_radius = 2.3
		tor.rings = 10
		tor.ring_segments = 6
		var arch := _mesh(t, tor, Color("6d5338"), Vector3(0, 0.1, 3.1), "wood", Vector3(PI / 2, 0, 0))
		arch.scale = Vector3(1.0, 1.0, 1.0)
		arch.name = "RootArch"
		var moss := _mesh(t, tor, Color("5d8a3a"), Vector3(0, 0.45, 3.1), "matte", Vector3(PI / 2, 0, 0))
		moss.scale = Vector3(1.02, 0.35, 1.02)
		# Owl perch: a short branch stub on a post (no animals).
		_cyl(t, 0.12, 0.16, 2.2, Color("6d5338"), Vector3(3.6, 1.1, 1.0), "wood", 6)
		_cyl(t, 0.07, 0.07, 1.0, Color("6d5338"), Vector3(3.9, 2.0, 1.0), "wood", 6).rotation.z = PI / 2
		_avoid.append([p, 9.0])
		_scatter_ring(p, ["fern", "mushroom_cluster", "mushroom_red", "fern"], 14, 4.0, 8.0)
	_blooms("Sunny Glade", [Color("f4f1e8"), Color("e8d44d"), Color("b78ad0")], 7, 7, 2.0)
	_blooms("Fern Hollow", [Color("f4f1e8"), Color("b78ad0")], 5, 6, 2.0)
	_path_blooms([Color("f4f1e8"), Color("e8d44d"), Color("b78ad0")], 7)


func _scatter_ring(c: Vector3, names: Array, n: int, rmin: float, rmax: float) -> void:
	for k in n:
		var a := _rng.randf() * TAU
		var p := c + Vector3(sin(a), 0, cos(a)) * _rng.randf_range(rmin, rmax)
		if _ok(p, 0.0, 0.6, false):
			_prop(names[k % names.size()], _g(p), _rng.randf_range(0.8, 1.3), _rng.randf() * TAU)


# --- Reedmarsh: willow and a thatched stilt hut -------------------------------

func _reedmarsh() -> void:
	var p: Variant = _site("Heron Pools", 8.0, 0.35, 1.3)
	if p == null:
		p = _site("Dry Meadow", 8.0, 0.35, 0.8)
	if p != null:
		var hut := Node3D.new()
		hut.name = "StiltHut"
		hut.position = p
		hut.scale = Vector3.ONE * 1.4  # big enough to read from the approach
		_root.add_child(hut)
		var toward := Vector3(-p.x, 0, -p.z).normalized()
		hut.rotation.y = atan2(toward.x, toward.z)
		var wood := Color("8a6a46")
		for sx in [-1.7, 1.7]:
			for sz in [-1.5, 1.5]:
				_cyl(hut, 0.16, 0.2, 2.6, wood, Vector3(sx, 0.5, sz), "wood", 6)
		_box(hut, Vector3(4.2, 0.25, 3.8), wood, Vector3(0, 1.9, 0), "wood")
		_box(hut, Vector3(3.4, 2.1, 3.0), Color("d9bf8e"), Vector3(0, 3.05, 0))
		var roof := _mesh(hut, _pyramid(3.3, 2.0), Color("c9a24e"), Vector3(0, 5.1, 0))
		roof.rotation.y = PI / 4.0
		roof.scale = Vector3(1.0, 1.0, 0.9)
		_box(hut, Vector3(0.7, 1.4, 0.1), Color("5a3f2a"), Vector3(0, 2.7, 1.52))
		# Jetty out front, three sections of the prop, no collision (walkable via the ground).
		for k in 3:
			_prop("jetty_section", Vector3(0, 1.7, 4.4 + k * 3.6), 1.0, 0.0, false, hut)
		_solid_box(hut, Vector3(4.2, 3.2, 3.8), Vector3(0, 0.3, 0))
		_cyl(hut, 0.06, 0.06, 3.5, Color("6d4a30"), Vector3(1.4, 7.0, -1.0), "wood", 5)
		_box(hut, Vector3(1.4, 0.8, 0.05), Color("e2553d"), Vector3(2.1, 8.3, -1.0))
		_avoid.append([p, 10.0])
		_prop("willow", _g(p + Vector3(-toward.z, 0, toward.x) * 8.0), 1.7, 0.0, true)
	_blooms("Dry Meadow", [Color("f4f1e8"), Color("e8d44d"), Color("c66a9a")], 6, 6)
	_path_blooms([Color("f4f1e8"), Color("e8d44d")], 5)
	# Flowering lily pads: pink blooms on the pools.
	var pools: Variant = _terrain.get("pools")
	if pools is Array:
		var pts: Array = []
		for pl in pools:
			for k in 5:
				var a := _rng.randf() * TAU
				var q: Vector3 = pl.center + Vector3(sin(a), 0, cos(a)) * float(pl.r) * _rng.randf_range(0.1, 0.6)
				q.y = float(pl.level) - 0.15
				pts.append(q)
		_scatter_blooms(pts, [Color("f4a6c3"), Color("f6f0e0")], 1, 0.1, 0.13, 0.1)


# --- Coral Isles: flowered rock arch, hibiscus --------------------------------

func _coral() -> void:
	var p: Variant = _site("Lookout Rocks", 14.0, 0.6, 1.0)
	if p == null:
		p = _site("Palm Grove", 14.0, 0.5, 0.8)
	if p != null:
		# Seen through from the landing and the approach (the plane is across the line of sight).
		var to_land := Vector3(LANDING.x - p.x, 0, LANDING.z - p.z).normalized()
		var yaw := atan2(to_land.x, to_land.z)
		_flower_arch(p, yaw)
		_avoid.append([p, 12.0])
	# Hibiscus bushes by the beach: red blooms on bush props.
	if _areas.has("Turtle Beach"):
		var ar: Dictionary = _areas["Turtle Beach"]
		for k in 5:
			var a := _rng.randf() * TAU
			var q: Vector3 = ar.center + Vector3(sin(a), 0, cos(a)) * float(ar.radius) * _rng.randf_range(0.3, 0.9)
			if _ok(q, 0.0, 0.5, false):
				_prop("bush_b", _g(q), 0.9, _rng.randf() * TAU)
				_scatter_blooms([_g(q) + Vector3(0, 0.5, 0)], [Color("e8344f"), Color("f4a23b")], 5, 0.6, 0.15, 0.15)
	_blooms("Palm Grove", [Color("e8344f"), Color("f4b942"), Color("f28fb1")], 8, 6, 2.0)
	_path_blooms([Color("e8344f"), Color("f4b942"), Color("f28fb1")], 7)


## A big natural rock arch (code-built: the prop is a small block), pale coral
## stone with moss and a crown of flowers, tall enough to read from the ship.
const ARCH_R := 10.0       # radius of the arch's middle line
const ARCH_THICK := 3.9
const ARCH_DEPTH := 5.2
const ARCH_LEG := 2.4


func _flower_arch(p: Vector3, yaw: float) -> void:
	var t := Node3D.new()
	t.name = "FlowerArch"
	t.position = Vector3(p.x, p.y - 0.5, p.z)
	t.rotation.y = yaw
	_root.add_child(t)
	var tones := [Color("f2a672"), Color("e8955f"), Color("f7bd8a"), Color("e08a5a")]
	var n := 18
	var seg := PI * ARCH_R / n * 1.2
	for k in n + 1:
		var ph := PI * k / n
		var pos := Vector3(ARCH_R * cos(ph), ARCH_LEG + ARCH_R * sin(ph) * 1.05, 0)
		var th := ARCH_THICK * (1.0 + 0.12 * sin(k * 2.3))
		var b := _box(t, Vector3(th, seg, ARCH_DEPTH * (1.0 + 0.08 * sin(k * 1.7 + 1.0))), tones[k % tones.size()], pos)
		b.rotation.z = ph
	for sx in [-1.0, 1.0]:  # legs down to the sand
		var leg := _box(t, Vector3(ARCH_THICK * 1.15, ARCH_LEG + 2.0, ARCH_DEPTH * 1.1), tones[1 if sx < 0 else 2], Vector3(sx * ARCH_R, (ARCH_LEG - 2.0) * 0.5, 0))
		leg.rotation.y = 0.05 * sx
		_solid_box(t, Vector3(ARCH_THICK * 1.15, ARCH_LEG + 3.0, ARCH_DEPTH * 1.1), Vector3(sx * ARCH_R, -2.5, 0))
	# Moss on the crown and flowers over the shoulders.
	var green := Color("5fae4a")
	for k in range(2, n - 1, 1):
		var ph := PI * k / n
		var top := Vector3(ARCH_R * cos(ph), ARCH_LEG + ARCH_R * sin(ph) * 1.05, 0) + Vector3(cos(ph), sin(ph), 0) * ARCH_THICK * 0.5
		var sm := SphereMesh.new()
		sm.radius = 1.5
		sm.height = 1.5
		sm.radial_segments = 8
		sm.rings = 4
		_mesh(t, sm, green, top)
	var along := Vector3(cos(yaw), 0, -sin(yaw))
	var cols := [Color("f0476b"), Color("ffc233"), Color("ff8fb8"), Color("fff0d0")]
	var pts: Array = []
	for k in range(1, n):
		var ph := PI * k / n
		var top := Vector3(ARCH_R * cos(ph), ARCH_LEG + ARCH_R * sin(ph) * 1.05, 0) + Vector3(cos(ph), sin(ph), 0) * (ARCH_THICK * 0.5 + 0.9)
		pts.append(t.position + along * top.x + Vector3(0, top.y, 0))
	_scatter_blooms(pts, cols, 9, 1.2, 0.55, 0.0, true)
	# Rocks and a bright bloom bed at the feet.
	for sx in [-1.0, 1.0]:
		var foot: Vector3 = t.position + along * sx * (ARCH_R + 3.5)
		_prop("rock_medium_b", _g(foot), 1.5, _rng.randf() * TAU)
		_scatter_blooms([_g(foot + along * sx * 2.0)], cols, 10, 2.2, 0.4, 0.2)


# --- Dune Spur: market tents, red butte ---------------------------------------

func _dunes() -> void:
	var p: Variant = _site("Oasis", 8.0, 0.35, 1.5)
	if p == null:
		p = _site("Cactus Flats", 8.0, 0.35, 1.0)
	if p != null:
		var m := Node3D.new()
		m.name = "Market"
		m.position = p
		_root.add_child(m)
		var cols := [Color("c8452f"), Color("e7a02f"), Color("2f7f8f")]
		for k in 3:
			var a := TAU * k / 3.0 + 0.6
			var tp := Vector3(sin(a), 0, cos(a)) * 5.5
			var tent := _prop("tent", _g(p + tp) - p, 1.8, a + PI, true, m)
			_flag(m, _g(p + tp) - p + Vector3(0, 0, 0), cols[(k + 1) % 3])
			# Striped awning: alternating cloth bands over a pole frame beside the tent.
			var ap := Vector3(sin(a + 0.9), 0, cos(a + 0.9)) * 6.5
			_awning(m, _g(p + ap) - p, a, cols[k], Color("f4ecd8"))
		_prop("barrel_group", _g(p + Vector3(2.0, 0, 3.0)) - p, 1.0, 0.3, false, m)
		_prop("crate", _g(p + Vector3(-2.0, 0, -3.0)) - p, 1.0, 0.8, false, m)
		_avoid.append([p, 9.0])
	# A big red butte on the plateau, a landmark from the sea.
	var b: Variant = _site("Red Mesas", 10.0, 0.8, 0.8)
	if b != null:
		var bt := _prop("mesa_large", b, 2.7, _rng.randf() * TAU, true)
		if bt:
			bt.name = "Butte"
		_avoid.append([b, 9.0])
	_scatter_ring(p if p != null else Vector3.ZERO, ["dry_shrub", "cactus_pads", "flowers_b"], 8, 9.0, 16.0)
	_path_blooms([Color("e8a02f"), Color("d94f6a"), Color("f2f0e6")], 5)


## A tall pole with a bright pennant, to mark the market from far off.
func _flag(parent: Node, at: Vector3, col: Color) -> void:
	_cyl(parent, 0.08, 0.1, 9.0, Color("6d4a30"), at + Vector3(0, 4.5, 0), "wood", 5)
	var f := _box(parent, Vector3(2.4, 1.3, 0.06), col, at + Vector3(1.2, 8.3, 0))
	f.rotation.y = 0.2


func _awning(parent: Node, at: Vector3, yaw: float, a: Color, b: Color) -> void:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = yaw
	parent.add_child(n)
	for sx in [-1.8, 1.8]:
		_cyl(n, 0.07, 0.07, 2.4, Color("6d4a30"), Vector3(sx, 1.2, 0), "wood", 5)
	for k in 6:
		var band := _box(n, Vector3(0.6, 0.06, 2.0), a if k % 2 == 0 else b, Vector3(-1.5 + k * 0.6, 2.35 - k * 0.0, 0.0))
		band.rotation.x = 0.28
	_box(n, Vector3(3.2, 0.7, 1.0), Color("a8784a"), Vector3(0, 0.35, 0.3), "wood")


# --- Eagle Crags: eagle-head spire, alpine flowers -----------------------------

func _crags() -> void:
	var p: Variant = _site("Eagle Cliffs", 11.0, 1.0, 0.8)
	if p == null:
		p = _site("Alpine Meadow", 8.0, 0.8, 0.8)
	if p != null:
		var s := Node3D.new()
		s.name = "EagleSpire"
		s.position = p
		s.scale = Vector3.ONE * 1.35  # towers over the ridge from the ship
		_root.add_child(s)
		var out := Vector3(p.x, 0, p.z).normalized()
		s.rotation.y = atan2(out.x, out.z)
		var rock := Color("8c95a2")
		_cyl(s, 3.0, 4.2, 6.0, rock, Vector3(0, 3.0, 0), "rock", 9)
		_cyl(s, 2.0, 3.0, 8.0, Color("98a1ae"), Vector3(0, 10.0, 0), "rock", 8)
		_cyl(s, 1.6, 2.0, 4.0, rock, Vector3(0.3, 16.0, 0), "rock", 8)
		# The head: a crown block with a hooked beak facing out to sea.
		_box(s, Vector3(3.4, 2.6, 3.2), Color("a39a8d"), Vector3(0.4, 19.0, 0.2), "rock").rotation.z = 0.08
		var beak := _mesh(s, _pyramid(1.2, 3.0), Color("d9a441"), Vector3(0.4, 18.6, 2.9), "matte", Vector3(PI / 2 + 0.35, 0, 0))
		beak.scale = Vector3(1.0, 1.0, 1.3)
		_box(s, Vector3(0.5, 1.1, 0.5), Color("33291f"), Vector3(1.7, 19.6, 1.3), "matte")
		_solid_cyl(s, 3.6, 18.0, Vector3.ZERO)
		_avoid.append([p, 12.0])
		_prop("rock_snowy_a", _g(p + Vector3(7, 0, 5)), 1.4, 0.0)
		_zigzag(p)
	_blooms("Alpine Meadow", [Color("f4f1e8"), Color("b9a1e0"), Color("f2c24b"), Color("e8789a")], 12, 8, 2.2, 0.28)
	_path_blooms([Color("f4f1e8"), Color("b9a1e0"), Color("f2c24b")], 8)
	_blooms("Pine Woods", [Color("f4f1e8"), Color("b9a1e0")], 4, 6)


## A switchback trail up the slope to the spire: painted strips, edge stones,
## a few posts with rope. No collision, the ground is untouched.
func _zigzag(spire: Vector3) -> void:
	var d := Vector3(LANDING.x - spire.x, 0, LANDING.z - spire.z).normalized()
	var perp := Vector3(d.z, 0, -d.x)
	var base := spire
	var dist := 14.0
	for k in range(60, 14, -2):
		var q := spire + d * float(k)
		if not _terrain.is_water(q) and _terrain.ground_y(q) > 0.6 and float(_terrain.call("_land_d", q)) < -3.0 \
				and Vector2(q.x - LANDING.x, q.z - LANDING.z).length() > 20.0:
			base = q
			dist = float(k)
			break
	if dist < 24.0:
		return
	var legs := 7
	var pts: Array = []
	for i in legs + 1:
		var t := float(i) / legs
		var c := base.lerp(spire + d * 5.0, t)
		var lat := 0.0 if (i == 0 or i == legs) else (13.0 if i % 2 == 1 else -13.0) * (1.0 - 0.35 * t)
		var q := c + perp * lat
		q.y = _terrain.ground_y(q)
		pts.append(q)
	_strip(pts, 2.4, Color("dccaa0"), "SpireTrail", 0.15)
	# Edge stones and posts along the trail.
	var stones: Array = []
	var posts: Array = []
	var ropes: Array = []
	var prev := Vector3.ZERO
	var have_prev := false
	var walked := 0.0
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var steps := int(a.distance_to(b) / 2.4)
		var tg := (b - a).normalized()
		var nrm := Vector3(-tg.z, 0, tg.x)
		for k in steps:
			var q := a.lerp(b, float(k) / steps)
			for sgn in [-1.0, 1.0]:
				var sp: Vector3 = q + nrm * sgn * (1.5 + _rng.randf() * 0.4)
				sp.y = _terrain.ground_y(sp) + 0.1
				var z := _rng.randf_range(0.28, 0.5)
				stones.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(Vector3(z, z * 0.7, z)), sp))
			walked += 2.4
			if walked > 7.0:
				walked = 0.0
				var pp: Vector3 = q + nrm * 1.9
				pp.y = _terrain.ground_y(pp)
				posts.append(Transform3D(Basis(), pp + Vector3(0, 0.6, 0)))
				if have_prev and prev.distance_to(pp) < 9.0:
					var mid := (prev + pp) * 0.5 + Vector3(0, 1.0, 0)
					var dir := (pp - prev)
					var bas := Basis.looking_at(dir.normalized(), Vector3.UP) * Basis.from_scale(Vector3(1, 1, dir.length()))
					ropes.append(Transform3D(bas, mid))
				prev = pp
				have_prev = true
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 6
	sm.rings = 3
	_multi(sm, _mat(Color("8c95a2"), "matte"), stones, "TrailStones")
	var pm := CylinderMesh.new()
	pm.top_radius = 0.08
	pm.bottom_radius = 0.1
	pm.height = 1.6
	pm.radial_segments = 5
	pm.rings = 1
	_multi(pm, _mat(Color("6d4a30"), "wood"), posts, "TrailPosts")
	var rm := BoxMesh.new()
	rm.size = Vector3(0.06, 0.06, 1.0)
	_multi(rm, _mat(Color("c9b27c"), "matte"), ropes, "TrailRope")


# --- Cloudreach: waterfall, rope bridge to an islet, blossom trees -------------

func _cloudreach() -> void:
	var blossom := Color("f2a7c8")
	# Pink blossom trees on the meadows.
	for area in ["Cloud Meadow", "Bell Garden"]:
		for k in 3:
			var p: Variant = _site(area, 6.0, 0.4, 1.0)
			if p != null:
				_blossom_tree(p, _rng.randf_range(1.5, 2.1), blossom)
				_avoid.append([p, 5.0])
	# Waterfall off the windy edge.
	if _areas.has("Windy Edge"):
		var c: Vector3 = _areas["Windy Edge"].center
		var out := Vector3(c.x, 0, c.z).normalized()
		var edge: Vector3 = Vector3.ZERO
		var found := false
		for d in range(int(c.length()), int(c.length()) + 30):
			var q := out * float(d)
			if _terrain.ground_y(q) < -0.5 or bool(_terrain.call("_land_d", q) > -0.3):
				edge = q - out * 0.8
				found = true
				break
		if found and edge.distance_to(LANDING) > 20.0:
			var w := Node3D.new()
			w.name = "Waterfall"
			w.position = Vector3(edge.x, _terrain.ground_y(edge), edge.z)
			w.rotation.y = atan2(out.x, out.z)
			_root.add_child(w)
			var wm := StandardMaterial3D.new()
			wm.albedo_color = Color(0.78, 0.93, 1.0, 0.82)
			wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			var sheet := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(6.5, 36.0, 0.6)
			sheet.mesh = bm
			sheet.material_override = wm
			sheet.position = Vector3(0, -17.5, 0.6)
			sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			w.add_child(sheet)
			for k in 2:  # rock lips either side
				_prop("rock_medium_b", Vector3(-4.2 + k * 8.4, -0.3, 0.2), 1.3, k * 1.7, false, w)
			_cyl(w, 5.0, 5.0, 0.08, Color("f6fbff"), Vector3(0, -33.0, 2.2), "matte", 14)
	# Rope bridge from the island's far side to a small blossom islet.
	var from: Variant = _site("Sky Pool", 6.0, 0.4, 1.0)
	if from == null:
		from = _site("Cloud Meadow", 6.0, 0.4, 1.0)
	if from != null:
		var out := Vector3(from.x, 0, from.z).normalized()
		var edge := Vector3.ZERO
		for d in range(int(Vector2(from.x, from.z).length()), 90):
			var q := out * float(d)
			if _terrain.ground_y(q) < -0.5 or bool(_terrain.call("_land_d", q) > -0.3):
				edge = q - out * 1.0
				break
		if edge != Vector3.ZERO and edge.distance_to(LANDING) > 24.0:
			var y: float = _terrain.ground_y(edge)
			var span := 15.0
			var start := Vector3(edge.x, y, edge.z)
			var end := start + out * span
			var br := Node3D.new()
			br.name = "RopeBridge"
			_root.add_child(br)
			var planks := 22
			for k in planks:
				var t := float(k) / (planks - 1)
				var pp: Vector3 = start.lerp(end, t)
				pp.y = y - 0.15 - sin(t * PI) * 0.9
				var pl := _box(br, Vector3(1.5, 0.12, 0.55), Color("b08a5a"), pp, "wood")
				pl.rotation.y = atan2(out.x, out.z) + PI / 2
			var side := Vector3(out.z, 0, -out.x)
			for s in [-0.8, 0.8]:
				for k in 8:
					var t := float(k) / 7.0
					var pp: Vector3 = start.lerp(end, t) + side * s
					pp.y = y + 0.9 - sin(t * PI) * 0.9
					_cyl(br, 0.05, 0.05, 1.1, Color("c9b27c"), pp, "matte", 4)
			# A collider along the span so it can be walked.
			_solid_box(br, Vector3(1.5, 0.2, span), (start + end) * 0.5 + Vector3(0, -0.7, 0), atan2(out.x, out.z))
			# The islet.
			var islet := _prop("floating_rock", end + out * 3.0 + Vector3(0, -0.2, 0), 2.2, 0.0, true)
			if islet:
				islet.name = "Islet"
			_blossom_tree(end + out * 3.0 + Vector3(0, 0.8, 0), 1.0, blossom, true)
	_blooms("Cloud Meadow", [Color("b79be0"), Color("e0a5d8"), Color("f4f1e8")], 10, 7, 2.2)
	_blooms("Bell Garden", [Color("b79be0"), Color("9a7fd4")], 6, 7)
	_path_blooms([Color("b79be0"), Color("e0a5d8"), Color("f4f1e8")], 7)


func _blossom_tree(p: Vector3, s: float, col: Color, keep_y := false) -> void:
	var t := Node3D.new()
	t.name = "BlossomTree"
	t.position = p if keep_y else _g(p)
	t.scale = Vector3.ONE * s
	_root.add_child(t)
	_cyl(t, 0.2, 0.34, 2.6, Color("6b4d3a"), Vector3(0, 1.3, 0), "wood", 7)
	var fm := ArtKit.foliage(col, "tree")
	for o in [Vector3(0, 3.5, 0), Vector3(1.2, 3.0, 0.4), Vector3(-1.1, 3.1, -0.5), Vector3(0.2, 4.2, 0.3)]:
		var sm := SphereMesh.new()
		sm.radius = 1.3
		sm.height = 2.2
		sm.radial_segments = 8
		sm.rings = 4
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.material_override = fm
		mi.position = o
		t.add_child(mi)
	_solid_cyl(t, 0.35, 3.0, Vector3.ZERO)
