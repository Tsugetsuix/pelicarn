extends SceneTree
## Builds the project-wide UI theme: game/ui/pelicarn_theme.tres.
## Warm steampunk-cozy: walnut panels, brass trim, cream text, Fredoka headings
## and buttons, Nunito body text, a bright outline on whatever has focus so
## controller players always see where they are.
##
## Rebuild after changing anything here (from the repo root):
##   godot --headless --path game --script res://../tools/ui/build_theme.gd
## (if your Godot refuses the ../ path, copy this file into game/ first).
## project.godot uses it through [gui] theme/custom.

const OUT := "res://ui/pelicarn_theme.tres"

const WALNUT := Color(0.12, 0.08, 0.05, 0.96)
const WOOD := Color(0.27, 0.17, 0.09)
const WOOD_HOVER := Color(0.38, 0.25, 0.12)
const WOOD_PRESSED := Color(0.17, 0.10, 0.05)
const WOOD_DARK := Color(0.07, 0.045, 0.03)
const BRASS := Color(0.85, 0.65, 0.25)
const BRASS_DARK := Color(0.55, 0.38, 0.13)
const BRASS_BRIGHT := Color(1.0, 0.83, 0.42)
const FOCUS := Color(1.0, 0.88, 0.48)
const CREAM := Color(0.98, 0.93, 0.82)
const MUTED := Color(0.78, 0.70, 0.58)
const GOLD_TEXT := Color(1.0, 0.82, 0.45)
const DISABLED := Color(0.55, 0.48, 0.40)

var body: FontVariation
var body_bold: FontVariation
var heading: FontVariation
var heading_bold: FontVariation


func _initialize() -> void:
	var fredoka: FontFile = load("res://assets/fonts/Fredoka.ttf")
	var nunito: FontFile = load("res://assets/fonts/Nunito.ttf")
	body = _font(nunito, 600)
	body_bold = _font(nunito, 800)
	heading = _font(fredoka, 600)
	heading_bold = _font(fredoka, 700)

	var t := Theme.new()
	t.default_font = body
	t.default_font_size = 20

	_labels(t)
	_buttons(t)
	_panels(t)
	_ranges(t)
	_toggles(t)
	_option_button(t)
	_tabs(t)
	_scrollbars(t)
	_text_inputs(t)
	_variations(t)

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://ui"))
	var err := ResourceSaver.save(t, OUT)
	print("Saved ", OUT, " -> ", error_string(err))
	quit(0 if err == OK else 1)


func _font(base: FontFile, weight: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = base
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return f


func _box(bg: Color, border := Color.TRANSPARENT, width := 0, radius := 10, margin := Vector4(14, 8, 14, 8)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = margin.x
	s.content_margin_top = margin.y
	s.content_margin_right = margin.z
	s.content_margin_bottom = margin.w
	s.anti_aliasing = true
	return s


func _focus_box(radius := 12, grow := 4.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.border_color = FOCUS
	s.set_border_width_all(3)
	s.set_corner_radius_all(radius)
	s.set_expand_margin_all(grow)
	s.shadow_color = Color(1.0, 0.8, 0.35, 0.35)
	s.shadow_size = 6
	return s


# --- Text ------------------------------------------------------------------------

func _labels(t: Theme) -> void:
	t.set_color("font_color", "Label", CREAM)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0))
	t.set_color("font_outline_color", "Label", Color(0.08, 0.05, 0.03))
	t.set_constant("line_spacing", "Label", 2)

	t.set_color("default_color", "RichTextLabel", CREAM)
	t.set_font("normal_font", "RichTextLabel", body)
	t.set_font("bold_font", "RichTextLabel", body_bold)
	t.set_font("italics_font", "RichTextLabel", body)
	t.set_font_size("normal_font_size", "RichTextLabel", 20)
	t.set_font_size("bold_font_size", "RichTextLabel", 20)
	t.set_color("font_selected_color", "RichTextLabel", CREAM)
	t.set_color("selection_color", "RichTextLabel", Color(BRASS, 0.35))
	t.set_stylebox("focus", "RichTextLabel", _focus_box(8, 2))

	t.set_stylebox("panel", "TooltipPanel", _box(WALNUT, BRASS, 2, 8, Vector4(10, 6, 10, 6)))
	t.set_color("font_color", "TooltipLabel", CREAM)
	t.set_font_size("font_size", "TooltipLabel", 17)

	var sep := StyleBoxLine.new()
	sep.color = Color(BRASS, 0.45)
	sep.thickness = 2
	t.set_stylebox("separator", "HSeparator", sep)
	t.set_constant("separation", "HSeparator", 14)
	var vsep := StyleBoxLine.new()
	vsep.color = Color(BRASS, 0.45)
	vsep.thickness = 2
	vsep.vertical = true
	t.set_stylebox("separator", "VSeparator", vsep)


# --- Buttons --------------------------------------------------------------------

func _chunky(bg: Color, border: Color, pressed := false) -> StyleBoxFlat:
	var s := _box(bg, border, 2, 12, Vector4(22, 9, 22, 11))
	# A thicker bottom edge makes buttons look like raised wooden blocks;
	# pressed buttons sink in (thick top instead).
	if pressed:
		s.border_width_top = 4
		s.border_width_bottom = 2
		s.content_margin_top = 11
		s.content_margin_bottom = 9
	else:
		s.border_width_bottom = 5
	s.shadow_color = Color(0, 0, 0, 0.25)
	s.shadow_size = 3
	s.shadow_offset = Vector2(0, 2)
	return s


func _buttons(t: Theme) -> void:
	for type in ["Button", "MenuButton", "LinkButton"]:
		t.set_font("font", type, heading)
		t.set_font_size("font_size", type, 22)
	t.set_stylebox("normal", "Button", _chunky(WOOD, BRASS_DARK))
	t.set_stylebox("hover", "Button", _chunky(WOOD_HOVER, BRASS))
	t.set_stylebox("pressed", "Button", _chunky(WOOD_PRESSED, BRASS, true))
	t.set_stylebox("hover_pressed", "Button", _chunky(WOOD_PRESSED, BRASS_BRIGHT, true))
	t.set_stylebox("disabled", "Button", _chunky(Color(0.16, 0.12, 0.09), Color(0.32, 0.26, 0.2)))
	t.set_stylebox("focus", "Button", _focus_box())
	t.set_color("font_color", "Button", CREAM)
	t.set_color("font_hover_color", "Button", BRASS_BRIGHT)
	t.set_color("font_focus_color", "Button", BRASS_BRIGHT)
	t.set_color("font_pressed_color", "Button", GOLD_TEXT)
	t.set_color("font_hover_pressed_color", "Button", BRASS_BRIGHT)
	t.set_color("font_disabled_color", "Button", DISABLED)
	t.set_color("font_outline_color", "Button", Color(0.06, 0.04, 0.02))
	t.set_constant("outline_size", "Button", 0)
	t.set_constant("h_separation", "Button", 10)
	t.set_color("icon_normal_color", "Button", CREAM)
	t.set_color("icon_hover_color", "Button", BRASS_BRIGHT)
	t.set_color("icon_focus_color", "Button", BRASS_BRIGHT)


# --- Panels ---------------------------------------------------------------------

func _panels(t: Theme) -> void:
	var walnut := _box(WALNUT, BRASS, 3, 10, Vector4(18, 18, 18, 18))
	walnut.shadow_color = Color(0, 0, 0, 0.4)
	walnut.shadow_size = 14
	walnut.shadow_offset = Vector2(0, 6)
	t.set_stylebox("panel", "Panel", walnut)
	t.set_stylebox("panel", "PanelContainer", walnut)
	t.set_stylebox("panel", "PopupPanel", _box(WALNUT, BRASS, 2, 8, Vector4(8, 8, 8, 8)))
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	t.set_stylebox("focus", "ScrollContainer", StyleBoxEmpty.new())

	# Popup lists (OptionButton dropdowns).
	t.set_stylebox("panel", "PopupMenu", _box(WALNUT, BRASS, 2, 8, Vector4(6, 6, 6, 6)))
	t.set_stylebox("hover", "PopupMenu", _box(Color(BRASS, 0.3), Color.TRANSPARENT, 0, 6, Vector4(8, 4, 8, 4)))
	t.set_font("font", "PopupMenu", body)
	t.set_font_size("font_size", "PopupMenu", 20)
	t.set_color("font_color", "PopupMenu", CREAM)
	t.set_color("font_hover_color", "PopupMenu", BRASS_BRIGHT)
	t.set_color("font_disabled_color", "PopupMenu", DISABLED)
	t.set_constant("v_separation", "PopupMenu", 10)
	t.set_constant("item_start_padding", "PopupMenu", 10)
	t.set_constant("item_end_padding", "PopupMenu", 14)
	t.set_icon("radio_checked", "PopupMenu", _tex(_dot_image(18, BRASS_BRIGHT)))
	t.set_icon("radio_unchecked", "PopupMenu", _tex(_dot_image(18, Color(0, 0, 0, 0))))


# --- Sliders, progress bars --------------------------------------------------------

func _ranges(t: Theme) -> void:
	var groove := _box(WOOD_DARK, Color(BRASS_DARK, 0.8), 1, 6, Vector4(0, 5, 0, 5))
	var fill := _box(BRASS, Color.TRANSPARENT, 0, 6, Vector4(0, 5, 0, 5))
	var fill_hi := _box(BRASS_BRIGHT, Color.TRANSPARENT, 0, 6, Vector4(0, 5, 0, 5))
	t.set_stylebox("slider", "HSlider", groove)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill_hi)
	t.set_stylebox("focus", "HSlider", _focus_box(10, 6))
	t.set_icon("grabber", "HSlider", _tex(_knob_image(28, BRASS, false)))
	t.set_icon("grabber_highlight", "HSlider", _tex(_knob_image(28, BRASS_BRIGHT, true)))
	t.set_icon("grabber_disabled", "HSlider", _tex(_knob_image(28, DISABLED, false)))
	t.set_constant("center_grabber", "HSlider", 0)
	t.set_constant("grabber_offset", "HSlider", 0)

	t.set_stylebox("background", "ProgressBar", _box(WOOD_DARK, BRASS_DARK, 1, 6, Vector4(0, 4, 0, 4)))
	t.set_stylebox("fill", "ProgressBar", _box(BRASS, Color.TRANSPARENT, 0, 6, Vector4(0, 4, 0, 4)))
	t.set_color("font_color", "ProgressBar", CREAM)


# --- Check boxes and switches ------------------------------------------------------

func _toggles(t: Theme) -> void:
	for type in ["CheckBox", "CheckButton"]:
		t.set_font("font", type, body)
		t.set_font_size("font_size", type, 20)
		var flat := _box(Color(0, 0, 0, 0), Color.TRANSPARENT, 0, 8, Vector4(8, 6, 8, 6))
		t.set_stylebox("normal", type, flat)
		t.set_stylebox("pressed", type, flat)
		t.set_stylebox("hover", type, _box(Color(BRASS, 0.12), Color.TRANSPARENT, 0, 8, Vector4(8, 6, 8, 6)))
		t.set_stylebox("hover_pressed", type, _box(Color(BRASS, 0.12), Color.TRANSPARENT, 0, 8, Vector4(8, 6, 8, 6)))
		t.set_stylebox("disabled", type, flat)
		t.set_stylebox("focus", type, _focus_box(10, 2))
		t.set_color("font_color", type, CREAM)
		t.set_color("font_hover_color", type, BRASS_BRIGHT)
		t.set_color("font_focus_color", type, BRASS_BRIGHT)
		t.set_color("font_pressed_color", type, CREAM)
		t.set_color("font_hover_pressed_color", type, BRASS_BRIGHT)
		t.set_color("font_disabled_color", type, DISABLED)
		t.set_constant("h_separation", type, 12)
	t.set_icon("checked", "CheckBox", _tex(_checkbox_image(28, true)))
	t.set_icon("unchecked", "CheckBox", _tex(_checkbox_image(28, false)))
	t.set_icon("checked_disabled", "CheckBox", _tex(_checkbox_image(28, true)))
	t.set_icon("unchecked_disabled", "CheckBox", _tex(_checkbox_image(28, false)))
	t.set_icon("radio_checked", "CheckBox", _tex(_dot_image(26, BRASS_BRIGHT)))
	t.set_icon("radio_unchecked", "CheckBox", _tex(_dot_image(26, Color(0, 0, 0, 0))))
	t.set_icon("checked", "CheckButton", _tex(_switch_image(true)))
	t.set_icon("unchecked", "CheckButton", _tex(_switch_image(false)))
	t.set_icon("checked_disabled", "CheckButton", _tex(_switch_image(true)))
	t.set_icon("unchecked_disabled", "CheckButton", _tex(_switch_image(false)))
	t.set_icon("checked_mirrored", "CheckButton", _tex(_switch_image(true)))
	t.set_icon("unchecked_mirrored", "CheckButton", _tex(_switch_image(false)))


func _option_button(t: Theme) -> void:
	var normal := _box(WOOD, BRASS_DARK, 2, 10, Vector4(14, 7, 14, 7))
	t.set_stylebox("normal", "OptionButton", normal)
	t.set_stylebox("hover", "OptionButton", _box(WOOD_HOVER, BRASS, 2, 10, Vector4(14, 7, 14, 7)))
	t.set_stylebox("pressed", "OptionButton", _box(WOOD_PRESSED, BRASS, 2, 10, Vector4(14, 7, 14, 7)))
	t.set_stylebox("hover_pressed", "OptionButton", _box(WOOD_PRESSED, BRASS_BRIGHT, 2, 10, Vector4(14, 7, 14, 7)))
	t.set_stylebox("disabled", "OptionButton", _box(Color(0.16, 0.12, 0.09), Color(0.32, 0.26, 0.2), 2, 10, Vector4(14, 7, 14, 7)))
	t.set_stylebox("focus", "OptionButton", _focus_box(12, 4))
	t.set_font("font", "OptionButton", body_bold)
	t.set_font_size("font_size", "OptionButton", 20)
	t.set_color("font_color", "OptionButton", CREAM)
	t.set_color("font_hover_color", "OptionButton", BRASS_BRIGHT)
	t.set_color("font_focus_color", "OptionButton", BRASS_BRIGHT)
	t.set_color("font_pressed_color", "OptionButton", GOLD_TEXT)
	t.set_icon("arrow", "OptionButton", _tex(_chevron_image(20, BRASS)))
	t.set_constant("arrow_margin", "OptionButton", 10)
	t.set_constant("h_separation", "OptionButton", 10)


func _tabs(t: Theme) -> void:
	var m := Vector4(20, 8, 20, 10)
	var sel := _box(Color(0.30, 0.19, 0.10, 1.0), BRASS, 0, 10, m)
	sel.border_width_top = 4
	sel.corner_radius_bottom_left = 0
	sel.corner_radius_bottom_right = 0
	var unsel := _box(Color(0.15, 0.10, 0.06, 0.95), BRASS_DARK, 0, 10, m)
	unsel.border_width_top = 2
	unsel.corner_radius_bottom_left = 0
	unsel.corner_radius_bottom_right = 0
	var hov := unsel.duplicate()
	hov.bg_color = Color(0.24, 0.15, 0.08, 1.0)
	hov.border_color = BRASS
	var panel := _box(Color(0.20, 0.13, 0.07, 0.98), BRASS_DARK, 2, 10, Vector4(22, 18, 22, 18))
	panel.corner_radius_top_left = 0
	for type in ["TabContainer", "TabBar"]:
		t.set_stylebox("tab_selected", type, sel)
		t.set_stylebox("tab_unselected", type, unsel)
		t.set_stylebox("tab_hovered", type, hov)
		t.set_stylebox("tab_disabled", type, unsel)
		t.set_stylebox("tab_focus", type, _focus_box(10, 2))
		t.set_font("font", type, heading)
		t.set_font_size("font_size", type, 22)
		t.set_color("font_selected_color", type, BRASS_BRIGHT)
		t.set_color("font_unselected_color", type, MUTED)
		t.set_color("font_hovered_color", type, CREAM)
		t.set_color("font_disabled_color", type, DISABLED)
		t.set_constant("h_separation", type, 6)
	t.set_stylebox("panel", "TabContainer", panel)
	t.set_stylebox("tabbar_background", "TabContainer", StyleBoxEmpty.new())
	t.set_constant("side_margin", "TabContainer", 0)


func _scrollbars(t: Theme) -> void:
	for type in ["VScrollBar", "HScrollBar"]:
		var vertical: bool = type == "VScrollBar"
		var m := Vector4(5, 0, 5, 0) if vertical else Vector4(0, 5, 0, 5)
		t.set_stylebox("scroll", type, _box(Color(WOOD_DARK, 0.8), Color.TRANSPARENT, 0, 6, m))
		t.set_stylebox("scroll_focus", type, _box(Color(WOOD_DARK, 0.8), Color.TRANSPARENT, 0, 6, m))
		t.set_stylebox("grabber", type, _box(BRASS_DARK, Color.TRANSPARENT, 0, 6, m))
		t.set_stylebox("grabber_highlight", type, _box(BRASS, Color.TRANSPARENT, 0, 6, m))
		t.set_stylebox("grabber_pressed", type, _box(BRASS_BRIGHT, Color.TRANSPARENT, 0, 6, m))
		var empty := ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
		for icon in ["increment", "increment_highlight", "increment_pressed", "decrement",
				"decrement_highlight", "decrement_pressed"]:
			t.set_icon(icon, type, empty)


func _text_inputs(t: Theme) -> void:
	t.set_stylebox("normal", "LineEdit", _box(WOOD_DARK, BRASS_DARK, 2, 8, Vector4(10, 6, 10, 6)))
	t.set_stylebox("focus", "LineEdit", _focus_box(10, 2))
	t.set_color("font_color", "LineEdit", CREAM)
	t.set_color("caret_color", "LineEdit", BRASS_BRIGHT)


## Named styles scripts can use with `theme_type_variation`.
func _variations(t: Theme) -> void:
	# Big headings in menus.
	t.set_type_variation("HeadingLabel", "Label")
	t.set_font("font", "HeadingLabel", heading_bold)
	t.set_font_size("font_size", "HeadingLabel", 42)
	t.set_color("font_color", "HeadingLabel", GOLD_TEXT)
	t.set_color("font_outline_color", "HeadingLabel", Color(0.08, 0.05, 0.02))
	t.set_constant("outline_size", "HeadingLabel", 8)

	t.set_type_variation("SubheadingLabel", "Label")
	t.set_font("font", "SubheadingLabel", heading)
	t.set_font_size("font_size", "SubheadingLabel", 26)
	t.set_color("font_color", "SubheadingLabel", GOLD_TEXT)

	t.set_type_variation("MutedLabel", "Label")
	t.set_font_size("font_size", "MutedLabel", 17)
	t.set_color("font_color", "MutedLabel", MUTED)

	t.set_type_variation("KeyLabel", "Label")
	t.set_font("font", "KeyLabel", heading)
	t.set_font_size("font_size", "KeyLabel", 19)
	t.set_color("font_color", "KeyLabel", BRASS_BRIGHT)
	t.set_stylebox("normal", "KeyLabel", _box(WOOD_DARK, BRASS_DARK, 2, 6, Vector4(10, 2, 10, 2)))

	# The big buttons on the title screen and pause menu.
	t.set_type_variation("BigButton", "Button")
	t.set_font("font", "BigButton", heading)
	t.set_font_size("font_size", "BigButton", 28)

	# Buttons for things that delete or overwrite.
	t.set_type_variation("DangerButton", "Button")
	t.set_stylebox("normal", "DangerButton", _chunky(Color(0.36, 0.11, 0.08), Color(0.62, 0.26, 0.16)))
	t.set_stylebox("hover", "DangerButton", _chunky(Color(0.50, 0.16, 0.10), Color(0.95, 0.5, 0.3)))
	t.set_stylebox("pressed", "DangerButton", _chunky(Color(0.28, 0.08, 0.05), Color(0.95, 0.5, 0.3), true))
	t.set_color("font_hover_color", "DangerButton", Color(1.0, 0.85, 0.75))
	t.set_color("font_focus_color", "DangerButton", Color(1.0, 0.85, 0.75))

	# Flat rows (save slots, key bindings) that light up when hovered or focused.
	t.set_type_variation("RowButton", "Button")
	var row := _box(Color(0.20, 0.13, 0.07, 0.9), BRASS_DARK, 2, 10, Vector4(18, 12, 18, 12))
	var row_hover := _box(Color(0.32, 0.21, 0.11, 0.95), BRASS, 2, 10, Vector4(18, 12, 18, 12))
	t.set_stylebox("normal", "RowButton", row)
	t.set_stylebox("hover", "RowButton", row_hover)
	t.set_stylebox("pressed", "RowButton", _box(WOOD_PRESSED, BRASS_BRIGHT, 2, 10, Vector4(18, 12, 18, 12)))
	t.set_stylebox("hover_pressed", "RowButton", _box(WOOD_PRESSED, BRASS_BRIGHT, 2, 10, Vector4(18, 12, 18, 12)))
	t.set_stylebox("disabled", "RowButton", row)
	t.set_font("font", "RowButton", body_bold)
	t.set_font_size("font_size", "RowButton", 20)

	# A lighter inset panel inside a walnut panel.
	t.set_type_variation("InsetPanel", "PanelContainer")
	t.set_stylebox("panel", "InsetPanel", _box(Color(0.20, 0.13, 0.07, 0.95), BRASS_DARK, 2, 10, Vector4(16, 12, 16, 12)))


# --- Little drawn icons ---------------------------------------------------------------
# Drawn with signed distances so edges are smooth at any size.

func _tex(img: Image) -> ImageTexture:
	return ImageTexture.create_from_image(img)


func _blend(img: Image, x: int, y: int, c: Color, cover: float) -> void:
	if cover <= 0.0:
		return
	var under := img.get_pixel(x, y)
	var a := c.a * clampf(cover, 0.0, 1.0)
	var out_a := a + under.a * (1.0 - a)
	if out_a <= 0.0:
		return
	var rgb := (Color(c.r, c.g, c.b) * a + Color(under.r, under.g, under.b) * under.a * (1.0 - a)) / out_a
	img.set_pixel(x, y, Color(rgb.r, rgb.g, rgb.b, out_a))


func _sd_round_box(p: Vector2, center: Vector2, half: Vector2, r: float) -> float:
	var q := (p - center).abs() - half + Vector2(r, r)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - r


func _sd_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var pa := p - a
	var ba := b - a
	var h := clampf(pa.dot(ba) / ba.dot(ba), 0.0, 1.0)
	return (pa - ba * h).length()


func _fill(img: Image, sdf: Callable, c: Color) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var d: float = sdf.call(Vector2(x + 0.5, y + 0.5))
			_blend(img, x, y, c, 0.5 - d)


func _blank(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


func _knob_image(size: int, c: Color, glow: bool) -> Image:
	var img := _blank(size, size)
	var ctr := Vector2(size, size) / 2.0
	var r := size / 2.0 - 1.0
	_fill(img, func(p): return p.distance_to(ctr) - r, Color(0.08, 0.05, 0.03))
	_fill(img, func(p): return p.distance_to(ctr) - (r - 2.5), c)
	_fill(img, func(p): return p.distance_to(ctr + Vector2(-2, -2)) - (r * 0.35), Color(1, 1, 1, 0.45 if glow else 0.3))
	return img


func _dot_image(size: int, c: Color) -> Image:
	var img := _blank(size, size)
	var ctr := Vector2(size, size) / 2.0
	var r := size / 2.0 - 1.0
	_fill(img, func(p): return p.distance_to(ctr) - r, BRASS_DARK)
	_fill(img, func(p): return p.distance_to(ctr) - (r - 2.0), WOOD_DARK)
	if c.a > 0.0:
		_fill(img, func(p): return p.distance_to(ctr) - (r * 0.5), c)
	return img


func _checkbox_image(size: int, on: bool) -> Image:
	var img := _blank(size, size)
	var ctr := Vector2(size, size) / 2.0
	var half := Vector2(size, size) / 2.0 - Vector2(1, 1)
	_fill(img, func(p): return _sd_round_box(p, ctr, half, 6.0), BRASS if on else BRASS_DARK)
	_fill(img, func(p): return _sd_round_box(p, ctr, half - Vector2(2.5, 2.5), 4.0), WOOD_DARK)
	if on:
		var s := size / 28.0
		var a := Vector2(7, 14.5) * s
		var b := Vector2(12, 19.5) * s
		var c := Vector2(21, 8.5) * s
		_fill(img, func(p): return minf(_sd_segment(p, a, b), _sd_segment(p, b, c)) - 2.2 * s, BRASS_BRIGHT)
	return img


func _switch_image(on: bool) -> Image:
	var w := 54
	var h := 30
	var img := _blank(w, h)
	var ctr := Vector2(w, h) / 2.0
	var half := Vector2(w, h) / 2.0 - Vector2(1, 1)
	_fill(img, func(p): return _sd_round_box(p, ctr, half, h / 2.0 - 1.0), BRASS if on else BRASS_DARK)
	_fill(img, func(p): return _sd_round_box(p, ctr, half - Vector2(2, 2), h / 2.0 - 3.0),
		Color(0.45, 0.32, 0.12) if on else WOOD_DARK)
	var knob := Vector2(w - h / 2.0, h / 2.0) if on else Vector2(h / 2.0, h / 2.0)
	_fill(img, func(p): return p.distance_to(knob) - (h / 2.0 - 4.0), BRASS_BRIGHT if on else MUTED)
	return img


func _chevron_image(size: int, c: Color) -> Image:
	var img := _blank(size, size)
	var s := size / 20.0
	var a := Vector2(5, 8) * s
	var b := Vector2(10, 13) * s
	var d := Vector2(15, 8) * s
	_fill(img, func(p): return minf(_sd_segment(p, a, b), _sd_segment(p, b, d)) - 1.6 * s, c)
	return img
