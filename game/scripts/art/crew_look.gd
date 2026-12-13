extends RefCounted
## The four pickable crew looks for the player model (assets/characters/player/player.glb).
##
## Each look = one headgear node in the model (`Look0_Hat` .. `Look3_Hat`, the
## others are hidden) + colours for the shared body materials (jacket, trim,
## scarf, hair, skin...). Used by character_anim.gd `set_crew_look(i)`.
##
## Performance: recoloured materials are made once per look and material and
## shared by every player wearing that look (static cache); nothing is made per
## frame. When the model was already converted by LookToonify the shared toon
## version of each colour is used instead (LookToonify caches those by colour).

const TOONIFY_PATH := "res://scripts/art/look_toonify.gd"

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
			"hair": Color("2e2420"), "skin": Color("cf9a6c"), "nose": Color("c3865c"),
			"trousers": Color("4a4f5c"), "glove": Color("7a4a2a"),
		},
	},
	{
		"name": "Explorer",
		"hat": "Look2_Hat",
		"colors": {
			"coat": Color("7d4fa6"), "coat_trim": Color("4b2c68"),
			"scarf": Color("5cc4a0"), "scarf_stripe": Color("f6edd2"),
			"hair": Color("c4622d"), "skin": Color("f8dcc4"), "nose": Color("f0b79a"),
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

static var _mats: Dictionary = {}  # "look|material name" -> StandardMaterial3D
static var _toonify: Script = null
static var _toonify_checked: bool = false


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
		var toon := mi.has_meta("toonified")
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			if src == null:
				continue
			var key := src.resource_name
			var want: Material = src
			if colors.has(key):
				want = _tinted(i, src, colors[key])
			elif mi.get_surface_override_material(s) == null:
				continue  # never touched: leave it (and LookToonify) alone
			if toon:
				var t := _toon(want)
				if t:
					want = t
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
	_mats[key] = dup
	return dup


static func _toon(m: Material) -> Material:
	if not _toonify_checked:
		_toonify_checked = true
		if ResourceLoader.exists(TOONIFY_PATH):
			_toonify = load(TOONIFY_PATH) as Script
	if _toonify == null:
		return null
	return _toonify.call("toon_for", m) as Material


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
		var toon := mi.has_meta("toonified")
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
				_mats[key] = dup
				want = dup
			if toon:
				var t := _toon(want)
				if t:
					want = t
			mi.set_surface_override_material(s, want)
