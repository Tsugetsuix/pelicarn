extends SceneTree
# Checks the behaviour clips the loose-creature AI uses (creature_brain.gd):
# every model has "hide" and "eat"; hop / fly style species have "hop" and
# "fly"; swim style species have "swim". Clips are made by
# tools/creature_art/clips.py.
#   godot --headless --path . --script res://tests/creature_clips_check.gd
func _initialize():
	var fam: GDScript = load("res://scripts/data/creature_families.gd")
	var bad := 0
	var n := 0
	var counts := {"hide": 0, "eat": 0, "hop": 0, "fly": 0, "swim": 0}
	for id in DirAccess.get_directories_at("res://assets/creatures"):
		var scene: PackedScene = load("res://assets/creatures/%s/%s.glb" % [id, id])
		if scene == null:
			print("MISSING ", id); bad += 1; continue
		var m: Node = scene.instantiate()
		var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
		var anims: Array = ap.get_animation_list() if ap else []
		var style: String = str(fam.call("params", id).get("style", "run"))
		var need := ["idle", "walk", "sleep", "hide", "eat"]
		if style == "hop" or style == "fly":
			need += ["hop", "fly"]
		if style == "swim":
			need.append("swim")
		var missing := need.filter(func(a): return not anims.has(a))
		# Clips must be real loops with keyed tracks.
		for a in ["hide", "eat", "hop", "swim"]:
			if anims.has(a):
				var anim: Animation = ap.get_animation(a)
				if anim.get_track_count() == 0 or anim.length < 1.9:
					missing.append(a + "(empty)")
		for k in counts:
			if anims.has(k):
				counts[k] += 1
		if not missing.is_empty():
			print("BAD ", id, " style=", style, " missing=", missing); bad += 1
		n += 1
		m.free()
	print("clip counts: ", counts)
	print("creature clips: %d checked, %d with problems" % [n, bad])
	quit(1 if bad else 0)
