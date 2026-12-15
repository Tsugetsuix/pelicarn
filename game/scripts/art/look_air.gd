class_name LookAir
extends Node3D
## The air between the islands (art only, no gameplay). Added by day_night.gd:
##   LookAir.attach(world_root)
## It draws:
##  - layered distance haze + low sea mist: a full-screen pass (shaders/look_haze.gdshader)
##    plus the same haze inside the sea and the cloud puffs (shaders/look_haze.gdshaderinc);
##  - cloud banks at the ship's cruising height on the routes between islands (and a few
##    higher ones for scenery): soft camera-facing puffs (shaders/look_cloud.gdshader),
##    one MultiMesh per bank. Flying into one whitens the view (veil) and wisps stream past;
##  - weather (LookWeather): mist banks lying on the sea, drizzle (GPU particles round the
##    camera) with little rings on the sea.
## Everything follows the active camera of this machine (one set per world, not per
## player), so co-op stays cheap. day_night.gd calls apply() every frame with the colours
## of the moment and reads `weather` (the blended mood) to soften its light.
## Turn it all off with LookAir.set_enabled(tree, false).

const HAZE_SHADER := preload("res://shaders/look_haze.gdshader")
const CLOUD_SHADER := preload("res://shaders/look_cloud.gdshader")
const RAIN_SHADER := preload("res://shaders/look_rain.gdshader")

## Pelicarn's cruising height above its anchors (pelicarn_ship.gd cruise_height).
const CRUISE_HEIGHT := 45.0
## Island centres sit this far from their anchor (towards -z), as in LookGrading.
const ANCHOR_OFFSET := Vector3(0, 0, 80)
## No cloud bank closer than this to an island centre (islands stay clear).
const ISLAND_CLEAR := 190.0
const MAX_ROUTE_BANKS := 34
const SCENERY_BANKS := 14
const BANK_PUFFS := 13
const BANK_VIEW := 1500.0
## Round 6 look fix: route banks sit beside the autopilot line, not on it, so the ship
## sails past them at eye level instead of a white wall crossing the deck. Metres from
## the line to the bank centre (a bank reaches about 50-65 m out from its centre).
const ROUTE_BANK_SIDE := Vector2(95.0, 140.0)
## Most a cloud bank whitens the view when the camera is inside one (free flight
## straight into a bank still shows it, just not as a solid white screen).
const VEIL_STRENGTH := 0.7
const MIST_PUFFS := 22
const MIST_RADIUS := 150.0

## Blended weather look (LookWeather.LOOKS keys), read by day_night.gd.
var weather := {"mist": 0.0, "rain": 0.0, "cover": 0.0, "dim": 0.0, "haze": 0.0}
## 0..1: how deep the camera is inside a cloud bank.
var veil := 0.0

var _haze: MeshInstance3D
var _haze_mat: ShaderMaterial
var _cloud_mat: ShaderMaterial
var _mist_mat: ShaderMaterial
var _rain_mat: ShaderMaterial
var _haze_mats: Array[ShaderMaterial] = []
var _banks: Array = []        # [{node, centre, radii, pos: PackedVector3Array, size: PackedVector2Array, custom: Array}]
var _bank_holder: Node3D
var _mist: MultiMeshInstance3D
var _mist_centre := Vector3(INF, 0, INF)
var _rain: GPUParticles3D
var _ripples: GPUParticles3D
var _wisps: GPUParticles3D
var _sort_t := 0.0
var _last_cam := Vector3.ZERO
var _cam_vel := Vector3.ZERO
var _sea_level := 0.0
var _clouds_built := false


static func attach(parent: Node) -> LookAir:
	var existing := parent.get_node_or_null("LookAir") as LookAir
	if existing:
		return existing
	var air := LookAir.new()
	air.name = "LookAir"
	parent.add_child(air)
	return air


static func set_enabled(tree: SceneTree, on: bool) -> void:
	for n in tree.get_nodes_in_group("look_air"):
		(n as LookAir).visible = on
		for m in (n as LookAir)._haze_mats:
			m.set_shader_parameter("haze_enabled", on)


func _init() -> void:
	add_to_group("look_air")
	_haze = MeshInstance3D.new()
	_haze.name = "Haze"
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	quad.flip_faces = true
	_haze.mesh = quad
	_haze_mat = ShaderMaterial.new()
	_haze_mat.shader = HAZE_SHADER
	_haze_mat.render_priority = -2   # just before the sea (-1): sprites drawn later stay crisp
	_haze_mat.set_shader_parameter("haze_enabled", true)
	_haze.material_override = _haze_mat
	_haze.extra_cull_margin = 16384.0
	_haze.ignore_occlusion_culling = true
	_haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_haze.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_haze)
	_haze_mats.append(_haze_mat)

	_cloud_mat = _make_cloud_mat(0.92, 0.0, 8.0)
	_mist_mat = _make_cloud_mat(0.0, 1.0, 5.0)


func _make_cloud_mat(opacity: float, flatten: float, soft: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CLOUD_SHADER
	m.set_shader_parameter("opacity", opacity)
	m.set_shader_parameter("flatten", flatten)
	m.set_shader_parameter("soft_depth", soft)
	m.set_shader_parameter("haze_enabled", true)
	_haze_mats.append(m)
	return m


func _ready() -> void:
	_bank_holder = Node3D.new()
	_bank_holder.name = "CloudBanks"
	add_child(_bank_holder)
	_build_mist()
	_build_rain()
	_build_wisps()
	# Islands add their anchors at start-up; place the cloud banks once they exist.
	for i in 3:
		await get_tree().process_frame
	_build_banks()


## The sea (stylized_water.gdshader) fades into the same haze.
func add_haze_material(m: ShaderMaterial) -> void:
	if m == null or m in _haze_mats:
		return
	m.set_shader_parameter("haze_enabled", visible)
	_haze_mats.append(m)


## Colours and amounts of the moment, from day_night.gd. Keys (all optional):
## haze_near, haze_far, mist_color (Color); haze_density, haze_start, sky_haze, haze_max,
## low_fog (float); cloud_light, cloud_shade, glow (Color); sun_dir (Vector3); daylight (float).
func apply(look: Dictionary) -> void:
	for key in ["haze_near", "haze_far", "mist_color", "haze_density", "haze_start", "haze_max", "low_fog",
			"haze_layering"]:
		if look.has(key):
			for m in _haze_mats:
				m.set_shader_parameter(key, look[key])
	if look.has("sky_haze"):
		_haze_mat.set_shader_parameter("sky_haze", look.sky_haze)
	for m in [_cloud_mat, _mist_mat]:
		if look.has("cloud_light"):
			m.set_shader_parameter("cloud_light", look.cloud_light)
		if look.has("cloud_shade"):
			m.set_shader_parameter("cloud_shade", look.cloud_shade)
		if look.has("glow"):
			m.set_shader_parameter("glow_color", look.glow)
		if look.has("sun_dir"):
			m.set_shader_parameter("sun_direction", look.sun_dir)
	if look.has("cloud_light"):
		var vc := (look.cloud_light as Color).lerp(look.get("haze_far", Color.WHITE), 0.3)
		for m in _haze_mats:
			m.set_shader_parameter("veil_color", vc)
	if look.has("daylight") and _rain_mat:
		_rain_mat.set_shader_parameter("brightness", lerpf(0.32, 1.0, float(look.daylight)))


func _process(delta: float) -> void:
	_blend_weather(delta)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cp := cam.global_position
	if delta > 0.0:
		var v := (cp - _last_cam) / delta
		# Teleports (loading, respawn) are not flights.
		if v.length() > 200.0:
			v = Vector3.ZERO
		_cam_vel = _cam_vel.lerp(v, 1.0 - exp(-delta * 4.0))
	_last_cam = cp

	_update_veil(cp, delta)
	_sort_t -= delta
	if _sort_t <= 0.0:
		_sort_t = 0.25
		_sort_banks(cp)
	_update_mist(cp)
	_update_rain(cp)
	_update_wisps(cp)


# --- Weather ---------------------------------------------------------------

func _blend_weather(delta: float) -> void:
	var tree := get_tree()
	var target: Dictionary = LookWeather.LOOKS.get(LookWeather.get_weather(tree), LookWeather.LOOKS.clear)
	var k := 1.0 if LookWeather.take_snap(tree) else 1.0 - exp(-delta / 6.0)
	for key in weather:
		weather[key] = lerpf(weather[key], target[key], k)


# --- Cloud banks -----------------------------------------------------------

func _island_points() -> Array:
	var out := []
	for a in get_tree().get_nodes_in_group("anchor"):
		if not a is Node3D or a.get("island_id") == null or str(a.get("island_id")) == "":
			continue
		var ap := (a as Node3D).global_position
		out.append({"anchor": ap, "centre": ap - ANCHOR_OFFSET})
	return out


func _clear_of_islands(p: Vector3, islands: Array, clear: float) -> bool:
	for isl in islands:
		var c: Vector3 = isl.centre
		if Vector2(p.x - c.x, p.z - c.z).length() < clear:
			return false
	return true


func _build_banks() -> void:
	if _clouds_built:
		return
	_clouds_built = true
	var islands := _island_points()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7351
	var spots: Array[Vector3] = []
	# Routes: banks on the straight lines the ship flies between anchors, at cruise height.
	var pairs := []
	var routes := []   # every anchor-to-anchor line (the autopilot flies straight)
	for i in islands.size():
		for j in range(i + 1, islands.size()):
			var a: Vector3 = islands[i].anchor
			var b: Vector3 = islands[j].anchor
			var d := Vector2(a.x - b.x, a.z - b.z).length()
			routes.append([d, a, b])
			if d > 260.0 and d < 1150.0:
				pairs.append([d, a, b])
	pairs.sort_custom(func(x, y): return x[0] < y[0])
	for pr in pairs:
		if spots.size() >= MAX_ROUTE_BANKS:
			break
		var a: Vector3 = pr[1]
		var b: Vector3 = pr[2]
		for attempt in 8:
			var t := rng.randf_range(0.3, 0.7)
			var p := a.lerp(b, t)
			var side := Vector3(b.z - a.z, 0, a.x - b.x).normalized()
			p += side * rng.randf_range(ROUTE_BANK_SIDE.x, ROUTE_BANK_SIDE.y) * (1.0 if (spots.size() + attempt) % 2 == 0 else -1.0)
			p.y = lerpf(a.y, b.y, t) + CRUISE_HEIGHT + rng.randf_range(-4.0, 8.0)
			if _clear_of_islands(p, islands, ISLAND_CLEAR) and _far_from(p, spots, 150.0) \
					and _clear_of_routes(p, routes, ROUTE_BANK_SIDE.x * 0.75):
				spots.append(p)
				break
	var route_count := spots.size()
	# Scenery: a few higher banks anywhere over the open sea.
	var tries := 0
	while spots.size() < route_count + SCENERY_BANKS and tries < 200:
		tries += 1
		var p := Vector3(rng.randf_range(-1400, 1400), rng.randf_range(70, 125), rng.randf_range(-1400, 1400))
		if _clear_of_islands(p, islands, ISLAND_CLEAR + 40.0) and _far_from(p, spots, 220.0):
			spots.append(p)
	for i in spots.size():
		_add_bank(spots[i], rng, i >= route_count)


## True when `p` is at least `clear` m (flat) from every autopilot line in `pairs`
## ([length, anchor a, anchor b]), so no route flies through a bank.
func _clear_of_routes(p: Vector3, pairs: Array, clear: float) -> bool:
	var q := Vector2(p.x, p.z)
	for pr in pairs:
		var a := Vector2(pr[1].x, pr[1].z)
		var b := Vector2(pr[2].x, pr[2].z)
		var ab := b - a
		var t := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 0.01), 0.0, 1.0)
		if q.distance_to(a + ab * t) < clear:
			return false
	return true


func _far_from(p: Vector3, spots: Array[Vector3], dist: float) -> bool:
	for s in spots:
		if s.distance_to(p) < dist:
			return false
	return true


func _add_bank(centre: Vector3, rng: RandomNumberGenerator, scenery: bool) -> void:
	var big := 1.25 if scenery else 1.0
	var rx := rng.randf_range(34.0, 52.0) * big
	var rz := rx * rng.randf_range(0.65, 0.95)
	var ry := rng.randf_range(9.0, 13.0) * big
	var pos := PackedVector3Array()
	var size := PackedVector2Array()
	var custom := []
	for i in BANK_PUFFS:
		var a := rng.randf() * TAU
		var rr := sqrt(rng.randf())
		var y := rng.randf_range(-0.35, 1.0)
		# Taller in the middle, flatter towards the rim.
		var p := Vector3(sin(a) * rx * rr, y * ry * (1.0 - rr * 0.55), cos(a) * rz * rr)
		var s := rng.randf_range(20.0, 30.0) * big * (1.15 - rr * 0.35)
		pos.append(p)
		size.append(Vector2(s, s * 0.82))
		custom.append(Color(rng.randf(), clampf(0.45 - y * 0.45, 0.0, 1.0), 0, 0))
	# A wide flat base so the bank sits on a level bottom.
	for i in 3:
		var a := rng.randf() * TAU
		var p := Vector3(sin(a) * rx * 0.35, -ry * 0.45, cos(a) * rz * 0.35)
		var s := rx * rng.randf_range(0.9, 1.2)
		pos.append(p)
		size.append(Vector2(s, s * 0.42))
		custom.append(Color(rng.randf(), 0.8, 0, 0))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	mm.mesh = quad
	mm.instance_count = pos.size()
	var ext := Vector3(rx + 40.0 * big, ry + 30.0 * big, rz + 40.0 * big)
	mm.custom_aabb = AABB(-ext, ext * 2.0)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Bank"
	mmi.multimesh = mm
	mmi.material_override = _cloud_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mmi.visibility_range_end = BANK_VIEW
	_bank_holder.add_child(mmi)
	mmi.global_position = centre
	var bank := {"node": mmi, "centre": centre, "radii": Vector3(rx, ry, rz), "pos": pos, "size": size,
		"custom": custom}
	_banks.append(bank)
	_write_bank(bank, Vector3(centre.x, centre.y + 1000.0, centre.z))


## Writes a bank's puffs back to front as seen from `cam` (transparent puffs in one
## MultiMesh are drawn in instance order).
func _write_bank(bank: Dictionary, cam: Vector3) -> void:
	var raw: Variant = bank.get("node")
	if not is_instance_valid(raw):
		return
	var mm: MultiMesh = (raw as MultiMeshInstance3D).multimesh
	var pos: PackedVector3Array = bank.pos
	var local_cam: Vector3 = cam - bank.centre
	var order := range(pos.size())
	order.sort_custom(func(i, j): return pos[i].distance_squared_to(local_cam) > pos[j].distance_squared_to(local_cam))
	for k in order.size():
		var i: int = order[k]
		var s: Vector2 = bank.size[i]
		mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(s.x, s.y, 1.0)), pos[i]))
		mm.set_instance_custom_data(k, bank.custom[i])


func _sort_banks(cam: Vector3) -> void:
	for bank in _banks:
		if (bank.centre as Vector3).distance_to(cam) < 700.0:
			_write_bank(bank, cam)


func _update_veil(cam: Vector3, delta: float) -> void:
	var v := 0.0
	for bank in _banks:
		var c: Vector3 = bank.centre
		var r: Vector3 = bank.radii
		if absf(cam.x - c.x) > r.x + 40.0 or absf(cam.z - c.z) > r.z + 40.0:
			continue
		var q := (cam - c) / Vector3(r.x + 10.0, r.y + 12.0, r.z + 10.0)
		v = maxf(v, 1.0 - smoothstep(0.45, 1.0, q.length()))
	veil = lerpf(veil, v * VEIL_STRENGTH, 1.0 - exp(-delta * 3.0))
	for m in _haze_mats:
		m.set_shader_parameter("veil", veil)


# --- Mist banks (weather) --------------------------------------------------

func _build_mist() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var quad := QuadMesh.new()
	mm.mesh = quad
	mm.instance_count = MIST_PUFFS
	var e := MIST_RADIUS + 60.0
	mm.custom_aabb = AABB(Vector3(-e, -20, -e), Vector3(e * 2, 50, e * 2))
	var rng := RandomNumberGenerator.new()
	rng.seed = 991
	for i in MIST_PUFFS:
		var a := TAU * (float(i) + rng.randf_range(-0.3, 0.3)) / MIST_PUFFS
		var r := rng.randf_range(28.0, MIST_RADIUS)
		var s := rng.randf_range(30.0, 52.0)
		var p := Vector3(sin(a) * r, rng.randf_range(1.0, 4.0) + s * 0.12, cos(a) * r)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s * 0.32, 1.0)), p))
		mm.set_instance_custom_data(i, Color(rng.randf(), 0.3, 0, 0))
	_mist = MultiMeshInstance3D.new()
	_mist.name = "MistBanks"
	_mist.multimesh = mm
	_mist.material_override = _mist_mat
	_mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mist.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_mist.visible = false
	add_child(_mist)


func _update_mist(cam: Vector3) -> void:
	var m: float = weather.mist
	_mist.visible = m > 0.02
	if not _mist.visible:
		return
	_mist_mat.set_shader_parameter("opacity", m * 0.62)
	# Re-centre on the camera now and then (not every frame, so the banks stay put).
	if Vector2(cam.x - _mist_centre.x, cam.z - _mist_centre.z).length() > 45.0:
		_mist_centre = Vector3(cam.x, _sea_level, cam.z)
		_mist.global_position = _mist_centre


# --- Drizzle ---------------------------------------------------------------

func _build_rain() -> void:
	_rain_mat = ShaderMaterial.new()
	_rain_mat.shader = RAIN_SHADER
	_rain = GPUParticles3D.new()
	_rain.name = "Drizzle"
	_rain.amount = 1400
	_rain.lifetime = 1.1
	_rain.preprocess = 1.0
	_rain.local_coords = false
	_rain.emitting = false
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.visibility_aabb = AABB(Vector3(-26, -30, -26), Vector3(52, 40, 52))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(22, 1, 22)
	pm.direction = Vector3(0.12, -1.0, 0.05)
	pm.spread = 2.0
	pm.initial_velocity_min = 16.0
	pm.initial_velocity_max = 20.0
	pm.gravity = Vector3(0, -2, 0)
	pm.scale_min = 0.7
	pm.scale_max = 1.2
	pm.color = Color(1, 1, 1, 1)
	_rain.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.9)
	q.material = _rain_mat
	_rain.draw_pass_1 = q
	add_child(_rain)

	_ripples = GPUParticles3D.new()
	_ripples.name = "RainRings"
	_ripples.amount = 90
	_ripples.lifetime = 0.7
	_ripples.local_coords = false
	_ripples.emitting = false
	_ripples.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ripples.visibility_aabb = AABB(Vector3(-22, -2, -22), Vector3(44, 4, 44))
	var rm := ParticleProcessMaterial.new()
	rm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	rm.emission_box_extents = Vector3(18, 0, 18)
	rm.gravity = Vector3.ZERO
	rm.initial_velocity_min = 0.0
	rm.initial_velocity_max = 0.0
	rm.scale_min = 0.35
	rm.scale_max = 0.6
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.2))
	sc.add_point(Vector2(1, 1))
	var sct := CurveTexture.new()
	sct.curve = sc
	rm.scale_curve = sct
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	rm.color_ramp = gt
	_ripples.process_material = rm
	var rq := QuadMesh.new()
	rq.size = Vector2(1, 1)
	rq.orientation = PlaneMesh.FACE_Y
	rq.material = FxKit.sprite_material("ring", false, 1.0, false)
	_ripples.draw_pass_1 = rq
	add_child(_ripples)


func _update_rain(cam: Vector3) -> void:
	var r: float = weather.rain
	var on := r > 0.03
	if _rain.emitting != on:
		_rain.emitting = on
		_ripples.emitting = on and cam.y - _sea_level < 40.0
	if not on:
		return
	_rain.amount_ratio = clampf(r, 0.05, 1.0)
	_ripples.amount_ratio = clampf(r, 0.05, 1.0)
	_rain_mat.set_shader_parameter("opacity", 0.5 * clampf(r * 1.5, 0.0, 1.0))
	# Emit ahead of a moving camera so a flying ship never outruns the drizzle.
	var lead := Vector3(_cam_vel.x, 0, _cam_vel.z) * 0.6
	_rain.global_position = cam + Vector3(0, 15, 0) + lead
	_ripples.global_position = Vector3(cam.x, _sea_level + 0.07, cam.z) + lead
	_ripples.emitting = cam.y - _sea_level < 40.0


# --- Wisps when flying -----------------------------------------------------

func _build_wisps() -> void:
	_wisps = GPUParticles3D.new()
	_wisps.name = "Wisps"
	_wisps.amount = 40
	_wisps.lifetime = 2.6
	_wisps.local_coords = false
	_wisps.emitting = false
	_wisps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wisps.visibility_aabb = AABB(Vector3(-40, -20, -40), Vector3(80, 40, 80))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(26, 8, 26)
	pm.direction = Vector3(1, 0, 0.3)
	pm.spread = 20.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.5
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.7
	pm.scale_max = 1.4
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.4), Color(1, 1, 1, 0)])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	_wisps.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(9.0, 2.2)
	q.material = FxKit.sprite_material("wisp", true, 1.0, true, 0.0, 0.0)
	_wisps.draw_pass_1 = q
	add_child(_wisps)


func _update_wisps(cam: Vector3) -> void:
	var speed := Vector2(_cam_vel.x, _cam_vel.z).length()
	var high := cam.y - _sea_level > 22.0
	var near_cloud := clampf(veil * 2.5, 0.0, 1.0)
	var amount := maxf(near_cloud, smoothstep(6.0, 16.0, speed) * 0.45) if high else 0.0
	var on := amount > 0.05
	if _wisps.emitting != on:
		_wisps.emitting = on
	if on:
		_wisps.amount_ratio = clampf(amount, 0.1, 1.0)
		_wisps.global_position = cam + Vector3(_cam_vel.x, 0, _cam_vel.z) * 0.8
