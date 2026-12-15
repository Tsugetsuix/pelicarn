extends Node3D
## Biscuit and the missing glove (content plan after round 7, feature 3,
## 2026-12-15). A small story for a quiet voyage, once per save.
##
## Some time into a voyage after the guided opening, Biscuit the ship's cat
## turns up mid-deck with Nell's work glove in his mouth ("stolen"). Get close
## and he trots off along one of three routes ("fleeing"), stopping to look
## back until someone follows; at the end he leaves the glove in its hiding
## place ("hidden"): a boot by the port rail, the hammock, or Wren's book
## basket in the head room. Pull it out with E (empty hands; it goes in your
## pocket, "pocketed") and give it back to Nell by talking to her ("done").
## Afterwards her spare glove hangs over the workbench board.
## No timer, marker, goal or penalty: it waits until someone bothers, also
## after docking.
##
## Co-op: the host decides everything (start, route = by the day, stage, who
## has the glove); Net section "glove" ({stage, spot, leg, t, holder}); the cat
## follows the story's pose on every machine (ambient_ship_pet.gd asks
## `cat_pose()`), otherwise it wanders as before (looks only, local). E on the
## hiding place and talking to Nell run on the host like every interaction.
## Saved under "glove" (SaveGame's group "saved_section"): only the stage and
## the spot; a story caught mid-chase loads with the glove already hidden.
##
## Child "GloveStory" of the ship (`attach`). Nodes for the art pass:
## Hide_<spot> (Prop, Glove), SpareGlove. Numbers are guesses.

const OWNER := "nell"
const OWNER_NAME := "Nell"
## Where Biscuit waits with the glove (ship-local, deck top y = 8).
const START := Vector3(2.6, 8, 4.0)
## The hiding places: the cat's route (ship-local, from START), where the
## glove is tucked, the prop it is tucked in ("" = an existing one), words.
const SPOTS := {
	"boot": {"route": [Vector3(-1.5, 8, 6.0), Vector3(-4.6, 8, 7.4), Vector3(-6.0, 8, 6.6)],
		"at": Vector3(-6.8, 8, 6.2), "prop": "boot", "words": "an old sea boot"},
	"hammock": {"route": [Vector3(0.2, 8, 1.6), Vector3(-3.0, 8, -0.2), Vector3(-4.3, 8, -1.6)],
		"at": Vector3(-5.0, 8.55, -2.4), "prop": "", "words": "the folded hammock"},
	"basket": {"route": [Vector3(1.5, 8, -2.0), Vector3(0.6, 8, -7.6), Vector3(-1.6, 8, -11.0)],
		"at": Vector3(-2.7, 8, -12.4), "prop": "basket", "words": "Wren's book basket"},
}
const ORDER := ["boot", "hammock", "basket"]
## Seconds of flying (by autopilot or by hand) before Biscuit strikes.
const VOYAGE_DELAY := 25.0
## A player this close (m) to the cat sends him trotting on.
const NOTICE := 2.6
## He trots on anyway after looking back this long (s).
const LOOK_BACK_MAX := 20.0
const TROT := 1.7
## Players this close (m) to the hiding place can pull the glove out.
const REACH := 2.2
const LEATHER := Color(0.55, 0.36, 0.2)

var ship: Node3D
var stage := "idle"
var spot := ""
var leg := 0
var t := 0.0
## Peer id of the player who has the glove in their pocket (0 = nobody).
var holder := 0
## Saved like the other sections ("saved_section" group).
var save_key := "glove"

var _fly := 0.0
var _wait := 0.0
var _hides: Dictionary = {}
var _spare: Node3D


static func attach(the_ship: Node3D) -> Node3D:
	var s: Node3D = load("res://scripts/ship/glove_story.gd").new()
	s.name = "GloveStory"
	s.ship = the_ship
	the_ship.add_child(s)
	return s


func _ready() -> void:
	add_to_group("glove_story")
	add_to_group("saved_section")
	if ship == null:
		ship = get_parent() as Node3D
	for id in ORDER:
		_build_hide(id)
	_build_spare()
	var net := get_node_or_null("/root/Net")
	if net and net.has_method("register_section"):
		var tree := get_tree()
		net.register_section("glove", func() -> Variant:
			var n := tree.get_first_node_in_group("glove_story")
			return n.net_get() if n else {},
			func(v: Variant) -> void:
				var n := tree.get_first_node_in_group("glove_story")
				if n and v is Dictionary:
					n.net_set(v))
	_refresh_looks()


# --- State --------------------------------------------------------------------

func reset() -> void:
	stage = "idle"
	spot = ""
	leg = 0
	t = 0.0
	holder = 0
	_fly = 0.0
	_refresh_looks()


func to_dict() -> Dictionary:
	return {"stage": stage, "spot": spot}


func from_dict(d: Dictionary) -> void:
	reset()
	stage = str(d.get("stage", "idle"))
	spot = str(d.get("spot", ""))
	if not SPOTS.has(spot) and stage != "idle" and stage != "done":
		stage = "idle"
	# Mid-chase or in someone's pocket when saved: the glove waits in its spot.
	if stage in ["stolen", "fleeing", "pocketed"]:
		stage = "hidden"
	if stage not in ["idle", "hidden", "done"]:
		stage = "idle"
	_refresh_looks()


func net_get() -> Dictionary:
	return {"stage": stage, "spot": spot, "leg": leg, "t": snappedf(t, 0.02), "holder": holder}


func net_set(v: Dictionary) -> void:
	stage = str(v.get("stage", "idle"))
	spot = str(v.get("spot", ""))
	leg = int(v.get("leg", 0))
	t = float(v.get("t", 0.0))
	holder = int(v.get("holder", 0))
	_refresh_looks()


func _push() -> void:
	var net := get_node_or_null("/root/Net")
	if net and net.has_method("is_online") and net.is_online() and multiplayer.is_server():
		net.push_now()


func _route() -> Array:
	var r: Array = [START]
	if SPOTS.has(spot):
		r.append_array(SPOTS[spot].route)
	return r


## Where the cat is in the story (ship-local {pos, yaw, clip, glove}), or {}
## when the story doesn't need him (he wanders as usual then).
func cat_pose() -> Dictionary:
	if stage == "stolen":
		var look := _nearest_player_local(START)
		var yaw := atan2(-(look - START).x, -(look - START).z) if look != Vector3.INF else PI
		return {"pos": START, "yaw": yaw, "clip": "idle", "glove": true}
	if stage != "fleeing":
		return {}
	var r := _route()
	var a: Vector3 = r[mini(leg, r.size() - 1)]
	var b: Vector3 = r[mini(leg + 1, r.size() - 1)]
	var pos := a.lerp(b, clampf(t, 0.0, 1.0))
	var dir := b - a
	var clip := "walk"
	if t >= 1.0:
		# Waiting at a corner: looks back at whoever is following.
		clip = "idle"
		var look := _nearest_player_local(pos)
		dir = (look - pos) if look != Vector3.INF else -dir
	return {"pos": pos, "yaw": atan2(-dir.x, -dir.z), "clip": clip, "glove": true}


func _nearest_player_local(from: Vector3) -> Vector3:
	var best := Vector3.INF
	var best_d := 12.0
	for p in get_tree().get_nodes_in_group("player"):
		var lp: Vector3 = ship.to_local((p as Node3D).global_position)
		var d := Vector2(lp.x - from.x, lp.z - from.z).length()
		if d < best_d and absf(lp.y - from.y) < 3.0:
			best_d = d
			best = lp
	return best


func _near_cat(r: float) -> bool:
	var pose := cat_pose()
	if pose.is_empty():
		return false
	var p: Vector3 = pose.pos
	var n := _nearest_player_local(p)
	return n != Vector3.INF and Vector2(n.x - p.x, n.z - p.z).length() < r


# --- Host story ---------------------------------------------------------------

func _process(delta: float) -> void:
	if ship == null or not multiplayer.is_server():
		return
	match stage:
		"idle":
			if _can_start():
				_fly += delta
				if _fly >= VOYAGE_DELAY:
					start()
		"stolen":
			if _near_cat(NOTICE):
				stage = "fleeing"
				leg = 0
				t = 0.0
				_meow()
				_push()
		"fleeing":
			var r := _route()
			if t < 1.0:
				var seg := maxf((r[leg + 1] as Vector3).distance_to(r[leg]), 0.1)
				t = minf(1.0, t + TROT * delta / seg)
				if t >= 1.0:
					_wait = 0.0
					if leg + 1 >= r.size() - 1:
						stage = "hidden"
						_refresh_looks()
						_push()
			else:
				_wait += delta
				if _near_cat(NOTICE * 1.6) or _wait >= LOOK_BACK_MAX:
					leg += 1
					t = 0.0
					_meow()
		"pocketed":
			var net := get_node_or_null("/root/Net")
			if net and holder != 1 and net.player_for_peer(holder) == null:
				# They left with it: it turns up back in its hiding place.
				stage = "hidden"
				holder = 0
				_refresh_looks()
				_push()


func _can_start() -> bool:
	if not (bool(ship.get("traveling")) or (ship.has_method("is_flying_free") and ship.is_flying_free())):
		return false
	if not get_tree().get_nodes_in_group("wren_guide").is_empty():
		return false
	var tut := get_node_or_null("/root/Tutorial")
	if tut and tut.has_method("guide_leading") and tut.guide_leading():
		return false
	for p in get_tree().get_nodes_in_group("player"):
		if ship.has_method("is_aboard") and ship.is_aboard(p):
			return true
	return false


## Host: Biscuit takes the glove now (tests call it directly).
func start(which := "") -> void:
	var clock := get_node_or_null("/root/GameClock")
	var day: int = clock.day if clock else 1
	spot = which if SPOTS.has(which) else ORDER[day % ORDER.size()]
	stage = "stolen"
	leg = 0
	t = 0.0
	holder = 0
	_refresh_looks()
	_push()


func _meow() -> void:
	var audio := get_node_or_null("/root/Audio")
	var pose := cat_pose()
	if audio and audio.has_method("play_sfx") and not pose.is_empty():
		audio.play_sfx("call_squeak", ship.to_global(pose.pos), -6.0)


func _peer_of(player: Node) -> int:
	return player.get_multiplayer_authority() if player else 0


## The hiding place: can `player` pull the glove out?
func can_take(player: Node3D) -> bool:
	return stage == "hidden" and player != null and player.get("carried") == null


## Host: `player` pulls the glove out of its hiding place.
func take(player: Node3D) -> void:
	if not can_take(player):
		return
	stage = "pocketed"
	holder = _peer_of(player)
	_refresh_looks()
	Events.notify("Nell's work glove, a bit chewed. Biscuit looks very pleased with himself.")
	_push()


## Host, from npc.gd: `player` talks to `npc`. True when that was handing the
## glove back (the talk is used up by it).
func try_return(npc: Node, player: Node3D) -> bool:
	if stage != "pocketed" or str(npc.get("npc_id")) != OWNER or _peer_of(player) != holder:
		return false
	stage = "done"
	holder = 0
	_refresh_looks()
	Events.say(OWNER_NAME, ["My glove! I've looked everywhere for that.", "Biscuit, was it? Of course it was. The other one is going up on the workbench where I can keep an eye on it. Thank you."])
	var ach := get_node_or_null("/root/Achievements")
	if ach and ach.has_method("award"):
		ach.award("paws_off", player)
	_push()
	return true


## The hint on who to give it to, for the pocket holder's prompt.
func holder_is(player: Node) -> bool:
	return stage == "pocketed" and _peer_of(player) == holder


# --- Looks --------------------------------------------------------------------

## A leather work glove (palm, four fingers, thumb, cuff), about 0.3 m long.
static func glove_mesh() -> Node3D:
	var root := Node3D.new()
	root.name = "Glove"
	var mat := ArtKit.material(LEATHER, "canvas")
	var cuff_mat := ArtKit.material(LEATHER.darkened(0.25), "canvas")
	var palm := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(0.11, 0.035, 0.12)
	palm.mesh = pb
	palm.material_override = mat
	root.add_child(palm)
	for i in 4:
		var f := MeshInstance3D.new()
		var c := CapsuleMesh.new()
		c.radius = 0.014
		c.height = 0.085 - absf(i - 1.5) * 0.008
		f.mesh = c
		f.material_override = mat
		f.rotation.x = PI / 2
		f.position = Vector3(-0.04 + i * 0.027, 0, -0.095)
		root.add_child(f)
	var th := MeshInstance3D.new()
	var tc := CapsuleMesh.new()
	tc.radius = 0.016
	tc.height = 0.07
	th.mesh = tc
	th.material_override = mat
	th.rotation = Vector3(PI / 2, 0, 0.9)
	th.position = Vector3(0.07, 0, -0.01)
	root.add_child(th)
	var cuff := MeshInstance3D.new()
	var cb := CylinderMesh.new()
	cb.top_radius = 0.065
	cb.bottom_radius = 0.075
	cb.height = 0.06
	cuff.mesh = cb
	cuff.material_override = cuff_mat
	cuff.rotation.x = PI / 2
	cuff.scale = Vector3(1, 1, 0.5)
	cuff.position = Vector3(0, 0, 0.085)
	root.add_child(cuff)
	return root


func _build_hide(id: String) -> void:
	var info: Dictionary = SPOTS[id]
	var h := StaticBody3D.new()
	h.name = "Hide_" + id
	h.set_script(load("res://scripts/ship/glove_spot.gd"))
	h.set("story", self)
	h.set("spot_id", id)
	h.position = info.at
	add_child(h)
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.35
	cs.shape = sh
	cs.position = Vector3(0, 0.3, 0)
	h.add_child(cs)
	h.collision_layer = 0  # only for E (focus uses the interactable group and its own checks)
	match str(info.prop):
		"boot":
			var boot := Node3D.new()
			boot.name = "Prop"
			var mat := ArtKit.material(Color(0.22, 0.2, 0.19), "canvas")
			var shaft := MeshInstance3D.new()
			var cy := CylinderMesh.new()
			cy.top_radius = 0.12
			cy.bottom_radius = 0.11
			cy.height = 0.42
			shaft.mesh = cy
			shaft.material_override = mat
			shaft.position = Vector3(0, 0.21, 0)
			boot.add_child(shaft)
			var foot := MeshInstance3D.new()
			var fb := BoxMesh.new()
			fb.size = Vector3(0.2, 0.12, 0.34)
			foot.mesh = fb
			foot.material_override = mat
			foot.position = Vector3(0, 0.06, -0.1)
			boot.add_child(foot)
			boot.rotation.y = 0.5
			h.add_child(boot)
		"basket":
			var basket := Node3D.new()
			basket.name = "Prop"
			var weave := MeshInstance3D.new()
			var bc := CylinderMesh.new()
			bc.top_radius = 0.3
			bc.bottom_radius = 0.24
			bc.height = 0.34
			weave.mesh = bc
			weave.material_override = ArtKit.material(Color(0.7, 0.55, 0.32), "wood")
			weave.position = Vector3(0, 0.17, 0)
			basket.add_child(weave)
			var cols := [Color(0.55, 0.2, 0.18), Color(0.2, 0.33, 0.45), Color(0.36, 0.42, 0.22), Color(0.6, 0.5, 0.3)]
			for i in 4:
				var book := MeshInstance3D.new()
				var bb := BoxMesh.new()
				bb.size = Vector3(0.05, 0.24, 0.17)
				book.mesh = bb
				book.material_override = ArtKit.material(cols[i], "matte")
				book.position = Vector3(-0.1 + i * 0.065, 0.36, 0)
				book.rotation.z = (i - 1.5) * 0.12
				basket.add_child(book)
			h.add_child(basket)
	var g := glove_mesh()
	# Tucked in: a finger end and the cuff stick out.
	match id:
		"boot":
			g.position = Vector3(0, 0.44, 0.02)
			g.rotation = Vector3(-1.2, 0.3, 0)
		"basket":
			g.position = Vector3(0.12, 0.38, 0.05)
			g.rotation = Vector3(-0.9, 0, 0.3)
		_:
			g.position = Vector3(0, 0.02, 0)
			g.rotation = Vector3(0.2, 0.8, 0.1)
	g.scale = Vector3.ONE * 1.3
	h.add_child(g)
	_hides[id] = g


func _build_spare() -> void:
	# Nell's other glove, hung over the top of the workbench board once the story is done.
	var bench := ship.get_node_or_null("Workbench") as Node3D if ship else null
	_spare = glove_mesh()
	_spare.name = "SpareGlove"
	_spare.scale = Vector3.ONE * 1.3
	add_child(_spare)
	var at := Vector3(-6.3, 9.78, 46.75)
	if bench:
		at = bench.position + Vector3(-0.3, 1.78, 0.25)
	_spare.position = at
	_spare.rotation = Vector3(-PI / 2, 0, 0.2)


func _refresh_looks() -> void:
	for id in _hides:
		(_hides[id] as Node3D).visible = stage == "hidden" and spot == id
	if _spare:
		_spare.visible = stage == "done"
