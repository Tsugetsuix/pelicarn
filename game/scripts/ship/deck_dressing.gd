extends Node3D
## Lived-in deck (looks only: no collision, no interactables, nothing synced,
## the same on every machine). The deck was "empty" in the video reviews; this
## adds the small things of the concept picture: flower boxes and terracotta
## pots (also on the cabin roofs, with ivy trailing down), brass lanterns (two
## of them light the deck at night), washing lines with towels and socks, rope
## coils, barrels, stacked crates (a fish emblem on food crates only), a plain
## iron-bound coal bin, buckets, a watering can and a bench.
##
## Placement rules (round 7 made the deck safe; see tests/smoke_deck_paths.gd):
## ship-local, deck top DECK_Y. Anything out on the walking floor is flat
## (coils, a bucket, a can: under 0.4 m); taller things stand against the rails
## or the cabins, never in the pen gate lane, the cabin walkways or in front of
## a station (winch (7, 5), paint locker (7.2, 11.1), davit (-6.3, 11.6), pump
## (5.7, 22.5), broom rack (-6.2, 22.5), nook store (-1.6, 40.6), basket stand,
## helm, hammock, ladders at z 2, the forward glide-off gaps). Pen interiors
## are left to pen_dressing.gd and the greenhouse model's own corner pots.
##
## Everything small is batched into MultiMeshes (one draw call per mesh and
## colour); the few barrels and buckets are prop instances with their scene
## file cleared so Solidify gives them no collider.
## Hooked by one line at the end of HullGuard.attach.

const DECK_Y := 8.0
## Side rails' inner face and where flower boxes sit against it.
const RAIL_IN := 7.7
const BOX_X := 7.42
## Seconds between night checks of the lanterns.
const POLL := 0.5
## Brightness of a lit lantern at night (a few small shadowless lights only).
const LANTERN_ENERGY := 0.9
const LANTERN_RANGE := 6.5
const GLASS_NIGHT_GLOW := 3.0
const GLASS_DAY_GLOW := 0.35

const TERRACOTTA := Color(0.78, 0.42, 0.27)
const TERRACOTTA_RIM := Color(0.86, 0.5, 0.33)
const SOIL := Color(0.26, 0.17, 0.11)
const LEAF_A := Color(0.3, 0.52, 0.25)
const LEAF_B := Color(0.42, 0.62, 0.3)
const FLOWERS: Array[Color] = [Color(0.93, 0.56, 0.66), Color(0.97, 0.95, 0.9), Color(0.98, 0.8, 0.32), Color(0.72, 0.58, 0.88)]
const WOOD := Color(0.66, 0.47, 0.3)
const WOOD_DARK := Color(0.45, 0.3, 0.19)
const BRASS := Color(0.82, 0.62, 0.3)
const IRON := Color(0.23, 0.23, 0.26)
const COAL := Color(0.07, 0.07, 0.08)
const ROPE := Color(0.84, 0.74, 0.54)
const ROPE_DARK := Color(0.7, 0.58, 0.4)
const TOWELS: Array[Color] = [Color(0.95, 0.92, 0.84), Color(0.9, 0.5, 0.42), Color(0.36, 0.6, 0.6)]
const TEAL := Color(0.3, 0.55, 0.55)
const LEAF_C := Color(0.22, 0.42, 0.22)
const MUSTARD := Color(0.93, 0.74, 0.32)
const ROSE := Color(0.92, 0.55, 0.55)
const TOMATO := Color(0.86, 0.26, 0.2)
const HOSE := Color(0.3, 0.52, 0.38)
const SACK := Color(0.8, 0.68, 0.48)
## Size of the soft glow card behind each lit lantern at night, and its strength.
const HALO_SIZE := 0.9
const HALO_NIGHT_ALPHA := 0.55
## Planters against the pens' outside glass: x of their centre (glass outer face is 5.56), height cap.
const GLASS_PLANT_X := 5.85
const GLASS_PLANT_MAX_H := 0.6

var _batches: Dictionary = {}
var _meshes: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _glass_mat: StandardMaterial3D = null
var _halo_mat: StandardMaterial3D = null
var _halo_xf: Array[Transform3D] = []
var _lights: Array[OmniLight3D] = []
var _poll_left := 0.0
## Round 9 (B14): the washing is batched on its own, and hidden on this
## machine while the camera is inside a line's cloth (it filled the screen).
const LAUNDRY_Z: Array[float] = [36.45, 39.4, 42.1]
const LAUNDRY_NEAR := 0.75
var _group := ""
var _laundry: Array[Node3D] = []


static func attach(ship: Node3D) -> void:
	if ship == null or ship.has_node("DeckDressing"):
		return
	var n := Node3D.new()
	n.set_script(load("res://scripts/ship/deck_dressing.gd"))
	n.name = "DeckDressing"
	ship.add_child(n)


func _ready() -> void:
	_rng.seed = 4217
	_make_meshes()
	_glass_mat = StandardMaterial3D.new()
	_glass_mat.albedo_color = Color(1.0, 0.82, 0.5)
	_glass_mat.emission_enabled = true
	_glass_mat.emission = Color(1.0, 0.72, 0.35)
	_glass_mat.emission_energy_multiplier = GLASS_DAY_GLOW
	_halo_mat = StandardMaterial3D.new()
	_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_halo_mat.no_depth_test = false
	_halo_mat.albedo_color = Color(1.0, 0.7, 0.35, 0.0)
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	_halo_mat.albedo_texture = tex
	_build_all()
	_flush()
	set_process(true)
	_update_night()


func _process(delta: float) -> void:
	_hide_laundry_near_camera()
	_poll_left -= delta
	if _poll_left <= 0.0:
		_poll_left = POLL
		_update_night()


func _hide_laundry_near_camera() -> void:
	if _laundry.is_empty():
		return
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var hide := false
	if cam:
		var p := to_local(cam.global_position)
		if absf(p.x) < 5.8 and p.y > DECK_Y + 1.3 and p.y < DECK_Y + 3.3:
			for z in LAUNDRY_Z:
				if absf(p.z - z) < LAUNDRY_NEAR:
					hide = true
					break
	if _laundry[0].visible == hide:
		for mi in _laundry:
			mi.visible = not hide


## True while the washing is hidden from this machine's camera (tests).
func laundry_hidden() -> bool:
	return not _laundry.is_empty() and not _laundry[0].visible


func _update_night() -> void:
	var clock := get_node_or_null("/root/GameClock")
	var hour: float = clock.time_of_day if clock else 12.0
	var night := FxKit.night_amount(hour)
	_glass_mat.emission_energy_multiplier = lerpf(GLASS_DAY_GLOW, GLASS_NIGHT_GLOW, night)
	_halo_mat.albedo_color.a = HALO_NIGHT_ALPHA * night
	for l in _lights:
		l.light_energy = LANTERN_ENERGY * night
		l.visible = night > 0.01


# --- Batching -----------------------------------------------------------------

func _make_meshes() -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.height = 1.0
	cyl.radial_segments = 12
	cyl.rings = 1
	var pot := CylinderMesh.new()
	pot.top_radius = 0.5
	pot.bottom_radius = 0.36
	pot.height = 1.0
	pot.radial_segments = 12
	pot.rings = 1
	var sph := SphereMesh.new()
	sph.radius = 0.5
	sph.height = 1.0
	sph.radial_segments = 8
	sph.rings = 4
	var tor := TorusMesh.new()
	tor.inner_radius = 0.35
	tor.outer_radius = 0.5
	tor.rings = 16
	tor.ring_segments = 6
	_meshes = {"box": box, "cyl": cyl, "pot": pot, "sph": sph, "tor": tor, "leaf": _two_sided([Vector3(0, 0, 0), Vector3(-0.3, 0.42, 0.04), Vector3(0, 1.0, 0), Vector3(0.3, 0.42, 0.04)]), "tri": _two_sided([Vector3(0, 0.12, 0), Vector3(0, -0.12, 0), Vector3(0.55, 0, 0)])}


## A flat polygon (fan from the first point) visible from both sides.
func _two_sided(pts: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [1.0, -1.0]:
		st.set_normal(Vector3(0, 0, side))
		for i in range(1, pts.size() - 1):
			var tri: Array = [pts[0], pts[i], pts[i + 1]]
			if side < 0.0:
				tri = [pts[0], pts[i + 1], pts[i]]
			for v in tri:
				st.add_vertex(v)
	return st.commit()


## Queues one piece: mesh name, colour, material kind, transform in ship space.
func _add(mesh: String, color: Color, kind: String, xf: Transform3D) -> void:
	var key := "%s%s|%s|%s" % [_group, mesh, color.to_html(), kind]
	if not _batches.has(key):
		_batches[key] = {"mesh": mesh, "color": color, "kind": kind, "xf": [], "group": _group}
	(_batches[key]["xf"] as Array).append(xf)


func _flush() -> void:
	for key in _batches:
		var b: Dictionary = _batches[key]
		var xs: Array = b["xf"]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _meshes[b["mesh"]]
		mm.instance_count = xs.size()
		for i in xs.size():
			mm.set_instance_transform(i, xs[i])
		var mi := MultiMeshInstance3D.new()
		mi.name = "Batch_" + String(key).replace("|", "_").replace("#", "")
		mi.multimesh = mm
		mi.material_override = ArtKit.material(b["color"], b["kind"])
		add_child(mi)
		if str(b.get("group", "")) == "laundry":
			_laundry.append(mi)
	_batches.clear()
	# Lantern glass: one emissive batch of its own.
	if not _glass_xf.is_empty():
		var gm := MultiMesh.new()
		gm.transform_format = MultiMesh.TRANSFORM_3D
		gm.mesh = _meshes["box"]
		gm.instance_count = _glass_xf.size()
		for i in _glass_xf.size():
			gm.set_instance_transform(i, _glass_xf[i])
		var gi := MultiMeshInstance3D.new()
		gi.name = "LanternGlass"
		gi.multimesh = gm
		gi.material_override = _glass_mat
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(gi)
	if not _halo_xf.is_empty():
		var hm := MultiMesh.new()
		hm.transform_format = MultiMesh.TRANSFORM_3D
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * HALO_SIZE
		hm.mesh = quad
		hm.instance_count = _halo_xf.size()
		for i in _halo_xf.size():
			hm.set_instance_transform(i, _halo_xf[i])
		var hi := MultiMeshInstance3D.new()
		hi.name = "LanternHalos"
		hi.multimesh = hm
		hi.material_override = _halo_mat
		hi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(hi)


var _glass_xf: Array[Transform3D] = []


## Transform of a piece placed `off` from `at`, scaled `size`, extra rotation `rot` (euler).
func _p(at: Transform3D, off: Vector3, size: Vector3, rot := Vector3.ZERO) -> Transform3D:
	return at * Transform3D(Basis.from_euler(rot).scaled_local(size), off)


func _at(x: float, z: float, yaw := 0.0, y := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, DECK_Y + y, z))


# --- Parts --------------------------------------------------------------------

func _leafy(at: Transform3D, off: Vector3, r: float) -> void:
	var c := LEAF_A if _rng.randf() < 0.5 else LEAF_B
	_add("sph", c, "matte", _p(at, off, Vector3(r, r * 0.8, r)))


func _flower(at: Transform3D, off: Vector3, r: float, col: Color) -> void:
	_add("sph", col, "matte", _p(at, off, Vector3(r, r * 0.7, r)))


## Terracotta pot with a bush and flowers; `s` scales it (1 is about 0.65 m tall).
func _pot(at: Transform3D, s: float, flower: Color) -> void:
	_add("pot", TERRACOTTA, "matte", _p(at, Vector3(0, 0.17 * s, 0), Vector3(0.4, 0.34, 0.4) * s))
	_add("cyl", TERRACOTTA_RIM, "matte", _p(at, Vector3(0, 0.355 * s, 0), Vector3(0.46, 0.06, 0.46) * s))
	_add("cyl", SOIL, "matte", _p(at, Vector3(0, 0.375 * s, 0), Vector3(0.38, 0.03, 0.38) * s))
	for i in 5:
		var a := TAU * float(i) / 5.0
		_leafy(at, Vector3(cos(a) * 0.13, 0.46, sin(a) * 0.13) * s, 0.26 * s)
	_leafy(at, Vector3(0, 0.55 * s, 0), 0.3 * s)
	for i in 6:
		var a2 := TAU * float(i) / 6.0 + 0.4
		_flower(at, Vector3(cos(a2) * 0.15, 0.58 + 0.06 * float(i % 2), sin(a2) * 0.15) * s, 0.11 * s, flower if i % 3 != 0 else FLOWERS[1])


## Long wooden flower box, its length along local x.
func _planter(at: Transform3D, length: float, flower_a: Color, flower_b: Color) -> void:
	_add("box", WOOD, "wood", _p(at, Vector3(0, 0.16, 0), Vector3(length, 0.32, 0.4)))
	_add("box", WOOD_DARK, "wood", _p(at, Vector3(0, 0.05, 0), Vector3(length + 0.04, 0.07, 0.42)))
	_add("box", BRASS, "metal", _p(at, Vector3(0, 0.3, 0), Vector3(length + 0.04, 0.035, 0.43)))
	_add("box", SOIL, "matte", _p(at, Vector3(0, 0.31, 0), Vector3(length - 0.06, 0.04, 0.33)))
	var n := int(length / 0.3)
	for i in n:
		var x := -length * 0.5 + (float(i) + 0.5) * length / float(n)
		_leafy(at, Vector3(x, 0.42, _rng.randf_range(-0.07, 0.07)), 0.3)
		_flower(at, Vector3(x + _rng.randf_range(-0.08, 0.08), 0.56 + _rng.randf_range(0.0, 0.07), _rng.randf_range(-0.1, 0.1)), 0.13, flower_a if i % 2 == 0 else flower_b)
		_flower(at, Vector3(x + 0.12, 0.5, _rng.randf_range(-0.12, 0.12)), 0.1, flower_b)
	# A few leaves spilling over the front edge.
	for i in n:
		var x2 := -length * 0.5 + (float(i) + 0.5) * length / float(n)
		_leafy(at, Vector3(x2, 0.27, 0.22), 0.16)


## A wooden crate with brass corners; `fish` adds the food-crate emblem on its local +z face.
func _crate(at: Transform3D, size: Vector3, fish: bool) -> void:
	var half := size * 0.5
	_add("box", WOOD, "wood", _p(at, Vector3(0, half.y, 0), size))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_add("box", BRASS, "metal", _p(at, Vector3(sx * (half.x - 0.01), half.y, sz * (half.z - 0.01)), Vector3(0.05, size.y + 0.02, 0.05)))
	_add("box", WOOD_DARK, "wood", _p(at, Vector3(0, size.y + 0.005, 0), Vector3(size.x + 0.02, 0.025, size.z + 0.02)))
	_add("box", WOOD_DARK, "wood", _p(at, Vector3(0, half.y, half.z + 0.005), Vector3(size.x * 0.9, 0.05, 0.015)))
	if fish:
		var z := half.z + 0.012
		_add("box", WOOD_DARK, "wood", _p(at, Vector3(0, half.y, z), Vector3(size.x * 0.5, size.y * 0.5, 0.02)))
		_add("sph", BRASS, "metal", _p(at, Vector3(-0.015, half.y, z + 0.012), Vector3(size.x * 0.34, size.y * 0.2, 0.02)))
		_add("box", BRASS, "metal", _p(at, Vector3(size.x * 0.2, half.y, z + 0.012), Vector3(size.y * 0.13, size.y * 0.13, 0.02), Vector3(0, 0, PI / 4.0)))


## A plain iron-bound coal bin (no emblem) heaped with coal.
func _coal_bin(at: Transform3D) -> void:
	var size := Vector3(1.0, 0.6, 0.75)
	_add("box", WOOD_DARK, "wood", _p(at, Vector3(0, 0.3, 0), size))
	for x in [-0.36, 0.0, 0.36]:
		_add("box", IRON, "metal", _p(at, Vector3(x, 0.3, 0), Vector3(0.07, 0.62, size.z + 0.03)))
	_add("box", IRON, "metal", _p(at, Vector3(0, 0.6, 0), Vector3(size.x + 0.04, 0.05, size.z + 0.04)))
	_add("box", IRON, "metal", _p(at, Vector3(0, 0.02, 0), Vector3(size.x + 0.04, 0.05, size.z + 0.04)))
	_add("box", IRON, "metal", _p(at, Vector3(0, 0.45, 0.385), Vector3(size.x, 0.05, 0.02)))
	_add("sph", COAL, "matte", _p(at, Vector3(0, 0.62, 0), Vector3(0.9, 0.36, 0.64)))
	for i in 7:
		_add("sph", COAL, "matte", _p(at, Vector3(_rng.randf_range(-0.35, 0.35), 0.72 + _rng.randf_range(0.0, 0.08), _rng.randf_range(-0.22, 0.22)), Vector3.ONE * _rng.randf_range(0.14, 0.2)))
	# A shovel leaning on it.
	_add("cyl", WOOD, "wood", _p(at, Vector3(0.62, 0.5, 0.0), Vector3(0.035, 1.0, 0.035), Vector3(0, 0, 0.18)))
	_add("box", IRON, "metal", _p(at, Vector3(0.68, 0.06, 0.0), Vector3(0.2, 0.02, 0.24), Vector3(0, 0, 0.18)))


## A flat coil of rope on the planks (under 0.25 m high): two layers of concentric
## rings in alternating tones so the spiral reads, plus the loose end.
func _coil(at: Transform3D, radius: float, col_a := ROPE, col_b := ROPE_DARK) -> void:
	var s := radius / 0.425
	var ring := 0
	for layer in 2:
		var rings := 4 - layer
		for i in rings:
			var k := 1.0 - 0.2 * float(i) - 0.1 * float(layer)
			var y := 0.06 + 0.1 * float(layer) * s
			_add("tor", col_a if ring % 2 == 0 else col_b, "canvas", _p(at, Vector3(0, y, 0), Vector3.ONE * s * k, Vector3(0.05 * float(ring % 3 - 1), 0, 0.05 * float(ring % 2))))
			ring += 1
	# The loose end.
	_add("cyl", col_a, "canvas", _p(at, Vector3(radius * 1.12, 0.045, 0.0), Vector3(0.06, radius * 0.7, 0.06), Vector3(0, 0, PI / 2.0)))


## A coiled garden hose with a brass nozzle.
func _hose(at: Transform3D, radius: float) -> void:
	_coil(at, radius, HOSE, HOSE.darkened(0.2))
	_add("cyl", BRASS, "metal", _p(at, Vector3(radius * 1.3, 0.06, 0.0), Vector3(0.07, 0.16, 0.07), Vector3(0, 0, PI / 2.0)))


## A stack of folded sacks (three layers, under 0.6 m).
func _sacks(at: Transform3D) -> void:
	for layer in 3:
		var n := 2 if layer < 2 else 1
		for i in n:
			var x := (float(i) - float(n - 1) * 0.5) * 0.42 + _rng.randf_range(-0.03, 0.03)
			var c := SACK if (i + layer) % 2 == 0 else SACK.darkened(0.12)
			var p := Vector3(x, 0.09 + 0.17 * float(layer), _rng.randf_range(-0.04, 0.04))
			_add("sph", c, "canvas", _p(at, p, Vector3(0.5, 0.2, 0.34), Vector3(0, _rng.randf_range(-0.2, 0.2), 0)))
			_add("box", SACK.darkened(0.3), "canvas", _p(at, p + Vector3(0.2, 0.0, 0.0), Vector3(0.04, 0.12, 0.3)))


func _watering_can(at: Transform3D) -> void:
	var zinc := Color(0.55, 0.62, 0.64)
	_add("cyl", zinc, "metal", _p(at, Vector3(0, 0.13, 0), Vector3(0.24, 0.26, 0.24)))
	_add("cyl", BRASS, "metal", _p(at, Vector3(0, 0.26, 0), Vector3(0.25, 0.025, 0.25)))
	_add("cyl", zinc, "metal", _p(at, Vector3(0.2, 0.2, 0), Vector3(0.04, 0.3, 0.04), Vector3(0, 0, -0.9)))
	_add("cyl", BRASS, "metal", _p(at, Vector3(0.31, 0.29, 0), Vector3(0.09, 0.03, 0.09), Vector3(0, 0, -0.9)))
	_add("tor", zinc, "metal", _p(at, Vector3(-0.15, 0.17, 0), Vector3(0.24, 0.24, 0.24) * 0.6, Vector3(PI / 2.0, 0, 0)))


func _bench(at: Transform3D, length: float) -> void:
	_add("box", WOOD, "wood", _p(at, Vector3(0, 0.43, 0), Vector3(length, 0.06, 0.4)))
	for sx in [-1.0, 1.0]:
		_add("box", WOOD_DARK, "wood", _p(at, Vector3(sx * (length * 0.5 - 0.12), 0.21, 0), Vector3(0.07, 0.42, 0.34)))
	_add("box", WOOD_DARK, "wood", _p(at, Vector3(0, 0.27, 0), Vector3(length - 0.2, 0.05, 0.05)))
	# A folded blanket on it.
	_add("box", Color(0.78, 0.36, 0.3), "canvas", _p(at, Vector3(length * 0.25, 0.49, 0), Vector3(0.5, 0.06, 0.34)))
	_add("box", Color(0.9, 0.82, 0.62), "canvas", _p(at, Vector3(length * 0.25, 0.54, 0), Vector3(0.46, 0.04, 0.3)))


## A brass wall lantern: back plate, arm, cap, glass, base. `at` faces out along local +z.
func _lantern(at: Transform3D, lit: bool) -> void:
	_add("box", BRASS, "metal", _p(at, Vector3(0, 0, -0.02), Vector3(0.1, 0.36, 0.03)))
	_add("box", BRASS, "metal", _p(at, Vector3(0, 0.12, 0.06), Vector3(0.04, 0.04, 0.14)))
	_add("cyl", BRASS, "metal", _p(at, Vector3(0, 0.06, 0.15), Vector3(0.17, 0.04, 0.17)))
	_add("cyl", BRASS, "metal", _p(at, Vector3(0, 0.09, 0.15), Vector3(0.08, 0.04, 0.08)))
	_add("cyl", BRASS, "metal", _p(at, Vector3(0, -0.15, 0.15), Vector3(0.15, 0.04, 0.15)))
	_glass_xf.append(_p(at, Vector3(0, -0.045, 0.15), Vector3(0.12, 0.2, 0.12)))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_add("box", BRASS, "metal", _p(at, Vector3(sx * 0.065, -0.045, 0.15 + sz * 0.065), Vector3(0.015, 0.2, 0.015)))
	if lit:
		_halo_xf.append(Transform3D(Basis(), at.origin + at.basis * Vector3(0, -0.045, 0.17)))
		var o := OmniLight3D.new()
		o.name = "LanternLight%d" % _lights.size()
		o.position = at.origin + at.basis * Vector3(0, -0.05, 0.4)
		o.omni_range = LANTERN_RANGE
		o.light_color = Color(1.0, 0.78, 0.5)
		o.shadow_enabled = false
		o.light_energy = 0.0
		add_child(o)
		_lights.append(o)


## A small brass standing lantern (about 0.3 m) with its own warm light at night.
func _lamp(at: Transform3D, lit: bool) -> void:
	_add("cyl", BRASS, "metal", _p(at, Vector3(0, 0.02, 0), Vector3(0.17, 0.04, 0.17)))
	_add("cyl", BRASS, "metal", _p(at, Vector3(0, 0.3, 0), Vector3(0.17, 0.04, 0.17)))
	_add("cyl", BRASS, "metal", _p(at, Vector3(0, 0.34, 0), Vector3(0.08, 0.04, 0.08)))
	_add("tor", BRASS, "metal", _p(at, Vector3(0, 0.4, 0), Vector3(0.12, 0.12, 0.12), Vector3(PI / 2.0, 0, 0)))
	_glass_xf.append(_p(at, Vector3(0, 0.16, 0), Vector3(0.12, 0.22, 0.12)))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_add("box", BRASS, "metal", _p(at, Vector3(sx * 0.065, 0.16, sz * 0.065), Vector3(0.015, 0.26, 0.015)))
	if lit:
		_halo_xf.append(Transform3D(Basis(), at.origin + at.basis * Vector3(0, 0.17, 0)))
		var o := OmniLight3D.new()
		o.name = "LampLight%d" % _lights.size()
		o.position = at.origin + at.basis * Vector3(0, 0.35, 0)
		o.omni_range = LANTERN_RANGE
		o.light_color = Color(1.0, 0.78, 0.5)
		o.shadow_enabled = false
		o.light_energy = 0.0
		add_child(o)
		_lights.append(o)


## A thin rope segment between two ship-space points.
func _line_seg(a: Vector3, b: Vector3, thick: float, col: Color) -> void:
	var d := b - a
	var len := d.length()
	if len < 0.001:
		return
	var basis := Basis(Quaternion(Vector3.UP, d / len)).scaled_local(Vector3(thick, len, thick))
	_add("cyl", col, "canvas", Transform3D(basis, (a + b) * 0.5))


## A sagging washing line from `a` to `b` (ship space). Hangs `items` pieces on it.
func _washing_line(a: Vector3, b: Vector3, sag: float, items: Array) -> void:
	var seg := 14
	var prev := a
	for i in range(1, seg + 1):
		var t := float(i) / float(seg)
		var p := a.lerp(b, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		_line_seg(prev, p, 0.022, ROPE_DARK)
		prev = p
	for it in items:
		var t2: float = it["t"]
		var p2 := a.lerp(b, t2)
		p2.y -= sag * 4.0 * t2 * (1.0 - t2)
		var yaw := atan2(b.x - a.x, b.z - a.z) + PI / 2.0
		var at := Transform3D(Basis(Vector3.UP, yaw + float(it.get("swing", 0.0))), p2)
		match it["kind"]:
			"towel":
				var w: float = it.get("w", 0.42)
				var h: float = it.get("h", 0.62)
				var c: Color = it["color"]
				var sc: Color = it.get("stripe_col", c.lightened(0.5))
				_add("box", c, "canvas", _p(at, Vector3(0, -h * 0.5 - 0.03, 0), Vector3(w, h, 0.03)))
				# Two bands near the hem and a thin one above, on both faces.
				for face in [1.0, -1.0]:
					_add("box", sc, "canvas", _p(at, Vector3(0, -h * 0.74, face * 0.017), Vector3(w, 0.07, 0.01)))
					_add("box", sc, "canvas", _p(at, Vector3(0, -h * 0.62, face * 0.017), Vector3(w, 0.03, 0.01)))
					_add("box", sc, "canvas", _p(at, Vector3(0, -h * 0.3, face * 0.017), Vector3(w, 0.035, 0.01)))
				_add("box", c.darkened(0.15), "canvas", _p(at, Vector3(0, -h - 0.04, 0), Vector3(w, 0.03, 0.04)))
				_add("box", WOOD, "wood", _p(at, Vector3(-w * 0.3, -0.0, 0), Vector3(0.03, 0.08, 0.06)))
				_add("box", WOOD, "wood", _p(at, Vector3(w * 0.3, -0.0, 0), Vector3(0.03, 0.08, 0.06)))
			"shirt":
				var shc: Color = it["color"]
				_add("box", shc, "canvas", _p(at, Vector3(0, -0.3, 0), Vector3(0.34, 0.46, 0.03)))
				for sx in [-1.0, 1.0]:
					_add("box", shc.darkened(0.08), "canvas", _p(at, Vector3(sx * 0.24, -0.14, 0), Vector3(0.22, 0.1, 0.03), Vector3(0, 0, sx * -0.5)))
				_add("box", shc.lightened(0.45), "canvas", _p(at, Vector3(0, -0.2, 0.017), Vector3(0.34, 0.05, 0.01)))
				_add("box", WOOD, "wood", _p(at, Vector3(-0.1, 0.0, 0), Vector3(0.03, 0.08, 0.06)))
				_add("box", WOOD, "wood", _p(at, Vector3(0.1, 0.0, 0), Vector3(0.03, 0.08, 0.06)))
			"sock":
				var sc: Color = it["color"]
				_add("box", sc, "canvas", _p(at, Vector3(0, -0.2, 0), Vector3(0.12, 0.34, 0.03)))
				_add("box", Color(0.75, 0.4, 0.3), "canvas", _p(at, Vector3(0, -0.07, 0.016), Vector3(0.12, 0.06, 0.01)))
				_add("box", sc.darkened(0.12), "canvas", _p(at, Vector3(0.06, -0.37, 0), Vector3(0.14, 0.1, 0.03)))
				_add("box", WOOD, "wood", _p(at, Vector3(0, 0, 0), Vector3(0.03, 0.08, 0.06)))


## One flat leaf (a diamond, tip up) at `p`, `h` long, turned by `euler`.
func _leaf(p: Vector3, h: float, col: Color, euler: Vector3) -> void:
	_add("leaf", col, "matte", Transform3D(Basis.from_euler(euler).scaled_local(Vector3(h * 1.0, h, h)), p))


## A trailing ivy strand: a thin stem down the post with clusters of small flat
## leaves, thicker near the top and thinning out towards the trailing end.
func _ivy(top: Vector3, drop: float, side: float) -> void:
	_add("cyl", LEAF_C.darkened(0.3), "matte", Transform3D(Basis().scaled(Vector3(0.025, drop, 0.025)), top + Vector3(side * 0.03, -drop * 0.5, 0)))
	var n := int(drop / 0.07)
	for i in n:
		var t := float(i) / float(n)
		var count := 4 if t < 0.5 else 3
		for j in count:
			var p := top + Vector3(side * 0.05 + _rng.randf_range(-0.07, 0.07), -drop * t, _rng.randf_range(-0.12, 0.12))
			var col: Color = [LEAF_A, LEAF_B, LEAF_C][_rng.randi() % 3]
			_leaf(p, 0.3 * (1.0 - 0.4 * t), col, Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(0.0, TAU), PI + _rng.randf_range(-0.7, 0.7)))
	# A tail of single hanging leaves past the cluster.
	for k in 3:
		_leaf(top + Vector3(side * 0.05 + _rng.randf_range(-0.05, 0.05), -drop - 0.07 * float(k), _rng.randf_range(-0.08, 0.08)), 0.18, LEAF_B, Vector3(0, _rng.randf_range(0.0, TAU), PI))


## Low planter against a pen's outside glass (never over GLASS_PLANT_MAX_H):
## "herb" = leafy clumps, "tomato" = staked plants with red fruit, "flower".
func _garden(at: Transform3D, length: float, kind: String) -> void:
	_add("box", WOOD, "wood", _p(at, Vector3(0, 0.14, 0), Vector3(length, 0.28, 0.38)))
	_add("box", WOOD_DARK, "wood", _p(at, Vector3(0, 0.04, 0), Vector3(length + 0.04, 0.07, 0.4)))
	_add("box", BRASS, "metal", _p(at, Vector3(0, 0.27, 0), Vector3(length + 0.04, 0.03, 0.41)))
	_add("box", SOIL, "matte", _p(at, Vector3(0, 0.28, 0), Vector3(length - 0.06, 0.03, 0.31)))
	var room := GLASS_PLANT_MAX_H - 0.3
	var n := int(length / 0.34)
	for i in n:
		var x := -length * 0.5 + (float(i) + 0.5) * length / float(n)
		match kind:
			"tomato":
				_add("cyl", WOOD_DARK, "wood", _p(at, Vector3(x, 0.3 + room * 0.5, 0), Vector3(0.025, room, 0.025)))
				for j in 3:
					_leaf(_p(at, Vector3(x + _rng.randf_range(-0.07, 0.07), 0.32 + 0.09 * float(j), _rng.randf_range(-0.06, 0.06)), Vector3.ONE).origin, 0.17, LEAF_A if j % 2 == 0 else LEAF_B, Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(0.0, TAU), _rng.randf_range(-0.5, 0.5)))
				for j in 2:
					_add("sph", TOMATO, "matte", _p(at, Vector3(x + _rng.randf_range(-0.09, 0.09), 0.36 + 0.1 * float(j), _rng.randf_range(0.04, 0.1)), Vector3.ONE * 0.07))
			"herb":
				for j in 5:
					var a := TAU * float(j) / 5.0 + float(i)
					_leaf(_p(at, Vector3(x + cos(a) * 0.05, 0.3, sin(a) * 0.05), Vector3.ONE).origin, 0.2 + 0.04 * float(j % 2), [LEAF_A, LEAF_B, LEAF_C][j % 3], Vector3(cos(a) * 0.7, a, sin(a) * 0.7))
			_:
				for j in 3:
					_leaf(_p(at, Vector3(x + _rng.randf_range(-0.08, 0.08), 0.3, _rng.randf_range(-0.07, 0.07)), Vector3.ONE).origin, 0.17, LEAF_B, Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(0.0, TAU), 0))
				_flower(at, Vector3(x, 0.47 + _rng.randf_range(0.0, 0.05), 0), 0.1, FLOWERS[i % FLOWERS.size()])
				_flower(at, Vector3(x + 0.1, 0.42, 0.06), 0.08, FLOWERS[(i + 1) % FLOWERS.size()])


## A small brass chimney with a flared cap (cabin roofs).
func _chimney(at: Transform3D) -> void:
	_add("cyl", TEAL.darkened(0.35), "matte", _p(at, Vector3(0, 0.3, 0), Vector3(0.26, 0.6, 0.26)))
	_add("cyl", BRASS, "metal", _p(at, Vector3(0, 0.62, 0), Vector3(0.34, 0.06, 0.34)))
	_add("pot", BRASS, "metal", _p(at, Vector3(0, 0.74, 0), Vector3(0.3, 0.18, 0.3), Vector3(PI, 0, 0)))
	_add("sph", BRASS, "metal", _p(at, Vector3(0, 0.86, 0), Vector3(0.08, 0.08, 0.08)))


## A brass pole with a pennant streaming towards local +x.
func _pennant(at: Transform3D, col: Color) -> void:
	_add("cyl", BRASS, "metal", _p(at, Vector3(0, 0.55, 0), Vector3(0.035, 1.1, 0.035)))
	_add("sph", BRASS, "metal", _p(at, Vector3(0, 1.12, 0), Vector3(0.07, 0.07, 0.07)))
	_add("tri", col, "canvas", _p(at, Vector3(0.02, 0.95, 0), Vector3(1.0, 0.8, 1.0), Vector3(0, 0.1, 0)))
	_add("tri", col.lightened(0.45), "canvas", _p(at, Vector3(0.02, 0.95, 0.002), Vector3(0.45, 0.4, 1.0), Vector3(0, 0.1, 0)))


func _prop(prop_name: String, at: Transform3D, scale := 1.0) -> void:
	var p := ArtKit.prop(prop_name, false)
	if p == null:
		return
	p.scene_file_path = ""
	p.transform = at
	p.scale = Vector3.ONE * scale
	add_child(p)


func _bucket(at: Transform3D) -> void:
	var packed := load("res://assets/care/bucket.glb") as PackedScene
	if packed == null:
		return
	var b := packed.instantiate() as Node3D
	b.scene_file_path = ""
	b.transform = at
	add_child(b)


# --- Layout -------------------------------------------------------------------

func _build_all() -> void:
	_rails()
	_cabins()
	_stores()
	_group = "laundry"
	_lines()
	_group = ""


## Flower boxes, bench and floor bits against the side rails (z positions between
## the stations listed in the header).
func _rails() -> void:
	# Starboard (+x).
	_planter(_at(BOX_X, 17.0, PI / 2.0), 2.4, FLOWERS[0], FLOWERS[1])
	_planter(_at(BOX_X, 28.5, PI / 2.0), 2.4, FLOWERS[2], FLOWERS[3])
	_watering_can(_at(7.15, 19.6, 0.5))
	_bucket(_at(7.25, 21.2, 0.0))
	_bucket(_at(7.35, 25.4, 1.2))
	_coil(_at(6.8, 24.5, 0.3), 0.5)
	_hose(_at(7.0, 22.9, 1.0), 0.28)
	# Port (-x).
	_planter(_at(-BOX_X, 18.0, PI / 2.0), 2.4, FLOWERS[1], FLOWERS[0])
	_planter(_at(-BOX_X, 27.0, PI / 2.0), 2.0, FLOWERS[3], FLOWERS[2])
	_bench(_at(-7.45, 31.2, PI / 2.0), 1.6)
	_coil(_at(-6.9, 14.2, 1.0), 0.55)
	_sacks(_at(-7.25, 20.3, PI / 2.0))
	_garden_row()
	# Forward: barrels and a crate stack on the port side, crates on the starboard.
	_prop("barrel", _at(-7.15, 6.4), 1.0)
	_prop("barrel", _at(-7.2, 7.4, 0.7), 1.0)
	_crate(_at(-7.15, 8.6, PI / 2.0), Vector3(0.7, 0.55, 0.7), true)
	_crate(_at(-7.15, 8.6, PI / 2.0, 0.55), Vector3(0.55, 0.4, 0.55), false)
	_crate(_at(7.2, 8.0, -PI / 2.0), Vector3(0.7, 0.6, 0.7), false)
	_crate(_at(7.25, 8.8, -PI / 2.0 - 0.15), Vector3(0.55, 0.45, 0.55), true)
	# Standing lanterns that light the deck at night: on the crate stack, a forward
	# crate, the bench and the coal bin side crate.
	_lamp(_at(-7.15, 8.6, 0.0, 0.95), true)
	_lamp(_at(7.25, 8.8, 0.0, 0.45), true)
	_lamp(_at(-7.45, 31.2, 0.0, 0.46), true)


## Herb, tomato and flower planters against the pens' outside glass sides and pots at
## the greenhouse corners (pens at z 15 and 30, glass x +-5.4, z +-5.3). Between the
## pens (z 20.3-24.7: pump, broom rack) and in the gate lanes nothing stands.
func _garden_row() -> void:
	var kinds := ["herb", "tomato", "flower", "tomato", "herb", "flower", "herb", "tomato"]
	var k := 0
	for pen_z: float in [15.0, 30.0]:
		for s: float in [-1.0, 1.0]:
			for dz: float in [-2.2, 2.2]:
				_garden(_at(s * GLASS_PLANT_X, pen_z + dz, PI / 2.0), 1.9, kinds[k % kinds.size()])
				k += 1
			# Corner pots at both ends of the side.
			_pot(_at(s * (GLASS_PLANT_X + 0.1), pen_z - 5.2), 0.8, FLOWERS[k % FLOWERS.size()])
			_pot(_at(s * (GLASS_PLANT_X + 0.1), pen_z + 5.2), 0.8, FLOWERS[(k + 2) % FLOWERS.size()])
			k += 1


## The two starboard and port back-deck corners: coal bin, crates, pots by the cabins.
func _stores() -> void:
	_coal_bin(_at(7.0, 33.3, -PI / 2.0))
	_crate(_at(-7.2, 33.6, PI / 2.0), Vector3(0.6, 0.5, 0.6), true)
	_crate(_at(-7.2, 34.4, PI / 2.0 - 0.1), Vector3(0.5, 0.4, 0.5), false)
	_prop("barrel", _at(7.25, 34.6, 0.3), 1.0)
	# Pots on the walkway-side corners of the cabins (z 36.2 is the gap behind the pens).
	_pot(_at(7.35, 36.1), 1.0, FLOWERS[0])
	_pot(_at(-7.35, 36.1), 1.0, FLOWERS[2])


## Cabin roofs (top y DECK_Y + 2.7): pots, trailing ivy, lanterns on the front posts.
func _cabins() -> void:
	var top := 2.7
	for s: float in [-1.0, 1.0]:
		var xs: float = s * 5.7
		# Pots on the roof's front edge at both cabins.
		_pot(_at(xs, 37.0, 0.0, top), 0.95, FLOWERS[0 if s < 0.0 else 3])
		_pot(_at(s * 6.5, 41.3, 0.0, top), 0.9, FLOWERS[2 if s < 0.0 else 1])
		# Chimney cap on the first cabin's roof, a pennant on the second's.
		_chimney(_at(s * 7.1, 38.3, 0.0, top + 0.1))
		_pennant(_at(s * 7.15, 42.0, PI * 0.5, top + 0.1), Color(0.9, 0.5, 0.42) if s > 0.0 else TEAL)
		# Ivy trailing down the outer cabin posts (never across a doorway).
		_ivy(Vector3(s * 5.12, DECK_Y + top - 0.1, 36.62), 1.6, s)
		_ivy(Vector3(s * 5.12, DECK_Y + top - 0.1, 42.2), 1.3, s)
		# Lanterns on the front post between the two cabins (z 39.4) and by the outer one.
		var face: float = -s * PI / 2.0
		_lantern(_at(s * 5.2, 39.4, face, 1.7), true)
		_lantern(_at(s * 5.2, 36.5, face, 1.7), true)
		_lantern(_at(s * 5.2, 42.3, face, 1.7), false)


## Washing lines across the back deck, over the walkway (2.4+ m up).
func _lines() -> void:
	var y := DECK_Y + 2.55
	var items_a := [
		{"kind": "towel", "t": 0.08, "color": TOWELS[0], "stripe_col": TEAL, "swing": 0.05},
		{"kind": "towel", "t": 0.2, "color": TOWELS[1], "stripe_col": TOWELS[0], "w": 0.5, "h": 0.7},
		{"kind": "sock", "t": 0.3, "color": TOWELS[0]},
		{"kind": "sock", "t": 0.34, "color": TOWELS[2]},
		{"kind": "towel", "t": 0.5, "color": TOWELS[2], "stripe_col": MUSTARD, "w": 0.46},
		{"kind": "towel", "t": 0.66, "color": MUSTARD, "stripe_col": ROSE, "w": 0.4, "h": 0.55},
		{"kind": "sock", "t": 0.78, "color": TOWELS[1]},
		{"kind": "sock", "t": 0.82, "color": TOWELS[0]},
		{"kind": "towel", "t": 0.92, "color": ROSE, "stripe_col": TOWELS[0], "w": 0.44},
	]
	_washing_line(Vector3(-5.3, y, 36.45), Vector3(5.3, y, 36.45), 0.35, items_a)
	var items_b := [
		{"kind": "sock", "t": 0.2, "color": TOWELS[2]},
		{"kind": "sock", "t": 0.24, "color": TOWELS[1]},
		{"kind": "towel", "t": 0.45, "color": TOWELS[0], "stripe_col": TOWELS[1], "w": 0.5, "h": 0.75},
		{"kind": "shirt", "t": 0.6, "color": Color(0.4, 0.6, 0.78)},
		{"kind": "sock", "t": 0.7, "color": TOWELS[0]},
		{"kind": "sock", "t": 0.74, "color": TOWELS[2]},
		{"kind": "towel", "t": 0.88, "color": TOWELS[2], "stripe_col": TOWELS[0], "w": 0.42, "h": 0.6},
	]
	_washing_line(Vector3(-5.3, y + 0.15, 42.1), Vector3(5.3, y + 0.15, 42.1), 0.3, items_b)
	# A short peg line between the cabins' lanterns (z 39.4): socks and a shirt.
	var items_c := [
		{"kind": "sock", "t": 0.18, "color": ROSE},
		{"kind": "sock", "t": 0.22, "color": MUSTARD},
		{"kind": "shirt", "t": 0.45, "color": TOWELS[0]},
		{"kind": "sock", "t": 0.7, "color": TOWELS[2]},
		{"kind": "sock", "t": 0.74, "color": TOWELS[1]},
	]
	_washing_line(Vector3(-4.9, y + 0.1, 39.4), Vector3(4.9, y + 0.1, 39.4), 0.28, items_c)
