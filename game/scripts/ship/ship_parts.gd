extends Node3D
## The sea upgrades as real parts of the ship, and Nell's scaffolding while
## she builds a part overnight (node "ShipParts" under the ship, added by
## ShipParts.attach(ship) in pelicarn_ship.gd _ready).
##
## Looks only: every machine builds the same nodes from synced Progress
## (built, order), nothing here is sent over the network. What the parts do
## to flying lives in ship_flight.gd (numbers in UpgradesDB).
##
## Placeholder nodes for the art pass (restyle or swap freely, keep the names):
##   Pelicarn/ShipParts/SteamBoiler/BoilerL|BoilerR (Drum, Band, Funnel, Smoke)
##   Pelicarn/ShipParts/BrassPlating/PlateL<n>|PlateR<n>, BowPlate
##   Pelicarn/ShipParts/StormRig/SailL|SailR, SparL|SparR (+ the model's gasbag grows by STORM_SCALE)
##   Pelicarn/FogLantern/Beam (SpotLight3D) + BeamCone, on while not docked
##   Pelicarn/ShipParts/BuildSite (Pole<n>, Plank<n>, Tarp, Crate<n>, WorkLamp)

## The bigger gasbag: the model's envelope mesh grows by this much (its own
## node breathes in the "cruise" animation, so the mesh child is scaled and
## the propellers and pennant on it move out to match).
## Soft light shaft: strongest at the lantern, fading ahead and at its edges.
const BEAM_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.85, 0.55, 0.3);
void fragment() {
	float along = clamp(UV.y, 0.0, 1.0);   // 1 at the lantern (narrow end), 0 far ahead
	float edge = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = tint.rgb;
	ALPHA = tint.a * along * smoothstep(0.0, 0.35, along) * edge;
}
"""

const STORM_SCALE := Vector3(1.08, 1.1, 1.12)
const BOILER_AT := [Vector3(-10.3, 7.0, 47.75), Vector3(10.3, 7.0, 47.75)]
## Brass plates along both sides of the hull: z positions, and rows of
## [height, distance from the middle, tilt] (the hull is about 8.6 m wide at
## the portholes and narrows to the keel; measured from pelicarn.glb).
## One belt along the lower (wooden) band, so the white hull and portholes stay.
const PLATE_Z := [-5.0, 1.0, 7.0, 13.0, 19.0, 25.0, 31.0, 37.0, 43.0]
const PLATE_ROWS := [[3.55, 8.12, 0.3]]
## Seconds between Nell's hammer knocks while she builds at night.
const KNOCK_EVERY := Vector2(2.5, 5.0)

const BRASS := Color(0.78, 0.58, 0.26)
const DARK_BRASS := Color(0.5, 0.36, 0.18)
const RED := Color(0.62, 0.2, 0.16)
const WOOD := Color(0.62, 0.45, 0.28)
const CANVAS := Color(0.86, 0.8, 0.66)
const STORM_CANVAS := Color(0.44, 0.5, 0.6)

var ship: Node3D
var _boiler: Node3D
var _plating: Node3D
var _storm: Node3D
var _site: Node3D
var _beam: SpotLight3D
var _beam_cone: MeshInstance3D
var _envelope: Node3D
## Envelope_mesh and the things fixed to the gasbag -> their base transform.
var _bag_parts: Dictionary = {}
var _site_for: String = ""
var _last_order: String = ""
var _knock_t: float = 3.0
var _rng := RandomNumberGenerator.new()


static func attach(the_ship: Node3D) -> Node3D:
	if the_ship.has_node("ShipParts"):
		return the_ship.get_node("ShipParts")
	var parts: Node3D = (load("res://scripts/ship/ship_parts.gd") as GDScript).new()
	parts.name = "ShipParts"
	the_ship.add_child(parts)
	return parts


func _ready() -> void:
	ship = get_parent()
	_rng.randomize()
	_envelope = ship.get_node_or_null("Model/Pelicarn/Envelope") as Node3D
	if _envelope:
		for c in _envelope.get_children():
			if c is Node3D:
				_bag_parts[c] = [(c as Node3D).position, (c as Node3D).scale]
	_boiler = _build_boiler()
	_plating = _build_plating()
	_storm = _build_storm_rig()
	_build_beam()
	var progress := _progress()
	if progress:
		progress.changed.connect(_refresh)
		_last_order = str(progress.order)
	_refresh()


func _progress() -> Node:
	return get_tree().root.get_node_or_null("Progress") if is_inside_tree() else null


func _built(id: String) -> bool:
	var p := _progress()
	return p != null and p.is_built(id)


func _refresh() -> void:
	var p := _progress()
	if p == null:
		return
	_boiler.visible = _built("steam_boiler")
	_plating.visible = _built("brass_plating")
	_storm.visible = _built("storm_sails")
	var big := _built("storm_sails")
	for c in _bag_parts:
		if not is_instance_valid(c):
			continue
		var base: Array = _bag_parts[c]
		var n3 := c as Node3D
		n3.position = (base[0] as Vector3) * (STORM_SCALE if big else Vector3.ONE)
		if n3 is MeshInstance3D:
			n3.scale = (base[1] as Vector3) * (STORM_SCALE if big else Vector3.ONE)
	var order := str(p.order)
	# The order just finished (every machine sees order go back to ""): a reveal.
	if _last_order != "" and order == "" and p.is_built(_last_order):
		_reveal(_last_order)
	_last_order = order
	_update_site(order)


# --- Fog lantern beam -------------------------------------------------------------

func _build_beam() -> void:
	var lantern := ship.get_node_or_null("FogLantern") as Node3D
	if lantern == null or lantern.has_node("Beam"):
		return
	_beam = SpotLight3D.new()
	_beam.name = "Beam"
	_beam.light_color = Color(1.0, 0.88, 0.6)
	_beam.light_energy = 6.0
	_beam.spot_range = 120.0
	_beam.spot_angle = 14.0
	_beam.shadow_enabled = false
	_beam.visible = false
	lantern.add_child(_beam)  # SpotLight3D shines along -z: ship forward
	_beam_cone = MeshInstance3D.new()
	_beam_cone.name = "BeamCone"
	var cone := CylinderMesh.new()
	cone.top_radius = 9.0      # far end (the top ends up ahead of the ship)
	cone.bottom_radius = 0.7   # at the lantern
	cone.height = 46.0
	cone.cap_top = false
	cone.cap_bottom = false
	cone.radial_segments = 20
	cone.rings = 4
	_beam_cone.mesh = cone
	_beam_cone.rotation.x = -PI / 2.0  # the cylinder's +y points along -z (ship forward)
	_beam_cone.position = Vector3(0, 0, -23.5)
	_beam_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = BEAM_SHADER
	mat.shader = sh
	_beam_cone.material_override = mat
	_beam_cone.add_to_group("no_toon")
	_beam_cone.visible = false
	lantern.add_child(_beam_cone)


## The beam is on while the ship is away from an anchor (flying by hand or on
## the autopilot), brighter at night.
func _update_beam() -> void:
	if _beam == null:
		return
	var on := _built("fog_lantern") and ship.current_anchor == null
	_beam.visible = on
	_beam_cone.visible = on
	if on:
		var clock := get_tree().root.get_node_or_null("GameClock")
		var night: bool = clock != null and clock.is_night()
		_beam.light_energy = 9.0 if night else 4.0


# --- Steam boiler -----------------------------------------------------------------

func _build_boiler() -> Node3D:
	var root := Node3D.new()
	root.name = "SteamBoiler"
	add_child(root)
	for i in BOILER_AT.size():
		var b := Node3D.new()
		b.name = "BoilerL" if i == 0 else "BoilerR"
		b.position = BOILER_AT[i]
		root.add_child(b)
		var drum := _mesh(b, "Drum", _cyl(1.15, 1.15, 2.6), BRASS, "brass")
		drum.rotation.x = PI / 2.0
		_mesh(b, "Band", _cyl(1.22, 1.22, 0.3), RED, "metal").rotation.x = PI / 2.0
		var cap := _mesh(b, "Cap", _sphere(1.15), BRASS, "brass")
		cap.position = Vector3(0, 0, -1.3)
		cap.scale = Vector3(1, 1, 0.45)
		var funnel := _mesh(b, "Funnel", _cyl(0.32, 0.42, 2.4), DARK_BRASS, "metal")
		funnel.position = Vector3(0, 1.9, 0.4)
		var rim := _mesh(b, "FunnelRim", _cyl(0.45, 0.45, 0.18), BRASS, "brass")
		rim.position = Vector3(0, 3.1, 0.4)
		var smoke := FxKit.attach(b, "chimney_smoke", Vector3(0, 3.3, 0.4))
		if smoke:
			smoke.name = "Smoke"
	return root


# --- Brass hull plating -----------------------------------------------------------

func _build_plating() -> Node3D:
	var root := Node3D.new()
	root.name = "BrassPlating"
	add_child(root)
	var plate := BoxMesh.new()
	plate.size = Vector3(0.12, 1.15, 5.9)
	var rivet := SphereMesh.new()
	rivet.radius = 0.09
	rivet.height = 0.18
	rivet.radial_segments = 6
	rivet.rings = 3
	var n := 0
	for side in [-1.0, 1.0]:
		for row in PLATE_ROWS:
			for z in PLATE_Z:
				var p := _mesh(root, "Plate%s%d" % ["L" if side < 0 else "R", n], plate,
					BRASS if (n % 3) != 1 else DARK_BRASS, "brass")
				p.position = Vector3(side * float(row[1]), float(row[0]), z)
				p.rotation.z = side * float(row[2])
				for k in [-2.2, 2.2]:
					var r := _mesh(p, "Rivet%d" % (0 if k < 0 else 1), rivet, DARK_BRASS, "metal")
					r.position = Vector3(side * 0.07, 0.38, k)
				n += 1
	var bow := _mesh(root, "BowPlate", _cyl(2.6, 3.2, 0.2), BRASS, "brass")
	bow.position = Vector3(0, 4.2, -21.2)
	bow.rotation.x = PI / 2.0
	return root


# --- Storm sails and bigger gasbag -----------------------------------------------

func _build_storm_rig() -> Node3D:
	var root := Node3D.new()
	root.name = "StormRig"
	add_child(root)
	# A triangular storm sail on each side, from the rail up to the gasbag.
	for side in [-1.0, 1.0]:
		var x: float = side * 9.2
		var sail := MeshInstance3D.new()
		sail.name = "SailL" if side < 0 else "SailR"
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var a := Vector3(x, 11.4, 41.0)
		var b := Vector3(x, 11.4, 31.0)
		var c := Vector3(x * 0.86, 24.5, 31.5)
		st.set_normal(Vector3(side, 0, 0))
		for v in [a, b, c, a, c, b]:
			st.set_uv(Vector2(0.5 + (v.z - 36.0) / 12.0, (v.y - 11.4) / 13.1))
			st.add_vertex(v)
		sail.mesh = st.commit()
		sail.material_override = ArtKit.material(STORM_CANVAS, "canvas")
		root.add_child(sail)
		var boom := _mesh(root, "Spar%s" % ("L" if side < 0 else "R"), _cyl(0.12, 0.12, 10.6), WOOD, "wood")
		boom.position = Vector3(x, 11.3, 36.0)
		boom.rotation.x = PI / 2.0
		var ring := _mesh(root, "Ring%s" % ("L" if side < 0 else "R"), _sphere(0.28), BRASS, "brass")
		ring.position = Vector3(x * 0.86, 24.6, 31.5)
	return root


# --- Nell's scaffolding (while a part is on order) --------------------------------

func _update_site(order: String) -> void:
	if order == _site_for:
		return
	_site_for = order
	if _site:
		_site.queue_free()
		_site = null
	if order == "":
		return
	_site = _build_site(order)


## Where the scaffolding for this part stands (ship space).
static func site_point(id: String) -> Vector3:
	return UpgradesDB.SITES.get(id, Vector3(0, 8, 40))


func _build_site(id: String) -> Node3D:
	var s := Node3D.new()
	s.name = "BuildSite"
	s.set_meta("upgrade", id)
	s.position = site_point(id)
	add_child(s)
	var w := 3.2
	var h := 3.6
	var pole := _cyl(0.08, 0.08, h)
	var i := 0
	for x in [-w / 2.0, w / 2.0]:
		for z in [-w / 2.0, w / 2.0]:
			var p := _mesh(s, "Pole%d" % i, pole, WOOD, "wood")
			p.position = Vector3(x, h / 2.0, z)
			i += 1
	var plank := BoxMesh.new()
	plank.size = Vector3(w + 0.3, 0.12, 0.35)
	for level in 2:
		for zz in [-w / 2.0, w / 2.0]:
			var pl := _mesh(s, "Plank%d" % (level * 2 + (0 if zz < 0 else 1)), plank, WOOD.darkened(0.1), "wood")
			pl.position = Vector3(0, 1.4 + level * 1.7, zz)
	var brace := _mesh(s, "Brace", BoxMesh.new(), WOOD, "wood")
	(brace.mesh as BoxMesh).size = Vector3(0.1, 0.1, w * 1.4)
	brace.position = Vector3(-w / 2.0, h / 2.0, 0)
	brace.rotation.x = 0.85
	var tarp := MeshInstance3D.new()
	tarp.name = "Tarp"
	var tm := BoxMesh.new()
	tm.size = Vector3(w + 0.6, 0.06, w + 0.6)
	tarp.mesh = tm
	tarp.material_override = ArtKit.material(CANVAS, "canvas")
	tarp.position = Vector3(0, h + 0.05, 0)
	tarp.rotation.z = 0.06
	s.add_child(tarp)
	var crate := BoxMesh.new()
	crate.size = Vector3(0.8, 0.6, 0.8)
	for k in 3:
		var c := _mesh(s, "Crate%d" % k, crate, WOOD.lightened(0.1), "wood")
		c.position = Vector3(-0.6 + k * 0.6, 0.3 + (0.6 if k == 1 else 0.0), 0.4 - (k % 2) * 0.7)
		c.rotation.y = 0.3 * k
	var lamp := OmniLight3D.new()
	lamp.name = "WorkLamp"
	lamp.light_color = Color(1.0, 0.78, 0.45)
	lamp.light_energy = 1.4
	lamp.omni_range = 7.0
	lamp.position = Vector3(0, h - 0.4, 0)
	s.add_child(lamp)
	return s


## The morning reveal on every machine: a puff of sawdust and a cheerful clank.
func _reveal(id: String) -> void:
	var at := ship.to_global(site_point(id) + Vector3(0, 1.5, 0))
	FxKit.spawn(get_tree(), "dust", at, {"color": Color(1.0, 0.95, 0.82), "scale": 4.0})
	var audio := get_tree().root.get_node_or_null("Audio")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("ratchet", at)


func _process(delta: float) -> void:
	_update_beam()
	if _site == null:
		return
	var clock := get_tree().root.get_node_or_null("GameClock")
	var night: bool = clock != null and clock.is_night()
	(_site.get_node("WorkLamp") as OmniLight3D).visible = night
	if not night:
		return
	# Nell hammering away at night (heard only nearby).
	_knock_t -= delta
	if _knock_t <= 0.0:
		_knock_t = _rng.randf_range(KNOCK_EVERY.x, KNOCK_EVERY.y)
		var net := get_tree().root.get_node_or_null("Net")
		var me: Node3D = net.local_player() if net and net.has_method("local_player") else null
		if me and me.global_position.distance_to(_site.global_position) < 30.0:
			var audio := get_tree().root.get_node_or_null("Audio")
			if audio and audio.has_method("play_sfx"):
				audio.play_sfx("prop_knock", _site.global_position + Vector3(0, 2, 0), -6.0)


# --- Helpers ------------------------------------------------------------------------

func _mesh(parent: Node, n: String, m: Mesh, color: Color, kind: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = m
	mi.material_override = ArtKit.material(color, kind)
	parent.add_child(mi)
	return mi


func _cyl(top: float, bottom: float, height: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	c.radial_segments = 14
	c.rings = 1
	return c


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 14
	s.rings = 7
	return s


static func _first_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var m := _first_mesh(c)
		if m:
			return m
	return null
