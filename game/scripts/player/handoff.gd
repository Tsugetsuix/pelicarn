extends Node3D
## Pass the patient (content plan after round 7, feature 4, 2026-12-15).
## Child "Handoff" of every player (chest height), in group "interactable", so
## E on a friend works like E on anything else:
##   - carrying an animal, E on an empty-handed friend: "Offer the puffin to X"
##     (the host notes an offer: from, to, when);
##   - empty-handed, E on the friend who offers it to you: "Take the puffin".
## No grabbing: only the one it is offered to can take it, only while the
## carrier still holds it (not at the table, not in first aid), within
## OFFER_RANGE. Walking apart (CANCEL_RANGE), picking something else up or
## OFFER_SECONDS passing cancels it. Solo players get the basket stand
## (scripts/ship/basket_stand.gd) instead.
##
## Co-op: the host decides (interact runs there, like every E); offers are the
## Net section "handoff" ({from peer: [to peer, seconds left]}), so the
## recipient's machine shows the Take prompt. The hand-over itself is the host
## moving the creature from one player to the other in one step; the creatures
## section then tells every machine the new carrier. A carrier who disconnects
## puts it down where they stood (Net._on_peer_disconnected), as before.

const OFFER_RANGE := 2.6
const CANCEL_RANGE := 4.5
const OFFER_SECONDS := 15.0
const CHEST := 1.2

## Host (and, from the Net section "handoff", every machine): from peer -> to peer.
static var offers: Dictionary = {}
## Host only: from peer -> msec when the offer lapses.
static var _until: Dictionary = {}
static var _registered := false

var owner_player: Node3D


func _ready() -> void:
	owner_player = get_parent() as Node3D
	position = Vector3(0, CHEST, 0)
	add_to_group("interactable")
	add_to_group("handoff")
	if not _registered:
		var net := get_node_or_null("/root/Net")
		if net and net.has_method("register_section"):
			_registered = true
			net.register_section("handoff", func() -> Variant: return offers.duplicate(true),
				func(v: Variant) -> void:
					if v is Dictionary:
						offers = (v as Dictionary).duplicate(true))


static func peer_of(p: Node) -> int:
	return p.get_multiplayer_authority() if p else 0


static func _animal(p: Node) -> Node3D:
	if p == null:
		return null
	var c: Variant = p.get("carried")
	if c is Node3D and is_instance_valid(c) and (c as Node).is_in_group("creature"):
		return c
	return null


func _name_of(p: Node) -> String:
	var net := get_node_or_null("/root/Net")
	if net and net.has_method("player_label"):
		return str(net.player_label(peer_of(p)))
	return "your friend"


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Is `from` offering its animal to `to` right now?
static func is_offered(from: Node, to: Node) -> bool:
	return offers.has(peer_of(from)) and int(offers[peer_of(from)]) == peer_of(to) and _animal(from) != null


func get_prompt() -> String:
	var net := get_node_or_null("/root/Net")
	var me: Node = net.local_player() if net and net.has_method("local_player") else null
	var a := _animal(owner_player)
	if me and a and is_offered(owner_player, me):
		return "E: Take the %s" % a.species_short_name()
	var mine := _animal(me)
	if mine:
		if is_offered(me, owner_player):
			return "Offered the %s to %s" % [mine.species_short_name(), _name_of(owner_player)]
		return "E: Offer the %s to %s" % [mine.species_short_name(), _name_of(owner_player)]
	return ""


## Only for people, and only when there is something to hand over between them.
func can_interact(player: Node3D) -> bool:
	if player == null or player == owner_player or not is_instance_valid(owner_player):
		return false
	if _flat(player.global_position, owner_player.global_position) > OFFER_RANGE:
		return false
	var theirs := _animal(owner_player)
	var mine := _animal(player)
	if theirs and player.get("carried") == null:
		return is_offered(owner_player, player)
	if mine and owner_player.get("carried") == null:
		return _free_to_pass(mine, player)
	return false


func usable_while_carrying() -> bool:
	return true


## Not in the middle of first aid or treatment, and really in their hands.
func _free_to_pass(c: Node3D, by: Node3D) -> bool:
	if c.get("carrier") != by:
		return false
	if bool(c.get("in_aid")) or bool(c.get("in_treatment")):
		return false
	return true


func interact(player: Node3D) -> void:
	if not multiplayer.is_server() or not can_interact(player):
		return
	var net := get_node_or_null("/root/Net")
	var theirs := _animal(owner_player)
	if theirs:
		_take(player, owner_player, theirs)
	else:
		var mine := _animal(player)
		offers[peer_of(player)] = peer_of(owner_player)
		_until[peer_of(player)] = Time.get_ticks_msec() + int(OFFER_SECONDS * 1000.0)
		Events.notify("You hold the %s out to %s." % [mine.species_short_name(), _name_of(owner_player)])
		var text := "%s holds out the %s to you. Press {interact} on them to take it." % [_name_of(player), mine.species_short_name()]
		if net and net.has_method("run_for_peer") and peer_of(owner_player) != peer_of(player):
			net.run_for_peer(peer_of(owner_player), func() -> void: Events.notify(HudStyle.keys_plain(text)))
	if net and net.has_method("push_now"):
		net.push_now()


## Host: hand `c` from `from` to `to` in one step.
func _take(to: Node3D, from: Node3D, c: Node3D) -> void:
	offers.erase(peer_of(from))
	_until.erase(peer_of(from))
	if not _free_to_pass(c, from) or to.get("carried") != null:
		return
	from.net_let_go()  # empties their hands (and tells their sounds/looks)
	to.pick_up(c)
	if to.get("carried") != c:
		# Could not take it after all: back to where it was.
		from.pick_up(c)
		return
	Events.notify("You take the %s from %s, gently." % [c.species_short_name(), _name_of(from)])
	var ach := get_node_or_null("/root/Achievements")
	if ach and ach.has_method("award"):
		ach.award("safe_hands", to)


func _process(_delta: float) -> void:
	if not multiplayer.is_server() or owner_player == null:
		return
	var me := peer_of(owner_player)
	if not offers.has(me):
		return
	var to: Node3D = null
	for h in get_tree().get_nodes_in_group("handoff"):
		if peer_of(h.owner_player) == int(offers[me]):
			to = h.owner_player
	var gone: bool = Time.get_ticks_msec() > int(_until.get(me, 0)) or to == null or _animal(owner_player) == null \
		or to.get("carried") != null or _flat(to.global_position, owner_player.global_position) > CANCEL_RANGE
	if gone:
		offers.erase(me)
		_until.erase(me)
