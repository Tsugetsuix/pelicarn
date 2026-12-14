extends RefCounted
## The four pickable crew looks for the player model (assets/characters/player/player.glb).
##
## Each look = one headgear node in the model (`Look0_Hat` .. `Look3_Hat`, the
## others are hidden) + colours for the shared body materials (jacket, trim,
## scarf, hair, skin...). Used by character_anim.gd `set_crew_look(i)`.
##
## Performance: recoloured materials are made once per look and material and
## shared by every player wearing that look (static cache); nothing is made per
## frame. Materials keep the model's painted vertex colours (see base()).


## name, then colours per material name in the glb. Look 0 is the original.
const LOOKS: Array[Dictionary] = [
	{
		"name": "Aviator",
		"hat": "Look0_Hat",
		"colors": {},
	},
	{
		"name": "Bobble",
		"hat": "Look1_Hat",
		"colors": {
			"coat": Color("e2a12d"), "coat_trim": Color("9a6516"),
			"scarf": Color("2f5fb0"), "scarf_stripe": Color("f4efe2"),
			"hair": Color("2e2420"), "skin": Color("c98f66"), "nose": Color("c08260"),
			"trousers": Color("4a4f5c"), "glove": Color("7a4a2a"),
		},
	},
	{
		"name": "Explorer",
		"hat": "Look2_Hat",
		"colors": {
			"coat": Color("7d4fa6"), "coat_trim": Color("4b2c68"),
			"scarf": Color("5cc4a0"), "scarf_stripe": Color("f6edd2"),
			"hair": Color("c4622d"), "skin": Color("dfa682"), "nose": Color("d69a78"),
			"trousers": Color("7a6a4f"), "glove": Color("c9a26a"),
		},
	},
	{
		"name": "Headscarf",
		"hat": "Look3_Hat",
		"colors": {
			"coat": Color("d24b3c"), "coat_trim": Color("7f2a22"),
			"scarf": Color("f2c84b"), "scarf_stripe": Color("fff6dc"),
			"hair": Color("2a1c16"), "skin": Color("8f5a3a"), "nose": Color("7d4b30"),
			"trousers": Color("3f4a3c"), "glove": Color("5a3520"),
		},
	},
]

static var _mats: Dictionary = {}  # "look|material name" -> material
static var _made: Dictionary = {}  # instance ids of materials base() made


## The people's models carry baked shading in vertex colours (ambient occlusion,
## blush, lid liner, dust on hems). base() gives the material to draw a surface
## with: a copy of it with vertex colours on (lit PBR, softer on faces than the
## toon shader; a ShaderMaterial gets `use_vertex_color` = 1). Shared and cached;
## safe to call with its own result.
static func base(src: Material) -> Material:
	if src == null or _made.has(src.get_instance_id()):
		return src
	var key := "b|%d" % src.get_instance_id()
	if _mats.has(key):
		return _mats[key]
	var out: Material = src
	if src is ShaderMaterial:
		var d := src.duplicate() as ShaderMaterial
		d.set_shader_parameter("use_vertex_color", 1.0)
		out = d
	elif src is BaseMaterial3D:
		# Lit (PBR) with the painted vertex colours: the toon shader flattened
		# the faces (round 5 test), so people keep this softer shading.
		var d := (src as BaseMaterial3D).duplicate() as BaseMaterial3D
		d.vertex_color_use_as_albedo = true
		if _is_skin(src):
			_skin_look(d)
		out = d
	_made[out.get_instance_id()] = true
	_mats[key] = out
	return out


## Skin and nose materials (by glTF material name: skin, nose, npc_skin, npc_nose).
static func _is_skin(m: Material) -> bool:
	var n := m.resource_name.to_lower()
	return n.contains("skin") or n.contains("nose")


## Faces (round 6b, Romke: "faces still bad"): matte, a little warmer and rosier,
## and a soft rim of light on the edges, so skin reads as skin and not as
## shiny pale plastic. Shadows on the face are lifted by the rim, not by AO.
const SKIN_WARM := Color(1.0, 0.98, 0.97)
const SKIN_RIM := 0.32
const SKIN_RIM_TINT := 0.75
const SKIN_SPECULAR := 0.22
## Skin takes no shadows (see _skin_look); false brings them back.
const SKIN_NO_SHADOWS := true


static func _skin_look(d: BaseMaterial3D) -> void:
	d.albedo_color = d.albedo_color * SKIN_WARM
	d.roughness = maxf(d.roughness, 0.82)
	d.metallic = 0.0
	d.metallic_specular = SKIN_SPECULAR
	d.rim_enabled = true
	d.rim = SKIN_RIM
	d.rim_tint = SKIN_RIM_TINT
	# Sun shadows on a face are small and hard (nose, brows, sockets) and made
	# faces look blotchy; skin is lit by the sun and sky but takes no shadows.
	d.disable_receive_shadows = SKIN_NO_SHADOWS


## Gives every mesh of a person's model its vertex-coloured materials (see base()).
## Marks the meshes "toonified" so LookToonify doesn't convert them again (it
## would drop the vertex colours). Call once, at start
## (character_anim.gd defers it a frame; any look tint already set is kept).
static func use_vertex_colors(model: Node) -> void:
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		mi.set_meta("toonified", true)
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			if src == null:
				continue
			# Keep a look's tint (made by base() already); replace a plain toon or none.
			var cur := mi.get_surface_override_material(s)
			if cur and _made.has(cur.get_instance_id()):
				continue
			mi.set_surface_override_material(s, base(cur if cur is BaseMaterial3D else src))


static func count() -> int:
	return LOOKS.size()


static func look_name(i: int) -> String:
	return str(LOOKS[wrapi(i, 0, LOOKS.size())]["name"])


## True when `model` is a player model that has crew looks.
static func has_looks(model: Node) -> bool:
	return model.find_child("Look0_Hat", true, false) != null


## Show look i's headgear and recolour the body. Cheap: call on change only.
static func apply(model: Node, i: int) -> void:
	i = wrapi(i, 0, LOOKS.size())
	var look: Dictionary = LOOKS[i]
	for k in LOOKS.size():
		var hat := model.find_child(str(LOOKS[k]["hat"]), true, false) as Node3D
		if hat:
			hat.visible = k == i
	var colors: Dictionary = look["colors"]
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			if src == null:
				continue
			var key := src.resource_name
			var want: Material = base(src)
			if colors.has(key):
				want = _tinted(i, src, colors[key])
			if mi.get_surface_override_material(s) != want:
				mi.set_surface_override_material(s, want)


static func _tinted(i: int, src: Material, c: Color) -> Material:
	var key := "%d|%s" % [i, src.resource_name]
	if _mats.has(key):
		return _mats[key]
	var dup := src.duplicate() as BaseMaterial3D
	if dup == null:
		return src
	dup.albedo_color = c
	var out := base(dup)
	_mats[key] = out
	return out


## Applies a menu look (Social profile): {"hat": 0-3, "<material>": palette index, ...}.
## `palettes` maps material name -> Array of Colors (index 0 = the look's own colour),
## e.g. Social.LOOK_PARTS[part][1]. The hat picks the base look (headgear and
## colours); other entries above 0 recolour one material. Shared, cached materials.
static func apply_profile(model: Node, look: Dictionary, palettes: Dictionary) -> void:
	var i := wrapi(int(look.get("hat", 0)), 0, LOOKS.size())
	apply(model, i)
	var picks := {}
	for part in palettes:
		var idx := int(look.get(part, 0))
		var pal: Array = palettes[part]
		if idx > 0 and pal.size() > 0:
			picks[part] = pal[clampi(idx, 0, pal.size() - 1)] as Color
	if picks.is_empty():
		return
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			if src == null or not picks.has(src.resource_name):
				continue
			var c: Color = picks[src.resource_name]
			var key := "p|%s|%s" % [src.resource_name, c.to_html()]
			var want: Material = _mats.get(key)
			if want == null:
				var dup := src.duplicate() as BaseMaterial3D
				if dup == null:
					continue
				dup.albedo_color = c
				want = base(dup)
				_mats[key] = want
			mi.set_surface_override_material(s, want)
