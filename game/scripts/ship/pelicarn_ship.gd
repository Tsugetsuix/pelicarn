extends Node3D
## The airship Pelicarn (placeholder slice).
##
## Tracks who is aboard through the Aboard area, so later systems
## (crew, care, travel) can ask whether a player is on the ship.

signal player_boarded(player: Node3D)
signal player_left(player: Node3D)

var players_aboard: Array[Node3D] = []


func _ready() -> void:
	add_to_group("ship")
	$Aboard.body_entered.connect(_on_body_entered)
	$Aboard.body_exited.connect(_on_body_exited)


func is_aboard(player: Node3D) -> bool:
	return player in players_aboard


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and body not in players_aboard:
		players_aboard.append(body)
		player_boarded.emit(body)


func _on_body_exited(body: Node3D) -> void:
	if body in players_aboard:
		players_aboard.erase(body)
		player_left.emit(body)
