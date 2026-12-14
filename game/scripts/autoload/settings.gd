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
	["photo", "Photo camera"],
	["open_archive", "Archive"],
	["toggle_camera", "First / third person"],
	["time_skip", "Wait one hour"],
	["helm_map", "Map and autopilot (at the helm)"],
	["chat", "Chat (co-op)"],
	["emote", "Emote wheel (hold)"],
]

## Actions whose controller button can be changed (the sticks stay fixed:
## left stick walks, right stick looks). Same labels as REBINDABLE.
const PAD_REBINDABLE := ["jump", "sprint", "interact", "crouch", "toss", "lantern", "open_archive",
	"toggle_camera", "time_skip", "helm_map", "emote"]

## Button names per controller family: Xbox (and Steam Deck), PlayStation, Nintendo.
## Godot numbers buttons by position (A = bottom face button on every pad).
const PAD_STYLES := ["Auto", "Xbox / Steam Deck", "PlayStation", "Nintendo"]
const PAD_NAMES := {
	"xbox": {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
		JOY_BUTTON_BACK: "View", JOY_BUTTON_START: "Menu", JOY_BUTTON_LEFT_STICK: "L3",
		JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
		"lt": "LT", "rt": "RT"},
	"ps": {JOY_BUTTON_A: "Cross", JOY_BUTTON_B: "Circle", JOY_BUTTON_X: "Square", JOY_BUTTON_Y: "Triangle",
		JOY_BUTTON_BACK: "Share", JOY_BUTTON_START: "Options", JOY_BUTTON_LEFT_STICK: "L3",
		JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1",
		"lt": "L2", "rt": "R2"},
	"nintendo": {JOY_BUTTON_A: "B", JOY_BUTTON_B: "A", JOY_BUTTON_X: "Y", JOY_BUTTON_Y: "X",
		JOY_BUTTON_BACK: "-", JOY_BUTTON_START: "+", JOY_BUTTON_LEFT_STICK: "L3",
		JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_LEFT_SHOULDER: "L", JOY_BUTTON_RIGHT_SHOULDER: "R",
		"lt": "ZL", "rt": "ZR"},
}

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
## Controller button names: 0 auto (from the pad's name), 1 Xbox, 2 PlayStation, 3 Nintendo.
var pad_style := 0
## Rumble on catches, bumps and landings (0 = off .. 1 = full).
var rumble := 1.0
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
## action -> Array of controller buttons/triggers saved as dictionaries.
var pad_bindings := {}

var _defaults := {}
var _pad_defaults := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_add_extra_actions()
	_add_gamepad_bindings()
	for pair in REBINDABLE:
		_defaults[pair[0]] = _keyboard_events(pair[0])
	for action in PAD_REBINDABLE:
		_pad_defaults[action] = pad_events(action)
	Input.joy_connection_changed.connect(func(_d: int, _c: bool) -> void: changed.emit())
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
	# The photo camera (scripts/ui/photo_mode.gd).
	_add("photo", _key(KEY_P))
	_add("photo", _pad_button(JOY_BUTTON_DPAD_RIGHT))
	_add("look_left", _pad_axis(JOY_AXIS_RIGHT_X, -1.0))
	_add("look_right", _pad_axis(JOY_AXIS_RIGHT_X, 1.0))
	_add("look_up", _pad_axis(JOY_AXIS_RIGHT_Y, -1.0))
	_add("look_down", _pad_axis(JOY_AXIS_RIGHT_Y, 1.0))
	# Arrow keys also walk, for players who prefer them.
	_add("move_forward", _key(KEY_UP))
	_add("move_back", _key(KEY_DOWN))
	_add("move_left", _key(KEY_LEFT))
	_add("move_right", _key(KEY_RIGHT))
	# Controller-only helpers for screens: shoulder buttons flip tabs, triggers
	# zoom the map. (The mouse has its own wheel and clicks for these.)
	_add("tab_prev", _pad_button(JOY_BUTTON_LEFT_SHOULDER))
	_add("tab_next", _pad_button(JOY_BUTTON_RIGHT_SHOULDER))
	_add("zoom_in", _pad_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	_add("zoom_out", _pad_axis(JOY_AXIS_TRIGGER_LEFT, 1.0))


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
	# (crouch = B and toss = RB come from project.godot.)
	_add("crouch", _pad_button(JOY_BUTTON_B))
	_add("toss", _pad_button(JOY_BUTTON_RIGHT_SHOULDER))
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


## Controller buttons and triggers of an action (not the sticks).
func pad_events(action: String) -> Array:
	var out := []
	if not InputMap.has_action(action):
		return out
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton or (e is InputEventJoypadMotion and _is_trigger(e.axis)):
			out.append(e)
	return out


static func _is_trigger(axis: int) -> bool:
	return axis == JOY_AXIS_TRIGGER_LEFT or axis == JOY_AXIS_TRIGGER_RIGHT


## Replaces an action's controller button(s) with one button or trigger.
func rebind_pad(action: String, event: InputEvent) -> void:
	for e in pad_events(action):
		InputMap.action_erase_event(action, e)
	# Keep the new button first so prompts show it.
	var all := InputMap.action_get_events(action)
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, event)
	for e in all:
		InputMap.action_add_event(action, e)
	pad_bindings[action] = pad_events(action).map(_event_to_dict)
	save_settings()
	changed.emit()


func reset_pad_bindings() -> void:
	for action in _pad_defaults:
		for e in pad_events(action):
			InputMap.action_erase_event(action, e)
		for e in _pad_defaults[action]:
			InputMap.action_add_event(action, e)
	pad_bindings = {}
	save_settings()
	changed.emit()


## A new controller event for rebinding from a pressed button or pulled trigger
## (null for anything else: sticks, small trigger touches).
func pad_event_from(event: InputEvent) -> InputEvent:
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index in [JOY_BUTTON_START, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			return null
		return _pad_button(event.button_index)
	if event is InputEventJoypadMotion and _is_trigger(event.axis) and event.axis_value > 0.6:
		return _pad_axis(event.axis, 1.0)
	return null


## A short controller rumble (0..1 strength), when a controller is in use and
## rumble is on in the settings.
func rumble_pulse(strength: float, seconds := 0.18) -> void:
	if not using_gamepad or rumble <= 0.0:
		return
	var k := clampf(strength * rumble, 0.0, 1.0)
	for pad in Input.get_connected_joypads():
		Input.start_joy_vibration(pad, k * 0.6, k, seconds)


## Which family of button names to show: "xbox", "ps" or "nintendo".
func pad_family() -> String:
	match pad_style:
		1:
			return "xbox"
		2:
			return "ps"
		3:
			return "nintendo"
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return "xbox"
	var n := Input.get_joy_name(pads[0]).to_lower()
	for word in ["ps3", "ps4", "ps5", "playstation", "dualshock", "dualsense", "sony"]:
		if word in n:
			return "ps"
	for word in ["nintendo", "switch", "joy-con", "pro controller"]:
		if word in n:
			return "nintendo"
	return "xbox"


## Short text for an action's key, e.g. "E" or "Space"; with a controller in
## use, the pad button instead.
func key_name(action: String) -> String:
	if using_gamepad:
		var pad := pad_name(action)
		if pad != "":
			return pad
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
	if e is InputEventJoypadMotion:
		return _axis_name(e.axis, e.axis_value)
	return "?"


## The controller name of an action ("A", "LT", "Stick up"), or "" if it has none.
## Buttons and triggers come first, then the sticks.
func pad_name(action: String) -> String:
	if not InputMap.has_action(action):
		return ""
	var stick := ""
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton:
			return _pad_name(e.button_index)
		if e is InputEventJoypadMotion:
			if _is_trigger(e.axis):
				return _axis_name(e.axis, e.axis_value)
			if stick == "":
				stick = _axis_name(e.axis, e.axis_value)
	return stick


func _pad_name(b: int) -> String:
	var names: Dictionary = PAD_NAMES[pad_family()]
	if names.has(b):
		return names[b]
	return {JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down",
		JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right",
		JOY_BUTTON_GUIDE: "Home", JOY_BUTTON_PADDLE1: "Back paddle 1", JOY_BUTTON_PADDLE2: "Back paddle 2",
		JOY_BUTTON_PADDLE3: "Back paddle 3", JOY_BUTTON_PADDLE4: "Back paddle 4",
		JOY_BUTTON_MISC1: "Share"}.get(b, "Button %d" % b)


func _axis_name(axis: int, value: float) -> String:
	var names: Dictionary = PAD_NAMES[pad_family()]
	match axis:
		JOY_AXIS_TRIGGER_LEFT:
			return names.lt
		JOY_AXIS_TRIGGER_RIGHT:
			return names.rt
		JOY_AXIS_LEFT_X:
			return "Stick right" if value > 0.0 else "Stick left"
		JOY_AXIS_LEFT_Y:
			return "Stick down" if value > 0.0 else "Stick up"
		JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y:
			return "Right stick"
	return "Axis %d" % axis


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
	# The mouse pointer hides while a controller drives a menu, and comes back
	# as soon as the mouse moves.
	if pad and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	elif kb and Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if pad and event.is_pressed() and not event.is_echo():
		_rescue_focus(event)


## Screens built for the mouse (map, workshop, notebook, pickers) may open with
## nothing focused: the first controller press then focuses their first button,
## so the d-pad and A work straight away.
func _rescue_focus(event: InputEvent) -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return
	var vp := get_viewport()
	var owner := vp.gui_get_focus_owner()
	if owner and owner.is_visible_in_tree():
		return
	var nav := false
	# Directions only: A on an unfocused screen must never press something unseen.
	for a in ["ui_up", "ui_down", "ui_left", "ui_right"]:
		if event.is_action_pressed(a):
			nav = true
	if not nav:
		return
	var best := first_focusable(get_tree().root)
	if best:
		best.grab_focus()
		vp.set_input_as_handled()


## The first visible, enabled control that takes focus under a node, preferring
## the top-most layer (a screen over the HUD).
func first_focusable(root: Node) -> Control:
	var best: Control = null
	var best_layer := -1000000
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CanvasItem and not (n as CanvasItem).visible:
			continue
		if n is Control:
			var c := n as Control
			if c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() \
					and not (c is BaseButton and (c as BaseButton).disabled) \
					and c.get_global_rect().size.x > 1.0:
				var layer := _layer_of(c)
				if layer > best_layer:
					best = c
					best_layer = layer
		var kids := n.get_children()
		for i in range(kids.size() - 1, -1, -1):
			stack.append(kids[i])
	return best


static func _layer_of(n: Node) -> int:
	var p := n
	while p:
		if p is CanvasLayer:
			return (p as CanvasLayer).layer
		p = p.get_parent()
	return 0


func _event_to_dict(e: InputEvent) -> Dictionary:
	if e is InputEventKey:
		return {"type": "key", "code": e.physical_keycode if e.physical_keycode != 0 else e.keycode,
			"physical": e.physical_keycode != 0}
	if e is InputEventMouseButton:
		return {"type": "mouse", "button": e.button_index}
	if e is InputEventJoypadButton:
		return {"type": "pad", "button": e.button_index}
	if e is InputEventJoypadMotion:
		return {"type": "axis", "axis": e.axis, "value": e.axis_value}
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
		"pad":
			return _pad_button(int(d.button) as JoyButton)
		"axis":
			return _pad_axis(int(d.axis) as JoyAxis, float(d.value))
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
	pad_style = int(cfg.get_value("controls", "pad_style", pad_style))
	rumble = float(cfg.get_value("controls", "rumble", rumble))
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
	pad_bindings = cfg.get_value("controls", "pad_bindings", {})
	for action in pad_bindings:
		if not InputMap.has_action(action) or not action in PAD_REBINDABLE:
			continue
		var saved: Array = []
		for d in pad_bindings[action]:
			var e := _dict_to_event(d)
			if e:
				saved.append(e)
		if saved.is_empty():
			continue
		for e in pad_events(action):
			InputMap.action_erase_event(action, e)
		var rest := InputMap.action_get_events(action)
		InputMap.action_erase_events(action)
		for e in saved + rest:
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
	cfg.set_value("controls", "pad_bindings", pad_bindings)
	cfg.set_value("controls", "pad_style", pad_style)
	cfg.set_value("controls", "rumble", rumble)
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
