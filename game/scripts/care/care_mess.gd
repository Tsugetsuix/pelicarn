extends Node3D
## A little pile of droppings in a pen (placeholder: three brown blobs).
## Hold a broom and press E near it to sweep it up. The pen's
## `settings.mess` bitmask says which spots are dirty (synced and saved).

var index: int = 0
var enclosure: Node3D
var dirty: bool = false
var _blobs: Node3D


func _ready() -> void:
	add_to_group("interactable")
	_blobs = Node3D.new()
	_blobs.name = "Visual"
	add_child(_blobs)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.3, 0.18)
	mat.roughness = 1.0
	var spots := [Vector3(0, 0.04, 0), Vector3(0.12, 0.03, 0.08), Vector3(-0.1, 0.03, 0.1)]
	for i in spots.size():
		var m := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.08 - i * 0.015
		s.height = s.radius * 1.2
		m.mesh = s
		m.material_override = mat
		m.position = spots[i]
		_blobs.add_child(m)
	# Art: assets/care/droppings.glb replaces the three blobs when it exists.
	var art: Node3D = load("res://scripts/art/care_art.gd").model("droppings")
	if art:
		for c in _blobs.get_children():
			c.free()
		art.rotation.y = float(index) * 1.7
		_blobs.add_child(art)
	_blobs.visible = dirty


func set_dirty(on: bool) -> void:
	if on == dirty:
		return
	dirty = on
	if _blobs == null:
		return
	_blobs.visible = on
	if not is_inside_tree():
		return
	if on:
		InteractFX.pop(_blobs, 0.2, 0.25)
	else:
		# A little puff of dust, then gone.
		FxKit.dust(self, global_position, "wood", 0.6)


func usable_while_carrying() -> bool:
	return true


func can_interact(player: Node3D) -> bool:
	var held := player.get("carried") as CareItem
	return dirty and held != null and held.kind == "broom"


func get_prompt() -> String:
	return "E: Sweep it up"


func interact(_player: Node3D) -> void:
	if enclosure and enclosure.call("sweep", index):
		InteractFX.float_text(self, "Swish!", 0.8)
		var audio := get_node_or_null("/root/Audio")
		if audio and audio.has_method("play_sfx"):
			audio.play_sfx("broom_swish", global_position)
