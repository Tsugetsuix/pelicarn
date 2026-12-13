extends Node3D
## Root script for the ship's room GLBs (set as nodes/root_script in their
## .glb.import files): head_room, workshop, galley, sick_bay, map_room.
##
## Empties named "RoomLight<n>_r<range x 10>_e<energy x 10>" (made by light()
## in tools/art/ship/cosy.py) become small warm OmniLight3Ds without shadows,
## so the rooms glow at night. E.g. "RoomLight3_r45_e12" = 4.5 m, energy 1.2.
## Also plays the first animation, if the model has one.

const WARM := Color(1.0, 0.76, 0.5)


func _ready() -> void:
	for n in find_children("RoomLight*", "", true, false):
		_add_light(n as Node3D)
	var player := find_child("AnimationPlayer", false, false) as AnimationPlayer
	if player and not player.get_animation_list().is_empty():
		player.play(player.get_animation_list()[0])


func _add_light(marker: Node3D) -> void:
	if marker == null or marker.get_child_count() > 0:
		return
	var light_range := 4.0
	var energy := 1.0
	for part in String(marker.name).split("_"):
		if part.length() > 1 and part.substr(1).is_valid_int():
			if part.begins_with("r"):
				light_range = part.substr(1).to_int() / 10.0
			elif part.begins_with("e"):
				energy = part.substr(1).to_int() / 10.0
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = WARM
	light.light_energy = energy
	light.omni_range = light_range
	light.omni_attenuation = 1.2
	light.shadow_enabled = false
	light.light_specular = 0.3
	marker.add_child(light)
