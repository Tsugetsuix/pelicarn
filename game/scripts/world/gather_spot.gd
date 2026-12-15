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


func _refresh() -> void:
	var available := Progress.can_gather(spot_id)
	$Wood.visible = look == "wood" and available
	$Honey.visible = look == "honey" and available
	$Name.visible = available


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
