class_name PenSign
extends Node3D
## A small painted board on a post beside each pen's doorway that names who
## lives there ("Kittiwake" / "Empty pen"), so two greenhouses are easy to
## tell apart (playtest round 9: the tester fed the empty pen).
##
## Looks only, built on every machine from synced state (the pen's patient, or
## the patient it is kept for while that one is carried or on the table).

## Pen-local spot: outside the front glass, on the other side of the doorway
## from the pantry crate (which stands at x -2.9).
const SPOT := Vector3(2.9, 0.0, -6.1)
const POST_HEIGHT := 1.55
const BOARD_SIZE := Vector3(1.3, 0.42, 0.06)
const CHECK_SECONDS := 0.5

var enclosure: Node3D = null
var _label: Label3D = null
var _shown := "?"
var _t := 0.0


static func attach(pen: Node3D) -> PenSign:
	if pen.has_node("PenSign"):
		return pen.get_node("PenSign") as PenSign
	var s := PenSign.new()
	s.name = "PenSign"
	s.enclosure = pen
	pen.add_child(s)
	return s


func _ready() -> void:
	position = SPOT
	var post := MeshInstance3D.new()
	post.name = "Post"
	var pm := CylinderMesh.new()
	pm.top_radius = 0.05
	pm.bottom_radius = 0.06
	pm.height = POST_HEIGHT
	post.mesh = pm
	post.position.y = POST_HEIGHT * 0.5
	post.material_override = ArtKit.material(Color(0.42, 0.29, 0.18), "matte")
	add_child(post)
	var board := MeshInstance3D.new()
	board.name = "Board"
	var bm := BoxMesh.new()
	bm.size = BOARD_SIZE
	board.mesh = bm
	board.position.y = POST_HEIGHT - 0.05
	board.material_override = ArtKit.material(Color(0.93, 0.87, 0.72), "matte")
	add_child(board)
	_label = Label3D.new()
	_label.name = "Name"
	_label.position = Vector3(0.0, POST_HEIGHT - 0.05, -BOARD_SIZE.z * 0.5 - 0.01)
	_label.rotation.y = PI  # faces the walkway in front of the pen (-z)
	_label.pixel_size = 0.0045
	_label.font_size = 56
	_label.outline_size = 0
	_label.modulate = Color(0.2, 0.15, 0.1)
	_label.double_sided = true
	_label.shaded = false
	add_child(_label)
	_refresh()


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = CHECK_SECONDS
	_refresh()


## The words on the board right now.
func text_now() -> String:
	if enclosure == null:
		return ""
	var who: Node = enclosure.call("patient") if enclosure.has_method("patient") else null
	if who == null:
		for c in get_tree().get_nodes_in_group("creature"):
			if c.get("pen_home") == enclosure and c.get("enclosure") == null:
				who = c
				break
	if who == null:
		return "Empty pen"
	var n: String = str(who.call("species_short_name")) if who.has_method("species_short_name") else "Patient"
	return n.capitalize()


func _refresh() -> void:
	var t := text_now()
	if t != _shown and _label:
		_shown = t
		_label.text = t
