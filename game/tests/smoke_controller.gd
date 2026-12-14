extends SceneTree
# Headless test for controller (gamepad) support. From the repo root:
#   godot --headless --path game --script res://tests/smoke_controller.gd
# Checks: every gameplay action has a controller button, prompts switch to
# controller names (Xbox / PlayStation / Nintendo), controller rebinding saves
# and resets, the mini-games take one tap per stick push (and the d-pad), the
# focus rescue for mouse-made screens, and the map / notebook / HUD screens
# with a controller. Run it with its own XDG_DATA_HOME (it writes settings.cfg).
var settings
var failures := 0
var FieldUI
var TreatUI


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	if not ok:
		failures += 1


func frames(n: int) -> void:
	for i in n:
		await process_frame


func _initialize():
	settings = root.get_node("Settings")
	FieldUI = load("res://scripts/care/field_aid_ui.gd")
	TreatUI = load("res://scripts/care/treatment_ui.gd")
	run.call_deferred()


func run():
	await frames(2)
	check_bindings()
	check_names()
	check_rebind()
	await check_dirs()
	await check_minigames()
	await check_focus_rescue()
	await check_world()
	print("FAILURES ", failures)
	quit(1 if failures > 0 else 0)


func _has_pad(action: String) -> bool:
	if not InputMap.has_action(action):
		return false
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton or e is InputEventJoypadMotion:
			return true
	return false


func check_bindings():
	print("1. every action has a controller binding")
	var actions := ["move_forward", "move_back", "move_left", "move_right", "look_left", "look_right",
		"look_up", "look_down", "jump", "sprint", "interact", "crouch", "toss", "lantern", "open_archive",
		"toggle_camera", "time_skip", "helm_map", "emote", "pause", "ui_accept", "ui_cancel", "ui_up",
		"ui_down", "ui_left", "ui_right", "tab_prev", "tab_next", "zoom_in", "zoom_out"]
	var missing := actions.filter(func(a): return not _has_pad(a))
	check(missing.is_empty(), "controller bindings for all play actions (missing: %s)" % [missing])
	for action in settings.PAD_REBINDABLE:
		check(not settings.pad_events(action).is_empty(), "%s has a button or trigger" % action)
	# Each game button does one thing in play (menus and screens reuse some).
	var used := {}
	for action in settings.PAD_REBINDABLE:
		var n: String = settings.event_name(settings.pad_events(action)[0])
		used[n] = used.get(n, []) + [action]
	var clashes := used.keys().filter(func(k): return used[k].size() > 1)
	check(clashes.is_empty(), "no two play actions share a controller button (%s)" % [clashes.map(func(k): return used[k])])


func check_names():
	print("2. prompts follow the device")
	settings.using_gamepad = false
	check(settings.key_name("interact") == "E", "keyboard: interact is E (%s)" % settings.key_name("interact"))
	settings.using_gamepad = true
	settings.pad_style = 1
	check(settings.key_name("interact") == "X", "Xbox: interact is X (%s)" % settings.key_name("interact"))
	check(settings.key_name("sprint") == "LT", "Xbox: sprint is LT (%s)" % settings.key_name("sprint"))
	check(settings.key_name("jump") == "A", "Xbox: jump is A")
	check(settings.key_name("move_forward") == "Stick up", "move forward reads as the stick (%s)" % settings.key_name("move_forward"))
	settings.pad_style = 2
	check(settings.key_name("interact") == "Square", "PlayStation: interact is Square (%s)" % settings.key_name("interact"))
	check(settings.key_name("sprint") == "L2", "PlayStation: sprint is L2")
	settings.pad_style = 3
	check(settings.key_name("jump") == "B", "Nintendo: jump is B (bottom button)")
	settings.pad_style = 0
	check(settings.pad_family() == "xbox", "auto with no pad plugged in = Xbox names")
	check(HudStyle.token_name("back") in ["B", "Esc"], "{back} names a key")
	var plain := HudStyle.keys_plain("Press {interact} to help")
	check(plain.begins_with("Press ") and plain.find("{") < 0, "keys_plain fills tokens (%s)" % plain)
	check(HudStyle.keyify("{interact} go").find("[bgcolor") >= 0, "keyify draws key caps")
	settings.using_gamepad = false


func check_rebind():
	print("3. controller rebinding")
	var y := InputEventJoypadButton.new()
	y.button_index = JOY_BUTTON_Y
	y.pressed = true
	var e: InputEvent = settings.pad_event_from(y)
	check(e != null, "a pressed button can be bound")
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = 1.0
	check(settings.pad_event_from(stick) == null, "the sticks can't be bound (they stay walk / look)")
	var rt := InputEventJoypadMotion.new()
	rt.axis = JOY_AXIS_TRIGGER_RIGHT
	rt.axis_value = 0.9
	check(settings.pad_event_from(rt) != null, "a pulled trigger can be bound")
	settings.rebind_pad("interact", e)
	var evs: Array = settings.pad_events("interact")
	check(evs.size() == 1 and evs[0].button_index == JOY_BUTTON_Y, "interact is now Y only")
	check(InputMap.action_has_event("interact", _key_e()), "the keyboard key is untouched")
	# Saved and loaded again.
	settings.save_settings()
	settings.reset_pad_bindings()
	check(settings.pad_events("interact")[0].button_index == JOY_BUTTON_X, "reset puts X back")
	settings.rebind_pad("interact", e)
	settings.pad_bindings = {}
	var cfg := ConfigFile.new()
	cfg.load(settings.PATH)
	var saved: Dictionary = cfg.get_value("controls", "pad_bindings", {})
	check(saved.has("interact"), "controller bindings are saved in settings.cfg")
	settings.reset_pad_bindings()
	cfg.set_value("controls", "pad_bindings", saved)
	cfg.save(settings.PATH)
	settings.load_settings()
	check(settings.pad_events("interact")[0].button_index == JOY_BUTTON_Y, "and loaded back")
	settings.reset_pad_bindings()
	check(settings.pad_events("interact")[0].button_index == JOY_BUTTON_X, "reset again")


func _key_e() -> InputEventKey:
	for ev in InputMap.action_get_events("interact"):
		if ev is InputEventKey:
			return ev
	return InputEventKey.new()


func _motion(axis: int, v: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = v
	return e


func _pad(b: int, down := true) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = down
	return e


func check_dirs():
	print("4. directions for mini-games")
	var d := DirInput.new()
	var got := []
	for v in [0.3, 0.65, 0.8, 0.95, 1.0, 0.9]:
		var r: int = d.pressed(_motion(JOY_AXIS_LEFT_X, v))
		if r >= 0:
			got.append(r)
	check(got == [1], "holding the stick right is one tap (%s)" % [got])
	d.pressed(_motion(JOY_AXIS_LEFT_X, 0.1))
	check(d.pressed(_motion(JOY_AXIS_LEFT_X, 0.9)) == 1, "back to the middle and again is a second tap")
	check(d.pressed(_motion(JOY_AXIS_LEFT_Y, -0.9)) == 0, "stick up = up")
	check(d.pressed(_pad(JOY_BUTTON_DPAD_LEFT)) == 3, "d-pad left = left")
	var w := InputEventKey.new()
	w.physical_keycode = KEY_W
	w.pressed = true
	check(d.pressed(w) == 0, "W = up")
	await frames(1)


func check_minigames():
	print("5. mini-games with a controller")
	var u = FieldUI.new()
	u.game = "untangle"
	u.creature_name = "puffin"
	root.add_child(u)
	u.start_now()
	await frames(1)
	var before: int = u._loops
	var dir: int = u._end_dir
	var axis := JOY_AXIS_LEFT_X if dir % 2 == 1 else JOY_AXIS_LEFT_Y
	var sign := 1.0 if dir in [1, 2] else -1.0
	for v in [0.4, 0.7, 0.9, 1.0, 0.95]:
		u._input(_motion(axis, v * sign))
	check(u._loops == before + 1, "untangle: one stick push = one loop (%d -> %d)" % [before, u._loops])
	u.simulate(0.5)
	await frames(1)
	var t = TreatUI.new()
	t.game = "medicine"
	root.add_child(t)
	await frames(1)
	check(not t._started, "table game waits for the player")
	t._input(_pad(JOY_BUTTON_A))
	check(t._started, "a controller button starts the clock")
	t._hold_override = -1
	t.simulate(0.5)
	var w = TreatUI.new()
	w.game = "wash"
	root.add_child(w)
	await frames(1)
	w._started = true
	var spot: int = w._spot_dir
	var btn: int = [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT][spot]
	w._input(_pad(btn))
	check(w._spot_dirt < 1.0, "wash: the d-pad scrubs the lit spot")
	w.simulate(0.5)
	await frames(2)


func check_focus_rescue():
	print("6. focus rescue on mouse-made screens")
	var layer := CanvasLayer.new()
	layer.layer = 5
	root.add_child(layer)
	var box := VBoxContainer.new()
	box.position = Vector2(100, 100)
	layer.add_child(box)
	var off := Button.new()
	off.text = "locked"
	off.disabled = true
	box.add_child(off)
	var on := Button.new()
	on.text = "go"
	box.add_child(on)
	await frames(2)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	root.gui_release_focus()
	settings.using_gamepad = true
	var e := _pad(JOY_BUTTON_DPAD_DOWN)
	settings._rescue_focus(e)
	check(root.gui_get_focus_owner() == on, "a d-pad press focuses the screen's first enabled button")
	root.gui_release_focus()
	settings._rescue_focus(_pad(JOY_BUTTON_A))
	check(root.gui_get_focus_owner() == null, "A alone never presses or focuses an unseen button")
	layer.queue_free()
	settings.using_gamepad = false
	await frames(1)


func check_world():
	print("7. world screens with a controller")
	var scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await frames(30)
	var hud = scene.find_child("HUD", true, false)
	check(hud != null, "HUD found")
	if hud == null:
		return
	settings.using_gamepad = true
	# Notebook: LB / RB turn the seas, B closes.
	hud._toggle_archive()
	await frames(3)
	var nb = hud._archive_panel
	var sea_before: String = nb._sea
	nb._input(_action_event("tab_next"))
	check(nb._sea != sea_before, "RB turns to the next sea (%s -> %s)" % [sea_before, nb._sea])
	await frames(3)
	var f = root.gui_get_focus_owner()
	check(f != null and f.has_meta("species"), "a species tile has focus")
	hud._input(_pad(JOY_BUTTON_B))
	check(not nb.visible, "B closes the notebook")
	await frames(2)
	# Map: opens with an island pin focused, B closes, stick pans.
	hud._open_map()
	await frames(4)
	var owner = root.gui_get_focus_owner()
	check(owner is BaseButton and hud._map_panel.is_ancestor_of(owner), "the map opens with an island pin focused")
	check(hud._map_hint.text.find("Esc") < 0, "the map footer names the controller button (%s)" % hud._map_hint.text)
	hud._input(_pad(JOY_BUTTON_B))
	check(not hud._map_panel.visible, "B closes the map")
	await frames(2)
	# Workshop: opens with a Build button focused.
	hud._open_workshop()
	await frames(4)
	owner = root.gui_get_focus_owner()
	check(owner is BaseButton and hud._workshop_panel.is_ancestor_of(owner), "the workshop opens with a button focused")
	hud._input(_pad(JOY_BUTTON_B))
	check(not hud._workshop_panel.visible, "B closes the workshop")
	# Emote wheel (round 4, B5): pad words, the player stands still, and it
	# stays clear of a big island title.
	var sui = root.find_child("SocialUI", true, false)
	check(sui != null, "the social UI is there")
	if sui:
		var ev: Node = root.get_node("Events")
		sui._open_wheel()
		check(sui._wheel_hint.text == "Tilt and let go", "on a pad the wheel says 'Tilt and let go' (%s)" % sui._wheel_hint.text)
		check(ev.ui_open, "the left stick doesn't walk while the wheel is up (ui_open)")
		sui._close_wheel(false)
		check(not ev.ui_open, "closing the wheel frees the player again")
		hud._moments.title("ARRIVING AT", "Puffin Isle", "", 3.0)
		await frames(2)
		var title_rect: Rect2 = hud.title_rect()
		sui._open_wheel()
		var top_item := INF
		for p in sui._wheel_items.values():
			top_item = minf(top_item, sui._wheel.position.y + (p as Control).position.y)
		check(title_rect.has_area() and top_item > title_rect.end.y, "the wheel sits below the island title (item top %.0f, title bottom %.0f)" % [top_item, title_rect.end.y])
		sui._close_wheel(false)
		settings.using_gamepad = false
		sui._open_wheel()
		check(sui._wheel_hint.text == "Point and let go", "with mouse and keys it says 'Point and let go'")
		sui._close_wheel(false)
	settings.using_gamepad = false
	await frames(2)


func _action_event(action: String) -> InputEvent:
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton:
			var p := (e as InputEventJoypadButton).duplicate() as InputEventJoypadButton
			p.pressed = true
			return p
	return InputEventAction.new()
