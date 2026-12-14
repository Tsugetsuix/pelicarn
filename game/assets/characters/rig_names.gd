@tool
extends EditorScenePostImport
## Import script for the people's models (assets/characters/*/*.glb, art round 7).
## The models hold two rigs (RigM, RigF) with the same parts; Blender needs unique
## names, so the build gives them a "__M" / "__F" ending. This drops it, so both
## rigs have the same node names (Head, Body, Look0_Hat, Hair_Short...).


func _post_import(scene: Node) -> Object:
	_strip(scene)
	return scene


func _strip(n: Node) -> void:
	var s := String(n.name)
	var i := s.find("__")
	if i > 0:
		n.name = s.substr(0, i)
	for c in n.get_children():
		_strip(c)
