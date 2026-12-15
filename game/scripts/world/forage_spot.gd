class_name ForageSpot
extends Node3D
## One forage spot on an island: a berry bush, a herb patch, a rock pool, a
## fishing spot... (kinds in ForageDB.KINDS). Built on every machine by the
## Forage autoload from the host's placement; the rules live in Forage
## (scripts/world/forage.gd), this node only asks it what to say and do, and
## draws the look.
##
## Looks only, read from synced state (Progress.gathered and the "forage"
## section): ripe = berries, flowers, mussels, ripples; picked = bare. A
## change from ripe to picked rustles on every machine. Placeholder meshes
## built in code, parts named so the art pass can swap them: `Base` (always
## there), `Ripe` (only while ready), `Bare` (only while picked); fishing
## adds `Ripples`, `Rod`, `Line`, `Bobber`.

@export var spot_id: String = ""
@export var kind: String = "berry_bush"
## Fishing: where the bobber lands (global).
var water_point: Vector3 = Vector3.ZERO
## Medicine herbs: which herb (ForageDB.MEDICINES), from the kind.

## Bigger than life, so a ripe spot reads from a distance (looks only).
const LOOK_SCALE := {"bush": 1.35, "herb": 1.6, "greens": 1.5, "moonflower": 1.5, "hazel": 1.2, "log": 1.15,
	"lichen": 1.2, "pool": 1.2, "seaweed": 1.2}

var _ripe_node: Node3D
var _bare_node: Node3D
var _ripples: Node3D
var _rod: MeshInstance3D
var _line: MeshInstance3D
var _bobber: Node3D
var _was_ready: int = -1
var _t: float = 0.0
var _jump: Node3D
var _jump_t: float = -1.0
## Fishing state last frame ("" idle, "cast", "bite"): sounds on every machine.
var _fish_was: String = ""


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("forage_spot")
	_build()
	_refresh(true)


func _forage() -> Node:
	return get_node_or_null("/root/Forage")


func info() -> Dictionary:
	return ForageDB.kind(kind)


## Ready to pick (or fish) right now.
func is_ripe() -> bool:
	var f := _forage()
	return f != null and f.is_ready(spot_id, kind)


func can_interact(player: Node3D) -> bool:
	var f := _forage()
	return f != null and f.can_use(self, player)


func get_prompt() -> String:
	var f := _forage()
	return f.prompt_for(self) if f else ""


func interact(player: Node3D) -> void:
	var f := _forage()
	if f:
		f.use(self, player)
		InteractFX.press(self)


# --- Look ----------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if Engine.get_process_frames() % 10 == 0:
		_refresh(false)
	if kind == "fishing":
		_fishing_look(delta)
	elif kind == "moonflower" and _ripe_node and _ripe_node.visible:
		var glow := 0.6 + 0.4 * sin(_t * 1.3)
		for m in _ripe_node.get_children():
			if m is MeshInstance3D and (m as MeshInstance3D).material_override is StandardMaterial3D:
				((m as MeshInstance3D).material_override as StandardMaterial3D).emission_energy_multiplier = glow


func _refresh(first: bool) -> void:
	var ripe := is_ripe()
	if _ripe_node:
		_ripe_node.visible = ripe
	if _bare_node:
		_bare_node.visible = not ripe
	if _ripples:
		_ripples.visible = ripe
	var now := 1 if ripe else 0
	if not first and _was_ready == 1 and now == 0:
		_picked_fx()
	_was_ready = now


## Every machine: the spot was just picked.
func _picked_fx() -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_sfx"):
		var sfx := "bush_rustle"
		if kind in ["rock_pool", "seaweed", "fishing"]:
			sfx = "splash_out"
		elif kind in ["lichen_rock", "grub_log"]:
			sfx = "gather"
		audio.play_sfx(sfx, global_position)
	InteractFX.press(self)


func _fishing_look(_delta: float) -> void:
	var f := _forage()
	var state: Array = f.fishing_state(spot_id) if f else []
	var angler: Node3D = null
	if not state.is_empty():
		var net := get_node_or_null("/root/Net")
		angler = net.player_for_peer(int(state[0])) if net else null
	var fishing := angler != null and is_instance_valid(angler)
	var now := "" if not fishing else ("bite" if bool(state[1]) else "cast")
	if now != _fish_was:
		var audio := get_node_or_null("/root/Audio")
		if audio and audio.has_method("play_sfx"):
			if now == "cast" and _fish_was == "":
				audio.play_sfx("toss_whoosh", global_position)
			elif now == "bite":
				audio.play_sfx("splash_in", water_point)
			elif now == "" and _fish_was == "bite":
				audio.play_sfx("splash_out", water_point)
		_fish_was = now
	_bobber.visible = fishing
	_line.visible = fishing
	_rod.visible = true
	if _ripples:
		var s := 1.0 + 0.25 * sin(_t * 2.0)
		_ripples.scale = Vector3(s, 1.0, s)
		# Now and then a fish jumps while the spot is ripe.
		if _ripples.visible and not fishing:
			if _jump_t < 0.0 and fmod(_t, 7.0) < 0.02:
				_jump_t = 0.0
		if _jump_t >= 0.0:
			_jump_t += _delta
			var k := _jump_t / 0.7
			_jump.visible = k < 1.0
			_jump.global_position = water_point + Vector3(0.6 - k * 1.2, sin(k * PI) * 0.8, 0.3)
			_jump.rotation.z = -1.2 + k * 2.4
			if k >= 1.0:
				_jump_t = -1.0
	if not fishing:
		# The rod rests against its stone.
		_rod.position = Vector3(0.1, 0.55, 0.0)
		_rod.rotation = Vector3(0.0, 0.0, 0.5)
		return
	var biting := bool(state[1])
	var bob := water_point + Vector3(0, 0.05 + 0.04 * sin(_t * 3.0), 0)
	if biting:
		bob.y -= 0.18 + 0.06 * sin(_t * 30.0)
	_bobber.global_position = bob
	# Rod in the angler's hands, tip out over the water.
	var hand := angler.global_position + Vector3(0, 1.15, 0)
	var out := (water_point - angler.global_position) * Vector3(1, 0, 1)
	out = out.normalized() if out.length() > 0.1 else Vector3.FORWARD
	var tip := hand + out * 1.6 + Vector3(0, 0.9 - (0.35 if biting else 0.0), 0)
	_place_between(_rod, hand, tip, 0.025)
	_place_between(_line, tip, bob, 0.008)


func _place_between(m: MeshInstance3D, a: Vector3, b: Vector3, radius: float) -> void:
	var d := b - a
	var length := maxf(0.05, d.length())
	(m.mesh as CylinderMesh).height = length
	(m.mesh as CylinderMesh).top_radius = radius * 0.6
	(m.mesh as CylinderMesh).bottom_radius = radius
	var up := d / length
	var side := up.cross(Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD).normalized()
	var fwd := side.cross(up).normalized()
	m.global_transform = Transform3D(Basis(side, up, fwd), a + d * 0.5)


func _build() -> void:
	var base := Node3D.new()
	base.name = "Base"
	add_child(base)
	_ripe_node = Node3D.new()
	_ripe_node.name = "Ripe"
	add_child(_ripe_node)
	_bare_node = Node3D.new()
	_bare_node.name = "Bare"
	add_child(_bare_node)
	var r := RandomNumberGenerator.new()
	r.seed = hash(spot_id)
	var leaf := Color(0.3, 0.52, 0.22)
	match String(info().get("look", "")):
		"bush":
			for i in 4:
				var a := TAU * i / 4.0 + r.randf() * 0.5
				_ball(base, Vector3(cos(a) * 0.35, 0.5 + r.randf() * 0.25, sin(a) * 0.35), 0.45 + r.randf() * 0.15, leaf.darkened(r.randf() * 0.15))
			_ball(base, Vector3(0, 0.85, 0), 0.5, leaf.lightened(0.08))
			for i in 18:
				var p := _on_shell(r, Vector3(0, 0.7, 0), Vector3(0.75, 0.55, 0.75))
				_ball(_ripe_node, p, 0.08, Color(0.86, 0.1, 0.28))
		"greens":
			for i in 7:
				var a := TAU * i / 7.0
				var m := _ball(base, Vector3(cos(a) * 0.22, 0.08, sin(a) * 0.22), 0.16, leaf.lightened(0.1))
				m.scale = Vector3(1.4, 0.35, 0.8)
				m.rotation.y = -a
			for i in 6:
				var a := TAU * i / 6.0 + 0.3
				var m := _ball(_ripe_node, Vector3(cos(a) * 0.14, 0.3, sin(a) * 0.14), 0.14, Color(0.45, 0.78, 0.3))
				m.scale = Vector3(0.6, 1.6, 0.6)
				m.rotation = Vector3(cos(a) * 0.4, 0, sin(a) * 0.4)
		"hazel":
			_stick(base, Vector3(0, 0, 0), Vector3(0.1, 1.2, 0.05), 0.06, Color(0.45, 0.32, 0.2))
			_stick(base, Vector3(0, 0, 0), Vector3(-0.3, 1.0, 0.2), 0.05, Color(0.45, 0.32, 0.2))
			for i in 5:
				var a := TAU * i / 5.0
				_ball(base, Vector3(cos(a) * 0.4, 1.2 + r.randf() * 0.3, sin(a) * 0.4), 0.45, Color(0.4, 0.58, 0.25))
			for i in 7:
				var p := _on_shell(r, Vector3(0, 1.2, 0), Vector3(0.85, 0.5, 0.85))
				for j in 3:
					_ball(_ripe_node, p + Vector3(0.05 * j, -0.04 * j, 0.03), 0.06, Color(0.62, 0.42, 0.2))
			for i in 5:
				_ball(_bare_node, Vector3(r.randf_range(-0.6, 0.6), 0.03, r.randf_range(-0.6, 0.6)), 0.04, Color(0.4, 0.28, 0.16))
		"log":
			var log := _stick(base, Vector3(-0.8, 0.2, 0), Vector3(0.8, 0.2, 0.1), 0.22, Color(0.42, 0.3, 0.2))
			log.name = "Log"
			_ball(base, Vector3(0.1, 0.38, 0.05), 0.18, Color(0.35, 0.5, 0.2)).scale = Vector3(2.2, 0.4, 1.2)
			for i in 5:
				var m := _ball(_ripe_node, Vector3(r.randf_range(-0.5, 0.5), 0.03, r.randf_range(0.25, 0.45)), 0.045, Color(0.95, 0.88, 0.72))
				m.scale = Vector3(1.8, 0.8, 0.8)
				m.rotation.y = r.randf() * TAU
			for i in 3:
				_ball(_ripe_node, Vector3(r.randf_range(-0.5, 0.5), 0.03, r.randf_range(-0.45, -0.25)), 0.05, Color(0.12, 0.15, 0.25))
			var dug := _ball(_bare_node, Vector3(0, 0.01, 0.35), 0.4, Color(0.3, 0.22, 0.14))
			dug.scale = Vector3(1.8, 0.05, 0.6)
		"lichen":
			var rock := _ball(base, Vector3(0, 0.35, 0), 0.6, Color(0.55, 0.55, 0.52))
			rock.scale = Vector3(1.3, 0.75, 1.0)
			for i in 9:
				var p := _on_shell(r, Vector3(0, 0.35, 0), Vector3(0.78, 0.46, 0.6))
				if p.y < 0.2:
					continue
				var m := _ball(_ripe_node, p, 0.13, Color(0.78, 0.82, 0.42) if i % 2 else Color(0.85, 0.7, 0.3))
				m.scale = Vector3(1.0, 0.25, 1.0)
		"moonflower":
			for i in 5:
				var a := TAU * i / 5.0
				var top := Vector3(cos(a) * 0.2, 0.55 + r.randf() * 0.2, sin(a) * 0.2)
				_stick(base, Vector3(cos(a) * 0.08, 0, sin(a) * 0.08), top, 0.015, Color(0.3, 0.5, 0.25))
				_ball(_bare_node, top, 0.045, Color(0.4, 0.55, 0.3))
				var f := _ball(_ripe_node, top, 0.11, Color(0.95, 0.95, 1.0))
				f.scale = Vector3(1.0, 0.45, 1.0)
				var mat := f.material_override as StandardMaterial3D
				mat.emission_enabled = true
				mat.emission = Color(0.75, 0.85, 1.0)
			for i in 4:
				var m := _ball(base, Vector3(r.randf_range(-0.2, 0.2), 0.05, r.randf_range(-0.2, 0.2)), 0.12, leaf)
				m.scale = Vector3(1.4, 0.3, 0.7)
		"cloud_moss":
			for i in 6:
				var m := _ball(_ripe_node, Vector3(r.randf_range(-0.4, 0.4), 0.1, r.randf_range(-0.4, 0.4)), 0.2, Color(0.88, 0.92, 0.98))
				m.scale = Vector3(1.2, 0.5, 1.2)
			var bed := _ball(base, Vector3(0, 0.02, 0), 0.6, Color(0.62, 0.66, 0.72))
			bed.scale = Vector3(1.0, 0.08, 1.0)
		"seaweed":
			var rock := _ball(base, Vector3(0, 0.25, 0), 0.55, Color(0.42, 0.42, 0.4))
			rock.scale = Vector3(1.4, 0.6, 1.0)
			for i in 9:
				var a := TAU * i / 9.0
				var p := Vector3(cos(a) * 0.65, 0.05, sin(a) * 0.5)
				var strip := _box(_ripe_node, p + Vector3(0, 0.25, 0), Vector3(0.1, 0.5, 0.03), Color(0.16, 0.36, 0.18) if i % 2 else Color(0.35, 0.42, 0.14))
				strip.rotation = Vector3(0.3 * sin(a), -a, 0.4 * cos(a))
			for i in 4:
				var a := TAU * i / 4.0
				var stub := _box(_bare_node, Vector3(cos(a) * 0.65, 0.08, sin(a) * 0.5), Vector3(0.08, 0.12, 0.03), Color(0.2, 0.3, 0.15))
				stub.rotation.y = -a
		"pool":
			for i in 8:
				var a := TAU * i / 8.0
				var m := _ball(base, Vector3(cos(a) * 0.75, 0.12, sin(a) * 0.6), 0.22 + r.randf() * 0.08, Color(0.45, 0.43, 0.4))
				m.scale = Vector3(1.0, 0.7, 1.0)
			var water := _cyl(base, Vector3(0, 0.12, 0), 0.7, 0.02, Color(0.25, 0.55, 0.62))
			water.scale = Vector3(1.0, 1.0, 0.82)
			(water.material_override as StandardMaterial3D).roughness = 0.1
			for i in 6:
				var m := _ball(_ripe_node, Vector3(r.randf_range(-0.4, 0.4), 0.14, r.randf_range(-0.3, 0.3)), 0.06, Color(0.15, 0.15, 0.3))
				m.scale = Vector3(1.6, 0.6, 1.0)
				m.rotation.y = r.randf() * TAU
			var crab := _ball(_ripe_node, Vector3(0.2, 0.17, -0.1), 0.08, Color(0.85, 0.3, 0.15))
			crab.scale = Vector3(1.4, 0.6, 1.0)
		"herb":
			var herb := String(kind)
			var col: Color = ForageDB.MEDICINES.get(herb, {}).get("color", Color(0.8, 0.5, 0.8))
			for i in 6:
				var a := TAU * i / 6.0
				var m := _ball(base, Vector3(cos(a) * 0.2, 0.1, sin(a) * 0.2), 0.15, leaf.darkened(0.05))
				m.scale = Vector3(1.5, 0.4, 0.7)
				m.rotation.y = -a
			for i in 7:
				var a := TAU * i / 7.0 + r.randf() * 0.4
				var d := 0.08 + r.randf() * 0.18
				var top := Vector3(cos(a) * d, 0.35 + r.randf() * 0.2, sin(a) * d)
				_stick(_ripe_node, Vector3(cos(a) * d * 0.5, 0.05, sin(a) * d * 0.5), top, 0.012, Color(0.32, 0.5, 0.25))
				_ball(_ripe_node, top, 0.06, col)
		"fishing":
			var stone := _ball(base, Vector3(0, 0.2, 0), 0.32, Color(0.5, 0.48, 0.45))
			stone.scale = Vector3(1.2, 0.7, 1.0)
			# A little basket for the catch, so the spot reads as "fishing".
			_cyl(base, Vector3(-0.45, 0.14, 0.25), 0.16, 0.28, Color(0.7, 0.55, 0.32))
			_rod = _cyl(self, Vector3(0.1, 0.55, 0), 0.02, 2.0, Color(0.55, 0.38, 0.2))
			_rod.name = "Rod"
			_rod.rotation.z = 0.5
			_line = _cyl(self, Vector3.ZERO, 0.006, 1.0, Color(0.95, 0.95, 0.9))
			_line.name = "Line"
			_line.top_level = true
			_line.visible = false
			_bobber = Node3D.new()
			_bobber.name = "Bobber"
			add_child(_bobber)
			_bobber.top_level = true
			_ball(_bobber, Vector3(0, 0.05, 0), 0.08, Color(0.9, 0.15, 0.12))
			_ball(_bobber, Vector3(0, 0.12, 0), 0.05, Color(0.98, 0.98, 0.95))
			_bobber.visible = false
			_ripples = Node3D.new()
			_ripples.name = "Ripples"
			add_child(_ripples)
			_ripples.top_level = true
			_ripples.global_position = water_point + Vector3(0, 0.03, 0)
			for i in 2:
				var t := TorusMesh.new()
				t.inner_radius = 0.5 + i * 0.45
				t.outer_radius = 0.56 + i * 0.45
				var m := MeshInstance3D.new()
				m.mesh = t
				var mat := StandardMaterial3D.new()
				mat.albedo_color = Color(0.9, 0.97, 1.0, 0.55)
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.material_override = mat
				m.scale = Vector3(1, 0.1, 1)
				_ripples.add_child(m)
			_jump = Node3D.new()
			_jump.name = "JumpingFish"
			add_child(_jump)
			_jump.top_level = true
			var fish := _ball(_jump, Vector3.ZERO, 0.1, Color(0.75, 0.8, 0.85))
			fish.scale = Vector3(2.2, 0.8, 0.7)
			_jump.visible = false
	var grow: float = LOOK_SCALE.get(String(info().get("look", "")), 1.0)
	for n in [base, _ripe_node, _bare_node]:
		n.add_to_group("no_toon")
		n.scale = Vector3.ONE * grow


## A point on an ellipsoid shell around `c` (upper half), for berries etc.
func _on_shell(r: RandomNumberGenerator, c: Vector3, radii: Vector3) -> Vector3:
	var a := r.randf() * TAU
	var up := r.randf_range(-0.2, 0.95)
	var flat := sqrt(maxf(0.0, 1.0 - up * up))
	return c + Vector3(cos(a) * flat * radii.x, up * radii.y, sin(a) * flat * radii.z)


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	return m


func _ball(parent: Node3D, at: Vector3, radius: float, c: Color) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 10
	s.rings = 6
	return _add(parent, s, at, c)


func _box(parent: Node3D, at: Vector3, size: Vector3, c: Color) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _add(parent, b, at, c)


func _cyl(parent: Node3D, at: Vector3, radius: float, height: float, c: Color) -> MeshInstance3D:
	var cy := CylinderMesh.new()
	cy.top_radius = radius
	cy.bottom_radius = radius
	cy.height = height
	cy.radial_segments = 10
	return _add(parent, cy, at, c)


## A stick from a to b (local).
func _stick(parent: Node3D, a: Vector3, b: Vector3, radius: float, c: Color) -> MeshInstance3D:
	var m := _cyl(parent, (a + b) * 0.5, radius, a.distance_to(b), c)
	var up := (b - a).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	m.basis = Basis(side, up, side.cross(up).normalized())
	return m


func _add(parent: Node3D, mesh: Mesh, at: Vector3, c: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = _mat(c)
	m.position = at
	parent.add_child(m)
	return m
