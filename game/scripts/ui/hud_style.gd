class_name HudStyle
extends RefCounted
## Shared look for the in-game HUD: fonts, colours, rounded panels and key caps.
## (Reads the Settings autoload through the tree so tests can load this too.)

const CREAM := Color(1.0, 0.96, 0.86)
const GOLD := Color(1.0, 0.82, 0.42)
const SKY := Color(0.62, 0.86, 1.0)
const GREEN := Color(0.55, 0.88, 0.45)
const CORAL := Color(1.0, 0.62, 0.48)
const MUTED := Color(1, 1, 1, 0.62)
const PANEL_BG := Color(0.13, 0.09, 0.06, 0.78)
const PANEL_SOLID := Color(0.13, 0.09, 0.06, 0.96)
const BRASS := Color(0.85, 0.65, 0.28)
const KEY_BG := Color(0.98, 0.93, 0.80)
const KEY_TEXT := Color(0.24, 0.16, 0.08)

static var _heading: Font
static var _body: Font
static var _body_bold: Font


static func heading_font() -> Font:
	if _heading == null:
		_heading = _load_font("res://assets/fonts/Fredoka.ttf", 600)
	return _heading


static func body_font() -> Font:
	if _body == null:
		_body = _load_font("res://assets/fonts/Nunito.ttf", 700)
	return _body


static func bold_font() -> Font:
	if _body_bold == null:
		_body_bold = _load_font("res://assets/fonts/Nunito.ttf", 900)
	return _body_bold


static func _load_font(path: String, weight: int) -> Font:
	var base: Font = load(path) if ResourceLoader.exists(path) else null
	if base == null:
		return ThemeDB.fallback_font
	# Variable fonts: pick a weight; plain fonts just ignore it.
	var v := FontVariation.new()
	v.base_font = base
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return v


## A label with the HUD's font, size and soft outline.
static func label(text: String, size: int, heading := false, color := CREAM) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", heading_font() if heading else body_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 0.9))
	l.add_theme_constant_override("outline_size", 4 if size < 22 else 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Rich text for hint cards and the dialogue (fits its content's height).
static func rich(size: int, width: float) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.custom_minimum_size = Vector2(width, 0)
	r.add_theme_font_override("normal_font", body_font())
	r.add_theme_font_override("bold_font", bold_font())
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_color_override("default_color", CREAM)
	r.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 0.85))
	r.add_theme_constant_override("outline_size", 3)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func panel_style(bg := PANEL_BG, radius := 14, border := 0, margin := 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = margin + 4
	sb.content_margin_right = margin + 4
	sb.content_margin_top = margin
	sb.content_margin_bottom = margin
	sb.anti_aliasing = true
	if border > 0:
		sb.border_color = BRASS
		sb.set_border_width_all(border)
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	return sb


static func panel(bg := PANEL_BG, radius := 14, border := 0, margin := 12) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", panel_style(bg, radius, border, margin))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## A small cream key cap showing a key name ("E", "Tab", "Space").
static func key_cap(text: String, size := 18) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = KEY_BG
	sb.set_corner_radius_all(7)
	sb.border_color = Color(0.62, 0.48, 0.30)
	sb.border_width_bottom = 3
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 2
	sb.anti_aliasing = true
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", heading_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", KEY_TEXT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


static func _settings() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("Settings") if tree else null


static var _key_cache := {}
static var _key_cache_time := 0


## The key (or controller button) bound to an input action.
## Cached for half a second (the HUD asks every frame).
static func key_name(action: String) -> String:
	var now := Time.get_ticks_msec()
	if now - _key_cache_time > 500:
		_key_cache.clear()
		_key_cache_time = now
	if not _key_cache.has(action):
		_key_cache[action] = _key_name(action)
	return _key_cache[action]


static func _key_name(action: String) -> String:
	var s := _settings()
	# (Settings.key_name asks the display server, which a headless run lacks.)
	if s and s.has_method("key_name") and DisplayServer.get_name() != "headless":
		var k: String = s.key_name(action)
		if k != "":
			return k
	for e in (InputMap.action_get_events(action) if InputMap.has_action(action) else []):
		if e is InputEventKey:
			return OS.get_keycode_string(e.physical_keycode if e.physical_keycode else e.keycode)
	return action


static func using_gamepad() -> bool:
	var s := _settings()
	return s != null and bool(s.get("using_gamepad"))


## The four move keys as one name ("WASD"), or the stick on a controller.
static func move_keys() -> String:
	if using_gamepad():
		return "Left stick"
	var keys := ""
	for a in ["move_forward", "move_left", "move_back", "move_right"]:
		var k := key_name(a)
		if k.length() != 1:
			return "%s %s %s %s" % [key_name("move_forward"), key_name("move_left"), key_name("move_back"), key_name("move_right")]
		keys += k
	return keys


static func look_name() -> String:
	return "Right stick" if using_gamepad() else "Mouse"


## BBCode for a key cap inside rich text.
static func key_bb(text: String) -> String:
	return "[bgcolor=#f9eccc][color=#3d2914][b]\u00a0%s\u00a0[/b][/color][/bgcolor]" % text


## Replaces {action} in a hint with the bound key, drawn as a key cap.
## {move} becomes the move keys and {look} the mouse or stick.
static func keyify(text: String) -> String:
	var out := text
	var guard := 0
	while out.find("{") >= 0 and guard < 12:
		guard += 1
		var a := out.find("{")
		var b := out.find("}", a)
		if b < 0:
			break
		var action := out.substr(a + 1, b - a - 1)
		var name := move_keys() if action == "move" else (look_name() if action == "look" else key_name(action))
		out = out.substr(0, a) + key_bb(name) + out.substr(b + 1)
	return out


## Settings.show_hints (true when there's no Settings autoload).
static func hints_on() -> bool:
	var s := _settings()
	return s == null or s.get("show_hints") != false
