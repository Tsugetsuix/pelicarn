extends Node3D
## Root script for ship GLBs with a looping animation (set as nodes/root_script
## in the .glb.import file): plays the first animation when the model appears.


func _ready() -> void:
	var player := find_child("AnimationPlayer", false, false) as AnimationPlayer
	if player and not player.get_animation_list().is_empty():
		player.play(player.get_animation_list()[0])
