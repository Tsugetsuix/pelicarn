extends "res://scripts/art/character_anim.gd"
## Dresses and animates the shared NPC model (assets/characters/npc/npc.glb).
##
## Sits on the "Model" node under an NPC (scenes/npc/npc.tscn). Reads the
## parent's npc_id / display_name / coat_color / hat_color (the values npc.gd
## uses) and picks, from a hash of the id plus a few words in the name:
## body shape (tall, short, round, elder), hair style and colour, skin, hat
## shape, accessories (beard, moustache, glasses, pipe, flower, apron, scarf,
## bag, tool belt, long coat, vest) and a favourite idle (look around, hands on
## hips, arms crossed, tending a task with a hammer). The same person always
## looks the same. Waves when the player comes close, watches the player with
## its head, plays "talk"/"talk2" while its dialogue is open and turns to face
## the speaker. Blinks and head turns come from character_anim.gd.
## Read-only towards the NPC: it never changes npc.gd state.

const SKINS := [Color("f3c7a1"), Color("e2a77c"), Color("c08a5e"), Color("8f5a3a"), Color("f8d8bf"), Color("6e4430")]
const HAIR_COLORS := [Color("7a4426"), Color("2e2420"), Color("c98a3d"), Color("b8b2aa"), Color("a8442a"), Color("e3c77a"), Color("4a3326")]
const HAIR_STYLES := ["Hair_Short", "Hair_Bun", "Hair_Braid", "Hair_Bald", "Hair_Curly", "Hair_Pony", "Hair_Long", "Hair_Bob"]
## Styles that fit under a hat.
const HAT_HAIR := ["Hair_Short", "Hair_Braid", "Hair_Bald", "Hair_Pony", "Hair_Long", "Hair_Bob"]
const HAT_STYLES := ["Hat_Brim", "Hat_Cap", "Hat_Top", "Hat_Beanie", "Hat_Bandana"]
const EXTRAS := ["Beard", "Moustache", "Glasses", "Pipe", "Flower", "Apron", "Scarf", "Bag", "ToolBelt", "LongCoat", "Vest", "Hammer"]
const TROUSERS := [Color("6d5643"), Color("4a4f5c"), Color("7a6a4f"), Color("3f4a3c"), Color("5c3f36")]
const ACCENTS := [Color("d9534f"), Color("f0b33c"), Color("5aa6c8"), Color("8c5bb0"), Color("6fb35a"), Color("e07ba5")]
const IDLES := ["idle", "idle_look", "idle_hips", "idle_crossed"]
## name: [width, height]
const SHAPES := {"plain": [1.0, 1.0], "tall": [0.95, 1.1], "short": [1.04, 0.88], "round": [1.17, 0.97], "slim": [0.9, 1.04]}

## Turn towards the person you're talking to.
@export var face_speaker: bool = true

var _npc: Node3D
var _rest_yaw: float = 0.0
var _base_idle: String = "idle"
var _shape := Vector2.ONE
var _elder: bool = false
var _talk_clip: String = "talk"
var _wave_t: float = 0.0
var _wave_cool: float = 0.0
var _player_near: bool = false
var _idle_swap: float = 12.0
var _idle_now: String = "idle"
var _head_up: int = 1
var _h: int = 0


func _setup() -> void:
	_npc = get_parent() as Node3D
	_rest_yaw = rotation.y
	_look_enabled = true
	add_to_group("npc_look")
	if _skel:
		_head_up = _up_axis("head")
	# Wait a frame so whoever made this NPC has set its colours and names.
	_apply.call_deferred()


func _find_body() -> Node3D:
	return null  # NPCs are StaticBody3D; nothing to read velocity from.


func _apply() -> void:
	var npc := _npc
	if npc == null:
		return
	var id := str(npc.get("npc_id")) if npc.get("npc_id") != null else ""
	var dn := str(npc.get("display_name")) if npc.get("display_name") != null else ""
	var key := id if id != "" else dn
	var lower := (key + " " + dn).to_lower()
	var h: int = absi(key.hash())
	_h = h
	var coat: Color = npc.get("coat_color") if npc.get("coat_color") != null else Color(0.3, 0.4, 0.6)
	var hat: Color = npc.get("hat_color") if npc.get("hat_color") != null else Color(0, 0, 0, 0)
	var r := RandomNumberGenerator.new()
	r.seed = h

	var shape_names := SHAPES.keys()
	var shape: String = shape_names[r.randi() % shape_names.size()]
	_elder = "old" in lower or r.randf() < 0.12
	var hair_style: String = HAIR_STYLES[r.randi() % HAIR_STYLES.size()]
	var hat_style: String = HAT_STYLES[r.randi() % HAT_STYLES.size()]
	var skin: Color = SKINS[r.randi() % SKINS.size()]
	var hair: Color = HAIR_COLORS[r.randi() % HAIR_COLORS.size()]
	var trousers: Color = TROUSERS[r.randi() % TROUSERS.size()]
	var accent: Color = ACCENTS[r.randi() % ACCENTS.size()]
	var on := {}
	on["Beard"] = r.randf() < 0.22
	on["Moustache"] = not on["Beard"] and r.randf() < 0.15
	on["Glasses"] = r.randf() < 0.25
	on["Pipe"] = r.randf() < 0.1
	on["Flower"] = r.randf() < 0.18
	on["Apron"] = r.randf() < 0.18
	on["Scarf"] = r.randf() < 0.35
	on["Bag"] = r.randf() < 0.3
	on["ToolBelt"] = not on["Apron"] and r.randf() < 0.2
	on["LongCoat"] = r.randf() < 0.3
	on["Vest"] = r.randf() < 0.25
	_base_idle = IDLES[r.randi() % IDLES.size()]

	# A few words in the name say a lot about a person.
	if _elder:
		hair = HAIR_COLORS[3]
		if r.randf() < 0.5:
			on["Beard"] = true
			on["Moustache"] = false
	if "cook" in lower:
		on["Apron"] = true
		hat_style = "Hat_Bandana"
		shape = "round"
	if "engineer" in lower or "mechanic" in lower or "smith" in lower or "woodcutter" in lower:
		on["ToolBelt"] = true
		on["Apron"] = false
		_base_idle = "idle_tend"
	if "archiv" in lower or "cartograph" in lower or "dr." in lower or "vet" in lower:
		on["Glasses"] = true
		on["Vest"] = true
		on["Pipe"] = false
	if "fisher" in lower or "harbour" in lower or "diver" in lower or "net" in lower:
		hat_style = "Hat_Cap" if "harbour" in lower else hat_style
		on["Scarf"] = true
	if "keeper" in lower or "shepherd" in lower or "reed" in lower or "bee" in lower:
		on["Flower"] = true
	if "guide" in lower or "scout" in lower or "caravan" in lower:
		on["Bag"] = true
		on["LongCoat"] = true
	if "captain" in lower or "master" in lower:
		hat_style = "Hat_Top"
	on["Hammer"] = _base_idle == "idle_tend"
	if on["Hammer"]:
		on["ToolBelt"] = true
	if on["Apron"]:
		on["LongCoat"] = false
	var has_hat := hat.a > 0.0
	if has_hat and not (hair_style in HAT_HAIR):
		hair_style = HAT_HAIR[h % HAT_HAIR.size()]
	if hair_style == "Hair_Bald" and not _elder and r.randf() < 0.6:
		hair_style = "Hair_Short"

	for s in HAIR_STYLES:
		_show(s, s == hair_style)
	for s in HAT_STYLES:
		_show(s, has_hat and s == hat_style)
	for e in EXTRAS:
		_show(e, bool(on.get(e, false)))

	_shape = Vector2(SHAPES[shape][0], SHAPES[shape][1])
	if _elder:
		_shape.y *= 0.95
	scale = Vector3(_shape.x, _shape.y, _shape.x)
	_rest_scale = scale

	var trim := coat.darkened(0.45)
	var tints := {
		"npc_coat": coat,
		"npc_trim": trim,
		"npc_hat": Color(hat.r, hat.g, hat.b, 1.0),
		"npc_skin": skin,
		"npc_nose": skin.darkened(0.08).lerp(Color("e88a7a"), 0.25),
		"npc_hair": hair,
		"npc_trousers": trousers,
		"npc_scarf": accent,
		"npc_accent": accent.lerp(Color.WHITE, 0.15),
	}
	var made := {}
	for m in find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			if src == null or not tints.has(src.resource_name):
				continue
			if not made.has(src.resource_name):
				var dup := src.duplicate() as BaseMaterial3D
				if dup:
					dup.albedo_color = tints[src.resource_name]
				made[src.resource_name] = dup
			mi.set_surface_override_material(s, made[src.resource_name])
	_idle_now = _base_idle
	_idle_swap = 8.0 + float(h % 100) / 10.0
	if _anim:
		_play(_base_idle, 1.0)
		# Don't let every NPC breathe in step.
		_anim.seek(float(h % 100) / 25.0, true)


func _show(node_name: String, visible_now: bool) -> void:
	var n := find_child(node_name, true, false) as Node3D
	if n:
		n.visible = visible_now


func _on_dialogue(speaker: String, _lines: Array) -> void:
	if _npc and speaker == str(_npc.get("display_name")):
		if not _talking:
			_talk_clip = "talk2" if _talk_clip == "talk" else "talk"
		_talking = true


func _choose(delta: float) -> Array:
	var events := get_node_or_null("/root/Events")
	if _talking and (events == null or not events.get("ui_open")):
		_talking = false
		_wave_cool = 20.0
	var p := _nearest_player(9.0)
	var d := INF if p == null else p.global_position.distance_to(global_position)

	if _talking:
		_face(p, delta)
		return [_talk_clip, 1.0]
	_relax_facing(delta)

	# Wave hello when the player walks up.
	_wave_cool = maxf(0.0, _wave_cool - delta)
	if d < 6.5 and not _player_near:
		_player_near = true
		if _wave_cool <= 0.0:
			_wave_t = 1.8
			_wave_cool = 40.0
	elif d > 9.0:
		_player_near = false
	if _wave_t > 0.0:
		_wave_t -= delta
		return ["wave", 1.0]

	# Swap to another idle now and then so nobody stands like a statue.
	if _base_idle != "idle_tend":
		_idle_swap -= delta
		if _idle_swap <= 0.0:
			if _idle_now == _base_idle:
				_idle_now = "idle_look" if _base_idle != "idle_look" else "idle"
				_idle_swap = 6.0
			else:
				_idle_now = _base_idle
				_idle_swap = randf_range(10.0, 22.0)
	return [_idle_now, 0.85 if _elder else 1.0]


func _procedural(delta: float) -> void:
	super._procedural(delta)
	if _skel == null:
		return
	if _elder:
		_turn_bone("spine", 0.0, -0.12)
		_turn_bone("neck", 0.0, 0.1)
	# Every head is the same size whatever the body shape.
	if _bone.has("head") and (_shape.x != 1.0 or _shape.y != 1.0):
		var idx: int = _bone["head"]
		var sc := _skel.get_bone_pose_scale(idx)
		for i in 3:
			sc[i] *= (1.0 / _shape.y) if i == _head_up else (1.0 / _shape.x)
		_skel.set_bone_pose_scale(idx, sc)


func _find_look_target() -> Node3D:
	var p := _nearest_player(LOOK_RANGE + 1.5)
	if p:
		return p
	return null


func _face(p: Node3D, delta: float) -> void:
	if not face_speaker or p == null:
		return
	var to := p.global_position - global_position
	if Vector2(to.x, to.z).length() > 0.2:
		var want := atan2(-to.x, -to.z)
		global_rotation.y = lerp_angle(global_rotation.y, want, 6.0 * delta)


func _relax_facing(delta: float) -> void:
	if face_speaker and absf(angle_difference(rotation.y, _rest_yaw)) > 0.01:
		rotation.y = lerp_angle(rotation.y, _rest_yaw, 3.0 * delta)


func _nearest_player(max_d: float) -> Node3D:
	var best: Node3D = null
	var best_d := max_d
	for p in get_tree().get_nodes_in_group("player"):
		var d := (p as Node3D).global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = p
	return best
