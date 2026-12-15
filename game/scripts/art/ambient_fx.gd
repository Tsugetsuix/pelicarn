extends Node3D
## Small decorative set pieces built in code for ambient_island.gd: laundry
## lines, bunting, lit windows, lamp light and a lighthouse beam.
## The static functions return ready-made nodes (no collision). Nodes made by
## laundry() / bunting() / lighthouse_beam() use this script to sway or spin.

const BEAM_SHADER := preload("res://scenes/art/ambient/light_beam.gdshader")

const CLOTH := [Color("f6f1e4"), Color("e8402a"), Color("6fa8c8"), Color("ffd23a"), Color("f27ab0"), Color("7fae55"),
	Color("2f6f73")]
const FLAGS := [Color("e8402a"), Color("ffd23a"), Color("2f9fb0"), Color("f6f1e4"), Color("f27ab0"), Color("7fae55")]

## Radians per second round Y (lighthouse beam).
var spin := 0.0
## Children named Sway* swing round their local X by this much (radians).
var sway := 0.0
var _t := 0.0
var _swayers: Array = []

static var _quad: QuadMesh


func _ready() -> void:
	_t = randf() * 10.0
	for c in find_children("Sway*", "Node3D", true, false):
		_swayers.append([c, randf() * TAU, randf_range(0.8, 1.3)])
	set_process(spin != 0.0 or not _swayers.is_empty())


func _process(delta: float) -> void:
	_t += delta
	if spin != 0.0:
		rotation.y += spin * delta
	for s in _swayers:
		var n: Node3D = s[0]
		n.rotation.x = sin(_t * 2.2 * s[2] + s[1]) * sway + sin(_t * 5.1 * s[2] + s[1]) * sway * 0.25


static func _new() -> Node3D:
	return load("res://scripts/art/ambient_fx.gd").new()


static func _mesh(mesh: Mesh, mat: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.visibility_range_end = 160.0
	return mi


## Two posts with a sagging line between them and washing pegged on it.
## a, b: ground points (global). The returned node sits at a.
static func laundry(a: Vector3, b: Vector3, pieces: int, rng: RandomNumberGenerator) -> Node3D:
	var root := _new()
	root.name = "Laundry"
	root.sway = 0.28
	var wood := ArtKit.material(Color("8a5a35"), "wood")
	var post := CylinderMesh.new()
	post.top_radius = 0.06
	post.bottom_radius = 0.08
	post.height = 2.3
	post.radial_segments = 6
	post.rings = 1
	var span := b - a
	root.add_child(_mesh(post, wood, Vector3(0, 1.15, 0)))
	root.add_child(_mesh(post, wood, span + Vector3(0, 1.15, 0)))
	var top_a := Vector3(0, 2.2, 0)
	var top_b := span + Vector3(0, 2.2, 0)
	var line_mat := ArtKit.material(Color("efe6d0"), "canvas")
	var segs := 8
	var prev := top_a
	for i in segs:
		var t := float(i + 1) / segs
		var p := top_a.lerp(top_b, t) + Vector3.DOWN * sin(t * PI) * 0.25
		root.add_child(_rope(prev, p, line_mat))
		prev = p
	for i in pieces:
		var t := (i + 0.7) / (pieces + 0.4)
		var hang := top_a.lerp(top_b, t) + Vector3.DOWN * sin(t * PI) * 0.25
		var pivot := Node3D.new()
		pivot.name = "Sway%d" % i
		pivot.position = hang
		var dir := span.normalized()
		pivot.basis = Basis.looking_at(Vector3(dir.z, 0, -dir.x) if absf(dir.y) < 0.9 else Vector3.FORWARD)
		root.add_child(pivot)
		var cloth := BoxMesh.new()
		var w := rng.randf_range(0.45, 0.7)
		var h := rng.randf_range(0.5, 0.85)
		cloth.size = Vector3(w, h, 0.03)
		var col: Color = CLOTH[rng.randi() % CLOTH.size()]
		var mi := _mesh(cloth, ArtKit.material(col, "canvas"), Vector3(0, -h / 2.0, 0))
		mi.basis = Basis(Vector3.UP, PI / 2)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(mi)
		# A stripe on some of them.
		if rng.randf() < 0.4:
			var stripe := BoxMesh.new()
			stripe.size = Vector3(w + 0.01, h * 0.16, 0.04)
			var smi := _mesh(stripe, ArtKit.material(Color("f6f1e4") if col != Color("f6f1e4") else Color("e8402a"), "canvas"),
					Vector3(0, -h * 0.75, 0))
			smi.basis = Basis(Vector3.UP, PI / 2)
			pivot.add_child(smi)
	return root


## A thin rope segment from p to q (local points).
static func _rope(p: Vector3, q: Vector3, mat: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = Vector3(0.025, 0.025, 1.0)
	var mi := _mesh(box, mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var d := q - p
	var up := Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT
	mi.transform = Transform3D(Basis.looking_at(d, up).scaled_local(Vector3(1, 1, d.length())), (p + q) / 2.0)
	return mi


## A string of little triangular flags from a to b (global; node sits at a).
static func bunting(a: Vector3, b: Vector3, seed_i: int) -> Node3D:
	var root := _new()
	root.name = "Bunting"
	root.sway = 0.22
	var span := b - a
	var length := span.length()
	var n := int(length / 0.55)
	var sag := 0.08 * length
	var line_mat := ArtKit.material(Color("efe6d0"), "canvas")
	var prev := Vector3.ZERO
	for i in 8:
		var t := float(i + 1) / 8.0
		var p := span * t + Vector3.DOWN * sin(t * PI) * sag
		root.add_child(_rope(prev, p, line_mat))
		prev = p
	var flag := PrismMesh.new()
	flag.size = Vector3(0.34, 0.42, 0.02)
	var dir := span.normalized()
	for i in n:
		var t := (i + 0.5) / n
		var p := span * t + Vector3.DOWN * sin(t * PI) * sag
		var pivot := Node3D.new()
		pivot.name = "Sway%d" % i
		pivot.position = p
		pivot.basis = Basis.looking_at(Vector3(dir.z, 0, -dir.x))
		root.add_child(pivot)
		var mi := _mesh(flag, ArtKit.material(FLAGS[(i + seed_i) % FLAGS.size()], "canvas"), Vector3(0, -0.21, 0))
		mi.basis = Basis(Vector3.UP, PI / 2) * Basis(Vector3.RIGHT, PI)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(mi)
	return root


## Warm glowing panes over the windows of the harbour houses (shown at night).
## houses: [global transform, two storeys?] of house_a/b/c props. One MultiMesh for all.
static func house_windows(houses: Array, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "LitWindows"
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2(0.7, 0.9)
	var xforms := []
	for h: Array in houses:
		var t: Transform3D = h[0]
		var spots := [[Vector3(-1.6, 1.8, -2.715), 0.0], [Vector3(1.6, 1.8, -2.715), 0.0],
			[Vector3(2.715, 1.8, 0), PI / 2 * -1.0], [Vector3(-2.715, 1.8, 0), PI / 2]]
		if h[1]:
			for x in [-1.2, 1.2]:
				spots.append([Vector3(x, 4.3, -2.715), 0.0])
				spots.append([Vector3(x, 4.3, 2.715), PI])
		for s in spots:
			if rng.randf() < 0.3:
				continue
			# QuadMesh faces +Z; the house front is its -Z side.
			var b := Basis(Vector3.UP, PI + float(s[1]))
			xforms.append(t * Transform3D(b, s[0]))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _quad
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = ArtKit.material(Color("ffcf6e"), "glow")
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 400.0
	root.add_child(mmi)
	return root


## A warm light under a lamp post's lantern (shown at night).
static func lamp_light(_at: Vector3) -> Node3D:
	var l := OmniLight3D.new()
	l.name = "LampLight"
	l.light_color = Color("ffc46b")
	l.light_energy = 1.6
	l.omni_range = 8.0
	l.omni_attenuation = 1.2
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 70.0
	l.distance_fade_length = 20.0
	return l


## Two soft beams sweeping round from the lighthouse lantern (shown at night).
static func lighthouse_beam() -> Node3D:
	var root := _new()
	root.name = "LighthouseBeam"
	root.spin = 0.55
	var mat := ShaderMaterial.new()
	mat.shader = BEAM_SHADER
	var cone := CylinderMesh.new()
	cone.top_radius = 0.5
	cone.bottom_radius = 4.5
	cone.height = 55.0
	cone.radial_segments = 24  # round 7: smooth normals, so the soft sides don't facet
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	for side in [1.0, -1.0]:
		var mi := _mesh(cone, mat)
		mi.visibility_range_end = 900.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Lie the cone down: its narrow top at the lantern, the wide end outwards.
		mi.basis = Basis(Vector3.RIGHT, -PI / 2 * side)
		mi.position = Vector3(0, 0, 27.5 * side)
		root.add_child(mi)
	var glow := OmniLight3D.new()
	glow.light_color = Color("ffe7a0")
	glow.light_energy = 2.0
	glow.omni_range = 12.0
	glow.shadow_enabled = false
	root.add_child(glow)
	return root
