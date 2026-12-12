extends Marker3D
## Where Pelicarn hovers when visiting an island. The ship's origin is
## placed here, so its beak ramp reaches the island's beach.

@export var island_id: String = ""
@export var island_name: String = ""
## Which sea the island is in (see UpgradesDB.SEAS).
@export var sea_id: String = "hearthwater"
## Shown on the world map.
@export_multiline var description: String = ""


func _ready() -> void:
	add_to_group("anchor")


func is_reachable() -> bool:
	return Progress.can_enter_sea(sea_id)


## Why Pelicarn can't go there yet ("" if it can).
func locked_reason() -> String:
	if is_reachable():
		return ""
	var sea: Dictionary = UpgradesDB.SEAS[sea_id]
	return "Beyond %s. Needs the %s." % [sea.barrier, UpgradesDB.upgrade(sea.upgrade).name.to_lower()]


## Whether an injured creature is waiting out in the wild near this island
## (shown on the map once the crow's nest is built).
func has_injured_creature() -> bool:
	for c in get_tree().get_nodes_in_group("creature"):
		if c.state == Creature.State.WILD and not c.registered and c.carrier == null and c.global_position.distance_to(global_position) < 150.0:
			return true
	return false
