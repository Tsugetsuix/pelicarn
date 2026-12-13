extends "res://scripts/art/npc_look.gd"
## npc_look.gd for the decorative villagers (ambient_villager.gd): the villager
## asks for a clip in `anim_request` ("walk", "talk", "sit"...); for "idle" the
## usual NPC idles, glances and waves at a passing player are used.


func _choose(delta: float) -> Array:
	var want: Variant = _npc.get("anim_request") if _npc else null
	if want == null or String(want) == "" or String(want) == "idle":
		return super._choose(delta)
	var speed: Variant = _npc.get("anim_speed")
	return [String(want), float(speed) if speed != null else 1.0]
