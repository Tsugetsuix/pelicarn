extends Node3D
## A soft ring on the ground showing where the carried thing will land.
## The player creates one and keeps `player._drop_plan` up to date (see
## DropPlanner); this node only draws it. Warm when there's room, a muted
## red when there isn't, green when putting it down will set a creature free.

const OK_COLOR := Color(1.0, 0.9, 0.62, 0.85)
const BLOCKED_COLOR := Color(0.95, 0.38, 0.3, 0.8)
const RELEASE_COLOR := Color(0.55, 1.0, 0.6, 0.9)

var player: Node3D
var _ring: MeshInstance3D
var _disc: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _disc_mat: StandardMaterial3D
var _shown := 0.0


func _ready() -> void:
	top_level = true
	name = "DropMarker"
	_ring_mat = _make_material()
	_disc_mat = _make_material()
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.3
	torus.outer_radius = 0.36
	torus.rings = 32
	torus.ring_segments = 6
	_ring.mesh = torus
	_ring.scale = Vector3(1, 0.15, 1)
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	_disc = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.3
	disc.bottom_radius = 0.3
	disc.height = 0.005
	disc.radial_segments = 32
	disc.rings = 1
	_disc.mesh = disc
	_disc.material_override = _disc_mat
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_disc)
	visible = false


func _make_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	m.render_priority = 2
	return m


func _process(delta: float) -> void:
	var plan: Dictionary = player.get("_drop_plan") if player else {}
	var carried_v: Variant = player.get("carried") if player else null
	var carried: Node3D = carried_v as Node3D if is_instance_valid(carried_v) else null
	var want := carried != null and not plan.is_empty()
	_shown = move_toward(_shown, 1.0 if want else 0.0, delta * 6.0)
	visible = _shown > 0.01
	if not want:
		return
	var color := OK_COLOR
	if plan.get("release", false):
		color = RELEASE_COLOR
	elif not plan.get("ok", false):
		color = BLOCKED_COLOR
	var land: Vector3 = plan.get("land", player.global_position)
	global_position = land + Vector3.UP * 0.04
	# Size it to the thing's footprint, with a gentle breathing pulse.
	var box := DropPlanner.footprint(carried)
	var radius := maxf(0.3, maxf(box.size.x, box.size.z) * 0.55)
	var pulse := 1.0 + sin(Time.get_ticks_msec() / 1000.0 * 4.0) * 0.05
	var s := radius / 0.33 * pulse * lerpf(0.7, 1.0, _shown)
	scale = Vector3(s, 1.0, s)
	_ring_mat.albedo_color = Color(color.r, color.g, color.b, color.a * _shown)
	_disc_mat.albedo_color = Color(color.r, color.g, color.b, 0.18 * _shown)
