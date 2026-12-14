class_name RestoreSpot
extends StaticBody3D
## One thing you press E on while mending an island or freeing a legend. It
## only asks the Restoration autoload what to say and what to do, so the rules
## live in one place (scripts/world/restoration.gd). Its parent builds the look.
##
##   role "hole":  a bare hole in a trampled patch; plant a seedling (key = site id)
##   role "block": a trunk or rockfall damming water; heave it (key = site id)
##   role "sign":  a sign of a legend; look closer (key = species id)
##   role "snag":  a rope, chain or rock holding a legend (key = species id)

@export var role: String = "hole"
@export var key: String = ""
@export var index: int = 0


func _ready() -> void:
	add_to_group("interactable")


func _rest() -> Node:
	return get_node_or_null("/root/Restoration")


func usable_while_carrying() -> bool:
	return role == "hole"


func can_interact(player: Node3D) -> bool:
	var r := _rest()
	if r == null:
		return false
	var held := Held.of(player)
	match role:
		"hole":
			return held != null and held.get("kind") == "seedling" and not r.is_mended(key) and not r.hole_planted(key, index)
		"block":
			return held == null and not r.is_mended(key)
		"sign":
			return held == null and r.sign_visible(key, index)
		"snag":
			return held == null and r.legend_stage(key) == "tangled" and not r.snag_cut(key, index)
	return false


func get_prompt() -> String:
	var r := _rest()
	var p := _local_player()
	match role:
		"hole":
			var held := Held.of(p)
			return "E: Plant the %s" % (held.call("describe") if held else "seedling")
		"block":
			return "E: Heave! (keep pressing, friends help)"
		"sign":
			return "E: Look closer"
		"snag":
			return r.snag_prompt(key, index, p) if r else ""
	return ""


func interact(player: Node3D) -> void:
	var r := _rest()
	if r == null:
		return
	match role:
		"hole":
			r.plant(key, index, player)
		"block":
			r.heave(key, player)
			var parent := get_parent()
			if parent and parent.has_method("nudge"):
				parent.nudge()
		"sign":
			r.find_sign(key, index, player)
		"snag":
			r.cut_snag(key, index, player)


func _local_player() -> Node3D:
	var net := get_node_or_null("/root/Net")
	return net.local_player() if net else null
