extends Node3D
## Stylized scenery for the two expeditions (Redrock Basin, Frostbell Ridge), and
## the shared building blocks for the data-driven islands (island_terrain.gd).
##
## Ground: a flat walkable top (y = 1.5) with a soft grassy lip and a wide sloping
## beach that runs under the sea so the sea shader's foam shows. Scenery uses the
## prop library (res://assets/props/, see PROPS.md): repeated props are drawn as
## MultiMeshes, big ones get a simple StaticBody3D. Placement is seeded so an
## island looks the same every visit.

const TOP := 1.5
## Lip and beach profile outside the island's outline: [metres outward, height].
const SHORE := [[0.0, 1.5], [0.45, 1.3], [0.8, 0.85], [2.5, 0.7], [5.5, 0.3], [8.0, -0.3], [11.0, -1.4], [16.0, -3.5]]
## Rocky underside of a floating island: [outline fraction, outward, height].
const SKY_UNDER := [[0.96, 0.0, -4.5], [0.88, 0.0, -9.0], [0.74, 0.0, -15.0], [0.58, 0.0, -21.0], [0.42, 0.0, -28.0],
	[0.26, 0.0, -35.0], [0.12, 0.0, -41.0], [0.0, 0.0, -47.0]]
## Decoration that doesn't need shadows and is hidden from far away.
const SMALL := ["grass_tuft_a", "grass_tuft_b", "flowers_a", "flowers_b", "sea_thrift", "alpine_flowers",
	"shell_conch", "shell_scallop", "starfish", "rock_small_a", "rock_small_b", "mushroom_red",
	"mushroom_cluster", "lily_pads", "lily_pads_small", "fern", "dry_shrub", "bones", "marsh_tussock",
	"sky_bells", "sky_puffball", "sky_flower", "cactus_round", "lobster_pot", "mooring_post", "tumbleweed",
	"coral_tubes", "coral_branch", "coral_fan", "driftwood", "clue_feather"]
const ROCKY := ["rock_", "cliff_", "sea_stack", "mesa_", "hoodoo", "nesting_rock", "beach_rock", "peak_snowy",
	"floating_rock", "ice_", "tide_pool"]
const WOODY := ["log", "stump", "crate", "barrel", "jetty", "boardwalk", "driftwood", "fence", "signpost",
	"rowboat", "supply_", "mooring", "lobster"]

var materials := {}
var rng := RandomNumberGenerator.new()
## Snowy look for pines (Frostbell, Eagle Crags).
var snowy := false
## Island outline radius per segment (see _ground).
var outline := PackedFloat32Array()
## Points that big props with collision must keep away from: [Vector3, radius].
var keep_clear: Array = []
var _meshes := {}
var _batches := {}
## Grass (LookGrass, scripts/art/look_grass.gd): [kind, centre (local xz), half size,
## density, linear colour with alpha = dryness]. Kind 0 = the whole top inside the
## outline, 1 = an oval patch. Later entries win.
var _grass_zones: Array = []
## Every prop put down by _place: [prop name, local Transform3D of the mesh,
## mesh AABB]. Batched props live in MultiMeshes, whose transforms the headless
## renderer doesn't keep, so placement checks (tests/smoke_puffin_cliffs.gd,
## round 7) read this instead.
var placed_props: Array = []


func build(alpine: bool) -> void:
	rng.seed = hash("frostbell" if alpine else "redrock")
	snowy = alpine
	# Habitat spots and clue sites of expedition_island.gd stay free of big props.
	for side in [-1, 0, 1]:
		var x: float = 19 * side
		for v in [Vector2(x - 5, -17), Vector2(x, -22), Vector2(x + 6, 0), Vector2(x - 5, -7)]:
			keep_clear.append([Vector3(v.x, 0, v.y), 2.5])
	for v in [Vector2(-9, -11), Vector2(6, -18), Vector2(30, 8), Vector2(26, -11), Vector2(-30, 8), Vector2(-26, -11)]:
		keep_clear.append([Vector3(v.x, 0, v.y), 2.5])
	if alpine:
		_ground(47, Color("eef5fa"), Color("8d9db2"), Color("a9b4bd"), "two_tone")
		_patch(Vector3(-21, 0, 6), Vector2(24, 17), Color("7fae5a"), "grass", 0.015)
	else:
		_ground(47, Color("e3a565"), Color("b8673a"), Color("efcf94"), "two_tone")
	_landing_path(Color("aab9c6") if alpine else Color("c98d55"))
	# The spring in the middle of the basin.
	_pond(Vector3.ZERO, Vector2(11, 12), Color("3fb3c4"), Color("6a8896") if alpine else Color("bf603c"))
	for i in 12:
		var angle := TAU * i / 12
		var p := Vector3(cos(angle) * 11.5, 0, sin(angle) * 12.5)
		_place("rock_snowy_a" if alpine else "rock_medium_a", p, rng.randf_range(0.6, 0.9))
	# The ring of peaks / mesas round the north shore.
	for i in 13:
		var angle := 0.37 + i * 0.2
		var point := Vector3(cos(angle), 0, -sin(angle)) * 40
		var height := 9.0 + 5.0 * sin(i * 2.4) + 10.0 * sin(angle)
		if alpine:
			var s := rng.randf_range(1.1, 1.35)
			_place("peak_snowy", point, Vector3(s, height / 15.1 * 1.15, s), null, ["cyl", 6.0, 13.0])
		else:
			_mesa(point, height * 0.62, 6.3)
	for point in [Vector3(-32, 0, -2), Vector3(-23, 0, 21), Vector3(-14, 0, 10),
			Vector3(14, 0, -14), Vector3(28, 0, 19), Vector3(-12, 0, -20), Vector3(10, 0, 15)]:
		if alpine:
			_pine(point)
			_pine(point + Vector3(3, 0, 2), true)
		else:
			_cactus(point)
	if alpine:
		# The orange rocks where the cragling hides.
		for i in 7:
			var base := Vector3(18 + i * 1.85, 0, 5 + sin(i) * 2)
			_place("rock_medium_a", base, rng.randf_range(0.8, 1.1), null, [], Color("e28632"))
			if i % 2 == 0:
				_place("rock_snowy_a", base + Vector3(rng.randf_range(-0.8, 0.8), 0, 1.8), rng.randf_range(0.5, 0.7))
		# A broken line of glacial ice edges the eastern shore.
		for i in 12:
			var angle := 0.9 + i * 0.078
			var ice := Vector3(sin(angle) * 45, 0, cos(angle) * 45)
			if i % 3 == 1:
				_place("ice_chunk", ice, rng.randf_range(0.9, 1.3), null, ["box", Vector3(2.0, 1.8, 1.5)])
			else:
				_place("ice_shard", ice, rng.randf_range(0.6, 0.95), null, ["cyl", 1.9, 5.0])
		for i in 5:
			_pine(Vector3(-33 + 3 * i, 0, 24 + i * 1.55), i % 2 == 1)
		_scatter(["alpine_flowers"], 70, 6, 46, 0.8, 1.3)
		_scatter(["rock_snowy_a", "ice_chunk"], 8, 14, 38, 0.6, 1.0, 3.0, ["box", Vector3(2.0, 1.5, 1.5)])
		_scatter(["grass_tuft_a", "grass_tuft_b"], 80, 8, 46, 0.8, 1.2)
		_scatter(["pine_snow_small"], 10, 30, 44, 0.8, 1.2, 3.0, ["cyl", 0.3, 2.5])
		_scatter_shore(["rock_snowy_a", "ice_chunk"], 14, 2.0, 9.0, 0.5, 0.9)
	else:
		# The red arch on the right.
		_place("rock_arch", Vector3(22, 0, 5), 1.25, 0.0, ["arch"])
		for i in 6:
			_place("mesa_small", Vector3(-37 + i * 3.0, 0, 17 + 3.0 * i), Vector3(0.95, (4.0 + 2.2 * sin(i)) / 4.8, 0.95),
					null, ["cyl", 2.6, 4.8])
		for i in 5:
			_cactus(Vector3(29 - i * 3.0, 0, 26 + 2.6 * i))
		_scatter(["dry_shrub", "tumbleweed", "rock_small_a", "rock_small_b", "cactus_round"], 80, 6, 46, 0.8, 1.2)
		_scatter(["hoodoo"], 4, 30, 38, 0.8, 1.1, 4.0, ["cyl", 1.1, 6.0])
		_scatter(["cactus_pads"], 6, 15, 40, 0.8, 1.1, 2.0, ["cyl", 0.5, 1.6])
		_scatter(["bones"], 3, 10, 40, 0.9, 1.1)
		_scatter(["grass_tuft_b"], 50, 8, 46, 0.8, 1.2)
		_scatter_shore(["beach_rock", "driftwood"], 10, 2.0, 8.0, 0.5, 0.9)
	# Flower patches (the tortoises nibble these, the marmots graze them).
	for base in [Vector3(-27, 0, 14), Vector3(-7, 0, -18), Vector3(10, 0, 24),
			Vector3(-10, 0, 27), Vector3(20, 0, -20), Vector3(-21, 0, -20)]:
		for i in 12:
			var point: Vector3 = base + Vector3(sin(i * 2.4), 0, cos(i * 2.4)) * sqrt(i) * 1.1
			if alpine:
				_place("alpine_flowers" if i % 3 else "grass_tuft_b", point, rng.randf_range(1.0, 1.5))
			else:
				_place(["cactus_round", "flowers_b", "dry_shrub"][i % 3], point, rng.randf_range(0.8, 1.2))
	_flush()
	FxKit.ambient(self, "peaks" if alpine else "badlands", 47.0, TOP, 0)


# --- Building blocks -------------------------------------------------------

## Ground disc: flat top (kind "grass", or "two_tone" with `side` on the lip),
## sandy/shingle beach sloping under the sea. sky = no beach, a rocky underside.
func _ground(radius: float, top: Color, side: Color, beach: Color, kind := "grass", sky := false) -> void:
	var segs := 96
	var phase := rng.randf() * TAU
	outline.resize(segs)
	for k in segs:
		var a := TAU * k / segs
		outline[k] = radius + 2.6 + 1.6 * sin(3 * a + phase) + 1.0 * sin(5 * a + phase * 2.0)
	var top_mat: Material = ArtKit.two_tone(top, side, 0.1) if kind == "two_tone" else ArtKit.material(top, kind)
	var gv := grass_for_color(top)
	_grass_zones.append([0, Vector2.ZERO, Vector2.ZERO, gv.x, _grass_color(top, gv.y)])
	add_to_group("grass_field")
	# Top: rings out to the outline, then the rounded lip.
	var rings := [[0.0, 0.0, TOP], [0.35, 0.0, TOP], [0.7, 0.0, TOP], [1.0, 0.0, TOP], [1.0, 0.45, 1.3], [1.0, 0.8, 0.85]]
	if sky:
		rings = [[0.0, 0.0, TOP], [0.35, 0.0, TOP], [0.7, 0.0, TOP], [1.0, 0.0, TOP], [1.0, 0.5, 1.15],
			[1.0, 0.9, 0.2], [1.0, 0.95, -0.6]]
	_ring_mesh(rings, top_mat, true, 0.0)
	if sky:
		_ring_mesh([[1.0, 0.9, -0.4], [0.985, 0.0, -2.6], [0.96, 0.0, -4.5]], ArtKit.material(Color("9a7656"), "rock"),
				false, 0.5, true, 30)
		_ring_mesh(SKY_UNDER, ArtKit.material(Color("8d82a8"), "rock"), false, 1.8, true, 30)
		return
	var beach_rings := [[1.0, 0.3, 1.1]]
	for s in SHORE.slice(3):
		beach_rings.append([1.0, s[0], s[1]])
	_ring_mesh(beach_rings, ArtKit.material(beach, "ground"), true, 0.0)


## Grass density (x) and dryness (y) for a ground colour: green = meadow, sand =
## a few dune tufts, warm desert ground = sparse dry tufts, snow and rock = none.
static func grass_for_color(c: Color) -> Vector2:
	var green := c.g - maxf(c.r, c.b) * 0.95
	if green > 0.03:
		return Vector2(smoothstep(0.03, 0.1, green), 0.12)
	if c.v > 0.86 and c.s < 0.14:
		return Vector2.ZERO
	if c.s < 0.08:
		return Vector2.ZERO
	if c.v > 0.7 and c.b < c.g:
		return Vector2(0.07, 1.0)
	if c.r > c.g and c.g > c.b:
		return Vector2(0.045, 1.0)
	return Vector2.ZERO


func _grass_color(c: Color, dry: float) -> Color:
	var g := c
	if dry > 0.5:
		g = c.lerp(Color(0.74, 0.7, 0.42), 0.55)
	var l := g.srgb_to_linear()
	return Color(l.r, l.g, l.b, dry)


func grass_rect() -> Rect2:
	var r := 0.0
	for v in outline:
		r = maxf(r, v)
	var c := global_position
	return Rect2(c.x - r - 2.0, c.z - r - 2.0, 2.0 * r + 4.0, 2.0 * r + 4.0)


func grass_level() -> float:
	return global_position.y + TOP


## Grass for LookGrass: the flat top of the expedition grounds (see _grass_zones).
func grass_grid(origin: Vector2, step: float, n: int) -> Dictionary:
	if _grass_zones.is_empty() or outline.is_empty():
		return {}
	var inv := global_transform.affine_inverse()
	var hs := PackedFloat32Array()
	var ds := PackedFloat32Array()
	var cs := PackedColorArray()
	hs.resize(n * n)
	ds.resize(n * n)
	cs.resize(n * n)
	var y := global_position.y + TOP
	var any := false
	for j in n:
		for i in n:
			var idx := j * n + i
			var w := Vector3(origin.x + i * step, 0.0, origin.y + j * step)
			var l := inv * w
			hs[idx] = y
			ds[idx] = 0.0
			cs[idx] = Color(0, 0, 0, 0)
			var r := Vector2(l.x, l.z).length()
			if r > _outline_r(atan2(l.x, l.z)) - 1.2:
				continue
			for z in _grass_zones:
				if z[0] == 1:
					var q: Vector2 = (Vector2(l.x, l.z) - z[1]) / z[2]
					if q.length_squared() > 1.0:
						continue
				ds[idx] = z[3]
				cs[idx] = z[4]
			for kc in keep_clear:
				if Vector2(l.x - kc[0].x, l.z - kc[0].z).length() < float(kc[1]) * 0.6:
					ds[idx] *= 0.25
			if ds[idx] > 0.0:
				any = true
	if not any:
		return {}
	return {"h": hs, "d": ds, "c": cs}


## Builds a surface of revolution along the outline. Each ring: [outline fraction,
## metres outward, height]. jitter adds rocky noise; down = faces point outward/down.
func _ring_mesh(rings: Array, mat: Material, collide: bool, jitter: float, down := false, segs_override := 0) -> void:
	var segs := outline.size() if segs_override == 0 else segs_override
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := []
	for ri in rings.size():
		var row := []
		var ring: Array = rings[ri]
		for k in segs:
			var a := TAU * k / segs
			var r: float = _outline_r(a) * ring[0] + ring[1]
			var y: float = ring[2]
			if jitter > 0.0 and ri > 0 and r > 0.01:
				r += rng.randf_range(-jitter, jitter) * 2.5
				y += rng.randf_range(-jitter, jitter)
			row.append(Vector3(sin(a) * r, y, cos(a) * r))
		pts.append(row)
	for ri in rings.size() - 1:
		for k in segs:
			var k2 := (k + 1) % segs
			_quad(st, pts[ri][k], pts[ri][k2], pts[ri + 1][k], pts[ri + 1][k2], down)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)
	if collide:
		mi.create_trimesh_collision()


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, down: bool) -> void:
	for tri in [[a, b, c], [b, d, c]]:
		var p0: Vector3 = tri[0]
		var p1: Vector3 = tri[1]
		var p2: Vector3 = tri[2]
		if p0.distance_to(p1) < 0.001 or p1.distance_to(p2) < 0.001 or p0.distance_to(p2) < 0.001:
			continue
		var n := (p1 - p0).cross(p2 - p0)
		var mid := (p0 + p1 + p2) / 3.0
		var want := Vector3(mid.x, 0, mid.z).normalized() * 0.3 + (Vector3.DOWN if down else Vector3.UP)
		# Godot's front faces wind clockwise: emit so the face points along `want`.
		if n.dot(want) > 0.0:
			st.add_vertex(p0); st.add_vertex(p2); st.add_vertex(p1)
		else:
			st.add_vertex(p0); st.add_vertex(p1); st.add_vertex(p2)


func _outline_r(a: float) -> float:
	var f := fposmod(a, TAU) / TAU * outline.size()
	var k := int(f) % outline.size()
	return lerpf(outline[k], outline[(k + 1) % outline.size()], f - floorf(f))


## Ground height at a local point (flat top, then the lip and beach).
func _height_at(p: Vector3) -> float:
	if outline.is_empty():
		return TOP
	var d := Vector2(p.x, p.z).length() - _outline_r(atan2(p.x, p.z))
	if d <= 0.0:
		return TOP
	for i in SHORE.size() - 1:
		if d <= SHORE[i + 1][0]:
			return lerpf(SHORE[i][1], SHORE[i + 1][1], (d - SHORE[i][0]) / (SHORE[i + 1][0] - SHORE[i][0]))
	return SHORE[-1][1]


## Flat coloured patch lying on the ground (path, plaza, meadow, pond). No collision.
## squareness 2 = oval, higher = rounded rectangle.
func _patch(center: Vector3, size: Vector2, color: Color, kind := "ground", lift := 0.02, squareness := 2.0) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 40
	var ph := rng.randf() * TAU
	var y := TOP + lift
	var pts := []
	for k in segs:
		var a := TAU * k / segs
		var w := 1.0 + 0.07 * sin(3 * a + ph) + 0.05 * sin(5 * a + ph * 1.7)
		var e := 2.0 / squareness
		var sx := signf(sin(a)) * pow(absf(sin(a)), e)
		var sz := signf(cos(a)) * pow(absf(cos(a)), e)
		pts.append(Vector3(sx * size.x * w, y, sz * size.y * w))
	# A fan from the centre; UV.x runs 0 (centre) .. 1 (rim) for the pond shader.
	var c := Vector3(0, y, 0)
	for k in segs:
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[(k + 1) % segs]
		var up := (a - c).cross(b - c).y > 0.0
		for v in ([c, b, a] if up else [c, a, b]):
			st.set_uv(Vector2(0.0 if v == c else 1.0, 0.0))
			st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = ArtKit.material(color, kind)
	mi.position = Vector3(center.x, 0, center.z)
	if not _grass_zones.is_empty():
		# Grass patches grow grass; paths, ponds and other patches clear it.
		var gd := 1.0 if kind == "grass" else 0.0
		_grass_zones.append([1, Vector2(center.x, center.z), size * 1.05, gd, _grass_color(color, 0.1)])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Pond: a muddy rim with still water inside (walkable, no collision).
func _pond(center: Vector3, size: Vector2, water: Color, rim: Color) -> void:
	_patch(center, size + Vector2(1.2, 1.2), rim, "ground", 0.02)
	_patch(center, size * 0.94, water, "pond", 0.035)
	rng.randf()  # (was a third patch: keeps the seeded scenery where it was)


func _landing_path(color: Color) -> void:
	_patch(Vector3(0, 0, 31), Vector2(3.0, 15.0), color, "ground", 0.025, 5.0)
	keep_clear.append([Vector3(-4, 0, 26), 2.5])
	keep_clear.append([Vector3(5, 0, 26), 2.8])


## True when a prop at p (radius `clear`) leaves the landing path alone and,
## when clear > 0, the keep-clear points too.
func _free(p: Vector3, clear: float) -> bool:
	if absf(p.x) < 4.5 + clear and p.z > 12.0 - clear and p.z < 70.0:
		return false
	if clear <= 0.0:
		return true
	for k in keep_clear:
		if Vector2(p.x - k[0].x, p.z - k[0].z).length() < clear + k[1]:
			return false
	return true


## Queues a prop with its origin at local point p (y from the ground when p.y is 0).
## s: float or Vector3 scale; yaw: null = random. col: collision in unscaled prop
## units: ["cyl", r, h], ["box", Vector3], ["arch"]. tint recolours every surface.
func _place(prop_name: String, p: Vector3, s: Variant = 1.0, yaw: Variant = null, col: Array = [],
		tint: Variant = null) -> void:
	var key := prop_name if tint == null else "%s|%s" % [prop_name, (tint as Color).to_html()]
	var info := _mesh_of(prop_name, tint)
	if info[0] == null:
		return
	var sc: Vector3 = s if s is Vector3 else Vector3.ONE * float(s)
	var ry: float = rng.randf() * TAU if yaw == null else float(yaw)
	var pos := p
	if is_zero_approx(p.y):
		pos.y = _height_at(p)
	var basis := Basis(Vector3.UP, ry) * Basis.from_scale(sc)
	if not _batches.has(key):
		_batches[key] = {"info": info, "xforms": [], "name": prop_name}
	_batches[key].xforms.append(Transform3D(basis, pos) * (info[1] as Transform3D))
	placed_props.append([prop_name, Transform3D(basis, pos) * (info[1] as Transform3D), (info[0] as Mesh).get_aabb()])
	if col.is_empty():
		col = _default_collision(prop_name)
	if not col.is_empty():
		if col[0] == "mesh":
			_mesh_collider(info[0], Transform3D(basis, pos) * (info[1] as Transform3D), col[1])
		else:
			_collider(pos, ry, sc, col)


static var _collision_data: Dictionary = {}


## Collision for a prop from res://assets/props/collision.json (built by
## tools/art/props/collision_json.py): ["cyl", r, h], ["box", size],
## ["mesh", convex?] or [] for walk-through decoration.
static func _default_collision(prop_name: String) -> Array:
	if _collision_data.is_empty():
		var f := FileAccess.open("res://assets/props/collision.json", FileAccess.READ)
		if f:
			_collision_data = JSON.parse_string(f.get_as_text())
		if _collision_data.is_empty():
			_collision_data = {"_": {}}
	var e: Dictionary = _collision_data.get(prop_name, {})
	match e.get("shape", "none"):
		"cylinder":
			return ["cyl", float(e.radius), float(e.height)]
		"sphere":
			return ["cyl", float(e.radius), float(e.radius) * 2.0]
		"box":
			return ["box", Vector3(e.size[0], e.size[1], e.size[2])]
		"convex":
			return ["mesh", true]
		"trimesh":
			return ["mesh", false]
	return []


func _mesh_collider(mesh: Mesh, xform: Transform3D, convex: bool) -> void:
	# The prop's scale and rotation are baked into the shape's points so the
	# physics body itself stays unscaled.
	if mesh == null:
		return
	var key := "%s|%s" % [mesh.get_rid(), convex]
	if not _shape_cache.has(key):
		_shape_cache[key] = mesh.create_convex_shape(true, true) if convex else mesh.create_trimesh_shape()
	var src: Shape3D = _shape_cache[key]
	var shape: Shape3D
	if convex:
		var pts := PackedVector3Array()
		for v in (src as ConvexPolygonShape3D).points:
			pts.append(xform.basis * v)
		shape = ConvexPolygonShape3D.new()
		shape.points = pts
	else:
		var faces := PackedVector3Array()
		for v in (src as ConcavePolygonShape3D).get_faces():
			faces.append(xform.basis * v)
		shape = ConcavePolygonShape3D.new()
		shape.set_faces(faces)
	var body := StaticBody3D.new()
	body.position = xform.origin
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


var _shape_cache := {}


func _collider(pos: Vector3, ry: float, sc: Vector3, col: Array) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = ry
	add_child(body)
	var shapes := []
	match col[0]:
		"cyl":
			var c := CylinderShape3D.new()
			c.radius = col[1] * maxf(sc.x, sc.z)
			c.height = col[2] * sc.y
			shapes.append([c, Vector3(0, c.height * 0.5, 0)])
		"box":
			var b := BoxShape3D.new()
			b.size = (col[1] as Vector3) * sc
			shapes.append([b, Vector3(0, b.size.y * 0.5, 0)])
		"arch":
			for x in [-3.4, 3.4]:
				var c := CylinderShape3D.new()
				c.radius = 1.4 * sc.x
				c.height = 4.5 * sc.y
				shapes.append([c, Vector3(x * sc.x, c.height * 0.5, 0)])
			var top := BoxShape3D.new()
			top.size = Vector3(9, 2, 2.4) * sc
			shapes.append([top, Vector3(0, 5.2 * sc.y, 0)])
	for sh in shapes:
		var cs := CollisionShape3D.new()
		cs.shape = sh[0]
		cs.position = sh[1]
		body.add_child(cs)


## [mesh with toon materials, transform of the mesh inside the prop scene].
func _mesh_of(prop_name: String, tint: Variant = null) -> Array:
	var key := prop_name if tint == null else "%s|%s" % [prop_name, (tint as Color).to_html()]
	if _meshes.has(key):
		return _meshes[key]
	var out := [null, Transform3D.IDENTITY]
	var scene := ArtKit.prop(prop_name, false)
	var wind := ArtKit.wind_profile(prop_name)
	if scene:
		var mi := _first_mesh(scene)
		if mi and mi.mesh:
			var m: Mesh = mi.mesh.duplicate()
			var kind := "matte"
			for pre in ROCKY:
				if prop_name.begins_with(pre):
					kind = "rock"
			for pre in WOODY:
				if prop_name.begins_with(pre):
					kind = "wood"
			for s in m.get_surface_count():
				var mat: Material = mi.get_surface_override_material(s)
				if mat == null:
					mat = m.surface_get_material(s)
				m.surface_set_material(s, _toon(mat, kind, tint, wind))
			var xf := mi.transform
			var n: Node = mi.get_parent()
			while n and n != scene:
				if n is Node3D:
					xf = (n as Node3D).transform * xf
				n = n.get_parent()
			out = [m, xf]
		scene.free()
	_meshes[key] = out
	return out


func _first_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var m := _first_mesh(c)
		if m:
			return m
	return null


## The prop's own colours as shared ArtKit toon materials (plants: with wind).
func _toon(mat: Material, kind: String, tint: Variant, wind := "") -> Material:
	if not (mat is BaseMaterial3D):
		return mat
	var b := mat as BaseMaterial3D
	var col := b.albedo_color
	if tint != null:
		col = tint
	if wind != "" and b.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
		if b.emission_enabled:
			return ArtKit.foliage(b.emission if b.emission.v > 0.1 else col, wind, "glow")
		return ArtKit.foliage(Color(col, 1.0), wind, "wood" if kind == "wood" else "matte")
	if b.emission_enabled:
		return ArtKit.material(b.emission if b.emission.v > 0.1 else col, "glow")
	if b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return mat
	return ArtKit.material(Color(col, 1.0), kind)


## Turns the queued props into MultiMeshes (one per prop) or single meshes.
func _flush() -> void:
	for key in _batches:
		var batch: Dictionary = _batches[key]
		var mesh: Mesh = batch.info[0]
		var xforms: Array = batch.xforms
		var gi: GeometryInstance3D
		if xforms.size() == 1:
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.transform = xforms[0]
			gi = mi
		else:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = xforms.size()
			for i in xforms.size():
				mm.set_instance_transform(i, xforms[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			gi = mmi
		gi.name = String(batch.name).to_pascal_case()
		if batch.name in SMALL:
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gi.visibility_range_end = 170.0
		else:
			gi.visibility_range_end = 1200.0
		add_child(gi)
	_batches.clear()


## Scatters `count` props picked from `names` between radius rmin and rmax.
## clear > 0 keeps them off the keep-clear points (for props with collision).
func _scatter(names: Array, count: int, rmin: float, rmax: float, smin := 0.85, smax := 1.15,
		clear := 0.0, col: Array = []) -> void:
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 8:
		tries += 1
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf_range(rmin * rmin, rmax * rmax))
		var p := Vector3(sin(a) * r, 0, cos(a) * r)
		if not _free(p, clear) or (rmax > 44.0 and r > _outline_r(a) - 0.5):
			continue
		_place(names[rng.randi() % names.size()], p, rng.randf_range(smin, smax), null, col)
		if clear > 0.0:
			keep_clear.append([p, clear * 0.8])
		placed += 1


## Scatters along the beach, d_min..d_max metres outside the outline.
func _scatter_shore(names: Array, count: int, d_min: float, d_max: float, smin := 0.85, smax := 1.15) -> void:
	for i in count:
		var a := rng.randf() * TAU
		var p := Vector3(sin(a), 0, cos(a)) * (_outline_r(a) + rng.randf_range(d_min, d_max))
		if not _free(p, 0.0):
			continue
		p.y = _height_at(p) - 0.05
		_place(names[rng.randi() % names.size()], p, rng.randf_range(smin, smax))


## A spot near `c + offset` that is free for a prop of radius `clear`
## (turns the offset round the centre if needed); null if none.
func _near_free(c: Vector3, offset: Vector3, clear: float) -> Variant:
	for k in 8:
		var p := c + offset.rotated(Vector3.UP, k * PI / 4.0)
		if _free(p, clear):
			return p
	return null


func _mesa(point: Vector3, height: float, width: float) -> void:
	if height > 5.5:
		_place("mesa_large", point, Vector3(width / 4.6, height / 8.5, width / 4.6), null, ["cyl", 4.2, 8.5])
	else:
		_place("mesa_small", point, Vector3(width / 2.7, height / 4.8, width / 2.7), null, ["cyl", 2.5, 4.8])


func _pine(point: Vector3, small := false) -> void:
	var s := rng.randf_range(0.85, 1.15)
	if small:
		_place("pine_snow_small" if snowy else "tree_pine", point, s * (1.0 if snowy else 0.6), null, ["cyl", 0.3, 2.5])
	else:
		_place("pine_snow" if snowy else "tree_pine", point, s, null, ["cyl", 0.45, 4.0])


func _cactus(point: Vector3) -> void:
	_place("cactus_tall", point, rng.randf_range(0.85, 1.15), null, ["cyl", 0.55, 5.0])


func _material(color: String) -> Material:
	if not materials.has(color):
		materials[color] = ArtKit.material(Color(color), "matte")
	return materials[color]


## Plain cone/cylinder with collision (kept for odd shapes the prop library lacks).
func _column(at: Vector3, bottom: float, top: float, height: float, color: String, sides := 8) -> void:
	var shape := CylinderMesh.new()
	shape.radial_segments = sides
	shape.bottom_radius = bottom
	shape.top_radius = top
	shape.height = height
	var piece := MeshInstance3D.new()
	piece.mesh = shape
	piece.material_override = _material(color)
	piece.position = at
	add_child(piece)
	piece.create_trimesh_collision()


func _oval(at: Vector3, size: Vector3, color: String) -> void:
	var shape := SphereMesh.new()
	shape.radial_segments = 12
	shape.rings = 6
	var piece := MeshInstance3D.new()
	piece.mesh = shape
	piece.material_override = _material(color)
	piece.position = at
	piece.scale = size
	add_child(piece)
