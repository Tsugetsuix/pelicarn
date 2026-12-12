extends SceneTree
# Checks every creature model: loads, has idle/walk/sleep and a Bandage node.
#   godot --headless --path . --script res://tests/creature_models_check.gd
func _initialize():
	var bad := 0
	var n := 0
	for id in DirAccess.get_directories_at("res://assets/creatures"):
		var path := "res://assets/creatures/%s/%s.glb" % [id, id]
		var scene: PackedScene = load(path)
		if scene == null:
			print("MISSING ", path); bad += 1; continue
		var m: Node = scene.instantiate()
		var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
		var anims: Array = ap.get_animation_list() if ap else []
		var ok := ap != null and m.find_child("Bandage", true, false) != null
		for a in ["idle", "walk", "sleep"]:
			ok = ok and anims.has(a)
		if not ok:
			print("BAD ", id, " anims=", anims); bad += 1
		n += 1
		m.free()
	print("creature models: %d checked, %d with problems" % [n, bad])
	quit(1 if bad else 0)
