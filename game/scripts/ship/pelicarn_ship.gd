extends Node3D
## The airship Pelicarn (placeholder slice).
##
## Tracks who is aboard (anyone inside the Aboard box), so later systems
## (crew, care, travel) can ask whether a player is on the ship.

signal player_boarded(player: Node3D)
signal player_left(player: Node3D)

var players_aboard: Array[Node3D] = []

@onready var _aboard_box: CollisionShape3D = $Aboard/CollisionShape3D


func _ready() -> void:
	add_to_group("ship")


func _physics_process(_delta: float) -> void:
	for p in get_tree().get_nodes_in_group("player"):
		var inside := _inside(p.global_position)
		if inside and p not in players_aboard:
			players_aboard.append(p)
			player_boarded.emit(p)
		elif not inside and p in players_aboard:
			players_aboard.erase(p)
			player_left.emit(p)


func is_aboard(player: Node3D) -> bool:
	return _inside(player.global_position)


func _inside(point: Vector3) -> bool:
	var half: Vector3 = (_aboard_box.shape as BoxShape3D).size * 0.5
	var p := _aboard_box.global_transform.affine_inverse() * point
	return absf(p.x) <= half.x and absf(p.y) <= half.y and absf(p.z) <= half.z
