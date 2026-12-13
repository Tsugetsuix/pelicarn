class_name Held
## What a player is holding, or null; never a freed object.


static func of(p: Node) -> Node3D:
	if p == null or not is_instance_valid(p):
		return null
	var v: Variant = p.get("carried")
	if v == null or not is_instance_valid(v):
		return null
	return v as Node3D
