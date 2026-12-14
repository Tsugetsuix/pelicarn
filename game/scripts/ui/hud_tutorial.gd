extends Control
## Turns the Tutorial autoload's steps, tips and chatter into the quiet HUD
## (UI overhaul, see "Pelicarn UI overhaul.md"). No cards any more:
## - a step whose text names a key shows as the hint line under the objective,
##   straight away for the first step, otherwise only after you hesitate,
## - steps without keys show nothing (the objective line already says it),
## - a finished step ticks and briefly brings the objective back,
## - tips show once as the hint line and fade,
## - crew chatter becomes a subtitle.
## Never takes input.

## Seconds into a step before its key hint appears (the first step: at once;
## a step's own "hesitate" wins, e.g. the opening's creep/treat/first-aid keys).
const HESITATE := 12.0

var objective: Node = null
var feed: Node = null

var _tutorial: Node
var _step: Dictionary = {}
var _step_time := 0.0
var _hint_shown := false
var _tip := ""
var _last_say := ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial = get_node_or_null("/root/Tutorial")
	if _tutorial == null:
		return
	_tutorial.step_started.connect(_on_step_started)
	_tutorial.step_completed.connect(_on_step_completed)
	_tutorial.tip_requested.connect(show_tip)
	_tutorial.chatter.connect(say)
	_tutorial.finished.connect(func() -> void:
		_step = {}
		if objective:
			objective.clear_hint())
	if _tutorial.is_active():
		_on_step_started(_tutorial.current_step())


func _process(delta: float) -> void:
	if _step.is_empty() or objective == null:
		return
	if _tutorial == null or not _tutorial.is_active():
		return
	# A hint that stopped being true (not near the animal, patient not ready)
	# goes away, and the wait starts again when it is true once more.
	if _tutorial.has_method("step_relevant") and not _tutorial.step_relevant(_step):
		if _hint_shown:
			objective.clear_hint(str(_step.text))
			_hint_shown = false
		_step_time = 0.0
		return
	if _hint_shown:
		return
	var ev := get_node_or_null("/root/Events")
	if ev and ev.ui_open:
		return
	_step_time += delta
	if _step_time >= (0.0 if _step.get("id") == "move" else float(_step.get("hesitate", HESITATE))):
		_hint_shown = true
		objective.show_hint(str(_step.text), true)


func _on_step_started(step: Dictionary) -> void:
	_step = step if str(step.get("text", "")).contains("{") else {}
	_step_time = 0.0
	_hint_shown = false


func _on_step_completed(step: Dictionary) -> void:
	if objective == null:
		return
	if _hint_shown:
		objective.clear_hint(str(step.text))
	_hint_shown = false
	objective.reveal()


func show_tip(tip: Dictionary) -> void:
	_tip = str(tip.title)
	if objective:
		objective.show_hint(str(tip.text), false)


func say(speaker: String, line: String) -> void:
	_last_say = line
	if feed:
		feed.say(speaker, line)


## For tests and screenshots: what the tutorial shows right now.
## step = the step whose key hint shows, tip = the tip showing, say = the
## subtitle showing.
func state() -> Dictionary:
	var hint: String = objective.hint_text() if objective else ""
	var step_title := ""
	if hint != "" and not _step.is_empty() and hint == str(_step.text):
		step_title = str(_step.title)
	var tip_title := _tip if hint != "" and step_title == "" else ""
	return {"step": step_title, "tip": tip_title, "say": feed.state().say if feed else ""}
