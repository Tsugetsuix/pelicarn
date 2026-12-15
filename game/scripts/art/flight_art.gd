class_name FlightArt
extends RefCounted
## Art for flying Pelicarn, the glider and the winch line (art only, no gameplay).
## The gameplay scripts build simple placeholder nodes first and call one of these
## helpers right after; each one swaps in a model from game/assets/flight/<name>.glb
## (built by tools/art/flight/build.py) or a shader look, keeping every node name,
## pivot and anything code moves. Without the files the placeholders stay.
##
##   FlightArt.swap(holder, "winch")       # named children replaced by the GLB's
##   FlightArt.dress_barrier(b, sea)       # Sky/Barriers/Barrier_<id>
##   FlightArt.dress_stream(node, s)       # Sky/Streams/Stream_<id>
##   FlightArt.dress_updraft(u, height)    # Updrafts/Updraft_*
##   FlightArt.dress_winch_line(line)      # Pelicarn/WinchLine (davit, rope, hook)
##   FlightArt.style_helm(hud, panel, helm)  # helm HUD: brass frame and two dials
##
## Cheap for co-op: materials are shared (one per kind), particle counts are low and
## the one "FlightArtLook" node under Sky keeps barrier/stream colours in step with
## the time of day and sorts the barrier clouds for this machine's camera.

const DIR := "res://assets/flight/%s.glb"
const BARRIER_SHADER := preload("res://shaders/flight_barrier.gdshader")
const STREAM_SHADER := preload("res://shaders/flight_stream.gdshader")
const ROPE_SHADER := preload("res://shaders/flight_rope.gdshader")
const UPDRAFT_SHADER := preload("res://shaders/flight_updraft.gdshader")
const CLOUD_SHADER := preload("res://shaders/look_cloud.gdshader")
const LookScript := preload("res://scripts/art/flight_sky_look.gd")
const GaugesScript := preload("res://scripts/art/flight_helm_gauges.gd")

## Barrier moods per sea: style (shader), wall tint/shade, cloud opacity, flatten,
## cloud light/shade multipliers.
const BARRIER_LOOKS := {
	"greenmantle": {"style": 0, "tint": Color(0.9, 0.94, 0.93, 0.88), "shade": Color(0.6, 0.68, 0.68),
		"opacity": 0.95, "flatten": 0.35, "light": Color(0.94, 0.97, 0.95), "dark": Color(0.62, 0.7, 0.72)},
	"sunspill": {"style": 1, "tint": Color(1.0, 0.88, 0.64, 0.72), "shade": Color(0.96, 0.7, 0.56),
		"opacity": 0.74, "flatten": 1.0, "light": Color(1.0, 0.9, 0.72), "dark": Color(0.9, 0.72, 0.58)},
	"frostcrown": {"style": 2, "tint": Color(0.86, 0.95, 1.0, 0.8), "shade": Color(0.55, 0.7, 0.88),
		"opacity": 0.85, "flatten": 0.8, "light": Color(0.9, 0.96, 1.0), "dark": Color(0.6, 0.72, 0.9)},
	"skyreach": {"style": 3, "tint": Color(0.74, 0.74, 0.88, 0.94), "shade": Color(0.27, 0.27, 0.4),
		"opacity": 0.97, "flatten": 0.0, "light": Color(0.82, 0.82, 0.92), "dark": Color(0.4, 0.4, 0.54)},
}

static var _mats: Dictionary = {}
## Barrier cloud banks for sorting: [{node, pos, size, custom}]
static var banks: Array = []


static func has(file: String) -> bool:
	return ResourceLoader.exists(DIR % file)


static func model(file: String) -> Node3D:
	if not has(file):
		return null
	var scene := load(DIR % file) as PackedScene
	return scene.instantiate() as Node3D if scene else null


## Replaces `holder`'s children that share a name with the model's top nodes (same
## place in the child list) and adds the rest. Returns false when there's no model.
static func swap(holder: Node, file: String) -> bool:
	var m := model(file)
	if m == null or holder == null:
		return false
	for c in m.get_children():
		var xf: Transform3D = (c as Node3D).transform if c is Node3D else Transform3D.IDENTITY
		m.remove_child(c)
		var old := holder.get_node_or_null(NodePath(String(c.name)))
		if old:
			var idx := old.get_index()
			holder.remove_child(old)
			old.free()
			holder.add_child(c)
			holder.move_child(c, idx)
		else:
			holder.add_child(c)
		if c is Node3D:
			(c as Node3D).transform = xf
	m.free()
	return true


static func _shared(key: String, make_fn: Callable) -> Material:
	if not _mats.has(key):
		_mats[key] = make_fn.call()
	return _mats[key]


## Every shared material that should fade into the haze and follow the daylight.
static func materials() -> Dictionary:
	return _mats


# --- Barriers ------------------------------------------------------------------------

static func dress_barrier(b: Node3D, sea: String, radius: float = 230.0) -> void:
	var look: Dictionary = BARRIER_LOOKS.get(sea, BARRIER_LOOKS.greenmantle)
	var style: int = look.style
	var wall := b.get_node_or_null("Wall") as MeshInstance3D
	if wall:
		wall.material_override = _shared("wall|" + sea, func() -> Material:
			var m := ShaderMaterial.new()
			m.shader = BARRIER_SHADER
			m.set_shader_parameter("style", style)
			m.set_shader_parameter("tint", look.tint)
			m.set_shader_parameter("shade", look.shade)
			m.set_shader_parameter("haze_enabled", true)
			return m)
	for c in b.get_children():
		if String(c.name).begins_with("Puff"):
			c.free()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(b.name))
	var pos := PackedVector3Array()
	var size := PackedVector2Array()
	var custom: Array = []
	var add := func(p: Vector3, s: Vector2, bias: float) -> void:
		pos.append(p)
		size.append(s)
		custom.append(Color(rng.randf(), bias, 0, 0))
	var ring := func(count: int, y0: float, y1: float, s0: float, s1: float, squash: float, jitter: float, bias: float) -> void:
		for i in count:
			var ang := TAU * (i + rng.randf_range(-0.35, 0.35)) / count
			var r := radius + rng.randf_range(-jitter, jitter)
			var s := rng.randf_range(s0, s1)
			add.call(Vector3(cos(ang) * r, rng.randf_range(y0, y1), sin(ang) * r), Vector2(s, s * squash), bias)
	match style:
		0:  # Mistbank: a thick low bank with a softer upper row.
			ring.call(34, 14.0, 34.0, 80.0, 110.0, 0.7, 14.0, 0.6)
			ring.call(26, 48.0, 78.0, 70.0, 95.0, 0.75, 18.0, 0.25)
		1:  # Stillwater: long flat sheets lying on the sea.
			ring.call(30, 3.0, 12.0, 130.0, 170.0, 0.26, 10.0, 0.5)
			ring.call(16, 18.0, 30.0, 110.0, 150.0, 0.18, 20.0, 0.2)
		2:  # Ice Gate: cold mist round the foot of the ice.
			ring.call(30, 4.0, 18.0, 70.0, 95.0, 0.42, 22.0, 0.5)
		_:  # Cloudwall: a tower of storm cloud with an anvil on top.
			ring.call(30, 20.0, 45.0, 100.0, 130.0, 0.8, 12.0, 0.9)
			ring.call(28, 70.0, 100.0, 100.0, 140.0, 0.85, 14.0, 0.6)
			ring.call(26, 125.0, 160.0, 95.0, 130.0, 0.85, 16.0, 0.35)
			ring.call(22, 185.0, 215.0, 120.0, 170.0, 0.45, 26.0, 0.1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	mm.mesh = quad
	mm.instance_count = pos.size()
	var ext := Vector3(radius + 120.0, 300.0, radius + 120.0)
	mm.custom_aabb = AABB(Vector3(-ext.x, -60.0, -ext.z), Vector3(ext.x * 2.0, 360.0, ext.z * 2.0))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Clouds"
	mmi.multimesh = mm
	mmi.material_override = _shared("cloud|" + sea, func() -> Material:
		var m := ShaderMaterial.new()
		m.shader = CLOUD_SHADER
		m.set_shader_parameter("opacity", look.opacity)
		m.set_shader_parameter("flatten", look.flatten)
		m.set_shader_parameter("soft_depth", 10.0)
		m.set_shader_parameter("haze_enabled", true)
		m.set_meta("light_mul", look.light)
		m.set_meta("dark_mul", look.dark)
		return m)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mmi.visibility_range_end = 2200.0
	b.add_child(mmi)
	var bank := {"node": mmi, "pos": pos, "size": size, "custom": custom}
	banks.append(bank)
	write_bank(bank, Vector3(0, 2000, 0), true)
	if style == 2:
		_ice_shards(b, radius, rng)
	_ensure_look(b)


## Writes a barrier bank's puffs back to front as seen from `cam` (world position).
static func write_bank(bank: Dictionary, cam: Vector3, local := false) -> void:
	var raw: Variant = bank.get("node")
	if not is_instance_valid(raw):
		return
	var mmi := raw as MultiMeshInstance3D
	if mmi == null:
		return
	var mm := mmi.multimesh
	var pos: PackedVector3Array = bank.pos
	var lc: Vector3 = cam if local else mmi.global_transform.affine_inverse() * cam
	var order := range(pos.size())
	order.sort_custom(func(i, j): return pos[i].distance_squared_to(lc) > pos[j].distance_squared_to(lc))
	for k in order.size():
		var i: int = order[k]
		var s: Vector2 = bank.size[i]
		mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(s.x, s.y, 1.0)), pos[i]))
		mm.set_instance_custom_data(k, bank.custom[i])


static func _ice_shards(b: Node3D, radius: float, rng: RandomNumberGenerator) -> void:
	var src := model("ice_shards")
	if src == null:
		return
	var mi := src.find_child("Shards", true, false) as MeshInstance3D
	var mesh: Mesh = mi.mesh if mi else null
	src.free()
	if mesh == null:
		return
	var count := 64
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		var ang := TAU * (i + rng.randf_range(-0.4, 0.4)) / count
		var r := radius + rng.randf_range(-26.0, 22.0)
		var s := rng.randf_range(16.0, 46.0)
		var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(s, s * rng.randf_range(1.0, 1.9), s))
		basis = Basis(Vector3(cos(ang + PI / 2.0), 0, sin(ang + PI / 2.0)), rng.randf_range(-0.25, 0.25)) * basis
		mm.set_instance_transform(i, Transform3D(basis, Vector3(cos(ang) * r, rng.randf_range(-6.0, 2.0), sin(ang) * r)))
	var ice := MultiMeshInstance3D.new()
	ice.name = "Ice"
	ice.multimesh = mm
	ice.material_override = _shared("ice", func() -> Material:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.74, 0.9, 0.98)
		m.roughness = 0.2
		m.metallic_specular = 0.8
		m.rim_enabled = true
		m.rim = 0.7
		m.rim_tint = 0.2
		m.emission_enabled = true
		m.emission = Color(0.3, 0.5, 0.7)
		m.emission_energy_multiplier = 0.35
		return m)
	ice.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ice.visibility_range_end = 2200.0
	b.add_child(ice)


## The one look keeper under Sky (colours by time of day, cloud sorting).
static func _ensure_look(b: Node3D) -> void:
	var sky := b.get_parent().get_parent() if b.get_parent() else null
	if sky == null or sky.has_node("FlightArtLook"):
		return
	var keeper := Node.new()
	keeper.set_script(LookScript)
	keeper.name = "FlightArtLook"
	sky.add_child(keeper)


# --- Wind streams --------------------------------------------------------------------

## Round 7 (item 5): air ribbons shown per stream (of the five sky.gd builds) and
## leaves riding each stream (was 5 rolled ribbons and 36 leaves: rows of white
## spirals over the sea).
const STREAM_RIBBONS := 2
const STREAM_MOTES := 12

static func dress_stream(node: Node3D, s: Dictionary) -> void:
	var from: Vector3 = s.from
	var to: Vector3 = s.to
	var length := from.distance_to(to)
	var width: float = s.width
	var mat := _shared("stream", func() -> Material:
		var m := ShaderMaterial.new()
		m.shader = STREAM_SHADER
		m.set_shader_parameter("haze_enabled", true)
		return m)
	var fwd := (to - from).normalized()
	var along := Basis.looking_at(-fwd, Vector3.UP)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(s.get("id", "")) + "|look")
	var n := 0
	for c in node.get_children():
		var ribbon := c as MeshInstance3D
		if ribbon == null or not String(ribbon.name).begins_with("Ribbon"):
			continue
		# Round 7 (item 5): only STREAM_RIBBONS of them show (the rest stay as
		# hidden placeholders so the node names hold), each its own seed,
		# strength, width and roll, so streams don't repeat one another.
		if n >= STREAM_RIBBONS:
			ribbon.visible = false
			n += 1
			continue
		var old := ribbon.mesh as PlaneMesh
		var plane := PlaneMesh.new()
		plane.size = Vector2(old.size.x * rng.randf_range(2.0, 3.0), old.size.y) if old else Vector2(10.0, length)
		plane.subdivide_depth = clampi(int(length / 8.0), 4, 64)
		ribbon.mesh = plane
		ribbon.material_override = mat
		ribbon.set_instance_shader_parameter("ribbon_seed", rng.randf())
		ribbon.set_instance_shader_parameter("ribbon_alpha", rng.randf_range(0.55, 1.0))
		ribbon.basis = along * Basis(Vector3(0, 0, 1), rng.randf_range(-0.7, 0.7) + n * 1.9)
		ribbon.position += Vector3(0, rng.randf_range(-0.15, 0.15) * width, 0)
		n += 1
	# Leaves and feathers riding the stream.
	var motes := GPUParticles3D.new()
	motes.name = "Motes"
	var speed: float = float(s.get("strength", 14.0))
	motes.amount = STREAM_MOTES
	motes.lifetime = clampf(length / speed, 3.0, 9.0)
	motes.preprocess = motes.lifetime
	motes.randomness = 0.4
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motes.visibility_range_end = 260.0
	motes.visibility_aabb = AABB(Vector3(-width, -width, -length * 0.6), Vector3(width * 2.0, width * 2.0, length * 1.2))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(width * 0.3, width * 0.2, length * 0.45)
	pm.direction = Vector3(0, 0, 1)
	pm.spread = 4.0
	pm.gravity = Vector3.ZERO
	pm.initial_velocity_min = speed * 0.7
	pm.initial_velocity_max = speed * 1.0
	pm.angular_velocity_min = -160.0
	pm.angular_velocity_max = 160.0
	pm.scale_min = 0.7
	pm.scale_max = 1.3
	pm.turbulence_enabled = false
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.15, 0.85, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	var tints := Gradient.new()
	tints.offsets = PackedFloat32Array([0.0, 0.3, 0.55, 0.75, 1.0])
	tints.colors = PackedColorArray([Color("8cc456"), Color("e8a33c"), Color("d9673a"), Color("fbf6ea"), Color("fbf6ea")])
	tints.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var tt := GradientTexture1D.new()
	tt.gradient = tints
	pm.color_initial_ramp = tt
	motes.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(1.4, 1.4)
	quad.material = FxKit.sprite_material("leaf", true, 1.0, true, 0.0, 0.6)
	motes.draw_pass_1 = quad
	motes.transform = Transform3D(Basis.looking_at(-fwd, Vector3.UP), (from + to) * 0.5)
	node.add_child(motes)
	_ensure_look(node)


# --- Updrafts ------------------------------------------------------------------------

static func dress_updraft(u: Node3D, height: float) -> void:
	var radius := float(u.get("radius")) if u.get("radius") != null else 7.0
	var column := u.get_node_or_null("Column") as MeshInstance3D
	if column:
		column.material_override = _shared("updraft_column", func() -> Material:
			var m := ShaderMaterial.new()
			m.shader = UPDRAFT_SHADER
			m.set_shader_parameter("mode", 0)
			m.set_shader_parameter("strength", 0.3)
			m.set_shader_parameter("haze_enabled", true)
			return m)
	var swirl := u.get_node_or_null("Swirl") as MeshInstance3D
	if swirl:
		var disc := PlaneMesh.new()
		disc.size = Vector2(radius * 2.2, radius * 2.2)
		swirl.mesh = disc
		swirl.scale = Vector3.ONE
		swirl.position.y = 0.35
		swirl.material_override = _shared("updraft_swirl", func() -> Material:
			var m := ShaderMaterial.new()
			m.shader = UPDRAFT_SHADER
			m.set_shader_parameter("mode", 1)
			m.set_shader_parameter("strength", 0.35)
			m.set_shader_parameter("haze_enabled", true)
			return m)
	# A few warm leaves lifted round and round up the column.
	var motes := GPUParticles3D.new()
	motes.name = "Motes"
	motes.amount = 5  # round 7: was 12
	motes.lifetime = 5.0
	motes.preprocess = 5.0
	motes.randomness = 0.5
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motes.visibility_range_end = 400.0
	motes.visibility_aabb = AABB(Vector3(-radius - 2, -1, -radius - 2), Vector3(radius * 2 + 4, height + 4, radius * 2 + 4))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = radius * 0.65
	pm.emission_ring_inner_radius = radius * 0.3
	pm.emission_ring_height = 2.0
	pm.direction = Vector3.UP
	pm.spread = 10.0
	pm.gravity = Vector3.ZERO
	pm.initial_velocity_min = height / 6.0
	pm.initial_velocity_max = height / 4.5
	pm.tangential_accel_min = 2.5
	pm.tangential_accel_max = 4.0
	pm.angular_velocity_min = -200.0
	pm.angular_velocity_max = 200.0
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.12, 0.8, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	var tints := Gradient.new()
	tints.offsets = PackedFloat32Array([0.0, 0.4, 0.75])
	tints.colors = PackedColorArray([Color("e8a33c"), Color("d9673a"), Color("9cc95a")])
	tints.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var tt := GradientTexture1D.new()
	tt.gradient = tints
	pm.color_initial_ramp = tt
	motes.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.55, 0.55)
	quad.material = FxKit.sprite_material("leaf", true, 1.0, true, 0.0, 0.6)
	motes.draw_pass_1 = quad
	u.add_child(motes)


# --- Winch line ----------------------------------------------------------------------

static func dress_winch_line(line: Node3D) -> void:
	swap(line.get_node_or_null("Davit"), "davit")
	swap(line.get_node_or_null("RopeEnd"), "hook")
	var rope := line.get_node_or_null("Rope") as MeshInstance3D
	if rope:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.05
		cyl.bottom_radius = 0.05
		cyl.height = 1.0
		cyl.radial_segments = 8
		cyl.rings = 1
		rope.mesh = cyl
		rope.material_override = _shared("rope", func() -> Material:
			var m := ShaderMaterial.new()
			m.shader = ROPE_SHADER
			return m)


# --- Helm HUD ------------------------------------------------------------------------

## Dark wood panel with a brass frame, plus a compass and an engine telegraph either
## side of it (they read the helm; behaviour stays in helm_control.gd).
static func style_helm(hud: CanvasLayer, panel: PanelContainer, helm: Node) -> void:
	if panel == null:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.15, 0.09, 0.05, 0.86)
	sb.border_color = Color(0.86, 0.66, 0.3)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 8
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	sb.anti_aliasing = true
	panel.add_theme_stylebox_override("panel", sb)
	if hud == null:
		return
	var gauges := Control.new()
	gauges.set_script(GaugesScript)
	gauges.name = "HelmGauges"
	gauges.set("panel", panel)
	gauges.set("helm", helm)
	hud.add_child(gauges)
