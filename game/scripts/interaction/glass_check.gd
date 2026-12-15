class_name GlassCheck
## Pen glass (enclosure `GlassWalls`) is see-through but solid: nothing may be
## used through it. One ray from the player's chest to the target; true when a
## pen's glass is in between (`blocks`, also the host's reach check).
##
## Round 6 (item 8, "no prompts through walls"): `out_of_view` is the wider
## check the player's focus uses: something solid (a wall, a cabin, a hull)
## between the eyes and the thing hides its prompt. It looks past the player,
## what they hold, the target and its children, other players, animals and
## other interactables/carryables, and a hit right by the target counts as the
## target (things sit on tables and inside props). Several aims (low, middle,
## and head height for people); one clear line is enough.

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


## Eye height above the player's feet for the view check.
const EYE := 1.5
## A hit closer than this to the aimed point counts as reaching the target.
const NEAR_TARGET := 0.6
## Aim heights above the target's origin (people also get HEAD_AIM).
const AIMS: Array[float] = [0.3, 0.9]
const HEAD_AIM := 1.5


## True when nothing solid lets the player see `target` (focus only; looks only
## on this machine, the host keeps the glass-only `blocks`).
static func out_of_view(player: Node3D, target: Node3D) -> bool:
	if player == null or target == null or not player.is_inside_tree() or not target.is_inside_tree():
		return false
	if blocks(player, target):
		return true
	var space := player.get_world_3d().direct_space_state
	var eye_h := EYE
	if player.get("crouching") == true:
		eye_h = 1.0
	var eye := player.global_position + Vector3.UP * eye_h
	var chest := player.global_position + Vector3.UP * CHEST
	var mask: int = (player as CollisionObject3D).collision_mask if player is CollisionObject3D else 0xFFFFFFFF
	var heights: Array[float] = AIMS.duplicate()
	if _is_person(target):
		heights.append(HEAD_AIM)
	for h in heights:
		var aim := target.global_position + Vector3.UP * h
		if _clear(space, player, target, eye, aim, mask) or _clear(space, player, target, chest, aim, mask):
			return false
	return true


static func _is_person(n: Node) -> bool:
	return n.is_in_group("npc") or n.is_in_group("player") or n.get("npc_id") != null


static func _clear(space: PhysicsDirectSpaceState3D, player: Node3D, target: Node3D,
		from: Vector3, to: Vector3, mask: int) -> bool:
	var exclude: Array[RID] = []
	if player is CollisionObject3D:
		exclude.append((player as CollisionObject3D).get_rid())
	var held := Held.of(player) as CollisionObject3D
	if held:
		exclude.append(held.get_rid())
	for i in MAX_HITS + 2:
		var q := PhysicsRayQueryParameters3D.create(from, to, mask, exclude)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return true
		var col: Object = hit.get("collider")
		if col is CollisionObject3D and _see_through(col as Node, target):
			exclude.append((col as CollisionObject3D).get_rid())
			continue
		# Right by the aim: the target sits in or on this (a bunk, a table)
		# unless the aim is on the far side of it (a pennant behind a wall).
		if (hit.position as Vector3).distance_to(to) < NEAR_TARGET:
			return not _behind(space, target, hit, from, to, mask, exclude)
		return false
	return true


## True when `to` lies outside the hit collider, on its far side (looking back
## from the aim, the same collider is met before the player).
static func _behind(space: PhysicsDirectSpaceState3D, target: Node3D, hit: Dictionary,
		from: Vector3, to: Vector3, mask: int, exclude: Array[RID]) -> bool:
	var dir := (to - from).normalized()
	var back_to := (hit.position as Vector3) - dir * 0.05
	var skip: Array[RID] = exclude.duplicate()
	for i in MAX_HITS:
		var q := PhysicsRayQueryParameters3D.create(to, back_to, mask, skip)
		var h := space.intersect_ray(q)
		if h.is_empty():
			return false
		if h.rid == hit.rid:
			return true
		skip.append(h.rid)
	return false


## Things the view check looks past: the target and its parts, people,
## animals and small usable things.
static func _see_through(n: Node, target: Node3D) -> bool:
	if n == target or target.is_ancestor_of(n):
		return true
	var c := n
	while c:
		if c.is_in_group("player") or c.is_in_group("creature") or c.is_in_group("wildlife") \
				or c.is_in_group("interactable") or c is Carryable:
			return true
		if c.is_in_group("ship") or c == target.get_tree().current_scene:
			break
		c = c.get_parent()
	return false
