extends StaticBody3D
## The treatment table (design 1.5). Carry a patient here and press E: it lies
## down and a short mini-game opens for you (treatment_ui.gd): wrap the
## bandage, pull thorns or give medicine. How well it goes sets a recovery
## bonus of 0 to +25% (creature.apply_treatment). You can't fail.
##
## When: at intake (a patient that has never been treated) and once more
## mid-recovery (creature.treatment_due() says which). The sick bay has one;
## until it is built a simple table stands in the head room near Wren
## (`fallback = true`, hidden once the sick bay exists).
##
## Co-op: the host decides. It picks the game, remembers who is treating
## (`user_peer`) and who helps (`helper_peer`: a second player who presses E
## here holds the creature still, which makes the game easier). Net section
## "treatment" (net_list / net_apply) sends that to everyone; each machine
## opens the UI only when it is its own player's turn. The result goes back
## with Net.request_treatment_result -> finish_for().
##
## Push 1 part B: the one treating and a helper lean over the patient on every
## machine (pose "tend", meta set from the synced user_peer / helper_peer);
## the treating player gets the close shot (CareCloseup via treatment_ui.gd).

const TreatmentUI := preload("res://scripts/care/treatment_ui.gd")
const FieldAidScript := preload("res://scripts/care/field_aid.gd")
const GAMES := ["bandage", "thorns", "medicine", "wash"]
## Give up waiting for a result after this long (a player who left, say).
const TIMEOUT := 60.0
## A helper must stay this close to the table.
const HELP_RANGE := 3.2

## True for the stand-in table near the archivist (no sick bay yet).
@export var fallback: bool = false
## Where the patient lies, local to this node.
@export var top: Vector3 = Vector3(0, 0.92, 0)

var user_peer: int = 0
var helper_peer: int = 0
var session: int = 0
var game: String = ""
var kind: String = ""
var species: String = ""
## The patient's injury case (InjuryDB id, "" for old patients without one).
var injury: String = ""
## How calm the patient is (0..1): calmer is easier.
var calm: float = 0.5
## The herb from Ada's medicine chest used this session ("" = none; ForageDB).
var medicine: String = ""
## Herbs we already told this machine's crew they could gather (one hint each).
static var _herb_hinted: Dictionary = {}
var patient: Node3D = null

var _started: float = 0.0  # seconds the current session has run (game time: stops while paused)
var _ui: CanvasLayer = null
var _opened_session: int = -1
var _helper_label: Label3D
var _active: bool = true
## When the last session ended (msec). The E that ended a hold game, or a
## quick second press, must not fire "doesn't need treatment" on top of the
## "patched up" toast (round 8 B7).
var _finished_msec: int = -100000
const SETTLE_MSEC := 1800


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("treatment_table")
	_build()
	if fallback:
		var progress := get_node_or_null("/root/Progress")
		if progress:
			progress.changed.connect(_update_fallback)
		_update_fallback.call_deferred()


## The stand-in table steps aside once the sick bay is built.
func _update_fallback() -> void:
	var progress := get_node_or_null("/root/Progress")
	_active = progress == null or not progress.is_built("sick_bay")
	visible = _active
	collision_layer = 1 if _active else 0
	if _active:
		add_to_group("interactable")
	else:
		remove_from_group("interactable")


func is_busy() -> bool:
	return user_peer != 0


## How easy the game is right now (0..1): a calm patient, and a helper.
func ease_now() -> float:
	return clampf(calm * 0.6 + (0.4 if helper_peer != 0 else 0.0), 0.0, 1.0)


func usable_while_carrying() -> bool:
	return true


func can_interact(player: Node3D) -> bool:
	if not _active:
		return false
	if is_busy():
		return player.get_multiplayer_authority() != user_peer
	var held := Held.of(player) as Node3D
	return held != null and held.has_method("treatment_due")


func get_prompt() -> String:
	var net := get_node_or_null("/root/Net")
	var me: Node3D = net.local_player() if net else null
	if is_busy():
		if me and me.get_multiplayer_authority() == helper_peer:
			return "E: Let go (you're holding the patient still)"
		return "E: Hold the %s still (makes it easier)" % _short(species)
	var held := Held.of(me) as Node3D if me else null
	if held and held.has_method("treatment_due"):
		var due: String = held.treatment_due()
		if due == "intake":
			return "E: Lay the %s on the table (treatment)" % held.species_short_name()
		if due == "mid":
			return "E: Lay the %s on the table (check-up)" % held.species_short_name()
		return "The %s doesn't need treatment right now" % held.species_short_name()
	return ""


## Host: E pressed here by `player`.
func interact(player: Node3D) -> void:
	if is_busy():
		_toggle_helper(player)
		return
	var c := Held.of(player) as Node3D
	if c == null or not c.has_method("treatment_due"):
		return
	var due: String = c.treatment_due()
	if due == "":
		if Time.get_ticks_msec() - _finished_msec < SETTLE_MSEC:
			return
		Events.notify("The %s doesn't need treatment right now. Check-ups are due once it's a third of the way better." % c.species_short_name())
		return
	start(player, c, due)


## Host: lay `c` on the table and open the mini-game for `player`.
func start(player: Node3D, c: Node3D, due: String) -> void:
	# Out of the hands and onto the table.
	if player.get("carried") == c:
		player.set("carried", null)
		player.set("_drop_plan", {})
		if player.has_signal("put_down"):
			player.emit_signal("put_down", c)
	var ship := get_tree().get_first_node_in_group("ship") as Node3D
	var parent: Node = ship if ship else get_parent()
	c.on_dropped(parent, global_transform * top, global_rotation.y + PI / 2.0)
	c.set("in_treatment", true)
	patient = c
	species = str(c.get("species_id"))
	kind = due
	# The injury case picks the game (InjuryDB: intake and check-up games).
	injury = str(c.get("injury")) if c.get("injury") != null else ""
	game = InjuryDB.table_game(injury, due, species)
	calm = _calm_of(c)
	user_peer = player.get_multiplayer_authority()
	_use_medicine(c)
	helper_peer = 0
	session += 1
	_started = 0.0
	InteractFX.press(self)
	var net := get_node_or_null("/root/Net")
	if net:
		net.push_now()


## Host: a herb from Ada's chest that helps this injury calms the patient (an
## easier game) and adds a little to the bonus. Without one, a one-time hint
## says where to find it.
func _use_medicine(c: Node3D) -> void:
	medicine = ""
	var progress := get_node_or_null("/root/Progress")
	if progress == null or injury == "":
		return
	medicine = progress.use_medicine_for(injury)
	var herb := ForageDB.medicine_for(injury)
	if medicine != "":
		calm = clampf(calm + ForageDB.MEDICINE_CALM, 0.0, 1.0)
		Events.notify("From Ada's medicine chest: %s. The %s settles down." % [ForageDB.MEDICINES[medicine].use, _short(species)])
	elif herb != "" and not _herb_hinted.has("%s/%d" % [herb, user_peer]):
		_herb_hinted["%s/%d" % [herb, user_peer]] = true
		Events.notify("Ada: \"Some %s would help with this. It grows wild on the islands.\"" % ForageDB.MEDICINES[herb].name)


## Calm patients are easier: well cared for, or not wriggling.
func _calm_of(c: Node3D) -> float:
	# Its nature too: a curious or sleepy one lies still, a grumpy one fidgets.
	var nature_ease := CreatureNatures.ease(str(c.get("nature")))
	if int(c.get("state")) == 1:
		var total := maxi(1, SpeciesDB.need_ids(str(c.get("species_id"))).size())
		return clampf(0.3 + 0.7 * float(c.call("needs_met").size() if c.get("enclosure") else int(c.get_meta("needs_met_at_pickup", 0))) / float(total) + nature_ease, 0.0, 1.0)
	# Fresh from the field: a gentle first aid calms it, a clumsy one less.
	var aid := 0.0
	if bool(c.get("aided")):
		aid = InjuryDB.TABLE_CALM_FROM_AID * (float(c.get("aid_score")) - 0.5) * 2.0
	return clampf(0.6 - float(c.get("wriggle")) + aid + nature_ease, 0.1, 0.85)


func _toggle_helper(player: Node3D) -> void:
	var peer := player.get_multiplayer_authority()
	if peer == user_peer:
		return
	if helper_peer == peer:
		helper_peer = 0
		Events.notify("You let go of the %s." % _short(species))
	elif helper_peer != 0:
		Events.notify("Someone is already holding the %s still." % _short(species))
		return
	else:
		helper_peer = peer
		Events.notify("You hold the %s gently still. That makes it much easier!" % _short(species))
		InteractFX.float_text(self, "Steady...", 1.3)
	var net := get_node_or_null("/root/Net")
	if net:
		net.push_now()


## Host: the treating player's result arrived (or a stand-in after a timeout).
func finish_for(peer: int, score: float) -> void:
	if not is_busy() or peer != user_peer:
		return
	score = clampf(score, 0.0, 1.0)
	var c := patient
	var by: Node3D = null
	var net := get_node_or_null("/root/Net")
	if net:
		by = net.player_for_peer(user_peer)
	var ach := get_node_or_null("/root/Achievements")
	if ach and c != null and is_instance_valid(c):
		ach.on_treatment(user_peer, helper_peer, game, score)
	user_peer = 0
	helper_peer = 0
	patient = null
	_finished_msec = Time.get_ticks_msec()
	if c == null or not is_instance_valid(c):
		medicine = ""
		return
	c.set("in_treatment", false)
	c.call("apply_treatment", score)
	if medicine != "":
		c.set("treat_bonus", minf(0.25 + ForageDB.MEDICINE_BONUS, float(c.get("treat_bonus")) + ForageDB.MEDICINE_BONUS))
	medicine = ""
	var bonus := int(round(float(c.get("treat_bonus")) * 100.0))
	var verdict := "Perfect work!" if score >= 0.85 else ("Nicely done." if score >= 0.5 else "A bit wobbly, but it's done.")
	# Round 6 video review: no floating numbers; one plain line instead.
	Events.notify("%s The %s is patched up and will mend faster tonight." % [verdict, c.call("species_short_name")] if bonus > 0 else "%s The %s is patched up." % [verdict, c.call("species_short_name")])
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_creature_call"):
		audio.play_creature_call(str(c.get("species_id")), c.global_position)
	# Straight back into the hands of whoever treated it, if they're free.
	if by and by.get("carried") == null and by.global_position.distance_to(global_position) < 4.0:
		by.call("pick_up", c)
	if net:
		net.push_now()


func _process(delta: float) -> void:
	_update_ui()
	if _helper_label:
		_helper_label.visible = is_busy() and helper_peer != 0
	if is_busy():
		_pose_players()
	if not multiplayer.is_server() or not is_busy():
		return
	var net := get_node_or_null("/root/Net")
	# The helper walked off.
	if helper_peer != 0 and net:
		var h: Node3D = net.player_for_peer(helper_peer)
		if h == null or h.global_position.distance_to(global_position) > HELP_RANGE:
			helper_peer = 0
	# The treating player left, or never answered: Ada finishes up.
	_started += delta
	var gone: bool = net != null and net.player_for_peer(user_peer) == null
	if gone or _started > TIMEOUT:
		finish_for(user_peer, 0.4)


## Every machine: open the mini-game when it's our own player's turn.
func _update_ui() -> void:
	var net := get_node_or_null("/root/Net")
	var mine: bool = is_busy() and net != null and net.local_peer_id() == user_peer
	if mine and _opened_session != session and _ui == null:
		_opened_session = session
		_ui = TreatmentUI.new()
		_ui.name = "TreatmentUI"
		_ui.table = self
		_ui.game = game
		_ui.creature_name = _short(species)
		_ui.title_override = InjuryDB.table_title(injury, kind)
		_ui.bit_word = "bit of line" if injury == "tangled" else "thorn"
		_ui.finished.connect(_on_ui_finished)
		get_tree().current_scene.add_child(_ui)
	elif not mine and _ui != null and is_instance_valid(_ui):
		_ui.close()
		_ui = null


func _on_ui_finished(score: float) -> void:
	_ui = null
	if multiplayer.is_server():
		var net := get_node_or_null("/root/Net")
		finish_for(net.local_peer_id() if net else 1, score)
	else:
		get_node("/root/Net").request_treatment_result(self, score)


## Every machine, looks only: the one treating and a helper lean over it.
func _pose_players() -> void:
	var net := get_node_or_null("/root/Net")
	if net == null:
		return
	var at := global_transform * top
	for peer in [user_peer, helper_peer]:
		if peer == 0:
			continue
		var p: Node3D = net.player_for_peer(peer)
		if p:
			FieldAidScript.set_pose(p, "tend", at)


## The patient on the table (host: the one it holds; clients: the creature
## lying here in treatment). Null if none.
func patient_node() -> Node3D:
	if patient != null and is_instance_valid(patient):
		return patient
	var at := global_transform * top
	var best: Node3D = null
	var best_d := 1.5
	for c in get_tree().get_nodes_in_group("creature"):
		var c3 := c as Node3D
		if c3 == null or not bool(c3.get("in_treatment")):
			continue
		var d := c3.global_position.distance_to(at)
		if d < best_d:
			best = c3
			best_d = d
	return best


## The open mini-game on this machine (null if none). For tests.
func open_ui() -> CanvasLayer:
	return _ui if _ui != null and is_instance_valid(_ui) else null


func _short(id: String) -> String:
	if id == "":
		return "patient"
	return str(SpeciesDB.get_species(id).get("name", id)).split(" ")[-1].to_lower()


# --- Co-op -------------------------------------------------------------------------

## Host: table path -> [user peer, session, game, kind, species, helper, calm, injury].
static func net_list(net: Node) -> Dictionary:
	var out: Dictionary = {}
	var world: Node = net.get("_world")
	if world == null:
		return out
	for t in net.get_tree().get_nodes_in_group("treatment_table"):
		out[str(world.get_path_to(t))] = [t.user_peer, t.session, t.game, t.kind, t.species, t.helper_peer, snappedf(t.calm, 0.01), t.injury, t.medicine]
	return out


## Client: copy the host's table states.
static func net_apply(net: Node, d: Dictionary) -> void:
	var world: Node = net.get("_world")
	if world == null:
		return
	for path in d:
		var t := world.get_node_or_null(NodePath(str(path)))
		if t == null or not t.is_in_group("treatment_table"):
			continue
		var rec: Array = d[path]
		t.user_peer = int(rec[0])
		t.session = int(rec[1])
		t.game = str(rec[2])
		t.kind = str(rec[3])
		t.species = str(rec[4])
		t.helper_peer = int(rec[5])
		t.calm = float(rec[6])
		t.injury = str(rec[7]) if rec.size() > 7 else ""
		t.medicine = str(rec[8]) if rec.size() > 8 else ""


# --- Look (placeholder) --------------------------------------------------------------

func _build() -> void:
	var cushion := StandardMaterial3D.new()
	cushion.albedo_color = Color(0.55, 0.75, 0.7)
	cushion.roughness = 0.9
	if fallback:
		# A simple folding table with a towel on it.
		var wood := StandardMaterial3D.new()
		wood.albedo_color = Color(0.6, 0.42, 0.25)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.0, 0.85, 1.6)
		shape.shape = box
		shape.position = Vector3(0, 0.425, 0)
		add_child(shape)
		_mesh(_box(Vector3(1.0, 0.08, 1.6)), Vector3(0, 0.81, 0), wood)
		for x in [-0.42, 0.42]:
			for z in [-0.72, 0.72]:
				_mesh(_box(Vector3(0.07, 0.8, 0.07)), Vector3(x, 0.4, z), wood)
		top = Vector3(0, 0.9, 0)
	# Art: assets/care/treatment_table.glb / towel.glb replace the placeholders.
	var art_kit = load("res://scripts/art/care_art.gd")
	var table_art: Node3D = art_kit.model("treatment_table") if fallback else null
	if table_art:
		for c in get_children():
			if c is MeshInstance3D:
				c.free()
		table_art.name = "Visual"
		add_child(table_art)
	var towel_art: Node3D = art_kit.model("towel")
	if towel_art:
		towel_art.name = "Towel"
		towel_art.position = Vector3(0, top.y - 0.065, 0)
		add_child(towel_art)
	else:
		var pad := _mesh(_box(Vector3(0.8, 0.05, 1.1)), Vector3(0, top.y - 0.04, 0), cushion)
		pad.name = "Towel"
	var label := Label3D.new()
	label.text = "Treatment table"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 32
	label.outline_size = 8
	label.pixel_size = 0.004
	label.visibility_range_end = 9.0
	label.position = Vector3(0, top.y + 1.0, 0)
	add_child(label)
	_helper_label = Label3D.new()
	_helper_label.text = "Held steady"
	_helper_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_helper_label.font_size = 28
	_helper_label.outline_size = 8
	_helper_label.pixel_size = 0.004
	_helper_label.modulate = Color(0.6, 1.0, 0.7)
	_helper_label.position = Vector3(0, top.y + 0.75, 0)
	_helper_label.visible = false
	add_child(_helper_label)


func _mesh(mesh: Mesh, at: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	add_child(m)
	return m


func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b
