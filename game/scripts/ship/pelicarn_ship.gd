extends Node3D
## The airship Pelicarn (placeholder slice).
##
## Tracks who is aboard (anyone inside the Aboard box), and flies between
## island anchors. During a voyage players aboard ride along and can look
## around but not walk.

signal player_boarded(player: Node3D)
signal player_left(player: Node3D)
signal voyage_started(to_anchor: Node3D)
signal voyage_finished(anchor: Node3D)

@export var cruise_height: float = 45.0
@export var cruise_speed: float = 22.0

var players_aboard: Array[Node3D] = []
var current_anchor: Node3D = null
var traveling: bool = false

## Parts of the ship that only exist once their upgrade is built.
const BUILDABLE := {"EnclosureB": "enclosure_2", "Galley": "galley", "CrowsNest": "crows_nest", "FogLantern": "fog_lantern"}

@onready var _aboard_box: CollisionShape3D = $Aboard/CollisionShape3D


func _ready() -> void:
	add_to_group("ship")
	Progress.changed.connect(_apply_upgrades)
	_apply_upgrades()
	await get_tree().process_frame
	if current_anchor == null:
		current_anchor = _nearest_anchor()


func _physics_process(_delta: float) -> void:
	for p in get_tree().get_nodes_in_group("player"):
		var inside := _inside(p.global_position)
		if inside and p not in players_aboard:
			players_aboard.append(p)
			player_boarded.emit(p)
		elif not inside and p in players_aboard:
			players_aboard.erase(p)
			player_left.emit(p)


func _apply_upgrades() -> void:
	for node_name in BUILDABLE:
		var node := get_node_or_null(node_name)
		if node:
			Progress.set_node_active(node, Progress.is_built(BUILDABLE[node_name]))


func is_aboard(player: Node3D) -> bool:
	return _inside(player.global_position)


func _inside(point: Vector3) -> bool:
	var half: Vector3 = (_aboard_box.shape as BoxShape3D).size * 0.5
	var p := _aboard_box.global_transform.affine_inverse() * point
	# A character resting on the deck may settle a few millimetres below its surface.
	return absf(p.x) <= half.x and absf(p.y) <= half.y + 0.05 and absf(p.z) <= half.z


func anchors() -> Array:
	return get_tree().get_nodes_in_group("anchor")


func find_anchor(island_id: String) -> Node3D:
	for a in anchors():
		if a.island_id == island_id:
			return a
	return null


func _nearest_anchor() -> Node3D:
	var best: Node3D = null
	for a in anchors():
		if best == null or a.global_position.distance_to(global_position) < best.global_position.distance_to(global_position):
			best = a
	return best


## Places the ship at an anchor straight away (used when loading a save).
func place_at(anchor: Node3D) -> void:
	current_anchor = anchor
	global_transform = anchor.global_transform


func travel_to(anchor: Node3D) -> void:
	if traveling or anchor == null or anchor == current_anchor:
		return
	if not anchor.is_reachable():
		Events.notify(anchor.locked_reason())
		return
	traveling = true
	voyage_started.emit(anchor)
	var riders: Array = []
	for p in get_tree().get_nodes_in_group("player"):
		if is_aboard(p):
			riders.append(p)
			p.start_riding(self)
	Events.notify("Pelicarn lifts off for %s. Enjoy the view!" % anchor.island_name)

	var start := global_position
	var target := anchor.global_position
	var up := start + Vector3.UP * cruise_height
	var over := target + Vector3.UP * cruise_height
	var flight_time := maxf(6.0, up.distance_to(over) / cruise_speed)
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "global_position", up, 5.0)
	tween.tween_property(self, "global_position", over, flight_time)
	tween.tween_property(self, "global_position", target, 5.0)
	await tween.finished

	current_anchor = anchor
	traveling = false
	for p in riders:
		p.stop_riding()
	Events.notify("Welcome to %s. The beak is down." % anchor.island_name)
	voyage_finished.emit(anchor)
