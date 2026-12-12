extends Node3D
## Places a new injured creature at one of its Marker3D children each
## morning when there is none of its species around, so you can rescue again.

@export var creature_scene: PackedScene
@export var spawn_hour: int = 7
## Only spawns when no creature of this species exists anywhere.
@export var species_id: String = "puffin"


func _ready() -> void:
	GameClock.hour_changed.connect(_on_hour_changed)


func _on_hour_changed(hour: int) -> void:
	if hour != spawn_hour or creature_scene == null:
		return
	for c in get_tree().get_nodes_in_group("creature"):
		if c.species_id == species_id:
			return
	var markers := get_children().filter(func(n): return n is Marker3D)
	if markers.is_empty():
		return
	var spot: Marker3D = markers.pick_random()
	var c := creature_scene.instantiate()
	get_parent().add_child(c)
	c.global_transform = spot.global_transform
	c.found_position = spot.global_position
	Events.notify("A lookout spotted an injured %s." % c.species_short_name())
