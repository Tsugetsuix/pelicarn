extends Node3D
## Title screen: a live golden-hour scene (sea, sky, the Pelicarn bobbing in the
## air, a couple of islands) with the logo and the main menu on the left.
## The 3D backdrop is built in code so it always matches the game's shaders.
## Menus (slots, settings, credits) come from the Menus autoload.

const VERSION := "Early access build 0.6"
const SKY_SHADER := preload("res://shaders/stylized_sky.gdshader")
const WATER_SHADER := preload("res://shaders/stylized_water.gdshader")
const SHIP_MODEL := "res://assets/ship/pelicarn.glb"
## Painted logo (wordmark + ship emblem + tagline ribbon), made by tools/art/concept/logo.py.
## When it is missing the old text logo is used.
const LOGO_IMAGE := "res://assets/ui/title/pelicarn_logo.png"
const LOGO_WIDTH := 560.0

const SHIP_POS := Vector3(0, 26, 0)

var _ship: Node3D
var _camera: Camera3D
var _t := 0.0
var _ui: Control
var _menu: VBoxContainer
var _column: VBoxContainer
var _logo: Control
var _continue: Button
var _load: Button
var _last_focus: Control


func _ready() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var clock := get_node_or_null("/root/GameClock")
	if clock:
		clock.paused = true
	var save_game := get_node_or_null("/root/SaveGame")
	if save_game:
		save_game.migrate_legacy()
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("set_music_context"):
		audio.set_music_context("title")
	if save_game:
		save_game.joining = false
	# Started with `-- --host` or `-- --join=ADDR` (testing co-op from the
	# editor): skip the menu and go straight into the world.
	var net := get_node_or_null("/root/Net")
	if net and net.has_launch_action():
		if save_game:
			var host_side: bool = not (" ".join(OS.get_cmdline_user_args()).contains("--join"))
			save_game.joining = not host_side
			if host_side and save_game.latest_slot() > 0:
				save_game.load_slot(save_game.latest_slot(), false)
		get_tree().change_scene_to_file.call_deferred("res://scenes/world/test_island.tscn")
		return
	_build_world()
	_build_ui()
	var menus := get_node_or_null("/root/Menus")
	if menus:
		menus.screens_changed.connect(_on_menus_changed)


func _process(delta: float) -> void:
	_t += delta
	if _ship:
		_ship.position = SHIP_POS + Vector3(0, sin(_t * 0.55) * 0.9, 0)
		_ship.rotation = Vector3(sin(_t * 0.4) * 0.025, deg_to_rad(-62) + sin(_t * 0.13) * 0.04,
			sin(_t * 0.5 + 1.0) * 0.035)
	if _camera:
		# Slow drift around the ship.
		var a := 0.35 + sin(_t * 0.045) * 0.12
		var r := 128.0 + sin(_t * 0.07) * 6.0
		_camera.position = Vector3(sin(a) * r - 26.0, 31.0 + sin(_t * 0.09) * 2.5, cos(a) * r)
		_camera.look_at(SHIP_POS + Vector3(-52, 2, 0))
	if _logo:
		_logo.position.y = sin(_t * 1.1) * 4.0


# --- 3D backdrop ------------------------------------------------------------------

func _build_world() -> void:
	var sun_dir := Basis.from_euler(Vector3(deg_to_rad(-13), deg_to_rad(-60), 0)).z

	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = SKY_SHADER
	var top := Color(0.30, 0.48, 0.82)
	var horizon := Color(1.0, 0.76, 0.55)
	sky_mat.set_shader_parameter("top_color", top)
	sky_mat.set_shader_parameter("horizon_color", horizon)
	sky_mat.set_shader_parameter("ground_color", horizon.lerp(Color(0.05, 0.28, 0.5), 0.5))
	sky_mat.set_shader_parameter("sun_direction", sun_dir)
	sky_mat.set_shader_parameter("moon_direction", -sun_dir)
	sky_mat.set_shader_parameter("dusk", 0.55)
	sky_mat.set_shader_parameter("night", 0.0)
	sky_mat.set_shader_parameter("sun_color", Color(1.0, 0.78, 0.5))
	sky_mat.set_shader_parameter("glow_color", Color(1.0, 0.68, 0.42))
	sky_mat.set_shader_parameter("cloud_light", Color(1.0, 0.86, 0.72))
	sky_mat.set_shader_parameter("cloud_shade", Color(0.62, 0.56, 0.74))
	sky_mat.set_shader_parameter("cloud_coverage", 0.44)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	sky.radiance_size = Sky.RADIANCE_SIZE_32

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.62, 0.70)
	env.ambient_light_energy = 0.8
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.glow_bloom = 0.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_light_color = horizon.lerp(top, 0.15)
	# Round 5 video review: the haze hid the ship, the title's best asset.
	env.fog_density = 0.0009
	env.fog_aerial_perspective = 0.25
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.1
	env.adjustment_saturation = 1.12
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color(1.0, 0.8, 0.58)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.shadow_bias = 0.05
	sun.directional_shadow_max_distance = 250.0
	add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, -sun_dir, Vector3.UP)

	var sea_mat := ShaderMaterial.new()
	sea_mat.shader = WATER_SHADER
	sea_mat.render_priority = -1
	sea_mat.set_shader_parameter("deep_color", Color(0.05, 0.28, 0.50))
	sea_mat.set_shader_parameter("shallow_color", Color(0.32, 0.78, 0.74))
	sea_mat.set_shader_parameter("far_color", horizon.lerp(Color(0.05, 0.28, 0.5), 0.55))
	var plane := PlaneMesh.new()
	plane.size = Vector2(3000, 3000)
	plane.subdivide_width = 160
	plane.subdivide_depth = 160
	plane.material = sea_mat
	var sea := MeshInstance3D.new()
	sea.name = "Sea"
	sea.mesh = plane
	add_child(sea)

	if ResourceLoader.exists(SHIP_MODEL):
		_ship = load(SHIP_MODEL).instantiate()
		_ship.name = "Pelicarn"
		add_child(_ship)
		var anim := _ship.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if anim and anim.has_animation("cruise"):
			anim.get_animation("cruise").loop_mode = Animation.LOOP_LINEAR
			anim.play("cruise")

	# A big island behind the ship and a little one off to the side.
	_island(Vector3(-230, 0, -330), 2.6, true)
	_island(Vector3(120, 0, -240), 1.2, false)
	_prop("floating_rock", Vector3(-60, 52, -70), 2.2, 0.4)
	_prop("floating_rock", Vector3(70, 64, -150), 1.6, 1.9)
	_prop("cloud_lump_large", Vector3(-110, 70, -160), 3.0, 0.0)
	_prop("cloud_lump_large", Vector3(120, 85, -260), 3.5, 1.2)
	_prop("cloud_lump_small", Vector3(30, 45, -60), 2.0, 2.2)

	_camera = Camera3D.new()
	_camera.fov = 52.0
	_camera.far = 3000.0
	add_child(_camera)
	_camera.make_current()
	_process(0.0)


func _prop(id: String, pos: Vector3, scale_by: float, yaw: float) -> Node3D:
	var path := "res://assets/props/%s.glb" % id
	if not ResourceLoader.exists(path):
		return null
	var n: Node3D = load(path).instantiate()
	add_child(n)
	n.position = pos
	n.scale = Vector3.ONE * scale_by
	n.rotation.y = yaw
	return n


func _island(center: Vector3, s: float, big: bool) -> void:
	_prop("cliff_block_grassy", center + Vector3(0, -2.0 * s, 0), 3.0 * s, 0.3)
	_prop("cliff_block_grassy", center + Vector3(22 * s, -4.5 * s, 10 * s), 2.0 * s, 1.4)
	if big:
		_prop("cliff_column_tall", center + Vector3(-24 * s, -1.0, 6 * s), 1.8 * s, 0.7)
		_prop("sea_stack", center + Vector3(36 * s, -1.0, 24 * s), 1.4 * s, 2.0)
	var top := center + Vector3(0, 23.0 * s, 0)
	_prop("tree_round_a", top + Vector3(-6 * s, 0, -4 * s), 1.3 * s, 0.4)
	_prop("tree_round_b", top + Vector3(7 * s, 0, 2 * s), 1.1 * s, 1.2)
	_prop("tree_round_c", top + Vector3(1 * s, 0, 8 * s), 1.2 * s, 2.0)
	_prop("rock_large_a", center + Vector3(-18 * s, -0.6, 22 * s), 1.8 * s, 0.8)
	_prop("rock_large_b", center + Vector3(12 * s, -0.6, 26 * s), 1.6 * s, 2.4)


# --- Menu ---------------------------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_ui)

	# Warm shade on the left so the menu reads over the sky.
	var grad := Gradient.new()
	grad.set_color(0, Color(0.10, 0.05, 0.02, 0.78))
	grad.set_color(1, Color(0.10, 0.05, 0.02, 0.0))
	grad.add_point(0.55, Color(0.10, 0.05, 0.02, 0.45))
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.width = 512
	gtex.height = 4
	var shade := TextureRect.new()
	shade.texture = gtex
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.anchor_bottom = 1.0
	shade.anchor_right = 0.55
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(shade)

	var column := VBoxContainer.new()
	_column = column
	column.anchor_top = 0.0
	column.anchor_bottom = 1.0
	column.offset_left = 110
	column.offset_top = 90
	column.offset_right = 760
	column.offset_bottom = -60
	column.add_theme_constant_override("separation", 0)
	_ui.add_child(column)

	var logo_tex: Texture2D = load(LOGO_IMAGE) if ResourceLoader.exists(LOGO_IMAGE) else null
	var logo_holder := Control.new()
	logo_holder.custom_minimum_size = Vector2(640, 150)
	column.add_child(logo_holder)
	if logo_tex:
		# The image carries the tagline ribbon, so the column starts higher and the label goes.
		column.offset_top = 52
		var logo_size := Vector2(LOGO_WIDTH, LOGO_WIDTH * logo_tex.get_height() / logo_tex.get_width())
		logo_holder.custom_minimum_size = logo_size
		var rect := TextureRect.new()
		rect.texture = logo_tex
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		rect.size = logo_size
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_logo = rect
	else:
		var label := Label.new()
		label.text = "PELICARN"
		label.add_theme_font_override("font", _fredoka(700))
		label.add_theme_font_size_override("font_size", 132)
		label.add_theme_color_override("font_color", Color(1.0, 0.87, 0.52))
		label.add_theme_color_override("font_outline_color", Color(0.24, 0.12, 0.04))
		label.add_theme_constant_override("outline_size", 26)
		label.add_theme_color_override("font_shadow_color", Color(0.08, 0.03, 0.0, 0.55))
		label.add_theme_constant_override("shadow_offset_x", 0)
		label.add_theme_constant_override("shadow_offset_y", 10)
		label.add_theme_constant_override("shadow_outline_size", 26)
		_logo = label
	logo_holder.add_child(_logo)

	var tagline := Label.new()
	tagline.text = "A flying rescue for wild things"
	tagline.add_theme_font_override("font", _fredoka(500))
	tagline.add_theme_font_size_override("font_size", 32)
	tagline.add_theme_color_override("font_color", Color(0.99, 0.94, 0.84))
	tagline.add_theme_color_override("font_outline_color", Color(0.24, 0.12, 0.04))
	tagline.add_theme_constant_override("outline_size", 10)
	tagline.position = Vector2(8, 0)
	tagline.visible = logo_tex == null
	column.add_child(tagline)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 48 if logo_tex == null else 26)
	column.add_child(gap)

	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 14)
	_menu.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_menu.custom_minimum_size = Vector2(400, 0)
	column.add_child(_menu)

	_continue = _menu_button("Continue", _on_continue)
	_menu_button("New game", func() -> void: _menus().open_slots("new"))
	_load = _menu_button("Load game", func() -> void: _menus().open_slots("load"))
	_menu_button("Play together", func() -> void: _menus().open_play_together())
	_menu_button("Achievements", func() -> void: _menus().open_achievements())
	_menu_button("Settings", func() -> void: _menus().open_settings())
	_menu_button("Credits", func() -> void: _menus().open_credits())
	_menu_button("Quit", func() -> void: get_tree().quit())

	var version := Label.new()
	version.text = VERSION
	version.theme_type_variation = "MutedLabel"
	version.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02))
	version.add_theme_constant_override("outline_size", 6)
	version.anchor_top = 1.0
	version.anchor_bottom = 1.0
	version.offset_left = 24
	version.offset_top = -44
	_ui.add_child(version)

	var hint := Label.new()
	hint.text = "Mouse, keyboard or controller"
	hint.theme_type_variation = "MutedLabel"
	hint.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02))
	hint.add_theme_constant_override("outline_size", 6)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.anchor_left = 1.0
	hint.anchor_right = 1.0
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = -500
	hint.offset_right = -24
	hint.offset_top = -44
	_ui.add_child(hint)

	_refresh_menu()
	_intro()


func _fredoka(weight: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = load("res://assets/fonts/Fredoka.ttf")
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return f


func _menu_button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = "BigButton"
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(400, 0)
	b.pressed.connect(func() -> void:
		_last_focus = b
		on_press.call())
	_menu.add_child(b)
	return b


func _menus() -> Node:
	return get_node("/root/Menus")


func _refresh_menu() -> void:
	var latest: int = SaveGame.latest_slot()
	_continue.visible = latest > 0
	if latest > 0:
		var info: Dictionary = SaveGame.slot_info(latest)
		_continue.text = "Continue   ·   day %d" % info.day
	_load.disabled = latest == 0
	_load.focus_mode = Control.FOCUS_NONE if latest == 0 else Control.FOCUS_ALL
	_grab_default_focus.call_deferred()


func _grab_default_focus() -> void:
	if is_instance_valid(_last_focus) and _last_focus.is_visible_in_tree() and not _last_focus.disabled:
		_last_focus.grab_focus()
	else:
		for b in _menu.get_children():
			if b.is_visible_in_tree() and not b.disabled:
				b.grab_focus()
				return


func _intro() -> void:
	var i := 0
	for b in _menu.get_children():
		b.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_interval(0.35 + i * 0.07)
		tw.tween_property(b, "modulate:a", 1.0, 0.35)
		i += 1


func _on_continue() -> void:
	var latest: int = SaveGame.latest_slot()
	if latest > 0:
		SaveGame.load_slot(latest)


func _on_menus_changed() -> void:
	_column.visible = not _menus().is_open()
	if _column.visible:
		_refresh_menu()
