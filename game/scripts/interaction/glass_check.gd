class_name GlassCheck
## Pen glass (enclosure `GlassWalls`) is see-through but solid: nothing may be
## used through it. One ray from the player's chest to the target; true when a
## pen's glass is in between.

const CHEST := 1.0
const TARGET_LIFT := 0.3
const MAX_HITS := 4


static func blocks(player: Node3D, target: Node3D) -> bool:
	if player == null or target == null or not player.is_inside_tree():
		return false
	var space := player.get_world_3d().direct_space_state
	var from := player.global_position + Vector3.UP * CHEST
	var to := target.global_position + Vector3.UP * TARGET_LIFT
	var exclude: Array[RID] = []
	if player is CollisionObject3D:
		exclude.append((player as CollisionObject3D).get_rid())
	for i in MAX_HITS:
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.exclude = exclude
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return false
		var col: Object = hit.get("collider")
		if col is Node and (col as Node).name == "GlassWalls":
			return true
		if col is CollisionObject3D:
			exclude.append((col as CollisionObject3D).get_rid())
		else:
			return false
	return false
