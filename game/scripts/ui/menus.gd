extends CanvasLayer
## Menus shared by the title screen and the game (autoload "Menus"):
## pause menu, settings, controls list, save slots, credits, confirm boxes and
## the fade between scenes.
##
## Screens sit on a stack: opening one hides the one below it, Back (Esc / B)
## closes the top one and puts focus back where it was. Everything is built in
## code and styled by the project theme (res://ui/pelicarn_theme.tres, made by
## tools/ui/build_theme.gd).
##
## Use from anywhere:
##   Menus.change_scene(path)   fade out, switch scene, fade in
##   Menus.open_pause()         (Esc / Start in the world does this)
##   Menus.open_settings(), open_controls(), open_credits()
##   Menus.open_slots("new" or "load")
##   Menus.confirm(text, yes_text, on_yes)

const CrewLook := preload("res://scripts/art/crew_look.gd")

signal screens_changed

const TITLE_SCENE := "res://scenes/ui/title_screen.tscn"
## Where "I'm stuck" puts you, in the ship's own space (same as player.gd's fall respawn).
const SHIP_DECK := Vector3(-2, 8.3, 0)

const CREAM := Color(0.98, 0.93, 0.82)
const GOLD := Color(1.0, 0.82, 0.45)
const MUTED := Color(0.78, 0.70, 0.58)
const WARN := Color(1.0, 0.55, 0.35)

var _root: Control
var _fade: ColorRect
var _fade_label: Label
var _loading: LoadingScreen = null
## The loading picture stays at least this long (s), so a tip can be read.
const LOADING_MIN_SECONDS := 1.6
## Each entry: {"node": Control, "focus": Control (to restore), "kind": String}
var _stack: Array = []
var _changing := false
var _toast: Label

# Rebinding: the action waiting for a key, and its button.
var _rebind_action := ""
var _rebind_button: Button
var _rebind_rows := {}
var _rebind_warning: Label
## True while the rebind waits for a controller button (not a key).
var _rebind_pad := false
var _pad_rows := {}
var _pad_warning: Label
var _credits_scroll: ScrollContainer
var _ui_scale_dragging := false


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.name = "Screens"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_fade = ColorRect.new()
	_fade.name = "Fade"
	_fade.color = Color(0.06, 0.04, 0.02, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	_fade_label = Label.new()
	_fade_label.theme_type_variation = "SubheadingLabel"
	_fade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fade_label.anchor_left = 1.0
	_fade_label.anchor_right = 1.0
	_fade_label.anchor_top = 1.0
	_fade_label.anchor_bottom = 1.0
	_fade_label.offset_left = -400
	_fade_label.offset_right = -60
	_fade_label.offset_top = -100
	_fade_label.offset_bottom = -50
	_fade_label.modulate.a = 0.0
	_fade.add_child(_fade_label)
	Settings.changed.connect(_refresh_footers)


# --- State ----------------------------------------------------------------------

func is_open() -> bool:
	return not _stack.is_empty()


func top_kind() -> String:
	return _stack.back().kind if is_open() else ""


func is_changing_scene() -> bool:
	return _changing


func _in_world() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.is_in_group("world")


func _audio(sound: String) -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_ui"):
		audio.play_ui(sound)


# --- Input ----------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if _rebind_action != "":
		_capture_rebind(event)
		return
	if not is_open() or _changing:
		return
	# Shoulder buttons flip settings tabs.
	if top_kind() == "settings" and event is InputEventJoypadButton and event.pressed:
		var dir: int = {JOY_BUTTON_LEFT_SHOULDER: -1, JOY_BUTTON_RIGHT_SHOULDER: 1}.get(event.button_index, 0)
		if dir != 0:
			var tabs := _stack.back().node.find_child("Tabs", true, false) as TabContainer
			if tabs:
				tabs.current_tab = wrapi(tabs.current_tab + dir, 0, tabs.get_tab_count())
				_focus_first(tabs.get_current_tab_control())
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _changing:
		return
	if not is_open():
		if event.is_action_pressed("pause") and _in_world() and not Events.ui_open and not get_tree().paused:
			open_pause()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		back()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause") and top_kind() == "pause":
		resume()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if _in_world() and not is_open() and not _changing and not get_tree().paused:
			open_pause()


func _process(_delta: float) -> void:
	# Let a controller's stick scroll the credits.
	if top_kind() == "credits" and is_instance_valid(_credits_scroll):
		var v := Input.get_axis("ui_up", "ui_down") + Input.get_axis("look_up", "look_down")
		if absf(v) > 0.2:
			_credits_scroll.scroll_vertical += int(v * 14.0)
		return
	# Anywhere else, the right stick scrolls the long lists (achievements,
	# controls, settings tabs) while the d-pad moves between items.
	if is_open() and InputMap.has_action("look_up") and _rebind_action == "":
		var r := Input.get_axis("look_up", "look_down")
		if absf(r) > 0.2:
			var sc := _visible_scroll(_stack.back().node)
			if sc:
				sc.scroll_vertical += int(r * 16.0)


## The first scroll list showing on a screen (the open tab's, in settings).
func _visible_scroll(node: Node) -> ScrollContainer:
	for c in node.find_children("*", "ScrollContainer", true, false):
		var sc := c as ScrollContainer
		if sc.is_visible_in_tree() and sc.get_v_scroll_bar().max_value > sc.size.y + 1.0:
			return sc
	return null


# --- Screen stack ---------------------------------------------------------------

func _push(node: Control, kind: String) -> void:
	var owner_focus := get_viewport().gui_get_focus_owner()
	if is_open():
		_stack.back().node.visible = false
	_stack.append({"node": node, "focus": owner_focus, "kind": kind})
	_root.add_child(node)
	_focus_first.call_deferred(node)
	_audio("open")
	screens_changed.emit()


## Closes the top screen (Back / Esc / B). Closing the pause menu resumes.
func back() -> void:
	if not is_open():
		return
	if top_kind() == "pause":
		resume()
		return
	_pop()


func _pop() -> void:
	var entry: Dictionary = _stack.pop_back()
	entry.node.queue_free()
	_rebind_action = ""
	_audio("close")
	if is_open():
		var below: Control = _stack.back().node
		below.visible = true
		if below.has_meta("refresh"):
			below.get_meta("refresh").call()
	var f = entry.focus
	if is_instance_valid(f) and f.is_visible_in_tree():
		f.grab_focus.call_deferred()
	elif is_open():
		_focus_first.call_deferred(_stack.back().node)
	screens_changed.emit()


func close_all() -> void:
	while is_open():
		var entry: Dictionary = _stack.pop_back()
		entry.node.queue_free()
	_rebind_action = ""
	if _held_ui:
		_held_ui = false
		Events.ui_open = false
	screens_changed.emit()


func _focus_first(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	for c in node.find_children("*", "Control", true, false):
		if c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() \
				and not (c is BaseButton and c.disabled) and not c is TabBar and not c is ScrollContainer:
			c.grab_focus()
			return


# --- Scene changes -----------------------------------------------------------------

## Fades to dark, changes scene, fades back in. Any code can use it.
func change_scene(path: String, label := "") -> void:
	if _changing:
		return
	_changing = true
	close_all()
	var to_world := path != TITLE_SCENE
	_fade_label.text = "" if to_world else label
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween().set_parallel()
	tw.tween_property(_fade, "color:a", 1.0, 0.4)
	tw.tween_property(_fade_label, "modulate:a", 1.0, 0.4)
	await tw.finished
	get_tree().paused = false
	if to_world:
		# Round 5 video review (8.3): a picture, the logo and a tip instead of
		# a black screen. The scene loads on a thread so the picture shows.
		_loading = LoadingScreen.new()
		_loading.modulate.a = 0.0
		add_child(_loading)
		_loading.set_status(label)
		tw = create_tween()
		tw.tween_property(_loading, "modulate:a", 1.0, 0.25)
		await tw.finished
		var started := Time.get_ticks_msec()
		var packed: PackedScene = null
		if ResourceLoader.load_threaded_request(path, "PackedScene") == OK:
			while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				await get_tree().process_frame
			packed = ResourceLoader.load_threaded_get(path) as PackedScene
		# Long enough to read the first tip.
		while Time.get_ticks_msec() - started < int(LOADING_MIN_SECONDS * 1000.0):
			await get_tree().process_frame
		if packed:
			get_tree().change_scene_to_packed(packed)
		else:
			get_tree().change_scene_to_file(path)
	else:
		get_tree().change_scene_to_file(path)
	# A few frames: the new scene is ready and has loaded its save.
	for i in 3:
		await get_tree().process_frame
	tw = create_tween().set_parallel()
	tw.tween_property(_fade, "color:a", 0.0, 0.6)
	tw.tween_property(_fade_label, "modulate:a", 0.0, 0.3)
	if _loading:
		tw.tween_property(_loading, "modulate:a", 0.0, 0.45)
	await tw.finished
	if _loading:
		_loading.queue_free()
		_loading = null
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_changing = false


## The loading picture while change_scene loads the world (else null).
func loading_screen() -> LoadingScreen:
	return _loading


# --- Building blocks ------------------------------------------------------------------

## A full-screen dimmed layer with a walnut panel in the middle.
## Returns the panel's VBoxContainer (the screen root is its meta "screen").
func _screen(title: String, width := 760.0, dim := 0.55) -> VBoxContainer:
	var screen := Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.01, dim)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(width, 0)
	center.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 4)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	margin.add_child(box)
	if title != "":
		var h := Label.new()
		h.text = title
		h.theme_type_variation = "HeadingLabel"
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(h)
		box.add_child(HSeparator.new())
	box.set_meta("screen", screen)
	return box


func _footer(box: VBoxContainer) -> void:
	var f := Label.new()
	f.name = "Footer"
	f.theme_type_variation = "MutedLabel"
	f.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	f.add_to_group("menu_footer")
	f.text = _footer_text()
	box.add_child(f)


func _footer_text() -> String:
	return ("(%s) choose     (%s) back     (%s / %s) switch tabs" % [Settings.pad_name("ui_accept"),
		Settings.pad_name("ui_cancel"), Settings.pad_name("tab_prev"), Settings.pad_name("tab_next")]) if Settings.using_gamepad \
		else "Enter or click: choose     Esc: back"


func _refresh_footers() -> void:
	for f in get_tree().get_nodes_in_group("menu_footer"):
		f.text = _footer_text()


func _button(text: String, on_press: Callable, variation := "") -> Button:
	var b := Button.new()
	b.text = text
	if variation != "":
		b.theme_type_variation = variation
	b.pressed.connect(on_press)
	return b


func _label(text: String, variation := "", wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	if variation != "":
		l.theme_type_variation = variation
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _show(box: VBoxContainer, kind: String) -> Control:
	var screen: Control = box.get_meta("screen")
	_push(screen, kind)
	return screen


# --- Pause menu --------------------------------------------------------------------

func open_pause() -> void:
	if is_open() or _changing:
		return
	# In an online co-op game the world keeps running for everyone else; only
	# this player's controls stop (through Events.ui_open).
	if _online():
		_held_ui = true
		Events.ui_open = true
	else:
		get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var box := _screen("Paused" if not _online() else "Menu", 520, 0.45)
	var where := ""
	var ship := get_tree().get_first_node_in_group("ship")
	if ship and ship.get("current_anchor"):
		where = "   ·   " + str(ship.current_anchor.get("island_name"))
	var info := _label("Day %d, %s%s" % [GameClock.day, _clock_text(GameClock.time_of_day), where], "MutedLabel")
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(info)
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	box.add_child(buttons)
	buttons.add_child(_button("Resume", resume, "BigButton"))
	var stuck := _button("I'm stuck: back to the ship", unstick)
	stuck.tooltip_text = "Puts you back on the Pelicarn's deck. Anything you carry comes along."
	buttons.add_child(stuck)
	var tutorial := get_node_or_null("/root/Tutorial")
	if tutorial and tutorial.has_method("is_active") and tutorial.is_active():
		buttons.add_child(_button("Skip the tutorial", func() -> void:
			tutorial.skip()
			resume()))
	buttons.add_child(_button("Play together", open_crew))
	var client := _online() and not multiplayer.is_server()
	if not client:
		buttons.add_child(_button("Save game", _save_now))
	buttons.add_child(_button("Settings", open_settings))
	buttons.add_child(_button("Controls", open_controls))
	buttons.add_child(_button("Achievements", open_achievements))
	buttons.add_child(_button("Leave the crew and go to title" if client else "Save and quit to title", _quit_to_title))
	buttons.add_child(_button("Quit to desktop" if client else "Save and quit to desktop", _quit_to_desktop))
	_toast = _label("", "MutedLabel")
	_toast.visible = false
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_color_override("font_color", GOLD)
	box.add_child(_toast)
	_footer(box)
	_show(box, "pause")


## True when playing with others over the network: menus must not pause the world.
func _online() -> bool:
	var mp := get_tree().get_multiplayer()
	return mp.has_multiplayer_peer() and not (mp.multiplayer_peer is OfflineMultiplayerPeer)


var _held_ui := false


## The player controlled on this computer (in co-op, others are remote).
func _local_player() -> Node3D:
	for p in get_tree().get_nodes_in_group("player"):
		if p.is_multiplayer_authority():
			return p
	return get_tree().get_first_node_in_group("player") as Node3D


func resume() -> void:
	close_all()
	get_tree().paused = false
	if _in_world() and not Events.ui_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_audio("close")


## "I'm stuck": puts the player back on the ship's deck and closes the pause menu.
func unstick() -> void:
	var player := _local_player()
	var ship := get_tree().get_first_node_in_group("ship") as Node3D
	if player and ship:
		player.global_position = ship.to_global(SHIP_DECK)
		if "velocity" in player:
			player.velocity = Vector3.ZERO
		Events.notify("Back aboard the Pelicarn.")
	if top_kind() == "pause":
		resume()


func _save_now() -> void:
	SaveGame.save()
	if is_instance_valid(_toast):
		_toast.text = "Game saved." if SaveGame.slot > 0 else "Game saved (test file)."
		_toast.visible = true


func _quit_to_title() -> void:
	SaveGame.save()
	var net := get_node_or_null("/root/Net")
	if net and net.is_online():
		# Don't let Net reload the world; we're heading to the title.
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		net.leave()
	SaveGame.joining = false
	change_scene(TITLE_SCENE)


func _quit_to_desktop() -> void:
	SaveGame.save()
	get_tree().quit()


func _clock_text(hours: float) -> String:
	var h := int(hours) % 24
	var m := int(fposmod(hours, 1.0) * 60.0)
	return "%02d:%02d" % [h, m]


# --- Confirm box --------------------------------------------------------------------

## A yes/no question. `on_yes` runs after the box closes; Cancel is focused first.
func confirm(text: String, yes_text: String, on_yes: Callable, danger := true) -> void:
	var box := _screen("", 560, 0.35)
	var l := _label(text, "", true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(500, 0)
	box.add_child(l)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	box.add_child(row)
	var no := _button("Cancel", _pop)
	row.add_child(no)
	row.add_child(_button(yes_text, func() -> void:
		_pop()
		on_yes.call(), "DangerButton" if danger else ""))
	_show(box, "confirm")
	no.grab_focus.call_deferred()


# --- Save slots ---------------------------------------------------------------------

## mode "new": pick a slot to start in (asks before overwriting).
## mode "load": pick a saved game to continue; each slot can be deleted.
func open_slots(mode: String) -> void:
	SaveGame.migrate_legacy()
	var titles := {"new": "New game: choose a slot", "load": "Load game", "host": "Host: pick the voyage to share"}
	var box := _screen(titles.get(mode, "Load game"), 820)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	box.add_child(list)
	var fill := func() -> void:
		for c in list.get_children():
			list.remove_child(c)
			c.queue_free()
		for i in range(1, SaveGame.SLOTS + 1):
			list.add_child(_slot_row(i, mode))
	fill.call()
	box.add_child(_button("Back", back))
	_footer(box)
	var screen := _show(box, "slots")
	screen.set_meta("refresh", func() -> void:
		fill.call()
		_focus_first.call_deferred(list))


func _slot_row(i: int, mode: String) -> Control:
	var info := SaveGame.slot_info(i)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var b := Button.new()
	b.name = "Slot%d" % i
	b.theme_type_variation = "RowButton"
	b.custom_minimum_size = Vector2(0, 88)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(b)
	var texts := VBoxContainer.new()
	texts.set_anchors_preset(Control.PRESET_FULL_RECT)
	texts.offset_left = 22
	texts.offset_right = -16
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_theme_constant_override("separation", 2)
	b.add_child(texts)
	var title := _label("", "SubheadingLabel")
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(title)
	var detail := _label("", "MutedLabel")
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(detail)
	if info.exists:
		var place: String = info.location if info.location != "" else "At sea"
		title.text = "Slot %d   ·   Day %d, %s   ·   %s" % [i, info.day, _clock_text(info.time), place]
		detail.text = "%s   ·   %d helped home   ·   played %s   ·   saved %s" % [
			info.rank, info.released, _duration(info.play_time), _date(info.saved_at)]
	else:
		title.text = "Slot %d   ·   Empty" % i
		detail.text = "Start a new voyage here." if mode == "new" else "No saved game yet."
		if mode == "load":
			b.disabled = true
			b.focus_mode = Control.FOCUS_NONE
			title.add_theme_color_override("font_color", MUTED)
	if mode == "host":
		# Host: continue a saved game or start one, then open the ship to friends.
		if not info.exists:
			title.text = "Slot %d   ·   Empty" % i
			detail.text = "Start a new voyage here with friends."
			title.remove_theme_color_override("font_color")
		b.disabled = false
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(func() -> void:
			Social.host_after_load(Settings.last_port)
			if info.exists:
				SaveGame.load_slot(i)
			else:
				SaveGame.start_new(i))
	elif mode == "new":
		b.pressed.connect(func() -> void:
			if info.exists:
				confirm("Start a new game in slot %d?\nThe saved game there (day %d, %s) will be lost." % [
					i, info.day, info.rank], "Overwrite", func() -> void: SaveGame.start_new(i))
			else:
				SaveGame.start_new(i))
	else:
		b.pressed.connect(func() -> void: SaveGame.load_slot(i))
		if info.exists:
			var del := _button("Delete", func() -> void:
				confirm("Delete the saved game in slot %d (day %d)?\nThis can't be undone." % [i, info.day],
					"Delete", func() -> void: SaveGame.delete_slot(i)), "DangerButton")
			del.custom_minimum_size = Vector2(130, 0)
			row.add_child(del)
	return row


func _duration(seconds: float) -> String:
	var minutes := int(seconds / 60.0)
	if minutes < 1:
		return "under a minute"
	if minutes < 60:
		return "%d min" % minutes
	return "%d h %02d min" % [minutes / 60, minutes % 60]


func _date(unix: int) -> String:
	if unix <= 0:
		return "earlier"
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(unix + bias)
	var months := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "%d %s, %02d:%02d" % [d.day, months[d.month - 1], d.hour, d.minute]


# --- Settings -------------------------------------------------------------------------

func open_settings() -> void:
	var box := _screen("Settings", 900)
	var tabs := TabContainer.new()
	tabs.name = "Tabs"
	tabs.custom_minimum_size = Vector2(860, 520)
	box.add_child(tabs)
	tabs.add_child(_audio_tab())
	tabs.add_child(_graphics_tab())
	tabs.add_child(_controls_tab())
	tabs.add_child(_gameplay_tab())
	tabs.tab_changed.connect(func(_t: int) -> void: _audio("tab"))
	box.add_child(_button("Back", back))
	_footer(box)
	_show(box, "settings")


func _tab(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 14)
	scroll.add_child(box)
	box.set_meta("scroll", scroll)
	return box


## One setting: its name (and a hint) on the left, the control on the right.
## The whole row lights up while its control has focus, so controller players
## can always see which setting they are on.
func _row(parent: Control, text: String, control: Control, hint := "") -> Control:
	var holder := PanelContainer.new()
	var idle := StyleBoxFlat.new()
	idle.bg_color = Color(0, 0, 0, 0)
	idle.set_corner_radius_all(8)
	idle.content_margin_left = 12
	idle.content_margin_right = 12
	idle.content_margin_top = 5
	idle.content_margin_bottom = 5
	var lit := idle.duplicate() as StyleBoxFlat
	lit.bg_color = Color(1.0, 0.78, 0.35, 0.14)
	lit.border_color = Color(1.0, 0.85, 0.45, 0.7)
	lit.set_border_width_all(2)
	holder.add_theme_stylebox_override("panel", idle)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	holder.add_child(row)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	texts.add_theme_constant_override("separation", 0)
	var name_label := _label(text)
	texts.add_child(name_label)
	if hint != "":
		texts.add_child(_label(hint, "MutedLabel"))
	row.add_child(texts)
	control.custom_minimum_size.x = maxf(control.custom_minimum_size.x, 400)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(control)
	parent.add_child(holder)
	var focusables: Array = [control] + control.find_children("*", "Control", true, false)
	for c in focusables:
		if c.focus_mode != Control.FOCUS_NONE:
			c.focus_entered.connect(func() -> void:
				holder.add_theme_stylebox_override("panel", lit)
				name_label.add_theme_color_override("font_color", GOLD))
			c.focus_exited.connect(func() -> void:
				holder.add_theme_stylebox_override("panel", idle)
				name_label.remove_theme_color_override("font_color"))
	return holder


## A slider with its value shown next to it. `fmt` turns the value into text.
func _slider(min_v: float, max_v: float, step: float, value: float, fmt: Callable,
		on_change: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step
	s.value = value
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(300, 30)
	var l := _label(fmt.call(value))
	l.custom_minimum_size = Vector2(76, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.add_theme_color_override("font_color", GOLD)
	s.value_changed.connect(func(v: float) -> void:
		l.text = fmt.call(v)
		on_change.call(v))
	h.add_child(s)
	h.add_child(l)
	h.set_meta("slider", s)
	return h


func _percent(v: float) -> String:
	return "%d%%" % roundi(v)


func _switch(on: bool, on_toggle: Callable) -> CheckButton:
	var c := CheckButton.new()
	c.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	c.button_pressed = on
	c.text = "On" if on else "Off"
	c.toggled.connect(func(v: bool) -> void:
		c.text = "On" if v else "Off"
		on_toggle.call(v))
	return c


func _options(items: Array, selected: int, on_select: Callable) -> OptionButton:
	var o := OptionButton.new()
	for item in items:
		o.add_item(item)
	o.select(selected)
	o.item_selected.connect(on_select)
	return o


func _audio_tab() -> Control:
	var box := _tab("Audio")
	var names := {"Master": "Main volume", "Music": "Music", "SFX": "Sound effects",
		"Ambient": "Ambience (sea, wind, birds)", "UI": "Menu sounds"}
	for bus in Settings.BUSES:
		_row(box, names.get(bus, bus), _slider(0, 100, 1, Settings.volumes[bus] * 100.0, _percent,
			func(v: float) -> void: Settings.set_volume(bus, v / 100.0)))
	return box.get_meta("scroll")


func _graphics_tab() -> Control:
	var box := _tab("Graphics")
	_row(box, "Window", _options(["Windowed", "Fullscreen"], 1 if Settings.fullscreen else 0,
		func(i: int) -> void: Settings.set_value("fullscreen", i == 1)))
	_row(box, "VSync", _switch(Settings.vsync, func(v: bool) -> void: Settings.set_value("vsync", v)),
		"Stops tearing; turn off for lower input lag.")
	_row(box, "Quality", _options(["Low", "Medium", "High"], Settings.quality,
		func(i: int) -> void: Settings.set_value("quality", i)),
		"Shadows, edge smoothing, grass and surface detail together.")
	_row(box, "Art style", _options(["Soft and natural", "Classic toon"], Settings.art_style,
		func(i: int) -> void: Settings.set_value("art_style", i)), "Classic toon adds bold outlines and flat shading.")
	_row(box, "Grass", _options(["Off", "Close by", "Full"], Settings.grass,
		func(i: int) -> void: Settings.set_value("grass", i)), "Grass is the biggest cost on slow computers.")
	_row(box, "Surface detail", _slider(0, 150, 10, Settings.surface_detail * 100.0, _percent,
		func(v: float) -> void: Settings.set_value("surface_detail", v / 100.0)),
		"Wood grain, stone, brass and canvas drawn on surfaces.")
	_row(box, "3D resolution", _slider(50, 100, 5, Settings.render_scale * 100.0, _percent,
		func(v: float) -> void: Settings.set_value("render_scale", v / 100.0)),
		"Lower is faster on slow computers.")
	var ui := _slider(75, 150, 5, Settings.ui_scale * 100.0, _percent, func(v: float) -> void:
		if not _ui_scale_dragging:
			Settings.set_value("ui_scale", v / 100.0))
	var ui_slider: HSlider = ui.get_meta("slider")
	ui_slider.drag_started.connect(func() -> void: _ui_scale_dragging = true)
	ui_slider.drag_ended.connect(func(_changed: bool) -> void:
		_ui_scale_dragging = false
		Settings.set_value("ui_scale", ui_slider.value / 100.0))
	_row(box, "Menu and text size", ui, "Applies when you let go of the slider.")
	_row(box, "Field of view", _slider(60, 100, 1, Settings.camera_fov,
		func(v: float) -> String: return "%d°" % roundi(v),
		func(v: float) -> void: Settings.set_value("camera_fov", v)), "How wide the camera sees.")
	return box.get_meta("scroll")


func _controls_tab() -> Control:
	var box := _tab("Controls")
	_row(box, "Mouse sensitivity", _slider(0.2, 3.0, 0.1, Settings.mouse_sensitivity / 0.003,
		func(v: float) -> String: return "%.1fx" % v,
		func(v: float) -> void: Settings.set_value("mouse_sensitivity", v * 0.003)))
	_row(box, "Controller look speed", _slider(0.5, 6.0, 0.25, Settings.stick_sensitivity,
		func(v: float) -> String: return "%.2f" % v,
		func(v: float) -> void: Settings.set_value("stick_sensitivity", v)))
	_row(box, "Invert look up/down", _switch(Settings.invert_y,
		func(v: bool) -> void: Settings.set_value("invert_y", v)))
	box.add_child(HSeparator.new())
	box.add_child(_label("Keyboard and mouse", "SubheadingLabel"))
	box.add_child(_label("Choose an action, then press the new key or mouse button. Esc cancels.", "MutedLabel", true))
	_rebind_rows = {}
	box.add_theme_constant_override("separation", 8)
	for pair in Settings.REBINDABLE:
		var b := Button.new()
		b.theme_type_variation = "RowButton"
		b.custom_minimum_size = Vector2(240, 0)
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var sb := ThemeDB.get_project_theme().get_stylebox(state, "RowButton").duplicate() as StyleBoxFlat
			sb.content_margin_top = 4
			sb.content_margin_bottom = 4
			b.add_theme_stylebox_override(state, sb)
		b.pressed.connect(_start_rebind.bind(pair[0], b))
		var row := _row(box, pair[1], b)
		_rebind_rows[pair[0]] = {"button": b, "row": row}
	_rebind_warning = _label("", "", true)
	_rebind_warning.add_theme_color_override("font_color", WARN)
	box.add_child(_rebind_warning)
	box.add_child(_button("Reset keys to defaults", func() -> void:
		Settings.reset_bindings()
		_refresh_bindings()))
	box.add_child(HSeparator.new())
	box.add_child(_label("Controller", "SubheadingLabel"))
	_row(box, "Button names", _options(Settings.PAD_STYLES, Settings.pad_style,
		func(i: int) -> void:
			Settings.set_value("pad_style", i)
			_refresh_pad_bindings()), "Auto picks them from the controller you plug in.")
	_row(box, "Rumble", _slider(0, 100, 5, Settings.rumble * 100.0, _percent,
		func(v: float) -> void: Settings.set_value("rumble", v / 100.0)), "A little shake on catches and hard landings.")
	box.add_child(_label("Choose an action, then press the new button or trigger. %s cancels." % _start_name(),
		"MutedLabel", true))
	_pad_rows = {}
	var labels := {}
	for pair in Settings.REBINDABLE:
		labels[pair[0]] = pair[1]
	for action in Settings.PAD_REBINDABLE:
		var b := Button.new()
		b.theme_type_variation = "RowButton"
		b.custom_minimum_size = Vector2(240, 0)
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var sb := ThemeDB.get_project_theme().get_stylebox(state, "RowButton").duplicate() as StyleBoxFlat
			sb.content_margin_top = 4
			sb.content_margin_bottom = 4
			b.add_theme_stylebox_override(state, sb)
		b.pressed.connect(_start_rebind.bind(action, b, true))
		var row := _row(box, labels.get(action, action), b)
		_pad_rows[action] = {"button": b, "row": row}
	_pad_warning = _label("", "", true)
	_pad_warning.add_theme_color_override("font_color", WARN)
	box.add_child(_pad_warning)
	box.add_child(_button("Reset controller buttons to defaults", func() -> void:
		Settings.reset_pad_bindings()
		_refresh_pad_bindings()))
	box.add_child(_label(_controller_text(), "MutedLabel", true))
	_refresh_bindings()
	_refresh_pad_bindings()
	return box.get_meta("scroll")


func _gameplay_tab() -> Control:
	var box := _tab("Gameplay")
	_row(box, "Show hints", _switch(Settings.show_hints, func(v: bool) -> void: Settings.set_value("show_hints", v)),
		"Tips and key prompts while you learn the ropes.")
	_row(box, "Hide the goal line", _switch(Settings.hide_goal, func(v: bool) -> void: Settings.set_value("hide_goal", v)),
		"Hides \"Goal: ...\" at the top of the screen.")
	return box.get_meta("scroll")


# --- Key rebinding ------------------------------------------------------------------------

func _keys_of(action: String) -> Array:
	var out := []
	if InputMap.has_action(action):
		for e in InputMap.action_get_events(action):
			if e is InputEventKey or e is InputEventMouseButton:
				out.append(e)
	return out


func _main_key(action: String) -> String:
	var keys := _keys_of(action)
	return Settings.event_name(keys[0]) if not keys.is_empty() else "(none)"


func _refresh_bindings() -> void:
	var used := {}
	for action in _rebind_rows:
		var key_text := _main_key(action)
		used[key_text] = used.get(key_text, []) + [action]
	var clashes := []
	for action in _rebind_rows:
		var b: Button = _rebind_rows[action].button
		if not is_instance_valid(b):
			continue
		var key_text := _main_key(action)
		b.text = key_text
		var clash: bool = used[key_text].size() > 1
		b.add_theme_color_override("font_color", WARN if clash else CREAM)
		if clash and not key_text in clashes:
			clashes.append(key_text)
	if is_instance_valid(_rebind_warning):
		var lines := []
		for key_text in clashes:
			var labels := []
			for pair in Settings.REBINDABLE:
				if pair[0] in used[key_text]:
					labels.append(pair[1])
			lines.append("Careful: %s is used for %s." % [key_text, " and ".join(labels)])
		_rebind_warning.text = "\n".join(lines)
		_rebind_warning.visible = not lines.is_empty()


func _start_rebind(action: String, b: Button, pad := false) -> void:
	_rebind_action = action
	_rebind_button = b
	_rebind_pad = pad
	b.text = "Press a button..." if pad else "Press a key..."
	b.add_theme_color_override("font_color", GOLD)


func _finish_rebind(event: InputEvent) -> void:
	var action := _rebind_action
	_rebind_action = ""
	if event:
		if _rebind_pad:
			Settings.rebind_pad(action, event)
		else:
			Settings.rebind(action, event)
	_rebind_pad = false
	_refresh_bindings()
	_refresh_pad_bindings()
	if is_instance_valid(_rebind_button) and _rebind_button.is_inside_tree():
		_rebind_button.grab_focus.call_deferred()


func _capture_rebind(event: InputEvent) -> void:
	if _rebind_pad:
		_capture_pad_rebind(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		if event.physical_keycode == KEY_ESCAPE or event.keycode == KEY_ESCAPE:
			_finish_rebind(null)
			return
		var k := InputEventKey.new()
		if event.physical_keycode != 0:
			k.physical_keycode = event.physical_keycode
		else:
			k.keycode = event.keycode
		_finish_rebind(k)
	elif event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN,
				MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
			return
		var m := InputEventMouseButton.new()
		m.button_index = event.button_index
		_finish_rebind(m)
	elif event is InputEventJoypadButton and event.pressed:
		# Controller buttons are fixed; any pad button cancels.
		get_viewport().set_input_as_handled()
		_finish_rebind(null)
	elif event is InputEventKey or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()


## Waiting for a controller button: Start (Menu) or Esc cancels; sticks and
## small trigger touches are ignored.
func _capture_pad_rebind(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton \
			or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and (event.physical_keycode == KEY_ESCAPE or event.keycode == KEY_ESCAPE):
		_finish_rebind(null)
		return
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START:
		_finish_rebind(null)
		return
	var e: InputEvent = Settings.pad_event_from(event)
	if e:
		_finish_rebind(e)


func _start_name() -> String:
	var n: String = Settings.pad_name("pause")
	return n if n != "" else "Menu"


func _refresh_pad_bindings() -> void:
	var used := {}
	for action in _pad_rows:
		var t := _pad_main(action)
		used[t] = used.get(t, []) + [action]
	var lines := []
	for action in _pad_rows:
		var b: Button = _pad_rows[action].button
		if not is_instance_valid(b):
			continue
		var t := _pad_main(action)
		b.text = t
		var clash: bool = used[t].size() > 1 and t != "(none)"
		b.add_theme_color_override("font_color", WARN if clash else CREAM)
	for t in used:
		if used[t].size() > 1 and t != "(none)":
			var labels := []
			for pair in Settings.REBINDABLE:
				if pair[0] in used[t]:
					labels.append(pair[1])
			lines.append("Careful: %s is used for %s." % [t, " and ".join(labels)])
	if is_instance_valid(_pad_warning):
		_pad_warning.text = "\n".join(lines)
		_pad_warning.visible = not lines.is_empty()


func _pad_main(action: String) -> String:
	var evs: Array = Settings.pad_events(action)
	return Settings.event_name(evs[0]) if not evs.is_empty() else "(none)"


# --- Controls list ---------------------------------------------------------------------------

func _pad_names(action: String) -> String:
	var names := []
	if InputMap.has_action(action):
		for e in InputMap.action_get_events(action):
			var n := ""
			if e is InputEventJoypadButton:
				n = Settings.event_name(e)
			elif e is InputEventJoypadMotion:
				n = {JOY_AXIS_LEFT_X: "Left stick", JOY_AXIS_LEFT_Y: "Left stick",
					JOY_AXIS_RIGHT_X: "Right stick", JOY_AXIS_RIGHT_Y: "Right stick",
					JOY_AXIS_TRIGGER_LEFT: "LT", JOY_AXIS_TRIGGER_RIGHT: "RT"}.get(e.axis, "")
			if n != "" and not n in names:
				names.append(n)
	return " / ".join(names) if not names.is_empty() else "-"


func _key_names(action: String) -> String:
	var names := []
	for e in _keys_of(action):
		var n := Settings.event_name(e)
		if not n in names:
			names.append(n)
	return " / ".join(names) if not names.is_empty() else "-"


func _controller_text() -> String:
	return "Always the same: left stick walks, right stick looks around, %s pauses.\n" % _start_name() \
		+ "In menus: d-pad or stick to move, %s to choose, %s to go back, %s / %s for tabs." % [
			Settings.pad_name("ui_accept"), Settings.pad_name("ui_cancel"), Settings.pad_name("tab_prev"),
			Settings.pad_name("tab_next")]


func open_controls() -> void:
	var box := _screen("Controls", 860)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(800, 470)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", 24)
	scroll.add_child(pad)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 10)
	pad.add_child(grid)
	for h in ["Action", "Keyboard and mouse", "Controller"]:
		grid.add_child(_label(h, "SubheadingLabel"))
	var rows := [["Look around", "Mouse", "Right stick"]]
	for pair in Settings.REBINDABLE:
		rows.append([pair[1], _key_names(pair[0]), _pad_names(pair[0])])
	rows.append(["Pause menu", "Esc", _pad_names("pause")])
	rows.append(["Close a screen / go back", "Esc", _pad_names("ui_cancel")])
	rows.append(["Map: zoom / look around", "Wheel / drag", "%s %s / Right stick" % [_pad_names("zoom_out"), _pad_names("zoom_in")]])
	rows.append(["Notebook: other seas", "Click the tabs", "%s / %s" % [_pad_names("tab_prev"), _pad_names("tab_next")]])
	rows.append(["Mini-games: directions", "Move keys / mouse", "Left stick or d-pad"])
	for r in rows:
		var a := _label(r[0])
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(a)
		var k := _label(r[1], "KeyLabel")
		k.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		grid.add_child(k)
		var p := _label(r[2], "KeyLabel")
		p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		grid.add_child(p)
	box.add_child(_label("Change keys in Settings > Controls.", "MutedLabel"))
	box.add_child(_button("Back", back))
	_footer(box)
	_show(box, "controls")


# --- Credits ------------------------------------------------------------------------------------

func open_credits() -> void:
	var box := _screen("Credits", 820)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(780, 500)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_credits_scroll = scroll
	box.add_child(scroll)
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override("bold_font_size", 24)
	text.text = _credits_bbcode()
	scroll.add_child(text)
	box.add_child(_button("Back", back))
	_footer(box)
	_show(box, "credits")


func _credits_bbcode() -> String:
	var gold := GOLD.to_html(false)
	var muted := MUTED.to_html(false)
	var t := "[center]"
	t += "[font=res://assets/fonts/Fredoka.ttf][font_size=44][color=#%s]Pelicarn[/color][/font_size][/font]\n" % gold
	t += "[color=#%s]A flying rescue for wild things[/color]\n\n" % muted
	t += "[b]A game by Romke[/b]\n\n"
	t += "[color=#%s][b]Creature and world art[/b][/color]\nOriginal, made for Pelicarn\n\n" % gold
	t += "[color=#%s][b]Character bodies, outfits, hair and animations[/b][/color]\nQuaternius (quaternius.com), CC0\n\n" % gold
	t += "[color=#%s][b]Camera moments[/b][/color]\nPhantom Camera by Marcus Skov, MIT License\n\n" % gold
	t += "[color=#%s][b]Music and sound[/b][/color]\nOriginal, made for Pelicarn\n\n" % gold
	t += "[color=#%s][b]Fonts[/b][/color]\nFredoka and Nunito, SIL Open Font License 1.1\n\n" % gold
	t += "[color=#%s][b]Built with Godot Engine[/b][/color]\ngodotengine.org\n\n" % gold
	t += "Thank you for playing, and for looking after the wild things.\n\n"
	t += "[/center]"
	t += "[font_size=15][color=#%s]Godot Engine licence\n\n%s[/color][/font_size]" % [
		muted, Engine.get_license_text().strip_edges()]
	return t


# --- Achievements ---------------------------------------------------------------------------

## Every achievement, grouped, with progress. Secret ones stay hidden until earned.
func open_achievements() -> void:
	var ach := get_node_or_null("/root/Achievements")
	var box := _screen("Achievements", 820)
	if ach == null:
		box.add_child(_label("Achievements aren't available.", "MutedLabel"))
		box.add_child(_button("Back", back))
		_show(box, "achievements")
		return
	var summary := _label("%d of %d earned" % [ach.unlocked_count(), ach.total()], "SubheadingLabel")
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(summary)
	var scroll := ScrollContainer.new()
	scroll.name = "AchievementList"
	scroll.custom_minimum_size = Vector2(780, 520)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.focus_mode = Control.FOCUS_ALL
	# D-pad / stick up and down scroll the list while it has focus; only at
	# the end does down move on to Back (playtest round 4, B6).
	scroll.gui_input.connect(func(e: InputEvent) -> void: _scroll_by_pad(scroll, e))
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	for group in AchievementsDB.GROUPS:
		var defs: Array = AchievementsDB.LIST.filter(func(a): return a.group == group)
		if defs.is_empty():
			continue
		var got := defs.filter(func(a): return ach.is_unlocked(a.id)).size()
		var head := _label("%s   %d / %d" % [group, got, defs.size()], "SubheadingLabel")
		head.add_theme_color_override("font_color", GOLD)
		list.add_child(head)
		for def in defs:
			list.add_child(_achievement_row(ach, def))
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 8)
		list.add_child(gap)
	box.add_child(_button("Back", back))
	_footer(box)
	_show(box, "achievements")
	scroll.grab_focus.call_deferred()


## Up / down (keys, d-pad, stick) scroll a focused list a step; at its ends
## the event goes on and focus moves as usual.
const PAD_SCROLL_STEP := 90


func _scroll_by_pad(scroll: ScrollContainer, e: InputEvent) -> void:
	var step := 0
	if e.is_action_pressed("ui_down", true):
		step = 1
	elif e.is_action_pressed("ui_up", true):
		step = -1
	if step == 0:
		return
	var bar := scroll.get_v_scroll_bar()
	var last := int(bar.max_value - bar.page)
	if (step > 0 and scroll.scroll_vertical >= last - 1) or (step < 0 and scroll.scroll_vertical <= 0):
		return
	scroll.scroll_vertical = clampi(scroll.scroll_vertical + step * PAD_SCROLL_STEP, 0, maxi(last, 0))
	scroll.accept_event()


func _achievement_row(ach: Node, def: Dictionary) -> Control:
	var done: bool = ach.is_unlocked(def.id)
	var secret: bool = def.get("hidden", false) and not done
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	# A wax seal: bright once earned, faded while still to do.
	var mark: Control = HudIcon.make("seal", 36)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.modulate = Color.WHITE if done else Color(1, 1, 1, 0.22)
	row.add_child(mark)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	var title := _label("Secret achievement" if secret else str(def.title))
	if not done:
		title.add_theme_color_override("font_color", MUTED)
	col.add_child(title)
	var text := _label("Keep exploring to find this one." if secret else str(def.text), "MutedLabel", true)
	col.add_child(text)
	var right := _label("", "MutedLabel")
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.custom_minimum_size = Vector2(110, 0)
	if done:
		right.text = _date(int(ach.earned[def.id]))
	elif not secret:
		var pr: Array = ach.progress(def.id)
		if int(pr[1]) > 1:
			right.text = "%d / %d" % [pr[0], pr[1]]
	row.add_child(right)
	return row


# --- Play together (co-op) ------------------------------------------------------------

## From the title screen: your name and look, host a voyage or join a friend.
func open_play_together() -> void:
	var box := _screen("Play together", 900)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	box.add_child(cols)
	cols.add_child(_profile_editor())
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 12)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)

	right.add_child(_label("Host", "SubheadingLabel"))
	right.add_child(_label("Share one of your saves. Friends join your ship and help with everything; it all saves to your slot.", "MutedLabel", true))
	var port_row := HBoxContainer.new()
	port_row.add_child(_label("Port  "))
	var port := SpinBox.new()
	port.min_value = 1024
	port.max_value = 65535
	port.value = Settings.last_port
	port.value_changed.connect(func(v: float) -> void:
		Settings.last_port = int(v)
		Settings.save_settings())
	port_row.add_child(port)
	right.add_child(port_row)
	right.add_child(_button("Host a game", func() -> void: open_slots("host"), "BigButton"))
	right.add_child(HSeparator.new())

	right.add_child(_label("Join", "SubheadingLabel"))
	right.add_child(_label("Ask your host for their address (and port, if they changed it).", "MutedLabel", true))
	var addr := LineEdit.new()
	addr.name = "JoinAddress"
	addr.placeholder_text = "Host address, e.g. 192.168.1.20"
	addr.text = Settings.last_address
	right.add_child(addr)
	var join := func() -> void:
		var a := addr.text.strip_edges()
		var p := Settings.last_port
		if ":" in a and a.count(":") == 1:
			p = int(a.get_slice(":", 1))
			a = a.get_slice(":", 0)
		if a == "":
			return
		close_all()
		Social.join_after_load(a, p)
	addr.text_submitted.connect(func(_t: String) -> void: join.call())
	right.add_child(_button("Join a friend", join, "BigButton"))
	right.add_child(_label("Up to %d players. Playing over the internet needs the host's port forwarded for now; Steam invites come later." % Net.MAX_PLAYERS, "MutedLabel", true))

	box.add_child(_button("Back", back))
	_footer(box)
	_show(box, "play_together")


## In the world (pause menu): who's aboard, open your ship to friends or leave.
func open_crew() -> void:
	var box := _screen("Play together", 900)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	box.add_child(cols)
	cols.add_child(_profile_editor())
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 12)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	var status := _label("", "MutedLabel", true)
	right.add_child(_label("Crew aboard", "SubheadingLabel"))
	var roster := VBoxContainer.new()
	right.add_child(roster)
	var fill := func() -> void:
		for c in roster.get_children():
			c.queue_free()
		if not Net.is_online():
			roster.add_child(_label("Just you. Open your ship and friends can join.", "", true))
		else:
			var ids: Array = Net.slots.keys()
			ids.sort_custom(func(a, b) -> bool: return Net.slot_of(a) < Net.slot_of(b))
			for id in ids:
				var l := _label("%s%s%s" % [Social.display_name(id), "  (host)" if id == 1 else "",
					"  (you)" if id == multiplayer.get_unique_id() else ""])
				l.add_theme_color_override("font_color", Net.slot_color(id))
				roster.add_child(l)
		status.text = Net.status
	fill.call()
	var refresh := func() -> void:
		if is_instance_valid(roster):
			fill.call()
	Net.roster_changed.connect(refresh)
	Social.profiles_changed.connect(refresh)
	box.tree_exited.connect(func() -> void:
		if Net.roster_changed.is_connected(refresh):
			Net.roster_changed.disconnect(refresh)
		if Social.profiles_changed.is_connected(refresh):
			Social.profiles_changed.disconnect(refresh))
	right.add_child(status)
	if not Net.is_online():
		var addrs := _lan_addresses()
		right.add_child(_label("Friends on your network join with: %s  (port %d)" % [
			", ".join(addrs) if not addrs.is_empty() else "your computer's address", Settings.last_port], "MutedLabel", true))
		right.add_child(_button("Open my ship to friends", func() -> void:
			var err: Error = Net.host(Settings.last_port)
			if err == OK:
				Events.notify("Your ship is open to friends on port %d." % Settings.last_port)
			back()
			open_crew(), "BigButton"))
	elif multiplayer.is_server():
		right.add_child(_button("Close the ship (friends leave)", func() -> void:
			confirm("Close the ship? Your friends will be sent back to their own games.", "Close", func() -> void:
				Net.leave()
				back()), "DangerButton"))
	else:
		right.add_child(_button("Leave the crew", func() -> void:
			confirm("Leave your friends' ship and go back to the title screen?", "Leave", _quit_to_title), "DangerButton"))
	right.add_child(_label("Chat: %s     Emote wheel: hold %s" % [Settings.key_name("chat"), Settings.key_name("emote")], "MutedLabel"))
	box.add_child(_button("Back", back))
	_footer(box)
	_show(box, "crew")


func _lan_addresses() -> Array:
	var out := []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			out.append(a)
	return out.slice(0, 3)


## Name field, a turning preview of your crewmate and colour pickers.
func _profile_editor() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.custom_minimum_size = Vector2(360, 0)
	col.add_child(_label("You", "SubheadingLabel"))
	var name_edit := LineEdit.new()
	name_edit.name = "PlayerName"
	name_edit.max_length = Social.MAX_NAME
	name_edit.text = Settings.player_name
	name_edit.placeholder_text = "Your name"
	name_edit.text_changed.connect(func(t: String) -> void:
		if t.strip_edges() != "":
			Social.set_my_name(t))
	col.add_child(name_edit)

	var vpc := SubViewportContainer.new()
	vpc.stretch = true
	vpc.custom_minimum_size = Vector2(360, 260)
	col.add_child(vpc)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vpc.add_child(vp)
	var model: Node3D = load("res://assets/characters/player/player.glb").instantiate()
	model.name = "Preview"
	vp.add_child(model)
	var anim := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim and anim.has_animation("idle"):
		anim.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
		anim.play("idle")
	var cam := Camera3D.new()
	# Set as a transform: the screen may not be in the tree yet, and look_at
	# needs it to be (playtest round 4, B10).
	cam.transform = Transform3D(Basis(), Vector3(0, 0.95, 2.5)).looking_at(Vector3(0, 0.85, 0), Vector3.UP)
	cam.fov = 38
	vp.add_child(cam)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, 30, 0)
	vp.add_child(light)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.8, 0.75)
	env.environment.ambient_light_energy = 0.6
	vp.add_child(env)
	model.create_tween().set_loops().tween_property(model, "rotation:y", TAU, 9.0).from(0.0)
	Social.apply_look_to(model, Settings.look)

	# Headgear: one of the four crew looks.
	var hat_row := HBoxContainer.new()
	hat_row.add_theme_constant_override("separation", 6)
	var hl := _label("Hat")
	hl.custom_minimum_size = Vector2(96, 0)
	hat_row.add_child(hl)
	var hat_buttons: Array = []
	for i in Social.HATS:
		var hb := Button.new()
		hb.text = CrewLook.look_name(i)
		hb.toggle_mode = true
		hb.button_pressed = int(Settings.look.get("hat", 0)) == i
		hb.add_theme_font_size_override("font_size", 16)
		hat_buttons.append(hb)
		hb.pressed.connect(func() -> void:
			Social.set_my_look("hat", i)
			Social.apply_look_to(model, Settings.look)
			for j in hat_buttons.size():
				hat_buttons[j].set_pressed_no_signal(j == i))
		hat_row.add_child(hb)
	col.add_child(hat_row)
	for part in Social.LOOK_PARTS:
		var info: Array = Social.LOOK_PARTS[part]
		var palette: Array = info[1]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var l := _label(info[0])
		l.custom_minimum_size = Vector2(96, 0)
		row.add_child(l)
		var swatches: Array = []
		for i in palette.size():
			var sw := Button.new()
			sw.custom_minimum_size = Vector2(30, 30)
			sw.tooltip_text = "%s colour %d" % [info[0], i + 1]
			var sb := StyleBoxFlat.new()
			sb.bg_color = palette[i]
			sb.set_corner_radius_all(15)
			sb.set_border_width_all(2)
			sb.border_color = Color(0.2, 0.12, 0.06)
			var sel := sb.duplicate() as StyleBoxFlat
			sel.border_color = GOLD
			sel.set_border_width_all(4)
			sw.set_meta("normal", sb)
			sw.set_meta("selected", sel)
			for state in ["normal", "hover", "pressed", "focus"]:
				sw.add_theme_stylebox_override(state, sb if state != "focus" else sel)
			swatches.append(sw)
			var pick := func() -> void:
				Social.set_my_look(part, i)
				Social.apply_look_to(model, Settings.look)
				for j in swatches.size():
					var st: StyleBox = swatches[j].get_meta("selected" if j == i else "normal")
					swatches[j].add_theme_stylebox_override("normal", st)
					swatches[j].add_theme_stylebox_override("hover", st)
			sw.pressed.connect(pick)
			row.add_child(sw)
		var current := int(Settings.look.get(part, 0))
		if current < swatches.size():
			var st: StyleBox = swatches[current].get_meta("selected")
			swatches[current].add_theme_stylebox_override("normal", st)
			swatches[current].add_theme_stylebox_override("hover", st)
		col.add_child(row)
	return col
