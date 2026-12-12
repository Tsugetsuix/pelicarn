extends CanvasLayer
## On-screen UI: clock, supplies and reputation, interaction prompt,
## location, messages, dialogue box, the archive screen (Tab), the world
## map (at the helm) and the workshop (at Nell's workbench).

const MESSAGE_SECONDS := 6.0
const MAX_MESSAGES := 4

@onready var clock_label: Label = $Clock
@onready var prompt_label: Label = $Prompt
@onready var location_label: Label = $Location

@onready var _full_controls: String = $Controls.text
var _messages: VBoxContainer
var _dialogue_panel: PanelContainer
var _dialogue_speaker: Label
var _dialogue_text: Label
var _dialogue_lines: Array = []
var _archive_panel: PanelContainer
var _archive_text: RichTextLabel
var _goal_label: Label
var _map_panel: PanelContainer
var _map_list: VBoxContainer
var _counters_label: Label
var _workshop_panel: PanelContainer
var _workshop_list: VBoxContainer
var _options_panel: PanelContainer
var _options_list: VBoxContainer


func _ready() -> void:
	prompt_label.text = ""
	_style_prompt()
	location_label.text = ""
	_build_goal()
	_build_messages()
	_build_dialogue()
	_build_archive()
	_build_map()
	_build_counters()
	_build_workshop()
	Events.map_requested.connect(_open_map)
	Events.workshop_requested.connect(_open_workshop)
	_build_options()
	Events.options_requested.connect(open_options)
	Events.ending_reached.connect(_on_ending)
	Progress.changed.connect(func() -> void:
		if _workshop_panel.visible:
			_fill_workshop())
	Events.message.connect(_on_message)
	Events.dialogue_requested.connect(_on_dialogue)
	# Follow the player this machine controls (co-op: Net says which one).
	await get_tree().process_frame
	var net := get_node_or_null("/root/Net")
	_follow_player(net.local_player() if net else get_tree().get_first_node_in_group("player"))
	if net:
		net.local_player_changed.connect(_follow_player)
	var ship := get_tree().get_first_node_in_group("ship")
	if ship:
		ship.player_boarded.connect(func(p: Node3D) -> void:
			if p == _player:
				location_label.text = "Aboard Pelicarn")
		ship.player_left.connect(func(p: Node3D) -> void:
			if p == _player:
				location_label.text = "")


var _player: Node3D = null


## Shows the prompt of this player (co-op: the local one changes on joining).
func _follow_player(p: Node3D) -> void:
	if _player and is_instance_valid(_player) and _player.prompt_changed.is_connected(_set_prompt):
		_player.prompt_changed.disconnect(_set_prompt)
	_player = p
	_set_prompt("")
	if p:
		p.prompt_changed.connect(_set_prompt)


func _process(_delta: float) -> void:
	clock_label.text = GameClock.describe() + ("  (night)" if GameClock.is_night() else "")
	var show_world := not (_map_panel.visible or _archive_panel.visible or _workshop_panel.visible)
	for widget in [clock_label, _counters_label, _goal_label, location_label, _messages, $Controls]:
		widget.visible = show_world
	prompt_label.visible = not Events.ui_open
	_goal_label.text = "Goal: " + Goals.current(get_tree())
	_counters_label.text = "Supplies: %d    Reputation: %d (%s)    Helped home: %d of %d%s" % [
		Progress.supplies, Progress.reputation, UpgradesDB.rank_for(Progress.reputation),
		Progress.released_count(), SpeciesDB.all_ids().size(), "    Archive complete!" if Progress.completed else ""]


func _input(event: InputEvent) -> void:
	if _dialogue_panel.visible:
		if event.is_action_pressed("interact") or event.is_action_pressed("jump") \
				or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			_next_line()
			get_viewport().set_input_as_handled()
		return
	if _map_panel.visible:
		if event.is_action_pressed("ui_release_mouse") or event.is_action_pressed("open_archive"):
			_close_map()
			get_viewport().set_input_as_handled()
		return
	if _options_panel.visible:
		if event.is_action_pressed("ui_release_mouse") or event.is_action_pressed("open_archive") \
				or event.is_action_pressed("interact"):
			close_options()
			get_viewport().set_input_as_handled()
		return
	if _workshop_panel.visible:
		if event.is_action_pressed("ui_release_mouse") or event.is_action_pressed("open_archive") \
				or event.is_action_pressed("interact"):
			_close_workshop()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("open_archive"):
		_toggle_archive()
		get_viewport().set_input_as_handled()
	elif _archive_panel.visible and event.is_action_pressed("ui_release_mouse"):
		_toggle_archive()
		get_viewport().set_input_as_handled()


# --- Goal -------------------------------------------------------------------

func _fit_goal() -> void:
	var compact := get_viewport().get_visible_rect().size.x < 1220
	$Controls.text = "WASD move   E interact   Tab archive   V camera   Shift sprint   Space jump   Esc mouse" if compact else _full_controls
	_goal_label.add_theme_font_size_override("font_size", 18 if compact else 22)
	var half_width := clampf(get_viewport().get_visible_rect().size.x * 0.5 - 290, 145, 420)
	_goal_label.offset_left = -half_width
	_goal_label.offset_right = half_width


func _build_goal() -> void:
	_goal_label = _make_label("", 22)
	_goal_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.55))
	_goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_goal_label.anchor_left = 0.5
	_goal_label.anchor_right = 0.5
	_fit_goal()
	get_viewport().size_changed.connect(_fit_goal)
	_goal_label.offset_top = 14
	add_child(_goal_label)


# --- Messages ---------------------------------------------------------------

func _build_messages() -> void:
	_messages = VBoxContainer.new()
	_messages.position = Vector2(20, 110)
	_messages.custom_minimum_size = Vector2(700, 0)
	add_child(_messages)


func _on_message(text: String) -> void:
	var l := _make_label(text, 20)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(700, 0)
	_messages.add_child(l)
	while _messages.get_child_count() > MAX_MESSAGES:
		_messages.get_child(0).free()
	var tween := l.create_tween()
	tween.tween_interval(MESSAGE_SECONDS)
	tween.tween_property(l, "modulate:a", 0.0, 1.0)
	tween.tween_callback(l.queue_free)


# --- Dialogue ---------------------------------------------------------------

func _build_dialogue() -> void:
	_dialogue_panel = _make_panel()
	_dialogue_panel.anchor_left = 0.5
	_dialogue_panel.anchor_right = 0.5
	_dialogue_panel.anchor_top = 1.0
	_dialogue_panel.anchor_bottom = 1.0
	_dialogue_panel.offset_left = -450
	_dialogue_panel.offset_right = 450
	_dialogue_panel.offset_top = -260
	_dialogue_panel.offset_bottom = -70
	var box := VBoxContainer.new()
	_dialogue_panel.add_child(box)
	_dialogue_speaker = _make_label("", 24)
	_dialogue_speaker.add_theme_color_override("font_color", Color(1.0, 0.8, 0.4))
	box.add_child(_dialogue_speaker)
	_dialogue_text = _make_label("", 22)
	_dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_dialogue_text)
	var hint := _make_label("E to continue", 16)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.modulate = Color(1, 1, 1, 0.6)
	box.add_child(hint)
	_dialogue_panel.visible = false
	add_child(_dialogue_panel)


func _on_dialogue(speaker: String, lines: Array) -> void:
	_dialogue_lines = lines.duplicate()
	_dialogue_speaker.text = speaker
	_dialogue_panel.visible = true
	_archive_panel.visible = false
	Events.ui_open = true
	_next_line()


func _next_line() -> void:
	if _dialogue_lines.is_empty():
		_dialogue_panel.visible = false
		Events.ui_open = false
		return
	_dialogue_text.text = str(_dialogue_lines.pop_front())


func is_dialogue_open() -> bool:
	return _dialogue_panel.visible


# --- Archive screen ---------------------------------------------------------

func _build_archive() -> void:
	_archive_panel = _make_panel()
	_archive_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_archive_panel.offset_left = 200
	_archive_panel.offset_right = -200
	_archive_panel.offset_top = 80
	_archive_panel.offset_bottom = -80
	_archive_text = RichTextLabel.new()
	_archive_text.bbcode_enabled = true
	_archive_text.add_theme_font_size_override("normal_font_size", 20)
	_archive_text.add_theme_font_size_override("bold_font_size", 26)
	_archive_panel.add_child(_archive_text)
	_archive_panel.visible = false
	add_child(_archive_panel)


func _toggle_archive() -> void:
	_archive_panel.visible = not _archive_panel.visible
	Events.ui_open = _archive_panel.visible
	if _archive_panel.visible:
		_archive_text.text = _archive_bbcode()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _archive_bbcode() -> String:
	var t := "[b]Pelicarn Archive[/b]   %d of %d species registered, %d helped home" % [Archive.species_seen().size(), SpeciesDB.all_ids().size(), Progress.released_count()] + "\n[color=#bbbbbb]Scroll to read more. Tab or Esc to close[/color]\n"
	t += "Seas: "
	for sea_id in IslandsDB.SEA_ORDER:
		var sea: Dictionary = UpgradesDB.SEAS[sea_id]
		var mark := "charted" if sea_id in Progress.charted else ("open" if Progress.can_enter_sea(sea_id) else "locked")
		t += "%s %d/%d (%s)   " % [sea.name, Progress.released_count(sea_id), Progress.species_in_sea(sea_id).size(), mark]
	var next := UpgradesDB.next_rank(Progress.reputation)
	t += "\nHonours: [b]%s[/b]%s\n\n" % [UpgradesDB.rank_for(Progress.reputation), "" if next.is_empty() else "   (next: %s at reputation %d)" % [next[1], next[0]]]
	var seen := Archive.species_seen()
	if seen.is_empty():
		return t + "No species registered yet. Bring a rescued creature to the archivist."
	for id in seen:
		var sp := SpeciesDB.get_species(id)
		t += "[b]%s[/b]   [color=#bbbbbb](released: %d)[/color]\n%s\n\n" % [sp.name, Archive.data[id].rescues, sp.intro]
		for need_id in SpeciesDB.need_ids(id):
			var n := SpeciesDB.need(id, need_id)
			if Archive.knows(id, need_id):
				t += "[color=#9be37a]Known[/color]  %s: %s\n" % [n.label, n.archive]
			elif Archive.has_note(id, need_id):
				t += "[color=#f0c060]Field note[/color]  %s: %s [i](not tried yet)[/i]\n" % [n.label, n.clue]
			else:
				t += "[color=#888888]Unknown[/color]  %s: ???\n" % n.label
		t += "\n"
	return t


# --- World map --------------------------------------------------------------

func _build_map() -> void:
	_map_panel = _make_panel()
	_map_panel.anchor_left = 0.5
	_map_panel.anchor_right = 0.5
	_map_panel.anchor_top = 0.5
	_map_panel.anchor_bottom = 0.5
	_map_panel.offset_left = -380
	_map_panel.offset_right = 380
	_map_panel.offset_top = -230
	_map_panel.offset_bottom = 230
	_map_list = VBoxContainer.new()
	_map_list.add_theme_constant_override("separation", 12)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_map_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_panel.add_child(scroll)
	scroll.add_child(_map_list)
	_map_panel.visible = false
	add_child(_map_panel)


func _open_map() -> void:
	var ship := get_tree().get_first_node_in_group("ship")
	if ship == null or ship.traveling:
		return
	for child in _map_list.get_children():
		child.queue_free()
	_map_list.get_parent().scroll_vertical = 0
	var title := _make_label("World map   ·   Scroll for more destinations", 23)
	title.add_theme_color_override("font_color", Color(1.0, 0.8, 0.4))
	_map_list.add_child(title)
	var lookout := Progress.is_built("crows_nest")
	var sorted: Array = ship.anchors()
	sorted.sort_custom(func(x, y): return IslandsDB.SEA_ORDER.find(x.sea_id) < IslandsDB.SEA_ORDER.find(y.sea_id))
	var last_sea := ""
	for a in sorted:
		if a.sea_id != last_sea:
			last_sea = a.sea_id
			var sea: Dictionary = UpgradesDB.SEAS.get(last_sea, {})
			var header := _make_label(sea.get("name", last_sea), 22)
			header.add_theme_color_override("font_color", Color(0.6, 0.85, 1.0) if Progress.can_enter_sea(last_sea) else Color(0.6, 0.6, 0.6))
			_map_list.add_child(header)
		var spotted := "  [Injured creature spotted!]" if lookout and a.has_injured_creature() else ""
		if a == ship.current_anchor:
			_map_list.add_child(_make_label("%s  (you are here)%s" % [a.island_name, spotted], 20))
			continue
		var b := Button.new()
		b.text = "Fly to %s%s" % [a.island_name, spotted]
		b.add_theme_font_size_override("font_size", 22)
		if not a.is_reachable():
			b.disabled = true
			b.text = "%s  (locked)" % a.island_name
			b.tooltip_text = a.locked_reason()
		b.pressed.connect(func() -> void:
			_close_map()
			ship.travel_to(a))
		_map_list.add_child(b)
		if not a.is_reachable():
			var r := _make_label(a.locked_reason(), 18)
			r.add_theme_color_override("font_color", Color(1.0, 0.6, 0.5))
			_map_list.add_child(r)
		elif a.description != "" or Progress.is_built("map_room"):
			var text: String = a.description
			if Progress.is_built("map_room"):
				var ids: Array = IslandsDB.species_of_island(a.island_id)
				var missing := ids.filter(func(id): return not Archive.is_registered(id)).size()
				text += ("  Juno's chart: %d species here not yet in the archive." % missing) if missing > 0 else "  Juno's chart: every species here is in the archive."
			var d := _make_label(text, 18)
			d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d.modulate = Color(1, 1, 1, 0.8)
			_map_list.add_child(d)
	var hint := _make_label("Click an island to fly there. Esc to close.", 16)
	hint.modulate = Color(1, 1, 1, 0.6)
	_map_list.add_child(hint)
	_map_panel.visible = true
	Events.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_map() -> void:
	_map_panel.visible = false
	Events.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# --- Supplies and reputation ------------------------------------------------

func _build_counters() -> void:
	_counters_label = _make_label("", 20)
	_counters_label.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0))
	_counters_label.position = Vector2(20, 52)
	add_child(_counters_label)


# --- Workshop (Nell's workbench) ---------------------------------------------

func _build_workshop() -> void:
	_workshop_panel = _make_panel()
	_workshop_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_workshop_panel.anchor_left = 0.1
	_workshop_panel.anchor_right = 0.9
	_workshop_panel.offset_top = 70
	_workshop_panel.offset_bottom = -70
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_workshop_panel.add_child(scroll)
	_workshop_list = VBoxContainer.new()
	_workshop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_workshop_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_workshop_list)
	_workshop_panel.visible = false
	add_child(_workshop_panel)


func _open_workshop() -> void:
	_fill_workshop()
	_workshop_panel.visible = true
	_archive_panel.visible = false
	Events.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_workshop() -> void:
	_workshop_panel.visible = false
	Events.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _fill_workshop() -> void:
	for child in _workshop_list.get_children():
		child.queue_free()
	var title := _make_label("Workshop", 26)
	title.add_theme_color_override("font_color", Color(1.0, 0.8, 0.4))
	_workshop_list.add_child(title)
	_workshop_list.add_child(_make_label("You have %d supplies and %d reputation." % [Progress.supplies, Progress.reputation], 18))
	var section := ""
	for u in UpgradesDB.UPGRADES:
		var this_section: String = "Rescue tools" if u.get("kind", "") == "tool" else "Ship"
		if this_section != section:
			section = this_section
			var header := _make_label(section, 22)
			header.add_theme_color_override("font_color", Color(0.6, 0.85, 1.0))
			_workshop_list.add_child(header)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var b := Button.new()
		b.custom_minimum_size = Vector2(300, 0)
		b.add_theme_font_size_override("font_size", 20)
		var why := Progress.why_not(u.id)
		if why == "":
			b.text = "Build %s (%d supplies)" % [u.name, u.supplies]
			var id: String = u.id
			b.pressed.connect(func() -> void: Progress.build(id))
		else:
			b.text = u.name
			b.disabled = true
		row.add_child(b)
		var status := _make_label(why if why != "" else "Ready to build", 18)
		status.add_theme_color_override("font_color",
			Color(0.6, 0.9, 0.5) if why == "" or why == "Built" else Color(1.0, 0.75, 0.5))
		row.add_child(status)
		_workshop_list.add_child(row)
		var d := _make_label(u.text, 16)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.modulate = Color(1, 1, 1, 0.75)
		_workshop_list.add_child(d)
	var hint := _make_label("Earn supplies from releases, crew jobs and daily gathering. Esc to close.", 16)
	hint.modulate = Color(1, 1, 1, 0.6)
	_workshop_list.add_child(hint)


# --- Care option picker (food crate, nook, basin, lamp) ----------------------

const OPTION_TITLES := {"food": "Food crate: what goes in the bowl?", "nook": "Nook: where does it rest?",
	"basin": "Basin: what goes in it?", "lamp": "Lamp: when is the space dim?"}


func _build_options() -> void:
	_options_panel = _make_panel()
	_options_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_options_panel.offset_left = 330
	_options_panel.offset_right = -330
	_options_panel.offset_top = 90
	_options_panel.offset_bottom = -90
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_options_panel.add_child(scroll)
	_options_list = VBoxContainer.new()
	_options_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_options_list)
	_options_panel.visible = false
	add_child(_options_panel)


func open_options(enclosure: Node, setting: String) -> void:
	for child in _options_list.get_children():
		child.queue_free()
	var title := _make_label(OPTION_TITLES.get(setting, setting), 24)
	title.add_theme_color_override("font_color", Color(1.0, 0.8, 0.4))
	_options_list.add_child(title)
	var patient: Node = enclosure.patient()
	if patient:
		var need_id := SpeciesDB.need_for_setting(patient.species_id, setting)
		var hint := "Not sure? Press Tab to read the archive and your field notes."
		if need_id != "" and Archive.knows(patient.species_id, need_id):
			hint = "The archive says: " + SpeciesDB.need(patient.species_id, need_id).archive
		elif need_id != "" and Archive.has_note(patient.species_id, need_id):
			hint = "Your field note: " + SpeciesDB.need(patient.species_id, need_id).clue
		var h := _make_label(hint, 17)
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.custom_minimum_size = Vector2(800, 0)
		h.modulate = Color(1, 1, 1, 0.8)
		_options_list.add_child(h)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 6)
	_options_list.add_child(grid)
	for value in enclosure.OPTIONS[setting]:
		var b := Button.new()
		b.text = enclosure.LABELS[value]
		b.custom_minimum_size = Vector2(390, 0)
		b.add_theme_font_size_override("font_size", 19)
		if enclosure.settings[setting] == value:
			b.text = "> " + b.text + " (now)"
		var v: String = value
		b.pressed.connect(func() -> void:
			enclosure.set_option(setting, v)
			close_options())
		grid.add_child(b)
	var close := _make_label("Click an option. Esc to close.", 16)
	close.modulate = Color(1, 1, 1, 0.6)
	_options_list.add_child(close)
	_options_panel.visible = true
	_archive_panel.visible = false
	Events.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close_options() -> void:
	_options_panel.visible = false
	Events.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# --- The ending --------------------------------------------------------------

func _on_ending() -> void:
	Events.notify("Every creature found. Every sea open. The Pelicarn Archive is complete!")
	Events.say("Archivist Wren", [
		"I... I've just written the last entry. Every creature in every sea. Do you know what that means?",
		"When we set out, the archive was a box of half-remembered notes. Now it's the finest record of wild things anywhere under the sky.",
		"The harbours are lighting lanterns for us tonight. Nell says it's the first time she's seen Bo cry over something that wasn't onions.",
		"From today, the crew calls you %s. And Pelicarn will keep flying: there are always more creatures that need a hand." % UpgradesDB.rank_for(Progress.reputation),
		"(You've found everything! Keep playing as long as you like: injured creatures still turn up every morning.)",
	])


# --- Helpers ----------------------------------------------------------------

func _make_label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	return l


func _make_panel() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.08, 0.05, 0.96)
	sb.border_color = Color(0.85, 0.65, 0.25)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(18)
	p.add_theme_stylebox_override("panel", sb)
	return p


# --- Interaction prompt -----------------------------------------------------

const PROMPT_FONT_SIZE := 24
const PROMPT_PAD := Vector2(20, 8)
var _prompt_text := ""
var _prompt_tween: Tween
var _prompt_box: StyleBoxFlat


## A warm rounded tag behind the prompt so it reads on any background.
func _style_prompt() -> void:
	_prompt_box = StyleBoxFlat.new()
	_prompt_box.bg_color = Color(0.13, 0.09, 0.06, 0.78)
	_prompt_box.set_corner_radius_all(14)
	_prompt_box.border_width_bottom = 3
	_prompt_box.border_color = Color(1.0, 0.78, 0.42, 0.85)
	_prompt_box.content_margin_left = PROMPT_PAD.x
	_prompt_box.content_margin_right = PROMPT_PAD.x
	_prompt_box.content_margin_top = PROMPT_PAD.y
	_prompt_box.content_margin_bottom = PROMPT_PAD.y
	_prompt_box.shadow_color = Color(0, 0, 0, 0.25)
	_prompt_box.shadow_size = 6
	prompt_label.add_theme_stylebox_override("normal", _prompt_box)
	prompt_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86))
	prompt_label.add_theme_constant_override("outline_size", 4)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt_label.modulate.a = 0.0
	# Sit in the lower third so it doesn't cover what you're looking at.
	prompt_label.offset_top = 190.0
	prompt_label.offset_bottom = 230.0


## Fades the prompt in, out, or swaps it with a tiny pop.
func _set_prompt(text: String) -> void:
	if text == _prompt_text:
		return
	_prompt_text = text
	if _prompt_tween and _prompt_tween.is_valid():
		_prompt_tween.kill()
	_prompt_tween = create_tween()
	if text == "":
		_prompt_tween.tween_property(prompt_label, "modulate:a", 0.0, 0.15)
		_prompt_tween.tween_callback(func() -> void: prompt_label.text = "")
		return
	var was_hidden := prompt_label.modulate.a < 0.5
	prompt_label.text = text
	# Things you can't do right now get a muted red edge instead of gold.
	var usable := text.begins_with("E:")
	_prompt_box.border_color = Color(1.0, 0.78, 0.42, 0.85) if usable else Color(0.9, 0.45, 0.38, 0.85)
	var font := prompt_label.get_theme_font("font")
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, PROMPT_FONT_SIZE).x + PROMPT_PAD.x * 2.0 + 8.0
	width = minf(width, 1100.0)
	prompt_label.offset_left = -width * 0.5
	prompt_label.offset_right = width * 0.5
	prompt_label.pivot_offset = Vector2(width * 0.5, 22.0)
	if was_hidden:
		prompt_label.scale = Vector2(0.92, 0.92)
		_prompt_tween.tween_property(prompt_label, "modulate:a", 1.0, 0.14)
		_prompt_tween.parallel().tween_property(prompt_label, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		prompt_label.modulate.a = 1.0
		prompt_label.scale = Vector2(1.04, 1.04)
		_prompt_tween.tween_property(prompt_label, "scale", Vector2.ONE, 0.12)
