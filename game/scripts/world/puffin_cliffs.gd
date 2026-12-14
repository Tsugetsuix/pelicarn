class_name PuffinCliffs
extends "res://scripts/world/expedition_terrain.gd"
## Puffin Isle's tall sea cliffs (2026-12-14, Romke: "Yes, tall puffin cliffs").
##
## A horseshoe of high clifftop land wraps the old island round the north and
## west, so the home island reads like the concept art: green turf on top, sheer
## layered cliffs with ledges dropping into the sea, burrows in the turf, sea
## stacks offshore. The old island inside (beach disc, grassy hill, rock pools,
## Maren's camp, the hurt puffin's slope, the landing and the ship) is untouched:
## this land starts just outside the old beach (RIM) and only adds ground.
##
## Shape (island-local, angle a = atan2(x, z): 0 = the landing (+z), 90 = east):
## - the cliffs run from CLIFF_FROM round the north to CLIFF_TO and slope down
##   into the beach at both ends (the east stays open sea for the bathing puffins);
## - from the beach a steep rocky inner bank climbs to the clifftop; in the
##   SLOPE sector it is a walkable turf slope instead (the puffin colony, burrows);
## - the clifftop rolls gently and rises a little towards the edge;
## - the sea face steps down in LEDGES (narrow shelves) into the sea.
## One heightmapped mesh with matching trimesh collision (like IslandTerrain);
## the rock look comes from LookRock (Puffin Isle = "cliffs" palette).

## The old beach disc's radius; this land starts just outside it.
const RIM := 45.0
## Angle range of the cliffs (degrees, through north = 180).
const CLIFF_FROM := 128.0
const CLIFF_TO := -52.0
## Degrees over which each end slopes down to the beach.
const END_FADE := 26.0
## Clifftop height range (m) and the outer coast radius range (m).
const HEIGHT := [17.0, 25.0]
const COAST := [68.0, 94.0]
## The inner bank: how far (m) the rock climbs from the beach to the top.
const BANK := 9.0
## The walkable turf slopes: [centre angle, half width (degrees)]. The first is
## the puffin colony above the grassy hill, the second climbs from Maren's camp.
## SLOPE_LEN = how wide (m) they climb (gentle enough to walk: rise / SLOPE_LEN < tan 35°).
const SLOPES := [[166.0, 13.0], [-74.0, 9.0]]
const SLOPE_LEN := 36.0
## The clifftop is never higher than this (m) where a slope climbs to it.
const SLOPE_TOP := 17.0
## Sea face: [fraction of the top height where a ledge sits, ledge width (m)].
const LEDGES := [[0.72, 2.2], [0.46, 2.0], [0.22, 2.4]]
## Horizontal width (m) of each near-vertical step between ledges.
const STEP := 0.9
const CELL := 1.0
const EXTENT := 104.0
const SEA_FLOOR := -4.0
## Clifftop colours (sRGB): turf, dry turf, sand at the foot, cliff sides.
const TURF := "7aa955"
const TURF_DRY := "a3b06a"
const SAND := "e6d3a3"
const CLIFF := "8e8574"

var _n := 0
var _org := Vector2.ZERO
var _hf := PackedFloat32Array()
var _land := PackedByteArray()
var _gd := PackedFloat32Array()
var _gc := PackedColorArray()
var _noise := FastNoiseLite.new()
var _noise2 := FastNoiseLite.new()
var _built := false


func _ready() -> void:
	build_cliffs()


func build_cliffs() -> void:
	if _built:
		return
	_built = true
	rng.seed = hash("puffin_cliffs")
	_noise.seed = 4711
	_noise.frequency = 0.9
	_noise2.seed = 1213
	_noise2.frequency = 0.035
	_build_heights()
	_build_mesh()
	_dress()
	_flush()
	add_to_group("grass_field")


# --- Shape --------------------------------------------------------------------

## 0..1: how much of the cliff land is at this angle (0 outside the horseshoe).
func _weight(a_deg: float) -> float:
	# Distance in degrees inside the range CLIFF_FROM -> 180 -> CLIFF_TO.
	var span := fposmod(CLIFF_TO - CLIFF_FROM, 360.0)
	var into := fposmod(a_deg - CLIFF_FROM, 360.0)
	if into > span:
		return 0.0
	var edge := minf(into, span - into)
	return smoothstep(0.0, END_FADE, edge)


## 0..1: how much a walkable slope replaces the steep bank at this angle.
func slope_weight(a_deg: float) -> float:
	var w := 0.0
	for sl in SLOPES:
		var sd := absf(wrapf(a_deg - float(sl[0]), -180.0, 180.0))
		w = maxf(w, 1.0 - smoothstep(float(sl[1]), float(sl[1]) + 9.0, sd))
	return w


func _angle_noise(a: float, k: float) -> float:
	# Smooth noise round the island (sampled on a circle so it wraps).
	return _noise.get_noise_2d(cos(a) * k, sin(a) * k)


func _top_h(a: float) -> float:
	var n := _angle_noise(a, 1.6) * 0.5 + 0.5
	var north := 0.5 + 0.5 * cos(a - PI)  # highest towards the north
	return lerpf(HEIGHT[0], HEIGHT[1], clampf(n * 0.6 + north * 0.5, 0.0, 1.0))


func _coast_r(a: float) -> float:
	var n := _angle_noise(a + 2.0, 2.4) * 0.5 + 0.5
	# Headlands and bays: a slow swing plus a quicker ripple.
	var bays := 0.5 + 0.5 * sin(a * 5.0 + 1.3) * 0.7 + 0.5 * sin(a * 11.0 + 0.4) * 0.3
	return lerpf(COAST[0], COAST[1], clampf(n * 0.6 + bays * 0.55 - 0.08, 0.0, 1.0))


## Height of the land at an island-local point, and whether it is cliff land.
func _profile(x: float, z: float) -> Vector2:
	var r := Vector2(x, z).length()
	var a := atan2(x, z)
	var a_deg := rad_to_deg(a)
	var w := _weight(a_deg)
	if r < RIM + 0.6 or w <= 0.0:
		return Vector2(TOP - 0.06 if r < RIM + 0.6 else SEA_FLOOR, 0.0)
	var top := lerpf(TOP + 0.4, _top_h(a), w)
	var coast := lerpf(RIM + 2.0, _coast_r(a), w)
	var bank := BANK + _noise2.get_noise_2d(x * 2.0, z * 2.0) * 2.0
	# The walkable slope: a wide gentle climb in one sector.
	var slope_w := slope_weight(a_deg)
	bank = lerpf(bank, SLOPE_LEN, slope_w)
	var b0 := RIM + 1.6
	top = lerpf(top, minf(top, SLOPE_TOP), slope_w)
	# The clifftop above a slope runs on a while before the sea face.
	coast = lerpf(coast, maxf(coast, b0 + bank + 9.0), slope_w)
	var h: float
	if r < b0:
		h = TOP
	elif r < b0 + bank:
		var t := (r - b0) / bank
		# Steep bank: a little shelf part way up; the slope is a smooth climb.
		var steep := smoothstep(0.0, 0.18, t) * 0.42 + smoothstep(0.48, 0.72, t) * 0.58
		var smooth := smoothstep(0.0, 1.0, t) * 0.35 + t * 0.65
		h = lerpf(TOP, top, lerpf(steep, smooth, slope_w))
	elif r < coast:
		# Clifftop: rolling turf, rising a little towards the edge.
		var t2 := (r - b0 - bank) / maxf(coast - b0 - bank, 1.0)
		h = top + _noise2.get_noise_2d(x, z) * 1.4 * w + smoothstep(0.4, 1.0, t2) * 1.2 * w
	else:
		h = _sea_face(r - coast, top, a)
	return Vector2(h, w)


## Stepped sea face: near-vertical walls between narrow ledges, into the sea.
func _sea_face(d: float, top: float, a: float) -> float:
	var x := 0.0
	var prev := top
	var li := 0
	for l in LEDGES:
		# Each ledge wanders up and down along the coast.
		var lh: float = maxf(top * (float(l[0]) + _angle_noise(a * 1.0 + li * 3.1, 3.2) * 0.09), 1.2)
		li += 1
		if d < x + STEP:
			return lerpf(prev, lh, smoothstep(0.0, 1.0, (d - x) / STEP))
		x += STEP
		if d < x + float(l[1]):
			# The ledge leans out a touch so rain runs off.
			return lh - (d - x) * 0.12
		x += float(l[1])
		prev = lh - float(l[1]) * 0.12
	if d < x + STEP * 1.6:
		return lerpf(prev, SEA_FLOOR, smoothstep(0.0, 1.0, (d - x) / (STEP * 1.6)))
	return SEA_FLOOR


func _build_heights() -> void:
	_n = int(EXTENT * 2.0 / CELL) + 1
	_org = Vector2(-EXTENT, -EXTENT)
	_hf.resize(_n * _n)
	_land.resize(_n * _n)
	for j in _n:
		for i in _n:
			var x := _org.x + i * CELL
			var z := _org.y + j * CELL
			var p := _profile(x, z)
			_hf[j * _n + i] = p.x
			_land[j * _n + i] = 1 if p.y > 0.0 and Vector2(x, z).length() > RIM - 1.0 else 0


## Ground height at a local point (bilinear over the grid; sea floor outside).
func _height_at(p: Vector3) -> float:
	var fx := (p.x - _org.x) / CELL
	var fz := (p.z - _org.y) / CELL
	if fx < 0.0 or fz < 0.0 or fx >= _n - 1 or fz >= _n - 1:
		return SEA_FLOOR
	var i := int(fx)
	var j := int(fz)
	fx -= i
	fz -= j
	var h00 := _hf[j * _n + i]
	var h10 := _hf[j * _n + i + 1]
	var h01 := _hf[(j + 1) * _n + i]
	var h11 := _hf[(j + 1) * _n + i + 1]
	# Same triangles as the mesh (diagonal 00-11), so it matches the collision.
	if fx >= fz:
		return h00 + fx * (h10 - h00) + fz * (h11 - h10)
	return h00 + fz * (h01 - h00) + fx * (h11 - h01)


func _slope_at(x: float, z: float) -> float:
	var s := 0.7
	var dx := _height_at(Vector3(x + s, 0, z)) - _height_at(Vector3(x - s, 0, z))
	var dz := _height_at(Vector3(x, 0, z + s)) - _height_at(Vector3(x, 0, z - s))
	return Vector2(dx, dz).length() / (2.0 * s)


## True on the clifftop turf (high, fairly flat, cliff land).
func is_top(local: Vector3) -> bool:
	return _height_at(local) > 8.0 and _slope_at(local.x, local.z) < 0.5


## Island-local clifftop point near `around` (for ambient puffins), or null.
func top_point(around: Vector3, radius: float, rand: RandomNumberGenerator) -> Variant:
	for i in 30:
		var a := rand.randf() * TAU
		var p := around + Vector3(sin(a), 0, cos(a)) * sqrt(rand.randf()) * radius
		if is_top(p):
			return Vector3(p.x, _height_at(p), p.z)
	return null


## Island-local point on one of the sea-face ledges (for ambient puffins), or null.
func ledge_point(rand: RandomNumberGenerator) -> Variant:
	for i in 20:
		var a := _rand_angle_with(rand)
		if slope_weight(rad_to_deg(a)) > 0.01 or _weight(rad_to_deg(a)) < 0.99:
			continue
		var k := rand.randi() % LEDGES.size()
		var d := 0.0
		for li in k:
			d += STEP + float(LEDGES[li][1])
		d += STEP + float(LEDGES[k][1]) * rand.randf_range(0.3, 0.7)
		var r := _coast_r(a) + d
		var p := Vector3(sin(a) * r, 0, cos(a) * r)
		var h := _height_at(p)
		if h > 2.5 and _slope_at(p.x, p.z) < 0.45:
			return Vector3(p.x, h, p.z)
	return null


func _rand_angle_with(rand: RandomNumberGenerator) -> float:
	var span := fposmod(CLIFF_TO - CLIFF_FROM, 360.0)
	return deg_to_rad(CLIFF_FROM + rand.randf_range(span * 0.1, span * 0.9))


# --- Mesh ---------------------------------------------------------------------

func _build_mesh() -> void:
	var turf := Color(TURF)
	var dry := Color(TURF_DRY)
	var sand := Color(SAND)
	var thrift := Color("c98aa0")
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize(_n * _n)
	norms.resize(_n * _n)
	cols.resize(_n * _n)
	_gd.resize(_n * _n)
	_gc.resize(_n * _n)
	for j in _n:
		for i in _n:
			var idx := j * _n + i
			var x := _org.x + i * CELL
			var z := _org.y + j * CELL
			var h := _hf[idx]
			verts[idx] = Vector3(x, h, z)
			var hl := _hf[j * _n + maxi(i - 1, 0)]
			var hr := _hf[j * _n + mini(i + 1, _n - 1)]
			var hd := _hf[maxi(j - 1, 0) * _n + i]
			var hu := _hf[mini(j + 1, _n - 1) * _n + i]
			var nrm := Vector3(-(hr - hl) / (2.0 * CELL), 1.0, -(hu - hd) / (2.0 * CELL)).normalized()
			norms[idx] = nrm
			var n0 := _noise2.get_noise_2d(x * 1.7 + 50.0, z * 1.7)
			var n1 := _noise.get_noise_2d(x * 0.3, z * 0.3)
			var col := turf.lerp(dry, smoothstep(0.0, 0.6, n0) * 0.6)
			col = col.lightened(0.05 * n1) if n1 > 0.0 else col.darkened(-0.06 * n1)
			# Sand at the foot, pink thrift in drifts along the clifftop edge.
			col = col.lerp(sand, 1.0 - smoothstep(1.9, 3.2, h))
			var r := Vector2(x, z).length()
			var edge := smoothstep(-6.0, -1.0, r - _coast_r(atan2(x, z)))
			if h > 8.0:
				col = col.lerp(thrift, edge * smoothstep(0.1, 0.5, n1) * 0.35)
			cols[idx] = col.srgb_to_linear()
			# Grass on the turf (not the sand, not the rock faces).
			_gd[idx] = 0.0
			_gc[idx] = Color(0, 0, 0, 0)
			if _land[idx] == 1 and h > 2.6 and nrm.y > 0.8:
				_gd[idx] = smoothstep(0.8, 0.92, nrm.y) * (0.9 - edge * 0.4)
				var l := col.srgb_to_linear()
				_gc[idx] = Color(l.r, l.g, l.b, clampf(0.15 + smoothstep(0.1, 0.6, n0) * 0.3, 0.0, 0.5))
	var idxs := PackedInt32Array()
	var faces := PackedVector3Array()
	for j in _n - 1:
		for i in _n - 1:
			var i00 := j * _n + i
			var i10 := i00 + 1
			var i01 := i00 + _n
			var i11 := i01 + 1
			if _land[i00] + _land[i10] + _land[i01] + _land[i11] == 0:
				continue
			for t in [i00, i10, i11, i00, i11, i01]:
				idxs.append(t)
				faces.append(verts[t])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idxs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := ArtKit.material_unique(Color.WHITE, "grass") as ShaderMaterial
	mat.set_shader_parameter("use_vertex_color", 1.0)
	mat.set_shader_parameter("side_color", Color(CLIFF))
	mat.set_shader_parameter("top_threshold", 0.62)
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = mesh
	add_child(mi)
	var body := StaticBody3D.new()
	body.name = "GroundBody"
	body.set_meta("surface", "grass")
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


# --- Dressing -----------------------------------------------------------------

func _dress() -> void:
	# The puffin colony: burrows dug into the turf at the top of the slope and
	# along the clifftop edge, with thrift and tussocks round them.
	var slope_a := deg_to_rad(float(SLOPES[0][0]))
	for k in 26:
		var a := slope_a + rng.randf_range(-1.0, 1.0) * deg_to_rad(float(SLOPES[0][1]) + 4.0)
		var r := rng.randf_range(RIM + 1.6 + SLOPE_LEN * 0.55, _coast_r(a) - 2.0)
		var p := Vector3(sin(a) * r, 0, cos(a) * r)
		if _slope_at(p.x, p.z) < 0.75:
			_place("clue_burrow", p, rng.randf_range(0.8, 1.05), atan2(p.x, p.z) + PI + rng.randf_range(-0.5, 0.5), [])
	for k in 40:
		var a := _rand_cliff_angle()
		var r := _coast_r(a) - rng.randf_range(1.5, 5.0)
		var p := Vector3(sin(a) * r, 0, cos(a) * r)
		if is_top(p):
			_place("clue_burrow", p, rng.randf_range(0.75, 1.0), a + PI + rng.randf_range(-0.6, 0.6), [])
	# Turf dressing on top: thrift, tufts, a few flowers and stones.
	for k in 520:
		var a := _rand_cliff_angle()
		var r := rng.randf_range(RIM + BANK, _coast_r(a) - 0.6)
		var p := Vector3(sin(a) * r, 0, cos(a) * r)
		if not is_top(p):
			continue
		var edge := r > _coast_r(a) - 7.0
		var pick := rng.randf()
		if edge and pick < 0.45:
			_place("sea_thrift", p, rng.randf_range(0.8, 1.3))
		elif pick < 0.75:
			_place(["grass_tuft_a", "grass_tuft_b"][rng.randi() % 2], p, rng.randf_range(0.9, 1.4))
		elif pick < 0.9:
			_place("flowers_a", p, rng.randf_range(0.8, 1.1))
		else:
			_place(["rock_small_a", "rock_small_b"][rng.randi() % 2], p, rng.randf_range(0.7, 1.2))
	# Boulders and the odd nesting rock up top (with collision).
	for k in 14:
		var a := _rand_cliff_angle()
		var r := rng.randf_range(RIM + BANK + 3.0, _coast_r(a) - 4.0)
		var p := Vector3(sin(a) * r, 0, cos(a) * r)
		if is_top(p):
			_place(["rock_large_a", "rock_medium_a", "rock_medium_b", "nesting_rock"][k % 4], p - Vector3(0, 0.25, 0) + Vector3(0, _height_at(p), 0),
					rng.randf_range(0.8, 1.3))
	# Tumbled rocks at the foot of the inner bank, on the beach.
	for k in 22:
		var a := _rand_cliff_angle()
		var r := RIM + rng.randf_range(1.0, 2.2)
		var p := Vector3(sin(a) * r, 0, cos(a) * r)
		if _height_at(p) < 2.2:
			_place(["rock_medium_a", "rock_small_a", "rock_medium_b"][k % 3], p, rng.randf_range(0.6, 1.0))
	# Sea stacks standing off the cliffs, and rocks awash at the foot.
	for k in 6:
		var a := _rand_cliff_angle(0.15)
		var r := _coast_r(a) + rng.randf_range(14.0, 30.0)
		var p := Vector3(sin(a) * r, SEA_FLOOR + 0.5, cos(a) * r)
		var s := rng.randf_range(1.3, 2.1)
		_place("sea_stack", p, Vector3(s, s * rng.randf_range(1.1, 1.6), s))
	for k in 30:
		var a := _rand_cliff_angle(0.1)
		var r := _coast_r(a) + rng.randf_range(9.5, 13.0)
		_place(["rock_large_a", "rock_large_b", "rock_medium_a"][k % 3], Vector3(sin(a) * r, SEA_FLOOR + 3.4, cos(a) * r),
				rng.randf_range(1.0, 1.8))


## A random angle well inside the cliff range (margin: fraction of the range kept clear at each end).
func _rand_cliff_angle(margin := 0.08) -> float:
	var span := fposmod(CLIFF_TO - CLIFF_FROM, 360.0)
	var d := rng.randf_range(span * margin, span * (1.0 - margin))
	return deg_to_rad(CLIFF_FROM + d)


# --- Grass (LookGrass) ---------------------------------------------------------

func grass_rect() -> Rect2:
	var a := global_transform * Vector3(_org.x, 0, _org.y)
	var b := global_transform * Vector3(_org.x + (_n - 1) * CELL, 0, _org.y + (_n - 1) * CELL)
	return Rect2(Vector2(minf(a.x, b.x), minf(a.z, b.z)), (Vector2(b.x, b.z) - Vector2(a.x, a.z)).abs())


func grass_level() -> float:
	return global_position.y + HEIGHT[1] + 3.0


func grass_grid(origin: Vector2, step: float, n: int) -> Dictionary:
	if _gd.is_empty():
		return {}
	var inv := global_transform.affine_inverse()
	var gy := global_position.y
	var hs := PackedFloat32Array()
	var ds := PackedFloat32Array()
	var cs := PackedColorArray()
	hs.resize(n * n)
	ds.resize(n * n)
	cs.resize(n * n)
	var any := false
	for j in n:
		for i in n:
			var idx := j * n + i
			var l := inv * Vector3(origin.x + i * step, 0.0, origin.y + j * step)
			hs[idx] = gy + _height_at(l)
			ds[idx] = 0.0
			cs[idx] = Color(0, 0, 0, 0)
			var fx := (l.x - _org.x) / CELL
			var fz := (l.z - _org.y) / CELL
			if fx < 0.0 or fz < 0.0 or fx >= _n - 1 or fz >= _n - 1:
				continue
			var g00 := int(fz) * _n + int(fx)
			var dv := minf(minf(_gd[g00], _gd[g00 + 1]), minf(_gd[g00 + _n], _gd[g00 + _n + 1]))
			if dv <= 0.01:
				continue
			ds[idx] = dv
			cs[idx] = _gc[g00]
			any = true
	if not any:
		return {}
	return {"h": hs, "d": ds, "c": cs}
