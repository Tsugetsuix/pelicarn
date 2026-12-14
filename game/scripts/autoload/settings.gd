extends Node
## Player settings (autoload "Settings"): audio volumes, graphics, controls
## and key bindings. Saved to user://settings.cfg, separate from save slots.
##
## It also sets up controller (gamepad) bindings and the extra input actions
## (look_*, pause) in code, so project.godot's input map stays as the editor
## wrote it.

signal changed

const PATH := "user://settings.cfg"

## Actions players can rebind in the settings menu, with the label shown there.
const REBINDABLE := [
	["move_forward", "Move forward"],
	["move_back", "Move back"],
	["move_left", "Move left"],
	["move_right", "Move right"],
	["jump", "Jump"],
	["sprint", "Sprint"],
	["interact", "Use / talk / pick up"],
	["crouch", "Crouch (sneak up on creatures)"],
	["toss", "Toss a treat"],
	["lantern", "Lantern on / off"],
	["open_archive", "Archive"],
	["toggle_camera", "First / third person"],
	["time_skip", "Wait one hour"],
	["helm_map", "Map and autopilot (at the helm)"],
	["chat", "Chat (co-op)"],
	["emote", "Emote wheel (hold)"],
]

## Audio bus names; the volume sliders change these.
const BUSES := ["Master", "Music", "SFX", "Ambient", "UI"]

var volumes := {"Master": 0.8, "Music": 0.6, "SFX": 0.8, "Ambient": 0.7, "UI": 0.7}
var fullscreen := false
var vsync := true
## 3D resolution scale (0.5 .. 1.0): lower is faster on weak machines.
var render_scale := 1.0
## 0 = low, 1 = medium, 2 = high.
var quality := 2
var ui_scale := 1.0
## Art style: 0 = grounded (soft natural light, default), 1 = classic toon (outlines).
var art_style := 0
## Grass near the camera: 0 = off, 1 = short range, 2 = full.
var grass := 2
## Material detail drawn on surfaces (wood grain, stone, canvas): 0 .. 1.5.
var surface_detail := 1.0
var mouse_sensitivity := 0.003
var stick_sensitivity := 2.5
var invert_y := false
var camera_fov := 70.0
var show_hints := true
## Hide the "Goal:" line at the top of the screen (for players who know the ropes).
var hide_goal := false
## Co-op profile: the name others see, the look (part -> palette index, see
## Social.LOOK_PARTS), and the last address joined.
var player_name := ""
var look := {}
var last_address := "127.0.0.1"
var last_port := 24565
## action -> Array of keyboard/mouse events saved as dictionaries.
var bindings := {}

var _defaults := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_add_extra_actions()
	_add_gamepad_bindings()
	for pair in REBINDABLE:
		_defaults[pair[0]] = _keyboard_events(pair[0])
	load_settings()
	apply()
	# A world loading builds its own LookProfile / LookGrass from the art defaults:
	# put the player's choices back on top once they are in.
	get_tree().node_added.connect(func(n: Node) -> void:
		if n.name == "LookGrass" or n.name == "LookProfile":
			_apply_look.call_deferred())


# --- Input setup -------------------------------------------------------------

func _ensure_action(action: String, deadzone := 0.2) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, deadzone)


func _key(physical: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = physical
	return e


func _pad_button(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.device = -1
	return e


func _pad_axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	e.device = -1
	return e


func _add(action: String, event: InputEvent) -> void:
	_ensure_action(action)
	for existing in InputMap.action_get_events(action):
		if existing.is_match(event, true):
			return
	InputMap.action_add_event(action, event)


func _add_extra_actions() -> void:
	_add("pause", _key(KEY_ESCAPE))
	_add("pause", _pad_button(JOY_BUTTON_START))
	# Co-op: type a chat line, hold for the emote wheel.
	_add("chat", _key(KEY_ENTER))
	_add("chat", _key(KEY_KP_ENTER))
	_add("emote", _key(KEY_G))
	_add("emote", _pad_button(JOY_BUTTON_LEFT_SHOULDER))
	# The hand lantern (scripts/player/lantern.gd).
	_add("lantern", _key(KEY_L))
	_add("lantern", _pad_button(JOY_BUTTON_DPAD_DOWN))
	_add("look_left", _pad_axis(JOY_AXIS_RIGHT_X, -1.0))
	_add("look_right", _pad_axis(JOY_AXIS_RIGHT_X, 1.0))
	_add("look_up", _pad_axis(JOY_AXIS_RIGHT_Y, -1.0))
	_add("look_down", _pad_axis(JOY_AXIS_RIGHT_Y, 1.0))
	# Arrow keys also walk, for players who prefer them.
	_add("move_forward", _key(KEY_UP))
	_add("move_back", _key(KEY_DOWN))
	_add("move_left", _key(KEY_LEFT))
	_add("move_right", _key(KEY_RIGHT))


## Xbox-style layout; PlayStation and Switch pads map onto the same buttons.
func _add_gamepad_bindings() -> void:
	_add("move_forward", _pad_axis(JOY_AXIS_LEFT_Y, -1.0))
	_add("move_back", _pad_axis(JOY_AXIS_LEFT_Y, 1.0))
	_add("move_left", _pad_axis(JOY_AXIS_LEFT_X, -1.0))
	_add("move_right", _pad_axis(JOY_AXIS_LEFT_X, 1.0))
	_add("jump", _pad_button(JOY_BUTTON_A))
	_add("interact", _pad_button(JOY_BUTTON_X))
	_add("sprint", _pad_axis(JOY_AXIS_TRIGGER_LEFT, 1.0))
	_add("sprint", _pad_button(JOY_BUTTON_LEFT_STICK))
	_add("toggle_camera", _pad_button(JOY_BUTTON_RIGHT_STICK))
	_add("open_archive", _pad_button(JOY_BUTTON_BACK))
	_add("time_skip", _pad_button(JOY_BUTTON_Y))
	_add("helm_map", _pad_button(JOY_BUTTON_DPAD_UP))
	# Menus: A accepts, B goes back (Godot's ui_* actions already have the d-pad).
	_add("ui_accept", _pad_button(JOY_BUTTON_A))
	_add("ui_cancel", _pad_button(JOY_BUTTON_B))
	_add("ui_up", _pad_axis(JOY_AXIS_LEFT_Y, -1.0))
	_add("ui_down", _pad_axis(JOY_AXIS_LEFT_Y, 1.0))
	_add("ui_left", _pad_axis(JOY_AXIS_LEFT_X, -1.0))
	_add("ui_right", _pad_axis(JOY_AXIS_LEFT_X, 1.0))


func _keyboard_events(action: String) -> Array:
	var out := []
	if not InputMap.has_action(action):
		return out
	for e in InputMap.action_get_events(action):
		if e is InputEventKey or e is InputEventMouseButton:
			out.append(e)
	return out


## Replaces the main keyboard/mouse binding of an action (the first one).
func rebind(action: String, event: InputEvent) -> void:
	var keys := _keyboard_events(action)
	if not keys.is_empty():
		InputMap.action_erase_event(action, keys[0])
	InputMap.action_add_event(action, event)
	# Keep the new binding first so the menus show it.
	var all := InputMap.action_get_events(action)
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, event)
	for e in all:
		if e != event:
			InputMap.action_add_event(action, e)
	bindings[action] = _keyboard_events(action).map(_event_to_dict)
	save_settings()
	changed.emit()


func reset_bindings() -> void:
	for action in _defaults:
		for e in _keyboard_events(action):
			InputMap.action_erase_event(action, e)
		for e in _defaults[action]:
			InputMap.action_add_event(action, e)
	bindings = {}
	save_settings()
	changed.emit()


## Short text for an action's key, e.g. "E" or "Space"; with a controller in
## use, the pad button instead.
func key_name(action: String) -> String:
	if using_gamepad:
		for e in InputMap.action_get_events(action) if InputMap.has_action(action) else []:
			if e is InputEventJoypadButton:
				return _pad_name(e.button_index)
	var keys := _keyboard_events(action)
	if keys.is_empty():
		return "?"
	return event_name(keys[0])


func event_name(e: InputEvent) -> String:
	if e is InputEventKey:
		var code: int = e.physical_keycode if e.physical_keycode != 0 else e.keycode
		# Show the key as printed on this keyboard layout (not available headless).
		if e.physical_keycode != 0 and DisplayServer.get_name() != "headless":
			code = DisplayServer.keyboard_get_keycode_from_physical(e.physical_keycode)
		return OS.get_keycode_string(code)
	if e is InputEventMouseButton:
		return {MOUSE_BUTTON_LEFT: "Left click", MOUSE_BUTTON_RIGHT: "Right click",
			MOUSE_BUTTON_MIDDLE: "Middle click"}.get(e.button_index, "Mouse %d" % e.button_index)
	if e is InputEventJoypadButton:
		return _pad_name(e.button_index)
	return "?"


func _pad_name(b: int) -> String:
	return {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
		JOY_BUTTON_BACK: "View", JOY_BUTTON_START: "Menu", JOY_BUTTON_LEFT_STICK: "L-stick",
		JOY_BUTTON_RIGHT_STICK: "R-stick", JOY_BUTTON_LEFT_SHOULDER: "LB",
		JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down",
		JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right"}.get(b, "Pad %d" % b)


## True after the last input came from a controller; prompts follow it.
var using_gamepad := false


func _input(event: InputEvent) -> void:
	var pad: bool = event is InputEventJoypadButton \
		or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4)
	var kb: bool = event is InputEventKey or event is InputEventMouseButton \
		or (event is InputEventMouseMotion and event.relative.length() > 3.0)
	if pad and not using_gamepad:
		using_gamepad = true
		changed.emit()
	elif kb and using_gamepad:
		using_gamepad = false
		changed.emit()


func _event_to_dict(e: InputEvent) -> Dictionary:
	if e is InputEventKey:
		return {"type": "key", "code": e.physical_keycode if e.physical_keycode != 0 else e.keycode,
			"physical": e.physical_keycode != 0}
	if e is InputEventMouseButton:
		return {"type": "mouse", "button": e.button_index}
	return {}


func _dict_to_event(d: Dictionary) -> InputEvent:
	match d.get("type", ""):
		"key":
			var k := InputEventKey.new()
			if d.get("physical", true):
				k.physical_keycode = int(d.code)
			else:
				k.keycode = int(d.code)
			return k
		"mouse":
			var m := InputEventMouseButton.new()
			m.button_index = int(d.button)
			return m
	return null


# --- Saving and applying ------------------------------------------------------

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for bus in BUSES:
		volumes[bus] = float(cfg.get_value("audio", bus, volumes[bus]))
	fullscreen = bool(cfg.get_value("graphics", "fullscreen", fullscreen))
	vsync = bool(cfg.get_value("graphics", "vsync", vsync))
	render_scale = float(cfg.get_value("graphics", "render_scale", render_scale))
	quality = int(cfg.get_value("graphics", "quality", quality))
	ui_scale = float(cfg.get_value("graphics", "ui_scale", ui_scale))
	art_style = int(cfg.get_value("graphics", "art_style", art_style))
	grass = int(cfg.get_value("graphics", "grass", grass))
	surface_detail = float(cfg.get_value("graphics", "surface_detail", surface_detail))
	camera_fov = float(cfg.get_value("graphics", "fov", camera_fov))
	mouse_sensitivity = float(cfg.get_value("controls", "mouse_sensitivity", mouse_sensitivity))
	stick_sensitivity = float(cfg.get_value("controls", "stick_sensitivity", stick_sensitivity))
	invert_y = bool(cfg.get_value("controls", "invert_y", invert_y))
	show_hints = bool(cfg.get_value("gameplay", "show_hints", show_hints))
	hide_goal = bool(cfg.get_value("gameplay", "hide_goal", hide_goal))
	player_name = str(cfg.get_value("profile", "name", player_name))
	look = cfg.get_value("profile", "look", look)
	last_address = str(cfg.get_value("profile", "last_address", last_address))
	last_port = int(cfg.get_value("profile", "last_port", last_port))
	bindings = cfg.get_value("controls", "bindings", {})
	for action in bindings:
		if not InputMap.has_action(action):
			continue
		for e in _keyboard_events(action):
			InputMap.action_erase_event(action, e)
		for d in bindings[action]:
			var e := _dict_to_event(d)
			if e:
				InputMap.action_add_event(action, e)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for bus in BUSES:
		cfg.set_value("audio", bus, volumes[bus])
	cfg.set_value("graphics", "fullscreen", fullscreen)
	cfg.set_value("graphics", "vsync", vsync)
	cfg.set_value("graphics", "render_scale", render_scale)
	cfg.set_value("graphics", "quality", quality)
	cfg.set_value("graphics", "ui_scale", ui_scale)
	cfg.set_value("graphics", "art_style", art_style)
	cfg.set_value("graphics", "grass", grass)
	cfg.set_value("graphics", "surface_detail", surface_detail)
	cfg.set_value("graphics", "fov", camera_fov)
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "stick_sensitivity", stick_sensitivity)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("controls", "bindings", bindings)
	cfg.set_value("gameplay", "show_hints", show_hints)
	cfg.set_value("gameplay", "hide_goal", hide_goal)
	cfg.set_value("profile", "name", player_name)
	cfg.set_value("profile", "look", look)
	cfg.set_value("profile", "last_address", last_address)
	cfg.set_value("profile", "last_port", last_port)
	cfg.save(PATH)


## Pushes every setting into the engine. Safe to call often.
func apply() -> void:
	for bus in BUSES:
		var i := AudioServer.get_bus_index(bus)
		if i >= 0:
			var v: float = clampf(volumes[bus], 0.0, 1.0)
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
			AudioServer.set_bus_mute(i, v <= 0.001)
	if DisplayServer.get_name() != "headless":
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode and not (mode == DisplayServer.WINDOW_MODE_WINDOWED \
				and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MAXIMIZED):
			DisplayServer.window_set_mode(mode)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	var vp := get_tree().root
	vp.scaling_3d_scale = clampf(render_scale, 0.5, 1.0)
	vp.content_scale_factor = clampf(ui_scale, 0.75, 1.5)
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][clampi(quality, 0, 2)]
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 8192][clampi(quality, 0, 2)], true)
	_apply_to_world()
	changed.emit()


## Things that live in the current scene (camera FOV, shadows).
func _apply_to_world() -> void:
	var tree := get_tree()
	if tree == null:
		return
	for cam in tree.get_nodes_in_group("player_camera"):
		cam.fov = camera_fov
	var cam := tree.root.get_camera_3d()
	if cam and cam.is_in_group("player_camera") == false and tree.current_scene \
			and tree.current_scene.is_in_group("world"):
		cam.fov = camera_fov
	for light in tree.get_nodes_in_group("sun"):
		light.shadow_enabled = quality > 0
	_apply_look()


## The art thread's look knobs (LookProfile, LookGrass): quality picks detail,
## grass and contact shading; the grass and detail options adjust on top.
func _apply_look() -> void:
	var tree := get_tree()
	var lp: GDScript = load("res://scripts/art/look_profile.gd")
	var lg: GDScript = load("res://scripts/art/look_grass.gd")
	if tree == null or lp == null or lg == null:
		return
	var args := OS.get_cmdline_user_args()
	var forced_classic := "--look=classic" in args or OS.get_environment("PELICARN_LOOK") == "classic"
	var want_grounded := art_style == 0 and not forced_classic
	if bool(lp.get("grounded")) != want_grounded:
		lp.call("set_grounded", tree, want_grounded)
	var level: String = ["low", "medium", "high"][clampi(quality, 0, 2)]
	if str(lp.get("quality")) != level:
		lp.call("set_quality", tree, level)
	var q: Dictionary = (lp.get("QUALITY") as Dictionary)[level]
	var want_detail := clampf(float(q.detail) * surface_detail, 0.0, 2.0)
	if not is_equal_approx(float(lp.get("detail")), want_detail):
		lp.call("set_detail", tree, want_detail)
	var grass_on := want_grounded and grass > 0 and bool(q.grass)
	var want_range: float = float(q.grass_range) if grass >= 2 else minf(float(q.grass_range), 28.0)
	if not is_equal_approx(float(lg.get("range_m")), want_range):
		lg.call("set_range", tree, want_range)
	lg.call("set_enabled", tree, grass_on)


func set_value(key: String, value: Variant) -> void:
	set(key, value)
	save_settings()
	apply()


func set_volume(bus: String, value: float) -> void:
	volumes[bus] = value
	save_settings()
	apply()
