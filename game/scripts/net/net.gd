extends Node
## Online co-op (autoload "Net").
##
## One host plus up to MAX_PLAYERS - 1 friends, all crew on the same ship,
## sharing the host's save. The host decides everything that is shared
## (creatures, ship, enclosures, supplies, archive, clock); every player moves
## their own character, which the others are shown.
##
## Offline nothing changes: Godot's default offline peer has id 1 and is the
## server, so `is_multiplayer_authority()` and `multiplayer.is_server()` are
## true everywhere and the single-player code path *is* the host code path.
##
## How the pieces fit (see CLAUDE.md "Co-op" for the rules):
## - Transport: `_make_peer()` is the only place that knows about ENet. A Steam
##   peer (GodotSteam's SteamMultiplayerPeer) can replace it there later.
## - Players: the world scene's own "Player" node is always peer 1 (the host).
##   Every other peer gets a player spawned by the host through a
##   MultiplayerSpawner ("NetSpawner" under the world root), named "Player<id>",
##   with that peer as its multiplayer authority. Each player carries a
##   MultiplayerSynchronizer ("NetSync", see player.gd `_setup_net_sync`).
## - Ship: its position is synced by a MultiplayerSynchronizer; only the host
##   flies. Voyages start and end on every machine through `_voyage`.
## - Clock: the host sends day and time a few times a second (`_clock`).
## - Shared state: "sections" (progress, archive, enclosures, creatures, ...)
##   are dictionaries the host builds; whenever one changes it is sent to the
##   clients, which apply it. Clients never write shared state themselves.
##   Add a system with `register_section(key, getter, setter)`.
## - Interactions: a client pressing E sends `_request_interact` to the host,
##   which checks reach and `can_interact`, runs `interact()` on that player's
##   copy, and the result reaches everyone through the sections. Dialogue and
##   menus that open during it are routed back to that client only (see
##   `route_peer` and Events.say / request_map / ...).

signal player_joined(peer_id: int)
signal player_left(peer_id: int)
## The player node this machine controls changed (joining/leaving a game).
signal local_player_changed(player: Node3D)
## Hosting, joining, connected, left, or failed. For the co-op panel.
signal status_changed(text: String)
## The list of players (peer id -> slot) changed.
signal roster_changed

const DEFAULT_PORT := 24565
## Most players at once, host included. Raise it to allow bigger crews.
const MAX_PLAYERS := 4
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const TreatScript := preload("res://scripts/creatures/treat.gd")
const CareItemScript := preload("res://scripts/care/care_item.gd")
const TreatmentTableScript := preload("res://scripts/care/treatment_table.gd")
## How often loose creatures' movement is sent (seconds).
const MOTION_INTERVAL := 0.1
## Where new players appear, in ship coordinates (x grows with the slot).
const DECK_SPAWN := Vector3(-2, 8.3, 0)
## How often shared state is compared and sent (seconds).
const SECTION_INTERVAL := 0.2
const CLOCK_INTERVAL := 0.25
## Extra reach the host allows for a client's interaction (lag, jitter).
const REACH_SLACK := 1.5
## Colours that tell players apart (slot 1 = host).
const SLOT_COLORS := [Color(0.95, 0.75, 0.25), Color(0.35, 0.7, 1.0), Color(0.95, 0.4, 0.45), Color(0.5, 0.9, 0.45),
	Color(0.8, 0.5, 0.95), Color(1.0, 0.6, 0.2), Color(0.4, 0.9, 0.85), Color(0.9, 0.9, 0.9)]

## Peer id -> slot number (1 = host, 2.. = friends). Kept by the host, synced.
var slots: Dictionary = {}
## While the host runs something for a client (an interaction), the peer it
## runs for. Dialogue, menus and messages raised meanwhile go to that peer.
var route_peer: int = 0
## Last status text, for the panel.
var status: String = "Offline"

var _world: Node = null
var _spawner: MultiplayerSpawner = null
var _sections: Dictionary = {}
var _sent: Dictionary = {}
var _section_timer: float = 0.0
var _clock_timer: float = 0.0
var _motion_timer: float = 0.0
var _pending: Callable = Callable()
var _local_player: Node3D = null
## Host: peers that sleep in a hammock (peer id -> true). See station.gd.
var sleepers: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	_register_default_sections()
	_parse_command_line()


# --- Public API -----------------------------------------------------------------

func is_online() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer != null and not (peer is OfflineMultiplayerPeer) \
		and peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED


## True when the game was started with --host or --join (the title screen can
## then go straight into the world).
func has_launch_action() -> bool:
	return _pending.is_valid()


## True when this machine decides shared state: offline, or hosting.
func is_host() -> bool:
	return multiplayer.is_server()


func local_peer_id() -> int:
	return multiplayer.get_unique_id()


## Starts hosting. Returns OK or an error code.
func host(port: int = DEFAULT_PORT) -> Error:
	if is_online():
		leave()
	var peer := _make_peer(true, "", port)
	if peer == null:
		_set_status("Could not host on port %d (in use?)" % port)
		return ERR_CANT_CREATE
	multiplayer.multiplayer_peer = peer
	slots = {1: 1}
	_sent = {}
	_set_status("Hosting on port %d" % port)
	roster_changed.emit()
	_refresh_local_player()
	return OK


## Joins a host. The world scene must be loaded (it is: Pelicarn starts in it).
func join(address: String, port: int = DEFAULT_PORT) -> Error:
	if is_online():
		leave()
	var peer := _make_peer(false, address, port)
	if peer == null:
		_set_status("Could not reach %s:%d" % [address, port])
		return ERR_CANT_CONNECT
	multiplayer.multiplayer_peer = peer
	_set_status("Joining %s:%d ..." % [address, port])
	return OK


## Back to single player. A client reloads the world (its own save, if any).
func leave() -> void:
	var was_client := is_online() and not is_host()
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	slots = {}
	sleepers = {}
	_sent = {}
	route_peer = 0
	# Friends' players go away; the scene's own Player is ours again.
	if _world and is_instance_valid(_world):
		for p in get_tree().get_nodes_in_group("player"):
			if p.get_parent() and p.name != "Player" and str(p.name).begins_with("Player"):
				p.queue_free()
	_set_status("Offline")
	roster_changed.emit()
	if was_client and _world and is_instance_valid(_world):
		# The host's world isn't ours: forget it and go back to the title
		# (reloading kept SaveGame.joining on, so nothing loaded or saved).
		var sg := get_node_or_null("/root/SaveGame")
		if sg:
			sg.joining = false
			sg.reset_state()
		var menus := get_node_or_null("/root/Menus")
		if menus:
			menus.change_scene(menus.TITLE_SCENE)
		else:
			get_tree().change_scene_to_file("res://scenes/ui/title_screen.tscn")
	else:
		_refresh_local_player()


## The player this machine controls.
func local_player() -> Node3D:
	if _local_player and is_instance_valid(_local_player) and _local_player.is_inside_tree() \
			and _local_player.is_multiplayer_authority():
		return _local_player
	_local_player = null
	for p in get_tree().get_nodes_in_group("player"):
		if p.is_multiplayer_authority():
			_local_player = p
			break
	return _local_player


## The player node of a peer (on any machine), or null.
func player_for_peer(peer_id: int) -> Node3D:
	for p in get_tree().get_nodes_in_group("player"):
		if p.get_multiplayer_authority() == peer_id:
			return p
	return null


## Nearest player to a point (any peer), or null.
func nearest_player(point: Vector3) -> Node3D:
	var best: Node3D = null
	for p in get_tree().get_nodes_in_group("player"):
		var n := p as Node3D
		if best == null or n.global_position.distance_to(point) < best.global_position.distance_to(point):
			best = n
	return best


func slot_of(peer_id: int) -> int:
	return int(slots.get(peer_id, 0))


func player_label(peer_id: int) -> String:
	# The name the player picked (Social profiles), when known.
	var social := get_node_or_null("/root/Social")
	if social and social.profiles.has(peer_id):
		return str(social.profiles[peer_id].get("name", "Player"))
	var s := slot_of(peer_id)
	return "Player %d" % s if s > 0 else "Player"


func slot_color(peer_id: int) -> Color:
	var s := slot_of(peer_id)
	return SLOT_COLORS[(s - 1) % SLOT_COLORS.size()] if s > 0 else Color.WHITE


func player_count() -> int:
	return get_tree().get_nodes_in_group("player").size()


## Adds shared state that the host sends to clients whenever it changes.
## getter() -> Variant runs on the host; setter(value) runs on clients. Keep
## values plain (dictionaries, arrays, numbers, strings, vectors).
func register_section(key: String, getter: Callable, setter: Callable) -> void:
	_sections[key] = {"getter": getter, "setter": setter}


## Host: send every section now (for example right after a big change).
func push_now() -> void:
	_section_timer = 0.0
	_send_sections(false)


# --- Transport (the only place that knows about ENet) ----------------------------

## Makes the network peer. To move to Steam later, return a
## SteamMultiplayerPeer here (create_host / create_client with lobby ids).
func _make_peer(as_host: bool, address: String, port: int) -> MultiplayerPeer:
	var peer := ENetMultiplayerPeer.new()
	var err: Error
	if as_host:
		err = peer.create_server(port, MAX_PLAYERS - 1)
	else:
		err = peer.create_client(address, port)
	if err != OK:
		return null
	return peer


func _set_status(text: String) -> void:
	status = text
	status_changed.emit(text)
	print("[net] ", text)


# --- Command line: `-- --host` or `-- --join=127.0.0.1` (optional --port=N) -----

func _parse_command_line() -> void:
	var port := DEFAULT_PORT
	var action := ""
	var address := ""
	for arg in OS.get_cmdline_user_args():
		if arg == "--host":
			action = "host"
		elif arg.begins_with("--join"):
			action = "join"
			address = arg.get_slice("=", 1) if "=" in arg else "127.0.0.1"
		elif arg.begins_with("--port="):
			port = int(arg.get_slice("=", 1))
	if action == "host":
		_pending = func() -> void: host(port)
	elif action == "join":
		_pending = func() -> void: join(address, port)


# --- World setup ------------------------------------------------------------------

func _process(delta: float) -> void:
	var scene := get_tree().current_scene
	if scene != _world and scene != null and scene.is_in_group("world"):
		_on_world_ready(scene)
	if _world == null or not is_instance_valid(_world):
		return
	if _pending.is_valid():
		var run := _pending
		_pending = Callable()
		run.call()
	if not is_online():
		return
	if is_host():
		_section_timer -= delta
		if _section_timer <= 0.0:
			_section_timer = SECTION_INTERVAL
			_send_sections(false)
		_clock_timer -= delta
		if _clock_timer <= 0.0:
			_clock_timer = CLOCK_INTERVAL
			_send_clock()
		_motion_timer -= delta
		if _motion_timer <= 0.0:
			_motion_timer = MOTION_INTERVAL
			_send_creature_motion()
		_update_sleepers()


func _on_world_ready(world: Node) -> void:
	_world = world
	_local_player = null
	# The spawner must exist (same path) on every machine before spawns arrive.
	_spawner = MultiplayerSpawner.new()
	_spawner.name = "NetSpawner"
	_spawner.spawn_function = _spawn_player
	world.add_child(_spawner)
	_spawner.spawn_path = _spawner.get_path_to(world)
	# The ship's position is synced from the host.
	var ship := _ship()
	if ship and not ship.has_node("NetSync"):
		add_sync(ship, [["transform", true, true]], 0.0)
	# Hosting and joining live in the menus (title screen "Play together" and
	# the pause menu); the old F8 panel is only added in debug builds.
	var hud := world.get_node_or_null("HUD")
	# Round 6 video review: it showed in the editor run; now it needs
	# `-- --coop-panel` (or a --script test run).
	var want_panel := "--coop-panel" in OS.get_cmdline_user_args() or "--script" in OS.get_cmdline_args()
	if OS.is_debug_build() and want_panel and hud and not hud.has_node("CoopPanel"):
		var panel: Node = load("res://scripts/net/coop_panel.gd").new()
		panel.name = "CoopPanel"
		hud.add_child(panel)
	if not GameClock.day_started.is_connected(_on_day_started_host):
		GameClock.day_started.connect(_on_day_started_host)
	_refresh_local_player()


func _ship() -> Node3D:
	return get_tree().get_first_node_in_group("ship") as Node3D


## Adds a MultiplayerSynchronizer called "NetSync" to `node`. props is a list
## of [property, every_frame, sent_at_spawn]: every_frame properties are sent
## continuously (positions), the others only when they change (flags).
func add_sync(node: Node, props: Array, interval: float = 1.0 / 30.0) -> MultiplayerSynchronizer:
	var config := SceneReplicationConfig.new()
	for prop in props:
		var path := NodePath(".:" + str(prop[0]))
		config.add_property(path)
		config.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS
			if prop[1] else SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
		config.property_set_spawn(path, bool(prop[2]))
	var sync := MultiplayerSynchronizer.new()
	sync.name = "NetSync"
	sync.replication_config = config
	sync.replication_interval = interval
	sync.delta_interval = interval
	# Authority before entering the tree: changing it later breaks spawns.
	sync.set_multiplayer_authority(node.get_multiplayer_authority())
	node.add_child(sync)
	return sync


func _refresh_local_player() -> void:
	_local_player = null
	var p := local_player()
	for other in get_tree().get_nodes_in_group("player"):
		if other.has_method("apply_net_identity"):
			other.apply_net_identity()
	local_player_changed.emit(p)


# --- Players ------------------------------------------------------------------------

func _on_peer_connected(peer_id: int) -> void:
	if not is_host():
		return
	if player_count() >= MAX_PLAYERS or _world == null:
		_kick.rpc_id(peer_id, "The crew is full (%d players)." % MAX_PLAYERS)
		return
	var used: Array = slots.values()
	var slot := 2
	while slot in used:
		slot += 1
	slots[peer_id] = slot
	roster_changed.emit()
	# Everything shared, right away, before the new crewmate looks around.
	_send_sections(true, peer_id)
	_send_clock(peer_id)
	var ship := _ship()
	var spot := DECK_SPAWN + Vector3(slot - 1, 0, 0)
	var global_spot: Vector3 = ship.to_global(spot) if ship else Vector3(0, 10, 0)
	_spawner.spawn({"id": peer_id, "pos": (_world as Node3D).to_local(global_spot)})
	# Their name arrives with their profile a moment after they connect.
	get_tree().create_timer(1.5).timeout.connect(func() -> void:
		if slots.has(peer_id):
			Events.notify("%s came aboard." % player_label(peer_id)))
	player_joined.emit(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	if not is_host():
		return
	var p := player_for_peer(peer_id)
	if p:
		# Whatever they carried is put down where they stood.
		if p.get("carried") != null and is_instance_valid(p.carried):
			p.drop()
			if p.carried != null:
				var item: Node3D = p.carried
				p.carried = null
				item.on_dropped(_world, p.global_position, 0.0)
		p.queue_free()
	Events.notify("%s left the crew." % player_label(peer_id))
	slots.erase(peer_id)
	sleepers.erase(peer_id)
	roster_changed.emit()
	player_left.emit(peer_id)


## Runs on every machine for each spawn the host makes (custom spawn).
func _spawn_player(data: Variant) -> Node:
	var d: Dictionary = data
	var peer_id := int(d.id)
	var p := PLAYER_SCENE.instantiate() as Node3D
	p.name = "Player%d" % peer_id
	p.set_multiplayer_authority(peer_id)
	p.position = d.pos
	return p


func _on_connected() -> void:
	_set_status("Connected as crew (id %d)" % local_peer_id())
	_refresh_local_player()


func _on_connection_failed() -> void:
	_set_status("Could not connect")
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_refresh_local_player()


func _on_server_disconnected() -> void:
	_set_status("The host left")
	leave()


@rpc("authority", "call_remote", "reliable")
func _kick(reason: String) -> void:
	_set_status(reason)
	leave()


# --- Clock ------------------------------------------------------------------------------

func _send_clock(peer_id: int = 0) -> void:
	if peer_id == 0:
		_clock.rpc(GameClock.day, GameClock.time_of_day)
	else:
		_clock.rpc_id(peer_id, GameClock.day, GameClock.time_of_day)


@rpc("authority", "call_remote", "unreliable_ordered")
func _clock(day: int, time_of_day: float) -> void:
	GameClock.set_from_host(day, time_of_day)


func _on_day_started_host(_day: int) -> void:
	if is_online() and is_host():
		_send_clock()


# --- Shared state sections --------------------------------------------------------------

func _register_default_sections() -> void:
	register_section("roster", func() -> Variant: return slots.duplicate(),
		func(v: Variant) -> void:
			slots = v
			roster_changed.emit()
			_refresh_local_player())
	register_section("progress", func() -> Variant: return Progress.to_dict().duplicate(true),
		func(v: Variant) -> void: Progress.from_dict((v as Dictionary).duplicate(true)))
	register_section("archive", func() -> Variant: return Archive.data.duplicate(true),
		func(v: Variant) -> void:
			Archive.data = (v as Dictionary).duplicate(true)
			Archive.changed.emit(""))
	register_section("enclosures", _get_enclosures, _set_enclosures)
	register_section("ship", _get_ship_state, _set_ship_state)
	register_section("creatures", _get_creatures, _set_creatures)
	register_section("treats", func() -> Variant: return TreatScript.net_list(get_tree()),
		func(v: Variant) -> void: TreatScript.net_apply(get_tree(), _world, v as Array))
	# Hands-on care: food, buckets, nook kits and brooms; treatment tables.
	register_section("care_items", func() -> Variant: return CareItemScript.net_list(self),
		func(v: Variant) -> void: CareItemScript.net_apply(self, v as Array))
	register_section("treatment", func() -> Variant: return TreatmentTableScript.net_list(self),
		func(v: Variant) -> void: TreatmentTableScript.net_apply(self, v as Dictionary))
	# Flying by hand: who is at the helm, throttle, free flight; and the sky's salvage.
	register_section("flight", _get_flight, _set_flight)
	register_section("salvage", _get_salvage, _set_salvage)
	register_section("reaches", _reaches, _show_reaches)


# Short-lived prop gestures following validated interactions, relative to the actor.
func _reaches() -> Dictionary:
	var poses := {}
	for p: Node in get_tree().get_nodes_in_group("player"):
		var m := p.get_node_or_null("Visual/Model")
		if m and m.get("motion") and m.motion.use_time < m.motion.DURATION:
			poses[p.get_multiplayer_authority()] = [m.motion.serial,m.motion.gesture,m.motion.aim]
	return poses


func _show_reaches(poses: Variant) -> void:
	for peer: int in poses:
		var p := player_for_peer(peer)
		if p:
			var m: Node = p.get_node("Visual/Model")
			var data: Array = poses[peer]
			if m.get_meta("last_reach", -1) != data[0]:
				m.set_meta("last_reach", data[0])
				m.motion.begin(data[1],data[2])


## Host: sends changed sections (or all, when force) to everyone or one peer.
func _send_sections(force: bool, peer_id: int = 0) -> void:
	if _world == null:
		return
	var out: Dictionary = {}
	for key in _sections:
		var value: Variant = (_sections[key]["getter"] as Callable).call()
		if force or not _sent.has(key) or _sent[key] != value:
			out[key] = value
			if peer_id == 0:
				_sent[key] = value
	# A joiner missed the voyage signal. Include the phase only in the full
	# welcome snapshot, never on the regular changed-state channel.
	if force and peer_id != 0 and out.has("ship"):
		out.ship = _get_ship_state(true)
	if out.is_empty():
		return
	if peer_id == 0:
		_apply_sections.rpc(out)
	else:
		_apply_sections.rpc_id(peer_id, out)


@rpc("authority", "call_remote", "reliable")
func _apply_sections(data: Dictionary) -> void:
	# Same order as registered: progress before creatures, and so on.
	for key in _sections:
		if data.has(key):
			(_sections[key]["setter"] as Callable).call(data[key])


func _get_enclosures() -> Dictionary:
	var out: Dictionary = {}
	for e in get_tree().get_nodes_in_group("enclosure"):
		out[str(_world.get_path_to(e))] = e.settings.duplicate()
	return out


func _set_enclosures(v: Variant) -> void:
	var d: Dictionary = v
	for path in d:
		var e := _world.get_node_or_null(NodePath(path))
		if e == null:
			continue
		var changed: bool = e.settings != d[path]
		e.settings = (d[path] as Dictionary).duplicate()
		if changed:
			e.refresh()


func _get_ship_state(joining := false) -> Dictionary:
	var ship := _ship()
	if ship == null:
		return {}
	var state := {"anchor": ship.current_anchor.island_id if ship.current_anchor else "", "traveling": ship.traveling}
	if joining and (ship.traveling or ship.is_flying_free()):
		var fx := ship.get_node("LaunchFeel")
		state.launch_elapsed = fx.elapsed if fx.airborne else 0.0
	return state


func _set_ship_state(v: Variant) -> void:
	var d: Dictionary = v
	var ship := _ship()
	if ship == null or d.is_empty():
		return
	if str(d.anchor) != "":
		ship.current_anchor = ship.find_anchor(str(d.anchor))
	if d.has("launch_elapsed"):
		ship.traveling = d.traveling
		var fx := ship.get_node("LaunchFeel")
		fx.airborne = true
		fx.elapsed = d.launch_elapsed


func _flight() -> Node:
	var ship := _ship()
	return ship.get_node_or_null("Flight") if ship else null


func _sky() -> Node:
	return _world.get_node_or_null("Sky") if _world and is_instance_valid(_world) else null


func _get_salvage() -> Array:
	var sky := _sky()
	return sky.net_list() if sky else []


func _set_salvage(v: Variant) -> void:
	var sky := _sky()
	if sky:
		sky.net_apply(v as Array)


func _get_flight() -> Dictionary:
	var f := _flight()
	return f.net_state() if f else {}


func _set_flight(v: Variant) -> void:
	var f := _flight()
	if f:
		f.net_apply(v as Dictionary)


# --- Creatures (and anything else carried) -----------------------------------------------

var _next_net_id: int = 1


func _net_id(c: Node) -> int:
	if not c.has_meta("net_id"):
		c.set_meta("net_id", _next_net_id)
		_next_net_id += 1
	return int(c.get_meta("net_id"))


func _vec(v: Vector3) -> Array:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]


func _unvec(a: Variant) -> Vector3:
	var arr: Array = a
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))


## Host: one record per creature, everything a client needs to show it.
func _get_creatures() -> Array:
	var ship := _ship()
	var out: Array = []
	for c in get_tree().get_nodes_in_group("creature"):
		var carrier_peer := 0
		if c.carrier != null and is_instance_valid(c.carrier):
			carrier_peer = c.carrier.get_multiplayer_authority()
		var where := "world"
		var xf_pos: Vector3 = c.global_position
		var yaw: float = c.global_rotation.y
		var loose: bool = c.has_method("is_loose") and c.is_loose()
		if carrier_peer != 0:
			where = "carried"
		elif loose:
			# Moving: its position goes out in _creature_motion instead, so
			# this record only changes when something real changes.
			where = "loose"
			xf_pos = c.found_position
			yaw = 0.0
		elif ship and c.get_parent() == ship:
			where = "ship"
			xf_pos = c.position
			yaw = c.rotation.y
		out.append({
			"id": _net_id(c), "species": c.species_id, "scene": c.scene_file_path,
			"state": int(c.state), "registered": c.registered, "recovery": c.recovery,
			"fed_today": c.fed_today, "ate_right_food": c.ate_right_food, "days_unfed": c.days_unfed,
			"fed_at": snappedf(float(c.get("fed_at")), 0.001),
			"found": _vec(c.found_position),
			"enclosure": str(_world.get_path_to(c.enclosure)) if c.enclosure else "",
			"carrier": carrier_peer, "where": where,
			"pos": _vec(xf_pos) if where != "carried" else [], "yaw": snappedf(yaw, 0.001),
			"wriggle": snappedf(float(c.get("wriggle")), 0.1),
			"spotted": c.has_meta("spotted"),
			"treatments": int(c.get("treatments")), "treat_bonus": snappedf(float(c.get("treat_bonus")), 0.001),
			"in_treatment": bool(c.get("in_treatment")),
			"injury": str(c.get("injury")), "aided": bool(c.get("aided")),
			"aid_score": snappedf(float(c.get("aid_score")), 0.01), "in_aid": bool(c.get("in_aid")),
			"aid": c.field_aid.net_state() if c.get("field_aid") != null else [],
			"nature": str(c.get("nature")), "treat_today": bool(c.get("treat_today")),
			"company": snappedf(float(c.get("company")), 1.0),
		})
	return out


## Client: make the creatures here match the host's list.
func _set_creatures(v: Variant) -> void:
	var records: Array = v
	var ship := _ship()
	var mine: Dictionary = {}
	for c in get_tree().get_nodes_in_group("creature"):
		if c.has_meta("net_id"):
			mine[int(c.get_meta("net_id"))] = c
		else:
			# The client's own scene copies; the host's list replaces them.
			_remove_creature(c)
	var keep: Dictionary = {}
	for r in records:
		var rec: Dictionary = r
		var id := int(rec.id)
		keep[id] = true
		var c: Node3D = mine.get(id)
		if c == null or not is_instance_valid(c):
			var scene_path := str(rec.scene)
			if scene_path == "" or not ResourceLoader.exists(scene_path):
				continue
			c = (load(scene_path) as PackedScene).instantiate()
			c.set_meta("net_id", id)
			_world.add_child(c)
		c.state = int(rec.state)
		c.registered = rec.registered
		c.recovery = float(rec.recovery)
		c.fed_today = rec.fed_today
		c.fed_at = float(rec.get("fed_at", -1.0))
		c.ate_right_food = rec.ate_right_food
		c.days_unfed = int(rec.days_unfed)
		c.found_position = _unvec(rec.found)
		c.enclosure = _world.get_node_or_null(NodePath(str(rec.enclosure))) if str(rec.enclosure) != "" else null
		c.wriggle = float(rec.get("wriggle", 0.0))
		if bool(rec.get("spotted", false)):
			c.set_meta("spotted", true)
		c.treatments = int(rec.get("treatments", 0))
		c.treat_bonus = float(rec.get("treat_bonus", 0.0))
		c.in_treatment = bool(rec.get("in_treatment", false))
		if c.injury != str(rec.get("injury", "")):
			c.injury = str(rec.get("injury", ""))
		if c.aided != bool(rec.get("aided", false)):
			c.aided = bool(rec.get("aided", false))
		c.aid_score = float(rec.get("aid_score", 0.0))
		c.in_aid = bool(rec.get("in_aid", false))
		if c.field_aid != null:
			c.field_aid.net_apply(rec.get("aid", []) as Array)
		if str(rec.get("nature", "")) != str(c.nature):
			c.nature = str(rec.get("nature", ""))
		c.treat_today = bool(rec.get("treat_today", false))
		c.company = float(rec.get("company", 0.0))
		var carrier_peer := int(rec.carrier)
		if str(rec.where) == "loose":
			_release_from_carrier(c)
			# First sight: put it near home; _creature_motion moves it from there.
			if c.get_parent() != _world or not c.has_meta("net_placed"):
				c.net_place(_world, _unvec(rec.pos), 0.0, false)
		elif carrier_peer != 0:
			var by := player_for_peer(carrier_peer)
			if by and c.carrier != by:
				_release_from_carrier(c)
				by.net_take(c)
		else:
			_release_from_carrier(c)
			var parent: Node = ship if str(rec.where) == "ship" and ship else _world
			c.net_place(parent, _unvec(rec.pos), float(rec.yaw), str(rec.where) == "ship")
		c.set_meta("net_placed", true)
	for id in mine:
		if not keep.has(id) and is_instance_valid(mine[id]):
			_remove_creature(mine[id])


func _release_from_carrier(c: Node) -> void:
	var by: Variant = c.carrier
	if by != null and is_instance_valid(by) and by.get("carried") == c:
		by.net_let_go()


func _remove_creature(c: Node) -> void:
	_release_from_carrier(c)
	c.remove_from_group("creature")
	c.remove_from_group("interactable")
	c.queue_free()


## Host: where every loose creature is and what it's doing (unreliable,
## often; a lost packet is replaced by the next one).
func _send_creature_motion() -> void:
	var out: Array = []
	for c in get_tree().get_nodes_in_group("creature") + get_tree().get_nodes_in_group("wildlife"):
		if c.has_method("is_loose") and c.is_loose():
			var rec: Array = [_net_id(c)]
			rec.append_array(c.brain.net_state())
			out.append(rec)
	if not out.is_empty():
		_creature_motion.rpc(out)


@rpc("authority", "call_remote", "unreliable_ordered")
func _creature_motion(list: Array) -> void:
	var by_id: Dictionary = {}
	for c in get_tree().get_nodes_in_group("creature") + get_tree().get_nodes_in_group("wildlife"):
		if c.has_meta("net_id"):
			by_id[int(c.get_meta("net_id"))] = c
	for r in list:
		var rec: Array = r
		var c: Node = by_id.get(int(rec[0]))
		if c and c.has_method("is_loose") and c.is_loose():
			c.brain.net_motion(rec.slice(1))


# --- Requests from clients to the host ---------------------------------------------------

## Client: ask the host to toss a treat from our player.
func request_toss() -> void:
	_request_toss.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _request_toss() -> void:
	if not is_host():
		return
	var sender := multiplayer.get_remote_sender_id()
	var player := player_for_peer(sender)
	if player:
		run_for_peer(sender, func() -> void: TreatScript.toss_for(player))
		push_now()


## Client: the player who set an animal free ends its release moment early
## (E or jump; see release_moment.gd).
func request_skip_release(animal: Node3D) -> void:
	if animal and animal.has_meta("net_id"):
		_request_skip_release.rpc_id(1, int(animal.get_meta("net_id")))


@rpc("any_peer", "call_remote", "reliable")
func _request_skip_release(id: int) -> void:
	if not is_host():
		return
	var sender := multiplayer.get_remote_sender_id()
	if player_for_peer(sender) == null:
		return
	for c in get_tree().get_nodes_in_group("wildlife"):
		if c.has_meta("net_id") and int(c.get_meta("net_id")) == id:
			var b: Node = c.get("brain")
			# Only the one who let it go may cut the goodbye short.
			if b and int(b.get("release_peer")) == sender:
				b.call("skip_release")
			return


## Client: ask the host to use `target` (or put down what we carry, when null).
func request_interact(target: Node3D) -> void:
	var path := ""
	var at := Vector3.ZERO
	if target:
		path = str(_world.get_path_to(target))
		# A generated creature name differs between machines. Its pen handle
		# must also resolve while the deck moves past the old world point.
		if target.name == "PenGrab" and target.get_parent().has_meta("net_id"):
			path = "pen_grab/" + str(target.get_parent().get_meta("net_id"))
		at = target.global_position
	_request_interact.rpc_id(1, path, at)


@rpc("any_peer", "call_remote", "reliable")
func _request_interact(path: String, at: Vector3) -> void:
	if not is_host():
		return
	var sender := multiplayer.get_remote_sender_id()
	var player := player_for_peer(sender)
	if player == null:
		return
	run_for_peer(sender, func() -> void:
		if path == "":
			player.drop()
			return
		var target := _find_target(path, at)
		if target == null or not _in_reach(player, target):
			return
		if player.get("carried") != null and not (target.has_method("usable_while_carrying") and target.usable_while_carrying()):
			return
		if target.has_method("can_interact") and not target.can_interact(player):
			return
		target.interact(player)
		player.interacted.emit(target))
	push_now()


## Runs `what` on the host with dialogue, menus and messages going to peer_id.
func run_for_peer(peer_id: int, what: Callable) -> void:
	var before := route_peer
	route_peer = peer_id
	what.call()
	route_peer = before


## By path, or (for nodes with generated names) the nearest interactable there.
func _find_target(path: String, at: Vector3) -> Node3D:
	if path.begins_with("pen_grab/"):
		for c: Node in get_tree().get_nodes_in_group("creature"):
			if path == "pen_grab/" + str(c.get_meta("net_id", -1)):
				var grab := c.get_node_or_null("PenGrab") as Node3D
				return grab if grab and grab.is_in_group("interactable") else null
		return null
	var n := _world.get_node_or_null(NodePath(path)) as Node3D
	if n and n.is_in_group("interactable"):
		return n
	var best: Node3D = null
	for node in get_tree().get_nodes_in_group("interactable"):
		var cand := node as Node3D
		if cand and cand.global_position.distance_to(at) < 1.0 \
				and (best == null or cand.global_position.distance_to(at) < best.global_position.distance_to(at)):
			best = cand
	return best


func _in_reach(player: Node3D, target: Node3D) -> bool:
	var to := target.global_position - player.global_position
	to.y = 0.0
	var reach := float(player.get("reach")) if player.get("reach") != null else 2.2
	if player.has_method("reach_for"):
		reach = float(player.call("reach_for", target))
	if player.has_method("in_vertical_reach") and not player.in_vertical_reach(target.global_position, REACH_SLACK):
		return false
	if to.length() > reach + REACH_SLACK:
		return false
	return not GlassCheck.blocks(player, target)


## Client: ask the host to fly somewhere.
func request_travel(island_id: String) -> void:
	_request_travel.rpc_id(1, island_id)


@rpc("any_peer", "call_remote", "reliable")
func _request_travel(island_id: String) -> void:
	var ship := _ship()
	var player := player_for_peer(multiplayer.get_remote_sender_id())
	if not is_host() or ship == null or player == null or not ship.is_aboard(player):
		return
	ship.travel_to(ship.find_anchor(island_id))


## Client pilot: our helm controls (throttle step, wheel, climb), ~20 a second.
func send_helm_input(throttle: int, turn: float, lift: float) -> void:
	_helm_input.rpc_id(1, throttle, turn, lift)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _helm_input(throttle: int, turn: float, lift: float) -> void:
	var f := _flight() if is_host() else null
	if f and is_finite(turn) and is_finite(lift):
		f.set_input(multiplayer.get_remote_sender_id(), throttle, turn, lift)


## Client pilot: "leave" the helm or "dock" at the nearest anchor.
func request_helm(action: String) -> void:
	_request_helm.rpc_id(1, action)


@rpc("any_peer", "call_remote", "reliable")
func _request_helm(action: String) -> void:
	var f := _flight() if is_host() else null
	if f == null or not action in ["leave", "dock"]:
		return
	var sender := multiplayer.get_remote_sender_id()
	run_for_peer(sender, func() -> void: f.helm_action(sender, action))
	push_now()


## Client: ask the host to build an upgrade.
func request_build(id: String) -> void:
	_request_build.rpc_id(1, id)


@rpc("any_peer", "call_remote", "reliable")
func _request_build(id: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	# Only a player who is in the game can build (Progress checks the cost;
	# ship parts become Nell's overnight order, tools are handed over).
	var p := player_for_peer(sender)
	if not is_host() or p == null or UpgradesDB.upgrade(id).is_empty():
		return
	# Only from the workbench (the panel opens there and freezes the player).
	var bench := get_tree().get_first_node_in_group("ship")
	bench = bench.get_node_or_null("Workbench") if bench else null
	if bench is Node3D and (bench as Node3D).global_position.distance_to(p.global_position) > 12.0:
		return
	run_for_peer(sender, func() -> void: Progress.order_upgrade(id))
	push_now()


## Client: ask the host to change an enclosure setting (option picker).
func request_set_option(enclosure: Node, setting: String, value: String) -> void:
	_request_set_option.rpc_id(1, str(_world.get_path_to(enclosure)), setting, value)


@rpc("any_peer", "call_remote", "reliable")
func _request_set_option(path: String, setting: String, value: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	var e := _world.get_node_or_null(NodePath(path)) if is_host() else null
	# set_option itself refuses values that aren't in OPTIONS.
	if e and e.is_in_group("enclosure") and player_for_peer(sender) != null:
		run_for_peer(sender, func() -> void: e.set_option(setting, value))
		push_now()


## Client: we picked `value` in a picker that hands things out (pantry crate,
## water pump, nook store; see care_source.gd). The host gives our player it.
func request_pick(node: Node, setting: String, value: String) -> void:
	_request_pick.rpc_id(1, str(_world.get_path_to(node)), setting, value)


@rpc("any_peer", "call_remote", "reliable")
func _request_pick(path: String, setting: String, value: String) -> void:
	if not is_host():
		return
	var sender := multiplayer.get_remote_sender_id()
	var player := player_for_peer(sender)
	var n := _world.get_node_or_null(NodePath(path)) as Node3D
	if player == null or n == null or not n.has_method("pick_for"):
		return
	if player.global_position.distance_to(n.global_position) > 4.0 + REACH_SLACK:
		return
	run_for_peer(sender, func() -> void: n.pick_for(player, setting, value))
	push_now()


## Client: our treatment mini-game at `table` finished with `score` (0..1).
func request_treatment_result(table: Node, score: float) -> void:
	_request_treatment_result.rpc_id(1, str(_world.get_path_to(table)), score)


@rpc("any_peer", "call_remote", "reliable")
func _request_treatment_result(path: String, score: float) -> void:
	if not is_host():
		return
	var sender := multiplayer.get_remote_sender_id()
	var player := player_for_peer(sender)
	var t := _world.get_node_or_null(NodePath(path)) as Node3D if _world else null
	if player == null or t == null or not t.is_in_group("treatment_table") or not t.has_method("finish_for"):
		return
	if player.global_position.distance_to(t.global_position) > 4.0 + REACH_SLACK:
		return
	var s := clampf(score, 0.0, 1.0) if is_finite(score) else 0.0
	run_for_peer(sender, func() -> void: t.finish_for(sender, s))
	push_now()


## Client: our first aid on a hurt creature (field_aid.gd) finished with `score`.
func request_aid_result(creature: Node, score: float) -> void:
	_request_aid_result.rpc_id(1, _net_id(creature), score)


@rpc("any_peer", "call_remote", "reliable")
func _request_aid_result(id: int, score: float) -> void:
	if not is_host():
		return
	var sender := multiplayer.get_remote_sender_id()
	var player := player_for_peer(sender)
	if player == null:
		return
	var c: Node3D = null
	for n in get_tree().get_nodes_in_group("creature"):
		if n.has_meta("net_id") and int(n.get_meta("net_id")) == id:
			c = n as Node3D
	var aid: Node = c.get("field_aid") if c else null
	# Only the player doing the first aid, and only from close by.
	if aid == null or int(aid.get("user_peer")) != sender:
		return
	if player.global_position.distance_to(c.global_position) > 4.0 + REACH_SLACK:
		return
	var s := clampf(score, 0.0, 1.0) if is_finite(score) else 0.0
	run_for_peer(sender, func() -> void: aid.finish_for(sender, s))
	push_now()


# --- Voyages: the host flies, everyone rides -------------------------------------------

## Host: tell clients a voyage started (true) or ended (false).
func broadcast_voyage(started: bool, island_id: String) -> void:
	if is_online() and is_host():
		push_now()
		_voyage.rpc(started, island_id)


@rpc("authority", "call_remote", "reliable")
func _voyage(started: bool, island_id: String) -> void:
	var ship := _ship()
	if ship:
		ship.net_voyage(started, ship.find_anchor(island_id))


# --- Messages, dialogue and menus for one player ------------------------------------------

## Called by Events: true when the thing should be shown on another machine
## instead (it was sent there). Host only; clients always show locally.
func route_ui(kind: String, args: Array) -> bool:
	if not is_online() or not is_host() or route_peer == local_peer_id():
		return false  # offline, a client, or for the host's own player: show here
	if route_peer != 0:
		_show_ui.rpc_id(route_peer, kind, args)
		return true
	# Messages raised by the world itself (not by one player) go to everyone.
	if kind == "notify":
		_show_ui.rpc(kind, args)
	return false


@rpc("authority", "call_remote", "reliable")
func _show_ui(kind: String, args: Array) -> void:
	match kind:
		"notify":
			Events.notify(str(args[0]))
		"say":
			Events.say(str(args[0]), args[1])
		"map":
			Events.request_map()
		"workshop":
			Events.request_workshop()
		"options":
			var e := _world.get_node_or_null(NodePath(str(args[0])))
			if e:
				Events.request_options(e, str(args[1]))


## Turns a node into something that can be sent (for routed menus).
func path_of(node: Node) -> String:
	return str(_world.get_path_to(node)) if _world and node else ""


# --- Sleeping together ------------------------------------------------------------------

## Host: a player lies down in a hammock. Returns true when everyone aboard
## is now in a hammock (then the night is skipped). One player: always true.
func lie_down(player: Node3D, hammock: Node3D) -> bool:
	sleepers[player.get_multiplayer_authority()] = hammock
	return everyone_asleep()


func everyone_asleep() -> bool:
	var ship := _ship()
	if ship == null:
		return true
	for p in get_tree().get_nodes_in_group("player"):
		if ship.is_aboard(p) and not sleepers.has(p.get_multiplayer_authority()):
			return false
	return true


func sleepers_aboard() -> Array:
	var out: Array = []
	var aboard := 0
	var ship := _ship()
	for p in get_tree().get_nodes_in_group("player"):
		if ship and ship.is_aboard(p):
			aboard += 1
			if sleepers.has(p.get_multiplayer_authority()):
				out.append(p)
	return [out.size(), aboard]


func wake_all() -> void:
	sleepers = {}


## Players who walk away from their hammock get up again.
func _update_sleepers() -> void:
	for peer_id in sleepers.keys():
		var p := player_for_peer(int(peer_id))
		var h: Variant = sleepers[peer_id]
		if p == null or h == null or not is_instance_valid(h) or p.global_position.distance_to((h as Node3D).global_position) > 3.5:
			sleepers.erase(peer_id)
