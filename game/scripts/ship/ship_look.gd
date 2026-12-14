class_name ShipLook
extends Node3D
## Paints the Pelicarn from the crew's picks (Livery autoload, options in
## LiveryDB): hull paint, feather colour, a pattern on the canvas gasbag,
## a brass figurehead on the beak and strings of deck lights that glow at night.
## Looks only: every machine works it out from Livery (synced), nothing here is
## shared or saved. Added by pelicarn_ship.gd (`ShipLook.attach(ship)`).
##
## For the art thread: the figurehead is `ShipLook/Figurehead` (a `Plinth` and a
## `Figure`), the lights are `ShipLook/DeckLights` (`Wire`, `Bulbs` MultiMesh,
## `Glow<n>` lights). Hull/feather/balloon surfaces are found by material name
## (LiveryDB.*_MATERIALS), so a re-exported ship keeps working if the names stay.

const PATTERN_SHADER := preload("res://shaders/balloon_pattern.gdshader")
const HULL_SHADER := preload("res://shaders/hull_paint.gdshader")
const BULB_SHADER := preload("res://shaders/deck_bulb.gdshader")
const BRASS := Color(0.86, 0.66, 0.3)

## Deck light strings: ship-space supports (x, z); a string runs between
## neighbours, sagging SAG metres, at LIGHT_Y over the deck.
const LIGHT_Y := 12.2
const SAG := 0.7
const LIGHT_RUNS := [
	[Vector2(-7.4, -10.0), Vector2(-7.6, 2.0), Vector2(-7.6, 14.0), Vector2(-7.6, 26.0), Vector2(-7.4, 34.0)],
	[Vector2(7.4, -10.0), Vector2(7.6, 2.0), Vector2(7.6, 14.0), Vector2(7.6, 26.0), Vector2(7.4, 34.0)],
	[Vector2(-7.4, -10.0), Vector2(0.0, -11.0), Vector2(7.4, -10.0)],
	[Vector2(-7.4, 34.0), Vector2(0.0, 33.5), Vector2(7.4, 34.0)],
]
const BULB_SPACING := 1.2
const GLOW_SPOTS := [Vector3(-5.0, 11.0, 0.0), Vector3(5.0, 11.0, 0.0), Vector3(-5.0, 11.0, 22.0), Vector3(5.0, 11.0, 22.0)]

var ship: Node3D
## [MeshInstance3D, surface, source material] per painted part.
var _hull: Array = []
var _feathers: Array = []
var _balloon: Array = []
var _pattern: ShaderMaterial
var _hull_paint: ShaderMaterial
var _figure_kind := "?"
var _lights_kind := "?"
var _bulb_mat: ShaderMaterial
var _glows: Array[OmniLight3D] = []
var _night := -1.0


static func attach(s: Node3D) -> ShipLook:
	if s.has_node("ShipLook"):
		return s.get_node("ShipLook")
	var l := ShipLook.new()
	l.name = "ShipLook"
	s.add_child(l)
	return l


func _ready() -> void:
	ship = get_parent() as Node3D
	_find_surfaces()
	var lv := get_node_or_null("/root/Livery")
	if lv:
		lv.changed.connect(refresh)
	refresh()


func _find_surfaces() -> void:
	var model := ship.get_node_or_null("Model")
	if model == null:
		return
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			if src == null:
				continue
			var rn := src.resource_name
			if rn in LiveryDB.HULL_MATERIALS and mi.name == "Pelicarn_mesh":
				_hull.append([mi, s, src])
			if rn in LiveryDB.FEATHER_MATERIALS and not mi.name.begins_with("Envelope"):
				_feathers.append([mi, s, src])
			elif rn in LiveryDB.BALLOON_MATERIALS and mi.name == LiveryDB.BALLOON_MESH:
				_balloon.append([mi, s, src])


## Repaints everything from Livery.
func refresh() -> void:
	var lv := get_node_or_null("/root/Livery")
	if lv == null:
		return
	_paint(_feathers, lv.value("feathers"))
	_paint_hull(lv.value("hull"))
	_paint_balloon(int(lv.value("balloon")), lv.value("balloon_paint"))
	var fig := str(lv.value("figurehead"))
	if fig != _figure_kind:
		_figure_kind = fig
		_build_figure(fig)
	var lights := str(lv.value("lights"))
	if lights != _lights_kind:
		_lights_kind = lights
		_build_lights(lights)


## A toon material like the model's own, in another colour (null = original).
static func recolour(src: Material, col: Variant) -> Material:
	if col == null or not (src is BaseMaterial3D):
		return LookToonify.toon_for(src)
	var dup := (src as BaseMaterial3D).duplicate() as BaseMaterial3D
	dup.albedo_color = col
	return LookToonify.toon_for(dup)


func _prepare(mi: MeshInstance3D) -> void:
	# Convert the whole mesh to toon first, so LookToonify never skips the
	# other surfaces once we have overridden ours.
	if not mi.has_meta("toonified"):
		LookToonify.convert_mesh(mi)


func _paint(list: Array, col: Variant) -> void:
	for e in list:
		var mi: MeshInstance3D = e[0]
		_prepare(mi)
		var m := recolour(e[2], col)
		if m:
			mi.set_surface_override_material(e[1], m)


## Hull paint: a second pass over the feather material, aft of the chest only.
func _paint_hull(col: Variant) -> void:
	for e in _hull:
		var mi: MeshInstance3D = e[0]
		var base := mi.get_surface_override_material(e[1])
		if base == null:
			continue
		if col == null:
			if base.next_pass == _hull_paint and _hull_paint != null:
				var own := base.duplicate() as Material
				own.next_pass = null
				mi.set_surface_override_material(e[1], own)
			continue
		if _hull_paint == null:
			_hull_paint = ShaderMaterial.new()
			_hull_paint.shader = HULL_SHADER
			_hull_paint.render_priority = 1
			# Ship-space limits into the mesh's own space.
			var to_mesh := _ship_to_mesh(mi)
			var p := to_mesh * Vector3(0.0, LiveryDB.HULL_BELOW_Y, LiveryDB.HULL_FROM_Z)
			_hull_paint.set_shader_parameter("from_z", p.z)
			_hull_paint.set_shader_parameter("below_y", p.y)
		_hull_paint.set_shader_parameter("paint", col)
		if base.next_pass != _hull_paint:
			var own := base.duplicate() as Material
			own.next_pass = _hull_paint
			mi.set_surface_override_material(e[1], own)


func _ship_to_mesh(mi: MeshInstance3D) -> Transform3D:
	return _rel(ship, mi).affine_inverse()


func _paint_balloon(pattern: int, paints: Variant) -> void:
	if _balloon.is_empty():
		return
	if _pattern == null:
		_pattern = ShaderMaterial.new()
		_pattern.shader = PATTERN_SHADER
		_pattern.render_priority = 1
		var mi: MeshInstance3D = _balloon[0][0]
		var box := mi.mesh.get_aabb()
		_pattern.set_shader_parameter("bag_center", box.get_center())
		_pattern.set_shader_parameter("bag_half", box.size * 0.5)
	_pattern.set_shader_parameter("pattern", pattern)
	if paints is Array and (paints as Array).size() >= 2:
		_pattern.set_shader_parameter("paint_a", paints[0])
		_pattern.set_shader_parameter("paint_b", paints[1])
	for e in _balloon:
		var mi: MeshInstance3D = e[0]
		_prepare(mi)
		var base := LookToonify.toon_for(e[2])
		if base == null:
			continue
		# Our own copy: the gasbag's toon material is shared with the wings.
		var own := base.duplicate() as Material
		own.next_pass = _pattern if pattern > 0 else null
		mi.set_surface_override_material(e[1], own)


# --- Figurehead -----------------------------------------------------------------------

static func brass() -> Material:
	var b := StandardMaterial3D.new()
	b.resource_name = "figure_brass"
	b.albedo_color = BRASS
	b.metallic = 0.8
	b.roughness = 0.35
	var m := LookToonify.toon_for(b)
	return m if m else b


func _mesh(parent: Node3D, n: String, mesh: Mesh, at: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.position = at
	mi.rotation = rot
	mi.material_override = brass()
	parent.add_child(mi)
	return mi


func _build_figure(kind: String) -> void:
	var old := get_node_or_null("Figurehead")
	if old:
		old.free()
	if kind == "none" or kind == "":
		return
	var root := Node3D.new()
	root.name = "Figurehead"
	root.position = LiveryDB.FIGURE_SPOT
	add_child(root)
	var plinth := CylinderMesh.new()
	plinth.top_radius = 0.9
	plinth.bottom_radius = 1.1
	plinth.height = 0.35
	plinth.radial_segments = 20
	_mesh(root, "Plinth", plinth, Vector3.ZERO)
	var fig := Node3D.new()
	fig.name = "Figure"
	fig.position = Vector3(0, 0.18, 0)
	root.add_child(fig)
	match kind:
		"sun":
			var s := SphereMesh.new()
			s.radius = 0.7
			s.height = 1.4
			_mesh(fig, "Disc", s, Vector3(0, 1.3, 0))
			for i in 12:
				var ray := CylinderMesh.new()
				ray.top_radius = 0.0
				ray.bottom_radius = 0.17
				ray.height = 0.7
				ray.radial_segments = 6
				var a := TAU * i / 12.0
				_mesh(fig, "Ray%d" % i, ray, Vector3(0, 1.3, 0) + Vector3(sin(a), cos(a), 0) * 1.0, Vector3(0, 0, -a))
		"bell":
			var bell := CylinderMesh.new()
			bell.top_radius = 0.35
			bell.bottom_radius = 0.75
			bell.height = 1.1
			bell.radial_segments = 20
			_mesh(fig, "Bell", bell, Vector3(0, 1.0, 0))
			var lip := TorusMesh.new()
			lip.inner_radius = 0.66
			lip.outer_radius = 0.82
			_mesh(fig, "Lip", lip, Vector3(0, 0.46, 0))
			var top := SphereMesh.new()
			top.radius = 0.36
			top.height = 0.5
			_mesh(fig, "Crown", top, Vector3(0, 1.58, 0))
			var yoke := TorusMesh.new()
			yoke.inner_radius = 0.16
			yoke.outer_radius = 0.26
			_mesh(fig, "Yoke", yoke, Vector3(0, 1.86, 0), Vector3(PI / 2.0, 0, 0))
		"star":
			for i in 8:
				var spike := CylinderMesh.new()
				spike.top_radius = 0.0
				spike.bottom_radius = 0.22
				spike.height = 1.1 if i % 2 == 0 else 0.65
				spike.radial_segments = 4
				var a := TAU * i / 8.0
				var dir := Vector3(sin(a), cos(a), 0)
				_mesh(fig, "Point%d" % i, spike, Vector3(0, 1.35, 0) + dir * spike.height * 0.5, Vector3(0, 0, -a))
			var hub := SphereMesh.new()
			hub.radius = 0.28
			hub.height = 0.56
			_mesh(fig, "Hub", hub, Vector3(0, 1.35, 0))
		_:
			if kind.begins_with("species:"):
				_brass_animal(fig, kind.substr(8))


## A brass statue of a species, from its own model, standing on the plinth.
func _brass_animal(fig: Node3D, species_id: String) -> void:
	var path := "res://assets/creatures/%s/%s.glb" % [species_id, species_id]
	if not ResourceLoader.exists(path):
		var s := SphereMesh.new()
		s.radius = 0.6
		s.height = 1.2
		_mesh(fig, "Stand", s, Vector3(0, 0.6, 0))
		return
	var model := (load(path) as PackedScene).instantiate() as Node3D
	model.name = "Animal"  # LookToonify leaves it alone
	fig.add_child(model)
	model.add_to_group("no_toon")
	var mat := brass()
	for n in model.find_children("*", "", true, false):
		if n is MeshInstance3D:
			(n as MeshInstance3D).material_override = mat
		elif n is AnimationPlayer:
			var ap := n as AnimationPlayer
			if ap.has_animation("idle"):
				ap.play("idle")
				ap.seek(0.0, true)
				ap.pause()
		elif n is Node3D and (n as Node3D).name == "Bandage":
			(n as Node3D).visible = false
	# Scale to FIGURE_HEIGHT (or as wide), standing on the plinth.
	var box := _bounds(model)
	var size := maxf(box.size.y, maxf(box.size.x, box.size.z) * 0.8)
	if size > 0.01:
		var k := LiveryDB.FIGURE_HEIGHT / size
		model.scale = Vector3.ONE * k
		model.position = Vector3(-box.get_center().x * k, -box.position.y * k, -box.get_center().z * k)
	# Creature models face +z; the bow is -z.
	model.rotation.y = PI


static func _bounds(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for c in n.find_children("*", "VisualInstance3D", true, false):
		var v := c as VisualInstance3D
		var t := n.global_transform.affine_inverse() * v.global_transform if n.is_inside_tree() else _rel(n, v)
		var b := t * v.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


static func _rel(root: Node3D, v: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = v
	while n and n != root:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


# --- Deck lights ------------------------------------------------------------------------

func _build_lights(kind: String) -> void:
	var old := get_node_or_null("DeckLights")
	if old:
		old.free()
	_glows.clear()
	_night = -1.0
	if kind == "none" or kind == "":
		set_process(false)
		return
	var root := Node3D.new()
	root.name = "DeckLights"
	add_child(root)
	var points: Array[Vector3] = []
	var wire := SurfaceTool.new()
	wire.begin(Mesh.PRIMITIVE_TRIANGLES)
	for run in LIGHT_RUNS:
		for i in (run as Array).size() - 1:
			var a: Vector2 = run[i]
			var b: Vector2 = run[i + 1]
			var len := a.distance_to(b)
			var steps := maxi(2, int(len / 0.6))
			var prev := Vector3.ZERO
			for s in steps + 1:
				var t := float(s) / steps
				var p2 := a.lerp(b, t)
				var p := Vector3(p2.x, LIGHT_Y - SAG * 4.0 * t * (1.0 - t), p2.y)
				if s > 0:
					_tube(wire, prev, p, 0.025)
				prev = p
			var bulbs := maxi(1, int(len / BULB_SPACING))
			for s in bulbs:
				var t := (s + 0.5) / bulbs
				var p2 := a.lerp(b, t)
				points.append(Vector3(p2.x, LIGHT_Y - SAG * 4.0 * t * (1.0 - t) - 0.12, p2.y))
	var wmi := MeshInstance3D.new()
	wmi.name = "Wire"
	wmi.mesh = wire.commit()
	wmi.material_override = ArtKit.material(Color(0.22, 0.18, 0.15))
	wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(wmi)
	# Bulbs: one MultiMesh, colours per instance.
	var mesh: Mesh
	var cols: Array[Color] = []
	match kind:
		"lanterns":
			var l := SphereMesh.new()
			l.radius = 0.2
			l.height = 0.5
			l.radial_segments = 10
			l.rings = 5
			mesh = l
			cols = [Color(0.95, 0.35, 0.25), Color(0.98, 0.88, 0.6), Color(0.25, 0.65, 0.62), Color(0.98, 0.75, 0.3)]
		"floats":
			var f := SphereMesh.new()
			f.radius = 0.17
			f.height = 0.34
			f.radial_segments = 10
			f.rings = 5
			mesh = f
			cols = [Color(0.45, 0.8, 0.75), Color(0.5, 0.7, 0.95), Color(0.6, 0.9, 0.6)]
		_:
			var b := SphereMesh.new()
			b.radius = 0.08
			b.height = 0.18
			b.radial_segments = 8
			b.rings = 4
			mesh = b
			cols = [Color(1.0, 0.82, 0.5)]
	_bulb_mat = ShaderMaterial.new()
	_bulb_mat.shader = BULB_SHADER
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = points.size()
	for i in points.size():
		mm.set_instance_transform(i, Transform3D(Basis(), points[i]))
		mm.set_instance_color(i, cols[i % cols.size()])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Bulbs"
	mmi.multimesh = mm
	mmi.material_override = _bulb_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)
	for i in GLOW_SPOTS.size():
		var o := OmniLight3D.new()
		o.name = "Glow%d" % i
		o.position = GLOW_SPOTS[i]
		o.omni_range = 11.0
		o.light_color = cols[0].lerp(Color(1.0, 0.8, 0.55), 0.6)
		o.shadow_enabled = false
		o.light_energy = 0.0
		root.add_child(o)
		_glows.append(o)
	set_process(true)
	_update_glow()


func _tube(st: SurfaceTool, a: Vector3, b: Vector3, r: float) -> void:
	var d := (b - a).normalized()
	var side := d.cross(Vector3.UP).normalized() * r
	var up := side.cross(d).normalized() * r
	var ring := [side, up, -side, -up]
	for i in 4:
		var u: Vector3 = ring[i]
		var v: Vector3 = ring[(i + 1) % 4]
		st.add_vertex(a + u)
		st.add_vertex(b + u)
		st.add_vertex(b + v)
		st.add_vertex(a + u)
		st.add_vertex(b + v)
		st.add_vertex(a + v)


func _process(_delta: float) -> void:
	_update_glow()


## How lit the deck lights are: 0 by day, 1 at night (eased over dusk and dawn).
static func night_amount(hour: float) -> float:
	if hour >= 20.0 or hour < 5.0:
		return 1.0
	if hour >= 18.0:
		return (hour - 18.0) / 2.0
	if hour < 7.0:
		return 1.0 - (hour - 5.0) / 2.0
	return 0.0


func _update_glow() -> void:
	var clock := get_node_or_null("/root/GameClock")
	var n := night_amount(float(clock.time_of_day)) if clock else 0.0
	if absf(n - _night) < 0.01:
		return
	_night = n
	if _bulb_mat:
		_bulb_mat.set_shader_parameter("glow", lerpf(0.1, 2.0, n))
	for o in _glows:
		o.light_energy = 0.9 * n
		o.visible = n > 0.02
