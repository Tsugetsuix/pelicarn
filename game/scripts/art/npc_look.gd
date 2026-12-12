extends Node3D
## Dresses the shared NPC model (assets/characters/npc/npc.glb) for one person.
##
## Sits on the "Model" node under an NPC (scenes/npc/npc.tscn). Reads the
## parent's coat_color / hat_color (the same values npc.gd uses) and tints the
## model's coat and hat. Hair style, hat shape, apron, beard, glasses, skin and
## hair colour are picked from a hash of npc_id (or display_name), so every
## islander looks a bit different but always the same from day to day.
## Plays "idle", and "talk" while that person's dialogue is open.
## Read-only towards the NPC: it never changes npc.gd state.

const SKINS := [Color("f2c29b"), Color("e0a47a"), Color("b97a52"), Color("8a5638"), Color("f7d6bd")]
const HAIR_COLORS := [Color("7a4426"), Color("2e2420"), Color("c98a3d"), Color("b8b2aa"), Color("a8442a"), Color("e3c77a")]
const HAIR_STYLES := ["Hair_0", "Hair_1", "Hair_2", "Hair_3"]
const HAT_STYLES := ["Hat_Brim", "Hat_Cap"]

## Turn towards the person you're talking to.
@export var face_speaker: bool = true

var _anim: AnimationPlayer
var _talking: bool = false
var _rest_yaw: float = 0.0


func _ready() -> void:
	_rest_yaw = rotation.y
	_anim = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim:
		for clip in _anim.get_animation_list():
			_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	# Wait a frame so whoever made this NPC has set its colours and names.
	_apply.call_deferred()
	var events := get_node_or_null("/root/Events")
	if events and events.has_signal("dialogue_requested"):
		events.dialogue_requested.connect(_on_dialogue)


func _apply() -> void:
	var npc := get_parent()
	if npc == null:
		return
	var key := str(npc.get("npc_id")) if str(npc.get("npc_id")) != "" else str(npc.get("display_name"))
	var lower := (key + " " + str(npc.get("display_name"))).to_lower()
	var h: int = absi(key.hash())
	var coat: Color = npc.get("coat_color") if npc.get("coat_color") != null else Color(0.3, 0.4, 0.6)
	var hat: Color = npc.get("hat_color") if npc.get("hat_color") != null else Color(0, 0, 0, 0)

	var hair_style: int = h % HAIR_STYLES.size()
	var hat_style: int = (h >> 2) % HAT_STYLES.size()
	var apron: bool = (h >> 3) % 3 == 0 or "cook" in lower
	var beard: bool = (h >> 5) % 3 == 0 or "old" in lower
	var glasses: bool = (h >> 7) % 3 == 0 or "archiv" in lower
	var skin: Color = SKINS[(h >> 9) % SKINS.size()]
	var hair: Color = HAIR_COLORS[(h >> 12) % HAIR_COLORS.size()]
	if "old" in lower:
		hair = HAIR_COLORS[3]
	if "cook" in lower:
		hat_style = 1

	for i in HAIR_STYLES.size():
		_show(HAIR_STYLES[i], i == hair_style)
	for i in HAT_STYLES.size():
		_show(HAT_STYLES[i], hat.a > 0.0 and i == hat_style)
	_show("Apron", apron)
	_show("Beard", beard)
	_show("Glasses", glasses)

	var tints := {
		"npc_coat": coat,
		"npc_hat": Color(hat.r, hat.g, hat.b, 1.0),
		"npc_skin": skin,
		"npc_hair": hair,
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
	_play("idle")
	if _anim:
		# Don't let every NPC breathe in step.
		_anim.seek(float(h % 100) / 50.0, true)


func _show(node_name: String, on: bool) -> void:
	var n := find_child(node_name, true, false) as Node3D
	if n:
		n.visible = on


func _play(anim_name: String) -> void:
	if _anim and _anim.has_animation(anim_name) and _anim.current_animation != anim_name:
		_anim.play(anim_name, 0.25)


func _on_dialogue(speaker: String, _lines: Array) -> void:
	var npc := get_parent()
	if npc and speaker == str(npc.get("display_name")):
		_talking = true
		_play("talk")


func _process(delta: float) -> void:
	if not _talking:
		if face_speaker and absf(angle_difference(rotation.y, _rest_yaw)) > 0.01:
			rotation.y = lerp_angle(rotation.y, _rest_yaw, 4.0 * delta)
		return
	var events := get_node_or_null("/root/Events")
	if events == null or not events.get("ui_open"):
		_talking = false
		_play("idle")
		return
	if face_speaker:
		var p := _nearest_player()
		if p:
			var to := p.global_position - global_position
			if Vector2(to.x, to.z).length() > 0.2:
				var want := atan2(-to.x, -to.z)
				global_rotation.y = lerp_angle(global_rotation.y, want, 6.0 * delta)


func _nearest_player() -> Node3D:
	var best: Node3D = null
	var best_d := 6.0
	for p in get_tree().get_nodes_in_group("player"):
		var d := (p as Node3D).global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = p
	return best
