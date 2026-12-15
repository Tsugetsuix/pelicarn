class_name LookGrass
extends Node3D
## Dense, cheap grass near the camera (grounded look, art round 5).
##
## Added once by day_night.gd (`LookGrass.attach(world)`). Every machine draws its
## own grass around its own camera; nothing is synced and nothing is saved.
##
## Where grass grows comes from "grass fields": nodes in group "grass_field" with
##   grass_rect() -> Rect2                 world xz bounds
##   grass_level() -> float                rough world y of the ground
##   grass_grid(origin: Vector2, step: float, n: int) -> Dictionary
##       {"h": PackedFloat32Array (world y), "d": PackedFloat32Array (0..1 density),
##        "c": PackedColorArray (linear colour; alpha = dryness 0 lush .. 1 dune/dry)}
##       for n*n points from `origin` (world xz) every `step` metres; {} = none here.
## Fields: generated islands (island_terrain.gd: meadows, hills, woods; sparse dune
## grass on beaches; none on paths, rock, streets, sand, snow), the expedition
## grounds (expedition_terrain.gd: Redrock, Frostbell, Shell Cay) and GrassField
## nodes in the hand-made island scenes (scripts/art/grass_field.gd).
##
## Drawing: the world is cut into PATCH m squares; squares within `range_m` of the
## camera are built a few per frame (nearest first, BUILD_MS per frame) as one
## MultiMeshInstance3D each (no shadows), thinned with distance through
## visible_instance_count and shrunk into the ground at the far edge by the shader
## (res://shaders/look_grass.gdshader: wind, players push it aside).
##
## Knobs (static, for the settings menu):
##   LookGrass.set_enabled(tree, on)       grass on/off
##   LookGrass.set_density(tree, 0.25..1.5) clumps per m² scale (rebuilds)
##   LookGrass.set_range(tree, 25..90)     draw distance in metres
##   LookGrass.build_all_now(tree)         build everything in range at once (tests)

const SHADER := preload("res://shaders/look_grass.gdshader")
const PATCH := 16.0
const STEP := 1.0
## Clumps per m² at density 1 (before density_scale and patchy thinning).
const DENSITY := 4.5
## Every clump is drawn up to this distance; thinned to LOD_MIN beyond.
const FULL_LOD := 20.0
const LOD_MIN := 0.22
const BUILD_MS := 2.5
const BLADES := 9
## Round 6 look fix: blade height and width ranges in metres (were 0.17-0.36 tall and
## 0.04-0.06 wide: tall dark spikes that hid small animals). Shorter, a little broader.
const BLADE_HEIGHT := Vector2(0.11, 0.24)
const BLADE_WIDTH := Vector2(0.05, 0.075)
## Warm variation across a meadow (round 6): soft patches of straw-dry tips and of
## darker moss green, from a slow noise. 0 = none.
const STRAW_PATCHES := 0.35
const MOSS_PATCHES := 0.25
const MOSS_TINT := Color(0.82, 0.9, 0.62)
## Players that push the grass aside (shader globals pelicarn_push_0..3).
const MAX_PUSH := 4

static var enabled := true
static var density_scale := 1.0
static var range_m := 60.0

var _patches := {}          # Vector2i -> MultiMeshInstance3D (or null when empty)
var _queue: Array = []      # Vector2i, nearest first
var _fields: Array = []
var _fields_timer := 0.0
var _plan_timer := 0.0
var _last_cam := Vector3(INF, INF, INF)
var _mesh: ArrayMesh
var _material: ShaderMaterial
var _noise := FastNoiseLite.new()


static func attach(world: Node) -> LookGrass:
	var existing := world.get_node_or_null("LookGrass") as LookGrass
	if existing:
		return existing
	var g := LookGrass.new()
	g.name = "LookGrass"
	world.add_child(g)
	return g


static func set_enabled(tree: SceneTree, on: bool) -> void:
	enabled = on
	for n in tree.get_nodes_in_group("look_grass"):
		(n as LookGrass).visible = on


static func set_density(tree: SceneTree, scale: float) -> void:
	density_scale = clampf(scale, 0.0, 2.0)
	for n in tree.get_nodes_in_group("look_grass"):
		(n as LookGrass).rebuild()


static func set_range(_tree: SceneTree, metres: float) -> void:
	range_m = clampf(metres, 15.0, 120.0)
	RenderingServer.global_shader_parameter_set("pelicarn_grass_range", range_m)


static func build_all_now(tree: SceneTree) -> void:
	for n in tree.get_nodes_in_group("look_grass"):
		var g := n as LookGrass
		g._fields_timer = 0.0
		g._plan_timer = 0.0
		g._last_cam = Vector3(INF, INF, INF)
		g._process(0.0)
		while not g._queue.is_empty():
			g._build(g._queue.pop_front())
		g._update_lod(g._camera_pos())


func _ready() -> void:
	add_to_group("look_grass")
	visible = enabled
	_noise.frequency = 0.045
	_noise.seed = 77
	_mesh = _clump_mesh()
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_mesh.surface_set_material(0, _material)
	RenderingServer.global_shader_parameter_set("pelicarn_grass_range", range_m)


func rebuild() -> void:
	for k in _patches:
		var mi: Node = _patches[k]
		if mi:
			mi.queue_free()
	_patches.clear()
	_queue.clear()
	_last_cam = Vector3(INF, INF, INF)


func _camera_pos() -> Vector3:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return cam.global_position if cam else Vector3(INF, INF, INF)


func _process(delta: float) -> void:
	_update_push()
	if not enabled:
		return
	var cp := _camera_pos()
	if cp.x == INF:
		return
	_fields_timer -= delta
	if _fields_timer <= 0.0:
		_fields_timer = 2.0
		_fields = get_tree().get_nodes_in_group("grass_field")
	_plan_timer -= delta
	if _plan_timer <= 0.0 or cp.distance_to(_last_cam) > 6.0:
		_plan_timer = 0.3
		if cp.distance_to(_last_cam) > 2.0:
			_plan(cp)
			_last_cam = cp
		_update_lod(cp)
	if _queue.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	while not _queue.is_empty() and Time.get_ticks_usec() - t0 < BUILD_MS * 1000.0:
		_build(_queue.pop_front())


## Which patches should exist around the camera; drop the far ones.
func _plan(cp: Vector3) -> void:
	var want := {}
	var cp2 := Vector2(cp.x, cp.z)
	for f in _fields:
		if not is_instance_valid(f) or not f.is_inside_tree():
			continue
		var dy: float = absf(cp.y - float(f.grass_level()))
		if dy > range_m:
			continue
		var reach := sqrt(maxf(range_m * range_m - dy * dy * 0.5, 0.0)) + PATCH * 0.71
		var rect: Rect2 = f.grass_rect()
		var view := Rect2(cp2 - Vector2(reach, reach), Vector2(reach, reach) * 2.0)
		if not rect.intersects(view):
			continue
		var r := rect.intersection(view)
		for pz in range(floori(r.position.y / PATCH), floori(r.end.y / PATCH) + 1):
			for px in range(floori(r.position.x / PATCH), floori(r.end.x / PATCH) + 1):
				var c := Vector2((px + 0.5) * PATCH, (pz + 0.5) * PATCH)
				var d := c.distance_to(cp2)
				if d < reach:
					want[Vector2i(px, pz)] = d
	for k in _patches.keys():
		if not want.has(k):
			var mi: Node = _patches[k]
			if mi:
				mi.queue_free()
			_patches.erase(k)
	var missing: Array = []
	for k in want:
		if not _patches.has(k):
			missing.append(k)
	missing.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return want[a] < want[b])
	_queue = missing


func _update_lod(cp: Vector3) -> void:
	for k in _patches:
		var mi := _patches[k] as MultiMeshInstance3D
		if mi == null:
			continue
		var c := mi.global_position + Vector3(PATCH * 0.5, 0.0, PATCH * 0.5)
		var d := maxf(Vector2(c.x - cp.x, c.z - cp.z).length() - PATCH * 0.5, 0.0)
		d = Vector2(d, c.y - cp.y).length()
		var f := 1.0 - smoothstep(FULL_LOD, range_m, d) * (1.0 - LOD_MIN)
		var mm := mi.multimesh
		mm.visible_instance_count = int(mm.instance_count * f) if f < 0.999 else -1


func _update_push() -> void:
	var i := 0
	for p in get_tree().get_nodes_in_group("player"):
		if i >= MAX_PUSH:
			break
		var n3 := p as Node3D
		if n3 == null or not n3.is_inside_tree():
			continue
		var pos := n3.global_position
		RenderingServer.global_shader_parameter_set("pelicarn_push_%d" % i, Vector4(pos.x, pos.y, pos.z, 0.9))
		i += 1
	while i < MAX_PUSH:
		RenderingServer.global_shader_parameter_set("pelicarn_push_%d" % i, Vector4(0, -1000, 0, 0))
		i += 1


func _build(key: Vector2i) -> void:
	if _patches.has(key):
		return
	var origin := Vector2(key.x * PATCH, key.y * PATCH)
	var n := int(PATCH / STEP) + 1
	var grid := {}
	var rect := Rect2(origin, Vector2(PATCH, PATCH))
	for f in _fields:
		if not is_instance_valid(f) or not (f.grass_rect() as Rect2).intersects(rect):
			continue
		var g: Dictionary = f.grass_grid(origin, STEP, n)
		if g.is_empty():
			continue
		if grid.is_empty():
			grid = g
		else:
			# Two fields over one patch: keep the denser one per point.
			var gd: PackedFloat32Array = grid.d
			var gh: PackedFloat32Array = grid.h
			var gc: PackedColorArray = grid.c
			var nd: PackedFloat32Array = g.d
			for i in nd.size():
				if nd[i] > gd[i]:
					gd[i] = nd[i]
					gh[i] = (g.h as PackedFloat32Array)[i]
					gc[i] = (g.c as PackedColorArray)[i]
			grid = {"d": gd, "h": gh, "c": gc}
	if grid.is_empty():
		_patches[key] = null
		return
	var dens: PackedFloat32Array = grid.d
	var hs: PackedFloat32Array = grid.h
	var cs: PackedColorArray = grid.c
	# Patchy meadows: bare and thick spots from a soft noise (dune grass stays sparse).
	var any := false
	for j in n:
		for i in n:
			var idx := j * n + i
			if dens[idx] <= 0.0:
				continue
			any = true
			var nv := _noise.get_noise_2d(origin.x + i * STEP, origin.y + j * STEP)
			if cs[idx].a < 0.6:
				dens[idx] *= lerpf(0.35, 1.0, smoothstep(-0.45, 0.2, nv))
			else:
				# Dune grass grows in loose clumps with bare sand between.
				var nv2 := _noise.get_noise_2d((origin.x + i * STEP) * 3.1 + 500.0, (origin.y + j * STEP) * 3.1)
				dens[idx] *= smoothstep(0.05, 0.45, nv2) * 2.5
	if not any:
		_patches[key] = null
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var tries := int(PATCH * PATCH * DENSITY * density_scale)
	var buf := PackedFloat32Array()
	buf.resize(tries * 16)
	var count := 0
	var y0 := INF
	var y1 := -INF
	for t in tries:
		var lx := rng.randf() * PATCH
		var lz := rng.randf() * PATCH
		var fx := lx / STEP
		var fz := lz / STEP
		var i := mini(int(fx), n - 2)
		var j := mini(int(fz), n - 2)
		fx -= i
		fz -= j
		var i00 := j * n + i
		var d := lerpf(lerpf(dens[i00], dens[i00 + 1], fx), lerpf(dens[i00 + n], dens[i00 + n + 1], fx), fz)
		if d <= 0.02 or rng.randf() > d:
			continue
		var h := lerpf(lerpf(hs[i00], hs[i00 + 1], fx), lerpf(hs[i00 + n], hs[i00 + n + 1], fx), fz)
		# Next to a step (a rock, a kerb, the edge of the ground) only where the corners agree.
		if minf(minf(dens[i00], dens[i00 + 1]), minf(dens[i00 + n], dens[i00 + n + 1])) <= 0.0:
			var hmin := minf(minf(hs[i00], hs[i00 + 1]), minf(hs[i00 + n], hs[i00 + n + 1]))
			var hmax := maxf(maxf(hs[i00], hs[i00 + 1]), maxf(hs[i00 + n], hs[i00 + n + 1]))
			if hmax - hmin > 0.35:
				continue
		var col: Color = cs[i00 + (n if fz > 0.5 else 0) + (1 if fx > 0.5 else 0)]
		var dry := col.a
		var s := rng.randf_range(0.75, 1.2) * lerpf(0.72, 1.08, d) * lerpf(1.0, 1.45, dry)
		var hs_y := s * rng.randf_range(0.85, 1.2)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, hs_y, s))
		var o := count * 16
		buf[o] = b.x.x
		buf[o + 1] = b.y.x
		buf[o + 2] = b.z.x
		buf[o + 3] = lx
		buf[o + 4] = b.x.y
		buf[o + 5] = b.y.y
		buf[o + 6] = b.z.y
		buf[o + 7] = h - 0.03
		buf[o + 8] = b.x.z
		buf[o + 9] = b.y.z
		buf[o + 10] = b.z.z
		buf[o + 11] = lz
		var tone := rng.randf_range(0.88, 1.1)
		# Slow straw / moss patches (lush meadows only; dune grass is dry already).
		var wx := origin.x + lx
		var wz := origin.y + lz
		var straw := 0.0
		if dry < 0.6:
			var pv := _noise.get_noise_2d(wx * 0.6 + 900.0, wz * 0.6 - 300.0)
			straw = smoothstep(0.05, 0.45, pv) * STRAW_PATCHES
			var mv := smoothstep(0.1, 0.5, -pv) * MOSS_PATCHES
			col = Color(col.r * lerpf(1.0, MOSS_TINT.r, mv), col.g * lerpf(1.0, MOSS_TINT.g, mv), col.b * lerpf(1.0, MOSS_TINT.b, mv), col.a)
		buf[o + 12] = col.r * tone
		buf[o + 13] = col.g * tone
		buf[o + 14] = col.b * tone
		buf[o + 15] = clampf(dry + straw + rng.randf_range(-0.12, 0.12), 0.0, 1.0)
		y0 = minf(y0, h)
		y1 = maxf(y1, h)
		count += 1
	if count == 0:
		_patches[key] = null
		return
	buf.resize(count * 16)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _mesh
	mm.instance_count = count
	mm.buffer = buf
	mm.custom_aabb = AABB(Vector3(-1.0, y0 - 1.0, -1.0), Vector3(PATCH + 2.0, y1 - y0 + 2.5, PATCH + 2.0))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Grass_%d_%d" % [key.x, key.y]
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.add_to_group("no_toon")
	add_child(mi)
	mi.global_position = Vector3(origin.x, 0.0, origin.y)
	_patches[key] = mi


## A clump of BLADES tapered, slightly curved blades (UV.y = 0 root .. 1 tip,
## UV.x = which side of the blade).
static func _clump_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for b in BLADES:
		var a := rng.randf() * TAU
		var off := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.16)
		var facing := rng.randf() * TAU
		var side := Vector3(cos(facing), 0, sin(facing))
		var lean_dir := Vector3(-side.z, 0, side.x) * rng.randf_range(-1.0, 1.0) + off.normalized() * 0.6
		var h := rng.randf_range(BLADE_HEIGHT.x, BLADE_HEIGHT.y)
		var w := rng.randf_range(BLADE_WIDTH.x, BLADE_WIDTH.y)
		var pts := []
		for i in 3:
			var f := i / 2.0
			var c := off + Vector3(0, f * h, 0) + lean_dir * (f * f) * h * 0.45
			var ww := w * (1.0 - f * 0.75)
			pts.append([c - side * ww * 0.5, c + side * ww * 0.5, f])
		var nrm := side.cross(Vector3.UP).normalized()
		var tip: Vector3 = (pts[2][0] + pts[2][1]) * 0.5 + lean_dir * h * 0.08
		var tris := [
			[pts[0][0], 0.0, 0.0], [pts[0][1], 1.0, 0.0], [pts[1][1], 1.0, 0.5],
			[pts[0][0], 0.0, 0.0], [pts[1][1], 1.0, 0.5], [pts[1][0], 0.0, 0.5],
			[pts[1][0], 0.0, 0.5], [pts[1][1], 1.0, 0.5], [tip, 0.5, 1.0],
		]
		for v in tris:
			st.set_normal(nrm)
			st.set_uv(Vector2(v[1], v[2]))
			st.add_vertex(v[0])
	return st.commit()
