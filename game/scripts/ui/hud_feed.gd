extends Control
## The HUD's one message channel (UI overhaul, see "Pelicarn UI overhaul.md").
##
## - Toasts: one paper slip at the bottom centre at a time. Equal messages
##   merge ("x2"), at most MAX_WAITING wait, and stale ones are dropped.
## - Stamps: new species and field notes stamp into the notebook corner at
##   the bottom right instead of a sentence.
## - Subtitles: crew chatter (and nothing else) at the bottom centre.
## Never takes input. Everything hides while a screen or dialogue is open.

const TOAST_SECONDS := 3.4
const MAX_WAITING := 2
## A toast that waited longer than this (a screen was open, someone talked) is dropped.
const STALE_MSEC := 6000
const STAMP_SECONDS := 3.2
# Subtitles stay for their reading time (OpeningDB.line_seconds) + LINE_HOLD.

var _toast: PanelContainer
var _toast_label: Label
var _toast_text := ""
var _toast_count := 1
var _toast_left := 0.0
var _toast_queue: Array = []  # [text, msec]

var _stamp: PanelContainer
var _stamp_icon: HudIcon
var _stamp_title: Label
var _stamp_name: Label
var _stamp_queue: Array = []  # {kind, title, name}
var _stamp_left := 0.0
var _stamp_species := ""

var _sub: Control
var _sub_name: Label
var _sub_text: Label
var _sub_queue: Array = []  # [speaker, line, msec]
var _sub_left := 0.0

## The notebook corner icon (bottom right), shows briefly with a stamp.
var _corner: Control
var _corner_count: Label

var _tweens := {}
## Bottom margin kept free for the prompt and dialogue (set by the HUD).
var bottom_gap := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_toast()
	_build_stamp()
	_build_sub()


# --- Building ------------------------------------------------------------------

func _build_toast() -> void:
	_toast = HudStyle.chip(7, 9)
	_toast.visible = false
	add_child(_toast)
	_toast_label = HudStyle.ink_label("", 18)
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_child(_toast_label)


func _build_stamp() -> void:
	_corner = Control.new()
	_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_corner.visible = false
	add_child(_corner)
	var book := HudIcon.make("notebook", 44)
	book.position = Vector2(0, 0)
	_corner.add_child(book)
	_corner_count = HudStyle.bare_label("", 16, true)
	_corner_count.position = Vector2(-4, 44)
	_corner_count.custom_minimum_size = Vector2(52, 0)
	_corner_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_corner.add_child(_corner_count)

	_stamp = HudStyle.chip(8, 10)
	_stamp.visible = false
	add_child(_stamp)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_stamp.add_child(row)
	_stamp_icon = HudIcon.make("seal", 40)
	_stamp_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_stamp_icon.pivot_offset = Vector2(20, 20)
	row.add_child(_stamp_icon)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -2)
	row.add_child(col)
	_stamp_title = HudStyle.ink_label("", 14, true, HudStyle.BRASS_INK)
	col.add_child(_stamp_title)
	_stamp_name = HudStyle.ink_label("", 22, true)
	col.add_child(_stamp_name)


func _build_sub() -> void:
	_sub = VBoxContainer.new()
	_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub.add_theme_constant_override("separation", 0)
	_sub.visible = false
	add_child(_sub)
	_sub_name = HudStyle.bare_label("", 16, true, HudStyle.GOLD)
	_sub_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.add_child(_sub_name)
	_sub_text = HudStyle.bare_label("", 21, false)
	_sub_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_text.custom_minimum_size = Vector2(760, 0)
	_sub.add_child(_sub_text)


# --- Input from the game -------------------------------------------------------------

## Toasts that only repeat what Wren says or what the screen already shows
## while she walks the first rescue with you (round 8: ~25 lines in 10 minutes).
const GUIDED_QUIET: Array = ["Wing folded", "settled in the enclosure", "gobbles it up",
	"now holds", "The nook is now", "The lamp is now", "Ada: \"Some", "Into the basket"]


func _guided_quiet(text: String) -> bool:
	var tut := get_node_or_null("/root/Tutorial")
	return tut != null and tut.has_method("guide_leading") and tut.guide_leading() and _has_any(text, GUIDED_QUIET)


## Any Events.notify text. Field notes and new species become stamps.
func push(text: String) -> void:
	text = text.strip_edges()
	if text == "" or _guided_quiet(text):
		return
	var m := _species_match(text)
	if not m.is_empty():
		_queue_stamp(m)
		return
	# Equal to the one showing: count it instead of showing it again.
	if _toast.visible and text == _toast_text:
		_toast_count += 1
		_toast_label.text = "%s  x%d" % [_toast_text, _toast_count]
		_toast_left = maxf(_toast_left, 2.0)
		return
	for q in _toast_queue:
		if q[0] == text:
			return
	_toast_queue.append([text, Time.get_ticks_msec()])
	while _toast_queue.size() > MAX_WAITING:
		_toast_queue.pop_front()


## Crew chatter: speaker name and one line, as a subtitle.
func say(speaker: String, line: String) -> void:
	_sub_queue.append([speaker, line, Time.get_ticks_msec()])
	while _sub_queue.size() > 3:
		_sub_queue.pop_front()


var _held_creature: Node = null
## How many toasts, stamps and subtitles were put on screen (tests count them).
var shown := {"toast": 0, "stamp": 0, "say": 0}


## Round 5 video review: "Now's your chance!" showed while the puffin was
## already in the basket. When this machine's player picks up an animal,
## the toasts that were already waiting are about the chase and out of date:
## drop them (and fade a "Now's your chance" that is showing).
func _watch_hands() -> void:
	var net := get_node_or_null("/root/Net")
	var me: Node = net.local_player() if net else null
	var held := Held.of(me)
	# Round 6 video review: "Pour it into a basin" hung on while holding the
	# bucket already poured out.
	var empty_bucket := held != null and str(held.get("kind")) == "bucket" and str(held.get("value")) == ""
	if empty_bucket:
		retract(POUR_TIPS)
	var c: Node = held if held and held.is_in_group("creature") else null
	if c != _held_creature:
		_held_creature = c
		if c == null:
			return
		# Catch tips are no longer true once it is in your hands; other toasts stay.
		retract(CATCH_TIPS)


## Words that mark a "catch it now" tip (retracted once this machine's player holds an animal).
const CATCH_TIPS: Array = ["Now's your chance"]
## Words of a "pour the bucket" tip (retracted once the bucket in hand is empty).
const POUR_TIPS: Array = ["Pour it into"]


## Drops the lines from this speaker that are still waiting (not the one showing).
func forget(speaker: String) -> void:
	_sub_queue = _sub_queue.filter(func(q: Array) -> bool: return str(q[0]) != speaker)


## Drops waiting toasts and the one showing that contain any of these words
## (a message about something that is no longer true).
func retract(words: Array) -> void:
	_toast_queue = _toast_queue.filter(func(q: Array) -> bool: return not _has_any(str(q[0]), words))
	if _toast.visible and _has_any(_toast_text, words):
		_toast_left = minf(_toast_left, 0.0)


func _has_any(text: String, words: Array) -> bool:
	for w in words:
		if text.contains(str(w)):
			return true
	return false


## "New species discovered: Common eider! (1 of 56 ...)" -> stamp data.
func _species_match(text: String) -> Dictionary:
	var re := RegEx.create_from_string("^New species discovered: (.+?)! \\((\\d+) of (\\d+)")
	var r := re.search(text)
	if r:
		return {"kind": "species", "title": "NEW SPECIES  ·  %s of %s" % [r.get_string(2), r.get_string(3)], "name": r.get_string(1)}
	re = RegEx.create_from_string("^Field note, (.+?) \\((.+?)\\):")
	r = re.search(text)
	if r:
		return {"kind": "note", "title": "FIELD NOTE", "name": r.get_string(1).capitalize(), "what": r.get_string(2)}
	if text.begins_with("New archive entry"):
		return {"kind": "note", "title": "NOTEBOOK", "name": text.trim_prefix("New archive entry:").strip_edges().trim_suffix("."), "what": ""}
	return {}


func _queue_stamp(m: Dictionary) -> void:
	# Field notes about the same animal merge into one stamp ("shelter, bathing").
	if m.kind == "note" and m.what != "":
		if _stamp.visible and _stamp_species == m.name and _stamp_title.text.begins_with("FIELD NOTE"):
			_stamp_title.text += ", " + str(m.what).to_upper()
			_stamp_left = maxf(_stamp_left, 2.2)
			_pulse(_stamp_icon)
			return
		for q in _stamp_queue:
			if q.kind == "note" and q.name == m.name:
				q.title += ", " + str(m.what).to_upper()
				return
		m.title = "FIELD NOTE  ·  " + str(m.what).to_upper()
	_stamp_queue.append(m)
	while _stamp_queue.size() > 4:
		_stamp_queue.pop_front()


# --- Every frame ---------------------------------------------------------------------

func _process(delta: float) -> void:
	_watch_hands()
	var vp := get_viewport_rect().size
	var busy := _ui_open()
	var hide_all := not is_visible_in_tree()

	# Subtitles (bottom centre).
	if not busy:
		_sub_left -= delta
		if _sub_left <= 0.0:
			if _sub_queue.is_empty():
				_fade(_sub, false)
			else:
				var next: Array = _sub_queue.pop_front()
				while not _sub_queue.is_empty() and Time.get_ticks_msec() - int(next[2]) > 20000:
					next = _sub_queue.pop_front()
				shown.say += 1
				_sub_name.text = str(next[0]).to_upper()
				_sub_text.text = next[1]
				_sub_left = OpeningDB.line_seconds(str(next[1])) + OpeningDB.LINE_HOLD
				_sub.reset_size()
				_fade(_sub, true)
	else:
		_sub.visible = false
	_sub.size.x = 760
	_sub.position = Vector2((vp.x - 760) * 0.5, vp.y - _sub.size.y - 54 - bottom_gap)

	# Toast (bottom centre, above the subtitle). Round 5 video review: one
	# message at a time, so a new toast waits while someone is talking, and a
	# toast's clock keeps running while a screen is open (else an old one
	# hung on for 20 s at the helm).
	var talking := _sub.visible and not _sub.has_meta("fading")
	# Gemini round 6: an old toast showed inside the HUD's dialogue box. While
	# a dialogue is up, toasts hide and wait (their clock still runs).
	var dialogue := _dialogue_up()
	if dialogue:
		_toast.visible = false
		_toast.remove_meta("fading")
	if _toast.visible:
		_toast_left -= delta
		if _toast_left <= 0.0 and not _toast.has_meta("fading"):
			_fade(_toast, false)
	elif (talking or _stamp.visible) and not busy:
		# Waiting for a line (or a stamp) to finish doesn't make a toast stale.
		for q in _toast_queue:
			q[1] = int(q[1]) + int(delta * 1000.0)
	elif not busy and not hide_all and not dialogue:
		if not _toast_queue.is_empty():
			var next: Array = _toast_queue.pop_front()
			while Time.get_ticks_msec() - int(next[1]) > STALE_MSEC and not _toast_queue.is_empty():
				next = _toast_queue.pop_front()
			if Time.get_ticks_msec() - int(next[1]) <= STALE_MSEC:
				_show_toast(next[0])
	var tw_font := HudStyle.body_font().get_string_size(_toast_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 6
	_toast_label.custom_minimum_size.x = minf(tw_font, 600.0)
	_toast.reset_size()
	var sub_top := _sub.position.y if _sub.visible else vp.y - 54 - bottom_gap
	_toast.position = Vector2((vp.x - _toast.size.x) * 0.5, sub_top - _toast.size.y - 14)

	# Stamps (bottom right, beside the notebook corner).
	_corner.position = Vector2(vp.x - 74, vp.y - 108)
	if not busy:
		if _stamp.visible and not _stamp.has_meta("fading"):
			_stamp_left -= delta
			if _stamp_left <= 0.0:
				_fade(_stamp, false, Vector2(30, 0))
				_fade(_corner, false)
		elif not _stamp.visible and not _stamp_queue.is_empty() and not talking \
				and not _toast.visible and _sub_queue.is_empty():
			_show_stamp(_stamp_queue.pop_front())
		# A line of talk starting over a stamp: the stamp leaves at once (B6).
		if _stamp.visible and talking and _stamp_left > 0.5:
			_stamp_left = 0.5
	else:
		_stamp.visible = false
		_corner.visible = false
	if not _stamp.has_meta("moving"):
		_stamp.position = Vector2(vp.x - _stamp.size.x - 92, vp.y - _stamp.size.y - 62)


func _show_toast(text: String) -> void:
	shown.toast += 1
	_toast_text = text
	_toast_count = 1
	_toast_label.text = text
	_toast_left = clampf(TOAST_SECONDS + text.length() * 0.025, TOAST_SECONDS, 6.0)
	_toast.reset_size()
	_fade(_toast, true, Vector2(0, 10))


func _show_stamp(m: Dictionary) -> void:
	shown.stamp += 1
	_stamp_title.text = m.title
	_stamp_name.text = m.name
	_stamp_species = m.name
	_stamp_icon.set_kind("seal" if m.kind == "species" else "quill")
	_stamp_left = STAMP_SECONDS + (0.8 if m.kind == "species" else 0.0)
	_stamp.reset_size()
	var vp := get_viewport_rect().size
	var progress := get_node_or_null("/root/Progress")
	_corner_count.text = "%d/%d" % [progress.discovered_count(), SpeciesDB.all_ids().size()] if progress else ""
	_fade(_corner, true)
	# Slap down: from slightly big and to the left, with a little rotation.
	_stamp.set_meta("moving", true)
	_stamp.visible = true
	_stamp.modulate.a = 0.0
	_stamp.pivot_offset = _stamp.size * 0.5
	_stamp.scale = Vector2.ONE * 1.25
	_stamp.rotation = -0.06
	_stamp.position = Vector2(vp.x - _stamp.size.x - 92, vp.y - _stamp.size.y - 62)
	var t := _new_tween(_stamp).set_parallel()
	t.tween_property(_stamp, "modulate:a", 1.0, 0.12)
	t.tween_property(_stamp, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_stamp, "rotation", 0.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.chain().tween_callback(func() -> void: _stamp.remove_meta("moving"))
	_pulse(_stamp_icon, 0.12)
	var audio := get_node_or_null("/root/Audio")
	if audio and m.kind == "species" and audio.has_method("play_stinger"):
		audio.play_stinger("discovery")
	else:
		_play("tick")


func _pulse(c: Control, delay := 0.0) -> void:
	var t := c.create_tween()
	t.tween_interval(delay)
	t.tween_property(c, "scale", Vector2.ONE * 1.3, 0.1).set_trans(Tween.TRANS_QUAD)
	t.tween_property(c, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Fades a piece in or out (with a small slide).
func _fade(c: Control, show: bool, _by := Vector2(0, 8)) -> void:
	if show:
		c.remove_meta("fading")
		if c.visible and c.modulate.a > 0.99:
			return
		c.visible = true
		var t := _new_tween(c)
		c.modulate.a = 0.0
		t.tween_property(c, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE)
	else:
		if not c.visible or c.has_meta("fading"):
			return
		c.set_meta("fading", true)
		var t := _new_tween(c)
		t.tween_property(c, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		t.tween_callback(func() -> void:
			c.visible = false
			c.remove_meta("fading"))


func _new_tween(c: Control) -> Tween:
	var old: Tween = _tweens.get(c)
	if old and old.is_valid():
		old.kill()
	var t := c.create_tween()
	_tweens[c] = t
	return t


## True while the HUD's dialogue panel (hud.gd) is on screen.
func _dialogue_up() -> bool:
	var p := get_parent()
	if p == null:
		return false
	var d: Variant = p.get("_dialogue_panel")
	return d is Control and (d as Control).visible


func _ui_open() -> bool:
	var ev := get_node_or_null("/root/Events")
	return ev != null and ev.ui_open


func _play(sound: String) -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_ui"):
		audio.play_ui(sound)


## True while a toast, a subtitle or a stamp shows or waits its turn. The
## objective and hint lines keep quiet meanwhile (round 8: one text line).
func is_speaking() -> bool:
	return _toast.visible or _sub.visible or _stamp.visible or not _sub_queue.is_empty()


## For tests: what the feed shows right now.
func state() -> Dictionary:
	return {"toast": _toast_label.text if _toast.visible else "", "waiting": _toast_queue.size(),
		"stamp": _stamp_name.text if _stamp.visible else "", "stamps_waiting": _stamp_queue.size(),
		"say": _sub_text.text if _sub.visible else ""}
