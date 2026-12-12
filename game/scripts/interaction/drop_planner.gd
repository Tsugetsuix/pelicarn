class_name DropPlanner
extends RefCounted
## Works out where a carried thing would land if the player put it down now.
##
## Tries a spot in front of the player, then a little closer if that one is
## blocked. A spot is good when:
##   - nothing solid is between the player's hands and the spot (no dropping
##     through a wall or fence),
##   - there is ground below it (not the open sea or thin air), and
##   - the thing's footprint fits there without poking into anything.

## How far in front of the player to try, best first.
const DISTANCES: Array[float] = [1.1, 0.85, 0.7]
## Same as Carryable.on_dropped: look for ground from this high above the spot...
const RAY_UP := 1.5
## ...down to this far below it.
const RAY_DOWN := 6.0
## Ground higher than this above the player's feet is a wall top, not a table.
const MAX_STEP_UP := 1.3
const NO_ROOM := "No room here"
const NO_GROUND := "Nothing to put it down on here"


## Returns {"ok": bool, "spot": Vector3 (pass to on_dropped),
## "land": Vector3 (where it will sit), "reason": String}.
static func plan(player: Node3D, item: Node3D, facing_y: float) -> Dictionary:
	var space := player.get_world_3d().direct_space_state
	var exclude: Array[RID] = []
	if player is CollisionObject3D:
		exclude.append((player as CollisionObject3D).get_rid())
	if item is CollisionObject3D:
		exclude.append((item as CollisionObject3D).get_rid())
	var forward := Vector3(0, 0, -1).rotated(Vector3.UP, facing_y)
	var origin := player.global_position
	var hands := origin + Vector3.UP * 0.7
	var reason := NO_ROOM
	var first_land := origin + forward * DISTANCES[0]
	for i in DISTANCES.size():
		var spot := origin + forward * DISTANCES[i]
		# 1. A clear reach from the hands to just above the spot.
		var reach := PhysicsRayQueryParameters3D.create(hands, spot + Vector3.UP * 0.35)
		reach.exclude = exclude
		if not space.intersect_ray(reach).is_empty():
			reason = NO_ROOM
			continue
		# 2. Ground below the spot.
		var down := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * RAY_UP, spot + Vector3.DOWN * RAY_DOWN)
		down.exclude = exclude
		var hit := space.intersect_ray(down)
		if hit.is_empty():
			reason = NO_GROUND
			continue
		var land: Vector3 = hit.position
		if i == 0:
			first_land = land
		if land.y > origin.y + MAX_STEP_UP:
			reason = NO_ROOM
			continue
		# 3. Room for the thing itself.
		if not _fits(space, item, land, facing_y, exclude):
			reason = NO_ROOM
			continue
		return {"ok": true, "spot": spot, "land": land, "reason": ""}
	return {"ok": false, "spot": origin + forward * DISTANCES[0], "land": first_land, "reason": reason}


## True if the item's collision box, slightly shrunk and lifted off the
## ground, overlaps nothing at `land`.
static func _fits(space: PhysicsDirectSpaceState3D, item: Node3D, land: Vector3,
		facing_y: float, exclude: Array[RID]) -> bool:
	var box := footprint(item)
	if box.size == Vector3.ZERO:
		return true
	var shape := BoxShape3D.new()
	shape.size = Vector3(maxf(box.size.x - 0.2, 0.1), maxf(box.size.y - 0.15, 0.1), maxf(box.size.z - 0.2, 0.1))
	var basis := Basis(Vector3.UP, facing_y)
	var centre := box.get_center()
	# Sit the shrunk box 0.1 above the ground so touching the floor is fine.
	var local := Vector3(centre.x, box.position.y + 0.1 + shape.size.y * 0.5, centre.z)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(basis, land + basis * local)
	query.exclude = exclude
	query.collide_with_areas = false
	return space.intersect_shape(query, 1).is_empty()


## The item's collision box in its own space (cached), or an empty AABB.
static func footprint(item: Node3D) -> AABB:
	if item.has_meta(&"_drop_footprint"):
		return item.get_meta(&"_drop_footprint")
	var box := AABB()
	for c in item.get_children():
		var cs := c as CollisionShape3D
		if cs == null or cs.shape == null:
			continue
		var mesh := cs.shape.get_debug_mesh()
		if mesh == null:
			continue
		var b: AABB = cs.transform * mesh.get_aabb()
		box = b if box.size == Vector3.ZERO else box.merge(b)
	item.set_meta(&"_drop_footprint", box)
	return box
