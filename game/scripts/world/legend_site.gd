extends Node3D
## A legendary creature's place on its island (built by the Restoration
## autoload on every machine): its three signs ("Sign<n>", shown once the
## island thrives), and while it is caught in wreckage, the snags holding it
## ("Snag<n>", ropes, chains or rocks) and the calm ring on the ground
## ("CalmRing"; fills while the whole crew near it is close and quiet).
## Looks only: everything it shows comes from the shared Restoration state.

@export var species_id: String = ""
var sign_spots: Array = []

var _signs: Array = []
var _snags: Array = []
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _tick: float = 0.0


func _ready() -> void:
	add_to_group("legend_site")
	var info: Dictionary = RestoreDB.LEGENDS.get(species_id, {})
	for i in sign_spots.size():
		var s := RestoreSpot.new()
		s.name = "Sign%d" % i
		s.role = "sign"
		s.key = species_id
		s.index = i
		add_child(s)
		s.global_position = sign_spots[i]
		_build_sign(s, i)
		_signs.append(s)
	for i in RestoreDB.SNAGS:
		var s := RestoreSpot.new()
		s.name = "Snag%d" % i
		s.role = "snag"
		s.key = species_id
		s.index = i
		add_child(s)
		_build_snag(s, str(info.get("snag", "rope")))
		s.visible = false
		_snags.append(s)
	_ring = MeshInstance3D.new()
	_ring.name = "CalmRing"
	var torus := TorusMesh.new()
	torus.inner_radius = RestoreDB.CALM_RANGE - 0.12
	torus.outer_radius = RestoreDB.CALM_RANGE
	torus.rings = 64
	_ring.mesh = torus
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.albedo_color = Color(1.0, 0.8, 0.35, 0.3)
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	add_child(_ring)


func _rest() -> Node:
	return get_node_or_null("/root/Restoration")


## Huge prints and a glint, so a sign can be seen from a little way off.
func _build_sign(s: Node3D, i: int) -> void:
	var dark := _mat(Color(0.22, 0.18, 0.14))
	for k in 3:
		var print_mesh := CylinderMesh.new()
		print_mesh.top_radius = 0.42
		print_mesh.bottom_radius = 0.42
		print_mesh.height = 0.04
		var m := MeshInstance3D.new()
		m.mesh = print_mesh
		m.material_override = dark
		m.position = Vector3((k - 1) * 0.5, 0.03, (k - 1) * 1.4 + (0.3 if k % 2 == 0 else -0.3))
		m.scale = Vector3(1.0, 1.0, 1.35)
		s.add_child(m)
	var glint := MeshInstance3D.new()
	glint.name = "Glint"
	var sphere := SphereMesh.new()
	sphere.radius = 0.12
	sphere.height = 0.24
	glint.mesh = sphere
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(1.0, 0.85, 0.4)
	gm.emission_enabled = true
	gm.emission = Color(1.0, 0.8, 0.35)
	gm.emission_energy_multiplier = 2.0
	glint.material_override = gm
	glint.position = Vector3(0, 0.6, 0)
	s.add_child(glint)
	s.rotation.y = float(i) * 2.1


func _build_snag(s: Node3D, kind: String) -> void:
	var line := MeshInstance3D.new()
	line.name = "Line"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.05 if kind == "rope" else 0.07
	cyl.bottom_radius = cyl.top_radius
	cyl.height = 1.0
	line.mesh = cyl
	line.material_override = _mat(Color(0.78, 0.68, 0.45) if kind == "rope" else Color(0.42, 0.3, 0.24))
	s.add_child(line)
	if kind == "rock":
		var rock_path := "res://assets/props/rock_medium_b.glb"
		if ResourceLoader.exists(rock_path):
			var r: Node3D = (load(rock_path) as PackedScene).instantiate()
			r.scale = Vector3.ONE * 0.6
			r.name = "Rock"
			s.add_child(r)
		line.visible = false
	else:
		var stake := MeshInstance3D.new()
		var post := CylinderMesh.new()
		post.top_radius = 0.07
		post.bottom_radius = 0.1
		post.height = 0.8
		stake.mesh = post
		stake.material_override = _mat(Color(0.45, 0.32, 0.2))
		stake.position = Vector3(0, 0.4, 0)
		s.add_child(stake)


func _process(delta: float) -> void:
	var r := _rest()
	if r == null:
		return
	for s in _signs:
		var vis: bool = r.sign_visible(species_id, int(s.index))
		(s as Node3D).visible = vis
		var g := (s as Node3D).get_node_or_null("Glint") as Node3D
		if g:
			g.position.y = 0.6 + sin(Time.get_ticks_msec() * 0.003 + float(s.index)) * 0.12
	var tangled: bool = r.legend_stage(species_id) == "tangled"
	var c: Node3D = r.legend_creature(species_id) if tangled else null
	if c == null or not c.is_inside_tree() or c.get("carrier") != null:
		tangled = false
	_ring.visible = tangled
	for s in _snags:
		(s as Node3D).visible = tangled and not r.snag_cut(species_id, int(s.index))
	if not tangled:
		return
	var v := float(r.calm.get(species_id, 0.0))
	var open := bool(r.calm_open.get(species_id, false))
	_ring.global_position = c.global_position + Vector3.UP * 0.08
	var col := Color(0.55, 0.95, 0.6) if open else Color(1.0, 0.78, 0.35)
	_ring_mat.albedo_color = Color(col.r, col.g, col.b, 0.18 + 0.6 * v)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.25
	var size := str(SpeciesDB.get_species(species_id).get("size", "huge"))
	var reach := 2.8 if size == "huge" else 1.9
	for s in _snags:
		var sn := s as Node3D
		var ang := TAU * float(s.index) / RestoreDB.SNAGS + 0.4
		var at := c.global_position + Vector3(sin(ang) * reach, 0, cos(ang) * reach)
		sn.global_position = at
		var line := sn.get_node_or_null("Line") as MeshInstance3D
		if line and line.visible:
			var from := at + Vector3.UP * 0.7
			var to := c.global_position + Vector3.UP * (1.4 if size == "huge" else 0.8)
			line.global_position = (from + to) * 0.5
			var dir := to - from
			line.scale = Vector3(1, dir.length(), 1)
			line.global_basis = Basis(_perp(dir.normalized()), dir.normalized(), _perp(dir.normalized()).cross(dir.normalized())).orthonormalized() * Basis.from_scale(Vector3(1, dir.length(), 1))


func _perp(v: Vector3) -> Vector3:
	var p := v.cross(Vector3.FORWARD)
	if p.length() < 0.01:
		p = v.cross(Vector3.RIGHT)
	return p.normalized()


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	return m
