extends CanvasLayer
## On-screen UI, rebuilt in the UI overhaul (2026-12-13, "Pelicarn UI
## overhaul.md"): normal play shows only a small time dial. Everything else
## appears when it matters and leaves by itself.
## Pieces (all in scripts/ui/):
##   hud_objective.gd  time dial, objective line, hint line, status chips
##   hud_feed.gd       the one message channel: toasts, notebook stamps, subtitles
##   hud_prompt.gd     key cap + verb floating over the thing you look at
##   hud_tutorial.gd   tutorial steps and tips as hint lines, chatter as subtitles
##   hud_marker.gd     objective marker (quiet: no metres, no bobbing)
##   hud_moments.gd    island titles, sleep fade
##   notebook_screen.gd, map_atlas.gd  the notebook and the 3D atlas map
## Screens built here: dialogue (subtitle style), world map, workshop, care
## picker, morning note. Shared look: scripts/ui/hud_style.gd.

## Typewriter speed of the dialogue, in characters per second.
const TYPE_SPEED := 55.0
const MORNING_SECONDS := 8.0
## After this many seconds the note leaves as soon as the player walks on.
const MORNING_MOVE_AFTER := 3.5
var _morning_age := 0.0
var _morning_walk := 0.0

@onready var clock_label: Label = $Clock
@onready var prompt_label: Label = $Prompt
@onready var location_label: Label = $Location

var objective: Control
var feed: Control
var prompt: Control
var _moments: Control
var _marker: Control
var _tutorial_cards: Control

var _dialogue_panel: Control
var _dialogue_box: PanelContainer
var _dialogue_speaker: Label
var _dialogue_text: Label
var _dialogue_next: HudIcon
var _dialogue_lines: Array = []
var _typing: bool = false
var dialogue_speaker_name := ""

var _archive_panel: Control
var _map_panel: PanelContainer
var _map_list: VBoxContainer
var _map_chart: MapAtlas
var _map_side: VBoxContainer
var _map_hint: Label
var _counters_label: Label
var _workshop_panel: PanelContainer
var _workshop_list: VBoxContainer
var _workshop_purse: Label
var _workshop_foot: Label
var _options_panel: PanelContainer
var _options_list: VBoxContainer

var _morning_panel: PanelContainer
var _morning_list: VBoxContainer
var _morning_title: Label
var _morning_left: float = 0.0
var _morning_tween: Tween
var _headless := DisplayServer.get_name() == "headless"
var _player: Node3D = null
## Dims the world behind an open screen (notebook, map, workshop, picker).
var _dim: ColorRect


func _ready() -> void:
	add_to_group("hud")
	for n in [clock_label, prompt_label, location_label, get_node_or_null("Controls")]:
		if n:
			n.visible = false
	location_label.text = ""
	_marker = preload("res://scripts/ui/hud_marker.gd").new()
	_marker.name = "ObjectiveMarker"
	add_child(_marker)
	objective = preload("res://scripts/ui/hud_objective.gd").new()
	objective.name = "Objective"
	add_child(objective)
	prompt = preload("res://scripts/ui/hud_prompt.gd").new()
	prompt.name = "PromptFloat"
	add_child(prompt)
	feed = preload("res://scripts/ui/hud_feed.gd").new()
	feed.name = "Feed"
	add_child(feed)
	_tutorial_cards = preload("res://scripts/ui/hud_tutorial.gd").new()
	_tutorial_cards.name = "TutorialCards"
	_tutorial_cards.objective = objective
	_tutorial_cards.feed = feed
	add_child(_tutorial_cards)
	_moments = preload("res://scripts/ui/hud_moments.gd").new()
	_moments.name = "Moments"
	add_child(_moments)
	_dim = ColorRect.new()
	_dim.name = "ScreenDim"
	_dim.color = Color(0.05, 0.03, 0.02, 0.32)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.visible = false
	add_child(_dim)
	_build_morning()
	_build_dialogue()
	_build_archive()
	_build_map()
	_build_counters()
	_build_workshop()
	_build_options()
	add_child(preload("res://scripts/ui/world_quiet.gd").new())
	Events.map_requested.connect(_open_map)
	Events.workshop_requested.connect(_open_workshop)
	Events.options_requested.connect(open_options)
	Events.ending_reached.connect(_on_ending)
	Progress.changed.connect(func() -> void:
		if _workshop_panel.visible:
			_fill_workshop())
	Events.message.connect(_on_message)
	Events.dialogue_requested.connect(_on_dialogue)
	GameClock.hour_changed.connect(_on_hour_changed)
	# Follow the player this machine controls (co-op: Net says which one).
	await get_tree().process_frame
	var net := get_node_or_null("/root/Net")
	_follow_player(net.local_player() if net else get_tree().get_first_node_in_group("player"))
	if net:
		net.local_player_changed.connect(_follow_player)


## Shows the prompt of this player (co-op: the local one changes on joining).
func _follow_player(p: Node3D) -> void:
	if _player and is_instance_valid(_player) and _player.prompt_changed.is_connected(_set_prompt):
		_player.prompt_changed.disconnect(_set_prompt)
	_player = p
	prompt.player = p
	_set_prompt("")
	if p:
		p.prompt_changed.connect(_set_prompt)


func _set_prompt(text: String) -> void:
	prompt_label.text = text
	prompt.set_text(text)


func _process(delta: float) -> void:
	var show_world := not (_map_panel.visible or _archive_panel.visible or _workshop_panel.visible or _options_panel.visible)
	for widget in [objective, feed, _tutorial_cards, _marker]:
		widget.visible = show_world
	_dim.visible = not show_world
	_counters_label.text = "Supplies: %d    Reputation: %d (%s)    Discovered: %d of %d    Helped home: %d" % [
		Progress.supplies, Progress.reputation, UpgradesDB.rank_for(Progress.reputation),
		Progress.discovered_count(), SpeciesDB.all_ids().size(), Progress.released_count()]
	# Toasts and subtitles sit above the helm panel while someone here steers.
	var ship_node := get_tree().get_first_node_in_group("ship")
	var helm_ui: Node = ship_node.get_node_or_null("HelmControl") if ship_node else null
	var gap := float(helm_ui.call("screen_gap")) if helm_ui and helm_ui.has_method("screen_gap") else 0.0
	# And above the first-aid / treatment strip (treatment_ui.gd).
	for strip in get_tree().get_nodes_in_group("care_strip"):
		gap = maxf(gap, float(strip.call("screen_gap")))
	feed.set("bottom_gap", gap)
	objective.set("quiet", feed.call("is_speaking"))
	_update_dialogue(delta)
	_layout_morning()
	if _morning_panel.visible and not _morning_panel.has_meta("sliding"):
		_morning_panel.visible = show_world and not Events.ui_open
	# The clock runs even with a screen open (it hid and then hung on for
	# minutes); walking away after a moment sends it off too (round 8 B10).
	if _morning_left > 0.0:
		_morning_left -= delta
		_morning_age += delta
		var me: Node = Net.local_player()
		var v: Variant = me.get("velocity") if me else null
		if _morning_age > MORNING_MOVE_AFTER and v is Vector3 and (v as Vector3).length() > 1.0:
			_morning_walk += delta
		else:
			_morning_walk = 0.0
		if _morning_left <= 0.0 or _morning_walk > 1.2:
			_morning_left = 0.0
			_fade_out(_morning_panel, Vector2(24, 0))


func _input(event: InputEvent) -> void:
	if _dialogue_panel.visible:
		if event.is_action_pressed("interact") or event.is_action_pressed("jump") \
				or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			if _typing:
				_finish_typing()
			else:
				_next_line()
			get_viewport().set_input_as_handled()
		return
	# Esc, the archive key or the controller's back button (B) close a screen.
	var back := event.is_action_pressed("ui_release_mouse") or event.is_action_pressed("open_archive") \
		or (event is InputEventJoypadButton and event.is_action_pressed("ui_cancel"))
	if _map_panel.visible:
		if back or (InputMap.has_action("helm_map") and event.is_action_pressed("helm_map")):
			_close_map()
			get_viewport().set_input_as_handled()
		return
	if _options_panel.visible:
		if back or (event.is_action_pressed("interact") and not event is InputEventJoypadButton):
			close_options()
			get_viewport().set_input_as_handled()
		return
	if _workshop_panel.visible:
		if back or (event.is_action_pressed("interact") and not event is InputEventJoypadButton):
			_close_workshop()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("open_archive"):
		_toggle_archive()
		get_viewport().set_input_as_handled()
	elif _archive_panel.visible and back:
		_toggle_archive()
		get_viewport().set_input_as_handled()


func _play_ui(sound: String) -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_ui"):
		audio.play_ui(sound)


## The goal line's full text (also shown in the notebook).
func goal_text() -> String:
	return Goals.current(get_tree())


# --- Messages: one channel (hud_feed.gd); moments take some over -----------------

func _on_message(text: String) -> void:
	if _moments.consumes(text):
		return
	feed.push(text)


## Opens a screen: the world's own HUD steps aside, the screen grows in.
func _open_screen(c: Control) -> void:
	HudStyle.open_anim(c)
	_play_ui("open")


## With a controller in hand, puts the focus on a screen's button so the
## d-pad and A work at once (the mouse doesn't need it).
func _pad_focus(c: Control) -> void:
	if c == null or not HudStyle.using_gamepad():
		return
	await get_tree().process_frame
	if is_instance_valid(c) and c.is_visible_in_tree():
		c.grab_focus()


## The first enabled button under a node (or the first one at all).
func _first_button(root: Node) -> Control:
	var any: Control = null
	for n in root.find_children("*", "BaseButton", true, false):
		var b := n as BaseButton
		if b.focus_mode == Control.FOCUS_NONE or not b.is_visible_in_tree():
			continue
		if not b.disabled:
			return b
		if any == null:
			any = b
	return any


func _close_screen(c: Control) -> void:
	if c.visible:
		_play_ui("close")
	c.visible = false
	objective.reveal(4.0)


# --- Morning note (the daily hook) ------------------------------------------------------

func _build_morning() -> void:
	_morning_panel = HudStyle.chip(8, 12)
	_morning_panel.custom_minimum_size = Vector2(330, 0)
	_morning_panel.visible = false
	add_child(_morning_panel)
	_morning_list = VBoxContainer.new()
	_morning_list.add_theme_constant_override("separation", 6)
	_morning_panel.add_child(_morning_list)
	_morning_title = HudStyle.ink_label("", 20, true)
	_morning_list.add_child(_morning_title)


func _layout_morning() -> void:
	if _morning_panel.has_meta("sliding"):
		return
	var vp := get_viewport().get_visible_rect().size
	_morning_panel.size = _morning_panel.get_combined_minimum_size()
	_morning_panel.position = Vector2(vp.x - _morning_panel.size.x - 24, 74)


func _on_hour_changed(hour: int) -> void:
	if hour != 7:
		return
	# Let the lookouts (creature spawners) do their 07:00 rounds first.
	await get_tree().process_frame
	await get_tree().process_frame
	show_morning_summary(1.8 if _moments.is_busy() else 0.0)


## Shows this morning's note: at most three short lines (news first, a rumour
## last). Slides in at the top right and leaves by itself.
func show_morning_summary(delay := 0.0) -> void:
	var lines: Array = MorningReport.lines(get_tree())
	while _morning_list.get_child_count() > 1:
		_morning_list.get_child(1).free()
	_morning_title.text = "Morning, day %d" % GameClock.day
	var shown: Array = lines.slice(0, 2)
	if lines.size() > 2:
		shown.append(lines[-1])
	for line in shown:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var icon := HudIcon.make(line[0], 20)
		icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(icon)
		var l := HudStyle.ink_label(line[1], 15, false, HudStyle.INK if line[0] != "rumour" else Color("#5d4a7a"))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(270, 0)
		row.add_child(l)
		_morning_list.add_child(row)
	_morning_panel.reset_size()
	_morning_left = MORNING_SECONDS + delay
	_morning_age = 0.0 - delay
	_morning_walk = 0.0
	_morning_panel.remove_meta("sliding")
	_layout_morning()
	_morning_panel.visible = true
	_morning_panel.modulate.a = 0.0
	_morning_panel.set_meta("sliding", true)
	var x := _morning_panel.position.x
	_morning_panel.position.x = x + 40
	if _morning_tween and _morning_tween.is_valid():
		_morning_tween.kill()
	var tw := _morning_panel.create_tween().set_parallel()
	_morning_tween = tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_morning_panel, "position:x", x, 0.45).set_delay(delay)
	tw.tween_property(_morning_panel, "modulate:a", 1.0, 0.4).set_delay(delay)
	tw.chain().tween_callback(func() -> void: _morning_panel.remove_meta("sliding"))
	_play_ui("open")


func morning_summary_visible() -> bool:
	return _morning_panel.visible


## Where the morning note is on screen, or an empty rect when it isn't up
## (Achievements keeps its cards off it: playtest round 4, B8).
func morning_note_rect() -> Rect2:
	if not _morning_panel.visible:
		return Rect2()
	return Rect2(_morning_panel.position, _morning_panel.size)


## The big island/day title on screen, or an empty rect (the emote wheel
## stays below it).
func title_rect() -> Rect2:
	return _moments.title_rect() if _moments != null else Rect2()


## True while the sleep fade or a big title is on screen.
func moment_showing() -> bool:
	return _moments != null and _moments.is_busy()


func _fade_out(p: Control, by: Vector2) -> void:
	p.set_meta("sliding", true)
	if _morning_tween and _morning_tween.is_valid():
		_morning_tween.kill()
	var tw := p.create_tween().set_parallel()
	_morning_tween = tw
	tw.tween_property(p, "position", p.position + by, 0.35)
	tw.tween_property(p, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(func() -> void:
		p.visible = false
		p.remove_meta("sliding"))


# --- Dialogue: subtitles at the bottom, the camera turns to the speaker -----------

func _build_dialogue() -> void:
	_dialogue_panel = Control.new()
	_dialogue_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_panel.anchor_left = 0.5
	_dialogue_panel.anchor_right = 0.5
	_dialogue_panel.anchor_top = 1.0
	_dialogue_panel.anchor_bottom = 1.0
	_dialogue_panel.offset_left = -470
	_dialogue_panel.offset_right = 470
	_dialogue_panel.offset_top = -190
	_dialogue_panel.offset_bottom = -36
	_dialogue_box = PanelContainer.new()
	_dialogue_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.04, 0.03, 0.62)
	sb.set_corner_radius_all(14)
	sb.shadow_color = Color(0.06, 0.04, 0.03, 0.35)
	sb.shadow_size = 26
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 16
	sb.content_margin_bottom = 12
	_dialogue_box.add_theme_stylebox_override("panel", sb)
	_dialogue_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_panel.add_child(_dialogue_box)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	_dialogue_box.add_child(box)
	_dialogue_speaker = HudStyle.bare_label("", 17, true, HudStyle.GOLD)
	box.add_child(_dialogue_speaker)
	_dialogue_text = HudStyle.bare_label("", 23)
	_dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dialogue_text.add_theme_constant_override("line_spacing", 5)
	box.add_child(_dialogue_text)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_theme_constant_override("separation", 8)
	box.add_child(foot)
	_dialogue_next = HudIcon.make("next", 18)
	foot.add_child(_dialogue_next)
	_dialogue_panel.visible = false
	add_child(_dialogue_panel)


func _on_dialogue(speaker: String, lines: Array) -> void:
	_dialogue_lines = lines.duplicate()
	dialogue_speaker_name = speaker
	_dialogue_speaker.text = speaker.to_upper()
	_dialogue_speaker.visible = speaker != ""
	if not _dialogue_panel.visible:
		HudStyle.open_anim(_dialogue_panel)
	_dialogue_panel.visible = true
	_archive_panel.visible = false
	Events.ui_open = true
	_play_ui("open")
	_next_line()


func _next_line() -> void:
	if _dialogue_lines.is_empty():
		_dialogue_panel.visible = false
		_typing = false
		Events.ui_open = false
		dialogue_speaker_name = ""
		return
	_dialogue_text.text = str(_dialogue_lines.pop_front())
	_dialogue_text.visible_characters = 0
	_typing = not _headless
	if not _typing:
		_finish_typing()


func _finish_typing() -> void:
	_typing = false
	_dialogue_text.visible_characters = -1


func _update_dialogue(delta: float) -> void:
	if not _dialogue_panel.visible:
		return
	if _typing:
		_dialogue_text.visible_characters += maxi(1, int(TYPE_SPEED * delta + 0.5))
		if _dialogue_text.visible_characters >= _dialogue_text.get_total_character_count():
			_finish_typing()
	_dialogue_next.visible = not _typing
	_dialogue_next.position.y = sin(Time.get_ticks_msec() / 180.0) * 2.0


func is_dialogue_open() -> bool:
	return _dialogue_panel.visible


# --- Field notebook (Tab) ------------------------------------------------------------

func _build_archive() -> void:
	_archive_panel = preload("res://scripts/ui/notebook_screen.gd").new()
	_archive_panel.name = "Notebook"
	_archive_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_archive_panel.offset_left = 120
	_archive_panel.offset_right = -120
	_archive_panel.offset_top = 60
	_archive_panel.offset_bottom = -60
	_archive_panel.visible = false
	add_child(_archive_panel)


func _toggle_archive() -> void:
	if _archive_panel.visible:
		_close_screen(_archive_panel)
		Events.ui_open = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		_archive_panel.call("open")
		_play_ui("open")
		Events.ui_open = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _archive_bbcode() -> String:
	var t := "[b]Field notebook[/b]   %d of %d species discovered, %d helped home" % [Progress.discovered_count(), SpeciesDB.all_ids().size(), Progress.released_count()] + "\n[color=#bbbbbb]Scroll to read more. Tab or Esc to close[/color]\n"
	t += "[color=#ffd36b]Goal:[/color] %s\n" % Goals.current(get_tree())
	t += "Seas: "
	for sea_id in IslandsDB.SEA_ORDER:
		var sea: Dictionary = UpgradesDB.SEAS[sea_id]
		var mark := "charted" if sea_id in Progress.charted else ("open" if Progress.can_enter_sea(sea_id) else "locked")
		t += "%s %d/%d (%s)   " % [sea.name, Progress.discovered_count(sea_id), Progress.species_in_sea(sea_id).size(), mark]
	var next := UpgradesDB.next_rank(Progress.reputation)
	t += "\nHonours: [b]%s[/b]%s\n" % [UpgradesDB.rank_for(Progress.reputation), "" if next.is_empty() else "   (next: %s at reputation %d)" % [next[1], next[0]]]
	t += "[color=#bbbbbb]Get close to wild animals to discover them. Stay quiet and watch them eat, shelter, bathe and sleep to fill their pages.[/color]\n\n"
	var found: Array = SpeciesDB.all_ids().filter(func(id): return Archive.is_discovered(id))
	if found.is_empty():
		return t + "No species discovered yet. Go ashore and look around."
	for id in found:
		var sp := SpeciesDB.get_species(id)
		var where: Array = IslandsDB.islands_of(id).map(func(i): return _island_label(i))
		t += "[b]%s[/b]   [color=#bbbbbb]%s · %d/%d needs known · helped home: %d[/color]\n%s\n" % [sp.name,
			", ".join(where) if not where.is_empty() else "?", Archive.needs_known(id), SpeciesDB.need_ids(id).size(),
			int(Archive.data[id].get("rescues", 0)), sp.get("intro", "")]
		for need_id in SpeciesDB.need_ids(id):
			var n := SpeciesDB.need(id, need_id)
			if Archive.knows(id, need_id):
				t += "[color=#9be37a]Known[/color]  %s: %s\n" % [n.label, n.archive]
			elif Archive.has_note(id, need_id):
				t += "[color=#f0c060]Field note[/color]  %s: %s [i](not tried in care yet)[/i]\n" % [n.label, n.clue if str(n.clue) != "" else n.archive]
			else:
				t += "[color=#888888]Unknown[/color]  %s: ???\n" % n.label
		t += "\n"
	return t


func _island_label(island_id: String) -> String:
	var ship := get_tree().get_first_node_in_group("ship")
	var a: Node = ship.find_anchor(island_id) if ship else null
	return a.island_name if a else island_id.capitalize()


# --- World map: a 3D atlas ----------------------------------------------------------

func _build_map() -> void:
	_map_panel = HudStyle.page(20)
	_map_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_panel.offset_left = 110
	_map_panel.offset_right = -110
	_map_panel.offset_top = 60
	_map_panel.offset_bottom = -60
	_map_list = VBoxContainer.new()
	_map_list.add_theme_constant_override("separation", 10)
	_map_panel.add_child(_map_list)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	_map_list.add_child(head)
	head.add_child(HudStyle.ink_label("Chart of the Five Seas", 28, true))
	var hint := HudStyle.ink_label("Pick an island to fly there.   Esc to close", 15, false, HudStyle.INK_MUTED)
	hint.name = "MapHint"
	_map_hint = hint
	hint.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(hint)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	_map_list.add_child(body)
	_map_chart = MapAtlas.new()
	_map_chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_chart.island_hovered.connect(func(id: String) -> void:
		var s := get_tree().get_first_node_in_group("ship")
		var a: Node = s.find_anchor(id) if s else null
		if a:
			_show_island(a))
	body.add_child(_map_chart)
	_map_side = VBoxContainer.new()
	_map_side.custom_minimum_size = Vector2(330, 0)
	_map_side.add_theme_constant_override("separation", 8)
	body.add_child(_map_side)
	_map_panel.visible = false
	add_child(_map_panel)


func _open_map() -> void:
	var ship := get_tree().get_first_node_in_group("ship")
	if ship == null or ship.traveling:
		return
	_map_chart.clear_pins()
	var lookout := Progress.is_built("crows_nest")
	var data: Array = []
	var first_pick: Node = null
	for a in ship.anchors():
		var here: bool = a == ship.current_anchor
		var spotted: bool = lookout and a.has_injured_creature()
		var b := HudStyle.paper_button(("! " if spotted else "") + str(a.island_name), 15)
		b.add_theme_stylebox_override("normal", _pin_style(here))
		if here:
			b.disabled = true
			b.tooltip_text = "You are here"
		elif not a.is_reachable():
			b.disabled = true
			b.tooltip_text = a.locked_reason()
		var anchor: Node = a
		b.mouse_entered.connect(func() -> void: _show_island(anchor))
		b.focus_entered.connect(func() -> void: _show_island(anchor))
		b.pressed.connect(func() -> void:
			_close_map()
			ship.travel_to(anchor))
		_map_chart.add_pin(b)
		var gp: Vector3 = a.global_position
		data.append({"id": a.island_id, "name": a.island_name, "sea": a.sea_id, "world": Vector2(gp.x, gp.z),
			"open": Progress.can_enter_sea(a.sea_id), "here": here, "button": b})
		if first_pick == null and not here and a.is_reachable():
			first_pick = a
	var sp: Vector3 = ship.global_position
	_map_chart.set_data(data, Vector2(sp.x, sp.z))
	_show_island(first_pick if first_pick else ship.current_anchor)
	_map_hint.text = HudStyle.device_words("Pick an island to fly there.   Esc to close")
	_open_screen(_map_panel)
	Events.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await get_tree().process_frame
	_map_chart.place_pins()
	var focus_pin: Control = null
	for d in data:
		if first_pick and d.id == first_pick.island_id:
			focus_pin = d.button
	_pad_focus(focus_pin if focus_pin else (data[0].button if not data.is_empty() else null))


func _pin_style(here: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(HudStyle.PAPER, 0.92) if not here else Color("#f7d99a")
	sb.set_corner_radius_all(5)
	sb.border_color = Color(HudStyle.INK, 0.4)
	sb.set_border_width_all(1)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 3
	return sb


## The side column: what is known about the island under the mouse.
func _show_island(a: Node) -> void:
	for child in _map_side.get_children():
		child.free()
	if a == null:
		return
	_map_chart.hover_id = str(a.island_id)
	var sea: Dictionary = UpgradesDB.SEAS.get(a.sea_id, {})
	_map_side.add_child(HudStyle.ink_label(str(sea.get("name", a.sea_id)).to_upper(), 14, true, HudStyle.BRASS_INK))
	var name := HudStyle.ink_label(str(a.island_name), 26, true)
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.custom_minimum_size = Vector2(320, 0)
	_map_side.add_child(name)
	var ship := get_tree().get_first_node_in_group("ship")
	var text := str(a.description)
	if a == (ship.current_anchor if ship else null):
		text = "You are here.  " + text
	if not a.is_reachable():
		text = a.locked_reason()
	var d := HudStyle.ink_label(text, 16, false, HudStyle.SIGNAL if not a.is_reachable() else HudStyle.INK)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(320, 0)
	_map_side.add_child(d)
	var ids: Array = IslandsDB.pool_of(a.island_id)
	var seen := ids.filter(func(id): return Archive.is_discovered(id)).size()
	_map_side.add_child(HudStyle.ink_label("Notebook: %d of %d species found here" % [seen, ids.size()], 15, true, HudStyle.VERDIGRIS))
	var rest := get_node_or_null("/root/Restoration")
	var habitat: String = rest.island_line(str(a.island_id)) if rest else ""
	if habitat != "":
		_map_side.add_child(HudStyle.ink_label(habitat, 15, false, HudStyle.VERDIGRIS))
	if Progress.is_built("map_room"):
		var missing := IslandsDB.species_of_island(a.island_id).filter(func(id): return not Archive.is_registered(id)).size()
		var j := HudStyle.ink_label(("Juno's chart: %d species here not yet in the archive." % missing) if missing > 0 else "Juno's chart: every species here is in the archive.", 15, false, HudStyle.INK_MUTED)
		j.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		j.custom_minimum_size = Vector2(320, 0)
		_map_side.add_child(j)
	if Progress.is_built("crows_nest") and a.has_injured_creature():
		_map_side.add_child(HudStyle.ink_label("The lookout saw a hurt animal here.", 15, true, HudStyle.SIGNAL))


func _close_map() -> void:
	_close_screen(_map_panel)
	Events.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# --- Workshop (Nell's workbench): cards ----------------------------------------------

func _build_counters() -> void:
	# Kept for older code and tests that read it; the notebook shows these now.
	_counters_label = HudStyle.ink_label("", 18)
	_counters_label.visible = false
	add_child(_counters_label)


func _build_workshop() -> void:
	_workshop_panel = HudStyle.page(22)
	_workshop_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_workshop_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_workshop_panel.offset_left = 140
	_workshop_panel.offset_right = -140
	_workshop_panel.offset_top = 60
	_workshop_panel.offset_bottom = -60
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	_workshop_panel.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	col.add_child(head)
	head.add_child(HudStyle.ink_label("Nell's workshop", 28, true))
	_workshop_purse = HudStyle.ink_label("", 17, true, HudStyle.BRASS_INK)
	_workshop_purse.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(_workshop_purse)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	_workshop_list = VBoxContainer.new()
	_workshop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_workshop_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_workshop_list)
	_workshop_foot = HudStyle.ink_label("Supplies come from releases, crew jobs, salvage and gathering.   Esc to close", 14, false, HudStyle.INK_MUTED)
	col.add_child(_workshop_foot)
	_workshop_panel.visible = false
	add_child(_workshop_panel)


func _open_workshop() -> void:
	_fill_workshop()
	_workshop_foot.text = HudStyle.device_words("Supplies come from releases, crew jobs, salvage and gathering.   Esc to close")
	_archive_panel.visible = false
	_open_screen(_workshop_panel)
	Events.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await get_tree().process_frame
	_pad_focus(_first_button(_workshop_list))


func _close_workshop() -> void:
	_close_screen(_workshop_panel)
	Events.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _fill_workshop() -> void:
	for child in _workshop_list.get_children():
		child.queue_free()
	_workshop_purse.text = "%d supplies    ·    reputation %d" % [Progress.supplies, Progress.reputation]
	var vp := get_viewport().get_visible_rect().size
	var columns := clampi(int((vp.x - 350) / 285), 2, 5)
	var section := ""
	var grid: GridContainer = null
	# Round 4 (B2): when any card waits on reputation, say how it is earned.
	var rep_locked := UpgradesDB.UPGRADES.any(func(x: Dictionary) -> bool:
		return Progress.why_not(str(x.id)).begins_with("Needs reputation"))
	if rep_locked:
		var how := HudStyle.ink_label(Progress.reputation_sources(), 15, false, HudStyle.INK_MUTED)
		how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		how.max_lines_visible = 1
		how.custom_minimum_size = Vector2(maxf(vp.x - 400, 300), 0)
		how.set_meta("reputation_help", true)
		_workshop_list.add_child(how)
	for u in UpgradesDB.UPGRADES:
		var this_section: String = "Rescue tools" if u.get("kind", "") == "tool" else "The ship"
		if this_section != section:
			section = this_section
			_workshop_list.add_child(HudStyle.ink_label(section.to_upper(), 15, true, HudStyle.BRASS_INK))
			grid = GridContainer.new()
			grid.columns = columns
			grid.add_theme_constant_override("h_separation", 10)
			grid.add_theme_constant_override("v_separation", 10)
			_workshop_list.add_child(grid)
		grid.add_child(_upgrade_card(u, (vp.x - 350) / columns - 10))


func _upgrade_card(u: Dictionary, width: float) -> Control:
	const Picture := preload("res://scripts/ui/workshop_picture.gd")
	var why := Progress.why_not(u.id)
	var built := why == "Built"
	var ready := why == ""
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.4) if ready else (Color(HudStyle.VERDIGRIS, 0.12) if built else Color(HudStyle.PAPER_DARK, 0.35))
	sb.set_corner_radius_all(8)
	sb.border_color = HudStyle.BRASS_INK if ready else Color(HudStyle.INK, 0.15)
	sb.set_border_width_all(2 if ready else 1)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", sb)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.tooltip_text = u.text
	card.custom_minimum_size = Vector2(maxf(width, 260), 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	card.add_child(col)
	var picture := Picture.new()
	picture.part = u.id
	picture.name = "Picture_" + str(u.id)
	col.add_child(picture)
	var d := HudStyle.ink_label(Picture.USE[u.id], 16, false, HudStyle.INK_MUTED)
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(maxf(width, 260) - 30, 0)
	d.max_lines_visible = 2
	d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(d)
	var ordered := Progress.is_ordered(str(u.id))
	var overnight := UpgradesDB.is_overnight(str(u.id))
	var cost_line := "%d supplies" % int(u.supplies)
	if ready and overnight:
		cost_line += "  ·  overnight"
	elif not ready and not why.begins_with("Needs %d supplies" % int(u.supplies)):
		cost_line += "  ·  " + why.replace("Needs reputation", "Reputation")
	var status := HudStyle.ink_label(why if built or ordered else cost_line, 16, true,
		HudStyle.VERDIGRIS if built or ordered else (HudStyle.BRASS_INK if ready else HudStyle.SIGNAL))
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(120, 0)
	if not ready:
		var title := HudStyle.paper_button(str(u.name), 17)
		title.disabled = true
		title.add_theme_color_override("font_disabled_color", HudStyle.INK)
		title.tooltip_text = u.text
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.mouse_filter = Control.MOUSE_FILTER_PASS
		col.add_child(title)
		# Round 10 (B3): a click on a card that can't be ordered says why.
		var reason := ("%s is already built." % str(u.name)) if built else ("%s: %s" % [str(u.name), why])
		card.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				Events.notify(reason))
	else:
		var verb := "Order" if overnight else "Build"
		var id: String = u.id
		var b := HudStyle.paper_button("%s %s" % [verb, u.name], 17)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.pressed.connect(func() -> void:
			_play_ui("purchase")
			Progress.order_upgrade(id))
		b.set_meta("upgrade", id)
		b.tooltip_text = u.text
		col.add_child(b)
		# Round 10 (B3): a click anywhere on a ready card orders it (the tester
		# clicked the picture/price and thought it had ordered).
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and not b.disabled:
				b.pressed.emit())
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	picture.mouse_filter = Control.MOUSE_FILTER_PASS
	col.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(status)
	return card


# --- Care option picker (pantry crate, pump, nook store, pen record) ------------

const OPTION_TITLES := {"food": "Food crate: what goes in the bowl?", "nook": "Nook: where does it rest?",
	"basin": "Basin: what goes in it?", "lamp": "Lamp: when is the space dim?"}


func _build_options() -> void:
	_options_panel = HudStyle.page(22)
	_options_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_options_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_options_panel.anchor_left = 0.5
	_options_panel.anchor_right = 0.5
	_options_panel.offset_top = 90
	_options_panel.offset_bottom = -90
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_options_panel.add_child(scroll)
	_options_list = VBoxContainer.new()
	_options_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_options_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_options_list)
	_options_panel.visible = false
	add_child(_options_panel)


func open_options(enclosure: Node, setting: String, browse: bool = false) -> void:
	# Fit the window: two columns of options when there's room, else one.
	var vp := get_viewport().get_visible_rect().size
	var width := minf(820.0, vp.x - 120.0)
	_options_panel.offset_left = -width * 0.5
	_options_panel.offset_right = width * 0.5
	_options_panel.anchor_top = 0.0
	_options_panel.anchor_bottom = 1.0
	_options_panel.offset_top = 70 if vp.y < 800 else 110
	_options_panel.offset_bottom = -_options_panel.offset_top
	var columns := 3 if width >= 780 else (2 if width >= 520 else 1)
	var button_width := (width - 60 - 10 * (columns - 1)) / columns - 4
	for child in _options_list.get_children():
		child.queue_free()
	# Hands-on care: the node says what to list (pantry crate, pump, nook store,
	# or a pen's record "view:<setting>"); see picker_spec().
	var spec: Dictionary = {}
	if enclosure.has_method("picker_spec"):
		spec = enclosure.picker_spec(setting)
	else:
		spec = {"title": OPTION_TITLES.get(setting, setting), "options": enclosure.OPTIONS[setting],
			"labels": enclosure.LABELS, "current": enclosure.settings.get(setting, ""), "hint": "",
			"read_only": false, "footer": "Click an option. Esc to close."}
	var read_only: bool = spec.get("read_only", false)
	var labels: Dictionary = spec.get("labels", {})
	var kind := str(spec.get("kind", ""))
	# Round 5 video review (6.1): what the archive knows the patient wants
	# comes first, the rest waits behind a "Browse other foods" button.
	var known: Array = [] if read_only else spec.get("known", [])
	var known_who: Dictionary = spec.get("known_who", {})
	var short_list := not browse and not known.is_empty()
	_options_list.add_child(HudStyle.ink_label(str(spec.get("title", setting)), 24, true))
	var hint_text := str(spec.get("hint", ""))
	if hint_text != "":
		var h := HudStyle.ink_label(hint_text, 16, false, HudStyle.INK_MUTED)
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.custom_minimum_size = Vector2(width - 70, 0)
		_options_list.add_child(h)
	var first: Button = null
	var current := str(spec.get("current", ""))
	if short_list:
		for value in known:
			var v: String = value
			var who: Array = known_who.get(v, [])
			var b := _choice_button(("Take %s" if kind != "" else "%s") % str(labels.get(v, v)), kind, v, minf(width - 70, 460.0), true, 20)
			b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			b.custom_minimum_size.y = 58
			b.set_meta("choice", v)
			b.pressed.connect(_choose_option.bind(enclosure, setting, v))
			_options_list.add_child(b)
			var cap := HudStyle.ink_label(("Known favourite of the %s" if kind == "food" else "Known to suit the %s") % ", ".join(who),
				14, false, HudStyle.BRASS_INK)
			_options_list.add_child(cap)
			if first == null:
				first = b
		var more := HudStyle.paper_button(str(spec.get("browse", "Show everything")), 15)
		more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		more.set_meta("browse", true)
		more.pressed.connect(func() -> void:
			_play_ui("click")
			open_options(enclosure, setting, true))
		_options_list.add_child(more)
	else:
		var grid := GridContainer.new()
		grid.columns = columns
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 8)
		_options_list.add_child(grid)
		# Known ones first (highlighted), then the rest in their usual order.
		var order: Array = known.duplicate()
		for value in spec.get("options", []):
			if value not in order:
				order.append(value)
		for value in order:
			var v: String = value
			if read_only:
				# The pen's record: a plain list, the current setting marked.
				var l := HudStyle.ink_label(("•  " if v == current else "    ") + str(labels.get(v, v)), 17, v == current,
					HudStyle.BRASS_INK if v == current else Color(HudStyle.INK_MUTED, 0.75))
				l.custom_minimum_size = Vector2(button_width, 0)
				grid.add_child(l)
				continue
			var text := str(labels.get(v, v))
			if current != "" and current == v:
				text = "• " + text
			var b := _choice_button(text, kind, v, button_width, v in known, 15)
			b.set_meta("choice", v)
			b.pressed.connect(_choose_option.bind(enclosure, setting, v))
			grid.add_child(b)
			if first == null:
				first = b
	var close := HudStyle.ink_label(HudStyle.device_words(str(spec.get("footer", "Click an option. Esc to close."))), 14, false, HudStyle.INK_MUTED)
	close.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	close.custom_minimum_size = Vector2(width - 70, 0)
	_options_list.add_child(close)
	_archive_panel.visible = false
	if not _options_panel.visible:
		_open_screen(_options_panel)
	_fit_options.call_deferred()
	Events.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_pad_focus(first)


## A picker choice: a paper button with a small drawn picture (food bowl,
## bucket, nook heap) when `kind` is known; `known` ones get a brass frame.
func _choice_button(text: String, kind: String, value: String, w: float, known: bool, font_size: int) -> Button:
	var b := HudStyle.paper_button(text, font_size)
	b.custom_minimum_size = Vector2(w, 44 if kind != "" else 0)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	for k in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var sb := b.get_theme_stylebox(k).duplicate() as StyleBoxFlat
		if sb == null:
			continue
		if kind != "":
			sb.content_margin_left = 54
		if known and k != "focus":
			sb.border_color = HudStyle.BRASS_INK
			sb.set_border_width_all(2)
			if k == "normal":
				sb.bg_color = Color("#f2d796")
		b.add_theme_stylebox_override(k, sb)
	if kind != "":
		var icon := CareChoiceIcon.new(kind, value)
		icon.set_anchors_preset(Control.PRESET_LEFT_WIDE)
		icon.offset_left = 6
		icon.offset_right = 48
		icon.offset_top = 4
		icon.offset_bottom = -4
		b.add_child(icon)
	return b


func _choose_option(enclosure: Node, setting: String, v: String) -> void:
	_play_ui("confirm")
	if enclosure.has_method("picker_choose"):
		enclosure.picker_choose(setting, v)
	else:
		enclosure.set_option(setting, v)
	close_options()


## Shrinks the picker page to its content (centred), up to the window.
func _fit_options() -> void:
	await get_tree().process_frame
	var vp := get_viewport().get_visible_rect().size
	var h := minf(_options_list.get_combined_minimum_size().y + 56.0, vp.y - 140.0)
	_options_panel.anchor_top = 0.5
	_options_panel.anchor_bottom = 0.5
	_options_panel.offset_top = -h * 0.5
	_options_panel.offset_bottom = h * 0.5
	_options_panel.pivot_offset = _options_panel.size * 0.5


func close_options() -> void:
	_close_screen(_options_panel)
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



