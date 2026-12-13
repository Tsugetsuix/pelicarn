extends Node3D
## Tiny decorative critters around a spot (made by ambient_island.gd):
##   butterfly - fluttering pairs of wings wandering over the grass (daytime)
##   dragonfly - darting and hovering over ponds (daytime)
##   bees      - a buzzing swarm round the hives
##   firefly   - soft glowing specks drifting at night (GPU particles)
##   tumbleweed - rolls right across the island now and then (badlands)

var life: Node3D
var kind := "butterfly"
var count := 6
var radius := 20.0

var _bugs: Array = []
var _t := 0.0
var _mm: MultiMesh
var _weed: Node3D
var _weed_from := Vector3.ZERO
var _weed_to := Vector3.ZERO
var _weed_t := 2.0
var _weed_len := 1.0
var _weed_wait := 0.0
var _ground_timer := 0.0
var _ground_y := 0.0

const WING_COLORS := [Color("ffd23a"), Color("f27ab0"), Color("ffffff"), Color("ff9a3c"), Color("8fd0ff"), Color("c7a6ff")]


func _ready() -> void:
	_t = randf() * 10.0
	match kind:
		"butterfly", "dragonfly":
			for i in count:
				_bugs.append(_make_flier(i))
		"bees":
			_make_bees()
		"firefly":
			_make_fireflies()
			set_process(false)
		"tumbleweed":
			_weed = ArtKit.prop("tumbleweed")
			if _weed:
				add_child(_weed)
				_weed.visible = false
			_weed_wait = randf_range(2.0, 10.0)


# --- Butterflies and dragonflies -------------------------------------------

func _make_flier(i: int) -> Dictionary:
	var dragon := kind == "dragonfly"
	var root := Node3D.new()
	add_child(root)
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.04 if not dragon else 0.045
	cap.height = 0.26 if not dragon else 0.6
	cap.radial_segments = 6
	cap.rings = 1
	body.mesh = cap
	body.rotation.x = PI / 2
	body.material_override = ArtKit.material(Color("3a2e2a") if not dragon else Color("2f9fb0"), "matte")
	root.add_child(body)
	var col: Color = WING_COLORS[(i * 7 + int(radius)) % WING_COLORS.size()]
	var wings := []
	var pairs := 1 if not dragon else 2
	for pair in pairs:
		for side in [-1.0, 1.0]:
			var pivot := Node3D.new()
			pivot.position = Vector3(0, 0.01, -0.06 + pair * 0.1 if dragon else 0.0)
			root.add_child(pivot)
			var w := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(0.3, 0.24) if not dragon else Vector2(0.4, 0.09)
			w.mesh = q
			w.position = Vector3(side * q.size.x * 0.5, 0, 0)
			w.rotation.x = -PI / 2
			var m := ArtKit.material(col if not dragon else Color(0.8, 0.95, 1.0), "canvas")
			w.material_override = m
			w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pivot.add_child(w)
			wings.append([pivot, side])
	for c in root.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).visibility_range_end = 60.0
	var bug := {"node": root, "wings": wings, "target": Vector3.ZERO, "wait": 0.0, "phase": randf() * TAU}
	root.position = _flier_target()
	bug.target = _flier_target()
	return bug


func _flier_target() -> Vector3:
	var a := randf() * TAU
	var r := sqrt(randf()) * radius
	var p := Vector3(sin(a) * r, 0, cos(a) * r)
	var h := randf_range(0.5, 1.8) if kind == "butterfly" else randf_range(0.4, 1.2)
	if life and life.has_method("ground_at"):
		var g: Variant = life.ground_at(global_position + p)
		if g != null:
			return (g as Vector3) - global_position + Vector3.UP * h
	return p + Vector3.UP * h


func _process(delta: float) -> void:
	_t += delta
	match kind:
		"butterfly", "dragonfly":
			_do_fliers(delta)
		"bees":
			_do_bees()
		"tumbleweed":
			_do_weed(delta)


func _do_fliers(delta: float) -> void:
	var dragon := kind == "dragonfly"
	for bug in _bugs:
		var n: Node3D = bug.node
		var to: Vector3 = bug.target - n.position
		var flap := 0.0
		if dragon:
			flap = sin(_t * 60.0 + bug.phase) * 0.35
			if bug.wait > 0.0:
				bug.wait -= delta
				n.position.y += sin(_t * 3.0 + bug.phase) * 0.002
			elif to.length() < 0.2:
				bug.wait = randf_range(0.6, 2.5)
				bug.target = _flier_target() if randf() < 0.5 else n.position + Vector3(randf_range(-2, 2), randf_range(-0.2, 0.3), randf_range(-2, 2))
			else:
				n.position += to.normalized() * minf(6.0 * delta, to.length())
				n.rotation.y = lerp_angle(n.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 12.0))
		else:
			flap = sin(_t * 18.0 + bug.phase) * 1.1
			if to.length() < 0.3:
				bug.target = _flier_target()
			var dir := to.normalized()
			var wobble := Vector3(sin(_t * 2.3 + bug.phase), sin(_t * 5.0 + bug.phase) * 0.8, cos(_t * 1.9 + bug.phase)) * 0.5
			n.position += (dir * 1.2 + wobble) * delta
			n.rotation.y = lerp_angle(n.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 3.0))
		for w in bug.wings:
			(w[0] as Node3D).rotation.z = flap * w[1]


# --- Bees ------------------------------------------------------------------

func _make_bees() -> void:
	var s := SphereMesh.new()
	s.radius = 0.04
	s.height = 0.07
	s.radial_segments = 6
	s.rings = 3
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = s
	_mm.instance_count = count
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _mm
	mmi.material_override = ArtKit.material(Color("ffc21a"), "matte")
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 40.0
	mmi.custom_aabb = AABB(Vector3(-radius - 1, -2, -radius - 1), Vector3(radius * 2 + 2, 4, radius * 2 + 2))
	add_child(mmi)


func _do_bees() -> void:
	for i in count:
		var k := float(i) * 1.7
		var p := Vector3(sin(_t * (1.1 + i * 0.13) + k) * radius, sin(_t * (2.3 + i * 0.07) + k * 2.0) * 0.6,
				cos(_t * (0.9 + i * 0.11) + k * 1.3) * radius * 0.7)
		p += Vector3(sin(_t * 23.0 + k), cos(_t * 19.0 + k), sin(_t * 17.0 + k * 3.0)) * 0.05
		_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1.3, 1, 1)), p))


# --- Fireflies -------------------------------------------------------------

func _make_fireflies() -> void:
	var p := GPUParticles3D.new()
	p.amount = 40
	p.lifetime = 5.0
	p.preprocess = 5.0
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(radius, 1.0, radius)
	m.direction = Vector3(0, 1, 0)
	m.spread = 180.0
	m.initial_velocity_min = 0.05
	m.initial_velocity_max = 0.25
	m.gravity = Vector3.ZERO
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.6
	m.turbulence_noise_scale = 3.0
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 0.5, 0))
	grad.set_color(1, Color(1, 1, 0.5, 0))
	grad.add_point(0.2, Color(0.9, 1.0, 0.45, 1))
	grad.add_point(0.45, Color(0.6, 0.8, 0.3, 0.2))
	grad.add_point(0.7, Color(0.9, 1.0, 0.45, 1))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	m.color_ramp = gt
	p.process_material = m
	var s := SphereMesh.new()
	s.radius = 0.05
	s.height = 0.1
	s.radial_segments = 6
	s.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.6, 1.6, 0.9)
	s.material = mat
	p.draw_pass_1 = s
	p.position = Vector3(0, 1.4, 0)
	p.visibility_aabb = AABB(Vector3(-radius - 2, -2, -radius - 2), Vector3(radius * 2 + 4, 6, radius * 2 + 4))
	p.visibility_range_end = 120.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)


# --- Tumbleweed --------------------------------------------------------------

func _do_weed(delta: float) -> void:
	if _weed == null:
		return
	if _weed_t >= 1.0:
		_weed.visible = false
		_weed_wait -= delta
		if _weed_wait > 0.0:
			return
		_weed_wait = randf_range(8.0, 20.0)
		for i in 8:
			var a := randf() * TAU
			var dir := Vector3(sin(a), 0, cos(a))
			var c := life.global_position if life else global_position
			var from: Vector3 = c - dir * radius + Vector3(0, 1.5, 0)
			var to: Vector3 = c + dir * radius + Vector3(0, 1.5, 0)
			if life == null or life.clear_path(from, to):
				_weed_from = from
				_weed_to = to
				_weed_t = 0.0
				_weed_len = from.distance_to(to) / randf_range(3.5, 5.0)
				_weed.visible = true
				_ground_y = from.y
				break
		return
	_weed_t += delta / _weed_len
	var p := _weed_from.lerp(_weed_to, _weed_t)
	_ground_timer -= delta
	if _ground_timer <= 0.0 and life:
		_ground_timer = 0.3
		var g: Variant = life.ground_at(p)
		if g != null:
			_ground_y = (g as Vector3).y
	p.y = _ground_y + absf(sin(_weed_t * 40.0)) * 0.5
	_weed.global_position = p
	var dir := (_weed_to - _weed_from).normalized()
	_weed.rotate(Vector3(dir.z, 0, -dir.x).normalized(), -delta * 5.0)
