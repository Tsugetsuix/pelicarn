extends PanelContainer
## The field notebook (Tab), UI overhaul: a two-page spread instead of a wall
## of text.
## - Left page: "Today" (goal, day, supplies, reputation and rank), tabs per
##   sea, and a grid of species tiles (found ones by name with four need
##   dots, unfound ones as "?").
## - Right page: the chosen species: where it lives, what it is like, and its
##   four needs as icon rows (known, field note, or unknown).
## Opened and closed by the HUD (open() / close()).

const NEED_ICONS := {"food": "food", "nook": "nook", "basin": "water", "lamp": "sleep"}

var _today: VBoxContainer
var _goal: Label
var _stats: Label
var _tabs: HBoxContainer
var _grid: GridContainer
var _page: VBoxContainer
var _sea := ""
var _selected := ""
var _icons := {}
var _foot: Label
var _spread := HBoxContainer.new()
var _photos := preload("res://scripts/ui/photo_page.gd").new()
var _album_button := HudStyle.paper_button("Photos",17)


func _ready() -> void:
	add_theme_stylebox_override("panel", HudStyle.page_style(22))
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_photos)
	_photos.hide()
	_photos.closed.connect(_show_notes)
	var spread := _spread
	spread.add_theme_constant_override("separation", 0)
	add_child(spread)

	# Left page.
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.15
	left.add_theme_constant_override("separation", 10)
	spread.add_child(left)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	left.add_child(head)
	head.add_child(HudIcon.make("notebook", 30))
	head.add_child(HudStyle.ink_label("Field notebook", 28, true))
	_album_button.pressed.connect(_show_photos)
	head.add_child(_album_button)
	_today = VBoxContainer.new()
	_today.add_theme_constant_override("separation", 2)
	left.add_child(_today)
	_goal = HudStyle.ink_label("", 17)
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal.custom_minimum_size = Vector2(560, 0)
	_today.add_child(_goal)
	_stats = HudStyle.ink_label("", 15, false, HudStyle.INK_MUTED)
	_today.add_child(_stats)
	left.add_child(_rule())
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	left.add_child(_tabs)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_grid)
	_foot = HudStyle.ink_label("Tab or Esc to close", 14, false, HudStyle.INK_MUTED)
	left.add_child(_foot)

	# Spine.
	var spine := ColorRect.new()
	spine.color = Color(HudStyle.LEATHER, 0.35)
	spine.custom_minimum_size = Vector2(3, 0)
	var spine_box := MarginContainer.new()
	spine_box.add_theme_constant_override("margin_left", 22)
	spine_box.add_theme_constant_override("margin_right", 22)
	spine_box.add_child(spine)
	spread.add_child(spine_box)

	# Right page.
	_page = VBoxContainer.new()
	_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page.add_theme_constant_override("separation", 10)
	spread.add_child(_page)


func _rule() -> Control:
	var r := ColorRect.new()
	r.color = Color(HudStyle.INK, 0.15)
	r.custom_minimum_size = Vector2(0, 2)
	return r


func _show_photos() -> void:
	_spread.hide()
	_photos.open()

func _show_notes() -> void:
	_spread.show()
	_album_button.grab_focus()

func open() -> void:
	_photos.hide()
	_spread.show()
	_fill_today()
	# Round 5 video review: open on the animal you're caring for.
	var patient_id := current_patient_species()
	if patient_id != "":
		_selected = patient_id
		_sea = Progress.sea_of(patient_id)
	if _sea == "":
		_sea = _current_sea()
	_fill_tabs()
	_fill_grid()
	if _selected == "" or not Archive.is_discovered(_selected):
		var found: Array = _ids_of(_sea).filter(func(id): return Archive.is_discovered(id))
		_selected = found[0] if not found.is_empty() else ""
	_fill_page()
	_foot.text = HudStyle.keys_plain("{open_archive} or {back} to close" + (
		"    {tab_prev} / {tab_next} seas & photos    {look} scroll" if HudStyle.using_gamepad() else ""))
	HudStyle.open_anim(self)
	_pad_focus(_selected)


## Controller: shoulder buttons turn to the next sea's page, the right stick
## scrolls the species list.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _photos.visible and (event.is_action_pressed("ui_release_mouse") or event.is_action_pressed("ui_cancel")):
		_photos.step_back()
		get_viewport().set_input_as_handled()
		return
	var dir := 0
	if InputMap.has_action("tab_prev") and event.is_action_pressed("tab_prev"):
		dir = -1
	elif InputMap.has_action("tab_next") and event.is_action_pressed("tab_next"):
		dir = 1
	if dir == 0:
		return
	var seas: Array = IslandsDB.SEA_ORDER
	get_viewport().set_input_as_handled()
	if _photos.visible:
		_photos.turn(dir)
		return
	var at := seas.find(_sea) + dir
	if at < 0 or at == seas.size():
		_show_photos()
		return
	_sea = seas[at]
	_fill_tabs()
	_fill_grid()
	var found: Array = _ids_of(_sea).filter(func(id): return Archive.is_discovered(id))
	_pad_focus(found[0] if not found.is_empty() else "")


func _process(delta: float) -> void:
	if not visible or _photos.visible or not InputMap.has_action("look_up"):
		return
	var v := Input.get_axis("look_up", "look_down")
	if absf(v) > 0.2:
		var scroll := _grid.get_parent() as ScrollContainer
		if scroll:
			scroll.scroll_vertical += int(v * 900.0 * delta)


## With a controller: focus a species tile (or the first tile) after the
## grid is rebuilt.
func _pad_focus(id: String) -> void:
	if not HudStyle.using_gamepad():
		return
	await get_tree().process_frame
	if not visible or _photos.visible:
		return
	var pick: Control = null
	for c in _grid.get_children():
		if c.is_queued_for_deletion():
			continue
		if pick == null or str(c.get_meta("species", "")) == id:
			pick = c
			if str(c.get_meta("species", "")) == id:
				break
	if pick:
		pick.grab_focus()


func close() -> void:
	visible = false


## The species the notebook opens on: what this machine's player carries,
## else the newest patient in care (the least recovered one), else "" (keep
## the last page). Only species already in the notebook count.
func current_patient_species() -> String:
	var net := get_node_or_null("/root/Net")
	var me: Node = net.local_player() if net else null
	var held := Held.of(me)
	if held and held.is_in_group("creature") and Archive.is_discovered(str(held.get("species_id"))):
		return str(held.get("species_id"))
	var best: Node = null
	for c in get_tree().get_nodes_in_group("creature"):
		if c.is_queued_for_deletion() or c.get("enclosure") == null or int(c.get("state")) != 1:
			continue
		if not Archive.is_discovered(str(c.get("species_id"))):
			continue
		if best == null or float(c.get("recovery")) < float(best.get("recovery")):
			best = c
	return str(best.get("species_id")) if best else ""


func _current_sea() -> String:
	var ship := get_tree().get_first_node_in_group("ship")
	if ship and ship.get("current_anchor"):
		return str(ship.current_anchor.get("sea_id"))
	return IslandsDB.SEA_ORDER[0]


func _ids_of(sea_id: String) -> Array:
	return Progress.species_in_sea(sea_id)


func _fill_today() -> void:
	_goal.text = Goals.current(get_tree())
	var flock := get_tree().get_first_node_in_group("guide_flock")
	if flock and flock.note() != "":
		_goal.text += "\n" + flock.note()
	var next := UpgradesDB.next_rank(Progress.reputation)
	_stats.text = "Day %d    ·    %d supplies    ·    %s, reputation %d%s    ·    %d of %d species    ·    %d helped home" % [
		GameClock.day, Progress.supplies, UpgradesDB.rank_for(Progress.reputation), Progress.reputation,
		"" if next.is_empty() else " (%s at %d)" % [next[1], next[0]],
		Progress.discovered_count(), SpeciesDB.all_ids().size(), Progress.released_count()]
	var rest := get_node_or_null("/root/Restoration")
	if rest and rest.mended_total() > 0:
		_stats.text += "    ·    %d of %d islands thriving" % [rest.thriving_count(), RestoreDB.SITES.size()]


func _fill_tabs() -> void:
	for c in _tabs.get_children():
		c.queue_free()
	for sea_id in IslandsDB.SEA_ORDER:
		var sea: Dictionary = UpgradesDB.SEAS[sea_id]
		var open := Progress.can_enter_sea(sea_id)
		var label := "%s  %d/%d" % [str(sea.name).replace(" Sea", ""), Progress.discovered_count(sea_id), _ids_of(sea_id).size()]
		var b := HudStyle.paper_button(label if open or Progress.discovered_count(sea_id) > 0 else "?  " + label.get_slice("  ", 1), 15)
		b.toggle_mode = true
		b.button_pressed = sea_id == _sea
		b.tooltip_text = str(sea.name) + ("" if open else " (not open yet)")
		var id: String = sea_id
		b.pressed.connect(func() -> void:
			_sea = id
			_fill_tabs()
			_fill_grid()
			_pad_focus(""))
		_tabs.add_child(b)


func _fill_grid() -> void:
	for c in _grid.get_children():
		c.queue_free()
	for id in _ids_of(_sea):
		_grid.add_child(_tile(id))


func _tile(id: String) -> Control:
	var found := Archive.is_discovered(id)
	var b := Button.new()
	b.set_meta("species", id)
	b.custom_minimum_size = Vector2(138, 66)
	b.focus_mode = Control.FOCUS_ALL
	b.clip_text = true
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.35) if found else Color(HudStyle.PAPER_DARK, 0.45)
	sb.set_corner_radius_all(6)
	sb.border_color = Color(HudStyle.INK, 0.25 if found else 0.12)
	sb.set_border_width_all(1)
	if id == _selected:
		sb.border_color = HudStyle.BRASS_INK
		sb.set_border_width_all(2)
	var hover := sb.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#f7e2b0")
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hover if found else sb)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("focus", hover)
	b.add_theme_stylebox_override("disabled", sb)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 8
	box.offset_right = -6
	box.offset_top = 6
	box.add_theme_constant_override("separation", 4)
	b.add_child(box)
	var sp := SpeciesDB.get_species(id)
	var name := HudStyle.ink_label(str(sp.get("name", id)) if found else "?", 14, true,
		HudStyle.INK if found else Color(HudStyle.INK_MUTED, 0.7))
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.custom_minimum_size = Vector2(120, 0)
	name.max_lines_visible = 2
	box.add_child(name)
	if found:
		var dots := HBoxContainer.new()
		dots.add_theme_constant_override("separation", 3)
		dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for need_id in SpeciesDB.need_ids(id):
			var d := ColorRect.new()
			d.custom_minimum_size = Vector2(16, 5)
			d.mouse_filter = Control.MOUSE_FILTER_IGNORE
			d.color = HudStyle.VERDIGRIS if Archive.knows(id, need_id) else (
				Color(HudStyle.BRASS_INK, 0.8) if Archive.has_note(id, need_id) else Color(HudStyle.INK, 0.15))
			dots.add_child(d)
		box.add_child(dots)
		var sel: String = id
		b.pressed.connect(func() -> void:
			_selected = sel
			_fill_grid()
			_fill_page()
			_pad_focus(sel))
	else:
		b.disabled = true
		b.tooltip_text = "Not found yet"
	return b


func _fill_page() -> void:
	for c in _page.get_children():
		c.queue_free()
	if _selected == "":
		var empty := HudStyle.ink_label("No one on this page yet.", 22, true, HudStyle.INK_MUTED)
		_page.add_child(empty)
		var how := HudStyle.ink_label("Get close to wild animals to note them down. Stay quiet and watch them eat, rest, bathe and sleep to fill their pages.", 17, false, HudStyle.INK_MUTED)
		how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		how.custom_minimum_size = Vector2(420, 0)
		_page.add_child(how)
		return
	var id := _selected
	var sp := SpeciesDB.get_species(id)
	_page.add_child(HudStyle.ink_label(str(sp.get("name", id)), 30, true))
	var where: Array = IslandsDB.islands_of(id).map(func(i): return _island_name(i))
	var rescues := int(Archive.data.get(id, {}).get("rescues", 0))
	var sub := HudStyle.ink_label("%s    ·    %s%s" % [", ".join(where) if not where.is_empty() else "?",
		str(sp.get("rarity", "")).capitalize(), ("    ·    helped home %d" % rescues) if rescues > 0 else ""], 15, false, HudStyle.INK_MUTED)
	_page.add_child(sub)
	var intro := HudStyle.ink_label(str(sp.get("intro", "")), 18)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size = Vector2(420, 0)
	_page.add_child(intro)
	_page.add_child(_rule())
	for need_id in SpeciesDB.need_ids(id):
		_page.add_child(_need_row(id, need_id))


func _need_row(id: String, need_id: String) -> Control:
	var n := SpeciesDB.need(id, need_id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var known := Archive.knows(id, need_id)
	var noted := Archive.has_note(id, need_id)
	var icon := TextureRect.new()
	icon.texture = _icon(str(NEED_ICONS.get(str(n.get("setting", "")), "sparkle")))
	icon.custom_minimum_size = Vector2(44, 44)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.modulate = Color.WHITE if known or noted else Color(1, 1, 1, 0.35)
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(icon)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var state := "Known" if known else ("Field note, not tried yet" if noted else "Not seen yet")
	var head := HudStyle.ink_label("%s  ·  %s" % [str(n.get("label", need_id)), state], 15, true,
		HudStyle.VERDIGRIS if known else (HudStyle.BRASS_INK if noted else HudStyle.INK_MUTED))
	col.add_child(head)
	var text := str(n.get("archive", "")) if known else (str(n.get("clue", "")) if str(n.get("clue", "")) != "" else str(n.get("archive", ""))) if noted else "Watch a wild one to find out."
	var body := HudStyle.ink_label(text, 16, false, HudStyle.INK if known or noted else Color(HudStyle.INK_MUTED, 0.8))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(360, 0)
	col.add_child(body)
	return row


func _icon(name: String) -> Texture2D:
	if not _icons.has(name):
		var path := "res://assets/ui/care_icons/%s.png" % name
		_icons[name] = load(path) if ResourceLoader.exists(path) else null
	return _icons[name]


func _island_name(island_id: String) -> String:
	var ship := get_tree().get_first_node_in_group("ship")
	var a: Node = ship.find_anchor(island_id) if ship else null
	return a.island_name if a else island_id.capitalize()
