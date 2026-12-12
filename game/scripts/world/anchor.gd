extends Marker3D
## Where Pelicarn hovers when visiting an island. The ship's origin is
## placed here, so its beak ramp reaches the island's beach.

@export var island_id: String = ""
@export var island_name: String = ""
## Shown on the world map.
@export_multiline var description: String = ""


func _ready() -> void:
	add_to_group("anchor")
