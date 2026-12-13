class_name CareArt
extends RefCounted
## Models for hands-on care (game/assets/care/<name>.glb, built by
## tools/art/care/build.py). The care scripts build placeholder meshes first and
## swap in a model here when the file exists, so they keep working without art.
##
##   var m := CareArt.model("bucket")    # null if there is no such file
##
## Named parts gameplay can use: bucket `Fill` (origin on the floor, scale y =
## level), food_bowl `Bowl` / `Food` / `Food_<food id>` (see show_food),
## lamp_dial `Needle` (turn around z), towel `Towel`.

const DIR := "res://assets/care/%s.glb"


static func has(file: String) -> bool:
	return ResourceLoader.exists(DIR % file)


static func model(file: String) -> Node3D:
	if not has(file):
		return null
	var scene := load(DIR % file) as PackedScene
	return scene.instantiate() as Node3D if scene else null


## Show the food heap that matches `food` (Food_<food>), or the plain `Food`
## heap tinted `tint` when there is no variant for it.
static func show_food(bowl: Node3D, food: String, tint: Color) -> void:
	var found := false
	for c in bowl.get_children():
		if str(c.name).begins_with("Food_"):
			var on := str(c.name) == "Food_" + food
			(c as Node3D).visible = on
			found = found or on
	var plain := bowl.get_node_or_null("Food") as MeshInstance3D
	if plain:
		plain.visible = not found
		if not found:
			var m := plain.material_override as StandardMaterial3D
			if m == null:
				m = StandardMaterial3D.new()
				m.roughness = 0.8
				plain.material_override = m
			m.albedo_color = tint
