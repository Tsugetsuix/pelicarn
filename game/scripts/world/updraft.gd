extends Area3D
## A rising column of warm air. A player gliding inside it is lifted (see
## scripts/player/glider.gd lift_here) up to top_y; not gliding, nothing happens.
## Group "updraft". Made by updrafts.gd from data (scripts/data/updrafts_db.gd).
##
## Looks: "Wisps" (rising particles), "Column" (faint rising streaks) and "Swirl" (a ring at the foot);
## the art pass can restyle by replacing those children of each "Updraft".

## Column radius (m) and the height (global y) where the lift fades out.
@export var radius: float = 7.0
@export var top_y: float = 40.0
## Upward speed (m/s) a glider is pushed towards in the middle of the column.
@export var strength: float = 9.0


func _ready() -> void:
	add_to_group("updraft")
	monitoring = false
	monitorable = false
	collision_layer = 0
	collision_mask = 0


## Sets size and makes the invisible shape and the cheap visual hint.
## base_y is the global height of the column's foot.
func build(base_y: float) -> void:
	var height := maxf(top_y - base_y, 4.0)
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	shape.shape = cyl
	shape.position = Vector3(0, height * 0.5, 0)
	add_child(shape)
	_build_look(height)


## Upward speed (m/s) for a glider at pos; 0 outside. Eases off near the top
## so gliders settle there, sinking at `sink` when right at the top.
func lift_at(pos: Vector3, sink: float = 2.4) -> float:
	var base := global_position
	if pos.y < base.y - 2.0 or pos.y > top_y:
		return 0.0
	var flat := Vector2(pos.x - base.x, pos.z - base.z).length()
	if flat > radius:
		return 0.0
	var edge := clampf((radius - flat) / 1.5, 0.0, 1.0)
	var near_top := clampf((top_y - pos.y) / 5.0, 0.0, 1.0)
	return lerpf(-sink, strength, near_top) * edge


func _build_look(height: float) -> void:
	var wisps := GPUParticles3D.new()
	wisps.name = "Wisps"
	wisps.amount = 48
	wisps.lifetime = 4.0
	wisps.preprocess = 4.0
	wisps.randomness = 0.4
	wisps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wisps.visibility_aabb = AABB(Vector3(-radius, -1, -radius), Vector3(radius * 2, height + 2, radius * 2))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = radius * 0.7
	pm.emission_ring_inner_radius = radius * 0.2
	pm.emission_ring_height = 1.0
	pm.direction = Vector3.UP
	pm.spread = 8.0
	pm.gravity = Vector3.ZERO
	var rise := height / 4.0
	pm.initial_velocity_min = rise * 0.8
	pm.initial_velocity_max = rise * 1.1
	pm.angular_velocity_min = -30.0
	pm.angular_velocity_max = 30.0
	pm.tangential_accel_min = 1.5
	pm.tangential_accel_max = 2.5
	pm.scale_min = 0.8
	pm.scale_max = 1.4
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.2, 0.75, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 0.98, 0.92, 0.85), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0)])
	var rt := GradientTexture1D.new()
	rt.gradient = ramp
	pm.color_ramp = rt
	wisps.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 2.8)
	quad.material = _wisp_material()
	wisps.draw_pass_1 = quad
	add_child(wisps)

	# A faint swirl of rising streaks around the column.
	var column := MeshInstance3D.new()
	column.name = "Column"
	var tube := CylinderMesh.new()
	tube.top_radius = radius * 0.8
	tube.bottom_radius = radius * 0.8
	tube.height = height
	tube.cap_top = false
	tube.cap_bottom = false
	tube.radial_segments = 24
	tube.rings = 1
	column.mesh = tube
	column.position = Vector3(0, height * 0.5, 0)
	column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	column.material_override = _column_material()
	add_child(column)

	var swirl := MeshInstance3D.new()
	swirl.name = "Swirl"
	var torus := TorusMesh.new()
	torus.inner_radius = radius * 0.85
	torus.outer_radius = radius
	torus.rings = 32
	torus.ring_segments = 4
	swirl.mesh = torus
	swirl.scale = Vector3(1, 0.05, 1)
	swirl.position = Vector3(0, 0.6, 0)
	swirl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 0.97, 0.88, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	swirl.material_override = m
	add_child(swirl)
	FlightArt.dress_updraft(self, height)  # art: warm column, swirl, lifted leaves


## Round 5 video review: the columns looked like tornadoes beside the
## animals. Walking near one, it hides; it shows while this machine's player
## glides (or is in the air), and from further than QUIET_NEAR, so distant
## columns still mark where to glide.
const QUIET_NEAR := 45.0
var _quiet_t := 0.0


func _process(delta: float) -> void:
	var swirl := get_node_or_null("Swirl") as Node3D
	if swirl:
		swirl.rotate_y(delta * 0.6)
	_quiet_t -= delta
	if _quiet_t <= 0.0:
		_quiet_t = 0.25
		var show := _wanted_visible()
		for n in ["Column", "Swirl", "Wisps", "Motes"]:
			var c := get_node_or_null(n) as Node3D
			if c:
				c.visible = show


func _wanted_visible() -> bool:
	var net := get_node_or_null("/root/Net")
	var me: Node3D = net.local_player() if net else null
	if me == null:
		return true
	if me.get("gliding") == true or me.get("riding") == true:
		return true
	if me.has_method("is_on_floor") and not me.is_on_floor() and me.global_position.y > global_position.y + 6.0:
		return true
	var flat := Vector2(me.global_position.x - global_position.x, me.global_position.z - global_position.z)
	return flat.length() > QUIET_NEAR + radius


## The art kit's soft wisp sprite when it exists, else a plain soft quad.
func _wisp_material() -> Material:
	if ResourceLoader.exists("res://scripts/art/fx_kit.gd"):
		var kit: Variant = load("res://scripts/art/fx_kit.gd")
		if kit:
			return kit.sprite_material("wisp", false, 1.0, true, 0.3) as Material
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1, 1, 1, 0.5)
	return m


const COLUMN_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.97, 0.88, 1.0);
uniform float strength = 0.4;
void fragment() {
	float a = UV.x * 6.2832 * 5.0 + UV.y * 9.0 + TIME * 1.6;
	float streak = smoothstep(0.82, 1.0, sin(a)) * smoothstep(0.55, 1.0, sin(UV.y * 20.0 - TIME * 3.0) * 0.5 + 0.5);
	float fade = smoothstep(0.0, 0.15, 1.0 - UV.y) * smoothstep(0.0, 0.5, UV.y);
	ALBEDO = tint.rgb;
	ALPHA = streak * fade * strength;
}
"""
static var _column_mat: ShaderMaterial


func _column_material() -> ShaderMaterial:
	if _column_mat == null:
		var sh := Shader.new()
		sh.code = COLUMN_SHADER
		_column_mat = ShaderMaterial.new()
		_column_mat.shader = sh
	return _column_mat
