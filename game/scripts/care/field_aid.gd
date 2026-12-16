extends Node
## First aid in the field for one hurt creature (child "FieldAid" of every
## hurt Creature, added by creature.gd). The creature's injury case
## (InjuryDB, `creature.injury`) decides the game; see field_aid_ui.gd.
##
## When you would scoop up a hurt animal (it can be caught: brain.can_be_caught),
## E starts the first aid instead: the animal holds still (`creature.in_aid`,
## its brain pauses) and the mini-game opens for you. When it ends the animal
## is `aided`, goes straight into your basket (or crate), and wriggles more
## or less depending on how gently it went. You can't fail.
##
## It also shows the case on the animal without words (the cue): loops of
## line, a drooping wing, a limp, thorns, oil smears, shivering, or sunk in mud.
## Small meshes under the creature's `Animal` node, and offsets of that node
## while it is loose; the model itself is never changed.
##
## Co-op: the host decides, like the treatment table. `user_peer` is who is
## doing the first aid (one at a time), `helper_peer` a second player who
## pressed E to hold it still (easier). Both go out in the creature's record
## (net_state / net_apply). Each machine opens the UI only for its own
## player; the result comes back with Net.request_aid_result -> finish_for().
##
## Push 1 part B: whoever does it (and a helper holding it) kneels by the
## animal on every machine (meta `care_pose` on the player, read by
## character_anim.gd, from the synced user_peer / helper_peer); the close shot
## and the animal's reactions are local to the user's machine (CareCloseup).
## Its model's `Bandage` stays hidden until it was treated at the table.


## Metres the helper may be from the animal at the end and still get it in
## their hands (round 8, B2).
const PICKUP_RANGE := 12.0
## How far a hurt wing makes the body lean (radians; guess, was 0.16).
const DROOP_LEAN := 0.42

var creature: Node3D = null
var user_peer: int = 0
var helper_peer: int = 0
var session: int = 0
## How calm it was when the first aid began (0..1): calmer is easier.
var calm: float = 0.4

var _started: float = 0.0  # seconds the current session has run (game time: stops while paused)
var _ui: CanvasLayer = null
var _opened_session: int = -1
var _cue: Node3D = null
var _cue_for: String = ""
var _body_size: Vector3 = Vector3.ZERO
## 0..1: how much of the cue the first aid has undone so far (loops of line
## come off one by one). Set by the close shot on the helper's machine.
var _cue_progress: float = 0.0


func _ready() -> void:
	creature = get_parent() as Node3D


func is_busy() -> bool:
	return user_peer != 0


func case_id() -> String:
	return str(creature.get("injury")) if creature else ""


func game() -> String:
	return InjuryDB.field_game(case_id())


## How easy the game is right now (0..1): a calm animal, and a helper.
func ease_now() -> float:
	return clampf(calm * 0.6 + (InjuryDB.HELP_EASE if helper_peer != 0 else 0.0), 0.0, 1.0)


## True when E on the creature would start the first aid.
func needed() -> bool:
	if creature == null or case_id() == "" or bool(creature.get("aided")):
		return false
	return int(creature.get("state")) == 0 and creature.get("carrier") == null and creature.call("is_loose")


## The prompt for the first aid ("E: Free the puffin from the fishing line").
func prompt() -> String:
	var verb := str(InjuryDB.get_case(case_id()).get("verb", "Help the %s"))
	return "E: " + verb % creature.call("species_short_name")


## The prompt while someone is doing it (for other players).
func busy_prompt(player: Node3D) -> String:
	if player and player.get_multiplayer_authority() == helper_peer:
		return "E: Let go (you're holding the %s still)" % creature.call("species_short_name")
	return "E: Hold the %s still (makes it easier)" % creature.call("species_short_name")


## True if `player` may press E on the creature during the first aid (to help).
func can_help(player: Node3D) -> bool:
	return player.get_multiplayer_authority() != user_peer


# --- Host -----------------------------------------------------------------------------

## Host: `player` starts the first aid.
func start(player: Node3D) -> void:
	if is_busy():
		return
	calm = _calm_now()
	user_peer = player.get_multiplayer_authority()
	helper_peer = 0
	session += 1
	_started = 0.0
	creature.set("in_aid", true)
	# Turn to face the helper; it holds still for you.
	var to := player.global_position - creature.global_position
	to.y = 0.0
	if to.length() > 0.05:
		creature.global_rotation.y = atan2(-to.x, -to.z)
	InteractFX.press(creature)
	_push()


## How calm it is right now: calm after eating or asleep is easiest.
func _calm_now() -> float:
	var brain: Node = creature.get_node_or_null("Brain")
	if brain == null:
		return 0.4
	if float(brain.get("calm_timer")) > 0.0:
		return 0.7
	match brain.call("state_name"):
		"EAT", "REST":
			return 0.7
		"TIRED", "CORNERED", "HIDE":
			return 0.2
	return clampf(0.55 - float(brain.get("alert")) * 0.4, 0.2, 0.55)


## Host: E from another player during the first aid: hold it still, or let go.
func toggle_helper(player: Node3D) -> void:
	var peer := player.get_multiplayer_authority()
	if peer == user_peer or not is_busy():
		return
	var short := str(creature.call("species_short_name"))
	if helper_peer == peer:
		helper_peer = 0
		Events.notify("You let go of the %s." % short)
	else:
		helper_peer = peer
		Events.notify("You hold the %s gently still. That makes it much easier!" % short)
	_push()


## Host: the result from the player doing the first aid (or a stand-in).
func finish_for(peer: int, score: float) -> void:
	if not is_busy() or peer != user_peer:
		return
	score = clampf(score, 0.0, 1.0)
	var by: Node3D = null
	var net := get_node_or_null("/root/Net")
	if net:
		by = net.player_for_peer(user_peer)
	user_peer = 0
	helper_peer = 0
	creature.set("in_aid", false)
	creature.set("aid_score", score)
	creature.set("aided", true)
	var short := str(creature.call("species_short_name"))
	# Into the hands (basket, crate) of whoever helped it, if they're free.
	# Round 8 (B2): the range was 4 m and the toast came first, so a player
	# who had drifted (close-up, kneeling) got "into the basket" and nothing.
	var took := false
	if by and by.get("carried") == null and by.has_method("pick_up") \
			and by.global_position.distance_to(creature.global_position) < PICKUP_RANGE:
		by.call("pick_up", creature)
		took = creature.get("carrier") == by
	var text := str(InjuryDB.get_case(case_id()).get("done", "The %s is ready to go.")) % short
	if took:
		if creature.call("size") == "small":
			var w := InjuryDB.wriggle_after(score)
			var progress := get_node_or_null("/root/Progress")
			if progress and progress.is_built("carry_crate"):
				w *= 0.5
			creature.set("wriggle", w)
	else:
		# Not in the basket: say what is true. It stays put and calm until
		# someone picks it up (brain.awaiting_pickup).
		text = text.split(" Into the basket")[0].split(" and settles in the basket")[0]
		text += " Pick it up gently."
		var brain: Node = creature.get_node_or_null("Brain")
		if brain:
			brain.call("settle", 25.0)
	if score < 0.5:
		text += " It's a bit shaken."
	Events.notify(text)
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_creature_call"):
		audio.play_creature_call(str(creature.get("species_id")), creature.global_position)
	_push()


func _push() -> void:
	var net := get_node_or_null("/root/Net")
	if net:
		net.push_now()


func _process(delta: float) -> void:
	_update_cue()
	_update_bandage()
	_update_ui()
	if is_busy():
		_pose_players()
	if not multiplayer.is_server() or not is_busy():
		return
	var net := get_node_or_null("/root/Net")
	if helper_peer != 0 and net:
		var h: Node3D = net.player_for_peer(helper_peer)
		if h == null or h.global_position.distance_to(creature.global_position) > InjuryDB.HELP_RANGE:
			helper_peer = 0
	# The player left, or never answered: it's done somehow, a bit roughly.
	_started += delta
	var gone: bool = net != null and net.player_for_peer(user_peer) == null
	if gone or _started > InjuryDB.FIELD_TIMEOUT:
		# Its message goes to that player only (not to the whole crew).
		var peer := user_peer
		if net and not gone:
			net.run_for_peer(peer, func() -> void: finish_for(peer, 0.4))
		else:
			finish_for(peer, 0.4)


## Every machine, looks only: the helpers kneel by the animal (see character_anim.gd).
func _pose_players() -> void:
	var net := get_node_or_null("/root/Net")
	if net == null:
		return
	for peer in [user_peer, helper_peer]:
		if peer == 0:
			continue
		var p: Node3D = net.player_for_peer(peer)
		if p:
			set_pose(p, "kneel", creature.global_position)
			if game() == "lever":
				p.get_meta("care_pose")["lever"] = true


## Asks `player`'s character to take a pose (kneel / tend) facing `at` for a
## moment; call it every frame to keep it (character_anim.gd reads the meta;
## it lapses POSE_FRAMES frames after the last call).
static func set_pose(player: Node3D, pose_name: String, at: Vector3) -> void:
	player.set_meta("care_pose", {"pose": pose_name, "at": at, "frame": Engine.get_process_frames()})


## Frames a care pose lasts without being set again.
const POSE_FRAMES := 3


## Every machine, looks only: the bandage (on the model) only shows once it
## was treated at the table (or is in care); the table's bandage game grows it
## on meanwhile (meta "bandage_grow", set by CareCloseup).
func _update_bandage() -> void:
	if creature.has_meta("bandage_grow") or bool(creature.get("wild_healthy")):
		return
	if int(creature.get("state")) != 0 or int(creature.get("treatments")) > 0:
		return
	var body := creature.get("body_visual") as Node3D
	var bandage := body.find_child("Bandage", true, false) as Node3D if body else null
	if bandage:
		bandage.visible = false


## The close shot: how much of the cue is undone (0..1).
func set_cue_progress(p: float) -> void:
	_cue_progress = clampf(p, 0.0, 1.0)
	if _cue == null or _cue_for != "loops":
		return
	# Three loops of line, then the trailing end and the float.
	var loops: Array[Node] = []
	for c in _cue.get_children():
		if (c as MeshInstance3D) and (c as MeshInstance3D).mesh is TorusMesh:
			loops.append(c)
	for i in loops.size():
		(loops[i] as Node3D).visible = _cue_progress < float(i + 1) / float(loops.size() + 1)


## Every machine: open the mini-game when it's our own player's turn.
func _update_ui() -> void:
	var net := get_node_or_null("/root/Net")
	var mine: bool = is_busy() and net != null and net.local_peer_id() == user_peer
	if mine and _opened_session != session and _ui == null:
		_opened_session = session
		_ui = load("res://scripts/care/field_aid_ui.gd").new()
		_ui.name = "FieldAidUI"
		_ui.table = self
		_ui.game = game()
		_ui.case_id = case_id()
		_ui.creature_name = str(creature.call("species_short_name"))
		_ui.finished.connect(_on_ui_finished)
		var host_node: Node = get_tree().current_scene if get_tree().current_scene else get_tree().root
		host_node.add_child(_ui)
	elif not mine and _ui != null and is_instance_valid(_ui):
		_ui.close()
		_ui = null


func _on_ui_finished(score: float) -> void:
	_ui = null
	if multiplayer.is_server():
		var net := get_node_or_null("/root/Net")
		finish_for(net.local_peer_id() if net else 1, score)
	else:
		get_node("/root/Net").request_aid_result(creature, score)


## The open mini-game on this machine (null if none). For tests.
func open_ui() -> CanvasLayer:
	return _ui if _ui != null and is_instance_valid(_ui) else null


# --- Co-op ------------------------------------------------------------------------------

## Host: who is doing it, the session, the helper and how calm it was.
func net_state() -> Array:
	return [user_peer, session, helper_peer, snappedf(calm, 0.01)]


## Client: copy the host's state.
func net_apply(a: Array) -> void:
	if a.size() < 4:
		return
	user_peer = int(a[0])
	session = int(a[1])
	helper_peer = int(a[2])
	calm = float(a[3])


# --- The cue: the case, shown on the animal ------------------------------------------------

func _update_cue() -> void:
	var id := case_id()
	var want := id != "" and InjuryDB.cue_visible(id, bool(creature.get("aided")), int(creature.get("treatments")))
	var kind := str(InjuryDB.get_case(id).get("cue", "")) if want else ""
	if kind == _cue_for:
		return
	_cue_for = kind
	if _cue:
		# Out of the way now (so a new cue can take the name), freed later.
		if _cue.get_parent():
			_cue.get_parent().remove_child(_cue)
		_cue.queue_free()
		_cue = null
	var body := creature.get("body_visual") as Node3D
	if kind == "" or body == null:
		return
	_cue = Node3D.new()
	_cue.name = "InjuryCue"
	body.add_child(_cue)
	_build_cue(kind, _measure(body))


## The model's size (local to the Animal node), from its meshes.
func _measure(body: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var inv := body.global_transform.affine_inverse()
	for n in body.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.is_ancestor_of(_cue) or _cue.is_ancestor_of(mi):
			continue
		var b := (inv * mi.global_transform) * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first or box.size.length() < 0.05:
		box = AABB(Vector3(-0.15, 0.0, -0.2), Vector3(0.3, 0.35, 0.4))
	_body_size = box.size
	return box


func _mat(col: Color, rough: float = 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m


func _add(mesh: Mesh, at: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	m.rotation = rot
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cue.add_child(m)
	return m


func _build_cue(kind: String, box: AABB) -> void:
	var mid := box.get_center()
	var half := box.size * 0.5
	var r := maxf(half.x, half.z)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(creature.get("species_id")) + kind)
	match kind:
		"loops":
			# A few loops of pale fishing line around the body, a trailing end and a float.
			var line := _mat(Color(0.86, 0.93, 0.98), 0.3)
			for i in 3:
				var t := TorusMesh.new()
				var rad := r * (0.88 + 0.06 * i)
				t.inner_radius = rad
				t.outer_radius = rad + 0.014
				t.rings = 24
				t.ring_segments = 4
				_add(t, mid + Vector3(0, (float(i) - 1.0) * half.y * 0.35, 0),
					Vector3(rng.randf_range(-0.45, 0.45), 0, rng.randf_range(-0.45, 0.45)), line)
			var trail := CylinderMesh.new()
			trail.top_radius = 0.007
			trail.bottom_radius = 0.007
			trail.height = r * 2.2
			_add(trail, Vector3(mid.x + r * 1.6, box.position.y + 0.02, mid.z), Vector3(0, 0, PI / 2.0), line)
			var bob := SphereMesh.new()
			bob.radius = 0.035
			bob.height = 0.07
			_add(bob, Vector3(mid.x + r * 2.7, box.position.y + 0.035, mid.z), Vector3.ZERO, _mat(Color(0.9, 0.25, 0.2)))
		"smear":
			# Wet, dark oil on the chest and flanks (it shows on light feathers or fur).
			var oil := _mat(Color(0.07, 0.055, 0.05), 0.3)
			for i in 5:
				var s := SphereMesh.new()
				s.radius = r * rng.randf_range(0.32, 0.45)
				s.height = s.radius * 0.7
				var ang := rng.randf_range(-2.2, 2.2)  # around the front (-Z)
				var dir := Vector3(sin(ang), 0.0, -cos(ang))
				var y := rng.randf_range(0.15, 0.6) * box.size.y
				var m := _add(s, Vector3(mid.x + dir.x * half.x * 0.85, box.position.y + y, mid.z + dir.z * half.z * 0.85), Vector3.ZERO, oil)
				m.basis = Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.RIGHT, PI / 2.0)
		"thorns":
			var thorn := _mat(Color(0.55, 0.38, 0.18))
			for i in 8:
				var cone := CylinderMesh.new()
				cone.top_radius = 0.0
				cone.bottom_radius = 0.022
				cone.height = 0.13
				cone.radial_segments = 5
				var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.1, 1.0), rng.randf_range(-1, 1)).normalized()
				var at := mid + Vector3(dir.x * half.x, dir.y * half.y, dir.z * half.z) * 0.95
				var m := _add(cone, at, Vector3.ZERO, thorn)
				# The cylinder points along +Y; turn it to stick out along `dir`.
				m.basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT) * Basis(Vector3.RIGHT, -PI / 2.0)
		"mud":
			# Sunk in a puddle of wet mud.
			var mud := _mat(Color(0.24, 0.16, 0.08), 0.35)
			var sink := _body_size.y * 0.3
			var disc := CylinderMesh.new()
			disc.top_radius = r * 1.3
			disc.bottom_radius = r * 1.45
			disc.height = 0.06
			# Animal-local y 0 is the ground (the creature stands at its origin).
			_add(disc, Vector3(mid.x, sink + 0.03, mid.z), Vector3.ZERO, mud)
			for i in 5:
				var lump := SphereMesh.new()
				lump.radius = r * rng.randf_range(0.18, 0.28)
				lump.height = lump.radius * 0.8
				var ang := rng.randf() * TAU
				_add(lump, Vector3(mid.x + cos(ang) * r * 1.05, sink + 0.05, mid.z + sin(ang) * r * 1.05), Vector3.ZERO, mud)
		# droop, limp and shiver are poses only (see pose()).


## Looks only, every machine: the injury in how it holds itself while loose
## (called by creature.gd after it set the loose pose this frame).
func pose(body: Node3D, t: float) -> void:
	var id := case_id()
	if id == "" or not InjuryDB.cue_visible(id, bool(creature.get("aided")), int(creature.get("treatments"))):
		return
	var brain: Node = creature.get_node_or_null("Brain")
	var walking: bool = brain != null and str(brain.get("anim_name")) == "walk"
	match str(InjuryDB.get_case(id).get("cue", "")):
		"droop":
			# Leans to the hurt side, a wing held low. Round 8 (B1): a deeper
			# lean, a sagging body and a slow tremble, so it reads from 15 m.
			body.rotation.z += DROOP_LEAN + sin(t * 1.3) * 0.03
			body.position.y -= _body_size.y * 0.06
		"limp":
			# Bobs down on the bad leg with every step; favours it standing.
			body.rotation.z += 0.08 + (absf(sin(t * 7.0)) * 0.16 if walking else 0.0)
			body.position.y -= absf(sin(t * 7.0)) * 0.04 if walking else 0.0
		"shiver":
			body.rotation.z += sin(t * 47.0) * 0.045
			body.position.x = sin(t * 61.0) * 0.012
		"mud":
			# Sunk in, about a third deep.
			body.position.y -= _body_size.y * 0.3
		"loops":
			# Tugs at the line now and then.
			body.rotation.x += sin(t * 3.1) * 0.06 * maxf(0.0, sin(t * 0.9))
