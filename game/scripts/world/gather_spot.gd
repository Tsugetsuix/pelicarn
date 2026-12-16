extends Node3D
## A pile you can collect for supplies (driftwood, honey...), the material Nell
## builds with. The pile disappears once collected and comes back after a
## random 16-30 game hours (Progress.gather); piles start staggered.
## Food and medicine come from forage spots (scripts/world/forage.gd).

@export var spot_id: String = "driftwood"
@export var label: String = "Collect driftwood"
@export var title: String = "Driftwood"
## Which look to show: "wood" or "honey".
@export var look: String = "wood"
@export var amount: int = 1


func _ready() -> void:
	add_to_group("interactable")
	$Name.text = title
	Progress.changed.connect(_refresh)
	GameClock.day_started.connect(func(_d: int) -> void: _refresh())
	GameClock.hour_changed.connect(func(_h: int) -> void: _refresh())
	_refresh()
	# Solidify gives the props their colliders a moment after they enter the
	# tree: switch those too once they exist.
	get_tree().create_timer(0.5).timeout.connect(_refresh)


func _refresh() -> void:
	if not is_inside_tree():
		return
	var available := Progress.can_gather(spot_id)
	$Wood.visible = look == "wood" and available
	$Honey.visible = look == "honey" and available
	$Name.visible = available
	# Round 9 (B9): a collected pile no longer blocks the way.
	_set_solid($Wood, look == "wood" and available)
	_set_solid($Honey, look == "honey" and available)


func _set_solid(node: Node, on: bool) -> void:
	if node is CollisionObject3D:
		var body := node as CollisionObject3D
		if not body.has_meta("gather_layer"):
			body.set_meta("gather_layer", body.collision_layer)
		body.collision_layer = int(body.get_meta("gather_layer")) if on else 0
	if node is CSGShape3D:
		var csg := node as CSGShape3D
		if not csg.has_meta("gather_coll"):
			csg.set_meta("gather_coll", csg.use_collision)
		csg.use_collision = bool(csg.get_meta("gather_coll")) and on
	for child in node.get_children():
		_set_solid(child, on)


## True while something solid of the pile can still stop a player (tests).
func is_solid() -> bool:
	return _any_solid(self)


func _any_solid(node: Node) -> bool:
	if node is CollisionObject3D and (node as CollisionObject3D).collision_layer != 0:
		return true
	for child in node.get_children():
		if _any_solid(child):
			return true
	return false


func get_prompt() -> String:
	if Progress.can_gather(spot_id):
		return "E: %s (+%d supplies for Nell's workbench)" % [label, amount]
	return "Collected. More washes up later."


func can_interact(_player: Node3D) -> bool:
	return Progress.can_gather(spot_id)


func interact(_player: Node3D) -> void:
	if not Progress.can_gather(spot_id):
		return
	Progress.gather(spot_id, amount)
	Events.notify("+%d supplies." % amount)
