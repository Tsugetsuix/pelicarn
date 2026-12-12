class_name Carryable
extends StaticBody3D
## Something the player can pick up with E, carry, and put down again.
##
## Add a Carryable to the "interactable" group (done automatically in _ready).
## Any player can carry it, which keeps it co-op-ready.

const CarryFeel := preload("res://scripts/interaction/carry_feel.gd")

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
	var from := global_transform if is_inside_tree() else Transform3D()
	carrier = by
	collision_layer = 0
	InteractFX.settle(self)
	reparent(carry_point, false)
	position = Vector3.ZERO
	rotation = Vector3.ZERO
	# Looks only: glide into the hands and sway while carried.
	var old := get_node_or_null("CarryFeel")
	if old:
		old.free()
	var feel: Node = CarryFeel.new()
	feel.name = "CarryFeel"
	add_child(feel)
	if is_inside_tree():
		feel.setup(self, by, from)


## Called by the player when put down. Lands on whatever is below the spot.
func on_dropped(world: Node, spot: Vector3, facing_y: float) -> void:
	var from := global_position if is_inside_tree() else spot
	var by := carrier as CollisionObject3D
	carrier = null
	var feel := get_node_or_null("CarryFeel")
	if feel:
		feel.free()
	reparent(world, false)
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 1.5, spot + Vector3.DOWN * 6.0)
	query.exclude = [get_rid()] if by == null else [get_rid(), by.get_rid()]
	var hit := space.intersect_ray(query)
	global_position = hit.position if hit else spot
	global_rotation = Vector3(0.0, facing_y, 0.0)
	collision_layer = _collision_layer
	# Looks only: it's already on the ground; its visuals ease down from the hands.
	InteractFX.ease_visual_from(self, from, 0.18)


## A small "no" shake while carried (e.g. there's no room to put it down).
func refuse_drop() -> void:
	var feel := get_node_or_null("CarryFeel")
	if feel and feel.has_method("refuse"):
		feel.refuse()
