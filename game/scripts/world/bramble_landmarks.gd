extends Node3D
## Adds Bramble Isle's landmarks (oak, skeps, fence, blackberries) once its scene is ready.


func _ready() -> void:
	load("res://scripts/world/hand_island_landmarks.gd").attach(self, "bramble_isle")
