extends Control
## Tutorial cards for the HUD: the current step (right side, ticks off with a
## check mark), one-off tip cards below it, and crew chatter (bottom left).
## Driven by the Tutorial autoload's signals; never takes input.

const CARD_WIDTH := 372.0
const TIP_SECONDS := 11.0
const SAY_SECONDS := 4.6

var _tutorial: Node
var _step_card: PanelContainer
var _step_icon: HudIcon
var _step_title: Label
var _step_progress: Label
var _step_body: RichTextLabel
var _step_footer: Label
var _step_text := ""
var _completing := false
var _done_anim: Tween

var _tip_card: PanelContainer
var _tip_title: Label
var _tip_body: RichTextLabel
var _tip_text := ""
var _tip_left := 0.0

var _say_card: PanelContainer
var _say_name: Label
var _say_body: RichTextLabel
var _say_queue: Array = []
var _say_left := 0.0

var _refresh := 0.0
## Top of the card column; the HUD moves it clear of the goal line.
var cards_top := 112.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_step_card()
	_build_tip_card()
	_build_say_card()
	_tutorial = get_node_or_null("/root/Tutorial")
	if _tutorial == null:
		return
	_tutorial.step_started.connect(_on_step_started)
	_tutorial.step_completed.connect(_on_step_completed)
	_tutorial.tip_requested.connect(show_tip)
	_tutorial.chatter.connect(say)
	_tutorial.finished.connect(func() -> void:
		if not _completing:
			_hide_card(_step_card))
	if _tutorial.is_active() and _tutorial.get("index") > 0:
		_show_step(_tutorial.current_step())


# --- Building -------------------------------------------------------------------

func _card() -> PanelContainer:
	var p := HudStyle.panel(Color(0.14, 0.1, 0.07, 0.84), 16, 0, 12)
	p.custom_minimum_size = Vector2(CARD_WIDTH, 0)
	p.visible = false
	add_child(p)
	return p


func _build_step_card() -> void:
	_step_card = _card()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	_step_card.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	box.add_child(head)
	_step_icon = HudIcon.make("check", 26)
	_step_icon.fill = 0.0
	_step_icon.pivot_offset = Vector2(13, 13)
	head.add_child(_step_icon)
	_step_title = HudStyle.label("", 21, true, HudStyle.GOLD)
	_step_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_step_title)
	_step_progress = HudStyle.label("", 18, true, HudStyle.SKY)
	head.add_child(_step_progress)
	_step_body = HudStyle.rich(18, CARD_WIDTH - 32)
	box.add_child(_step_body)
	_step_footer = HudStyle.label("F1  skip tutorial", 13, false, HudStyle.MUTED)
	_step_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(_step_footer)


func _build_tip_card() -> void:
	_tip_card = _card()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	_tip_card.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	head.add_child(HudIcon.make("tip", 22))
	_tip_title = HudStyle.label("", 19, true, HudStyle.SKY)
	head.add_child(_tip_title)
	_tip_body = HudStyle.rich(17, CARD_WIDTH - 32)
	box.add_child(_tip_body)


func _build_say_card() -> void:
	_say_card = HudStyle.panel(Color(0.14, 0.1, 0.07, 0.84), 16, 0, 10)
	_say_card.custom_minimum_size = Vector2(440, 0)
	_say_card.visible = false
	add_child(_say_card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	_say_card.add_child(box)
	_say_name = HudStyle.label("", 17, true, HudStyle.GOLD)
	box.add_child(_say_name)
	_say_body = HudStyle.rich(18, 408)
	box.add_child(_say_body)


# --- Layout and timing ----------------------------------------------------------------

func _process(delta: float) -> void:
	var vp := get_viewport_rect().size
	var x := vp.x - CARD_WIDTH - 20
	_step_card.position.y = cards_top
	if not _step_card.has_meta("sliding"):
		_step_card.position.x = x
	var tip_y := cards_top + (_step_card.size.y + 12 if _step_card.visible else 0.0)
	_tip_card.position.y = tip_y
	if not _tip_card.has_meta("sliding"):
		_tip_card.position.x = x
	_say_card.position = Vector2(20, vp.y - _say_card.size.y - (96 if vp.y > 760 else 84))

	var hints := HudStyle.hints_on()
	var ui_open := _ui_open()
	if not hints:
		_step_card.visible = false
		_tip_card.visible = false

	_refresh -= delta
	if _refresh <= 0.0 and _tutorial:
		_refresh = 0.4
		if _step_card.visible and not _completing:
			_step_progress.text = _tutorial.current_progress()
			_step_body.text = HudStyle.keyify(_step_text)
			_step_footer.visible = _tutorial.get("index") < 4
		if _tip_card.visible:
			_tip_body.text = HudStyle.keyify(_tip_text)

	if _tip_card.visible and not ui_open:
		_tip_left -= delta
		if _tip_left <= 0.0:
			_hide_card(_tip_card)

	_say_card.visible = _say_card.visible and not ui_open
	if not ui_open:
		_say_left -= delta
		if _say_left <= 0.0:
			if _say_queue.is_empty():
				if _say_card.visible:
					_hide_card(_say_card, Vector2(0, 20))
			else:
				var next: Array = _say_queue.pop_front()
				# Lines that waited too long (say, behind a dialogue) are stale.
				while not _say_queue.is_empty() and Time.get_ticks_msec() - int(next[2]) > 20000:
					next = _say_queue.pop_front()
				_say_name.text = next[0]
				_say_body.text = next[1]
				_say_left = SAY_SECONDS + next[1].length() * 0.02
				_say_card.reset_size()
				_slide_in(_say_card, Vector2(0, 24))


func _ui_open() -> bool:
	var ev := get_node_or_null("/root/Events")
	return ev != null and ev.ui_open


## One running animation per card: a new one replaces the old (so a slow
## frame can't let an old "hide" finish after a newer "show").
var _anims := {}


func _new_tween(card: Control) -> Tween:
	var old: Tween = _anims.get(card)
	if old and old.is_valid():
		old.kill()
	var tw := card.create_tween()
	_anims[card] = tw
	return tw


func _slide_in(card: Control, from := Vector2(48, 0)) -> void:
	card.visible = true
	card.reset_size()
	card.set_meta("sliding", true)
	var target := card.position
	if from.x != 0:
		target.x = get_viewport_rect().size.x - CARD_WIDTH - 20
	card.position = target + from
	card.modulate.a = 0.0
	var tw := _new_tween(card).set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if from.x != 0:
		tw.tween_property(card, "position:x", target.x, 0.35)
	else:
		card.position = target
	tw.tween_property(card, "modulate:a", 1.0, 0.3)
	tw.chain().tween_callback(func() -> void: card.remove_meta("sliding"))


func _hide_card(card: Control, to := Vector2(48, 0)) -> void:
	if not card.visible:
		return
	card.set_meta("sliding", true)
	var tw := _new_tween(card).set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if to.x != 0:
		tw.tween_property(card, "position:x", card.position.x + to.x, 0.3)
	tw.tween_property(card, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(func() -> void:
		card.visible = false
		card.remove_meta("sliding"))


# --- Steps ----------------------------------------------------------------------------

func _on_step_started(step: Dictionary) -> void:
	if _completing:
		return
	_show_step(step)


func _show_step(step: Dictionary) -> void:
	if step.is_empty() or not HudStyle.hints_on():
		return
	_step_text = step.text
	_step_title.text = step.title
	_step_title.add_theme_color_override("font_color", HudStyle.GOLD)
	_step_body.text = HudStyle.keyify(_step_text)
	_step_progress.text = _tutorial.current_progress() if _tutorial else ""
	_step_icon.fill = 0.0
	_step_icon.scale = Vector2.ONE
	_step_footer.visible = _tutorial != null and _tutorial.get("index") < 4
	_slide_in(_step_card)


func _on_step_completed(step: Dictionary) -> void:
	if not HudStyle.hints_on():
		return
	_completing = true
	if not _step_card.visible or _step_title.text != step.title:
		# Shown straight away as done (e.g. a step finished between cards).
		_step_text = step.text
		_step_title.text = step.title
		_step_body.text = HudStyle.keyify(_step_text)
		_step_card.reset_size()
	_step_card.visible = true
	_step_card.modulate.a = 1.0
	_step_progress.text = ""
	_step_title.add_theme_color_override("font_color", HudStyle.GREEN)
	if _done_anim and _done_anim.is_valid():
		_done_anim.kill()
	var old: Tween = _anims.get(_step_card)
	if old and old.is_valid():
		old.kill()
	_step_card.remove_meta("sliding")
	var tw := create_tween()
	_done_anim = tw
	tw.tween_property(_step_icon, "fill", 1.0, 0.45).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(_step_icon, "scale", Vector2.ONE * 1.35, 0.2).set_trans(Tween.TRANS_BACK)
	tw.tween_property(_step_icon, "scale", Vector2.ONE, 0.2)
	tw.tween_interval(1.1 if step.id != "reward" else 3.0)
	tw.tween_callback(func() -> void: _hide_card(_step_card))
	tw.tween_interval(0.45)
	tw.tween_callback(func() -> void:
		_completing = false
		if _tutorial and _tutorial.is_active():
			_show_step(_tutorial.current_step()))


# --- Tips and chatter ---------------------------------------------------------------

func show_tip(tip: Dictionary) -> void:
	if not HudStyle.hints_on():
		return
	_tip_text = tip.text
	_tip_title.text = tip.title
	_tip_body.text = HudStyle.keyify(_tip_text)
	_tip_left = TIP_SECONDS
	_slide_in(_tip_card)


func say(speaker: String, line: String) -> void:
	_say_queue.append([speaker, line, Time.get_ticks_msec()])
	if not _say_card.visible:
		_say_left = 0.0


## For tests and screenshots: what the cards show right now.
func state() -> Dictionary:
	return {"step": _step_title.text if _step_card.visible else "", "tip": _tip_title.text if _tip_card.visible else "",
		"say": _say_body.text if _say_card.visible else ""}
