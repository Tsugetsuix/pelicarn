class_name CameraKeepOut
extends RefCounted
## Round 6 (video review): the third-person camera pressed into a cottage roof
## and cabin roofs aboard (the whole view went flat red and teal), because the
## colliders stop at the walls and the roofs stand above them. Roofs get an
## extra box on a camera-only physics layer: the players' spring arms see it,
## nothing else does (players, creatures and gameplay rays use layer 1).

## Physics layer 20, only in the spring arm's mask.
const LAYER := 1 << 19
## The spring arm's mask: the world plus the camera-only boxes.
const SPRING_MASK := 1 | LAYER


## Adds a camera-only box under `parent` (`xform` in the parent's frame, `size`
## in metres). Returns the body ("CameraKeepOut").
static func add_box(parent: Node3D, xform: Transform3D, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "CameraKeepOut"
	body.collision_layer = LAYER
	body.collision_mask = 0
	body.transform = xform
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	return body


## Covers what of `model`'s meshes stands above `from_y` (in `parent`'s frame)
## with a camera-only box under `parent`, on only while `parent` is visible (a
## ship room that isn't built yet). Null when nothing is that high.
static func cover_above(parent: Node3D, model: Node3D, from_y: float) -> StaticBody3D:
	if parent == null or model == null or not parent.is_inside_tree():
		return null
	var inv := parent.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var b := (inv * mi.global_transform) * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first or box.end.y <= from_y + 0.05:
		return null
	var low := maxf(box.position.y, from_y)
	var size := Vector3(box.size.x, box.end.y - low, box.size.z)
	var centre := Vector3(box.get_center().x, (low + box.end.y) * 0.5, box.get_center().z)
	var body := add_box(parent, Transform3D(Basis(), centre), size)
	# A room that isn't built yet (hidden) has no roof to keep out of.
	var follow := func() -> void:
		if is_instance_valid(body):
			body.collision_layer = LAYER if parent.is_visible_in_tree() else 0
	parent.visibility_changed.connect(follow)
	follow.call()
	return body
