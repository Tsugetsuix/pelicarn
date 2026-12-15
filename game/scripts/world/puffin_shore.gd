class_name PuffinShore
extends "res://scripts/world/expedition_terrain.gd"
## Puffin Isle's home ground, dressed like the v1 concept pictures (art push 2,
## 2026-12-14, Romke's "in between" look: islands, props and colours move toward
## the pictures, animals keep their own faces).
##
## The old island inside the cliffs was a flat sand disc. This node paints it
## over (looks only, the old disc and hill keep their collision):
## - one vertex-coloured ground mesh at exactly the old heights (the disc top at
##   y 1.5 and the grassy hill's bump): green meadow over most of it, a sandy
##   beach crescent at the landing (BEACH_*), wet sand at the waterline;
## - a skirt round the disc edge that shelves into the sea (gently on the beach,
##   so a swimmer can walk out; steeply elsewhere, hidden by boulders), with its
##   own collision outside the old disc only;
## - a winding dirt path (PATH) from the ship's ramp up to the puffin colony
##   (PuffinCliffs paints its slope part with `path_amount`);
## - rounded lichen boulders along the shore and round the rock pools, rock pools
##   on the east beach (POOLS), turf burrow mounds (`burrow_mesh`, also used by
##   PuffinCliffs), Maren's hut with its red roof (HUT), a few round trees and
##   pink thrift; LookGrass grass on the meadow (sparser than before: Astra's
##   round 5 review found the old meadow too busy).
## Gameplay spots (landing, clues, spawner spots, Maren, the hurt puffin) are
## kept clear (CLEAR). All numbers are art guesses.

## The old disc's radius and its grassy hill (CSG sphere r 20, y scale 0.2, at (10, -1, -10)).
const RIM := 45.0
const HILL_C := Vector3(10, -1, -10)
const HILL_R := 20.0
const HILL_SY := 0.2
## Ground grid (m) and how far it reaches (the skirt ends inside this).
const CELL := 0.75
const EXTENT := 62.0
## The beach: centre angle and half width (degrees, 0 = the landing at +z,
## 90 = east), and the radius where sand starts (plus a wobble).
const BEACH_ANGLE := 4.0
const BEACH_HALF := 74.0
const BEACH_IN := 31.0
## Skirt: metres from the rim to the sea floor on the beach and elsewhere.
const SKIRT_BEACH := 8.0
const SKIRT_ROCK := 3.5
const FLOOR := -2.6
## The path's centre line (island-local x, z), from the ramp foot to the clifftop
## above the colony slope, and its half width (m).
const PATH := [Vector2(0, 46), Vector2(-2.5, 39), Vector2(-8, 32), Vector2(-11, 25), Vector2(-8, 17),
	Vector2(-1, 11), Vector2(2.5, 5), Vector2(-1, -1), Vector2(-6, -7), Vector2(-5, -15), Vector2(0, -22),
	Vector2(5, -30), Vector2(8, -38), Vector2(11, -47), Vector2(13, -56), Vector2(16, -65), Vector2(18.5, -74),
	Vector2(21, -84), Vector2(19, -92)]
const PATH_HALF := 1.25
## Rock pools on the east beach: [centre x, z, radius].
const POOLS := [[30.0, 20.0, 2.6], [19.5, 35.5, 2.2], [35.5, 9.0, 1.9]]
## Maren's hut: position (island-local, on the ground) and the way its door faces (degrees).
const HUT := Vector3(-27.0, 1.5, 12.0)
const HUT_YAW := 55.0
## Spots that must stay walkable and visible: [x, z, radius]. The landing,
## Maren's camp, the clues, the spawner spots, the hurt puffin, the gather spot.
const CLEAR := [[0.0, 40.0, 5.0], [-22.0, 30.0, 3.0], [-25.5, 30.5, 2.5], [7.2, -15.2, 3.0], [10.0, -10.0, 3.0],
	[14.0, -9.0, 3.0], [25.0, 28.0, 3.0], [-30.0, -15.0, 3.0], [-10.0, 33.0, 3.0], [38.0, -18.0, 3.0]]
## Colours (sRGB).
const TURF := "74ad45"
const TURF_DRY := "a7b45c"
const TURF_DEEP := "5f9a3a"
const SAND := "ecd6a2"
const SAND_WET := "c8b083"
const DIRT := "c49a63"
const POOL_BED := "d9cfa6"
const STONE := "a8a39a"
const LICHEN := "c9b24c"
## Burrow mound look (round 6 "giant lumps of modelling clay"): height of the hummock
## (was 0.85 m), how lumpy its outline and top are (0..1), and the tones it is
## speckled with: straw, moss and bare earth (shares of each, 0..1).
const BURROW_HEIGHT := 0.6
const BURROW_LUMPY := 0.5
const BURROW_STRAW := "b4ab6c"
const BURROW_MOSS := "6c7f45"
const BURROW_TONES := 0.45

static var _burrow: ArrayMesh
static var _boulders: Array[ArrayMesh] = []

var _n := 0
var _org := Vector2.ZERO
var _hf := PackedFloat32Array()
var _cover := PackedByteArray()
var _gd := PackedFloat32Array()
var _gc := PackedColorArray()
var _cn := FastNoiseLite.new()
var _cliffs: Node3D
var _boulder_xf: Array = [[], [], []]
var _burrow_xf: Array = []
var _built := false


func _ready() -> void:
	build_shore()


func build_shore() -> void:
	if _built:
		return
	_built = true
	rng.seed = hash("puffin_shore")
	_cn.seed = 9091
	_cn.frequency = 0.06
	_cliffs = get_parent().get_node_or_null("PuffinCliffs") as Node3D
	_build_heights()
	_build_mesh()
	_dress()
	_flush()
	_flush_own()
	add_to_group("grass_field")


# --- Shape (static so PuffinCliffs can share the path and beach) --------------

## 0..1: how much of the beach is here (island-local).
static func sand_amount(x: float, z: float) -> float:
	var a := rad_to_deg(atan2(x, z))
	var d := absf(wrapf(a - BEACH_ANGLE, -180.0, 180.0))
	var sector := 1.0 - smoothstep(BEACH_HALF - 14.0, BEACH_HALF + 6.0, d)
	var r := Vector2(x, z).length()
	var wob := sin(atan2(x, z) * 5.0 + 0.7) * 2.2 + sin(atan2(x, z) * 11.0) * 1.0
	return sector * smoothstep(BEACH_IN + wob - 2.5, BEACH_IN + wob + 2.5, r)


## 0..1: how much of the dirt path is here (1 on its centre line).
static func path_amount(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := 1e9
	for i in PATH.size() - 1:
		var a: Vector2 = PATH[i]
		var b: Vector2 = PATH[i + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * t))
	# The path is a little wider and softer at the beach end.
	var half := PATH_HALF + (0.6 if z > 30.0 else 0.0)
	return 1.0 - smoothstep(half - 0.5, half + 0.6, best)


## Height of the old disc and hill (what the collision already is), before the skirt.
static func disc_height(x: float, z: float) -> float:
	var d2 := (x - HILL_C.x) * (x - HILL_C.x) + (z - HILL_C.z) * (z - HILL_C.z)
	var h := TOP
	if d2 < HILL_R * HILL_R:
		h = maxf(h, HILL_C.y + HILL_SY * sqrt(HILL_R * HILL_R - d2))
	return h


func _on_cliff_land(x: float, z: float) -> bool:
	# PuffinCliffs' own mesh covers r > its RIM - 1 inside the horseshoe.
	if _cliffs == null or not _cliffs.has_method("_weight"):
		return false
	return float(_cliffs.call("_weight", rad_to_deg(atan2(x, z)))) > 0.02


func _shore_height(x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	if r <= RIM:
		return disc_height(x, z)
	if _on_cliff_land(x, z):
		return TOP - 0.03  # under the cliffs' own ground, which starts a little out
	var beach := sand_amount(x, z)
	var len := lerpf(SKIRT_ROCK, SKIRT_BEACH, smoothstep(0.2, 0.8, beach))
	var t := clampf((r - RIM) / len, 0.0, 1.0)
	# The beach shelves in a gentle curve, the rest drops quickly.
	var k := lerpf(smoothstep(0.0, 1.0, t), pow(t, 0.8), beach)
	return lerpf(TOP, FLOOR, k)


func _build_heights() -> void:
	_n = int(EXTENT * 2.0 / CELL) + 1
	_org = Vector2(-EXTENT, -EXTENT)
	_hf.resize(_n * _n)
	_cover.resize(_n * _n)
	for j in _n:
		for i in _n:
			var x := _org.x + i * CELL
			var z := _org.y + j * CELL
			var r := Vector2(x, z).length()
			var idx := j * _n + i
			_hf[idx] = _shore_height(x, z)
			var reach := RIM + (SKIRT_BEACH if sand_amount(x, z) > 0.2 else SKIRT_ROCK) + 1.5
			if _on_cliff_land(x, z):
				reach = RIM + 1.4  # meets the cliffs' ground (it starts at their RIM + 0.6)
			var cov := r < reach
			_cover[idx] = 1 if cov else 0


func _height_at(p: Vector3) -> float:
	var fx := (p.x - _org.x) / CELL
	var fz := (p.z - _org.y) / CELL
	if fx < 0.0 or fz < 0.0 or fx >= _n - 1 or fz >= _n - 1:
		return FLOOR
	var i := int(fx)
	var j := int(fz)
	fx -= i
	fz -= j
	var h00 := _hf[j * _n + i]
	var h10 := _hf[j * _n + i + 1]
	var h01 := _hf[(j + 1) * _n + i]
	var h11 := _hf[(j + 1) * _n + i + 1]
	if fx >= fz:
		return h00 + fx * (h10 - h00) + fz * (h11 - h10)
	return h00 + fz * (h01 - h00) + fx * (h11 - h01)


## Ground height at an island-local point, on this mesh or the cliffs.
func ground_y(x: float, z: float) -> float:
	if Vector2(x, z).length() > RIM + 0.6 and _on_cliff_land(x, z) and _cliffs.has_method("_height_at"):
		return float(_cliffs.call("_height_at", Vector3(x, 0, z)))
	return _height_at(Vector3(x, 0, z))


# --- Ground mesh ----------------------------------------------------------------

func _pool_amount(x: float, z: float) -> float:
	var best := 0.0
	for pl in POOLS:
		var d := Vector2(x - float(pl[0]), z - float(pl[1])).length()
		best = maxf(best, 1.0 - smoothstep(float(pl[2]) - 0.3, float(pl[2]) + 1.6, d))
	return best


func _build_mesh() -> void:
	var turf := Color(TURF)
	var dry := Color(TURF_DRY)
	var deep := Color(TURF_DEEP)
	var sand := Color(SAND)
	var wet := Color(SAND_WET)
	var dirt := Color(DIRT)
	var bed := Color(POOL_BED)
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
			norms[idx] = Vector3(-(hr - hl) / (2.0 * CELL), 1.0, -(hu - hd) / (2.0 * CELL)).normalized()
			var n0 := _cn.get_noise_2d(x, z)
			var n1 := _cn.get_noise_2d(x * 3.1 + 40.0, z * 3.1)
			# Meadow: lush turf with drier and deeper drifts.
			var col := turf.lerp(dry, smoothstep(0.05, 0.55, n0) * 0.55)
			col = col.lerp(deep, smoothstep(0.1, 0.6, -n0) * 0.45)
			col = col.lightened(0.04 * n1) if n1 > 0.0 else col.darkened(-0.05 * n1)
			var r := Vector2(x, z).length()
			var s := sand_amount(x, z)
			# Off the beach, a thin sandy lip where the turf meets the rocks.
			if not _on_cliff_land(x, z):
				s = maxf(s, smoothstep(RIM - 1.4, RIM + 0.3, r) * 0.85)
			var sc := sand.lerp(sand.darkened(0.06), smoothstep(0.0, 0.6, n1))
			col = col.lerp(sc, s)
			# Wet sand towards the waterline, sand under the sea.
			col = col.lerp(wet, smoothstep(0.9, 0.1, h) * s)
			var pa := path_amount(x, z) * (1.0 - smoothstep(0.6, 1.0, s) * 0.7)
			col = col.lerp(dirt.lerp(sand, s * 0.6), pa)
			var pool := _pool_amount(x, z)
			col = col.lerp(bed, pool * 0.8)
			cols[idx] = col.srgb_to_linear()
			_gd[idx] = 0.0
			_gc[idx] = Color(0, 0, 0, 0)
			if _cover[idx] == 1 and r < RIM - 0.5:
				# Grass: patchy and lower than the old meadow, none on sand or path.
				var g := (1.0 - smoothstep(0.05, 0.45, s)) * (1.0 - pa) * (1.0 - pool)
				g *= 0.5 + 0.3 * smoothstep(-0.3, 0.4, n0)
				_gd[idx] = g
				var l := col.srgb_to_linear()
				_gc[idx] = Color(l.r, l.g, l.b, clampf(0.12 + smoothstep(0.1, 0.6, n0) * 0.3, 0.0, 0.5))
	var idxs := PackedInt32Array()
	var faces := PackedVector3Array()
	for j in _n - 1:
		for i in _n - 1:
			var i00 := j * _n + i
			var i10 := i00 + 1
			var i01 := i00 + _n
			var i11 := i01 + 1
			if _cover[i00] + _cover[i10] + _cover[i01] + _cover[i11] < 4:
				continue
			for t in [i00, i10, i11, i00, i11, i01]:
				idxs.append(t)
			# Collision only for the skirt outside the old disc (the disc and hill
			# keep their CSG collision).
			var cx := _org.x + (i + 0.5) * CELL
			var cz := _org.y + (j + 0.5) * CELL
			if Vector2(cx, cz).length() > RIM - 1.0 and not _on_cliff_land(cx, cz):
				for t in [i00, i10, i11, i00, i11, i01]:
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
	mat.set_shader_parameter("side_color", Color(SAND_WET))
	mat.set_shader_parameter("top_threshold", 0.5)
	mat.set_shader_parameter("noise_strength", 0.06)
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = mesh
	mi.add_to_group("no_rock")
	add_child(mi)
	if not faces.is_empty():
		var body := StaticBody3D.new()
		body.name = "SkirtBody"
		body.set_meta("surface", "sand")
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		add_child(body)


# --- Dressing -------------------------------------------------------------------

func _clear_of_spots(x: float, z: float, pad: float) -> bool:
	for c in CLEAR:
		if Vector2(x - float(c[0]), z - float(c[1])).length() < float(c[2]) + pad:
			return false
	if path_amount(x, z) > 0.0 and pad > 0.0:
		return false
	if Vector2(x - HUT.x, z - HUT.z).length() < 6.0 + pad:
		return false
	return true


func _dress() -> void:
	# Shore boulders: a broken ring round the disc, thick off the beach, a few at
	# the beach's ends, none in front of the landing.
	for k in 190:
		var a := rng.randf() * TAU
		var x := sin(a) * RIM
		var z := cos(a) * RIM
		var beach := sand_amount(x * 0.96, z * 0.96)
		if beach > 0.6 and rng.randf() < 0.85:
			continue
		if absf(wrapf(rad_to_deg(a), -180.0, 180.0)) < 16.0:
			continue  # the ramp's way in
		if _on_cliff_land(x, z) and _weight_of(a) > 0.6:
			continue  # under the tall cliffs: their own tumbled rocks
		var r := RIM + rng.randf_range(-1.4, 3.2)
		x = sin(a) * r
		z = cos(a) * r
		if not _clear_of_spots(x, z, 0.5):
			continue
		var s := rng.randf_range(1.2, 3.2) * (0.7 if beach > 0.6 else 1.0)
		_boulder(Vector3(x, 0, z), s, r < RIM + 1.0)
	# Rocks awash just off the rocky shore.
	for k in 40:
		var a := rng.randf() * TAU
		var r := RIM + rng.randf_range(4.5, 9.0)
		var x := sin(a) * r
		var z := cos(a) * r
		if sand_amount(x, z) > 0.3 or _on_cliff_land(x, z) or absf(wrapf(rad_to_deg(a), -180.0, 180.0)) < 25.0:
			continue
		if Vector2(x - 45.0, z + 22.0).length() < 6.0:
			continue  # the bathing puffins' water
		var s := rng.randf_range(1.4, 2.6)
		_boulder_xf[rng.randi() % 3].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU)
				* Basis.from_scale(Vector3(s * 1.2, s * 0.8, s)), Vector3(x, FLOOR + s * 0.55, z)))
	# Beach things: driftwood, shells, starfish, a stack of crates by the landing.
	for k in 26:
		var a := deg_to_rad(BEACH_ANGLE + rng.randf_range(-BEACH_HALF + 8.0, BEACH_HALF - 8.0))
		var r := rng.randf_range(BEACH_IN + 3.0, RIM + 1.0)
		var p := Vector3(sin(a) * r, 0, cos(a) * r)
		if path_amount(p.x, p.z) > 0.0 or not _clear_of_spots(p.x, p.z, 0.3) or _pool_amount(p.x, p.z) > 0.0:
			continue
		var pick: String = ["shell_scallop", "shell_scallop", "starfish", "shell_conch", "driftwood", "rock_small_a"][k % 6]
		_place(pick, p, rng.randf_range(0.8, 1.2) * (1.4 if pick == "driftwood" else 1.0))
	_place("supply_crates", Vector3(9.5, 0, 37.5), 0.9, deg_to_rad(-20.0))
	_place("mooring_post", Vector3(-4.2, 0, 43.5), 1.0, 0.0)
	# Rock pools: still water over a sandy bed, ringed with boulders.
	for pl in POOLS:
		var c := Vector3(float(pl[0]), 0, float(pl[1]))
		var pr := float(pl[2])
		var water := _patch(c, Vector2(pr, pr * 0.85), Color("5fc9c4"), "pond", 0.04)
		water.name = "RockPool"
		var ring := int(pr * 4.5)
		for k in ring:
			var a := TAU * k / ring + rng.randf_range(-0.2, 0.2)
			var rr := pr * rng.randf_range(1.05, 1.3)
			var p := c + Vector3(sin(a) * rr, 0, cos(a) * rr * 0.85)
			_boulder(p, rng.randf_range(0.7, 1.6), true)
		# Shells and a starfish by the water.
		for k in 3:
			var a := rng.randf() * TAU
			var p := c + Vector3(sin(a), 0, cos(a)) * (pr + rng.randf_range(1.6, 2.6))
			_place(["shell_scallop", "starfish", "shell_scallop"][k], p, rng.randf_range(0.8, 1.1))
	# Meadow boulders (lichen-spotted, half sunk) in small groups.
	for g in 7:
		var a := rng.randf_range(-PI, PI)
		var r := rng.randf_range(10.0, 38.0)
		var c := Vector3(sin(a) * r, 0, cos(a) * r)
		if sand_amount(c.x, c.z) > 0.3:
			continue
		for k in rng.randi_range(1, 3):
			var p := c + Vector3(rng.randf_range(-2.0, 2.0), 0, rng.randf_range(-2.0, 2.0))
			if _clear_of_spots(p.x, p.z, 1.0):
				_boulder(p, rng.randf_range(0.6, 1.4), true)
	# Burrow mounds round the old clue spot on the hill, and a few more there.
	for spot in [Vector3(12, 0, -4), Vector3(16, 0, -7), Vector3(13, 0, -8), Vector3(14, 0, -5.5),
			Vector3(18.5, 0, -12.0), Vector3(6.0, 0, -16.5), Vector3(19.0, 0, -2.0)]:
		var face := atan2(spot.x - HILL_C.x, spot.z - HILL_C.z)
		_burrow_at(spot, rng.randf_range(0.85, 1.05), face)
	# Pink thrift in clumps on the meadow and along the shore lip, a few flowers.
	for g in 22:
		var a := rng.randf() * TAU
		var r := rng.randf_range(8.0, RIM - 2.0)
		var c := Vector3(sin(a) * r, 0, cos(a) * r)
		if sand_amount(c.x, c.z) > 0.4:
			continue
		for k in rng.randi_range(3, 6):
			var p := c + Vector3(rng.randf_range(-1.6, 1.6), 0, rng.randf_range(-1.6, 1.6))
			if path_amount(p.x, p.z) < 0.05 and _clear_of_spots(p.x, p.z, 0.0):
				_place("sea_thrift", p, rng.randf_range(0.8, 1.25))
	for k in 30:
		var a := rng.randf() * TAU
		var r := rng.randf_range(6.0, RIM - 3.0)
		var p := Vector3(sin(a) * r, 0, cos(a) * r)
		if sand_amount(p.x, p.z) < 0.2 and path_amount(p.x, p.z) < 0.05 and _clear_of_spots(p.x, p.z, 0.0):
			_place(["flowers_a", "flowers_b"][k % 2], p, rng.randf_range(0.7, 1.0))
	# Marram grass where the beach meets the meadow.
	for k in 70:
		var a := deg_to_rad(BEACH_ANGLE + rng.randf_range(-BEACH_HALF, BEACH_HALF))
		var r := BEACH_IN + rng.randf_range(-2.0, 2.5)
		var p := Vector3(sin(a) * r, 0, cos(a) * r)
		var s := sand_amount(p.x, p.z)
		if s > 0.15 and s < 0.8 and path_amount(p.x, p.z) < 0.05 and _clear_of_spots(p.x, p.z, 0.0):
			_place(["grass_tuft_a", "grass_tuft_b"][k % 2], p, rng.randf_range(0.7, 1.0))
	# Round trees round the meadow's edge, under the cliffs.
	for spot in [Vector3(-36, 0, -6), Vector3(-30, 0, -24), Vector3(-17, 0, -36), Vector3(26, 0, -30),
			Vector3(-38, 0, 5)]:
		if _clear_of_spots(spot.x, spot.z, 1.5):
			_place(["tree_round_a", "tree_round_b"][int(spot.x) & 1], spot, rng.randf_range(0.75, 0.95))
	# Maren's hut, a woodpile and her washing line.
	_build_hut()


func _weight_of(a: float) -> float:
	if _cliffs == null or not _cliffs.has_method("_weight"):
		return 0.0
	return float(_cliffs.call("_weight", rad_to_deg(a)))


## Queues a boulder (half sunk into the ground) with collision when on land.
func _boulder(p: Vector3, s: float, collide: bool) -> void:
	var v := rng.randi() % 3
	var y := ground_y(p.x, p.z)
	var sc := Vector3(s * rng.randf_range(0.9, 1.25), s * rng.randf_range(0.6, 0.85), s * rng.randf_range(0.9, 1.2))
	var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(sc)
	var pos := Vector3(p.x, y - s * 0.22, p.z)
	_boulder_xf[v].append(Transform3D(basis, pos))
	if collide and y > 0.2 and s > 0.7:
		_collider(pos, 0.0, Vector3.ONE, ["cyl", minf(sc.x, sc.z) * 0.45, sc.y * 0.48])


func _burrow_at(p: Vector3, s: float, yaw: float) -> void:
	var y := ground_y(p.x, p.z)
	_burrow_xf.append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * s), Vector3(p.x, y - 0.05, p.z)))


func _flush_own() -> void:
	var meshes := boulder_meshes()
	for v in 3:
		_multimesh("Boulders%d" % v, meshes[v], _boulder_xf[v], 900.0)
	_multimesh("Burrows", burrow_mesh(), _burrow_xf, 300.0)


func _multimesh(node_name: String, mesh: Mesh, xforms: Array, vis: float) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.visibility_range_end = vis
	mmi.add_to_group("no_rock")
	add_child(mmi)


# --- Shared meshes ----------------------------------------------------------------

static func _vc_material(detail: String) -> ShaderMaterial:
	var mat := ArtKit.material_unique(Color.WHITE, detail) as ShaderMaterial
	mat.set_shader_parameter("use_vertex_color", 1.0)
	mat.set_shader_parameter("two_tone", 0.0)
	mat.set_shader_parameter("faceted", 0.0)
	return mat


## Three rounded boulders (about 1 m across) with yellow lichen on top and a
## darker, damp foot. Built once, shared by Puffin Isle's shore and cliffs.
static func boulder_meshes() -> Array[ArrayMesh]:
	if not _boulders.is_empty():
		return _boulders
	var stone := Color(STONE)
	var lichen := Color(LICHEN)
	for v in 3:
		var n := FastNoiseLite.new()
		n.seed = 300 + v * 17
		n.frequency = 1.1
		var ln := FastNoiseLite.new()
		ln.seed = 700 + v
		ln.frequency = 2.4
		var sph := SphereMesh.new()
		sph.radius = 0.5
		sph.height = 1.0
		sph.radial_segments = 18
		sph.rings = 10
		var arr := sph.get_mesh_arrays()
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var cols := PackedColorArray()
		cols.resize(vs.size())
		for i in vs.size():
			var d := vs[i].normalized()
			var bump := 1.0 + n.get_noise_3dv(d * 1.3) * 0.22 + n.get_noise_3dv(d * 3.0) * 0.05
			var q := d * 0.5 * bump
			q.y = maxf(q.y, -0.22)  # flat-ish underside
			vs[i] = q
			var up := d.y
			var c := stone.lerp(stone.darkened(0.12), n.get_noise_3dv(d * 4.0) * 0.5 + 0.5)
			c = c.lerp(stone.darkened(0.28), smoothstep(0.1, -0.5, up))
			var lich := smoothstep(0.15, 0.45, ln.get_noise_3dv(d * 2.0)) * smoothstep(-0.2, 0.4, up)
			c = c.lerp(lichen, lich * 0.85)
			cols[i] = c.srgb_to_linear()
		arr[Mesh.ARRAY_VERTEX] = vs
		arr[Mesh.ARRAY_COLOR] = cols
		arr[Mesh.ARRAY_NORMAL] = null
		arr[Mesh.ARRAY_TANGENT] = null
		var st := SurfaceTool.new()
		st.create_from_arrays(arr)
		st.generate_normals()
		var mesh := st.commit()
		var mat := _vc_material("ground")
		mat.set_shader_parameter("noise_strength", 0.1)
		mat.set_shader_parameter("noise_scale", 0.9)
		mesh.surface_set_material(0, mat)
		_boulders.append(mesh)
	return _boulders


## A puffin burrow: a turf hummock (1.9 m across, 0.75 m high) with a dark arched
## hole at its front (local +z) and a bare
## dirt apron. Front = local +z. Built once, shared.
static func burrow_mesh() -> ArrayMesh:
	if _burrow != null:
		return _burrow
	var turf := Color(TURF).darkened(0.05)
	var dirt := Color("8a6440")
	var hole := Color("23170f")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 20
	var rings := 7
	var w := 0.95
	var hgt := BURROW_HEIGHT
	var straw := Color(BURROW_STRAW)
	var moss := Color(BURROW_MOSS)
	var lr := RandomNumberGenerator.new()
	lr.seed = 4242
	# Lumps: one radius and height wobble per point (the top ring is closed and calm).
	var lump: Array = []
	for i in (rings + 1) * segs:
		lump.append(Vector2(lr.randf_range(-1.0, 1.0), lr.randf_range(-1.0, 1.0)))
	# Dome as rings of points; the front gets a dirt lip around the hole.
	var pts: Array = []
	for r in rings + 1:
		var t := float(r) / rings
		var row: Array = []
		for k in segs:
			var a := TAU * k / segs
			var rad := w * cos(t * PI * 0.5)
			var y := hgt * sin(t * PI * 0.5)
			var front := maxf(cos(a), 0.0)  # +z side
			var lk: Vector2 = lump[r * segs + k] * BURROW_LUMPY * (1.0 - t * t)
			rad *= 1.0 + 0.08 * sin(a * 3.0) + 0.12 * sin(a * 5.0 + 1.3) * BURROW_LUMPY + lk.x * 0.07
			y *= 1.0 + lk.y * 0.15 * (1.0 - front)
			var p := Vector3(sin(a) * rad, y, cos(a) * rad * (1.0 + 0.12 * front))
			var c := turf.lerp(turf.lightened(0.08), t)
			# Speckled with straw, moss and a little earth so it reads as turf, not clay.
			var tone := lr.randf()
			if tone < BURROW_TONES * 0.45:
				c = c.lerp(straw, lr.randf_range(0.35, 0.75))
			elif tone < BURROW_TONES * 0.85:
				c = c.lerp(moss, lr.randf_range(0.3, 0.7))
			elif tone < BURROW_TONES:
				c = c.lerp(dirt, lr.randf_range(0.25, 0.5))
			c = c.lerp(dirt, smoothstep(0.8, 0.98, front) * (1.0 - smoothstep(0.15, 0.5, t)))
			row.append([p, c])
		pts.append(row)
	for r in rings:
		for k in segs:
			var a0: Array = pts[r][k]
			var a1: Array = pts[r][(k + 1) % segs]
			var b0: Array = pts[r + 1][k]
			var b1: Array = pts[r + 1][(k + 1) % segs]
			for q in [a0, b0, a1, a1, b0, b1]:
				st.set_color((q[1] as Color).srgb_to_linear())
				st.add_vertex(q[0])
	# The hole: a dark arch set into the front face, leaning back.
	var hc := Vector3(0, 0.0, w * 0.98)
	var hw := 0.4
	var hh := minf(0.5, BURROW_HEIGHT * 0.65)
	var arch: Array = []
	for k in 13:
		var a := PI * k / 12.0
		arch.append(hc + Vector3(cos(a) * hw, sin(a) * hh, -sin(a) * hh * 0.45 + 0.04))
	var base := hc + Vector3(0, 0.0, 0.06)
	for k in 12:
		for q in [base, arch[k + 1], arch[k]]:
			st.set_color(hole.srgb_to_linear())
			st.add_vertex(q)
	# A dirt apron in front of the hole.
	var ac := Vector3(0, 0.03, w + 0.25)
	for k in 12:
		var a0 := TAU * k / 12.0
		var a1 := TAU * (k + 1) / 12.0
		for q in [ac, ac + Vector3(sin(a1) * 0.5, 0, cos(a1) * 0.35), ac + Vector3(sin(a0) * 0.5, 0, cos(a0) * 0.35)]:
			st.set_color(dirt.srgb_to_linear())
			st.add_vertex(q)
	st.generate_normals()
	_burrow = st.commit()
	var mat := _vc_material("ground")
	mat.set_shader_parameter("noise_strength", 0.08)
	_burrow.surface_set_material(0, mat)
	return _burrow


# --- Maren's hut ------------------------------------------------------------------

func _build_hut() -> void:
	var hut := Node3D.new()
	hut.name = "MarenHut"
	hut.position = Vector3(HUT.x, ground_y(HUT.x, HUT.z), HUT.z)
	hut.rotation.y = deg_to_rad(HUT_YAW)
	add_child(hut)
	var wood := ArtKit.material(Color("a66f3e"), "wood")
	var wood_dark := ArtKit.material(Color("7a4f2c"), "wood")
	var trim := ArtKit.material(Color("efe3c8"), "matte")
	var door := ArtKit.material(Color("2f7c78"), "matte")
	var roof := ArtKit.material(Color("c9573a"), "matte")
	var roof_dark := ArtKit.material(Color("a5432c"), "matte")
	var stone := ArtKit.material(Color("9d978d"), "rock")
	var glass := ArtKit.material(Color("9fd3e0"), "glow")
	var hw := 3.2  # half width (x)
	var hd := 2.4  # half depth (z, door at +z)
	var wall_h := 2.7
	# Stone footing and the plank walls (horizontal boards as stacked boxes).
	_box(hut, "Footing", Vector3(0, 0.15, 0), Vector3(hw * 2 + 0.3, 0.5, hd * 2 + 0.3), stone)
	var boards := 7
	for b in boards:
		var y := 0.4 + (wall_h - 0.4) * (b + 0.5) / boards
		var bh := (wall_h - 0.4) / boards
		var inset := 0.02 if b % 2 == 0 else 0.0
		_box(hut, "Boards%d" % b, Vector3(0, y, 0), Vector3(hw * 2 - inset, bh * 0.94, hd * 2 - inset), wood if b % 2 == 0 else wood_dark)
	# Corner posts and trim.
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_box(hut, "Post", Vector3(sx * hw, wall_h * 0.5 + 0.2, sz * hd), Vector3(0.28, wall_h, 0.28), trim)
	# Door and windows on the front, a window on each end.
	_box(hut, "Door", Vector3(-0.9, 1.35, hd + 0.04), Vector3(1.0, 1.95, 0.1), door)
	_box(hut, "DoorFrame", Vector3(-0.9, 1.4, hd + 0.02), Vector3(1.25, 2.15, 0.06), trim)
	_box(hut, "Knob", Vector3(-0.55, 1.3, hd + 0.12), Vector3(0.08, 0.08, 0.06), ArtKit.material(Color("c9a24a"), "brass"))
	for wpos in [Vector3(1.4, 1.65, hd + 0.03), Vector3(hw + 0.03, 1.65, 0.0), Vector3(-hw - 0.03, 1.65, 0.0)]:
		var along_z: bool = absf(wpos.x) > hw
		var size := Vector3(0.06, 0.95, 1.05) if along_z else Vector3(1.05, 0.95, 0.06)
		_box(hut, "WindowFrame", wpos, size + (Vector3(0.0, 0.2, 0.2) if along_z else Vector3(0.2, 0.2, 0.0)), trim)
		_box(hut, "Window", wpos + (Vector3(signf(wpos.x) * 0.03, 0, 0) if along_z else Vector3(0, 0, 0.03)), size * Vector3(1, 0.8, 0.8) if not along_z else size * Vector3(1, 0.8, 0.8), glass)
	# The red roof: two pitched slopes of overlapping tile rows, a ridge and gables.
	var ridge_h := 2.1
	var over := 0.45
	var slope_len := sqrt(hd * hd + ridge_h * ridge_h) + over
	var ang := atan2(ridge_h, hd)
	var rows := 6
	for side in [-1, 1]:
		for rw in rows:
			var t := (rw + 0.5) / rows
			var d := slope_len * (1.0 - t)  # along the slope down from the ridge
			var pos := Vector3(0, wall_h + 0.2 + ridge_h - sin(ang) * d, side * cos(ang) * d)
			var m := MeshInstance3D.new()
			m.name = "RoofTiles"
			var bm := BoxMesh.new()
			bm.size = Vector3(hw * 2 + over * 2, 0.16, slope_len / rows + 0.12)
			m.mesh = bm
			m.material_override = roof if rw % 2 == 0 else roof_dark
			m.position = pos + Vector3(0, 0.03 * (rw % 2), 0)
			m.rotation.x = side * ang
			hut.add_child(m)
	_box(hut, "Ridge", Vector3(0, wall_h + 0.2 + ridge_h + 0.08, 0), Vector3(hw * 2 + over * 2 + 0.1, 0.22, 0.3), roof_dark)
	# Gable ends (triangles) in planks.
	for sx in [-1, 1]:
		var g := MeshInstance3D.new()
		g.name = "Gable"
		var pm := PrismMesh.new()
		pm.size = Vector3(hd * 2, ridge_h, 0.2)
		g.mesh = pm
		g.material_override = wood
		g.position = Vector3(sx * (hw - 0.05), wall_h + 0.2 + ridge_h * 0.5, 0)
		g.rotation.y = PI * 0.5
		hut.add_child(g)
	# Stone chimney with a dark cap.
	_box(hut, "Chimney", Vector3(hw - 1.0, wall_h + 2.0, -0.9), Vector3(0.7, 2.4, 0.7), stone)
	_box(hut, "ChimneyCap", Vector3(hw - 1.0, wall_h + 3.25, -0.9), Vector3(0.85, 0.15, 0.85), ArtKit.material(Color("5c5650"), "rock"))
	# Lean-to bench with a barrel and a lobster pot by the door.
	_box(hut, "Bench", Vector3(1.6, 0.55, hd + 0.55), Vector3(1.4, 0.12, 0.45), wood_dark)
	for sx in [1.0, 2.2]:
		_box(hut, "BenchLeg", Vector3(sx, 0.3, hd + 0.55), Vector3(0.1, 0.5, 0.35), wood_dark)
	var dirs := [["barrel", Vector3(hw + 0.6, 0, hd - 0.4)], ["lobster_pot", Vector3(hw + 0.9, 0, hd + 0.8)],
		["crate", Vector3(-hw - 0.7, 0, hd - 0.6)], ["fishing_net", Vector3(-hw - 0.4, 0, -hd + 0.6)]]
	for d in dirs:
		var lp: Vector3 = hut.transform * (d[1] as Vector3)
		_place(String(d[0]), Vector3(lp.x, 0, lp.z), 0.9)
	# One box collider for the walls (the roof is out of reach).
	var body := StaticBody3D.new()
	body.name = "HutBody"
	body.set_meta("surface", "wood")
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(hw * 2 + 0.3, wall_h + 0.4, hd * 2 + 0.3)
	cs.shape = bs
	cs.position = Vector3(0, (wall_h + 0.4) * 0.5, 0)
	body.add_child(cs)
	hut.add_child(body)
	hut.add_to_group("no_rock")


func _box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	m.position = pos
	parent.add_child(m)
	return m


# --- Grass (LookGrass) -------------------------------------------------------------

func grass_rect() -> Rect2:
	var a := global_transform * Vector3(_org.x, 0, _org.y)
	var b := global_transform * Vector3(_org.x + (_n - 1) * CELL, 0, _org.y + (_n - 1) * CELL)
	return Rect2(Vector2(minf(a.x, b.x), minf(a.z, b.z)), (Vector2(b.x, b.z) - Vector2(a.x, a.z)).abs())


func grass_level() -> float:
	return global_position.y + TOP + 1.0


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
