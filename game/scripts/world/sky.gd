extends Node3D
## The sky between the islands (node "Sky" under the world root, added by
## pelicarn_ship.gd): sea barriers, wind streams and floating salvage. Data in
## scripts/data/sky_db.gd; the ship's flight (scripts/ship/ship_flight.gd)
## asks wind_at() and locked_zone_at().
##
## Visuals are cheap placeholders under clear names, for the art pass:
##   Sky/Barriers/Barrier_<island_id>/Wall  (+ Puff<n>)  fog wall around an island of a locked sea
##   Sky/Streams/Stream_<id>/Ribbon<n>                    scrolling wind streaks
##   Sky/Salvage/Crate<n> (Box, Balloon, Rope)            floating salvage crates
##
## Co-op: the host spawns, drifts and reels in the salvage; clients get the
## list through the Net section "salvage" (net_list / net_apply). Barriers and
## streams are worked out from Progress on every machine.

const BARRIER_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
uniform vec4 tint : source_color = vec4(0.9, 0.92, 0.95, 0.5);
void fragment() {
	float band = smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.55, UV.y);
	float swirl = 0.75 + 0.25 * sin(UV.x * 90.0 + TIME * 0.3 + sin(UV.y * 12.0 + TIME * 0.2) * 2.0);
	ALBEDO = tint.rgb;
	ALPHA = tint.a * band * swirl;
}
"""

const STREAM_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, shadows_disabled;
uniform vec4 tint : source_color = vec4(0.85, 0.95, 1.0, 0.5);
uniform float dashes = 30.0;
uniform float flow = 0.6;
void fragment() {
	float edge = smoothstep(0.0, 0.5, UV.x) * smoothstep(1.0, 0.5, UV.x);
	float ends = smoothstep(0.0, 0.08, UV.y) * smoothstep(1.0, 0.92, UV.y);
	float d = fract(UV.y * dashes - TIME * flow);
	float streak = smoothstep(0.0, 0.15, d) * smoothstep(0.7, 0.3, d);
	ALBEDO = tint.rgb;
	ALPHA = tint.a * edge * ends * streak;
}
"""

var _barriers: Node3D
var _streams: Node3D
var _salvage: Node3D
## Locked-sea zones: [{center, radius, sea, text, island}]
var _zones: Array = []
var _respawn: float = 0.0
var _next_id: int = 1
var _rng := RandomNumberGenerator.new()
var _ready_done := false
var _known_crossed: Array = []
var _cross_check: float = 0.0


func _ready() -> void:
	add_to_group("sky")
	var gulls: Node3D = load("res://scripts/world/guide_flock.gd").new()
	gulls.name = "GuideFlock"
	add_child(gulls)
	_rng.randomize()
	_barriers = _child("Barriers")
	_streams = _child("Streams")
	_salvage = _child("Salvage")
	_build_streams()
	# Anchors of generated islands appear a frame or two after the world.
	await get_tree().process_frame
	await get_tree().process_frame
	_build_barriers()
	_refresh()
	_ready_done = true
	Progress.changed.connect(_refresh)
	if multiplayer.is_server():
		for i in SkyDB.SALVAGE_START:
			_spawn_crate()
		_respawn = SkyDB.SALVAGE_RESPAWN


func _child(n: String) -> Node3D:
	var node := Node3D.new()
	node.name = n
	add_child(node)
	return node


# --- Barriers -------------------------------------------------------------------

func _build_barriers() -> void:
	_zones.clear()
	for a in get_tree().get_nodes_in_group("anchor"):
		var sea := String(a.sea_id)
		if not SkyDB.BARRIERS.has(sea):
			continue
		# The island centre is 80 m in front of its anchor.
		var center: Vector3 = (a as Node3D).global_transform * Vector3(0, 0, -80)
		var info: Dictionary = SkyDB.BARRIERS[sea]
		_zones.append({"center": center, "radius": SkyDB.BARRIER_RADIUS + 40.0, "sea": sea, "text": info.text,
			"island": a.island_id})
		if _barriers.has_node("Barrier_" + String(a.island_id)):
			continue
		var b := Node3D.new()
		b.name = "Barrier_" + String(a.island_id)
		b.set_meta("sea", sea)
		b.position = center
		_barriers.add_child(b)
		var wall := MeshInstance3D.new()
		wall.name = "Wall"
		var cyl := CylinderMesh.new()
		cyl.top_radius = SkyDB.BARRIER_RADIUS
		cyl.bottom_radius = SkyDB.BARRIER_RADIUS
		cyl.height = 260.0
		cyl.cap_top = false
		cyl.cap_bottom = false
		cyl.radial_segments = 48
		cyl.rings = 1
		wall.mesh = cyl
		wall.position.y = 110.0
		wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = BARRIER_SHADER
		mat.shader = sh
		mat.set_shader_parameter("tint", info.color)
		wall.material_override = mat
		b.add_child(wall)
		# A few soft puffs along the rim so it reads as weather, not glass.
		var puff_mat := StandardMaterial3D.new()
		puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var pc: Color = info.color
		puff_mat.albedo_color = Color(pc.r, pc.g, pc.b, 0.35)
		var puff_mesh := SphereMesh.new()
		puff_mesh.radius = 1.0
		puff_mesh.height = 2.0
		puff_mesh.radial_segments = 16
		puff_mesh.rings = 8
		var seed_rng := RandomNumberGenerator.new()
		seed_rng.seed = hash(String(a.island_id))
		for i in 10:
			var ang := TAU * (i + seed_rng.randf_range(-0.3, 0.3)) / 10.0
			var puff := MeshInstance3D.new()
			puff.name = "Puff%d" % i
			puff.mesh = puff_mesh
			puff.material_override = puff_mat
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var r := seed_rng.randf_range(26.0, 40.0)
			puff.scale = Vector3(r * 1.4, r * 0.8, r * 1.4)
			puff.position = Vector3(cos(ang) * SkyDB.BARRIER_RADIUS, seed_rng.randf_range(25.0, 80.0), sin(ang) * SkyDB.BARRIER_RADIUS)
			b.add_child(puff)
		FlightArt.dress_barrier(b, sea, SkyDB.BARRIER_RADIUS)  # art: per-sea weather wall (scripts/art/flight_art.gd)


## The wall of a sea just crossed rolls outwards and sinks away (every machine).
func _part(b: Node3D) -> void:
	b.set_meta("parting", true)
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_stinger"):
		audio.play_stinger("discovery")  # rate-limited: once even when several walls part
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector3(1.5, 0.02, 1.5), 4.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		b.visible = false
		b.remove_meta("parting"))


## Host: the ship flew into the wall of a sea that is open but not crossed yet.
func _check_crossing(delta: float) -> void:
	_cross_check -= delta
	if _cross_check > 0.0:
		return
	_cross_check = 0.25
	var ship := get_tree().get_first_node_in_group("ship") as Node3D
	if ship == null:
		return
	var pos := ship.global_position
	for z in _zones:
		var sea := String(z.sea)
		if not Progress.can_enter_sea(sea) or Progress.has_crossed(sea):
			continue
		var c: Vector3 = z.center
		var d := Vector2(pos.x - c.x, pos.z - c.z).length()
		# Inside the wall (or docked at one of the sea's islands).
		if d < float(z.radius):
			Progress.mark_crossed(sea)
			Events.notify(str(SkyDB.BARRIERS.get(sea, {}).get("crossed", "Pelicarn crosses into a new sea!")))
			var net := get_node_or_null("/root/Net")
			if net and net.is_online():
				net.push_now()
			return


## The locked-sea zone at `pos` (empty when the way is open).
func locked_zone_at(pos: Vector3) -> Dictionary:
	for z in _zones:
		if Progress.can_enter_sea(String(z.sea)):
			continue
		var c: Vector3 = z.center
		if Vector2(pos.x - c.x, pos.z - c.z).length() < float(z.radius):
			return z
	return {}


# --- Wind streams ----------------------------------------------------------------

func _build_streams() -> void:
	var sh := Shader.new()
	sh.code = STREAM_SHADER
	for s in SkyDB.STREAMS:
		var node := Node3D.new()
		node.name = "Stream_" + String(s.id)
		node.set_meta("sea", s.sea)
		_streams.add_child(node)
		var from: Vector3 = s.from
		var to: Vector3 = s.to
		var length := from.distance_to(to)
		var width: float = s.width
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(String(s.id))
		for i in 5:
			var ribbon := MeshInstance3D.new()
			ribbon.name = "Ribbon%d" % i
			var plane := PlaneMesh.new()
			plane.size = Vector2(rng.randf_range(2.5, 5.0), length)
			ribbon.mesh = plane
			ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var mat := ShaderMaterial.new()
			mat.shader = sh
			mat.set_shader_parameter("tint", Color(0.85, 0.95, 1.0, rng.randf_range(0.35, 0.6)))
			mat.set_shader_parameter("dashes", length / rng.randf_range(14.0, 24.0))
			mat.set_shader_parameter("flow", rng.randf_range(0.5, 0.9))
			ribbon.material_override = mat
			var off := Vector3(rng.randf_range(-0.35, 0.35) * width, rng.randf_range(-0.25, 0.25) * width, 0.0)
			# PlaneMesh lies in XZ with its length along z; uv.y runs -z -> +z,
			# so point -z... +z from `from` to `to`, then roll it a little.
			var fwd := (to - from).normalized()
			var basis := Basis.looking_at(-fwd, Vector3.UP)
			basis = basis * Basis(Vector3(0, 0, 1), rng.randf_range(-0.9, 0.9))
			ribbon.transform = Transform3D(basis, (from + to) * 0.5 + basis * off)
			node.add_child(ribbon)
		FlightArt.dress_stream(node, s)  # art: air ribbons and motes (scripts/art/flight_art.gd)


## The push of the wind streams at `pos` (m/s).
func wind_at(pos: Vector3) -> Vector3:
	var push := Vector3.ZERO
	for s in SkyDB.STREAMS:
		if not Progress.can_enter_sea(String(s.sea)):
			continue
		var a: Vector3 = s.from
		var b: Vector3 = s.to
		var ab := b - a
		var t := clampf((pos - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := pos.distance_to(a + ab * t)
		var half: float = float(s.width) * 0.5
		if d >= half:
			continue
		# Fades in and out at the ends, strongest along the middle.
		var ends := smoothstep(0.0, 0.08, t) * smoothstep(1.0, 0.9, t)
		push += ab.normalized() * float(s.strength) * (1.0 - (d / half) * (d / half)) * ends
	return push


func _refresh() -> void:
	# Animate only a crossing that just happened in flight: one new sea, with
	# the ship at its wall. A loaded save or the host's state arriving on a
	# joining friend's machine just hides the walls.
	var fresh: Array = Progress.crossed.filter(func(x) -> bool: return not _known_crossed.has(x))
	_known_crossed = Progress.crossed.duplicate()
	var animate_sea := ""
	if _ready_done and fresh.size() == 1 and _ship_at_wall(String(fresh[0])):
		animate_sea = String(fresh[0])
	for b in _barriers.get_children():
		var sea := String(b.get_meta("sea", ""))
		var gone := Progress.can_enter_sea(sea) and Progress.has_crossed(sea)
		if gone and (b as Node3D).visible and sea == animate_sea:
			_part(b as Node3D)
		elif not gone:
			(b as Node3D).visible = true
			(b as Node3D).scale = Vector3.ONE
		elif not b.has_meta("parting"):
			(b as Node3D).visible = false
	for s in _streams.get_children():
		(s as Node3D).visible = Progress.can_enter_sea(String(s.get_meta("sea", "")))


func _ship_at_wall(sea: String) -> bool:
	var ship := get_tree().get_first_node_in_group("ship") as Node3D
	if ship == null:
		return false
	for z in _zones:
		if String(z.sea) != sea:
			continue
		var c: Vector3 = z.center
		if Vector2(ship.global_position.x - c.x, ship.global_position.z - c.z).length() < float(z.radius) + 60.0:
			return true
	return false


# --- Salvage -----------------------------------------------------------------------

func _process(delta: float) -> void:
	if not multiplayer.is_server():
		_client_crates(delta)
		return
	_check_crossing(delta)
	_respawn -= delta
	if _respawn <= 0.0:
		_respawn = SkyDB.SALVAGE_RESPAWN
		if crates().size() < SkyDB.SALVAGE_MAX:
			_spawn_crate()
	for c in crates():
		var crate := c as Node3D
		if crate.get_meta("reel_t", -1.0) >= 0.0:
			_reel_step(crate, delta)
			continue
		var life: float = crate.get_meta("life", 0.0) + delta
		crate.set_meta("life", life)
		if life > SkyDB.SALVAGE_LIFETIME:
			crate.queue_free()
			continue
		var drift: Vector3 = crate.get_meta("drift", Vector3.ZERO)
		var base: Vector3 = crate.get_meta("base", crate.position) + drift * delta
		crate.set_meta("base", base)
		crate.position = base + Vector3(0, sin(life * 0.8 + crate.get_meta("phase", 0.0)) * 0.8, 0)
		crate.rotation.y += delta * 0.15


func crates() -> Array:
	return _salvage.get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())


## Host: a new crate somewhere along an open wind stream (between islands).
func _spawn_crate(at: Variant = null) -> Node3D:
	var pos: Vector3
	if at is Vector3:
		pos = at
	else:
		var open: Array = SkyDB.open_streams(Progress)
		if open.is_empty():
			return null
		var s: Dictionary = open[_rng.randi() % open.size()]
		var a: Vector3 = s.from
		var b: Vector3 = s.to
		pos = a.lerp(b, _rng.randf_range(0.15, 0.85)) + Vector3(_rng.randf_range(-45, 45), _rng.randf_range(-12, 14), _rng.randf_range(-45, 45))
		pos.y = maxf(pos.y, 22.0)
	var crate := _make_crate(_next_id)
	_next_id += 1
	crate.position = pos
	crate.set_meta("base", pos)
	crate.set_meta("phase", _rng.randf() * TAU)
	var ang := _rng.randf() * TAU
	crate.set_meta("drift", Vector3(cos(ang), 0, sin(ang)) * _rng.randf_range(0.3, 0.9))
	_salvage.add_child(crate)
	return crate


func _make_crate(id: int) -> Node3D:
	var crate := Node3D.new()
	crate.name = "Crate%d" % id
	crate.set_meta("id", id)
	crate.add_to_group("salvage")
	var box := MeshInstance3D.new()
	box.name = "Box"
	var bm := BoxMesh.new()
	bm.size = Vector3(1.6, 1.2, 1.2)
	box.mesh = bm
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.7, 0.5, 0.3)
	box.material_override = wood
	crate.add_child(box)
	var rope := MeshInstance3D.new()
	rope.name = "Rope"
	var rm := CylinderMesh.new()
	rm.top_radius = 0.04
	rm.bottom_radius = 0.04
	rm.height = 2.0
	rope.mesh = rm
	rope.position = Vector3(0, 1.6, 0)
	crate.add_child(rope)
	var balloon := MeshInstance3D.new()
	balloon.name = "Balloon"
	var sm := SphereMesh.new()
	sm.radius = 1.3
	sm.height = 3.0
	balloon.mesh = sm
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.95, 0.45, 0.35)
	balloon.material_override = cloth
	balloon.position = Vector3(0, 3.6, 0)
	crate.add_child(balloon)
	var tag := Label3D.new()
	tag.name = "Tag"
	tag.text = "Salvage"
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 64
	tag.outline_size = 12
	tag.pixel_size = 0.02
	tag.position = Vector3(0, 6.0, 0)
	tag.visibility_range_end = 220.0
	crate.add_child(tag)
	FlightArt.swap(crate, "salvage_crate")  # art: model from assets/flight when it exists
	return crate


## Host: the nearest crate within `range_m` of the ship's hull, or null.
func crate_near_ship(ship: Node3D, range_m: float) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for c in crates():
		var crate := c as Node3D
		if crate.get_meta("reel_t", -1.0) >= 0.0 or bool(crate.get_meta("net_reel", false)):
			continue
		var d := hull_distance(ship, crate.global_position)
		if d <= range_m and d < best_d:
			best = crate
			best_d = d
	return best


## Distance from a point to Pelicarn's rough hull box (ship space).
static func hull_distance(ship: Node3D, point: Vector3) -> float:
	var p := ship.global_transform.affine_inverse() * point
	var q := Vector3(clampf(p.x, -10.0, 10.0), clampf(p.y, 0.0, 38.0), clampf(p.z, -40.0, 58.0))
	return p.distance_to(q)


## Host: reel `crate` onto the ship's deck at `deck_local` (ship space).
## `done` is called with the crate when it lands.
func reel_in(crate: Node3D, ship: Node3D, deck_local: Vector3, done: Callable) -> void:
	crate.set_meta("reel_t", 0.0)
	crate.set_meta("reel_from", ship.to_local(crate.global_position))
	crate.set_meta("reel_to", deck_local)
	crate.set_meta("reel_ship", ship)
	crate.set_meta("reel_done", done)


func _reel_step(crate: Node3D, delta: float) -> void:
	var t: float = crate.get_meta("reel_t") + delta / SkyDB.REEL_SECONDS
	crate.set_meta("reel_t", t)
	var ship := crate.get_meta("reel_ship") as Node3D
	if ship == null:
		crate.queue_free()
		return
	var k := clampf(t, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var from: Vector3 = crate.get_meta("reel_from")
	var to: Vector3 = crate.get_meta("reel_to")
	var local := from.lerp(to, k) + Vector3(0, sin(k * PI) * 4.0, 0)
	crate.global_position = ship.to_global(local)
	crate.scale = Vector3.ONE * lerpf(1.0, 0.6, k)
	if t >= 1.0:
		var done: Callable = crate.get_meta("reel_done")
		crate.queue_free()
		if done.is_valid():
			done.call(crate)


# --- Co-op ---------------------------------------------------------------------------

## Host: the crates for the Net section "salvage" ([id, x, y, z, reeling]).
func net_list() -> Array:
	var out: Array = []
	for c in crates():
		var crate := c as Node3D
		var p := crate.global_position
		out.append([int(crate.get_meta("id")), snappedf(p.x, 0.1), snappedf(p.y, 0.1), snappedf(p.z, 0.1),
			crate.get_meta("reel_t", -1.0) >= 0.0])
	return out


## Client: show the host's crates (smoothly moved in _client_crates).
func net_apply(list: Array) -> void:
	var seen: Dictionary = {}
	for e in list:
		var row: Array = e
		var id := int(row[0])
		seen[id] = true
		var crate := _salvage.get_node_or_null("Crate%d" % id) as Node3D
		var pos := Vector3(float(row[1]), float(row[2]), float(row[3]))
		if crate == null:
			crate = _make_crate(id)
			_salvage.add_child(crate)
			crate.global_position = pos
		crate.set_meta("net_pos", pos)
		crate.set_meta("net_reel", bool(row[4]))
	for c in _salvage.get_children():
		if not seen.has(int(c.get_meta("id", -1))):
			c.queue_free()


func _client_crates(delta: float) -> void:
	for c in _salvage.get_children():
		var crate := c as Node3D
		if not crate.has_meta("net_pos"):
			continue
		var target: Vector3 = crate.get_meta("net_pos")
		crate.global_position = crate.global_position.lerp(target, 1.0 - exp(-(12.0 if crate.get_meta("net_reel", false) else 4.0) * delta))
		if crate.get_meta("net_reel", false):
			crate.scale = crate.scale.lerp(Vector3.ONE * 0.6, 1.0 - exp(-2.0 * delta))
