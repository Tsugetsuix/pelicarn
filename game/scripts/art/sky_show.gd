extends Node3D
## Sky moments for the daily happenings (looks only, every machine): a
## rainbow, shooting stars and northern lights. Built under the world root by
## the Happenings autoload as "SkyShow"; it reads Happenings.active_event()
## and follows this machine's camera, so it never needs syncing.
##
## Art can restyle the nodes: SkyShow/Rainbow (one arc mesh, shader below),
## SkyShow/Meteors/Meteor<n> (thin streaks), SkyShow/Aurora/Curtain<n>.

const RAINBOW_DISTANCE := 760.0
const RAINBOW_RADIUS := 430.0
const RAINBOW_WIDTH := 34.0
const METEOR_DISTANCE := 620.0
const METEOR_COUNT := 5
const AURORA_DISTANCE := 820.0

const RAINBOW_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform float fade = 0.0;
vec3 band(float t) {
	// t: 0 outer (red) .. 1 inner (violet)
	vec3 c = vec3(1.0, 0.25, 0.2);
	c = mix(c, vec3(1.0, 0.62, 0.15), smoothstep(0.0, 0.2, t));
	c = mix(c, vec3(0.98, 0.95, 0.3), smoothstep(0.18, 0.38, t));
	c = mix(c, vec3(0.3, 0.9, 0.35), smoothstep(0.36, 0.56, t));
	c = mix(c, vec3(0.25, 0.55, 1.0), smoothstep(0.55, 0.78, t));
	c = mix(c, vec3(0.55, 0.3, 0.9), smoothstep(0.76, 1.0, t));
	return c;
}
void fragment() {
	float edge = smoothstep(0.0, 0.18, UV.y) * smoothstep(1.0, 0.82, UV.y);
	// Fades into the haze near the sea at both feet.
	float feet = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x);
	ALBEDO = band(UV.y) * 0.55 * edge * feet * fade;
}
"""

const AURORA_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform float fade = 0.0;
uniform float seed = 0.0;
void vertex() {
	VERTEX.z += sin(VERTEX.x * 0.008 + TIME * 0.18 + seed) * 40.0 + sin(VERTEX.x * 0.021 - TIME * 0.11) * 14.0;
}
void fragment() {
	float x = UV.x * 40.0 + seed;
	float rays = 0.55 + 0.45 * sin(x * 3.1 + TIME * 0.7) * sin(x * 1.3 - TIME * 0.4 + seed);
	float bottom = smoothstep(1.0, 0.82, UV.y);
	float top = smoothstep(0.0, 0.75, UV.y);
	float sides = smoothstep(0.0, 0.15, UV.x) * smoothstep(1.0, 0.85, UV.x);
	vec3 col = mix(vec3(0.15, 1.0, 0.55), vec3(0.35, 0.45, 1.0), 1.0 - UV.y);
	col = mix(col, vec3(0.85, 0.35, 0.9), smoothstep(0.25, 0.0, UV.y) * 0.6);
	ALBEDO = col * rays * bottom * top * sides * 0.42 * fade;
}
"""

const METEOR_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform float glow = 0.0;
void fragment() {
	// UV.y along the streak: bright head at 1, tail fading to 0.
	float across = 1.0 - abs(UV.x - 0.5) * 2.0;
	ALBEDO = vec3(0.85, 0.92, 1.0) * pow(UV.y, 2.0) * across * glow * 2.6;
}
"""

var _rainbow: MeshInstance3D
var _rainbow_mat: ShaderMaterial
var _meteors: Array[MeshInstance3D] = []
var _meteor_t: Array[float] = []
var _meteor_vel: Array[Vector3] = []
var _meteor_wait: float = 1.0
var _aurora: Node3D
var _aurora_mats: Array[ShaderMaterial] = []
var _fade := {"rainbow": 0.0, "meteors": 0.0, "aurora": 0.0}


func _ready() -> void:
	add_to_group("no_toon")
	_build_rainbow()
	_build_meteors()
	_build_aurora()


func _happenings() -> Node:
	return get_node_or_null("/root/Happenings")


## 0 by day, 1 in full night (for night shows).
func _darkness() -> float:
	var h: float = GameClock.time_of_day
	if h >= 20.0:
		return clampf((h - 20.0) / 1.0, 0.0, 1.0)
	if h < 5.0:
		return 1.0
	if h < 6.0:
		return 6.0 - h
	return 0.0


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var hap := _happenings()
	var kind: String = hap.active_event() if hap else ""
	for k in _fade:
		var want := 1.0 if kind == k else 0.0
		if k != "rainbow":
			want *= _darkness()
		_fade[k] = move_toward(float(_fade[k]), want, delta * 0.25)
	var at := cam.global_position
	_update_rainbow(at)
	_update_meteors(at, delta)
	_update_aurora(at)


# --- Rainbow ------------------------------------------------------------------------

func _build_rainbow() -> void:
	_rainbow = MeshInstance3D.new()
	_rainbow.name = "Rainbow"
	_rainbow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 64
	# A half ring in the local XY plane, centred on the origin; UV.x along, UV.y across.
	for i in seg:
		var a0 := PI * float(i) / seg
		var a1 := PI * float(i + 1) / seg
		var ro := RAINBOW_RADIUS + RAINBOW_WIDTH * 0.5
		var ri := RAINBOW_RADIUS - RAINBOW_WIDTH * 0.5
		var o0 := Vector3(cos(a0) * ro, sin(a0) * ro, 0)
		var o1 := Vector3(cos(a1) * ro, sin(a1) * ro, 0)
		var i0 := Vector3(cos(a0) * ri, sin(a0) * ri, 0)
		var i1 := Vector3(cos(a1) * ri, sin(a1) * ri, 0)
		var u0 := float(i) / seg
		var u1 := float(i + 1) / seg
		for v in [[o0, Vector2(u0, 0)], [o1, Vector2(u1, 0)], [i1, Vector2(u1, 1)],
				[o0, Vector2(u0, 0)], [i1, Vector2(u1, 1)], [i0, Vector2(u0, 1)]]:
			st.set_uv(v[1])
			st.add_vertex(v[0])
	_rainbow.mesh = st.commit()
	var sh := Shader.new()
	sh.code = RAINBOW_SHADER
	_rainbow_mat = ShaderMaterial.new()
	_rainbow_mat.shader = sh
	_rainbow.material_override = _rainbow_mat
	_rainbow.visible = false
	add_child(_rainbow)


func _update_rainbow(cam_pos: Vector3) -> void:
	var f := float(_fade.rainbow)
	_rainbow.visible = f > 0.01
	if not _rainbow.visible:
		return
	_rainbow_mat.set_shader_parameter("fade", f)
	# Rainbows stand opposite the sun: the afternoon sun is in the west-ish.
	var h: float = GameClock.time_of_day
	var sun_yaw := deg_to_rad(-30.0) + (PI if h > 12.0 else 0.0)
	var away := Vector3(sin(sun_yaw), 0, cos(sun_yaw))
	var centre := cam_pos + away * RAINBOW_DISTANCE
	centre.y = -RAINBOW_RADIUS * 0.25
	_rainbow.global_position = centre
	_rainbow.look_at(cam_pos * Vector3(1, 0, 1) + Vector3(0, centre.y, 0), Vector3.UP)


# --- Shooting stars -------------------------------------------------------------------

func _build_meteors() -> void:
	var holder := Node3D.new()
	holder.name = "Meteors"
	add_child(holder)
	var sh := Shader.new()
	sh.code = METEOR_SHADER
	for i in METEOR_COUNT:
		var m := MeshInstance3D.new()
		m.name = "Meteor%d" % i
		var q := QuadMesh.new()
		q.size = Vector2(4.5, 110.0)
		m.mesh = q
		var mat := ShaderMaterial.new()
		mat.shader = sh
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		holder.add_child(m)
		_meteors.append(m)
		_meteor_t.append(-1.0)
		_meteor_vel.append(Vector3.ZERO)


func _update_meteors(cam_pos: Vector3, delta: float) -> void:
	var f := float(_fade.meteors)
	_meteor_wait -= delta
	if f > 0.2 and _meteor_wait <= 0.0:
		_meteor_wait = randf_range(0.6, 2.4) / f
		for i in _meteors.size():
			if _meteor_t[i] < 0.0:
				var yaw := randf() * TAU
				var elev := deg_to_rad(randf_range(25.0, 65.0))
				var dir := Vector3(sin(yaw) * cos(elev), sin(elev), cos(yaw) * cos(elev))
				_meteors[i].global_position = cam_pos + dir * METEOR_DISTANCE
				var side := dir.cross(Vector3.UP).normalized() * (1.0 if randf() < 0.5 else -1.0)
				_meteor_vel[i] = (side + Vector3.DOWN * randf_range(0.3, 0.7)).normalized() * randf_range(160.0, 240.0)
				_meteor_t[i] = 0.0
				break
	for i in _meteors.size():
		var m := _meteors[i]
		if _meteor_t[i] < 0.0:
			m.visible = false
			continue
		_meteor_t[i] += delta
		var life := 0.9
		var k := _meteor_t[i] / life
		if k >= 1.0:
			_meteor_t[i] = -1.0
			m.visible = false
			continue
		m.visible = true
		m.global_position += _meteor_vel[i] * delta
		# The quad's long side (local Y) along the flight, facing the camera.
		var along := _meteor_vel[i].normalized()
		var to_cam := (cam_pos - m.global_position).normalized()
		var x := along.cross(to_cam).normalized()
		m.global_basis = Basis(x, along, x.cross(along))
		(m.material_override as ShaderMaterial).set_shader_parameter("glow", sin(k * PI) * f)


# --- Northern lights -------------------------------------------------------------------

func _build_aurora() -> void:
	_aurora = Node3D.new()
	_aurora.name = "Aurora"
	_aurora.visible = false
	add_child(_aurora)
	var sh := Shader.new()
	sh.code = AURORA_SHADER
	for i in 3:
		var m := MeshInstance3D.new()
		m.name = "Curtain%d" % i
		var pm := PlaneMesh.new()
		pm.size = Vector2(1300.0, 220.0)
		pm.subdivide_width = 60
		pm.orientation = PlaneMesh.FACE_Z
		m.mesh = pm
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("seed", float(i) * 3.7)
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position = Vector3(float(i - 1) * 180.0, 300.0 + float(i) * 45.0, -float(i) * 90.0)
		m.rotation.y = float(i - 1) * 0.25
		_aurora.add_child(m)
		_aurora_mats.append(mat)


func _update_aurora(cam_pos: Vector3) -> void:
	var f := float(_fade.aurora)
	_aurora.visible = f > 0.01
	if not _aurora.visible:
		return
	# Low in the "north" (towards -z, the way the far seas lie).
	_aurora.global_position = cam_pos * Vector3(1, 0, 1) + Vector3(0, 0, -AURORA_DISTANCE)
	for m in _aurora_mats:
		m.set_shader_parameter("fade", f)
