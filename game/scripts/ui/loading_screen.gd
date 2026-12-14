class_name LoadingScreen
extends Control
## The picture shown while the world loads (round 5 video review, 8.3: no
## black loading screen). Built in code by Menus.change_scene: the concept
## picture (assets/ui/loading/loading_ship.jpg) filling the window, the logo
## in the top left, a "Setting sail..." line and a tip that changes every
## TIP_SECONDS. Tips use {action} tokens, so pads show pad buttons.

const PICTURE := "res://assets/ui/loading/loading_ship.jpg"
const LOGO := "res://assets/ui/title/pelicarn_logo.png"
## Seconds each tip stays before the next one.
const TIP_SECONDS := 4.5
## Short, plain tips. {action} tokens become the bound key or pad button.
const TIPS := [
	"Crouch with {crouch} and creep up slowly: wild animals hear you much less.",
	"Toss a treat with {toss}. An animal that stops to eat is easy to approach.",
	"Your notebook ({open_archive}) keeps everything you've learned about each animal.",
	"Stand still and watch a wild animal eat, rest or bathe to write a field note.",
	"Cloudy nights are dark. Light your lantern with {lantern}.",
	"{time_skip} waits an hour when you need the clock to move on.",
	"Every patient needs one meal a day. Check the notebook for what it likes.",
	"Not sure what to do next? The line at the top of the screen tells you.",
]

var _tip: Label
var _status: Label
var _tip_i: int = 0
var _tip_t: float = 0.0


func _init() -> void:
	name = "Loading"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.04, 0.02)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	if ResourceLoader.exists(PICTURE):
		var pic := TextureRect.new()
		pic.texture = load(PICTURE)
		pic.set_anchors_preset(Control.PRESET_FULL_RECT)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(pic)
	if ResourceLoader.exists(LOGO):
		var logo := TextureRect.new()
		logo.texture = load(LOGO)
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		logo.position = Vector2(48, 30)
		logo.size = Vector2(440, 170)
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(logo)
	# A paper strip along the bottom: status on the right, the tip on the left.
	var strip := HudStyle.chip(18, 14)
	strip.anchor_left = 0.0
	strip.anchor_right = 1.0
	strip.anchor_top = 1.0
	strip.anchor_bottom = 1.0
	strip.offset_left = 60
	strip.offset_right = -60
	strip.offset_top = -118
	strip.offset_bottom = -40
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	strip.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	col.add_child(HudStyle.ink_label("FIELD TIP", 14, true, HudStyle.BRASS_INK))
	_tip = HudStyle.ink_label("", 21, false)
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(_tip)
	_status = HudStyle.ink_label("Setting sail...", 20, true, HudStyle.INK_MUTED)
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_status)
	_tip_i = randi() % TIPS.size()
	_show_tip()


## The line on the right ("Setting sail...", "Joining your friends...").
func set_status(text: String) -> void:
	if _status:
		_status.text = text if text != "" else "Setting sail..."


## The tip now showing, with keys filled in (tests read it).
func tip_text() -> String:
	return _tip.text if _tip else ""


func _process(delta: float) -> void:
	_tip_t += delta
	if _tip_t >= TIP_SECONDS:
		_tip_t = 0.0
		_tip_i = (_tip_i + 1) % TIPS.size()
		_show_tip()


func _show_tip() -> void:
	_tip.text = HudStyle.keys_plain(str(TIPS[_tip_i]))
