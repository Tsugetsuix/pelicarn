extends RefCounted
## The four pickable crew looks for the player model (assets/characters/player/player.glb).
##
## Each look = a body (`RigM` / `RigF`, art round 7: the model holds both
## Quaternius bodies, the other one is hidden), one headgear node (`Look0_Hat` ..
## `Look3_Hat`, the others are hidden; every rig has its own copy) + colours for
## the shared body materials (coat, trousers, scarf, hair, skin...). Used by
## character_anim.gd `set_crew_look(i)`.
##
## Performance: recoloured materials are made once per look and material and
## shared by every player wearing that look (static cache); nothing is made per
## frame. Materials keep the model's painted vertex colours (see base()).


## name, body rig, headgear, then colours per material name in the glb.
const LOOKS: Array[Dictionary] = [
	{
		"name": "Aviator",
		"body": "RigM",
		"hat": "Look0_Hat",
		"colors": {
			"coat": Color("2c6f74"), "coat_trim": Color("1d4a4d"),
			"hair": Color("6b3c22"), "skin": Color("d69474"), "trousers": Color("6a5644"),
		},
	},
	{
		"name": "Bobble",
		"body": "RigF",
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
		"body": "RigM",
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
		"body": "RigF",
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
		out = d
	_made[out.get_instance_id()] = true
	_apply_lift(out)
	_mats[key] = out
	return out


## Round 8 (explorer fix 4): at night people read near black. A gentle moonlit
## lift (a little cool emission on every people material, scaled by `amount`
## 0..1 = FxKit.night_amount) keeps them readable. Looks only, this machine.
## NIGHT_LIFT is the emission energy at full night; a guess.
const NIGHT_LIFT := 0.3
const NIGHT_LIFT_COLOR := Color(0.4, 0.46, 0.7)
static var _lift := 0.0


static func set_night_lift(amount: float) -> void:
	amount = clampf(amount, 0.0, 1.0)
	if is_equal_approx(amount, _lift):
		return
	_lift = amount
	for key in _mats:
		_apply_lift(_mats[key])


static func _apply_lift(mat: Variant) -> void:
	var m := mat as BaseMaterial3D
	if m == null:
		return
	m.emission_enabled = _lift > 0.01
	m.emission = NIGHT_LIFT_COLOR
	m.emission_energy_multiplier = NIGHT_LIFT * _lift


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
	for rig in ["RigM", "RigF"]:
		var r := model.find_child(rig, true, false) as Node3D
		if r:
			r.visible = rig == str(look.get("body", "RigM"))
	for k in LOOKS.size():
		for hat in model.find_children(str(LOOKS[k]["hat"]), "Node3D", true, false):
			(hat as Node3D).visible = k == i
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
	_apply_lift(out)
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
				_apply_lift(want)
				_mats[key] = want
			mi.set_surface_override_material(s, want)
