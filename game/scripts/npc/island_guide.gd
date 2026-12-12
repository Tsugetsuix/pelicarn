extends "res://scripts/npc/npc.gd"
## The local on a data-driven island (see IslandsDB). Points you to the
## injured creatures waiting there and shares local stories.

@export var island_id: String = ""


func get_lines(_player: Node3D) -> Array:
	var data: Dictionary = IslandsDB.ISLANDS.get(island_id, {})
	var out: Array = [data.get("guide", {}).get("intro", "Hello there!")]
	var island: Node = get_parent()
	var wild: Array = island.wild_here() if island.has_method("wild_here") else []
	for c in wild:
		var sp := SpeciesDB.get_species(c.species_id)
		var where := _direction(island.to_local(c.global_position))
		out.append("Someone saw an injured %s %s. %s" % [_common_name(sp.name), where, sp.get("found_by", "")])
	if wild.is_empty():
		out.append("Nobody has spotted an injured animal today. Come back another morning.")
	for id in data.get("species", []):
		var story: String = SpeciesDB.get_species(id).get("locals", "")
		if story != "" and not Archive.is_registered(id):
			# Stories are written as "Who: what they say".
			out.append(story.split(": ", true, 1)[-1])
			break
	return out


## "Grey seal pup" -> "grey seal pup", but "Eurasian otter" stays.
static func _common_name(n: String) -> String:
	for keep in ["Eurasian", "European", "Atlantic", "Caribbean", "Northern"]:
		if n.begins_with(keep):
			return n
	return n.left(1).to_lower() + n.substr(1)


static func _direction(p: Vector3) -> String:
	var dirs := ["towards the far side of the island", "on the right as you walk in", "on the left as you walk in"]
	if absf(p.x) < absf(p.z) * 0.6:
		return dirs[0] if p.z < 0 else "near the landing"
	return dirs[1] if p.x > 0 else dirs[2]
