extends Node3D
## The changing cove (content plan after round 7, feature 5, 2026-12-15): a
## rock-rimmed tide pool just inland of Gullrock Skerries' Seal Cove whose
## water rises and falls with the tide (Tides, from the shared clock).
##
## At low water a low sand bar across the pool is dry: a short cut through the
## gaps in the rim, with seal tracks and a trail of shells on the wet sand. At
## high water the bar is under knee-deep water and eiders paddle between the
## rocks. The ground round the rim is always there, so nobody needs the bar;
## the water has no collision, so nobody can be trapped or flooded, and it is
## never deep enough to swim (the player's swimming stays the sea's). The
## waterline shows on the brass float that slides up the post by the gap and
## on the dark wet band below the high-water mark.
##
## This is the plan's fallback "draining rock pool beside the path": the
## generated coastline itself is not changed. Looks only, every machine (the
## bar and the rim rocks are solid; Solidify gives the rocks colliders).
## Built by wild_island.gd for islands in SITES, beside the named area.
##
## Nodes for the art pass: Rim/Rock<n>, Floor, Bar, Water, Post (Wet, Float,
## MarkHigh, MarkLow), Tracks, Eider<n>. Numbers are guesses.

## island id -> the terrain area it sits beside.
const SITES := {"gullrock": "Seal Cove"}
## Half sizes of the pool (m): along the bar (x) and across it (z).
const RX := 8.0
const RZ := 5.0
## Water height above the pool's lowest ground at low and at high water.
const LOW_Y := 0.08
const HIGH_Y := 0.95
## The sand bar's crest above the lowest ground, and its half width.
const BAR_Y := 0.5
const BAR_HALF := 0.9
## Gaps in the rim where the bar runs out (half angle, degrees).
const GAP_DEG := 16.0
## Highest ground allowed inside the pool, above its lowest (m), and how dry
## the spot must be (local terrain y).
const MAX_RELIEF := 0.8
const MIN_GROUND := 1.2
const EIDERS := 3
const ROCKS := ["rock_medium_a", "rock_medium_b", "rock_large_b"]
## Round 8 (explorer B5, "reads as an inland pond"): the pool now has a wet
## shingle apron round it (SHINGLE), a seaweed fringe on the high-water line,
## a shingle channel running out of the pool towards the sea (local -z,
## CHANNEL_LEN m, the rim is open there), barnacled stones that only show at
## low water, and a foam line at the waterline. Looks only; guesses.
const SHINGLE := Color("8d8574")
const APRON := 1.5          # apron width as a multiple of the pool (outer scale)
const CHANNEL_LEN := 8.0
const CHANNEL_HALF := 1.4
const CHANNEL_DEG := 20.0   # half angle of the seaward gap in the rim
const WEED_COUNT := 70
const BARNACLE_STONES := 12
const WEED := Color("34411a")
const SAND := Color("cbb685")
const WET_SAND := Color("a8956b")
const WATER := Color("3f8f92")

var island_id := ""
var terrain: Node3D
var level := 0.5
var ready_ok := false

var _water: MeshInstance3D
var _float: Node3D
var _tracks: Node3D
var _eiders: Array = []
var _floor_mat: ShaderMaterial
var _rng := RandomNumberGenerator.new()


## Adds a tide pool to `island` (a wild_island) if it has one. Returns it or null.
static func attach(island: Node3D, the_terrain: Node3D, id: String) -> Node3D:
	if not SITES.has(id):
		return null
	var p: Node3D = load("res://scripts/world/tide_pool.gd").new()
	p.name = "TidePool"
	p.island_id = id
	p.terrain = the_terrain
	if not p.place(island):
		p.free()
		return null
	island.add_child(p)
	return p


## Picks the spot (island-local) beside the area: dry, fairly flat, clear of
## the landing, the island's people, clues and stores and the other areas.
func place(island: Node3D) -> bool:
	if terrain == null or not terrain.has_method("ground_y"):
		return false
	var areas: Dictionary = terrain.get_areas()
	var area_name := str(SITES[island_id])
	if not areas.has(area_name):
		return false
	var ar: Dictionary = areas[area_name]
	var c: Vector3 = ar.center
	var inland := -Vector3(c.x, 0, c.z).normalized()
	var avoid: Array = []  # [local point, radius]
	for n in island.get_children():
		if n is Node3D and n != terrain and (n.is_in_group("interactable") or n.has_method("get_prompt")):
			avoid.append([(n as Node3D).position, 4.0])
	avoid.append([Vector3(0, 0, 28), 22.0])  # the landing (IslandTerrain.LANDING)
	for other in areas:
		if other != area_name:
			avoid.append([areas[other].center, float(areas[other].radius) * 0.7])
	var best_score := INF
	var best := {}
	for k in range(-5, 6):
		var dir := inland.rotated(Vector3.UP, deg_to_rad(k * 12.0))
		for dist in [float(ar.radius) + 7.0, float(ar.radius) + 10.0, float(ar.radius) + 14.0, float(ar.radius) + 18.0]:
			var p: Vector3 = c + dir * dist
			var yaw := atan2(dir.x, dir.z)  # local +z points inland, x along the shore
			var info := _measure(p, yaw)
			if info.is_empty():
				continue
			var clear := INF
			for av in avoid:
				clear = minf(clear, Vector2(p.x - av[0].x, p.z - av[0].z).length() - float(av[1]) - RX)
			if clear < 0.0:
				continue
			var score: float = float(info.relief) + dist * 0.02
			if score < best_score:
				best_score = score
				best = {"p": Vector3(p.x, info.low, p.z), "yaw": yaw}
	if best.is_empty():
		return false
	position = best.p
	rotation.y = best.yaw
	return true


## Lowest ground and relief over the pool's ellipse (and its rim) at `p`.
func _measure(p: Vector3, yaw: float) -> Dictionary:
	var lo := INF
	var hi := -INF
	var basis := Basis(Vector3.UP, yaw)
	for ring in [0.0, 0.5, 0.85, 1.15]:
		var n := 1 if ring == 0.0 else 12
		for i in n:
			var a := TAU * i / n
			var q: Vector3 = p + basis * Vector3(cos(a) * RX * ring, 0, sin(a) * RZ * ring)
			if terrain.has_method("is_water") and terrain.is_water(q):
				return {}
			var g: float = terrain.ground_y(q)
			lo = minf(lo, g)
			hi = maxf(hi, g)
	if lo < MIN_GROUND or hi - lo > MAX_RELIEF:
		return {}
	return {"low": lo, "relief": hi - lo}


## Ground height in this pool's own frame (0 = the lowest ground).
func _g(x: float, z: float) -> float:
	var q: Vector3 = position + Basis(Vector3.UP, rotation.y) * Vector3(x, 0, z)
	return terrain.ground_y(q) - position.y


func _ready() -> void:
	if terrain == null:
		return
	add_to_group("tide_pool")
	_rng.seed = hash("tide_pool/" + island_id)
	_build_floor()
	_build_bar()
	_build_apron()
	_build_channel()
	_build_weed()
	_build_rim()
	_build_barnacle_stones()
	_build_water()
	_build_post()
	_build_tracks()
	_build_eiders()
	ready_ok = true
	_apply(Tides.level(get_tree()), 0.0)


# --- Every frame (looks only) -------------------------------------------------

func water_y(l: float) -> float:
	return lerpf(LOW_Y, HIGH_Y, l)


## Is the bar's crest out of the water at tide level `l`?
func bar_dry(l: float) -> bool:
	return water_y(l) < BAR_Y - 0.02


func _process(delta: float) -> void:
	if not ready_ok:
		return
	var cam := get_viewport().get_camera_3d() if get_viewport() else null
	if cam and cam.global_position.distance_to(global_position) > 260.0:
		return
	_apply(Tides.level(get_tree()), delta)


func _apply(l: float, delta: float) -> void:
	level = l
	var wy := water_y(l)
	_water.position.y = wy
	if _float:
		_float.position.y = clampf(wy, LOW_Y, HIGH_Y + 0.1) - _post_base
	if _floor_mat:
		_floor_mat.set_shader_parameter("water_y", wy)
	if _shingle_mat:
		_shingle_mat.set_shader_parameter("water_y", wy)
	# Tracks show on the sand only while the bar is out of the water.
	if _tracks:
		_tracks.visible = bar_dry(l)
	var t := float(Time.get_ticks_msec()) / 1000.0
	var show := l > 0.55
	for i in _eiders.size():
		var e: Node3D = _eiders[i]
		e.visible = show
		if not show:
			continue
		# Slow loops between the rocks, a gentle bob.
		var a := t * (0.07 + i * 0.015) + i * 2.1
		var x := cos(a) * RX * (0.45 + 0.12 * i)
		var z := sin(a * 1.3) * RZ * 0.4 + (i - 1) * 0.9
		var nx := cos(a + 0.05) * RX * (0.45 + 0.12 * i)
		var nz := sin((a + 0.05) * 1.3) * RZ * 0.4 + (i - 1) * 0.9
		e.position = Vector3(x, wy - 0.06 + sin(t * 1.7 + i) * 0.03, z)
		e.rotation.y = atan2(-(nx - x), -(nz - z))


# --- Looks --------------------------------------------------------------------

func _ellipse_mesh(scale: float, y_of: Callable, rings := 6, segs := 40) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	for r in rings + 1:
		var row: Array = []
		var k := float(r) / rings
		for s in segs:
			var a := TAU * s / segs
			var x := cos(a) * RX * scale * k
			var z := sin(a) * RZ * scale * k
			row.append(Vector3(x, float(y_of.call(x, z)), z))
		pts.append(row)
	for r in rings:
		for s in segs:
			var s2 := (s + 1) % segs
			var a: Vector3 = pts[r][s]
			var b: Vector3 = pts[r][s2]
			var c: Vector3 = pts[r + 1][s]
			var d: Vector3 = pts[r + 1][s2]
			st.set_normal(Vector3.UP)
			st.add_vertex(a)
			st.add_vertex(d)
			st.add_vertex(c)
			st.add_vertex(a)
			st.add_vertex(b)
			st.add_vertex(d)
	st.generate_normals()
	return st.commit()


func _build_floor() -> void:
	# Wet sand over the pool's ground; darker below the waterline (shader).
	var mi := MeshInstance3D.new()
	mi.name = "Floor"
	mi.mesh = _ellipse_mesh(1.02, func(x: float, z: float) -> float: return _g(x, z) + 0.03)
	var sh := Shader.new()
	sh.code = FLOOR_SHADER
	_floor_mat = ShaderMaterial.new()
	_floor_mat.shader = sh
	_floor_mat.set_shader_parameter("dry", SAND)
	_floor_mat.set_shader_parameter("wet", WET_SAND)
	_floor_mat.set_shader_parameter("high_y", HIGH_Y)
	mi.material_override = _floor_mat
	mi.add_to_group("no_rock")
	add_child(mi)


func _bar_y(x: float, z: float) -> float:
	var g := _g(x, z) + 0.04
	# A low ridge across the pool that runs out onto the ground at both gaps.
	var ends := 1.0 - smoothstep(RX * 0.85, RX * 1.2, absf(x))
	var crest := BAR_Y * (1.0 - smoothstep(BAR_HALF, BAR_HALF + 1.0, absf(z))) * ends
	# Past the rim the bar's tongue sinks into the grass instead of ending in an edge.
	var sink := 0.14 * smoothstep(RX * 0.98, RX * 1.12, absf(x))
	return maxf(g, crest + 0.04) - sink


func _build_bar() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 34
	var nz := 8
	var half_w := BAR_HALF + 1.1
	var reach := RX * 1.12
	var grid: Array = []
	for i in nx + 1:
		var row: Array = []
		for j in nz + 1:
			var x := lerpf(-reach, reach, float(i) / nx)
			# Narrower towards the ends, so the bar tapers out through the gaps.
			var taper := 1.0 - 0.55 * smoothstep(RX * 0.6, reach, absf(x))
			var z := lerpf(-half_w, half_w, float(j) / nz) * taper
			row.append(Vector3(x, _bar_y(x, z), z))
		grid.append(row)
	for i in nx:
		for j in nz:
			var a: Vector3 = grid[i][j]
			var b: Vector3 = grid[i + 1][j]
			var c: Vector3 = grid[i][j + 1]
			var d: Vector3 = grid[i + 1][j + 1]
			st.add_vertex(a)
			st.add_vertex(b)
			st.add_vertex(d)
			st.add_vertex(a)
			st.add_vertex(d)
			st.add_vertex(c)
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "Bar"
	mi.mesh = mesh
	mi.material_override = _floor_mat
	mi.add_to_group("no_rock")
	add_child(mi)
	var body := StaticBody3D.new()
	body.name = "BarBody"
	body.set_meta("surface", "sand")
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	body.add_child(cs)
	add_child(body)


func _build_rim() -> void:
	var rim := Node3D.new()
	rim.name = "Rim"
	add_child(rim)
	var perim := TAU * sqrt((RX * RX + RZ * RZ) * 0.5)
	var n := int(perim / 2.3)
	var k := 0
	for i in n:
		var a := TAU * (i + _rng.randf_range(-0.2, 0.2)) / n
		var gap := minf(absf(angle_difference(a, 0.0)), absf(angle_difference(a, PI)))
		if gap < deg_to_rad(GAP_DEG):
			continue
		if absf(angle_difference(a, -PI * 0.5)) < deg_to_rad(CHANNEL_DEG):
			continue  # the channel to the sea
		var name_: String = ROCKS[_rng.randi() % ROCKS.size()]
		var prop := ArtKit.prop(name_, false)
		if prop == null:
			continue
		prop.name = "Rock%d" % k
		k += 1
		var s := _rng.randf_range(0.45, 0.7)
		prop.scale = Vector3.ONE * s
		var x := cos(a) * (RX + 0.4)
		var z := sin(a) * (RZ + 0.4)
		prop.position = Vector3(x, _g(x, z) - 0.15, z)
		prop.rotation.y = _rng.randf() * TAU
		rim.add_child(prop)
	LookRock.apply(rim, "cliffs")


# --- Round 8: reads as a cove, not a pond ---------------------------------------

## Wet shingle round the pool, fading out into the grass at its outer edge.
func _build_apron() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 48
	var inner := 0.98
	var rings := [inner, 1.12, 1.3, APRON]
	var alphas := [1.0, 1.0, 0.8, 0.0]
	var pts: Array = []
	for r in rings.size():
		var row: Array = []
		for sg in segs:
			var a := TAU * sg / segs
			# A ragged outer edge.
			var wob := 1.0 + 0.08 * sin(a * 5.0 + 1.3) + 0.05 * sin(a * 9.0)
			var k: float = float(rings[r]) * (wob if r > 1 else 1.0)
			var x := cos(a) * RX * k
			var z := sin(a) * RZ * k
			row.append([Vector3(x, _g(x, z) + 0.045, z), float(alphas[r])])
		pts.append(row)
	for r in rings.size() - 1:
		for sg in segs:
			var s2 := (sg + 1) % segs
			for tri in [[r, sg, r + 1, sg, r + 1, s2], [r, sg, r + 1, s2, r, s2]]:
				for v in 3:
					var d: Array = pts[tri[v * 2]][tri[v * 2 + 1]]
					st.set_color(Color(1, 1, 1, d[1]))
					st.set_normal(Vector3.UP)
					st.add_vertex(d[0])
	var mi := MeshInstance3D.new()
	mi.name = "Apron"
	mi.mesh = st.commit()
	mi.material_override = _shingle_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("no_rock")
	add_child(mi)


var _shingle_mat: ShaderMaterial


func _shingle_material() -> ShaderMaterial:
	if _shingle_mat == null:
		var sh := Shader.new()
		sh.code = SHINGLE_SHADER
		_shingle_mat = ShaderMaterial.new()
		_shingle_mat.shader = sh
		_shingle_mat.set_shader_parameter("dry", SHINGLE.lightened(0.12))
		_shingle_mat.set_shader_parameter("wet", SHINGLE.darkened(0.28))
		_shingle_mat.set_shader_parameter("high_y", HIGH_Y)
	return _shingle_mat


## A strip of shingle from the pool's seaward gap out towards the sea.
func _build_channel() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 14
	var z0 := -RZ * 0.9
	var rows: Array = []
	for i in n + 1:
		var t := float(i) / n
		var z := z0 - t * (CHANNEL_LEN + RZ * 0.1)
		var meander := sin(t * 3.0) * 0.6
		var half := CHANNEL_HALF * (1.0 + 0.9 * t)
		var row: Array = []
		for j in 3:
			var x := meander + (j - 1) * half
			var fade := 0.0 if j != 1 else 1.0
			if i == n:
				fade = 0.0
			row.append([Vector3(x, _g(x, z) + 0.05, z), fade if j != 1 else (1.0 if i < n else 0.0)])
		rows.append(row)
	for i in n:
		for j in 2:
			var a: Array = rows[i][j]
			var b: Array = rows[i][j + 1]
			var c: Array = rows[i + 1][j]
			var d: Array = rows[i + 1][j + 1]
			for v in [a, c, d, a, d, b]:
				st.set_color(Color(1, 1, 1, v[1]))
				st.set_normal(Vector3.UP)
				st.add_vertex(v[0])
	var mi := MeshInstance3D.new()
	mi.name = "Channel"
	mi.mesh = st.commit()
	mi.material_override = _shingle_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("no_rock")
	add_child(mi)
	# A few pebbles in the channel.
	for i in 10:
		var z := z0 - _rng.randf_range(0.5, CHANNEL_LEN)
		var x := sin((z0 - z) / CHANNEL_LEN * 3.0) * 0.6 + _rng.randf_range(-1.0, 1.0)
		_stone(Vector3(x, _g(x, z) + 0.02, z), _rng.randf_range(0.08, 0.18), false)


## A small stone (flattened sphere). `barnacles` dots it white.
func _stone(at: Vector3, r: float, barnacles: bool) -> Node3D:
	var holder := Node3D.new()
	holder.position = at
	add_child(holder)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 1.3
	sm.radial_segments = 8
	sm.rings = 4
	mi.mesh = sm
	mi.material_override = ArtKit.material(Color(0.42, 0.4, 0.37).lerp(Color(0.55, 0.5, 0.42), _rng.randf()), "matte")
	mi.position.y = r * 0.25
	mi.rotation.y = _rng.randf() * TAU
	holder.add_child(mi)
	if barnacles:
		var dots := ArtKit.material(Color(0.9, 0.89, 0.84), "matte")
		for k in 9:
			var a := _rng.randf() * TAU
			var up := _rng.randf_range(0.25, 0.95)
			var d := MeshInstance3D.new()
			var dm := SphereMesh.new()
			dm.radius = r * 0.09
			dm.height = r * 0.1
			dm.radial_segments = 5
			dm.rings = 2
			d.mesh = dm
			d.material_override = dots
			d.position = Vector3(cos(a) * sqrt(1.0 - up * up), up * 0.65, sin(a) * sqrt(1.0 - up * up)) * r * 0.95 + Vector3(0, r * 0.25, 0)
			holder.add_child(d)
	return holder


## Stones in the pool's bed with barnacles: bare at low water, under at high.
func _build_barnacle_stones() -> void:
	for i in BARNACLE_STONES:
		var a := _rng.randf() * TAU
		var k := sqrt(_rng.randf()) * 0.85
		var x := cos(a) * RX * k
		var z := sin(a) * RZ * k
		if absf(z) < BAR_HALF + 0.5 and absf(x) < RX:
			z += signf(z if z != 0.0 else 1.0) * (BAR_HALF + 0.9)  # off the bar
		var st := _stone(Vector3(x, _g(x, z) + 0.03, z), _rng.randf_range(0.22, 0.42), true)
		st.name = "Barnacles%d" % i


## Seaweed: wrack along the high-water line and loose strands on the bed.
func _build_weed() -> void:
	var weed := Node3D.new()
	weed.name = "Weed"
	add_child(weed)
	var mat := ArtKit.material(WEED, "matte")
	var mat2 := ArtKit.material(WEED.lightened(0.18), "matte")
	for i in WEED_COUNT:
		var a := TAU * (float(i) + _rng.randf_range(-0.3, 0.3)) / WEED_COUNT
		if absf(angle_difference(a, -PI * 0.5)) < deg_to_rad(CHANNEL_DEG * 0.6):
			continue
		# Mostly on the apron's inner edge, some on the bed.
		var k := _rng.randf_range(1.0, 1.2) if i % 3 != 0 else _rng.randf_range(0.7, 0.95)
		var x := cos(a) * RX * k
		var z := sin(a) * RZ * k
		var strand := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = _rng.randf_range(0.09, 0.16)
		cm.height = _rng.randf_range(0.8, 1.4)
		cm.radial_segments = 4
		cm.rings = 1
		strand.mesh = cm
		strand.material_override = mat if i % 2 == 0 else mat2
		strand.scale = Vector3(1.0, 1.0, 0.35)
		strand.position = Vector3(x, _g(x, z) + cm.height * 0.12, z)
		# Lying down, trailing over the sand, in a random direction.
		strand.rotation = Vector3(deg_to_rad(_rng.randf_range(65.0, 85.0)), _rng.randf() * TAU, 0.0)
		weed.add_child(strand)


func _build_water() -> void:
	_water = MeshInstance3D.new()
	_water.name = "Water"
	_water.mesh = _ellipse_mesh(1.0, func(_x: float, _z: float) -> float: return 0.0, 4, 40)
	var sh := Shader.new()
	sh.code = WATER_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tint", WATER)
	m.set_shader_parameter("rx", RX)
	m.set_shader_parameter("rz", RZ)
	_water.material_override = m
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water.add_to_group("no_rock")
	add_child(_water)


var _post_base := 0.0


func _build_post() -> void:
	# By the gap at -x: a weathered post with high/low marks, a dark wet band
	# up to the high-water mark and a brass float that rides the water.
	var post := Node3D.new()
	post.name = "Post"
	var px := -RX - 0.2
	var pz := RZ * 0.42
	_post_base = _g(px, pz)
	post.position = Vector3(px, _post_base, pz)
	add_child(post)
	var wood := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.09
	cy.bottom_radius = 0.11
	cy.height = 1.9
	wood.mesh = cy
	wood.material_override = ArtKit.material(Color(0.52, 0.42, 0.3), "wood")
	wood.position.y = 0.95
	post.add_child(wood)
	var wet := MeshInstance3D.new()
	wet.name = "Wet"
	var wc := CylinderMesh.new()
	wc.top_radius = 0.115
	wc.bottom_radius = 0.12
	wc.height = maxf(HIGH_Y - _post_base, 0.2)
	wet.mesh = wc
	wet.material_override = ArtKit.material(Color(0.28, 0.24, 0.2), "wood")
	wet.position.y = wc.height * 0.5
	post.add_child(wet)
	for m in [["MarkHigh", HIGH_Y], ["MarkLow", LOW_Y + 0.12]]:
		var mark := MeshInstance3D.new()
		mark.name = str(m[0])
		var mb := BoxMesh.new()
		mb.size = Vector3(0.3, 0.04, 0.26)
		mark.mesh = mb
		mark.material_override = ArtKit.material(Color(0.92, 0.9, 0.84), "matte")
		mark.position.y = float(m[1]) - _post_base
		post.add_child(mark)
	_float = MeshInstance3D.new()
	_float.name = "Float"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.12
	tm.outer_radius = 0.2
	(_float as MeshInstance3D).mesh = tm
	(_float as MeshInstance3D).material_override = ArtKit.material(Color(0.78, 0.6, 0.25), "brass")
	post.add_child(_float)


func _build_tracks() -> void:
	# Seal tracks and a trail of shells on the bar: only out at low water.
	_tracks = Node3D.new()
	_tracks.name = "Tracks"
	add_child(_tracks)
	var mat := ArtKit.material(WET_SAND.darkened(0.25), "matte")
	for i in 9:
		var x := -RX * 0.6 + i * RX * 0.15
		var dent := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.16
		cm.bottom_radius = 0.16
		cm.height = 0.02
		dent.mesh = cm
		dent.material_override = mat
		dent.scale = Vector3(1.0, 1.0, 1.8)
		dent.position = Vector3(x, _bar_y(x, 0.0) + 0.005, sin(i * 1.7) * 0.35)
		_tracks.add_child(dent)
	for i in 6:
		var shell := ArtKit.prop("shell_scallop" if i % 2 == 0 else "shell_conch", false)
		if shell == null:
			continue
		shell.scene_file_path = ""  # decoration only
		shell.scale = Vector3.ONE * 0.45
		var x := RX * 0.1 + i * 0.7
		var z := -0.4 + _rng.randf_range(-0.3, 0.5)
		shell.position = Vector3(x, _bar_y(x, z), z)
		shell.rotation.y = _rng.randf() * TAU
		_tracks.add_child(shell)


func _build_eiders() -> void:
	var path := "res://assets/creatures/eider/eider.glb"
	if not ResourceLoader.exists(path):
		return
	var scene: PackedScene = load(path)
	for i in EIDERS:
		var e := Node3D.new()
		e.name = "Eider%d" % i
		e.add_to_group("ambient_animal")
		var m := scene.instantiate() as Node3D
		m.scale = Vector3.ONE * 2.0
		e.add_child(m)
		var bandage := m.find_child("Bandage", true, false)
		if bandage is Node3D:
			bandage.visible = false
		var anim := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if anim and anim.has_animation("idle"):
			anim.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
			anim.play("idle")
		e.visible = false
		add_child(e)
		_eiders.append(e)


const FLOOR_SHADER := """
shader_type spatial;
uniform vec4 dry : source_color;
uniform vec4 wet : source_color;
uniform float water_y = 0.1;
uniform float high_y = 1.0;
varying float y;
void vertex() { y = VERTEX.y; }
void fragment() {
	// Wet below the water and up to the last high water's line, drying above.
	float under = 1.0 - smoothstep(water_y - 0.02, water_y + 0.25, y);
	float band = (1.0 - smoothstep(high_y - 0.05, high_y + 0.05, y)) * 0.7;
	// A little grain and ripple marks so it doesn't read as a flat sheet.
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float grain = fract(sin(dot(floor(wp.xz * 9.0), vec2(12.9898, 78.233))) * 43758.5453);
	float ripple = 0.5 + 0.5 * sin(wp.x * 5.0 + sin(wp.z * 1.7) * 1.5);
	vec3 col = mix(dry.rgb, wet.rgb, clamp(max(under, band), 0.0, 1.0)) * (0.93 + 0.07 * grain) * (0.95 + 0.05 * ripple);
	// A pale foam line right at the waterline.
	float foam = 1.0 - smoothstep(0.0, 0.07, abs(y - water_y));
	col = mix(col, vec3(0.93, 0.95, 0.94), foam * 0.7);
	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.35, under);
}
"""

const SHINGLE_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque;
uniform vec4 dry : source_color;
uniform vec4 wet : source_color;
uniform float water_y = 0.1;
uniform float high_y = 1.0;
varying float y;
varying float a;
void vertex() { y = VERTEX.y; a = COLOR.a; }
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Pebbles: cell noise tints.
	vec2 cell = floor(wp.xz * 7.0);
	float h = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	float h2 = fract(sin(dot(floor(wp.xz * 19.0), vec2(39.3468, 11.135))) * 24634.6345);
	// Dark (wet) below the last high water, damp near the waterline.
	float damp = 1.0 - smoothstep(high_y - 0.1, high_y + 0.5, y);
	vec3 col = mix(dry.rgb, wet.rgb, clamp(damp * 0.9 + 0.1, 0.0, 1.0)) * (0.78 + 0.34 * h) * (0.92 + 0.12 * h2);
	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.45, damp);
	ALPHA = a;
}
"""

const WATER_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque;
uniform vec4 tint : source_color;
uniform float rx = 8.0;
uniform float rz = 5.0;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float t = TIME;
	float r = length(vec2(lp.x / rx, lp.z / rz));
	vec2 p = lp.xz;
	float w = sin(dot(p, vec2(1.3, 0.7)) + t * 1.2) + sin(dot(p, vec2(-0.6, 1.5)) - t * 0.9) * 0.7;
	NORMAL = normalize(NORMAL + vec3(w * 0.04, 0.0, w * 0.03));
	ALBEDO = tint.rgb;
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
	// Clear at the shallow edge, fading out where the rim meets it.
	ALPHA = 0.72 * (1.0 - smoothstep(0.86, 1.0, r));
}
"""
