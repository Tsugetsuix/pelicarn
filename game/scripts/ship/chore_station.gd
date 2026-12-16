extends Node3D
## Rail-side equipment, ship-local. +Z towards the player. Sizes are guesses.
const GOLD := Color("#d99843")
const IRON := Color("#393944")
const TEAL := Color("#296467")
const OAK := Color("#99522b")
var job: String
var tool: Node3D
var pile: Node3D
var flame: OmniLight3D
var jet: Node3D
var needle: Node3D
var plate: Node3D
var age := 0.0
@onready var jobs: Node = get_parent()


func _ready() -> void:
	job = str(name)
	add_to_group("interactable")
	match job:
		"coal": _boiler()
		"bellows": _bellows()
		"patch": _pipe()


func can_interact(player: Node3D) -> bool:
	return jobs.available(job, player)


func get_prompt() -> String:
	return "E: " + jobs.TITLES[job]


func interact(player: Node3D) -> void:
	jobs.begin(job, player, self)


func _part(parent: Node3D, at: Vector3, size: Vector3, col: Color, shape := "box") -> MeshInstance3D:
	var m := MeshInstance3D.new()
	match shape:
		"round":
			var ball := SphereMesh.new()
			ball.radial_segments = 12
			ball.rings = 6
			m.mesh = ball
		"drum":
			var drum := CylinderMesh.new()
			drum.height = 1
			drum.radial_segments = 20
			m.mesh = drum
		_: m.mesh = BoxMesh.new()
	parent.add_child(m)
	m.position = at
	m.scale = size
	ArtKit.paint(m, col, "wood" if col == OAK else "metal")
	return m


func _disc(at: Vector3, width: float, col: Color) -> void:
	_part(self, at, Vector3(width, 0.07, width), col, "drum").rotation.x = PI / 2


func _dial(at: Vector3) -> void:
	_disc(at, 0.36, GOLD)
	_disc(at + Vector3.BACK * 0.04, 0.30, Color("#ffeabe"))
	needle = Node3D.new()
	add_child(needle)
	needle.position = at + Vector3.BACK * 0.09
	_part(needle, Vector3(0, 0.055, 0), Vector3(0.022, 0.15, 0.02), Color("#a43828"))
	_disc(at + Vector3.BACK * 0.1, 0.046, IRON)


func _boiler() -> void:
	_part(self, Vector3(0, 0.7, 0), Vector3(1.05, 1.4, 0.84), TEAL, "drum")
	_part(self, Vector3(0, 1.35, 0), Vector3(1.03, 0.3, 0.83), IRON, "round")
	_part(self, Vector3(0, 1.76, 0), Vector3(0.32, 0.7, 0.32), IRON, "drum")
	for h: float in [0.1, 1.28, 1.39, 2.08]:
		_part(self, Vector3(0, h, 0), Vector3(0.39, 0.08, 0.39) if h > 2 else Vector3(1.1, 0.07, 0.89), GOLD, "drum")
	_disc(Vector3(0, 0.66, 0.4), 0.76, GOLD)
	_disc(Vector3(0, 0.66, 0.45), 0.65, IRON)
	for i in 5:
		_part(self, Vector3((i - 2) * 0.09, 0.61, 0.5), Vector3(0.12, 0.13 + 0.06 * (i % 2), 0.055), Color("#ff7623"), "round")
	flame = OmniLight3D.new()
	add_child(flame)
	flame.position = Vector3(0, 0.65, 0.8)
	flame.light_color = Color("#ff9133")
	flame.omni_range = 1.65
	_dial(Vector3(0, 1.24, 0.43))
	# Extra coal on top of DeckDressing's plain iron-bound bin.
	pile = Node3D.new()
	add_child(pile)
	pile.position = Vector3(1.2, 0.7, 0)
	for i in 17:
		var a := i * 2.4
		var r := sqrt(i / 17.0)
		_part(pile, Vector3(cos(a) * r * 0.37, 0.31 - r * 0.25, sin(a) * r * 0.28), Vector3(0.21, 0.16, 0.21), IRON.lightened(0.04 * (i % 3)), "round")
	tool = Node3D.new()
	add_child(tool)
	_part(tool, Vector3.ZERO, Vector3(0.33, 0.05, 0.38), IRON)
	_part(tool, Vector3(0, 0.06, 0.6), Vector3(0.055, 0.065, 1.05), OAK).rotation.x = -0.12
	_part(tool, Vector3(0, 0.09, 0), Vector3(0.25, 0.12, 0.29), IRON, "round")


func _bellows() -> void:
	_part(self, Vector3(0, 0.12, 0), Vector3(1.6, 0.24, 0.7), OAK)
	_part(self, Vector3(0.68, 0.87, 0), Vector3(0.24, 1.7, 0.24), TEAL, "drum")
	for h: float in [0.38, 0.55, 1.33, 1.7]:
		_part(self, Vector3(0.68, h, 0), Vector3(0.3, 0.075, 0.3), GOLD, "drum")
	_dial(Vector3(0.68, 1.42, 0.22))
	tool = Node3D.new()
	add_child(tool)
	tool.position = Vector3(0.53, 0.28, 0)
	for i in 6:
		var fold := Node3D.new()
		tool.add_child(fold)
		_part(fold, Vector3(-0.62, 0.02, 0), Vector3(1.24, 0.16, 0.59), Color("#713827") if i % 2 else OAK)
		if i == 5:
			_part(fold, Vector3(-0.81, 0.08, 0), Vector3(1.64, 0.09, 0.16), GOLD)
			_part(fold, Vector3(-1.6, 0.08, 0), Vector3(0.15, 0.64, 0.15), OAK, "drum").rotation.x = PI / 2


func _pipe() -> void:
	for x: float in [-0.65, 0.65]:
		_part(self, Vector3(x, 0.5, 0), Vector3(0.33, 1.0, 0.33), TEAL, "drum")
		_part(self, Vector3(x, 0.2, 0), Vector3(0.42, 0.14, 0.42), GOLD, "drum")
	_part(self, Vector3(0, 0.94, 0), Vector3(0.51, 1.67, 0.51), TEAL, "drum").rotation.z = PI / 2
	for x: float in [-0.8, -0.43, 0.43, 0.8]:
		_part(self, Vector3(x, 0.94, 0), Vector3(0.58, 0.1, 0.58), GOLD, "drum").rotation.z = PI / 2
	plate = _part(self, Vector3(0, 0.94, 0.26), Vector3(0.55, 0.42, 0.05), GOLD)
	for i in 4:
		var bolt := _part(self, _bolt(i), Vector3.ONE * 0.083, IRON, "round")
		bolt.name = "Bolt%d" % i
	jet = Node3D.new()
	add_child(jet)
	var steam := StandardMaterial3D.new()
	steam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	steam.albedo_color = Color(0.97, 1.0, 1.0, 0.69)
	for i in 7:
		var puff := _part(jet, Vector3.ZERO, Vector3.ONE, Color("#d7eeee"), "round")
		puff.material_override = steam
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tool = Node3D.new()
	add_child(tool)
	_part(tool, Vector3(0, -0.23, 0), Vector3(0.06, 0.51, 0.06), OAK)
	_part(tool, Vector3.ZERO, Vector3(0.25, 0.14, 0.14), GOLD)


func _bolt(i: int) -> Vector3:
	var d := Vector2.UP.rotated(i * PI / 2)
	return Vector3(0.2 * d.x, 0.94 - 0.15 * d.y, 0.31)


func _process(delta: float) -> void:
	age += delta
	var r: Dictionary = jobs.rounds.get(job, {})
	var t: float = jobs.display_time(r) if not r.is_empty() else 0.0
	var progress := 1.0 if job in jobs.done else minf(1, (t / jobs.SECONDS + float(r.get("hits", 0)) / 6) / 2)
	var active: bool = jobs.open(job)
	var swing := clampf((t - float(r.get("last", -1))) * 4, 0, 1)
	match job:
		"coal":
			flame.light_energy = (1.2 if active else 0.28) + progress * 3 + 0.12 * sin(age * 12)
			needle.rotation.z = 1.12 - 2.2 * progress
			pile.scale.y = maxf(0.06, 1.0 - progress)
			tool.visible = active
			var scoop := Vector3(1.15, 1.16, 0.27)
			var mouth := Vector3(0.06, 0.62, 0.64)
			var rest := Vector3(0.84, 0.7, 0.64)
			if r.get("loaded", false):
				tool.position = rest.lerp(scoop, swing)
			else:
				tool.position = scoop.lerp(mouth, minf(swing * 2, 1)).lerp(rest, maxf(0, swing * 2 - 1))
			tool.get_child(2).visible = r.get("loaded", false)
		"bellows":
			visible = active or job in jobs.done
			needle.rotation.z = -jobs.pressure(t) * 1.15
			for i in 6:
				tool.get_child(i).rotation.z = -i * (0.036 + swing * 0.088)
		"patch":
			tool.visible = not r.is_empty()
			var beat := int(t / 1.5)
			jet.position = _bolt(jobs.leak(beat))
			tool.position = _bolt(r.get("aim", 0)) + Vector3.BACK * (0.1 + swing * 0.27)
			tool.rotation.x = swing * 0.55
			jet.visible = active and r.get("beat", -1) != beat
			if jet.visible:
				for i in 7:
					var f := fmod(age * 1.15 + i / 7.0, 1.0)
					var puff: Node3D = jet.get_child(i)
					puff.transparency = f * f
					puff.position = Vector3(0.09 * sin(f * 9 + age), f * 1.08, 0.12 * f)
					puff.scale = Vector3.ONE * (0.05 + f * 0.16) * (1.0 - progress * 0.78)
