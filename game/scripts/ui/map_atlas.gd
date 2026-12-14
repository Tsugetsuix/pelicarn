class_name MapAtlas
extends Control
## The world map as a small 3D atlas seen from above (map rework after the
## UI overhaul; Romke asked for a "top-down 3D map" in the spirit of an
## endgame atlas). It lives in its own SubViewport with its own 3D world, so
## nothing in the game world is touched or rendered twice.
##
## What it shows: a tinted sea per sea region, every island as a little
## sculpted model in its own theme (cliffs, harbour, woods, marsh, reef,
## badlands, peaks, sky), clouds of fog over seas that are still locked, the
## sea names written on the water, Pelicarn floating where she is, and a
## dotted course to the island under the mouse.
##
## The island pins are ordinary Buttons that the HUD makes (add_pin()); this
## node keeps them under their island every frame. Hovering or clicking an
## island model works too: hover emits island_hovered, a click presses the
## island's pin. Mouse wheel zooms, dragging pans.

signal island_hovered(island_id: String)

const SEA_COLORS := {
	"hearthwater": Color("#5fb3c4"), "greenmantle": Color("#6fbf86"), "sunspill": Color("#f0b866"),
	"frostcrown": Color("#a9c8ee"), "skyreach": Color("#b9a0ee"),
}
const LOCKED_TINT := Color("#6d7378")
## Island looks of the hand-built islands (the others say it in IslandsDB).
const HAND_THEMES := {
	"puffin_isle": "cliffs", "bramble_isle": "woodland", "shell_cay": "reef",
	"redrock": "badlands", "frostbell": "peaks",
}
## Per theme: radius, height, ground/rock/snow colours (rock_at/snow_at are
## fractions of the height), and what grows or stands there.
const THEMES := {
	"cliffs": {"r": 13.0, "h": 3.4, "ground": "#79a456", "rock": "#9a958c", "rock_at": 2.0, "snow_at": 2.0,
		"round": 10, "lighthouse": true},
	"harbour": {"r": 13.0, "h": 2.0, "ground": "#8db45c", "rock": "#9a958c", "rock_at": 2.0, "snow_at": 2.0,
		"round": 8, "houses": 16},
	"woodland": {"r": 14.0, "h": 3.0, "ground": "#557f3e", "rock": "#7f7a6e", "rock_at": 2.0, "snow_at": 2.0,
		"round": 26, "conifer": 30},
	"marsh": {"r": 14.0, "h": 0.8, "ground": "#8c9a52", "rock": "#7f7a6e", "rock_at": 2.0, "snow_at": 2.0,
		"round": 7, "pools": true, "reeds": 30},
	"reef": {"r": 11.0, "h": 1.0, "ground": "#a9c66a", "rock": "#e0cd97", "rock_at": 2.0, "snow_at": 2.0,
		"palms": 12, "coral": 24},
	"badlands": {"r": 13.0, "h": 4.2, "ground": "#cd7442", "rock": "#a24f33", "rock_at": 0.45, "snow_at": 2.0,
		"cacti": 14, "terrace": true},
	"peaks": {"r": 14.0, "h": 9.0, "ground": "#6c8f56", "rock": "#8b877f", "rock_at": 0.32, "snow_at": 0.64,
		"conifer": 26},
	"sky": {"r": 9.0, "h": 2.2, "ground": "#8cc56a", "rock": "#8b8478", "rock_at": 2.0, "snow_at": 2.0,
		"round": 9, "float": 11.0},
}
## World metres -> atlas units.
const SCALE := 0.1
const PIN_GAP := 6.0

## [{id, name, sea, world (Vector2 x/z), open, here, button}]
var islands: Array = []
var ship_point: Variant = null
var hover_id := ""

var _viewport: SubViewport
var _view: SubViewportContainer
var _world: Node3D
var _islands_root: Node3D
var _camera: Camera3D
var _sea_mat: ShaderMaterial
var _env: Environment
var _pins: Control
var _overlay: Control
var _pad_mode := false
var _ship: Node3D
var _route: MultiMeshInstance3D
var _here_ring: MeshInstance3D
var _hover_ring: MeshInstance3D
var _clouds: Node3D
var _nodes := {}  # island id -> {node, top (Vector3), shape}
var _center := Vector3.ZERO
var _fit_distance := 120.0
var _zoom := 1.0
var _zoom_goal := 1.0
var _pan := Vector3.ZERO
var _open_t := 1.0
var _t := 0.0
var _drag_from: Variant = null
var _dragged := false
var _bounds := Rect2()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_view = SubViewportContainer.new()
	_view.stretch = true
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_view)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.positional_shadow_atlas_size = 0
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	_view.add_child(_viewport)
	_world = Node3D.new()
	_world.name = "Atlas"
	_viewport.add_child(_world)
	_build_stage()
	_overlay = AtlasFrame.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)
	_pins = Control.new()
	_pins.name = "Pins"
	_pins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pins.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_pins)
	resized.connect(_fit_camera)


# --- The HUD's side -------------------------------------------------------------------

func clear_pins() -> void:
	for child in _pins.get_children():
		child.free()


func add_pin(b: Control) -> void:
	_pins.add_child(b)


## Islands come from the HUD each time the map opens; the 3D islands are
## built once per island and kept (their fog and colour follow `open`).
func set_data(list: Array, ship_xz: Variant) -> void:
	islands = list
	ship_point = ship_xz
	var first := true
	for i in islands:
		var p: Vector2 = i.world
		if first:
			_bounds = Rect2(p, Vector2.ZERO)
			first = false
		else:
			_bounds = _bounds.expand(p)
		_ensure_island(i)
	_build_sea_tints()
	_build_sea_names()
	_build_fog()
	_build_islets()
	_zoom = 1.0
	_zoom_goal = 1.0
	_pan = Vector3.ZERO
	_open_t = 0.0
	_fit_camera()
	place_pins()


## Island world x/z -> point on this control (where its pin hangs).
func to_chart(world: Vector2) -> Vector2:
	if _camera == null or not _camera.is_inside_tree():
		return size * 0.5
	var p := _atlas_point(world)
	for i in islands:
		if i.world == world and _nodes.has(i.id):
			p = _pin_point(i.id)
	if _camera.is_position_behind(p):
		return size * 0.5
	return _camera.unproject_position(p)


func place_pins() -> void:
	if _camera == null:
		return
	for i in islands:
		var b: Control = i.get("button")
		if b == null or not is_instance_valid(b):
			continue
		b.reset_size()
		var at := to_chart(i.world)
		b.position = (at + Vector2(-b.size.x * 0.5, PIN_GAP)).round()


# --- Stage: light, sea, camera ---------------------------------------------------------

func _build_stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#173c4a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b8cdd6")
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.92
	env.glow_enabled = true
	env.glow_intensity = 0.15
	env.glow_bloom = 0.04
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#2c5868")
	env.fog_depth_begin = 160.0
	env.fog_depth_end = 420.0
	env.fog_density = 1.0
	_env = env
	var we := WorldEnvironment.new()
	we.environment = env
	_world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#fff0d6")
	sun.light_energy = 1.25
	sun.rotation_degrees = Vector3(-38, -40, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 420.0
	sun.shadow_blur = 1.5
	_world.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("#9cc4e6")
	fill.light_energy = 0.25
	fill.rotation_degrees = Vector3(-30, 140, 0)
	_world.add_child(fill)

	var sea := MeshInstance3D.new()
	sea.name = "Sea"
	var plane := PlaneMesh.new()
	plane.size = Vector2(1600, 1600)
	sea.mesh = plane
	_sea_mat = ShaderMaterial.new()
	_sea_mat.shader = _sea_shader()
	sea.material_override = _sea_mat
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(sea)
	# A darker sea floor under the water so the shelves have something to fade into.
	var floor_mi := MeshInstance3D.new()
	var floor_plane := PlaneMesh.new()
	floor_plane.size = Vector2(1600, 1600)
	floor_mi.mesh = floor_plane
	floor_mi.position.y = -3.0
	floor_mi.material_override = _mat(Color("#123542"), 1.0)
	_world.add_child(floor_mi)

	_islands_root = Node3D.new()
	_islands_root.name = "Islands"
	_world.add_child(_islands_root)
	_clouds = Node3D.new()
	_clouds.name = "Fog"
	_world.add_child(_clouds)

	_camera = Camera3D.new()
	_camera.fov = 34.0
	_camera.near = 1.0
	_camera.far = 900.0
	_world.add_child(_camera)
	_camera.current = true

	_ship = _make_ship()
	_world.add_child(_ship)

	_route = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var dot := SphereMesh.new()
	dot.radius = 0.42
	dot.height = 0.84
	dot.radial_segments = 10
	dot.rings = 5
	mm.mesh = dot
	mm.instance_count = 34
	_route.multimesh = mm
	_route.material_override = _mat(HudStyle.SIGNAL.lightened(0.15), 0.6, true)
	_route.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(_route)

	_here_ring = _ring(HudStyle.BRASS_INK.lightened(0.35), 0.45)
	_world.add_child(_here_ring)
	_hover_ring = _ring(HudStyle.SIGNAL.lightened(0.2), 0.35)
	_world.add_child(_hover_ring)


func _sea_shader() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 spots[24];
uniform vec4 spot_cols[24];
uniform int spot_count = 0;
uniform vec3 deep : source_color = vec3(0.07, 0.22, 0.30);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 col = deep;
	for (int i = 0; i < spot_count; i++) {
		float d = distance(wpos.xz, spots[i].xy) / spots[i].z;
		float f = exp(-d * d);
		col = mix(col, spot_cols[i].rgb, f * spot_cols[i].a);
	}
	float w1 = sin(wpos.x * 0.32 + TIME * 0.7 + sin(wpos.z * 0.21) * 2.2);
	float w2 = sin(wpos.z * 0.29 - TIME * 0.55 + sin(wpos.x * 0.16) * 2.4);
	float crest = smoothstep(0.82, 1.0, w1 * w2);
	col += vec3(0.10, 0.12, 0.12) * crest;
	float swell = sin(wpos.x * 0.05 + wpos.z * 0.04 + TIME * 0.25) * 0.5 + 0.5;
	col *= 0.93 + swell * 0.1;
	ALBEDO = col;
	ROUGHNESS = 0.22;
	SPECULAR = 0.55;
	ALPHA = 0.8;
}
"""
	return s


func _build_sea_tints() -> void:
	var spots := PackedVector4Array()
	var cols := PackedVector4Array()
	for i in islands:
		if spots.size() >= 24:
			break
		var c: Color = SEA_COLORS.get(i.sea, Color(0.5, 0.7, 0.8))
		var a := 0.42
		if not i.open:
			c = LOCKED_TINT
			a = 0.45
		var p := _atlas_point(i.world)
		spots.append(Vector4(p.x, p.z, 34.0, 0.0))
		cols.append(Vector4(c.r, c.g, c.b, a))
	_sea_mat.set_shader_parameter("spots", spots)
	_sea_mat.set_shader_parameter("spot_cols", cols)
	_sea_mat.set_shader_parameter("spot_count", spots.size())


func _fit_camera() -> void:
	if _camera == null or islands.is_empty() or size.x < 10 or size.y < 10:
		return
	var b := Rect2(_bounds.position * SCALE, _bounds.size * SCALE).grow(18.0)
	_center = Vector3(b.get_center().x, 0, b.get_center().y + 4.0)
	var aspect := size.x / size.y
	var vfov := deg_to_rad(_camera.fov)
	var hfov := 2.0 * atan(tan(vfov * 0.5) * aspect)
	var need_w := b.size.x * 0.5 / tan(hfov * 0.5)
	var need_h := b.size.y * 0.5 * sin(deg_to_rad(52.0)) / tan(vfov * 0.5)
	_fit_distance = maxf(need_w, need_h) * 1.08
	_env.fog_depth_begin = _fit_distance * 1.25
	_env.fog_depth_end = _fit_distance * 2.6
	_update_camera(0.0)


func _update_camera(_delta: float) -> void:
	var mouse := Vector2.ZERO
	if size.x > 0 and is_visible_in_tree():
		mouse = (get_local_mouse_position() / size - Vector2(0.5, 0.5)).clamp(Vector2(-0.5, -0.5), Vector2(0.5, 0.5))
	var ease_in := 1.0 - pow(1.0 - clampf(_open_t, 0.0, 1.0), 3.0)
	var dist := _fit_distance * _zoom * lerpf(1.18, 1.0, ease_in)
	var pitch := deg_to_rad(52.0 + mouse.y * 2.0)
	var yaw := deg_to_rad(mouse.x * -3.0 + lerpf(-6.0, 0.0, ease_in))
	var look_at_point := _center + _pan
	var offset := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist
	_camera.position = look_at_point + offset
	_camera.look_at(look_at_point, Vector3.UP)


# --- Frame by frame --------------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	_open_t = minf(_open_t + delta / 0.7, 1.0)
	_pad_controls(delta)
	_zoom = lerpf(_zoom, _zoom_goal, minf(delta * 8.0, 1.0))
	_update_camera(delta)
	_clouds.rotation.y = sin(_t * 0.05) * 0.04
	for c in _clouds.get_children():
		var n := c as Node3D
		n.position.y = float(n.get_meta("y", 4.0)) + sin(_t * 0.6 + float(n.get_meta("phase", 0.0))) * 0.25
	_update_ship()
	_update_rings()
	_update_route()
	place_pins()


func _update_ship() -> void:
	if ship_point == null:
		_ship.visible = false
		return
	_ship.visible = true
	var p := _atlas_point(ship_point)
	_ship.position = p + Vector3(0, 9.0 + sin(_t * 1.6) * 0.35, 0)
	var goal_yaw := _ship.rotation.y
	if hover_id != "" and _nodes.has(hover_id):
		var to: Vector3 = _nodes[hover_id].top - _ship.position
		if Vector2(to.x, to.z).length() > 1.0:
			goal_yaw = atan2(-to.z, to.x)
	_ship.rotation.y = lerp_angle(_ship.rotation.y, goal_yaw, 0.08)
	_ship.rotation.z = sin(_t * 1.1) * 0.03


func _update_rings() -> void:
	_here_ring.visible = false
	_hover_ring.visible = false
	for i in islands:
		if not _nodes.has(i.id):
			continue
		var info: Dictionary = _nodes[i.id]
		var node: Node3D = info.node
		var r: float = info.radius
		var hovered: bool = i.id == hover_id and not i.here
		var goal := 1.07 if hovered else 1.0
		node.scale = node.scale.lerp(Vector3.ONE * goal, 0.15)
		if i.here:
			_here_ring.visible = true
			_here_ring.position = Vector3(node.position.x, node.position.y + 0.15, node.position.z)
			_here_ring.scale = Vector3.ONE * (r + 3.0)
			_here_ring.rotation.y = _t * 0.2
		if hovered:
			_hover_ring.visible = true
			_hover_ring.position = Vector3(node.position.x, node.position.y + 0.2, node.position.z)
			_hover_ring.scale = Vector3.ONE * (r + 3.5 + sin(_t * 4.0) * 0.5)


func _update_route() -> void:
	var mm := _route.multimesh
	var show := ship_point != null and hover_id != "" and _nodes.has(hover_id)
	for i in islands:
		if i.id == hover_id and i.here:
			show = false
	if not show:
		mm.visible_instance_count = 0
		return
	var a := _ship.position - Vector3(0, 1.5, 0)
	var info: Dictionary = _nodes[hover_id]
	var b: Vector3 = info.top + Vector3(0, 1.0, 0)
	var length := a.distance_to(b)
	var n := clampi(int(length / 3.2), 4, mm.instance_count)
	var lift := minf(length * 0.18, 14.0)
	var phase := fmod(_t * 0.9, 1.0)
	for k in n:
		var f := (float(k) + phase) / float(n)
		var p := a.lerp(b, f) + Vector3(0, sin(f * PI) * lift, 0)
		var s := 0.75 + 0.35 * sin(f * PI)
		mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3.ONE * s), p))
	mm.visible_instance_count = n


# --- Mouse: hover and click islands, wheel zoom, drag pan ------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_goal = clampf(_zoom_goal * 0.9, 0.55, 1.25)
			accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_goal = clampf(_zoom_goal / 0.9, 0.55, 1.25)
			accept_event()
		elif mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			if mb.pressed:
				_drag_from = mb.position
				_dragged = false
			else:
				if not _dragged and mb.button_index == MOUSE_BUTTON_LEFT:
					var id := _island_at(mb.position)
					_press_island(id)
				_drag_from = null
			accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _drag_from != null:
			var from: Vector2 = _drag_from
			if _dragged or mm.position.distance_to(from) > 6.0:
				_dragged = true
				var k := _fit_distance * _zoom / maxf(size.y, 1.0) * 0.9
				_pan -= Vector3(mm.relative.x, 0, mm.relative.y) * k
				var lim := Vector3(_bounds.size.x * SCALE * 0.5, 0, _bounds.size.y * SCALE * 0.5)
				_pan = _pan.clamp(-lim, lim)
			return
		var id := _island_at(mm.position)
		if id != "" and id != hover_id:
			island_hovered.emit(id)


## Controller: the right stick pans, the triggers zoom; the d-pad moves
## between the island pins (they are focusable buttons).
func _pad_controls(delta: float) -> void:
	if HudStyle.using_gamepad() != _pad_mode:
		_pad_mode = HudStyle.using_gamepad()
		_overlay.queue_redraw()
	if not InputMap.has_action("look_left"):
		return
	var v := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if v.length() > 0.15:
		var k := _fit_distance * _zoom * 0.9 * delta
		_pan += Vector3(v.x, 0, v.y) * k
		var lim := Vector3(_bounds.size.x * SCALE * 0.5, 0, _bounds.size.y * SCALE * 0.5)
		_pan = _pan.clamp(-lim, lim)
	if InputMap.has_action("zoom_in") and InputMap.has_action("zoom_out"):
		var z := Input.get_action_strength("zoom_out") - Input.get_action_strength("zoom_in")
		if absf(z) > 0.1:
			_zoom_goal = clampf(_zoom_goal * pow(1.8, z * delta), 0.55, 1.25)


func _island_at(point: Vector2) -> String:
	var best := ""
	var best_d := 1e9
	for i in islands:
		if not _nodes.has(i.id):
			continue
		var info: Dictionary = _nodes[i.id]
		var node: Node3D = info.node
		if _camera.is_position_behind(node.position):
			continue
		var c := _camera.unproject_position(node.position + Vector3(0, float(info.height) * 0.4, 0))
		var edge := _camera.unproject_position(node.position + Vector3(float(info.radius), 0, 0))
		var reach := maxf(c.distance_to(edge) * 1.05, 26.0)
		var d := c.distance_to(point)
		if d < reach and d < best_d:
			best = i.id
			best_d = d
	return best


func _press_island(id: String) -> void:
	for i in islands:
		if i.id == id:
			var b: Variant = i.get("button")
			if b is BaseButton and is_instance_valid(b) and not (b as BaseButton).disabled:
				(b as BaseButton).pressed.emit()
			return


# --- Islands ---------------------------------------------------------------------------

func _theme_of(id: String) -> String:
	if IslandsDB.ISLANDS.has(id):
		return str(IslandsDB.ISLANDS[id].get("theme", "cliffs"))
	return str(HAND_THEMES.get(id, "cliffs"))


## The anchor sits 80 m towards +z of an island's middle.
func _atlas_point(world: Vector2) -> Vector3:
	return Vector3(world.x, 0, world.y - 80.0) * SCALE


func _pin_point(id: String) -> Vector3:
	var info: Dictionary = _nodes[id]
	var node: Node3D = info.node
	return node.position + Vector3(0, 0, float(info.radius) * 0.95)


func _ensure_island(i: Dictionary) -> void:
	var id := str(i.id)
	var open: bool = i.open
	if _nodes.has(id):
		var info: Dictionary = _nodes[id]
		if bool(info.open) == open:
			return
		(info.node as Node3D).queue_free()
		_nodes.erase(id)
	var theme := _theme_of(id)
	var spec: Dictionary = THEMES.get(theme, THEMES.cliffs)
	var shape := IslandShape.new(id, theme, spec)
	var node := Node3D.new()
	node.name = "Isle_" + id
	node.position = _atlas_point(i.world) + Vector3(0, float(spec.get("float", 0.0)), 0)
	_islands_root.add_child(node)
	var land := MeshInstance3D.new()
	land.name = "Land"
	land.mesh = shape.build_mesh(open)
	land.material_override = _vertex_mat()
	node.add_child(land)
	if spec.has("float"):
		_add_underside(node, shape, open)
	_dress(node, shape, spec, open)
	_nodes[id] = {"node": node, "radius": shape.radius, "height": shape.height,
		"top": node.position + Vector3(0, shape.height_at(0, 0) + 1.0, 0), "open": open}


func _add_underside(node: Node3D, shape: IslandShape, open: bool) -> void:
	var under := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = shape.radius * 0.98
	cone.bottom_radius = 0.6
	cone.height = 8.0
	cone.radial_segments = 20
	cone.rings = 3
	under.mesh = cone
	under.position.y = -4.05
	under.material_override = _mat(_fade(Color("#7d6f5c"), open), 0.95)
	node.add_child(under)
	for k in 5:
		var puff := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 2.4
		sm.height = 3.0
		puff.mesh = sm
		var a := TAU * k / 5.0
		puff.position = Vector3(cos(a) * shape.radius * 0.8, -6.5, sin(a) * shape.radius * 0.8)
		puff.material_override = _mat(Color(1, 1, 1, 0.75), 1.0, false, true)
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(puff)


## Trees, houses, reeds, palms, cacti, coral, a lighthouse and a small jetty.
func _dress(node: Node3D, shape: IslandShape, spec: Dictionary, open: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(shape.id) + 11
	var high_limit := shape.height * float(spec.get("snow_at", 2.0)) * 0.92
	var round_pts: Array = []
	var conifer_pts: Array = []
	var palm_pts: Array = []
	var cactus_pts: Array = []
	var reed_pts: Array = []
	var coral_pts: Array = []
	var house_pts: Array = []
	var want := int(spec.get("round", 0)) + int(spec.get("conifer", 0)) + int(spec.get("palms", 0)) + int(spec.get("cacti", 0))
	var tries := 0
	while round_pts.size() + conifer_pts.size() + palm_pts.size() + cactus_pts.size() < want and tries < want * 12:
		tries += 1
		var a := rng.randf() * TAU
		var rr := sqrt(rng.randf()) * shape.radius * 0.85
		var x := cos(a) * rr
		var z := sin(a) * rr
		var h := shape.height_at(x, z)
		if h < 0.3 or h > high_limit:
			continue
		var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.75, 1.3)), Vector3(x, h, z))
		if palm_pts.size() < int(spec.get("palms", 0)):
			palm_pts.append(t)
		elif cactus_pts.size() < int(spec.get("cacti", 0)):
			cactus_pts.append(t)
		elif conifer_pts.size() < int(spec.get("conifer", 0)) and (round_pts.size() >= int(spec.get("round", 0)) or rng.randf() < 0.55):
			conifer_pts.append(t)
		elif round_pts.size() < int(spec.get("round", 0)):
			round_pts.append(t)
	for k in int(spec.get("reeds", 0)):
		var a2 := rng.randf() * TAU
		var rr2 := rng.randf_range(0.5, 0.98) * shape.radius
		var p := Vector3(cos(a2) * rr2, 0, sin(a2) * rr2)
		p.y = shape.height_at(p.x, p.z)
		if p.y > -0.2:
			reed_pts.append(Transform3D(Basis().scaled(Vector3(1, rng.randf_range(0.7, 1.4), 1)), p))
	for k in int(spec.get("coral", 0)):
		var a3 := rng.randf() * TAU
		var rr3 := rng.randf_range(1.03, 1.25) * shape.radius
		var p3 := Vector3(cos(a3) * rr3, 0, sin(a3) * rr3)
		p3.y = shape.height_at(p3.x, p3.z) + 0.1
		coral_pts.append(Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.6, 1.3)), p3))
	for k in int(spec.get("houses", 0)):
		for _try in 8:
			var a4 := PI * 0.5 + rng.randf_range(-1.1, 1.1)
			var rr4 := rng.randf_range(0.35, 0.82) * shape.radius
			var p4 := Vector3(cos(a4) * rr4, 0, sin(a4) * rr4)
			p4.y = shape.height_at(p4.x, p4.z)
			if p4.y > 0.25:
				house_pts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.2)), p4))
				break

	var leaf := _fade(Color(spec.get("ground", "#6a9a4a")).darkened(0.28), open)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.62
	cone.height = 1.9
	cone.radial_segments = 7
	cone.rings = 1
	_scatter(node, cone, _fade(Color("#2f5e3a"), open), conifer_pts, Vector3(0, 0.95, 0))
	var ball := SphereMesh.new()
	ball.radius = 0.72
	ball.height = 1.3
	ball.radial_segments = 8
	ball.rings = 4
	_scatter(node, ball, leaf.lightened(0.08), round_pts, Vector3(0, 0.75, 0))
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.08
	trunk.bottom_radius = 0.12
	trunk.height = 1.6
	trunk.radial_segments = 5
	trunk.rings = 1
	_scatter(node, trunk, _fade(Color("#8a6a45"), open), palm_pts, Vector3(0, 0.8, 0))
	var frond := SphereMesh.new()
	frond.radius = 0.75
	frond.height = 0.45
	frond.radial_segments = 7
	frond.rings = 3
	_scatter(node, frond, _fade(Color("#4f9a45"), open), palm_pts, Vector3(0, 1.65, 0))
	var cactus := CapsuleMesh.new()
	cactus.radius = 0.16
	cactus.height = 1.1
	cactus.radial_segments = 6
	cactus.rings = 2
	_scatter(node, cactus, _fade(Color("#5f8a48"), open), cactus_pts, Vector3(0, 0.5, 0))
	var reed := CylinderMesh.new()
	reed.top_radius = 0.02
	reed.bottom_radius = 0.06
	reed.height = 0.9
	reed.radial_segments = 4
	reed.rings = 1
	_scatter(node, reed, _fade(Color("#b4a35a"), open), reed_pts, Vector3(0, 0.4, 0))
	var coral := SphereMesh.new()
	coral.radius = 0.4
	coral.height = 0.5
	coral.radial_segments = 6
	coral.rings = 3
	_scatter(node, coral, _fade(Color("#f08a7a"), open), coral_pts, Vector3.ZERO)
	var wall := BoxMesh.new()
	wall.size = Vector3(0.9, 0.6, 0.7)
	_scatter(node, wall, _fade(Color("#efe2c4"), open), house_pts, Vector3(0, 0.3, 0))
	var roof := PrismMesh.new()
	roof.size = Vector3(1.05, 0.5, 0.8)
	_scatter(node, roof, _fade(Color("#b8533c"), open), house_pts, Vector3(0, 0.85, 0))

	if spec.get("lighthouse", false):
		var best := Vector3.ZERO
		for k in 24:
			var a5 := TAU * k / 24.0
			var p5 := Vector3(cos(a5), 0, sin(a5)) * shape.radius * 0.8
			p5.y = shape.height_at(p5.x, p5.z)
			if p5.y > best.y:
				best = p5
		var tower := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.32
		cyl.bottom_radius = 0.45
		cyl.height = 2.4
		cyl.radial_segments = 10
		tower.mesh = cyl
		tower.position = best + Vector3(0, 1.2, 0)
		tower.material_override = _mat(_fade(Color("#f2efe6"), open), 0.7)
		node.add_child(tower)
		var cap := MeshInstance3D.new()
		var cap_mesh := CylinderMesh.new()
		cap_mesh.top_radius = 0.0
		cap_mesh.bottom_radius = 0.42
		cap_mesh.height = 0.5
		cap_mesh.radial_segments = 10
		cap.mesh = cap_mesh
		cap.position = best + Vector3(0, 2.65, 0)
		cap.material_override = _mat(_fade(Color("#c8553d"), open), 0.6)
		node.add_child(cap)
		var lamp := MeshInstance3D.new()
		var lamp_mesh := SphereMesh.new()
		lamp_mesh.radius = 0.22
		lamp_mesh.height = 0.44
		lamp.mesh = lamp_mesh
		lamp.position = best + Vector3(0, 2.35, 0)
		lamp.material_override = _mat(Color("#ffe39a"), 0.5, true)
		node.add_child(lamp)

	# A little jetty where Pelicarn ties up (towards +z, like the real anchor).
	if not spec.has("float"):
		var jetty := MeshInstance3D.new()
		var plank := BoxMesh.new()
		plank.size = Vector3(0.8, 0.18, 3.4)
		jetty.mesh = plank
		var edge := shape.coast_radius(PI * 0.5)
		jetty.position = Vector3(0, 0.12, edge + 1.0)
		jetty.material_override = _mat(_fade(Color("#8a6440"), open), 0.9)
		node.add_child(jetty)


func _scatter(node: Node3D, mesh: Mesh, color: Color, points: Array, lift: Vector3) -> void:
	if points.is_empty():
		return
	var mmi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = points.size()
	for k in points.size():
		var t: Transform3D = points[k]
		mm.set_instance_transform(k, Transform3D(t.basis, t.origin + t.basis * lift))
	mmi.multimesh = mm
	mmi.material_override = _mat(color, 0.9)
	node.add_child(mmi)


## Small rocks and islets scattered over the open sea, so the water between
## islands isn't empty.
func _build_islets() -> void:
	var old := _world.get_node_or_null("Islets")
	if old:
		return
	var root := Node3D.new()
	root.name = "Islets"
	_world.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var b := Rect2(_bounds.position * SCALE, _bounds.size * SCALE).grow(40.0)
	var rock := SphereMesh.new()
	rock.radius = 1.0
	rock.height = 1.2
	rock.radial_segments = 7
	rock.rings = 3
	var pts: Array = []
	for k in 160:
		if pts.size() >= 46:
			break
		var p := Vector3(rng.randf_range(b.position.x, b.end.x), 0, rng.randf_range(b.position.y, b.end.y))
		var clear := true
		for id in _nodes:
			var n: Node3D = _nodes[id].node
			if Vector2(p.x - n.position.x, p.z - n.position.z).length() < float(_nodes[id].radius) + 9.0:
				clear = false
				break
		if clear:
			var s := rng.randf_range(0.4, 1.4)
			pts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * rng.randf_range(1.0, 1.8), s * 0.7, s)), p + Vector3(0, 0.05, 0)))
	_scatter(root, rock, Color("#86817a"), pts, Vector3.ZERO)


## Fog of war: cloud banks over every island whose sea is still locked.
func _build_fog() -> void:
	for c in _clouds.get_children():
		c.free()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var puff_mesh := SphereMesh.new()
	puff_mesh.radius = 1.0
	puff_mesh.height = 1.4
	puff_mesh.radial_segments = 12
	puff_mesh.rings = 6
	var mat_a := _mat(Color(0.95, 0.96, 0.98, 0.8), 1.0, false, true)
	var mat_b := _mat(Color(0.82, 0.85, 0.9, 0.74), 1.0, false, true)
	for i in islands:
		if i.open or not _nodes.has(i.id):
			continue
		var info: Dictionary = _nodes[i.id]
		var node: Node3D = info.node
		var r: float = info.radius
		for k in 16:
			var puff := MeshInstance3D.new()
			puff.mesh = puff_mesh
			var a := rng.randf() * TAU
			var rr := sqrt(rng.randf()) * (r + 3.0)
			var s := rng.randf_range(3.2, 6.0)
			var y := node.position.y + float(info.height) * 0.6 + rng.randf_range(2.5, 6.0)
			puff.position = node.position + Vector3(cos(a) * rr, 0, sin(a) * rr)
			puff.position.y = y
			puff.scale = Vector3(s * 1.3, s * 0.6, s)
			puff.material_override = mat_a if k % 3 != 0 else mat_b
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			puff.set_meta("y", y)
			puff.set_meta("phase", rng.randf() * TAU)
			_clouds.add_child(puff)


## Sea names written large on the water, above their islands.
func _build_sea_names() -> void:
	var old := _world.get_node_or_null("SeaNames")
	if old:
		old.free()
	var root := Node3D.new()
	root.name = "SeaNames"
	_world.add_child(root)
	var seas := {}
	for i in islands:
		if not seas.has(i.sea):
			seas[i.sea] = []
		seas[i.sea].append(_atlas_point(i.world))
	for sea_id in seas:
		var pts: Array = seas[sea_id]
		var mid := Vector3.ZERO
		var north := 1e9
		for p in pts:
			mid += p
			north = minf(north, (p as Vector3).z)
		mid /= pts.size()
		var sea: Dictionary = UpgradesDB.SEAS.get(sea_id, {})
		var open := Progress.can_enter_sea(sea_id)
		var label := Label3D.new()
		label.text = str(sea.get("name", sea_id)).to_upper()
		if not open and str(sea.get("barrier", "")) != "":
			label.text += "\nbeyond " + str(sea.get("barrier"))
		label.font = HudStyle.heading_font()
		label.font_size = 96
		label.pixel_size = 0.05
		label.outline_size = 0
		label.line_spacing = -18
		label.modulate = Color(1, 0.97, 0.88, 0.8) if open else Color(1, 0.84, 0.78, 0.7)
		label.shaded = false
		label.double_sided = false
		label.no_depth_test = false
		label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		label.rotation_degrees = Vector3(-90, 0, 0)
		label.position = Vector3(mid.x, 0.25, north - 19.0)
		root.add_child(label)


# --- Pelicarn -------------------------------------------------------------------------

func _make_ship() -> Node3D:
	var ship := Node3D.new()
	ship.name = "Pelicarn"
	var balloon := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 1.15
	cap.height = 5.0
	cap.radial_segments = 16
	cap.rings = 6
	balloon.mesh = cap
	balloon.rotation_degrees = Vector3(0, 0, 90)
	balloon.material_override = _mat(Color("#f1e8d6"), 0.7)
	ship.add_child(balloon)
	var band := MeshInstance3D.new()
	var band_mesh := CylinderMesh.new()
	band_mesh.top_radius = 1.19
	band_mesh.bottom_radius = 1.19
	band_mesh.height = 0.35
	band.mesh = band_mesh
	band.rotation_degrees = Vector3(0, 0, 90)
	band.material_override = _mat(HudStyle.SIGNAL, 0.6)
	ship.add_child(band)
	var beak := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.9, 2.0, 0.55)
	beak.mesh = prism
	beak.rotation_degrees = Vector3(0, 0, -90)
	beak.position = Vector3(3.1, -0.35, 0)
	beak.material_override = _mat(Color("#eaa23a"), 0.6)
	ship.add_child(beak)
	var hull := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2.6, 0.55, 0.9)
	hull.mesh = box
	hull.position = Vector3(0.1, -1.7, 0)
	hull.material_override = _mat(Color("#7a4f30"), 0.85)
	ship.add_child(hull)
	for side in [-1.0, 1.0]:
		var fin := MeshInstance3D.new()
		var fin_box := BoxMesh.new()
		fin_box.size = Vector3(1.0, 0.08, 0.9)
		fin.mesh = fin_box
		fin.position = Vector3(-2.3, 0.2, 0.75 * side)
		fin.material_override = _mat(Color("#c79a4a"), 0.6)
		ship.add_child(fin)
	ship.scale = Vector3.ONE * 1.6
	return ship


# --- Small helpers ---------------------------------------------------------------------

func _ring(color: Color, thickness: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.0 - thickness * 0.08
	torus.outer_radius = 1.0
	torus.rings = 48
	torus.ring_segments = 6
	mi.mesh = torus
	mi.material_override = _mat(color, 0.5, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	return mi


func _mat(color: Color, roughness := 0.9, unshaded := false, transparent := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if transparent or color.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _vertex_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.92
	return m


static func _fade(c: Color, open: bool) -> Color:
	if open:
		return c
	var grey := c.get_luminance()
	return Color(grey, grey, grey).lerp(c, 0.3).darkened(0.1)


# --- One island's shape ----------------------------------------------------------------

## The height of one atlas island, from its theme and a noise seeded by its id,
## so each island always looks the same.
class IslandShape:
	extends RefCounted
	var id := ""
	var theme := ""
	var radius := 12.0
	var height := 3.0
	var spec := {}
	var floating := false
	var _noise := FastNoiseLite.new()

	func _init(island_id: String, island_theme: String, island_spec: Dictionary) -> void:
		id = island_id
		theme = island_theme
		spec = island_spec
		radius = float(spec.get("r", 12.0))
		height = float(spec.get("h", 3.0)) * 1.3
		floating = spec.has("float")
		_noise.seed = hash(id)
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.frequency = 0.32
		_noise.fractal_octaves = 3

	func coast_radius(angle: float) -> float:
		return radius * (1.0 + 0.24 * _noise.get_noise_2d(cos(angle) * 4.0, sin(angle) * 4.0))

	func height_at(x: float, z: float) -> float:
		var r := Vector2(x, z).length()
		var rn := r / coast_radius(atan2(z, x))
		var bump := _noise.get_noise_2d(x * 0.9 + 100.0, z * 0.9 + 100.0)
		if rn >= 1.0:
			if floating:
				return 0.0
			return -0.25 - minf((rn - 1.0) * 7.0, 2.6)
		var land := 0.0
		match theme:
			"cliffs":
				land = smoothstep(1.0, 0.88, rn) * height * (0.72 + 0.28 * (1.0 - rn) + 0.25 * bump)
				return maxf(land, 0.08)
			"peaks":
				land = pow(1.0 - rn, 1.25) * height * (0.8 + 0.45 * bump)
			"badlands":
				var base := (1.0 - rn * rn) * height * (0.55 + 0.7 * bump)
				var step := height / 4.0
				land = floor(maxf(base, 0.0) / step) * step + fmod(maxf(base, 0.0), step) * 0.25
			"marsh", "reef":
				land = (1.0 - rn * rn) * height * (0.6 + 0.6 * bump)
			_:
				land = pow(maxf(1.0 - rn * rn, 0.0), 1.2) * height * (0.7 + 0.5 * bump)
		land = maxf(land, 0.06)
		if floating:
			return land
		return lerpf(-0.25, land, smoothstep(1.0, 0.9, rn))

	func color_at(x: float, z: float, h: float, open: bool) -> Color:
		var r := Vector2(x, z).length()
		var rn := r / coast_radius(atan2(z, x))
		var ground := Color(str(spec.get("ground", "#7aa055"))).darkened(0.12)
		var rock := Color(str(spec.get("rock", "#8a8680")))
		var vary := _noise.get_noise_2d(x * 2.3 - 50.0, z * 2.3 + 30.0)
		var c: Color
		if h < 0.0:
			c = Color("#e2cf9c").lerp(Color("#2b6a76"), clampf(-h / 2.4, 0.0, 1.0))
		elif theme == "cliffs" and rn > 0.86 and rn < 1.0:
			c = rock.darkened(0.05)
		elif h < 0.32 and rn > 0.72 and not floating:
			c = Color("#e8d6a2")
		else:
			c = ground.lightened(vary * 0.12) if vary > 0 else ground.darkened(-vary * 0.15)
			if theme == "marsh" and vary < -0.28:
				c = Color("#3f6f6a")
			if theme == "reef" and rn > 0.78:
				c = Color("#e2cf96")
			var rock_at := float(spec.get("rock_at", 2.0)) * height
			var snow_at := float(spec.get("snow_at", 2.0)) * height
			if h > rock_at:
				c = c.lerp(rock.lightened(vary * 0.1), smoothstep(rock_at, rock_at + height * 0.08, h))
			if h > snow_at:
				c = c.lerp(Color("#f3f6f8"), smoothstep(snow_at, snow_at + height * 0.06, h))
			if theme == "badlands":
				var band := fmod(h, height / 4.0) / (height / 4.0)
				c = c.lerp(rock, smoothstep(0.55, 0.95, band) * 0.6)
		return MapAtlas._fade(c, open)

	func build_mesh(open: bool) -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var segs := 72
		var rings := 34
		var max_rn := 1.0 if floating else 1.45
		var grid: Array = []
		for ri in rings + 1:
			var row: Array = []
			var f := float(ri) / rings
			for si in segs:
				var a := TAU * si / segs
				var edge := coast_radius(a)
				var rr := f * max_rn * edge
				var x := cos(a) * rr
				var z := sin(a) * rr
				row.append(Vector3(x, height_at(x, z), z))
			grid.append(row)
		var centre := Vector3(0, height_at(0, 0), 0)
		for si in segs:
			var p1: Vector3 = grid[1][si]
			var p2: Vector3 = grid[1][(si + 1) % segs]
			_tri(st, centre, p2, p1, open)
		for ri in range(1, rings):
			for si in segs:
				var a0: Vector3 = grid[ri][si]
				var a1: Vector3 = grid[ri][(si + 1) % segs]
				var b0: Vector3 = grid[ri + 1][si]
				var b1: Vector3 = grid[ri + 1][(si + 1) % segs]
				_tri(st, a0, a1, b0, open)
				_tri(st, a1, b1, b0, open)
		st.generate_normals()
		return st.commit()

	func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, open: bool) -> void:
		# Wound so the faces look up (Godot's front faces are clockwise).
		for p in [a, c, b]:
			var v: Vector3 = p
			st.set_color(color_at(v.x, v.z, v.y, open))
			st.add_vertex(v)


# --- Frame drawn over the 3D view ------------------------------------------------------

## Vignette, an ink border and a compass rose, drawn over the 3D view.
class AtlasFrame:
	extends Control

	func _ready() -> void:
		resized.connect(queue_redraw)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		# Soft dark edges (a few stacked borders read as a vignette).
		for k in 14:
			var w := 4.0 + k * 5.0
			draw_rect(r.grow(-w * 0.5 + 2.0), Color(0.05, 0.1, 0.12, 0.05), false, 5.0)
		draw_rect(r, HudStyle.INK, false, 3.0)
		draw_rect(r.grow(-6.0), Color(HudStyle.BRASS_INK, 0.7), false, 1.5)
		var cr := Vector2(size.x - 58, size.y - 58)
		draw_circle(cr, 30, Color(HudStyle.PAPER, 0.85))
		draw_arc(cr, 30, 0, TAU, 36, HudStyle.INK, 2.0, true)
		draw_arc(cr, 24, 0, TAU, 36, Color(HudStyle.BRASS_INK, 0.8), 1.0, true)
		draw_colored_polygon(PackedVector2Array([cr + Vector2(0, -26), cr + Vector2(6, 0), cr + Vector2(-6, 0)]), HudStyle.SIGNAL)
		draw_colored_polygon(PackedVector2Array([cr + Vector2(0, 26), cr + Vector2(6, 0), cr + Vector2(-6, 0)]), Color(HudStyle.INK, 0.55))
		draw_colored_polygon(PackedVector2Array([cr + Vector2(26, 0), cr + Vector2(0, 4), cr + Vector2(0, -4)]), Color(HudStyle.INK, 0.35))
		draw_colored_polygon(PackedVector2Array([cr + Vector2(-26, 0), cr + Vector2(0, 4), cr + Vector2(0, -4)]), Color(HudStyle.INK, 0.35))
		var font := HudStyle.heading_font()
		draw_string(font, cr + Vector2(-6, -34), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#f3e7cc"))
		var how := "Wheel to zoom, drag to look around"
		if HudStyle.using_gamepad():
			how = HudStyle.keys_plain("{zoom_out} / {zoom_in} zoom, right stick to look around, d-pad picks an island")
		draw_string(font, Vector2(18, size.y - 16), how, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.96, 0.86, 0.75))
