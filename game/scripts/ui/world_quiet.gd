extends Node
## Takes the floating name labels out of the world (UI overhaul): "Lamp",
## "Feeding bowl", "Pump", "Loose feathers", crew names, a creature's
## "Hurt · Running off" and so on. The prompt names a thing when you look at
## it, so these only added clutter.
##
## A label is quieted when it is in group "name_label", or when it is a
## billboard Label3D sitting directly on something you can use (group
## "interactable"). Kept: floating info text ("FloatText"), the "?"/"!" over
## a startled animal ("NoticeBubble"), need bubbles, binocular beacons and
## player name tags. Quieting sets the label's render layers to 0, so code
## that keeps switching `visible` on (creature mood labels) can't bring it back.

const KEEP := ["FloatText", "NoticeBubble", "NeedWords", "Beacon", "NetTag", "EmoteBubble", "ChatBubble"]


func _ready() -> void:
	get_tree().node_added.connect(_on_added)
	_sweep.call_deferred(get_tree().root)


func _sweep(n: Node) -> void:
	if n is Label3D:
		_check(n)
	for c in n.get_children():
		_sweep(c)


func _on_added(n: Node) -> void:
	if n is Label3D:
		# Wait a frame: the label's parent may still be setting it up.
		_check.call_deferred(n)


func _check(n: Node) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree():
		return
	var l := n as Label3D
	if quiets(l):
		l.layers = 0
	elif String(l.name) == "Sign" and not l.has_meta("quieted"):
		# Cabin signs ("Workshop", "Galley") stay, but smaller.
		l.set_meta("quieted", true)
		l.pixel_size *= 0.55


static func quiets(l: Label3D) -> bool:
	if l.is_in_group("name_label"):
		return true
	if String(l.name) in KEEP or l.is_in_group("float_text"):
		return false
	if String(l.name) in ["NameLabel", "MoodLabel"]:
		return true
	var p := l.get_parent()
	return p != null and p.is_in_group("interactable") and l.billboard != BaseMaterial3D.BILLBOARD_DISABLED
