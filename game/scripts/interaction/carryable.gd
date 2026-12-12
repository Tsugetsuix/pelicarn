class_name Carryable
extends StaticBody3D
## Something the player can pick up with E, carry, and put down again.
##
## Add a Carryable to the "interactable" group (done automatically in _ready).
## Any player can carry it, which keeps it co-op-ready.

@export var display_name: String = "object"

var carrier: Node3D = null
var _collision_layer: int


func _ready() -> void:
	add_to_group("interactable")
	_collision_layer = collision_layer


func get_prompt() -> String:
	return "E: Pick up " + display_name


func can_interact(_player: Node3D) -> bool:
	return carrier == null


func interact(player: Node3D) -> void:
	if player.has_method("pick_up"):
		player.pick_up(self)


## Called by the player when picked up.
func on_picked_up(by: Node3D, carry_point: Node3D) -> void:
	carrier = by
	collision_layer = 0
	reparent(carry_point, false)
	position = Vector3.ZERO
	rotation = Vector3.ZERO


## Called by the player when put down. Lands on whatever is below the spot.
func on_dropped(world: Node, spot: Vector3, facing_y: float) -> void:
	carrier = null
	reparent(world, false)
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 1.5, spot + Vector3.DOWN * 6.0)
	query.exclude = [get_rid()]
	var hit := space.intersect_ray(query)
	global_position = hit.position if hit else spot
	global_rotation = Vector3(0.0, facing_y, 0.0)
	collision_layer = _collision_layer
