extends Control
## Big, quiet moments instead of sentences (UI overhaul):
## - arriving at an island: its name as a large title for a few seconds,
## - casting off for one: "Bound for ...",
## - sleeping: the screen goes dark and opens on "Day N" with the morning.
## The HUD hands it the messages it replaces (consumes()).

var _veil: ColorRect
var _title_box: VBoxContainer
var _over: Label
var _title: Label
var _under: Label
var _tween: Tween
var _veil_tween: Tween
var _first_shown := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil = ColorRect.new()
	_veil.color = Color(0.03, 0.02, 0.04)
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.visible = false
	add_child(_veil)
	_title_box = VBoxContainer.new()
	_title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_box.add_theme_constant_override("separation", 0)
	_title_box.visible = false
	add_child(_title_box)
	_over = HudStyle.bare_label("", 17, true, HudStyle.GOLD)
	_over.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_box.add_child(_over)
	_title = HudStyle.bare_label("", 40, true)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_box.add_child(_title)
	_under = HudStyle.bare_label("", 18, false, Color(1, 0.95, 0.85, 0.9))
	_under.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_box.add_child(_under)
	_hook_ship.call_deferred()


func _hook_ship() -> void:
	await get_tree().process_frame
	var ship := get_tree().get_first_node_in_group("ship")
	if ship == null:
		return
	ship.voyage_started.connect(func(to: Node3D) -> void:
		if to != null:
			title("BOUND FOR", str(to.get("island_name")), "", 1.6))
	# A first look: where you are, once the world has settled.
	await get_tree().create_timer(1.6).timeout
	if not _first_shown and ship.get("current_anchor") != null and not _ui_open():
		_arrive(ship.current_anchor)


func _arrive(anchor: Node) -> void:
	_first_shown = true
	var sea: Dictionary = UpgradesDB.SEAS.get(str(anchor.get("sea_id")), {})
	title(str(sea.get("name", "")).to_upper(), str(anchor.get("island_name")), "", 2.0)


## Takes over messages that a moment shows better. Returns true if it did.
func consumes(text: String) -> bool:
	if text.begins_with("Welcome to "):
		var ship := get_tree().get_first_node_in_group("ship")
		if ship and ship.get("current_anchor"):
			_arrive(ship.current_anchor)
		return true
	if text.begins_with("You sleep in the hammock"):
		sleep()
		return true
	if text.begins_with("Pelicarn lifts off for"):
		return true
	return false


## A big title in the upper middle: small line over it, the title, a line under.
func title(over: String, big: String, under := "", seconds := 3.0) -> void:
	_over.text = over
	_over.visible = over != ""
	_title.text = big
	_under.text = under
	_under.visible = under != ""
	_title_box.reset_size()
	var vp := get_viewport_rect().size
	_title_box.size.x = vp.x
	_title_box.position = Vector2(0, vp.y * 0.14)
	if _tween and _tween.is_valid():
		_tween.kill()
	_title_box.visible = true
	_title_box.modulate.a = 0.0
	_title.pivot_offset = Vector2(vp.x * 0.5, 30)
	_title.scale = Vector2.ONE * 0.96
	_tween = create_tween()
	_tween.tween_property(_title_box, "modulate:a", 1.0, 0.5).set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_property(_title, "scale", Vector2.ONE, 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(seconds)
	_tween.tween_property(_title_box, "modulate:a", 0.0, 0.6).set_trans(Tween.TRANS_SINE)
	_tween.tween_callback(func() -> void: _title_box.visible = false)


## Eyes close, eyes open: the screen is dark and opens on the new day.
func sleep() -> void:
	if _veil_tween and _veil_tween.is_valid():
		_veil_tween.kill()
	_veil.visible = true
	_veil.modulate.a = 1.0
	_veil_tween = create_tween()
	_veil_tween.tween_interval(0.5)
	_veil_tween.tween_property(_veil, "modulate:a", 0.0, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_veil_tween.tween_callback(func() -> void: _veil.visible = false)
	title("MORNING", "Day %d" % GameClock.day, "", 1.2)


## Where the big title is on screen, or an empty rect when none shows.
func title_rect() -> Rect2:
	if not _title_box.visible:
		return Rect2()
	return Rect2(_title_box.position, _title_box.size)


func is_busy() -> bool:
	return _title_box.visible or _veil.visible


func _ui_open() -> bool:
	var ev := get_node_or_null("/root/Events")
	return ev != null and ev.ui_open
