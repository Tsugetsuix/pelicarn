extends RefCounted
## Landmarks for the four hand-built islands (v1 art push 3, toward the concept pictures):
## Bramble Isle (old oak on a rise, skep stand, fence along a dirt path, blackberries, wildflowers),
## Shell Cay (giant spiral shell, fat mooring posts, leaning palms, hibiscus), Redrock Basin
## (banded sandstone arch, burrow banks, a trickle pool, cactus) and Frostbell Ridge
## (lichen boulders, a bell-shaped rock, animal tracks in the snow).
##
## Looks only and built the same on every machine (seeded per island id, nothing synced).
## Big landmarks get a simple collider; clutter has none. Gameplay spots stay clear: the
## expedition islands' own `keep_clear` list, plus the `avoid` tables below for Bramble Isle
## and Shell Cay (clues, spawn markers, NPCs, pond, landing). All numbers are guesses.
## Hook: `HandIslandLandmarks.attach(island, island_id)` - one line in each island's script.
##
## Used by scripts/world/shell_cay.gd, expedition_island.gd and bramble_landmarks.gd.

static func attach(island: Node3D, island_id: String) -> void:
	var holder := Node3D.new()
	holder.name = "Landmarks"
	island.add_child(holder)
	var b := Builder.new()
	b.setup(island, holder, island_id)
	match island_id:
		"bramble_isle":
			b.bramble()
		"shell_cay":
			b.shell_cay()
		"redrock":
			b.redrock()
		"frostbell":
			b.frostbell()
	b.finish()


class Builder extends RefCounted:
	const Terrain := preload("res://scripts/world/expedition_terrain.gd")
	const GROUND_Y := 1.5

	var terrain: Node3D  ## expedition_terrain.gd instance used for props (the island's own, or a helper)
	var holder: Node3D
	var island: Node3D
	var rng := RandomNumberGenerator.new()
	## Extra keep-clear discs [Vector2 point, radius] (islands whose gameplay isn't in the terrain's list).
	var avoid: Array = []
	var mats := {}
	var path_pts := PackedVector3Array()

	func setup(isl: Node3D, hold: Node3D, id: String) -> void:
		island = isl
		holder = hold
		rng.seed = hash(id + "_landmarks")
		for c in isl.get_children():
			if c != hold and c.has_method("_height_at") and c.get("placed_props") != null:
				terrain = c
		if terrain == null:
			terrain = Terrain.new()
			terrain.name = "Props"
			terrain.rng.seed = rng.seed
			holder.add_child(terrain)

	func finish() -> void:
		terrain._flush()

	# --- helpers ------------------------------------------------------------

	func ok(p: Vector3, r: float) -> bool:
		if not terrain._free(p, r):
			return false
		for a in avoid:
			if Vector2(p.x, p.z).distance_to(a[0]) < r + float(a[1]):
				return false
		return true

	func claim(p: Vector3, r: float) -> void:
		terrain.keep_clear.append([Vector3(p.x, 0, p.z), r])

	func place(prop: String, p: Vector3, s: Variant = 1.0, yaw: Variant = null, col: Array = [], tint: Variant = null) -> void:
		terrain._place(prop, p, s, yaw, col, tint)

	## A prop leaning over (palms): its own mesh instance, no collider.
	func tilted(prop: String, p: Vector3, s: float, yaw: float, tilt_deg: float) -> void:
		var info: Array = terrain._mesh_of(prop)
		if info[0] == null:
			return
		var mi := MeshInstance3D.new()
		mi.mesh = info[0]
		var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, deg_to_rad(tilt_deg)) * Basis.from_scale(Vector3.ONE * s)
		mi.transform = Transform3D(basis, p) * (info[1] as Transform3D)
		mi.name = prop.to_pascal_case() + "Leaning"
		holder.add_child(mi)

	func vc_mat(kind: String) -> ShaderMaterial:
		if not mats.has(kind):
			var m := ArtKit.material_unique(Color.WHITE, kind) as ShaderMaterial
			m.set_shader_parameter("use_vertex_color", 1.0)
			mats[kind] = m
		return mats[kind]

	func add_mesh(mesh: Mesh, mat: Material, pos: Vector3, node_name: String, shadow := true) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.name = node_name
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = pos
		if not shadow:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)
		return mi

	## Simple trimesh collider on a mesh instance (big landmarks only).
	func solid(mi: MeshInstance3D) -> void:
		var body := StaticBody3D.new()
		body.name = "Solid"
		var cs := CollisionShape3D.new()
		cs.shape = mi.mesh.create_trimesh_shape()
		body.add_child(cs)
		mi.add_child(body)

	func box(size: Vector3, pos: Vector3, color: Color, kind: String, node_name: String, collide := false) -> MeshInstance3D:
		var bm := BoxMesh.new()
		bm.size = size
		var mi := add_mesh(bm, ArtKit.material(color, kind), pos, node_name)
		if collide:
			var body := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = size
			cs.shape = sh
			body.add_child(cs)
			mi.add_child(body)
		return mi

	## Catmull-Rom through the points, `steps` samples per span.
	func spline(pts: Array, steps: int) -> PackedVector3Array:
		var out := PackedVector3Array()
		for i in pts.size() - 1:
			var p0: Vector3 = pts[maxi(i - 1, 0)]
			var p1: Vector3 = pts[i]
			var p2: Vector3 = pts[i + 1]
			var p3: Vector3 = pts[mini(i + 2, pts.size() - 1)]
			for s in steps:
				var t := float(s) / steps
				out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t
						+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t))
		out.append(pts[-1])
		return out

	## A flat ribbon lying on the ground (paths). Edges wobble a little.
	func ribbon(pts: PackedVector3Array, width: float, color: Color, node_name: String, lift := 0.03) -> void:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var left: Array = []
		var right: Array = []
		for i in pts.size():
			var t: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
			var n := Vector3(-t.z, 0, t.x)
			var w := width * 0.5 * (1.0 + 0.16 * sin(i * 1.3) + 0.1 * sin(i * 0.57 + 1.0))
			var c: Vector3 = pts[i]
			left.append(Vector3(c.x, GROUND_Y + lift, c.z) + n * w)
			right.append(Vector3(c.x, GROUND_Y + lift, c.z) - n * w)
		for i in pts.size() - 1:
			tri_up(st, left[i], right[i], right[i + 1])
			tri_up(st, left[i], right[i + 1], left[i + 1])
		st.generate_normals()
		add_mesh(st.commit(), ArtKit.material(color, "ground"), Vector3.ZERO, node_name, false)

	## Adds a triangle that faces up whatever order the points came in.
	func tri_up(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col := Color.WHITE) -> void:
		if (b - a).cross(c - a).y > 0.0:
			var t := b
			b = c
			c = t
		for v in [a, b, c]:
			st.set_color(col)
			st.add_vertex(v)

	## A triangle whose front faces `dir`.
	func tri_dir(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, dir: Vector3, ca: Color, cb: Color, cc: Color) -> void:
		if -(b - a).cross(c - a).dot(dir) < 0.0:
			var t := b
			b = c
			c = t
			var tc := cb
			cb = cc
			cc = tc
		# Vertex colours are read as linear by the toon shader.
		st.set_color(ca.srgb_to_linear())
		st.add_vertex(a)
		st.set_color(cb.srgb_to_linear())
		st.add_vertex(b)
		st.set_color(cc.srgb_to_linear())
		st.add_vertex(c)

	## Surface of revolution round Y. profile = (radius, height) points going from the bottom or
	## outside towards the top or centre; colorf(theta, h, r) -> Color; wob(theta, h) -> radius multiplier.
	func lathe(profile: Array, segs: int, colorf: Callable, wob: Callable) -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rows: Array = []
		for pr: Vector2 in profile:
			var row: Array = []
			for k in segs + 1:
				var th := TAU * k / segs
				var r: float = pr.x * float(wob.call(th, pr.y))
				row.append([Vector3(sin(th) * r, pr.y, cos(th) * r), colorf.call(th, pr.y, pr.x)])
			rows.append(row)
		for i in profile.size() - 1:
			var tg: Vector2 = (profile[i + 1] as Vector2) - (profile[i] as Vector2)
			var nrm := Vector2(tg.y, -tg.x).normalized()
			for k in segs:
				var a: Array = rows[i][k]
				var b: Array = rows[i][k + 1]
				var c: Array = rows[i + 1][k + 1]
				var d: Array = rows[i + 1][k]
				var thm := TAU * (k + 0.5) / segs
				var dir := Vector3(sin(thm) * nrm.x, nrm.y, cos(thm) * nrm.x)
				tri_dir(st, a[0], d[0], c[0], dir, a[1], d[1], c[1])
				tri_dir(st, a[0], c[0], b[0], dir, a[1], c[1], b[1])
		st.generate_normals()
		return st.commit()

	## A soft dome: radius R, height H, `power` > 1 flattens the edge. Returns the mesh instance.
	func dome(centre: Vector3, radius: float, height: float, power: float, colorf: Callable, kind: String,
			node_name: String, lumpy := 0.0, collide := true) -> MeshInstance3D:
		var profile: Array = []
		var rings := 14
		for i in rings + 1:
			var u := float(i) / rings
			var r := radius * (1.0 - u)
			var h := height * pow(1.0 - pow(r / radius, 2.0), power)
			profile.append(Vector2(maxf(r, 0.001), h - (0.04 if i == 0 else 0.0)))
		var ph := rng.randf() * TAU
		var wob := func(th: float, h: float) -> float:
			return 1.0 + lumpy * (sin(3.0 * th + ph) * 0.6 + sin(5.0 * th + ph * 2.0) * 0.4)
		var mi := add_mesh(lathe(profile, 28, colorf, wob), vc_mat(kind), Vector3(centre.x, GROUND_Y, centre.z), node_name)
		if collide:
			solid(mi)
		return mi

	## Many copies of one mesh in a single draw call.
	func multi(mesh: Mesh, mat: Material, xforms: Array, node_name: String, shadow := false) -> void:
		if xforms.is_empty():
			return
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = xforms.size()
		for i in xforms.size():
			mm.set_instance_transform(i, xforms[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = node_name
		mmi.multimesh = mm
		mmi.material_override = mat
		if not shadow:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 170.0
		holder.add_child(mmi)

	## A random point in a ring around `c` that is free for radius r, or null.
	func free_point(c: Vector3, rmin: float, rmax: float, r: float) -> Variant:
		for k in 24:
			var a := rng.randf() * TAU
			var d := sqrt(rng.randf_range(rmin * rmin, rmax * rmax))
			var p := c + Vector3(sin(a) * d, 0, cos(a) * d)
			if ok(p, r):
				return p
		return null

	func flower_clump(c: Vector3, n: int, spread: float, names: Array) -> void:
		for i in n:
			var p := c + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * spread
			if ok(p, 0.3):
				place(names[rng.randi() % names.size()], p, rng.randf_range(1.8, 2.6))

	# --- Bramble Isle ---------------------------------------------------------

	func bramble() -> void:
		for a in [[Vector2(12, 7), 3.5], [Vector2(-11.5, 14.5), 3.5], [Vector2(-10, -3), 3.5], [Vector2(4, -12), 3.5],
				[Vector2(-4, 22), 3.5], [Vector2(20, -4), 3.5], [Vector2(-24, 12), 3.5], [Vector2(19, 28), 4.0],
				[Vector2(23, 24.5), 4.0], [Vector2(-14, -8), 7.0], [Vector2(7, 36), 3.0],
				[Vector2(12.5, 28), 4.5], [Vector2(-29.7, -24.8), 4.5], [Vector2(33.3, -10.9), 4.5],
				[Vector2(26.7, -22.1), 4.5], [Vector2(-24, -29.8), 4.5], [Vector2(-25.1, 19.6), 4.5],
				[Vector2(-31, -12.6), 4.5]]:
			avoid.append(a)
		# The dirt path winds from the landing up to the oak's rise.
		var route := spline([Vector3(1.5, 0, 40), Vector3(0, 0, 31), Vector3(-1.5, 0, 24), Vector3(2.5, 0, 17),
				Vector3(4.5, 0, 9.5), Vector3(1.0, 0, 2.0), Vector3(-2.5, 0, -5.5), Vector3(-1.5, 0, -12.5),
				Vector3(1.5, 0, -19.0), Vector3(3.0, 0, -24.0)], 8)
		path_pts = route
		ribbon(route, 2.7, Color("c09a62"), "DirtPath")
		# The oak on its rise.
		var rise := Vector3(3, 0, -31)
		var rise_h := 1.5
		dome(rise, 11.5, rise_h, 1.5, func(_th, h, _r): return Color("66bc48").lerp(Color("86cf55"), clampf(h / rise_h, 0, 1)),
				"grass", "OakRise", 0.03)
		place("tree_oak_big", Vector3(rise.x, GROUND_Y + rise_h, rise.z), 1.85, 0.6)
		claim(rise, 9.0)
		# Roots and mushrooms at its foot, a log to sit on.
		place("log", Vector3(rise.x + 5.5, 0, rise.z + 8.5), 1.3, 0.4)
		place("mushroom_cluster", Vector3(rise.x - 2.5, 0, rise.z + 7.5), 1.6)
		# Skep stand: a row of straw beehives on a plank bench.
		var stand := Vector3(-17, GROUND_Y, -20)
		var bench_top := 0.95
		box(Vector3(7.4, 0.14, 1.3), stand + Vector3(0, bench_top, 0), Color("a4743f"), "wood", "SkepBench", true)
		for lx in [-3.3, 3.3]:
			for lz in [-0.5, 0.5]:
				box(Vector3(0.16, bench_top, 0.16), stand + Vector3(lx, bench_top * 0.5, lz), Color("7d542c"), "wood", "SkepLeg")
		for i in 5:
			place("beehive", Vector3(stand.x - 2.9 + i * 1.45, stand.y + bench_top + 0.07, stand.z), 1.45, rng.randf_range(-0.2, 0.2), [])
		claim(stand, 5.0)
		place("barrel", Vector3(stand.x + 5.2, 0, stand.z + 0.8), 1.0)
		flower_clump(stand + Vector3(0, 0, 2.6), 16, 4.0, ["flowers_a", "flowers_b"])
		# Split-rail fence along both sides of the path, with gaps.
		var arc := 0.0
		var next_at := 2.2
		var count := 0
		for i in range(1, route.size()):
			arc += route[i].distance_to(route[i - 1])
			if arc < next_at:
				continue
			next_at += 2.15
			count += 1
			var c: Vector3 = route[i]
			if c.z > 20.0 or count % 6 == 0:
				continue
			var t: Vector3 = (route[mini(i + 1, route.size() - 1)] - route[maxi(i - 1, 0)]).normalized()
			var n := Vector3(-t.z, 0, t.x)
			for side in [-1.0, 1.0]:
				var p: Vector3 = c + n * side * 2.9
				if ok(p, 0.6):
					place("fence_section", p, 1.0, atan2(-t.z, t.x))
		# Blackberries along the way and at the rise.
		for i in 11:
			var near: Vector3 = route[rng.randi_range(6, route.size() - 10)]
			var p = free_point(near, 4.2, 9.0, 2.2)
			if p != null:
				place("bush_berry", p, rng.randf_range(1.15, 1.5))
				claim(p, 1.6)
		# Wildflowers: clumps along the path and around the rise.
		for i in 30:
			var near: Vector3 = route[rng.randi_range(4, route.size() - 4)]
			var p = free_point(near, 3.4, 6.5, 0.4)
			if p != null:
				flower_clump(p, 13, 2.0, ["flowers_a", "flowers_b", "flowers_a"])
		# Drifts beside the landing, where the path begins.
		for i in 5:
			var p = free_point(Vector3(0, 0, 30), 5.0, 12.0, 0.4)
			if p != null:
				flower_clump(p, 12, 2.0, ["flowers_a", "flowers_b"])
		for i in 8:
			var a := rng.randf() * TAU
			flower_clump(rise + Vector3(sin(a), 0, cos(a)) * 11.5, 8, 2.0, ["flowers_a", "flowers_b"])

	# --- Shell Cay ----------------------------------------------------------

	func shell_cay() -> void:
		for v in [Vector2(-31, 13), Vector2(-20, -15), Vector2(-19, -2), Vector2(-9, 1), Vector2(-6, -10), Vector2(26, 2),
				Vector2(37, 0), Vector2(31, 11), Vector2(21, -16), Vector2(16, -12), Vector2(-23, 14), Vector2(0, 26),
				Vector2(30, 6), Vector2(-18, 22.5), Vector2(4.8, 22.6), Vector2(-3.6, 21.5), Vector2(6.8, 25),
				Vector2(7, 36), Vector2(-6.2, 41.5), Vector2(6.2, 41.5), Vector2(-14.4, 13.6), Vector2(-16.9, 12.2)]:
			avoid.append([v, 3.5])
		avoid.append([Vector2(0, 0), 11.5])  # the tide pool
		for x in range(-52, -17, 4):
			avoid.append([Vector2(x, 17), 3.5])  # the old jetty
		# Fat mooring posts at the end of the jetty (its planks run out to x -49.8, deck top y 1.7).
		for z in [15.9, 18.1]:
			place("mooring_post", Vector3(-49.0, 1.7, z), Vector3(2.6, 3.0, 2.6), 0.0)
		# A coil of rope between them.
		place("fishing_net", Vector3(-47.0, 1.7, 17.0), 0.7, 0.3)
		# The giant spiral shell, lying on the sand with its mouth towards the landing.
		_giant_shell(Vector3(14, 0, 31.5))
		# Leaning palms on the shore.
		var palm_spots := [Vector3(35, 0, 15), Vector3(33, 0, -12), Vector3(8, 0, -35), Vector3(-12, 0, -34),
				Vector3(-34, 0, -8), Vector3(-36, 0, 3), Vector3(27, 0, 28), Vector3(-30, 0, 27)]
		for p: Vector3 in palm_spots:
			if ok(p, 1.0):
				var out := atan2(p.x, p.z)
				tilted("palm_a" if rng.randf() < 0.5 else "palm_b", Vector3(p.x, GROUND_Y, p.z), rng.randf_range(0.95, 1.2),
						out + rng.randf_range(-0.4, 0.4), rng.randf_range(11, 17))
				claim(p, 1.5)
		# Hibiscus: green bushes covered in red flowers.
		var flowers: Array = []
		var flower_mesh := SphereMesh.new()
		flower_mesh.radius = 0.27
		flower_mesh.height = 0.27
		flower_mesh.radial_segments = 7
		flower_mesh.rings = 3
		var spots: Array = []
		for k in 7:
			var near: Vector3 = [Vector3(-27, 0, -8), Vector3(24, 0, 20), Vector3(-10, 0, 33), Vector3(29, 0, -4),
					Vector3(-3, 0, -28), Vector3(13, 0, -27), Vector3(-26, 0, 24)][k]
			var c = free_point(near, 0.0, 5.0, 2.5)
			if c != null:
				spots.append(c)
		for c: Vector3 in spots:
			claim(c, 3.2)
			for j in 3:
				var bp: Vector3 = c + Vector3(sin(j * 2.1 + 0.4), 0, cos(j * 2.1 + 0.4)) * 1.5
				var s := rng.randf_range(1.15, 1.45)
				place("bush_b", bp, s)
				for f in 13:
					var a := rng.randf() * TAU
					var el := rng.randf_range(0.35, 1.2)
					var pos: Vector3 = bp + Vector3(sin(a) * cos(el) * 1.05, 0.55 + sin(el) * 0.75, cos(a) * cos(el) * 1.05) * s
					pos.y += GROUND_Y - 0.05
					flowers.append(Transform3D(Basis(Vector3.UP, a) * Basis.from_scale(Vector3(1.0, 0.45, 1.0)) * rng.randf_range(0.8, 1.2), pos))
		multi(flower_mesh, ArtKit.material(Color("e5263c"), "matte"), flowers, "HibiscusFlowers")
		for k in 5:
			var p = free_point(Vector3(0, 0, 30), 4.0, 18.0, 0.5)
			if p != null:
				place("starfish", p, 1.4)
				place("shell_scallop", p + Vector3(1.2, 0, 0.8), 1.5)

	## A conch-like spiral lathed from a profile with a spiral ridge and pink bands.
	func _giant_shell(at: Vector3) -> void:
		var length := 5.2
		var radius0 := 2.1
		# Deep throat (dark), then a flared lip, then the body (pass 2: it read as a flat pink bowl).
		var profile: Array = [Vector2(0.001, 1.25), Vector2(radius0 * 0.4, 1.2), Vector2(radius0 * 0.68, 0.85),
				Vector2(radius0 * 0.84, 0.45), Vector2(radius0 * 1.3, -0.12), Vector2(radius0 * 1.22, 0.12),
				Vector2(radius0 * 1.06, 0.3)]
		var rings := 22
		for i in rings + 1:
			var t := float(i) / rings
			var bulge := 0.9 + 0.3 * sin(PI * clampf(t * 3.0, 0.0, 1.0))
			var r := radius0 * pow(1.0 - t, 0.9) * bulge * 1.06
			profile.append(Vector2(maxf(r, 0.001), 0.3 + t * length))
		var colorf := func(th: float, h: float, r: float) -> Color:
			var t := clampf((h - 0.3) / length, 0.0, 1.0)
			if h < 1.3 and r < radius0 * 0.9:
				return Color("5a2a2c").lerp(Color("9a4a44"), clampf((1.3 - h) / 1.0, 0.0, 1.0))  # dark inside the mouth
			if h < 0.3:
				return Color("fff0d8")  # pale flared lip
			var band := fposmod(t * 5.0 - th / TAU, 1.0)
			var c := Color("f4d9b0")
			if band < 0.32:
				c = Color("e0805f")
			elif band < 0.4:
				c = Color("8f4d3a")
			elif band < 0.5:
				c = Color("fff1d6")
			return c.lerp(Color("b8704c"), t * t * 0.6)
		var wob := func(th: float, h: float) -> float:
			var t := clampf((h - 0.3) / length, 0.0, 1.0)
			return 1.0 + 0.17 * (1.0 - 0.5 * t) * sin(TAU * (t * 5.0) - th)
		var mi := add_mesh(lathe(profile, 36, colorf, wob), vc_mat("matte"), Vector3.ZERO, "GiantShell")
		# Lie on its side: apex away from the landing and slightly up, mouth to the sea-side of the beach.
		# Mouth turned to the east (away from the landing and the approach) so the spiral side shows.
		mi.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(105)) * Basis(Vector3.RIGHT, deg_to_rad(-62)) * Basis.from_scale(Vector3.ONE * 1.3),
				Vector3(at.x, GROUND_Y + radius0 * 1.4, at.z))
		solid(mi)
		claim(at, 6.0)

	# --- Redrock Basin --------------------------------------------------------

	func redrock() -> void:
		_arch(Vector3(-4, 0, -33))
		claim(Vector3(-4, 0, -33), 9.0)
		# A small blue pool under an outcrop, with a trickle running down the rocks.
		var pool := Vector3(10.5, 0, -27)
		terrain._pond(pool, Vector2(3.4, 2.8), Color("3db4cc"), Color("b0623f"))
		claim(pool, 4.0)
		place("rock_medium_a", Vector3(13.5, 0, -30.5), 1.9, 0.5, [], Color("b45f3c"))
		place("rock_medium_a", Vector3(15.2, 0, -31.8), 1.5, 2.2, [], Color("c06e45"))
		place("rock_medium_b", Vector3(14.3, 0, -29.8), 1.7, 1.0, [], Color("a3523a"))
		var water := ArtKit.material(Color("9be4f2"), "glow")
		var bm := BoxMesh.new()
		bm.size = Vector3(0.4, 2.0, 0.06)
		var tr := add_mesh(bm, water, Vector3(12.6, GROUND_Y + 1.7, -29.2), "Trickle", false)
		tr.rotation = Vector3(deg_to_rad(-6), deg_to_rad(-52), 0)
		# Burrow holes in red banks.
		for b in [[Vector3(-13, 0, 18), 6.0, 3.0, 0.2], [Vector3(22, 0, 17), 6.0, 3.0, -0.4], [Vector3(-17, 0, -15), 5.5, 2.8, 0.9]]:
			_bank(b[0], b[1], b[2], b[3])
		# Cactus gardens near the arch and the banks, round and pad.
		for c in [Vector3(-17, 0, -26), Vector3(7, 0, -36), Vector3(24, 0, -33), Vector3(-30, 0, -6), Vector3(26, 0, 14)]:
			for i in 6:
				var p: Variant = free_point(c, 0.5, 4.5, 0.8)
				if p != null:
					place(["cactus_round", "cactus_pads", "cactus_round", "cactus_tall"][i % 4], p, rng.randf_range(0.9, 1.3))
		for i in 22:
			var p: Variant = free_point(Vector3(0, 0, -8), 6.0, 36.0, 0.5)
			if p != null:
				place("dry_shrub", p, rng.randf_range(1.0, 1.5))

	## A banded sandstone arch: an extruded ring with rough surfaces and stripes of red, orange and cream.
	func _arch(at: Vector3) -> void:
		var wo := 8.4
		var wi := 4.7
		var ho := 12.6
		var hi := 8.2
		var leg := 3.2
		var depth := 5.2
		var arc_n := 56
		var leg_n := 8
		var outer: Array = []
		var inner: Array = []
		for pair in [[wo, ho, outer], [wi, hi, inner]]:
			var w: float = pair[0]
			var hh: float = pair[1]
			var o: Array = pair[2]
			for k in leg_n:
				o.append(Vector2(-w, leg * k / leg_n))
			for j in arc_n + 1:
				var ph := PI - PI * j / arc_n
				o.append(Vector2(w * cos(ph), leg + (hh - leg) * sin(ph)))
			for k in range(1, leg_n + 1):
				o.append(Vector2(w, leg * (leg_n - k) / leg_n))
		var noise := FastNoiseLite.new()
		noise.seed = rng.randi()
		noise.frequency = 0.16
		var bands := [Color("a03d2a"), Color("c4573a"), Color("dc7640"), Color("efae6e"), Color("f2cf9c"), Color("d9693f"), Color("b3482f")]
		var cam_c := Vector3(0, 6.0, 0)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var zs := 8
		# vertex(point index, z step, loop) with rock noise.
		var vert := func(loop: Array, i: int, zi: int, inward: bool) -> Vector3:
			var q: Vector2 = loop[i]
			var z := (float(zi) / zs - 0.5) * depth
			z *= 1.0 + 0.1 * sin(q.x * 0.7 + q.y)
			var v := Vector3(q.x, q.y, z)
			var n := noise.get_noise_3d(v.x, v.y, v.z)
			var push := Vector3(q.x, q.y - 5.0, 0.0).normalized() * (-1.0 if inward else 1.0)
			if i == 0 or i == loop.size() - 1:
				push = Vector3(0, 0, 0)
			var edge := 1.0 if zi > 0 and zi < zs else 0.5
			return v + push * n * 0.9 * edge + Vector3(0, 0, n * 0.5) * (0.0 if zi == 0 or zi == zs else 1.0)
		var col := func(v: Vector3, shade: float) -> Color:
			var idx := (v.y + noise.get_noise_2d(v.x * 2.0, v.z * 2.0 + v.y) * 1.6) / 1.35
			var c: Color = bands[posmod(int(floorf(idx)), bands.size())]
			return c.darkened(shade)
		for pair in [[outer, false, 0.0], [inner, true, 0.18]]:
			var loop: Array = pair[0]
			var inward: bool = pair[1]
			for i in loop.size() - 1:
				for zi in zs:
					var a: Vector3 = vert.call(loop, i, zi, inward)
					var b: Vector3 = vert.call(loop, i + 1, zi, inward)
					var c: Vector3 = vert.call(loop, i + 1, zi + 1, inward)
					var d: Vector3 = vert.call(loop, i, zi + 1, inward)
					var mid := (a + c) * 0.5
					var dir := Vector3(mid.x - cam_c.x, mid.y - cam_c.y, 0.0).normalized() * (-1.0 if inward else 1.0)
					var sh: float = pair[2]
					var cq: Color = col.call(mid, sh)  # one colour per quad: crisp bands
					tri_dir(st, a, b, c, dir, cq, cq, cq)
					tri_dir(st, a, c, d, dir, cq, cq, cq)
		# Front and back faces: strips between the outer and inner loops.
		for zi in [0, zs]:
			var dirz := Vector3(0, 0, -1.0 if zi == 0 else 1.0)
			for i in outer.size() - 1:
				var a: Vector3 = vert.call(outer, i, zi, false)
				var b: Vector3 = vert.call(outer, i + 1, zi, false)
				var c: Vector3 = vert.call(inner, i + 1, zi, true)
				var d: Vector3 = vert.call(inner, i, zi, true)
				var sh := 0.06
				var cq: Color = col.call((a + c) * 0.5, sh)
				tri_dir(st, a, b, c, dirz, cq, cq, cq)
				tri_dir(st, a, c, d, dirz, cq, cq, cq)
		st.generate_normals()
		var mi := add_mesh(st.commit(), vc_mat("matte"), Vector3(at.x, GROUND_Y - 0.1, at.z), "SandstoneArch")
		mi.rotation.y = deg_to_rad(6)
		solid(mi)
		# Fallen blocks at the feet of the arch.
		for i in 6:
			var side := -1.0 if i % 2 == 0 else 1.0
			place("rock_medium_a", Vector3(at.x + side * (rng.randf_range(5.0, 11.0)), 0, at.z + rng.randf_range(-3.5, 4.5)),
					rng.randf_range(0.8, 1.5), null, [], Color("b4552f"))

	## A low red bank with burrow holes facing the middle of the island.
	func _bank(c: Vector3, radius: float, height: float, face: float) -> void:
		var near: Variant = free_point(c, 0.0, 2.5, radius * 0.35)  # stay clear of the wildlife zones (Burrow flats, Spring, Red arch)
		if near == null:
			return
		c = near
		var bands := [Color("9a3f26"), Color("b4502f"), Color("c8693a"), Color("a84a2d")]
		var noise := FastNoiseLite.new()
		noise.seed = rng.randi()
		var cf := func(th: float, h: float, _r: float) -> Color:
			var idx := (h + noise.get_noise_2d(th * 3.0, h * 2.0) * 0.5) / 0.55
			return bands[posmod(int(floorf(idx)), bands.size())]
		dome(c, radius, height, 0.8, cf, "matte", "RedBank", 0.06)
		claim(c, radius * 0.9)
		# Burrow holes: dark squashed blobs set into the slope, facing the island middle.
		var toward := Vector2(-c.x, -c.z).normalized()
		var hole := SphereMesh.new()
		hole.radius = 0.5
		hole.height = 1.0
		hole.radial_segments = 10
		hole.rings = 5
		var xf: Array = []
		for k in 4:
			var ang := atan2(toward.x, toward.y) + (k - 1.5) * 0.55 + face * 0.3
			var rr := radius * rng.randf_range(0.5, 0.64)
			var u := rr / radius
			var h := height * pow(1.0 - u * u, 0.8)
			var p := Vector3(c.x + sin(ang) * rr, GROUND_Y + h + 0.05, c.z + cos(ang) * rr)
			xf.append(Transform3D(Basis(Vector3.UP, ang) * Basis(Vector3.RIGHT, deg_to_rad(-25)) * Basis.from_scale(Vector3(1.1, 0.85, 0.8)), p))
		multi(hole, ArtKit.material(Color("2b1912"), "matte"), xf, "BurrowHoles")

	# --- Frostbell Ridge ------------------------------------------------------

	func frostbell() -> void:
		# Grey boulders crusted with orange lichen, standing out of the snow.
		var blobs: Array = []
		var groups := [Vector3(-22, 0, -3), Vector3(-17, 0, -19), Vector3(21, 0, -17), Vector3(26, 0, 10), Vector3(-30, 0, -22)]
		var n_boulders := 0
		for g: Vector3 in groups:
			for i in 3:
				var p: Variant = free_point(g, 0.0, 5.5, 2.6)
				if p == null:
					continue
				var s := rng.randf_range(1.1, 1.8) if i == 0 else rng.randf_range(0.7, 1.1)
				var kind := "rock_large_a" if i % 2 == 0 else "rock_large_b"
				var yaw := rng.randf() * TAU
				var pos := Vector3(p.x, GROUND_Y - 0.35 * s, p.z)
				place(kind, pos, Vector3(s, s * rng.randf_range(0.9, 1.25), s), yaw, [], Color("858b92"))
				claim(p, 2.6 * s)
				n_boulders += 1
				var info: Array = terrain._mesh_of(kind)
				var aabb: AABB = (info[0] as Mesh).get_aabb()
				var rock_xf := Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(s, s, s)), pos) * (info[1] as Transform3D)
				for j in 22:
					var az := rng.randf() * TAU
					var el := rng.randf_range(0.15, 1.3)
					var dir := Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el))
					var local := aabb.get_center() + dir * aabb.size * 0.5 * 0.8
					var q := rock_xf * local
					var up := (rock_xf.basis * dir).normalized()
					var bx := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
					var bz := bx.cross(up)
					var sz := rng.randf_range(0.4, 0.9) * s
					blobs.append(Transform3D(Basis(bx * sz, up * sz * 0.3, bz * sz * 1.15), q))
		var blob := SphereMesh.new()
		blob.radius = 0.5
		blob.height = 1.0
		blob.radial_segments = 8
		blob.rings = 4
		multi(blob, ArtKit.material(Color("f28a1d"), "matte"), blobs, "LichenCrust", true)
		_bell(Vector3(11, 0, -22))
		_tracks()

	## A bell-shaped boulder, grey with orange lichen creeping over its shoulders.
	func _bell(at: Vector3) -> void:
		if not ok(at, 3.0):
			var alt = free_point(at, 2.0, 9.0, 3.0)
			if alt == null:
				return
			at = alt
		var h := 3.3
		var pts := [[1.7, 0.0], [1.62, 0.25], [1.4, 0.9], [1.12, 1.7], [0.9, 2.3], [0.62, 2.8], [0.3, 3.15], [0.0, h]]
		var profile: Array = []
		for q in pts:
			profile.append(Vector2(maxf(q[0], 0.001), q[1]))
		var noise := FastNoiseLite.new()
		noise.seed = rng.randi()
		noise.frequency = 0.9
		var cf := func(th: float, y: float, _r: float) -> Color:
			var n := noise.get_noise_2d(sin(th) * 2.0 + y, cos(th) * 2.0)
			if y > 1.6 and n > 0.05 or y > 2.6:
				return Color("f08a20")
			return Color("858b92").lerp(Color("6c727a"), clampf(1.0 - y / 2.0, 0, 1) * 0.5)
		var wob := func(th: float, y: float) -> float:
			return 1.0 + 0.06 * sin(th * 2.0 + y)
		var mi := add_mesh(lathe(profile, 24, cf, wob), vc_mat("matte"), Vector3(at.x, GROUND_Y - 0.2, at.z), "BellRock")
		mi.scale = Vector3(1.3, 1.25, 1.3)
		mi.rotation = Vector3(deg_to_rad(4), rng.randf() * TAU, deg_to_rad(-3))
		solid(mi)
		claim(at, 3.0)

	## Two lines of paw prints crossing the snow: a hare's hops and a fox's trot.
	func _tracks() -> void:
		var pad := SphereMesh.new()
		pad.radius = 0.5
		pad.height = 1.0
		pad.radial_segments = 6
		pad.rings = 3
		var xf: Array = []
		var routes := [
			[Vector3(-30, 0, 4), Vector3(-18, 0, 14), Vector3(-6, 0, 9), Vector3(2, 0, 0), Vector3(8, 0, -9), Vector3(14, 0, -16)],
			[Vector3(32, 0, 16), Vector3(22, 0, 18), Vector3(12, 0, 12), Vector3(8, 0, 4), Vector3(14, 0, -4)],
		]
		for r in routes.size():
			var line := spline(routes[r], 10)
			var arc := 0.0
			var step := 0
			var next := 0.5
			for i in range(1, line.size()):
				arc += line[i].distance_to(line[i - 1])
				if arc < next:
					continue
				var t := (line[i] - line[i - 1]).normalized()
				var n := Vector3(-t.z, 0, t.x)
				if r == 0:
					# hare: two big hind pads side by side, two small front pads ahead, then a leap
					next += 0.4 if step % 2 == 0 else 1.5
					var base: Vector3 = line[i]
					var big := step % 2 == 0
					for s in [-1.0, 1.0]:
						var p: Vector3 = base + n * s * 0.16
						xf.append(Transform3D(Basis(Vector3.UP, atan2(t.x, t.z)) * Basis.from_scale(Vector3(0.14, 0.02, 0.3 if big else 0.18)),
								Vector3(p.x, GROUND_Y + 0.025, p.z)))
				else:
					next += 0.62
					var side := -1.0 if step % 2 == 0 else 1.0
					var p2: Vector3 = line[i] + n * side * 0.11
					xf.append(Transform3D(Basis(Vector3.UP, atan2(t.x, t.z)) * Basis.from_scale(Vector3(0.11, 0.02, 0.15)),
							Vector3(p2.x, GROUND_Y + 0.025, p2.z)))
				step += 1
		multi(pad, ArtKit.material(Color("93a6bd"), "matte"), xf, "SnowTracks")
