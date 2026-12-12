class_name LookPost
extends MeshInstance3D
## The single full-screen post pass (soft coloured outlines + vignette), see
## res://shaders/post_outline.gdshader. Added by day_night.gd at start-up:
##   LookPost.attach(world_root)
## It draws for every camera in the world, so it also works for split screen / co-op.
## Turn it off with `LookPost.set_enabled(tree, false)` (e.g. from a settings menu).

const SHADER := preload("res://shaders/post_outline.gdshader")


static func attach(parent: Node) -> LookPost:
	var existing := parent.get_node_or_null("LookPost") as LookPost
	if existing:
		return existing
	var post := LookPost.new()
	post.name = "LookPost"
	parent.add_child(post)
	return post


static func set_enabled(tree: SceneTree, on: bool) -> void:
	for n in tree.get_nodes_in_group("look_post"):
		(n as Node3D).visible = on


func _init() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	quad.flip_faces = true
	mesh = quad
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.render_priority = 127   # after the sea and everything else see-through
	material_override = m
	# Never culled: the vertex shader puts the quad on the screen itself.
	extra_cull_margin = 16384.0
	ignore_occlusion_culling = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_to_group("look_post")


func set_param(param: String, value: Variant) -> void:
	(material_override as ShaderMaterial).set_shader_parameter(param, value)
