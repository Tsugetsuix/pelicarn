extends SceneTree
# Co-op test: one host and one or more clients, each its own headless Godot
# process on this machine. Run them all with tests/run_net_test.sh, or by hand:
#   godot --headless --path . --script res://tests/net_test.gd -- role=host clients=2
#   godot --headless --path . --script res://tests/net_test.gd -- role=client index=1
#   godot --headless --path . --script res://tests/net_test.gd -- role=client index=2
# (give every process its own XDG_DATA_HOME). Each prints PASS/FAIL lines and
# "FAILURES N". Client 1 also carries the injured puffin aboard.
var scene; var player; var ship
var net; var clock; var sync
var role := "host"
var index := 0
var clients := 1
var port := 24600
var failures := 0
var tag := ""
var msgs: Array = []
var chats: Array = []
var emotes: Array = []

func check(ok: bool, what: String) -> void:
	print("%s %s%s" % ["PASS" if ok else "FAIL", tag, what])
	if not ok:
		failures += 1

func _initialize():
	for arg in OS.get_cmdline_user_args():
		var k: String = arg.get_slice("=", 0)
		var v: String = arg.get_slice("=", 1)
		match k:
			"role": role = v
			"index": index = int(v)
			"clients": clients = int(v)
			"port": port = int(v)
	tag = "[host] " if role == "host" else "[client %d] " % index
	var saves = root.get_node("SaveGame")
	saves.save_path = "user://net_test_%s_%d.json" % [role, index]
	if saves.has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.save_path))
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	ship = scene.get_node("Pelicarn")
	net = root.get_node("Net"); clock = root.get_node("GameClock")
	sync = load("res://tests/net_test_sync.gd").new()
	sync.name = "NetTestSync"
	root.add_child(sync)
	root.get_node("Events").message.connect(func(t):
		msgs.append(t)
		print("  ", tag, "[msg] ", t))
	var social = root.get_node("Social")
	social.chat_received.connect(func(peer, who, _c, text):
		chats.append([peer, who, text]))
	social.emote_received.connect(func(peer, e): emotes.append([peer, e]))
	run.call_deferred()

func frames(n):
	for i in n: await process_frame

func seconds(s: float):
	await create_timer(s).timeout

## Waits until cond() is true (or the time is up). Returns whether it became true.
func wait_for(cond: Callable, timeout: float) -> bool:
	var end := Time.get_ticks_msec() + int(timeout * 1000.0)
	while not cond.call():
		if Time.get_ticks_msec() > end:
			return false
		await create_timer(0.02).timeout
	return true

func press(a):
	var e := InputEventAction.new(); e.action = a; e.pressed = true
	Input.parse_input_event(e)
	await frames(3)
	var e2 := InputEventAction.new(); e2.action = a; e2.pressed = false
	Input.parse_input_event(e2)
	await frames(3)

func deck(local: Vector3) -> Vector3:
	return ship.to_global(local)

func place(p: Node3D, pos: Vector3, face_y: float = 0.0):
	p.global_position = pos
	p.velocity = Vector3.ZERO
	p.get_node("Visual").global_rotation = Vector3(0, face_y, 0)

func puffin():
	for c in get_nodes_in_group("creature"):
		if c.species_id == "puffin":
			return c
	return null

func run():
	await frames(10)
	root.get_node("Achievements").reset_all()
	if role == "host":
		await run_host()
	else:
		await run_client()
	print("FAILURES ", failures)
	quit(1 if failures > 0 else 0)

# --- Host ----------------------------------------------------------------------

func run_host():
	player = scene.get_node("Player")
	clock.time_of_day = 13.0
	check(net.host(port) == OK, "hosting on port %d" % port)
	check(net.is_online() and net.is_host() and net.local_peer_id() == 1, "online as host (peer 1)")
	var all_in := await wait_for(func(): return net.player_count() == clients + 1 and sync.count("spawned") == clients, 60.0)
	check(all_in, "%d players in the world (host + %d)" % [clients + 1, clients])
	place(player, deck(Vector3(-3.5, 8.3, 2.0)))
	await seconds(0.5)
	sync.send("host_at", player.global_position)
	sync.send("clock", clock.time_of_day)

	# Each client moves somewhere; its copy here should follow.
	await wait_for(func(): return sync.count("moved") == clients, 30.0)
	await seconds(0.3)
	# (Round 3 B12: with 3 clients on one machine an update can come a moment late.)
	await wait_for(func():
		for r in sync.received("moved"):
			var q = net.player_for_peer(r[0])
			if q == null or q.global_position.distance_to(r[1]) >= 0.5:
				return false
		return true, 3.0)
	for r in sync.received("moved"):
		var p = net.player_for_peer(r[0])
		check(p != null and p.global_position.distance_to(r[1]) < 0.5,
			"client %s's movement shows up here (off by %.2f m: %s vs %s)" % [r[0], p.global_position.distance_to(r[1]) if p else -1.0, p.global_position if p else Vector3.ZERO, r[1]])

	await host_guide_check()

	# Loose creatures: the host's puffin walks; clients see it move.
	var pf = puffin()
	check(pf != null and pf.is_loose(), "the puffin is loose on the host")
	# The tutorial puffin lives up on the grassy slope; bring it near the ship.
	pf.global_position = Vector3(-16.5, 1.5, 22.0)
	pf.found_position = pf.global_position
	# Seeing now needs a player looking at it (round 4, B7; smoke_wildlife
	# covers that); here only the archive's sync is tested, so note it outright.
	root.get_node("Archive").discover("puffin")
	await seconds(1.0)
	sync.send("walk_start")
	await seconds(0.3)
	# A sleepy-natured puffin may be mid-nap, which wins over a walk: wake it first.
	pf.brain.settle(5.0)
	pf.brain.force_wander(pf.global_position + Vector3(2.0, 0.0, 0.0))
	await seconds(3.5)
	pf.brain.settle()
	await seconds(0.3)
	sync.send("puffin_at", pf.global_position)
	await wait_for(func(): return sync.count("saw_walk") == clients, 20.0)
	sync.send("checked_moved")
	# Client 1 crouches (its crouch must count here), then carries the puffin aboard.
	if await wait_for(func(): return sync.count("crouching") > 0, 40.0):
		await seconds(0.2)
		var cp = net.player_for_peer(sync.received("crouching")[0][0])
		check(cp != null and cp.crouching, "host sees the client crouching")
		check(cp != null and puffin().brain.noise_of(cp) < 0.3, "a crouching client is quiet to the host's creatures (%.2f)" % (puffin().brain.noise_of(cp) if cp else -1.0))
	else:
		check(false, "client never crouched")
	if await wait_for(func(): return sync.count("aid_open") > 0, 40.0):
		# Check at once: the host decided this before the client's game opened.
		# (With one client nothing held client 1 back, so its result could land
		# within the old 0.3 s wait and the aid was already over here. Client 1
		# now waits for "aid_seen" before finishing.)
		var ac = puffin()
		var aid_peer: int = sync.received("aid_open")[0][0]
		check(ac != null and ac.in_aid and ac.field_aid.user_peer == aid_peer and not ac.is_loose(),
			"host: the client is giving the puffin first aid; it holds still (%s)" % (ac.injury if ac else "?"))
		check(ac != null and ac.field_aid.open_ui() == null, "host: the client's first-aid game didn't open on the host")
		# Push 1 part B: the close shot is only theirs; we see them kneel.
		var CC = load("res://scripts/care/care_closeup.gd")
		check(CC.current(self) == null and player.camera.current, "host: no close shot here, our own camera stays")
		var aider: Node3D = net.player_for_peer(aid_peer)
		await seconds(0.2)
		check(aider != null and aider.has_meta("care_pose") and str(aider.get_meta("care_pose").pose) == "kneel",
			"host: the client kneels by the puffin (from the synced first aid)")
		sync.send("aid_seen")
		if clients >= 2:
			# Watch for the helper here (client 1 finishes soon after it sees one).
			var helper := [0]
			await wait_for(func():
				helper[0] = ac.field_aid.helper_peer if ac.field_aid.helper_peer != 0 else helper[0]
				return helper[0] != 0, 30.0)
			check(helper[0] != 0 and helper[0] != aid_peer, "host: a second client holds it still (peer %d)" % helper[0])
	else:
		check(false, "client never started the first aid")
	if await wait_for(func(): return sync.count("carrying") > 0, 40.0):
		await seconds(0.3)
		var c = puffin()
		var carrier_peer: int = sync.received("carrying")[0][0]
		check(c != null and c.carrier == net.player_for_peer(carrier_peer), "host sees the client carrying the puffin")
		check(c != null and c.get_parent() == net.player_for_peer(carrier_peer).carry_point, "puffin sits in the client's hands here")
		# Round 4, B13: the goal line reads the same for the carrier and the host.
		var their_goal := str(sync.received("carrying")[0][1])
		var my_goal: String = load("res://scripts/world/goals.gd").current(self)
		check(my_goal == their_goal, "host: the goal line matches the carrier's ('%s' / '%s')" % [my_goal, their_goal])
	else:
		check(false, "client never picked up the puffin")
	if await wait_for(func(): return sync.count("put_down") > 0, 30.0):
		var c = puffin()
		check(c != null and c.carrier == null and c.get_parent() == ship, "put down aboard: puffin is parented to the ship on the host")
	else:
		check(false, "client never put the puffin down")
	if await wait_for(func(): return sync.count("tossed") > 0, 30.0):
		check(get_nodes_in_group("treat").size() >= 1, "a client's toss made a treat on the host")
	else:
		check(false, "client never tossed a treat")

	if clients >= 1:
		var host_heard: Array = []
		root.get_node("Events").dialogue_requested.connect(func(sp, _l): host_heard.append(sp))
		await wait_for(func(): return sync.count("option") > 0, 30.0)
		check(host_heard.is_empty(), "the client's dialogue did not open on the host")
		var ep: String = sync.received("option")[0][1]
		check(scene.get_node(ep).settings.nook == "burrow", "client's enclosure setting applied on the host")
		if await wait_for(func(): return sync.count("food") > 0, 40.0):
			var fp: String = sync.received("food")[0][1]
			check(scene.get_node(fp).settings.food == "berries", "client's food carried into the bowl set the host's pen food")
			check(get_nodes_in_group("care_item").filter(func(i): return i.kind == "food").is_empty(), "the food was used up on the host")
		else:
			check(false, "client never put food in the bowl")
		if await wait_for(func(): return sync.count("treated") > 0, 40.0):
			check(puffin().treatments == 1 and absf(puffin().treat_bonus - 0.2) < 0.01, "client's treatment result applied on the host")
		else:
			check(false, "client never treated the puffin")
		# Glider and winch line (client 1): its glide shows here; its ride up
		# the line (started by the host's interact) moves it aboard.
		if await wait_for(func(): return sync.count("gliding") > 0, 40.0):
			await seconds(0.3)
			var gp = net.player_for_peer(sync.received("gliding")[0][0])
			check(gp != null and gp.gliding, "host sees the client gliding")
			var umb = gp.get_node_or_null("Visual/Umbrella") if gp else null
			check(umb != null and umb.visible, "the client's umbrella shows here")
		else:
			check(false, "client never glided")
		if await wait_for(func(): return sync.count("winched") > 0, 40.0):
			await seconds(0.5)
			var wp = net.player_for_peer(sync.received("winched")[0][0])
			check(wp != null and ship.is_aboard(wp) and not wp.gliding, "the client rode the winch line up to the deck (host view)")
		else:
			check(false, "client never rode the winch line")
	# Sleeping: one player in a hammock while others are aboard skips nothing.
	var hammock = null
	for st in get_nodes_in_group("interactable"):
		if st.get("kind") == "sleep":
			hammock = st
	if hammock:
		# The hammock works from dusk only (round 3 playtest, B11): evening here.
		var t_day: float = clock.time_of_day
		clock.time_of_day = 21.0
		var t0: float = clock.time_of_day
		var d0: int = clock.day
		place(player, hammock.global_position + Vector3(0, 0.2, 0))
		await seconds(0.3)
		net.run_for_peer(1, func(): hammock.interact(player))  # as pressing E does
		check(clock.day == d0 and absf(clock.time_of_day - t0) < 0.5, "one sleeper of %d aboard: the night isn't skipped" % (clients + 1))
		check(net.sleepers.has(1), "host is counted as sleeping")
		place(player, deck(Vector3(-3.5, 8.3, 2.0)))
		await seconds(0.5)
		check(not net.sleepers.has(1), "walking away from the hammock gets you up")
		clock.time_of_day = 10.0
		net.run_for_peer(1, func(): hammock.interact(player))
		check(not net.sleepers.has(1) and clock.day == d0, "in the daytime the hammock only says 'not sleepy yet'")
		clock.time_of_day = t_day
	# Everyone aboard, then fly.
	await wait_for(func(): return sync.count("ready_voyage") == clients, 30.0)
	place(player, deck(Vector3(-3.5, 8.3, 2.0)))
	await seconds(0.6)
	var aboard := 0
	for p in get_nodes_in_group("player"):
		if ship.is_aboard(p):
			aboard += 1
	check(aboard == clients + 1, "all %d players aboard before take-off (%d)" % [clients + 1, aboard])
	var target = null
	for a in ship.anchors():
		if a != ship.current_anchor and a.is_reachable() and (target == null
				or a.global_position.distance_to(ship.global_position) < target.global_position.distance_to(ship.global_position)):
			target = a
	ship.cruise_speed = 120.0  # a short flight for the test
	var start_ship: Vector3 = ship.global_position
	ship.travel_to(target)
	check(ship.traveling and player.riding, "voyage to %s started, host rides" % target.island_name)
	sync.send("voyage", target.island_id)
	check(await wait_for(func() -> bool: return ship.get_node("LaunchFeel").airborne, 3), "host sees autopilot launch")
	await seconds(5.2)
	var state: Dictionary = net._get_ship_state(true)
	check(state.get("launch_elapsed",0.0) >= 5 and not net._get_ship_state().has("launch_elapsed"),"only a joining player gets the launch phase")
	sync.send("join_stage",state)
	await wait_for(func(): return not ship.traveling, 90.0)
	check(ship.global_position.distance_to(target.global_position) < 0.1 and start_ship.distance_to(target.global_position) > 10.0, "ship arrived")
	check(not player.riding and ship.is_aboard(player), "host back on its feet, on the deck")
	await seconds(1.0)
	sync.send("landed", player.global_position)
	await wait_for(func(): return sync.count("landed_at") == clients, 20.0)
	await seconds(0.3)
	for r in sync.received("landed_at"):
		var p = net.player_for_peer(r[0])
		check(p != null and ship.is_aboard(p), "client %s is on the deck after the voyage (host view)" % r[0])
		check(p != null and p.global_position.distance_to(r[1]) < 0.5,
			"client %s at the same spot on both machines (off by %.2f m)" % [r[0], p.global_position.distance_to(r[1]) if p else -1.0])
	await host_helm_check()
	# A released patient stays in the world as wildlife, so every crewmate sees it go home.
	var freed = root.get_node("Wildlife").add_released("puffin", "res://scenes/props/injured_puffin.tscn", player.global_position + Vector3(2, 0, 2))
	check(freed != null and freed.is_in_group("wildlife"), "a released puffin rejoins the wildlife")
	sync.send("freed", player.global_position + Vector3(2, 0, 2))
	await host_living_check()
	await host_restore_check()
	await host_forage_check()
	await host_natures_check()
	await host_release_check()
	await host_upgrade_check()
	await host_livery_check()
	await host_content_check()
	await host_visit()
	await host_every_day()
	await wait_for(func(): return sync.count("done") == clients, 20.0)
	# Crew names, chat and emotes (sent by each client before "done").
	var social = root.get_node("Social")
	for i in range(1, clients + 1):
		var want := "Crewmate%d" % i
		check(social.profiles.values().any(func(p): return p.get("name") == want), "%s's chosen name reached the host" % want)
		check(chats.any(func(c): return c[2] == "hello from %d" % i and c[1] == want), "chat from client %d arrived with its name" % i)
	check(emotes.size() >= clients, "emotes from every client arrived (%d)" % emotes.size())
	var tagged := false
	for p in get_nodes_in_group("player"):
		var t = p.get_node_or_null("NetTag")
		if t and str(t.text).begins_with("Crewmate"):
			tagged = true
	check(tagged, "name tags show the chosen names")
	sync.send("bye")
	var saves = root.get_node("SaveGame")
	saves.save()
	check(saves.has_save(), "the host saves")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.save_path))
	var gone := await wait_for(func(): return net.player_count() == 1, 20.0)
	check(gone, "players who leave are removed (%d left)" % net.player_count())

# --- Client --------------------------------------------------------------------

func run_client():
	await seconds(1.0)  # let the host open its port
	check(net.join("127.0.0.1", port) == OK, "joining the host")
	var joined := await wait_for(func(): return net.is_online() and net.local_player() != null and net.local_player().name != "Player", 30.0)
	check(joined, "connected, own player spawned (id %d)" % net.local_peer_id())
	if not joined:
		return
	player = net.local_player()
	sync.send("spawned")
	check(not net.is_host(), "is a client")
	var count_ok := await wait_for(func(): return net.player_count() == clients_total(), 30.0)
	check(count_ok, "sees all %d players (%d)" % [clients_total(), net.player_count()])
	check(ship.is_aboard(player), "spawned on the ship's deck")
	var host_player = net.player_for_peer(1)
	check(host_player != null and host_player.name == "Player" and not host_player.is_multiplayer_authority(), "the scene's Player is the host's copy here")
	# Sounds (footsteps, splashes, music context) follow our own player, not the host's copy.
	var audio = root.get_node_or_null("Audio")
	if audio:
		var hooked := await wait_for(func(): return audio.get("_player") == player, 3.0)
		check(hooked, "sounds follow this machine's player")
	var goals = load("res://scripts/world/goals.gd")
	check(goals._me(self) == player, "objective helpers use this machine's player")

	# The host's movement and clock reach us.
	await wait_for(func(): return sync.count("host_at") > 0 and sync.count("clock") > 0, 30.0)
	await seconds(0.5)
	var host_at: Vector3 = sync.received("host_at")[0][1]
	# A friend who joined last can get the host's first position updates a
	# moment later (seen with 3 clients on one machine): allow a few seconds.
	await wait_for(func(): return host_player.global_position.distance_to(host_at) < 0.5, 4.0)
	check(host_player.global_position.distance_to(host_at) < 0.5, "host's movement shows up here (off by %.2f m)" % host_player.global_position.distance_to(host_at))
	var host_time: float = sync.received("clock")[0][1]
	check(absf(clock.time_of_day - host_time) < 0.2, "host's clock reached us (%.2f vs %.2f)" % [clock.time_of_day, host_time])
	var before: float = clock.time_of_day
	await seconds(0.6)
	check(clock.time_of_day >= before, "clock keeps following the host")

	# Move somewhere; the host should see it.
	place(player, deck(Vector3(-2.0 + index, 8.3, -2.0)))
	await seconds(0.3)
	sync.send("moved", player.global_position)
	await client_guide_check()
	# The host's puffin walks about; we see it move.
	await wait_for(func(): return sync.count("walk_start") > 0, 30.0)
	var pf = puffin()
	var p0: Vector3 = pf.global_position if pf else Vector3.ZERO
	await wait_for(func(): return sync.count("puffin_at") > 0, 30.0)
	await seconds(0.5)
	var host_pf: Vector3 = sync.received("puffin_at")[0][1]
	check(pf != null and pf.global_position.distance_to(p0) > 1.0, "the host's puffin walks here too (%.1f m)" % (pf.global_position.distance_to(p0) if pf else -1.0))
	check(pf != null and pf.global_position.distance_to(host_pf) < 0.3, "and stands where the host has it (off by %.2f m)" % (pf.global_position.distance_to(host_pf) if pf else -1.0))
	check(pf != null and pf.is_loose() and not pf.get_node("Basket").visible, "it's loose here (no basket)")
	var wild_here: int = get_nodes_in_group("wildlife").size()
	check(wild_here >= 10, "the island's wild animals show up here too (%d)" % wild_here)
	check(get_nodes_in_group("wildlife").all(func(w): return w.has_meta("net_id") and not w.is_in_group("creature")), "they come from the host's list")
	check(root.get_node("Archive").discovered_count() > 0, "discoveries reach clients (%d)" % root.get_node("Archive").discovered_count())
	sync.send("saw_walk")
	await wait_for(func(): return sync.count("checked_moved") > 0, 30.0)

	# Name tags tell players apart.
	var host_tag = host_player.get_node_or_null("NetTag")
	var host_name: String = root.get_node("Social").display_name(1)
	check(host_tag != null and host_tag.visible and host_tag.text == host_name, "host's player has a name tag here ('%s')" % host_name)
	check(player.get_node_or_null("NetTag") == null or not player.get_node("NetTag").visible, "no name tag over our own head")

	# Client 1: carry the puffin aboard, talk to the archivist, change a setting.
	if index == 1:
		await carry_puffin()
		await talk_and_set()
	# Client 2: hold the puffin still while client 1 gives it first aid.
	if index == 2:
		await help_first_aid()

	# Back on deck and fly along.
	place(player, deck(Vector3(-2.0 + index, 8.3, -3.0)))
	await seconds(0.4)
	sync.send("ready_voyage")
	if not await wait_for(func(): return sync.count("voyage") > 0, 60.0):
		check(false, "voyage never started")
		return
	await wait_for(func(): return ship.traveling, 10.0)
	check(ship.traveling and player.riding, "riding along on our machine")
	check(await wait_for(func() -> bool: return ship.get_node("LaunchFeel").airborne, 3), "client sees autopilot launch")
	# Walk across the deck while flying (client 1 only; the others stand).
	var start_local: Vector3 = ship.to_local(player.global_position)
	var stayed := true
	var dir: Vector3 = -ship.global_basis.x.normalized()  # towards port, away from the others
	player.camera_pivot.global_rotation.y = atan2(-dir.x, -dir.z)
	if index == 1:
		Input.action_press("move_forward")
	var worst := ""
	for i in 20:
		await seconds(0.1)
		if i == 10:
			Input.action_release("move_forward")
		if not on_deck(player):
			stayed = false
			worst = str(ship.to_local(player.global_position))
	Input.action_release("move_forward")
	var walked: float = ship.to_local(player.global_position).distance_to(start_local)
	check(stayed, "stayed on the deck during the voyage %s" % worst)
	if index == 1:
		check(walked > 2.0, "walked %.1f m across the deck mid-flight" % walked)
	var host_rel: Vector3 = ship.to_local(host_player.global_position)
	check(on_deck(host_player), "host's player rides on our deck too (ship-local %s)" % host_rel)
	# Exercise the initial snapshot path on a peer that missed the start.
	if await wait_for(func() -> bool: return sync.count("join_stage") > 0,12):
		var fx: Node = ship.get_node("LaunchFeel")
		fx.airborne = false
		fx.drive = 0.0
		ship.traveling = false
		net._set_ship_state(sync.received("join_stage")[0][1])
		await frames(2)
		check(ship.traveling and fx.drive == 1 and not fx.lines[0].visible and not fx.burner.playing,"join in cruise without replaying the launch")
	else:
		check(false,"no join snapshot")
	await wait_for(func(): return sync.count("landed") > 0, 90.0)
	await seconds(0.5)
	check(not ship.traveling and not player.riding, "voyage over, riding stopped")
	check(msgs.any(func(m): return "lifts off" in m), "the crew-wide take-off message reached us")
	check(not msgs.any(func(m): return "You lie down" in m), "the host's own hammock message stayed on the host")
	check(ship.is_aboard(player), "on the deck after the voyage")
	var host_landed: Vector3 = sync.received("landed")[0][1]
	check(host_player.global_position.distance_to(host_landed) < 0.5, "host at the same spot on both machines (off by %.2f m)" % host_player.global_position.distance_to(host_landed))
	sync.send("landed_at", player.global_position)
	var saves = root.get_node("SaveGame")
	saves.save()
	check(not saves.has_save(), "a client never writes a save")
	await client_helm_check()
	# Name, look, chat and an emote.
	var social = root.get_node("Social")
	social.set_my_name("Crewmate%d" % index)
	social.set_my_look("coat", index)
	social.set_my_look("hat", index % 4)
	await seconds(0.8)
	social.send_chat("hello from %d" % index)
	social.send_emote("wave")
	var echoed := await wait_for(func(): return chats.any(func(c): return c[2] == "hello from %d" % index), 10.0)
	check(echoed, "our chat line came back through the host")
	check(chats.any(func(c): return c[2] == "hello from %d" % index and c[1] == "Crewmate%d" % index), "with our new name")
	check(social.profiles.has(1), "we know the host's profile (%s)" % social.display_name(1))
	await wait_for(func(): return emotes.any(func(e): return e[0] == net.local_peer_id()), 5.0)
	check(player.get_node_or_null("EmoteBubble") != null, "our emote bubble shows over our head")
	var model = player.get_node_or_null("Visual/Model")
	check(model == null or not model.has_method("current_emote") or model.current_emote() == "wave", "our character waves (%s)" % (model.current_emote() if model and model.has_method("current_emote") else "no model"))
	await wait_for(func(): return sync.count("freed") > 0, 30.0)
	if sync.count("freed") > 0:
		var at: Vector3 = sync.received("freed")[0][1]
		var seen := await wait_for(func(): return get_nodes_in_group("wildlife").any(func(w): return w.species_id == "puffin" and (w as Node3D).global_position.distance_to(at) < 6.0), 10.0)
		check(seen, "we see the released puffin heading home")
	await client_living_check()
	await client_restore_check()
	await client_forage_check()
	await client_natures_check()
	await client_release_check()
	await client_upgrade_check()
	await client_livery_check()
	await client_content_check()
	await client_visit()
	await client_every_day()
	await seconds(1.0)
	sync.send("done")
	# Stay until the host has checked everyone's name and chat.
	await wait_for(func(): return sync.count("bye") > 0, 40.0)
	await seconds(0.5)

## Flying by hand: client 1 takes the helm and flies the host's ship.
func host_helm_check():
	var flight = ship.get_node("Flight")
	var before: Vector3 = ship.global_position
	sync.send("landed_checked")
	if not await wait_for(func(): return sync.count("flew") > 0, 40.0):
		check(false, "client pilot never flew")
	var pilot: int = sync.received("flew")[0][0]
	check(flight.free_flight and ship.current_anchor == null, "a client at the helm casts the host's ship off")
	check(ship.global_position.distance_to(before) > 10.0, "the client's controls move the host's ship (%.1f m)" % ship.global_position.distance_to(before))
	check(ship.get_node("LaunchFeel").airborne, "host sees hand launch")
	check(flight.pilot_peer == pilot or sync.count("left_helm") > 0, "the client is the pilot on the host")
	check(ship.get_node("Helm").get_prompt().contains("at the helm"), "others see who is at the helm: " + ship.get_node("Helm").get_prompt())
	await wait_for(func(): return sync.count("left_helm") > 0, 20.0)
	await wait_for(func(): return flight.pilot_peer == 0, 5.0)
	check(flight.pilot_peer == 0, "the client let go of the helm")
	# Salvage: a crate floats by; client 1 reels it in at the winch.
	var sky = scene.get_node("Sky")
	if await wait_for(func(): return sync.count("want_crate") > 0, 20.0):
		var supplies_before: int = root.get_node("Progress").supplies
		sky._spawn_crate(ship.to_global(Vector3(15, 12, 5)))
		await seconds(0.5)
		sync.send("crate_ready")
		var got := await wait_for(func(): return root.get_node("Progress").supplies > supplies_before, 15.0)
		check(net.player_for_peer(pilot).get_node("Visual/Model").motion.gesture == "crank", "host saw pilot reach for crank")
		check(got, "a client's winch reels salvage in on the host (+%d supplies)" % (root.get_node("Progress").supplies - supplies_before))
	# Put her back on her anchor for the rest of the test.
	var a: Node3D = flight.nearest_anchor(true)
	ship.place_at(a)
	await seconds(0.6)
	sync.send("helm_done")


func client_helm_check():
	var flight = ship.get_node("Flight")
	var helm = ship.get_node("HelmControl")
	await wait_for(func(): return sync.count("landed_checked") > 0, 30.0)
	if index == 1:
		# Round 3 playtest (B3): an E from far below the wheel is refused by the host.
		var wheel: Node3D = ship.get_node("Helm")
		place(player, wheel.global_position + Vector3.DOWN * 7.0)
		await seconds(0.3)
		net.request_interact(wheel)
		await seconds(0.8)
		check(not helm.piloting and flight.pilot_peer == 0, "an E from 7 m below the helm doesn't take it (host refuses)")
		await face_and_press(wheel)
		var on := await wait_for(func(): return helm.piloting, 5.0)
		check(on, "E at the helm makes us the pilot (decided by the host)")
		check(on and helm.camera.current, "our chase camera is on")
		var start: Vector3 = ship.global_position
		helm.test_controls(3, 0.3, 1.0)
		var moved := await wait_for(func(): return ship.global_position.distance_to(start) > 15.0, 12.0)
		check(moved, "our helm moves the ship (host-simulated, %.1f m)" % ship.global_position.distance_to(start))
		check(flight.free_flight, "free flight reached us")
		check(ship.get_node("LaunchFeel").airborne,"client sees hand launch")
		check(on_deck(player), "we stay at the wheel while flying")
		# Round 7: near an island the helm says what docking needs.
		helm._update_hud()
		check(helm._dock.visible and String(helm._dock.text).to_lower().contains("dock"), "our helm says what docking needs: '%s'" % helm._dock.text)
		sync.send("flew", ship.global_position)
		helm.test_controls(0, 0.0, 0.0)
		await seconds(0.5)
		await press("ui_release_mouse")
		var off := await wait_for(func(): return not helm.piloting and flight.pilot_peer == 0, 5.0)
		check(off and player.camera.current, "leaving the helm gives our camera back")
		sync.send("left_helm")
		var sky = scene.get_node("Sky")
		check(sky.crates().size() > 0, "we see the host's salvage crates (%d)" % sky.crates().size())
		sync.send("want_crate")
		await wait_for(func(): return sync.count("crate_ready") > 0, 20.0)
		var prog = root.get_node("Progress")
		var before: int = prog.supplies
		await face_and_press(ship.get_node("Winch"))
		var got := await wait_for(func(): return prog.supplies > before, 10.0)
		check(player.get_node("Visual/Model").motion.gesture == "crank", "client saw validated crank gesture")
		check(got, "our winch press reels the crate in (supplies synced: %d -> %d)" % [before, prog.supplies])
	else:
		var stayed := true
		var worst := ""
		var end := Time.get_ticks_msec() + 30000
		while sync.count("left_helm") == 0 and Time.get_ticks_msec() < end:
			await seconds(0.1)
			if not on_deck(player):
				stayed = false
				worst = "%s barrier '%s'" % [str(ship.to_local(player.global_position)), flight.barrier_sea]
		check(stayed, "we stay on the deck while a crewmate flies %s" % worst)
		check(not helm.piloting, "only one pilot at a time")
		# Round 7 (video 4:22): in flight the chest doors are shut; E on them
		# (through the host) tells us how to get off.
		var gw = ship.get_node("Gangway")
		var shut := await wait_for(func(): return float(gw.doors_open()) < 0.05, 8.0)
		check(shut, "client %d: the chest doors shut while she flies" % index)
		var notice: Node3D = ship.get_node_or_null("ChestDoors/Notice1")
		if shut and notice:
			place(player, ship.to_global(Vector3(0.0, 8.3, -18.4)))
			await seconds(0.4)
			var said: Array[String] = []
			var hear := func(t: String) -> void: said.append(t)
			var ev: Node = root.get_node("Events")
			ev.message.connect(hear)
			check(notice.can_interact(player) and notice.get_prompt().contains("shut"), "client %d: the shut doors say so ('%s')" % [index, notice.get_prompt()])
			net.request_interact(notice)
			var told := await wait_for(func(): return said.any(func(t): return t.contains("stay shut")), 6.0)
			check(told, "client %d: E on the shut doors tells us how to get off (via the host)" % index)
			ev.message.disconnect(hear)
			place(player, ship.to_global(Vector3(-2.0, 8.3, 4.0)))
	await wait_for(func(): return sync.count("helm_done") > 0, 30.0)
	await seconds(0.5)


## On the ship's deck: inside the Aboard box sideways, feet near the deck.
## (Measured in ship space, so it doesn't matter when the ship last moved.)
## The guided opening: the host's Archivist Wren walks; clients see a copy
## where the host has her, and the ship's own Wren is hidden meanwhile.
func host_guide_check():
	var tut = root.get_node("Tutorial")
	tut.play_time = 100.0  # past the new-game hello: she comes to the host's player
	tut.guide_enabled = true
	var have := await wait_for(func(): return tut.guide() != null, 5.0)
	check(have, "Wren the guide starts on the host")
	if not have:
		tut.guide_enabled = false
		return
	# Round 5 video review: no free discoveries while she leads.
	check(tut.discovery_held("herring_gull") and tut.discovery_held("puffin"), "nothing is discovered while Wren leads (host decides)")
	await seconds(2.0)
	sync.send("guide_at", tut.guide().global_position)
	await wait_for(func(): return sync.count("saw_guide") == clients, 30.0)
	check(sync.count("saw_guide") == clients, "every client saw the guide")
	tut.dismiss_guide()
	tut.guide_enabled = false
	await frames(3)
	check(tut.guide() == null and ship.get_node("Archivist").visible, "guide gone on the host, ship's Wren back")
	sync.send("guide_gone")
	await wait_for(func(): return sync.count("saw_guide_gone") == clients, 30.0)
	host_sight_per_player_check()


## Round 5 video review: the sighting timer is kept per player, so two
## players looking at one animal don't make it count double.
func host_sight_per_player_check():
	var wild = root.get_node("Wildlife")
	var players: Array = get_nodes_in_group("player")
	var animal: Node3D = null
	for w in get_nodes_in_group("wildlife"):
		if w.is_loose():
			animal = w
			break
	if animal == null or players.size() < 2:
		check(false, "a wild animal and two players to test sighting with")
		return
	var two: Array = players.slice(0, 2)
	var keep: Array = two.map(func(p): return [p.global_position, p.look_yaw, p.busy])
	var sides := [Vector3(0, 0, 4), Vector3(4, 0, 0), Vector3(-4, 0, 0), Vector3(0, 0, -4), Vector3(3, 0, 3), Vector3(-3, 0, -3)]
	var placed := 0
	for p in two:
		for side in sides.slice(placed * 3) + sides:
			p.global_position = animal.global_position + side + Vector3.UP * 0.6
			var d: Vector3 = animal.global_position - p.global_position
			p.look_yaw = atan2(-d.x, -d.z)
			p.busy = false
			if wild._in_view(p, animal):
				break
		placed += 1
	wild._seen_t.clear()
	wild._watch(0.25)
	var iid := animal.get_instance_id()
	var keys: Array = wild._seen_t.keys().filter(func(k): return str(k).ends_with(":%d" % iid))
	var each_ok: bool = keys.all(func(k): return absf(float(wild._seen_t[k]) - 0.25) < 0.001)
	check(keys.size() == 2 and each_ok, "two players looking at one animal each count their own time (%s)" % [keys.map(func(k): return [k, wild._seen_t[k]])])
	for i in two.size():
		two[i].global_position = keep[i][0]
		two[i].look_yaw = keep[i][1]
		two[i].busy = keep[i][2]


func client_guide_check():
	# Round 3 playtest (B6): a client never runs a Wren of its own, even with
	# the guide switched on here, and one started while still offline goes.
	var tut = root.get_node("Tutorial")
	tut.guide_enabled = true
	await wait_for(func(): return sync.count("guide_at") > 0, 40.0)
	await seconds(0.6)
	var own_guides := get_nodes_in_group("wren_guide").filter(func(n): return not n.puppet)
	check(own_guides.is_empty(), "no Wren of our own on a client (%d)" % own_guides.size())
	var stray: Node3D = load("res://scripts/npc/wren_guide.gd").new()
	stray.name = "StrayWren"
	scene.add_child(stray)
	var stray_id := stray.get_instance_id()
	var dropped := await wait_for(func(): return not is_instance_id_valid(stray_id) or instance_from_id(stray_id).is_queued_for_deletion(), 3.0)
	check(dropped, "a Wren started before joining is dropped once we're a client")
	await frames(3)
	tut.guide_enabled = false
	var host_at: Vector3 = sync.received("guide_at")[0][1]
	var g = root.get_node("Tutorial").guide()
	check(g != null and g.puppet, "the host's guide Wren shows up here")
	check(g != null and g.global_position.distance_to(host_at) < 3.0, "and walks where the host has her (off by %.2f m)" % (g.global_position.distance_to(host_at) if g else -1.0))
	check(not ship.get_node("Archivist").visible, "the ship's Wren is hidden here too while the guide walks")
	sync.send("saw_guide")
	await wait_for(func(): return sync.count("guide_gone") > 0, 40.0)
	var gone := await wait_for(func(): return root.get_node("Tutorial").guide() == null, 5.0)
	check(gone, "the guide is gone here once the host dismisses her")
	await frames(3)
	check(ship.get_node("Archivist").visible, "and the ship's Wren is back here")
	sync.send("saw_guide_gone")


func on_deck(p: Node3D) -> bool:
	var l: Vector3 = ship.to_local(p.global_position)
	return absf(l.x) < 8.5 and l.z > -22.0 and l.z < 58.0 and l.y > 7.4 and l.y < 10.0

func clients_total() -> int:
	return clients + 1

func carry_puffin():
	var c = puffin()
	check(c != null and c.has_meta("net_id"), "puffin here is the host's copy")
	if c == null:
		return
	Input.action_press("crouch")
	place(player, c.global_position + Vector3(0, 0.3, 1.4), 0.0)
	await seconds(0.5)
	check(player.crouching, "crouching (C) before sneaking up")
	sync.send("crouching")
	await seconds(0.4)
	await press("interact")
	# Injury cases: E on a hurt animal starts its first aid; the host decides,
	# the game opens only here (for us).
	var aiding := await wait_for(func(): return c.in_aid and c.field_aid.open_ui() != null, 5.0)
	check(aiding and c.field_aid.user_peer == net.local_peer_id(),
		"E on the hurt puffin: the host started our first aid (%s), its game opened here" % c.injury)
	check(player.carried == null and not c.is_loose(), "not carried yet, and it holds still during the first aid")
	var CC = load("res://scripts/care/care_closeup.gd")
	var cc = CC.current(self)
	check(cc != null and cc.camera().current and cc.player == player, "the close shot on the puffin opened here, for our own player")
	sync.send("aid_open")
	if clients >= 2:
		# Client 2 comes over and holds it still; finish once it says so.
		await wait_for(func(): return sync.count("helping") > 0, 25.0)
		var helped := await wait_for(func(): return c.field_aid.helper_peer != 0, 5.0)
		check(helped and c.field_aid.ease_now() >= 0.4, "another player holds it still: easier for us (ease %.2f)" % c.field_aid.ease_now())
	# Let the host look at the first aid before it ends.
	await wait_for(func(): return sync.count("aid_seen") > 0, 10.0)
	if aiding and c.field_aid.open_ui() != null:
		c.field_aid.open_ui().simulate(0.85)
	Input.action_release("crouch")
	var got := await wait_for(func(): return player.carried == c and c.carrier == player, 5.0)
	check(got, "picked up the puffin (the host agreed)")
	check(c.aided and absf(c.aid_score - 0.85) < 0.02, "our first aid result reached the host (score %.2f)" % c.aid_score)
	check(c.get_parent() == player.carry_point, "puffin in our hands")
	var back := await wait_for(func(): return CC.current(self) == null and player.camera.current, 3.0)
	check(back, "the close shot blended back to our own camera")
	await seconds(0.3)
	sync.send("carrying", load("res://scripts/world/goals.gd").current(self))
	await seconds(0.5)
	# Onto the deck and put it down.
	place(player, deck(Vector3(-2.0, 8.3, 0.0)), ship.global_rotation.y + PI / 2)
	await seconds(0.6)
	await press("interact")
	var down := await wait_for(func(): return player.carried == null and c.carrier == null, 5.0)
	check(down, "put the puffin down")
	check(c.get_node("Animal").has_meta("_fx_pos_tween"),"client sees patient ease down from the hands")
	await seconds(0.4)
	check(c.get_parent() == ship and ship.is_aboard_point(c.global_position), "put down aboard: puffin is parented to the ship here too")
	sync.send("put_down")
	# Toss a treat: the host makes it, and it shows up here.
	await press("toss")
	var tossed := await wait_for(func(): return get_nodes_in_group("treat").size() > 0, 5.0)
	check(tossed, "our toss went to the host and the treat shows up here")
	sync.send("tossed")

## Another player's first aid: we see it, it doesn't open here, and our E
## holds the animal still (the host makes the game easier for them).
func help_first_aid():
	if not await wait_for(func(): return sync.count("aid_open") > 0, 60.0):
		check(false, "never saw client 1 start the first aid")
		return
	var c = puffin()
	var seen := await wait_for(func(): return c != null and c.in_aid, 5.0)
	check(seen and c.field_aid.open_ui() == null and c.field_aid.user_peer != net.local_peer_id(),
		"others see the first aid, but its game doesn't open here")
	if not seen:
		return
	place(player, c.global_position + Vector3(1.3, 0.3, 0.0))
	await seconds(0.3)
	player.get_node("Visual").look_at(Vector3(c.global_position.x, player.global_position.y, c.global_position.z), Vector3.UP)
	await seconds(0.4)
	check(str(player._prompt).contains("Hold"), "our prompt offers to hold it still ('%s')" % player._prompt)
	await press("interact")
	var holding := await wait_for(func(): return c.field_aid.helper_peer == net.local_peer_id(), 5.0)
	check(holding, "our E holds it still for them (the host agreed)")
	await seconds(0.2)
	check(player.has_meta("care_pose") and str(player.get_meta("care_pose").pose) == "kneel"
		and load("res://scripts/care/care_closeup.gd").current(self) == null,
		"holding it still: we kneel too, without a close shot of our own")
	sync.send("helping")
	var carried_by := [null]
	var done := await wait_for(func():
		if c.carrier != null:
			carried_by[0] = c.carrier
		return c.aided and not c.in_aid and carried_by[0] != null, 30.0)
	check(done and c.field_aid.helper_peer == 0 and carried_by[0] != player, "the first aid is done here too: it went into client 1's hands")
	check(str(c.injury) != "" and c.aided, "the puffin's case (%s) and first aid reached us" % c.injury)


func talk_and_set():
	var Ev = root.get_node("Events")
	var heard: Array = []
	Ev.dialogue_requested.connect(func(sp, _l): heard.append(sp))
	var archivist = ship.get_node("Archivist")
	var to: Vector3 = archivist.global_position - ship.global_basis.x * 1.2
	to.y = archivist.global_position.y + 0.2
	place(player, to, 0.0)
	player.get_node("Visual").look_at(Vector3(archivist.global_position.x, player.global_position.y, archivist.global_position.z), Vector3.UP)
	await seconds(0.5)
	await press("interact")
	var got := await wait_for(func(): return not heard.is_empty(), 5.0)
	check(got and Ev.ui_open, "talking to the archivist opens the dialogue here (%s)" % [heard])
	var n := 0
	while Ev.ui_open and n < 20:
		await press("interact"); n += 1
	sync.send("talked")
	var e = null
	for en in get_nodes_in_group("enclosure"):
		if en.settings.nook != "burrow":
			e = en
			break
	e.set_option("nook", "burrow")
	check(e.settings.nook != "burrow", "client doesn't change the enclosure itself")
	var synced := await wait_for(func(): return e.settings.nook == "burrow", 5.0)
	check(synced, "enclosure setting changed by the host and synced back")
	# Round 7 pen dressing: worked out here from the synced settings and patient.
	var dress = e.get_node_or_null("PenDressing")
	var dressed := await wait_for(func(): return dress != null and dress.nook_kind == "burrow", 3.0)
	var pat = e.patient()
	var want_ground: String = load("res://scripts/data/pen_habitats_db.gd").ground_for(str(pat.species_id) if pat else "")
	check(dressed and dress.ground_kind == want_ground and dress.get_node_or_null("Nook") != null,
		"client: the pen dresses itself for the burrow (%s ground)" % (dress.ground_kind if dress else "?"))
	sync.send("option", str(scene.get_path_to(e)))
	await carry_food()


## Hands-on care: take food at a pen's pantry crate and put it in the bowl.
func carry_food():
	var pen = ship.get_node("EnclosureA")
	var crate = pen.get_node("FoodCrate")
	var bowl = pen.get_node("FeedingBowl")
	var hud = scene.get_node("HUD")
	await face_and_press(crate)
	var opened := await wait_for(func(): return hud._options_panel.visible, 5.0)
	check(opened, "pantry crate's food picker opened here (routed by the host)")
	hud.close_options()
	crate.picker_choose("food", "berries")
	var got := await wait_for(func(): return player.carried != null and str(player.carried.get("kind")) == "food", 5.0)
	check(got, "the host put food in our hands (synced care item)")
	await face_and_press(bowl)
	var in_bowl := await wait_for(func(): return pen.settings.food == "berries" and player.carried == null, 5.0)
	check(in_bowl, "our food went into the bowl: the host changed the pen's food")
	sync.send("food", str(scene.get_path_to(pen)))
	await treat_puffin()


## The treatment table: our mini-game opens here, our result goes to the host.
func treat_puffin():
	var c = puffin()
	var table = ship.get_node("TreatTableHead")
	await face_and_press(c)
	var got := await wait_for(func(): return player.carried == c, 5.0)
	check(got, "picked the puffin up again")
	await face_and_press(table)
	var opened := await wait_for(func(): return table.open_ui() != null, 5.0)
	check(opened and table.user_peer == net.local_peer_id(), "treatment mini-game opened here, for us")
	var table_goal: String = load("res://scripts/world/goals.gd").current(self)
	check(table_goal.contains("being treated"), "the goal line says it is being treated ('%s')" % table_goal)
	if opened:
		table.open_ui().simulate(0.8)
	var done := await wait_for(func(): return c.treatments == 1 and not c.in_treatment, 5.0)
	check(done and absf(c.treat_bonus - 0.2) < 0.01, "our result reached the host (bonus %.2f)" % c.treat_bonus)
	await wait_for(func(): return player.carried == c, 5.0)
	place(player, deck(Vector3(-2.0, 8.3, 0.0)), ship.global_rotation.y + PI / 2)
	await seconds(0.5)
	await press("interact")
	await wait_for(func(): return player.carried == null, 5.0)
	sync.send("treated")
	await glide_and_winch()


## Open the glider high over the beach, then ride the winch line up.
func glide_and_winch():
	place(player, Vector3(-20, 40, 0))
	await seconds(0.3)
	Input.action_press("jump")
	var opened := await wait_for(func(): return player.gliding, 3.0)
	check(opened, "our glider opened (holding jump while falling)")
	sync.send("gliding")
	await seconds(1.2)
	check(player.gliding and player.velocity.y > -3.5, "still gliding slowly")
	Input.action_release("jump")
	await seconds(0.3)
	check(not player.gliding, "letting go of jump folds it")
	var line = ship.get_node("WinchLine")
	var end: Vector3 = line.end_position()
	var out: Vector3 = line.outward()
	place(player, Vector3(end.x, -1.0, end.z) + out * 1.3, atan2(out.x, out.z))
	await seconds(0.6)
	player.get_node("Visual").global_rotation = Vector3(0, atan2(out.x, out.z), 0)
	await seconds(0.2)
	await press("interact")
	var started := await wait_for(func(): return player.glider.on_line(), 5.0)
	check(started, "E at the hook: the host started our ride up the line")
	var up := await wait_for(func(): return not player.glider.on_line() and ship.is_aboard(player), 15.0)
	check(up, "hauled up onto the deck")
	await seconds(0.5)
	await climb_ladder()
	sync.send("winched")
	# Achievements are earned on our own machine, also for things the host ran.
	var ach = root.get_node("Achievements")
	var got_all := await wait_for(func(): return ach.is_unlocked("umbrella_weather") and ach.is_unlocked("up_the_rope") \
			and ach.is_unlocked("crewmates") and ach.sets.get("treatments", []).size() == 1, 5.0)
	check(got_all, "our achievements: glider %s, winch line %s, crewmates %s, treatment games %s" % [
		ach.is_unlocked("umbrella_weather"), ach.is_unlocked("up_the_rope"), ach.is_unlocked("crewmates"), ach.sets.get("treatments", [])])


## Round 6: swim to a boarding ladder and climb aboard (the host checks and
## starts the climb on our machine).
func climb_ladder():
	var ladder = ship.get_node("LadderPort" if index % 2 == 1 else "LadderStarboard")
	var foot: Node3D = ladder.get_node("Foot")
	var out: Vector3 = ladder.outward()
	var spot: Vector3 = foot.global_position + out * 1.2
	place(player, Vector3(spot.x, -1.0, spot.z), atan2(-out.x, -out.z) + PI)
	await seconds(0.6)
	var d: Vector3 = foot.global_position - player.global_position
	player.get_node("Visual").global_rotation = Vector3(0, atan2(-d.x, -d.z), 0)
	await seconds(0.2)
	check(player._focused == foot, "%s: 'E: Climb aboard' from the water (prompt '%s')" % [ladder.name, player._prompt])
	await press("interact")
	var started := await wait_for(func(): return player.glider.on_line(), 5.0)
	check(started, "E at the ladder: the host started our climb")
	var up := await wait_for(func(): return not player.glider.on_line() and ship.is_aboard(player), 12.0)
	check(up, "climbed the %s onto the deck" % ladder.name)
	await seconds(0.3)


func face_and_press(target: Node3D):
	# The pantry crate stands outside the pen's front glass (round 6): from the front.
	var to: Vector3 = target.global_position + ship.global_basis.z * (-1.2 if target.name == "FoodCrate" else 1.2)
	to.y = target.global_position.y + 0.3
	place(player, to, 0.0)
	player.get_node("Visual").look_at(Vector3(target.global_position.x, player.global_position.y, target.global_position.z), Vector3.UP)
	await seconds(0.4)
	await press("interact")


## Nights, happenings, cabins and friends (host side).
func host_living_check():
	var hap = root.get_node("Happenings")
	var keep = root.get_node("Keepsakes")
	var wl = root.get_node("Wildlife")
	hap.today = {"day": clock.day, "night": "cloudy", "event": "aurora", "sighting": {}, "prev_event": ""}
	net.push_now()
	sync.send("living")
	await wait_for(func(): return sync.count("lit") == clients, 30.0)
	await seconds(0.5)
	var first_peer := 0
	for r in sync.received("lit"):
		var p = net.player_for_peer(r[0])
		check(p != null and p.lantern_on, "client %s's lantern is lit here too" % r[0])
		if first_peer == 0 or r[1] == 1:
			first_peer = r[0]
	# Round 4, B7: the host knows when a client has a panel open and where its
	# camera looks, so field notes only come to players who are watching.
	await wait_for(func(): return sync.count("busy") == clients, 30.0)
	await seconds(0.5)
	for r in sync.received("busy"):
		var p = net.player_for_peer(r[0])
		check(p != null and bool(p.busy) and wl._busy(p), "client %s's open panel reached the host (no notes for them now)" % r[0])
		check(p != null and absf(angle_difference(float(p.look_yaw), float(r[1]))) < 0.06,
			"client %s's camera facing reached the host (%.2f / %.2f)" % [r[0], float(p.look_yaw) if p else 0.0, float(r[1])])
	sync.send("busy_seen")
	await wait_for(func(): return sync.count("cabin_changed") == clients, 30.0)
	await seconds(0.3)
	var cabins_seen := {}
	for r in sync.received("cabin_changed"):
		var info: Array = r[1]
		check(info[0] >= 0 and keep.touch(info[0], "blanket") == info[1], "client %s changed its own cabin's blanket on the host" % r[0])
		cabins_seen[info[0]] = true
	check(cabins_seen.size() == clients, "every client has a cabin of its own")
	# A friend (a released animal) greets client 1.
	var c1 = net.player_for_peer(first_peer)
	# Open deck between the cabins, where everyone just changed their blankets.
	var at: Vector3 = ship.to_global(Vector3(0, 8.1, 38.7))
	keep.on_release("puffin", at, c1, wl.island_at(at))
	keep.friends = [keep.friends[-1]]
	var made: Array = wl.spawn_friends(scene, keep.friends[0].island, at.y)
	var f = made[0] if made.size() > 0 else null
	if f:
		f.global_position = at
	var greeted := await wait_for(func(): return f != null and f.brain.state == f.brain.S.FOLLOW, 20.0)
	# It greets whoever is nearest first (they all stand close together).
	var who: int = f.brain._greet_target.get_multiplayer_authority() if greeted and f.brain._greet_target else 0
	check(greeted and who > 1, "a released friend walks over to a crewmate (%d) and says hello" % who)
	sync.send("friend_done", who)


## Nights, happenings, cabins and friends (client side).
func client_living_check():
	if not await wait_for(func(): return sync.count("living") > 0, 30.0):
		check(false, "the host never started the living-world check")
		return
	var hap = root.get_node("Happenings")
	var keep = root.get_node("Keepsakes")
	var got := await wait_for(func(): return hap.today.get("event", "") == "aurora", 5.0)
	check(got and hap.night_cloud(23.0) == 1.0, "today's happenings reached us (aurora, cloudy night)")
	await press("lantern")
	check(player.lantern_on and player.lantern.light.visible, "our lantern is lit")
	sync.send("lit", index)
	# A panel open and the camera turned: the host should see both (B7).
	root.get_node("Events").ui_open = true
	player.get_node("CameraPivot").global_rotation = Vector3(0, 1.0 + index * 0.3, 0)
	await seconds(0.5)
	sync.send("busy", player.look_yaw)
	await wait_for(func(): return sync.count("busy_seen") > 0, 30.0)
	root.get_node("Events").ui_open = false
	var me: String = keep.name_of(player)
	var has_cabin := await wait_for(func(): return keep.cabin_of(me) >= 0, 10.0)
	check(has_cabin, "we have a cabin ('%s')" % me)
	var i: int = keep.cabin_of(me)
	var cab = ship.get_node("CrewCabins/Cabin%d" % i)
	var plate: String = cab.get_node("NamePlate").text
	check(plate.begins_with(me), "its name plate shows our name here ('%s')" % plate)
	var bunk = cab.get_node("Bunk")
	place(player, cab.to_global(Vector3(-0.25, 0.1, -0.55)))
	await seconds(0.4)
	var before: int = keep.touch(i, "blanket")
	net.request_interact(bunk)
	var changed := await wait_for(func(): return keep.touch(i, "blanket") != before, 5.0)
	check(changed, "E on our bunk changed the blanket (through the host)")
	check(bunk.get_node_or_null("Look/Blanket") != null, "and we see the new blanket")
	sync.send("cabin_changed", [i, keep.touch(i, "blanket")])
	await wait_for(func(): return sync.count("friend_done") > 0, 40.0)
	var greeted_peer: int = sync.received("friend_done")[0][1] if sync.count("friend_done") > 0 else -1
	var hello_note := func(): return msgs.any(func(m): return "remembers you" in m or "say hello" in m)
	if greeted_peer == net.local_peer_id():
		check(await wait_for(hello_note, 5.0), "the friend greeted us and the hello note reached us")
	else:
		await seconds(1.0)
		check(not hello_note.call(), "someone else's hello note stayed with them")


## Mending islands and calming a legend (host side): a client carries
## wreckage to the salvage crate; a tangled legend calms only once everyone
## near it has come close.
func host_restore_check():
	var rest = root.get_node("Restoration")
	var built := await wait_for(func(): return scene.get_node_or_null("Restoration/Post_puffin_isle") != null, 15.0)
	check(built, "Puffin Isle's mending post is built")
	sync.send("restore")
	var hauled := await wait_for(func(): return int(rest.sites.puffin_beach.hauled) >= 1, 40.0)
	check(hauled, "client 1's wreckage reached the salvage crate (%d)" % int(rest.sites.puffin_beach.hauled))
	await wait_for(func(): return sync.count("restore_back") == clients, 30.0)
	# A legend caught fast, here on deck, for the calm check.
	var spot: Vector3 = deck(Vector3(0, 8.2, 25))
	var legend: Node3D = load("res://scenes/props/injured_hollowhorn.tscn").instantiate()
	scene.add_child(legend)
	legend.global_position = spot
	rest.legends.hollowhorn.stage = "tangled"
	place(player, deck(Vector3(-1.5, 8.2, 27)))
	sync.send("calm_far")
	await wait_for(func(): return sync.count("far") == clients, 20.0)
	await seconds(3.0)
	check(not rest.calm_open.get("hollowhorn", false), "with friends standing off, the legend stays upset (calm %.2f)" % float(rest.calm.get("hollowhorn", 0.0)))
	sync.send("calm_near")
	var calmed := await wait_for(func(): return rest.calm_open.get("hollowhorn", false), 20.0)
	check(calmed, "everyone close and still: it calms (calm %.2f)" % float(rest.calm.get("hollowhorn", 0.0)))
	sync.send("calm_checked")
	await wait_for(func(): return sync.count("calm_seen") == clients, 20.0)
	rest.legends.hollowhorn.stage = "dormant"
	rest.calm.erase("hollowhorn")
	rest.calm_open.erase("hollowhorn")
	legend.remove_from_group("creature")
	legend.queue_free()
	net.push_now()


## Mending islands and calming a legend (client side).
func client_restore_check():
	if not await wait_for(func(): return sync.count("restore") > 0, 60.0):
		check(false, "the host never started the restoration check")
		return
	var rest = root.get_node("Restoration")
	var built := await wait_for(func(): return scene.get_node_or_null("Restoration/Site_puffin_beach") != null and scene.get_node_or_null("Restoration/Post_puffin_isle") != null, 10.0)
	check(built, "the beach patch and mending post are built here too")
	var back: Vector3 = player.global_position
	if index == 1 and built:
		var pieces: Array = get_nodes_in_group("care_item").filter(func(i): return i.kind == "junk" and i.junk_site() == "puffin_beach")
		check(pieces.size() > 0, "we see the wreckage on the beach (%d)" % pieces.size())
		if pieces.size() > 0:
			var item: Node3D = pieces[0]
			place(player, item.global_position + Vector3(0, 0.4, 1.0))
			await seconds(0.4)
			net.request_interact(item)
			var holding := await wait_for(func(): return Held.of(player) != null and Held.of(player).get("kind") == "junk", 5.0)
			check(holding, "we picked up the %s" % item.describe())
			var post: Node3D = scene.get_node("Restoration/Post_puffin_isle")
			place(player, post.global_position + Vector3(0, 0.4, 1.6))
			await seconds(0.4)
			check(post.can_interact(player), "the salvage crate takes it")
			net.request_interact(post)
			var counted := await wait_for(func(): return int(rest.sites.puffin_beach.hauled) >= 1, 5.0)
			check(counted, "the crate count reached us (%d)" % int(rest.sites.puffin_beach.hauled))
			check(Held.of(player) == null, "hands empty again")
	place(player, back)
	sync.send("restore_back")
	await wait_for(func(): return sync.count("calm_far") > 0, 30.0)
	place(player, deck(Vector3(index * 1.2, 8.2, 25 - 16)))
	player.crouching = false
	sync.send("far")
	await wait_for(func(): return sync.count("calm_near") > 0, 30.0)
	place(player, deck(Vector3(index * 1.3, 8.2, 28)))
	await wait_for(func(): return sync.count("calm_checked") > 0, 30.0)
	check(rest.calm_open.get("hollowhorn", false), "we see the calm ring open too")
	sync.send("calm_seen")


## Natures and wild groups: a patient's nature and two wild puffins grooming
## each other look the same on every machine.
## Ship upgrades: client 1 orders a part at the workbench, the host takes the
## order (supplies paid, scaffolding on every machine), and at dawn Nell's
## finished part shows up for everyone.
func host_upgrade_check():
	var pr = root.get_node("Progress")
	pr.supplies = 30
	pr.reputation = 20
	if pr.is_built("map_room"):
		pr.built.erase("map_room")
	pr.order = ""
	pr.changed.emit()
	net.push_now()
	sync.send("upgrade_go")
	var got := await wait_for(func(): return pr.order == "map_room", 15.0)
	check(got, "a client's workbench order reached the host")
	check(pr.supplies == 30 - int(UpgradesDB.upgrade("map_room").supplies), "the host took the supplies for it")
	check(not pr.is_built("map_room"), "it isn't built straight away")
	net.push_now()
	await wait_for(func(): return sync.count("upgrade_ordered") == clients, 20.0)
	var clock = root.get_node("GameClock")
	pr.order_at = float(clock.day) * 24.0 + clock.time_of_day - 10.0
	clock.skip_to_hour(6.2)
	check(pr.is_built("map_room") and pr.order == "", "Nell finished it at dawn (host)")
	# A sea barrier crossed on the host goes away on every machine.
	if not pr.is_built("fog_lantern"):
		pr.build("fog_lantern")
	pr.mark_crossed("greenmantle")
	net.push_now()
	await wait_for(func(): return sync.count("upgrade_built") == clients, 20.0)


func client_upgrade_check():
	if not await wait_for(func(): return sync.count("upgrade_go") > 0, 60.0):
		check(false, "the host never started the upgrade check")
		return
	var pr = root.get_node("Progress")
	# Round 5: every machine builds the pens' glass colliders itself.
	var glass: Node = ship.get_node_or_null("EnclosureA/GlassWalls")
	check(glass != null and glass.get_child_count() > 10, "client %d: the pen glass is solid here too" % index)
	if index == 1:
		await wait_for(func(): return pr.supplies >= 30, 5.0)
		# Orders are only taken at the workbench.
		player.global_position = ship.to_global(Vector3(-6, 8.6, 44.0))
		player.velocity = Vector3.ZERO
		await seconds(0.5)
		pr.order_upgrade("map_room")
	var ordered := await wait_for(func(): return pr.order == "map_room", 15.0)
	check(ordered, "we see the map room on order")
	var site_ok := await wait_for(func():
		var s = ship.get_node_or_null("ShipParts/BuildSite")
		return s != null and s.get_meta("upgrade", "") == "map_room", 5.0)
	check(site_ok, "Nell's scaffolding shows on our ship")
	sync.send("upgrade_ordered", index)
	var built := await wait_for(func(): return pr.is_built("map_room") and pr.order == "", 30.0)
	check(built, "the finished map room reached us")
	var gone := await wait_for(func():
		var s = ship.get_node_or_null("ShipParts/BuildSite")
		return s == null or s.is_queued_for_deletion(), 5.0)
	check(gone, "the scaffolding is gone on our ship")
	check(ship.get_node("MapRoom").visible, "the map room appears on our ship")
	var walls_gone := await wait_for(func():
		if not pr.has_crossed("greenmantle"):
			return false
		var bars = scene.get_node_or_null("Sky/Barriers")
		if bars == null:
			return false
		for b in bars.get_children():
			if String(b.get_meta("sea", "")) == "greenmantle" and b.visible and not b.has_meta("parting"):
				return false
		return true, 15.0)
	check(walls_gone, "the crossed Mistbank is gone on our machine too")
	sync.send("upgrade_built", index)


func host_natures_check():
	var wl = root.get_node("Wildlife")
	var pf = puffin()
	if pf:
		pf.nature = "grumpy"
		pf.treat_today = true
	var at: Vector3 = player.global_position + Vector3(2, 0, -2)
	var a = wl.add_released("puffin", "res://scenes/props/injured_puffin.tscn", at)
	var b = wl.add_released("puffin", "res://scenes/props/injured_puffin.tscn", at + Vector3(1.5, 0, 0))
	if a == null or b == null:
		check(false, "two wild puffins for the group check")
		sync.send("natures", [])
		return
	a.nature = "playful"
	b.nature = "shy"
	for x in [a, b]:
		x.brain.settle(0.0)
		x.brain.calm_timer = 0.0
		x.brain._social_cd = 0.0
	await frames(3)
	wl.start_pair(a, b, "groom")
	var met := await wait_for(func(): return a.brain.social_on and b.brain.social_on, 12.0)
	check(met, "two wild puffins meet up to groom (host)")
	net.push_now()
	sync.send("natures", [net._net_id(a), net._net_id(b)])
	await wait_for(func(): return sync.count("natures_seen") == clients, 20.0)


func client_natures_check():
	if not await wait_for(func(): return sync.count("natures") > 0, 40.0):
		check(false, "the host never started the natures check")
		return
	var ids: Array = sync.received("natures")[0][1]
	var pf_ok := await wait_for(func(): return puffin() != null and puffin().nature == "grumpy" and puffin().treat_today, 5.0)
	check(pf_ok, "the patient's nature and today's treat reached us")
	if ids.size() == 2:
		var find := func(id: int):
			for w in get_nodes_in_group("wildlife"):
				if w.has_meta("net_id") and int(w.get_meta("net_id")) == id:
					return w
			return null
		var seen := await wait_for(func():
			var a = find.call(int(ids[0]))
			var b = find.call(int(ids[1]))
			return a != null and b != null and a.nature == "playful" and b.nature == "shy" \
				and a.brain.social_kind == "groom" and b.brain.social_kind == "groom", 8.0)
		check(seen, "we see the wild puffins' natures and their grooming")
	sync.send("natures_seen", index)


## The release moment (push 1 C): the host frees a healed patient that
## client 1 was "carrying"; every machine sees the basket and the animal in
## state RELEASE; client 1 (the releaser) skips it with E, through the host.
## The rescue counts once.
func host_release_check():
	var Ar = root.get_node("Archive")
	await wait_for(func(): return sync.count("release_ready") == clients, 60.0)
	var c1 = null
	for r in sync.received("release_ready"):
		if int(r[1]) == 1:
			c1 = net.player_for_peer(r[0])
	if c1 == null:
		check(false, "client 1's player for the release check")
		sync.send("release", [])
		return
	var p = load("res://scenes/props/injured_puffin.tscn").instantiate()
	scene.add_child(p)
	await frames(2)
	p.global_position = c1.global_position + Vector3(0, 0.5, 0)
	p.state = 2
	p.recovery = 100.0
	p.injury = ""
	var before: int = int(Ar.data.get("puffin", {}).get("rescues", 0))
	var known_before: Array = get_nodes_in_group("wildlife")
	p._release(c1)
	var freed = null
	for w in get_nodes_in_group("wildlife"):
		if w not in known_before:
			freed = w
	check(freed != null and freed.brain.state == freed.brain.S.RELEASE, "host: the freed puffin is in its release moment")
	check(int(Ar.data.puffin.rescues) == before + 1, "host: the rescue counted once")
	if freed == null:
		sync.send("release", [])
		return
	check(freed.brain.release_peer == c1.get_multiplayer_authority(), "host: it knows who let it go (peer %d)" % freed.brain.release_peer)
	net.push_now()
	var started := Time.get_ticks_msec()
	sync.send("release", [net._net_id(freed), c1.get_multiplayer_authority(), before + 1])
	var ended := await wait_for(func(): return freed.brain.state != freed.brain.S.RELEASE, 15.0)
	var took := float(Time.get_ticks_msec() - started) / 1000.0
	check(ended, "host: the release moment ends (%.1f s)" % took)
	check(sync.count("release_skipped") > 0 and took < float(load("res://scripts/creatures/release_moment.gd").DONE_AT) - 0.5, "host: the releaser's E cut it short (%.1f s)" % took)
	await wait_for(func(): return sync.count("release_seen") == clients, 20.0)
	check(int(Ar.data.puffin.rescues) == before + 1, "host: still counted once")


func client_release_check():
	sync.send("release_ready", index)
	if not await wait_for(func(): return sync.count("release") > 0, 60.0):
		check(false, "the host never started the release check")
		return
	var info: Array = sync.received("release")[0][1]
	if info.size() < 3:
		sync.send("release_seen", index)
		return
	var id := int(info[0])
	var find := func():
		for w in get_nodes_in_group("wildlife"):
			if w.has_meta("net_id") and int(w.get_meta("net_id")) == id:
				return w
		return null
	var seen := await wait_for(func():
		var w = find.call()
		return w != null and w.brain.state == w.brain.S.RELEASE and w.get_node_or_null("ReleaseMoment") != null, 8.0)
	check(seen, "we see the release moment (state and looks)")
	var w = find.call()
	check(w != null and w.brain.release_peer == int(info[1]), "we know who let it go")
	check(scene.find_child("ReleaseBasket", true, false) != null, "the basket is set down here too")
	var rescues_ok := await wait_for(func(): return int(root.get_node("Archive").data.get("puffin", {}).get("rescues", 0)) == int(info[2]), 5.0)
	check(rescues_ok, "the rescue count reached us (once)")
	if index == 1 and w:
		await seconds(1.0)
		w.get_node("ReleaseMoment").skip()
		sync.send("release_skipped", index)
	var ended := await wait_for(func():
		var x = find.call()
		return x == null or x.brain.state != x.brain.S.RELEASE, 15.0)
	check(ended, "and we see it end")
	sync.send("release_seen", index)


## Make the ship yours: client 1 opens the paint locker through the host (the
## picker opens on its own machine), a pick from far away is refused, picks at
## the locker repaint the ship on every machine, and a photo pinned by client 1
## hangs in its cabin everywhere.
func host_livery_check():
	var lv = root.get_node("Livery")
	lv.reset()
	net.push_now()
	sync.send("livery_go")
	var got := await wait_for(func(): return lv.current("hull") == 2 and lv.current("balloon") == 1, 25.0)
	check(got, "a client's paint pick at the locker reached the host")
	check(lv.current("lights") == 0, "a pick from far from the locker was refused")
	var look = ship.get_node("ShipLook")
	var e = look._hull[0]
	var m = e[0].get_surface_override_material(e[1])
	check(m != null and m.next_pass != null and Color(m.next_pass.get_shader_parameter("paint")).is_equal_approx(LiveryDB.HULLS[2][1]), "the host's ship is painted blue")
	var pinned := await wait_for(func(): return lv.cabin_photos.has("Crewmate1"), 20.0)
	check(pinned, "client 1's photo is pinned in its cabin (host)")
	net.push_now()
	sync.send("livery_set")
	await wait_for(func(): return sync.count("livery_seen") == clients, 25.0)


func client_livery_check():
	if not await wait_for(func(): return sync.count("livery_go") > 0, 60.0):
		check(false, "the host never started the livery check")
		return
	var lv = root.get_node("Livery")
	await wait_for(func(): return lv.current("hull") == 0, 5.0)
	var locker = ship.get_node_or_null("PaintLocker")
	check(locker != null, "client %d: the paint locker is on our ship" % index)
	if index == 1 and locker:
		var opened := [false]
		lv.locker_opened.connect(func(): opened[0] = true)
		# From the far end of the deck: refused.
		player.global_position = ship.to_global(Vector3(0, 8.6, 46.0))
		player.velocity = Vector3.ZERO
		await seconds(0.5)
		lv.choose("lights", 1)
		await seconds(1.0)
		# Round 7: from beside the locker (not its front): refused by the host.
		player.global_position = locker.global_position + ship.global_basis * Vector3(-0.2, 0.6, 1.5)
		player.velocity = Vector3.ZERO
		await seconds(0.5)
		net.request_interact(locker)
		await seconds(1.5)
		check(not opened[0], "client %d: the paint locker doesn't open from its side" % index)
		# At the locker: open it through the host, then pick.
		player.global_position = locker.global_position + ship.global_basis * Vector3(-1.6, 0.6, 0)
		player.velocity = Vector3.ZERO
		await seconds(0.5)
		net.request_interact(locker)
		var shown := await wait_for(func(): return opened[0], 10.0)
		check(shown, "the host opened the paint locker's picker on our machine")
		var screen = scene.get_node_or_null("LiveryScreen")
		check(screen != null and screen.is_open(), "the picker is open here")
		lv.choose("hull", 2)
		lv.choose("balloon", 1)
		await seconds(1.0)
		if screen:
			screen.close()
		# A photo for our cabin (headless: a made-up picture).
		var img := Image.create(320, 180, false, Image.FORMAT_RGB8)
		img.fill(Color(0.3, 0.6, 0.8))
		var jpg := PhotoAlbum.thumbnail_jpg(img, lv.THUMB_SIZE)
		var big := PackedByteArray()
		big.resize(lv.PHOTO_MAX_BYTES + 10)
		lv._request_pin.rpc_id(1, big)  # too big: the host ignores it
		lv.pin_photo(jpg)
	var painted := await wait_for(func(): return lv.current("hull") == 2 and lv.current("balloon") == 1, 25.0)
	check(painted, "client %d: we see the new paint job" % index)
	await wait_for(func(): return sync.count("livery_set") > 0, 25.0)
	var look = ship.get_node("ShipLook")
	var e = look._hull[0]
	var m = e[0].get_surface_override_material(e[1])
	check(m != null and m.next_pass != null and Color(m.next_pass.get_shader_parameter("paint")).is_equal_approx(LiveryDB.HULLS[2][1]), "client %d: our ship is painted blue" % index)
	var b = look._balloon[0]
	var bm = b[0].get_surface_override_material(b[1])
	check(bm != null and bm.next_pass != null, "client %d: the balloon has its stripes here" % index)
	check(lv.current("lights") == 0, "client %d: the refused pick never happened" % index)
	check(lv.cabin_photos.has("Crewmate1"), "client %d: client 1's photo reached us" % index)
	var ks = root.get_node("Keepsakes")
	var cab: int = ks.cabin_of("Crewmate1")
	var pic = ship.get_node_or_null("CrewCabins/Cabin%d/Photo/Look/Picture" % cab) if cab >= 0 else null
	check(pic != null and pic.material_override.albedo_texture != null, "client %d: the photo hangs in client 1's cabin on our ship" % index)
	sync.send("livery_seen", index)


## Content plan after round 7: Maren's lookout and the tide pool follow the
## shared clock alone (same flight, same water on every machine); the bird hide
## stands for everyone once the beach is mended; Biscuit's glove story runs on
## the host, client 1 pulls the glove out and gives it back to Nell; the host
## offers a patient to client 1, who takes it and rests it on the basket stand.
func host_content_check():
	var lk = scene.get_node("Island/PuffinLookout")
	var dusk: float = lk.DUSK_PASSES[0] + lk.PASS_SECONDS * lk.hours_per_second() * 0.5
	sync.send("content", [lk.spot, lk.bird_pose(3, dusk).pos])
	# The bird hide: mend the beach here.
	var rest = root.get_node("Restoration")
	rest._mend("puffin_beach", player)
	net.push_now()
	# Biscuit takes Nell's glove (to the book basket).
	var story = ship.get_node("GloveStory")
	story.reset()
	story.start("basket")
	net.push_now()
	await wait_for(func(): return sync.count("glove_seen") == clients, 20.0)
	story.stage = "hidden"
	story._refresh_looks()
	net.push_now()
	sync.send("glove_hidden")
	var back := await wait_for(func(): return story.stage == "done", 30.0)
	check(back, "client 1 pulled the glove out and gave it back to Nell (%s)" % story.stage)
	await wait_for(func(): return sync.count("glove_done") == clients, 20.0)
	# Pass the patient: the host offers the puffin to client 1.
	var c = puffin()
	var c1 = null
	for r in sync.received("content_at"):
		if int(r[1]) == 1:
			c1 = net.player_for_peer(r[0])
	check(c != null and c1 != null, "a puffin and client 1 for the hand-over")
	if c and c1:
		var stand = ship.get_node("BasketStand")
		place(player, stand.global_position + ship.global_basis * Vector3(1.2, 0.3, 2.0))
		await seconds(0.5)
		c.brain.settle()
		c.aided = true
		if c.carrier:
			c.carrier.net_let_go()
			c.carrier = null
		player.pick_up(c)
		net.push_now()
		await wait_for(func(): return c1.global_position.distance_to(player.global_position) < 2.5, 15.0)
		var h = c1.get_node("Handoff")
		check(h.can_interact(player), "the host can offer the puffin to client 1")
		net.run_for_peer(1, func() -> void: h.interact(player))
		net.push_now()
		sync.send("offered")
		var taken := await wait_for(func(): return c.carrier == c1 and player.carried == null, 20.0)
		check(taken, "client 1 took the puffin from the host's arms")
		var rested := await wait_for(func(): return stand.occupant() == c, 20.0)
		check(rested, "client 1 rested it on the basket stand")
		check(get_nodes_in_group("creature").filter(func(x): return x.species_id == "puffin").size() == 1, "still exactly one puffin")
	sync.send("content_done")
	await wait_for(func(): return sync.count("content_seen") == clients, 25.0)


func client_content_check():
	if not await wait_for(func(): return sync.count("content") > 0, 60.0):
		check(false, "the host never started the content check")
		return
	sync.send("content_at", index)
	var data: Array = sync.received("content")[0][1]
	var lk = scene.get_node("Island/PuffinLookout")
	check(lk.spot.distance_to(data[0]) < 0.01, "client %d: Maren's split rock is in the same place" % index)
	var dusk: float = lk.DUSK_PASSES[0] + lk.PASS_SECONDS * lk.hours_per_second() * 0.5
	check((lk.bird_pose(3, dusk).pos as Vector3).distance_to(data[1]) < 0.01, "client %d: the dusk flight is the same here" % index)
	var T = load("res://scripts/world/tides.gd")
	var pools: Array = get_nodes_in_group("tide_pool")
	if pools.size() > 0:
		await seconds(0.5)
		check(absf(pools[0].level - T.level_at(clock.day, clock.time_of_day)) < 0.05, "client %d: the tide pool follows the host's clock" % index)
	var hide_up := await wait_for(func():
		var h = scene.get_node_or_null("Restoration/Hide_puffin_beach")
		return h != null and h.visible, 20.0)
	check(hide_up, "client %d: the bird hide stands once the host's beach is mended" % index)
	var story = ship.get_node("GloveStory")
	var stolen := await wait_for(func(): return story.stage == "stolen", 20.0)
	check(stolen, "client %d: Biscuit has the glove here too" % index)
	await seconds(0.5)
	var cat = scene.get_node_or_null("AmbientLife/ShipCat")
	check(cat != null and cat._glove.visible, "client %d: we see it in his mouth" % index)
	sync.send("glove_seen")
	await wait_for(func(): return sync.count("glove_hidden") > 0, 30.0)
	var hid := await wait_for(func(): return story.stage == "hidden" and story._hides.basket.visible, 10.0)
	check(hid, "client %d: the glove sticks out of Wren's book basket" % index)
	if index == 1:
		var spot = story.get_node("Hide_basket")
		place(player, spot.global_position + ship.global_basis * Vector3(0.8, 0.4, 0.6))
		await seconds(0.5)
		net.request_interact(spot)
		var mine := await wait_for(func(): return story.stage == "pocketed" and story.holder == net.local_peer_id(), 10.0)
		check(mine, "client 1: the glove is in our pocket")
		var nell = ship.get_node("Nell")
		check(nell.get_prompt().contains("glove"), "client 1: Nell's prompt offers it back")
		place(player, nell.global_position + ship.global_basis * Vector3(0, 0.4, -1.6))
		await seconds(0.5)
		net.request_interact(nell)
	var done := await wait_for(func(): return story.stage == "done" and story._spare.visible, 20.0)
	check(done, "client %d: Nell has her glove back, the spare over the bench" % index)
	sync.send("glove_done")
	if index == 1:
		# Stand by the basket stand, beside where the host will wait with the puffin.
		var by_stand = ship.get_node("BasketStand")
		place(player, by_stand.global_position + ship.global_basis * Vector3(0.0, 0.3, 2.0))
		await wait_for(func(): return sync.count("offered") > 0, 40.0)
		var host_player = net.player_for_peer(1)
		var hh = host_player.get_node("Handoff") if host_player else null
		var offered := await wait_for(func(): return hh != null and hh.can_interact(player), 10.0)
		check(offered, "client 1: the host's offer shows here (%s)" % (hh.get_prompt() if hh else "no handoff"))
		if offered:
			net.request_interact(hh)
			var got := await wait_for(func(): return player.carried != null and player.carried.is_in_group("creature"), 10.0)
			check(got, "client 1: the puffin is in our arms")
			var stand = ship.get_node("BasketStand")
			place(player, stand.global_position + ship.global_basis * Vector3(0, 0.4, 1.3))
			await seconds(0.5)
			net.request_interact(stand)
			var free := await wait_for(func(): return player.carried == null, 10.0)
			check(free, "client 1: resting it on the stand frees our hands")
	else:
		place(player, deck(Vector3(-4 + index, 8.3, 30)))
	await wait_for(func(): return sync.count("content_done") > 0, 60.0)
	sync.send("content_seen")

## Gathering (scripts/world/forage.gd): client 1 picks a herb and lands a fish
## on Puffin Isle; the host's stores fill and every machine sees the patch go
## bare and the line in the water.
func _forage_spot(kind: String) -> Node3D:
	for s in get_nodes_in_group("forage_spot"):
		if str(s.spot_id).begins_with("puffin_isle_") and s.kind == kind:
			return s
	return null


func host_every_day() -> void:
	var jobs: Node = ship.get_node("DeckJobs")
	var prog := root.get_node("Progress")
	var gulls := get_first_node_in_group("guide_flock")
	var rest := root.get_node("Restoration")
	clock.paused = true
	clock.day += 1
	clock.time_of_day = 10.65
	jobs.roll(clock.day)
	jobs.offers.assign(["coal", "catch"])
	var c: Node3D = puffin()
	c.enclosure = ship.get_node("EnclosureA")
	c.global_position = deck(Vector3(0, 8, 29))
	c.state = 1
	c.recovery = 70
	c.fed_today = true
	c.ate_right_food = true
	c.fed_at = (clock.day - 1) * 24 + 8
	var lines: Array = load("res://scripts/npc/voyage_lines.gd").chat(jobs, "nell")
	var before: int = prog.supplies
	jobs._process(0.01)
	check(jobs.escaped() == c and not lines.is_empty(), "host chose a safe escape and Nell's line")
	net.push_now()
	await seconds(0.35)
	var air := get_first_node_in_group("look_air")
	check(air.bank_day == clock.day and not air._banks.is_empty(),"host built today's banks")
	sync.send("daily", [before, lines[0],air.bank_day,air._banks[0].centre,air._banks[0].pos])
	check(await wait_for(func() -> bool: return jobs.rounds.has("catch"), 15), "client can reach the wandering patient by its network id")
	sync.send("began_catch")
	var started := await wait_for(func() -> bool: return jobs.rounds.has("coal"), 15)
	check(started and jobs.ui == null, "client owns the shovel without opening the host's controls")
	if started:
		check(await wait_for(func() -> bool: return jobs.rounds.get("coal", {}).get("loaded", false), 6), "client scoop reaches the host")
		jobs.rounds.coal.t = 11.9
		await seconds(0.4)
	check("coal" in jobs.done and prog.supplies == before + 2, "one clumsy chore reward on host")
	await wait_for(func() -> bool: return sync.count("saw_coal") == clients, 15)
	jobs.offers.assign(["coal"])
	jobs.escape_pen = ""
	rest.visited = ["puffin_isle", "gullrock"]
	var dest: Node3D = ship.find_anchor("saltmere")
	var home: Node3D = ship.find_anchor("puffin_isle")
	ship.global_position = home.global_position + Vector3.UP * 65
	ship.look_at(Vector3(dest.global_position.x, ship.global_position.y, dest.global_position.z))
	ship.flight.set_physics_process(false)
	ship.flight.free_flight = true
	ship.flight.pilot_peer = 1
	ship.flight.speed = 16
	gulls.set_process(false)
	gulls.reset()
	gulls.advance(8)
	check(gulls.target == "saltmere", "host selected an open course")
	net.push_now()
	sync.send("daily_gulls", gulls.point)
	await wait_for(func() -> bool: return sync.count("saw_gulls") == clients, 15)
	for i in 65:
		ship.global_position += gulls.course * 1.6
		gulls.advance(0.1)
	check(prog.supplies == before + 4 and gulls.note().contains("Saltmere"), "host awards the trail once")
	net.push_now()
	sync.send("trail_paid")


func client_every_day() -> void:
	if not await wait_for(func() -> bool: return sync.count("daily") > 0, 45):
		check(false, "host started the daily checks")
		return
	var jobs: Node = ship.get_node("DeckJobs")
	var prog := root.get_node("Progress")
	var data: Array = sync.received("daily")[0][1]
	var gulls := get_first_node_in_group("guide_flock")
	check(await wait_for(func() -> bool: return jobs.escape_pen == "EnclosureA" and "coal" in jobs.offers, 5), "daily offers and escape pen arrived")
	var air := get_first_node_in_group("look_air")
	check(await wait_for(func() -> bool: return air.bank_day == data[2] and air._banks[0].centre == data[3] and air._banks[0].pos == data[4],5),"client matches host bank and every puff")
	check(data[1] in jobs.talk.get("nell", {}).get("said", []), "Nell remembers the host's line")
	if index == 1:
		# Close Nell's glove hand-in dialogue from the previous check.
		for i in 6:
			if not scene.get_node("HUD")._dialogue_panel.visible:
				break
			await press("interact")
		var c: Node3D = puffin()
		var outside := await wait_for(func() -> bool: return c.care_mood._grab != null and c.care_mood._grab.has_meta("catch_job"), 9)
		check(outside, "client sees the moving patient at the catch spot")
		if outside:
			place(player, deck(Vector3(0, 8.15, 21.75)))
			await seconds(0.55)
			net.request_interact(c.care_mood._grab)
			await wait_for(func() -> bool: return sync.count("began_catch") > 0, 12)
			jobs.move_hand("catch", 5)
			await wait_for(func() -> bool: return not jobs.rounds.has("catch") and jobs.ui == null, 3)
		var bin: Node3D = jobs.get_node("coal")
		place(player, bin.to_global(Vector3(0, 0.15, 0.88)))
		await seconds(0.6)
		net.request_interact(bin)
		check(await wait_for(func() -> bool: return is_instance_valid(jobs.ui), 5), "the shovel opens here")
		jobs.move_hand("coal", 2)
	else:
		check(await wait_for(func() -> bool: return jobs.rounds.has("coal"), 28) and jobs.ui == null, "friend sees a busy station without controls")
	check(await wait_for(func() -> bool: return "coal" in jobs.done and prog.supplies == data[0] + 2, 15), "client sees exactly one chore payment")
	sync.send("saw_coal")
	await wait_for(func() -> bool: return sync.count("daily_gulls") > 0, 20)
	check(await wait_for(func() -> bool: return gulls.target == "saltmere" and gulls.flock != null, 5), "same visible gull trail")
	if sync.count("daily_gulls"):
		check(gulls.point.distance_to(sync.received("daily_gulls")[0][1]) < 0.1, "same gull position")
	check("EnclosureA" in jobs.walking and puffin().enclosure == ship.get_node("EnclosureA") and jobs.escape_pen == "", "host's walk and pen stay together")
	sync.send("saw_gulls")
	await wait_for(func() -> bool: return sync.count("trail_paid") > 0, 20)
	check(await wait_for(func() -> bool: return prog.supplies == data[0] + 4 and gulls.note().contains("Saltmere"), 5), "client sees the trail reward and notebook lead")


func host_forage_check():
	var prog = root.get_node("Progress")
	var forage = root.get_node("Forage")
	var built := await wait_for(func(): return _forage_spot("comfrey") != null and _forage_spot("fishing") != null, 20.0)
	check(built, "Puffin Isle's forage spots are built")
	if not built:
		return
	var herb := _forage_spot("comfrey")
	var fish := _forage_spot("fishing")
	prog.gathered[herb.spot_id] = 0.0
	prog.gathered[fish.spot_id] = 0.0
	prog.medicine.erase("comfrey")
	var fish_before: int = prog.pantry_count("fish") + prog.pantry_count("whole_fish")
	net.push_now()
	sync.send("forage")
	var picked := await wait_for(func(): return prog.medicine_count("comfrey") >= 1, 30.0)
	check(picked, "client 1's comfrey reached Ada's chest (%d)" % prog.medicine_count("comfrey"))
	check(not prog.can_gather(herb.spot_id), "the comfrey patch is bare now")
	# Client 1 casts; make the fish bite at once.
	var cast := await wait_for(func(): return not forage.fishing_state(fish.spot_id).is_empty(), 30.0)
	check(cast, "client 1 cast a line")
	if cast:
		forage._fishing[fish.spot_id].bite_at = 0.0
	var landed := await wait_for(func(): return prog.pantry_count("fish") + prog.pantry_count("whole_fish") > fish_before, 30.0)
	check(landed, "client 1 landed a fish for the pantry")
	await wait_for(func(): return sync.count("forage_seen") == clients, 30.0)


func client_forage_check():
	if not await wait_for(func(): return sync.count("forage") > 0, 90.0):
		check(false, "the host never started the forage check")
		return
	var prog = root.get_node("Progress")
	var forage = root.get_node("Forage")
	var built := await wait_for(func(): return _forage_spot("comfrey") != null and _forage_spot("fishing") != null, 10.0)
	check(built, "the forage spots are built here too")
	if not built:
		sync.send("forage_seen")
		return
	var herb := _forage_spot("comfrey")
	var fish := _forage_spot("fishing")
	var back: Vector3 = player.global_position
	if index == 1:
		await wait_for(func(): return prog.can_gather(herb.spot_id), 5.0)
		place(player, herb.global_position + Vector3(0, 0.5, 1.2))
		await seconds(0.4)
		check(herb.can_interact(player), "we can pick the comfrey")
		net.request_interact(herb)
		var bare := await wait_for(func(): return not herb.is_ripe(), 5.0)
		check(bare, "the patch looks picked here too")
		var off: Vector3 = (fish.global_position - fish.water_point) * Vector3(1, 0, 1)
		off = off.normalized() if off.length() > 0.1 else Vector3.BACK
		place(player, fish.global_position + off * 1.2 + Vector3(0, 0.6, 0))
		await seconds(0.4)
		await wait_for(func(): return prog.can_gather(fish.spot_id), 5.0)
		net.request_interact(fish)
		var line := await wait_for(func(): return not forage.fishing_state(fish.spot_id).is_empty(), 5.0)
		check(line, "our line is in the water")
		var bite := await wait_for(func(): return forage.fishing_state(fish.spot_id).size() > 1 and forage.fishing_state(fish.spot_id)[1], 15.0)
		check(bite, "we see the bite (%s)" % fish.get_prompt())
		net.request_interact(fish)
		var got := await wait_for(func(): return prog.pantry_count("fish") + prog.pantry_count("whole_fish") > 0, 5.0)
		check(got, "the fish shows up in the pantry here")
	else:
		var bare := await wait_for(func(): return not herb.is_ripe(), 30.0)
		check(bare, "we see client 1 pick the comfrey")
		var line := await wait_for(func(): return not forage.fishing_state(fish.spot_id).is_empty() or prog.pantry_count("fish") + prog.pantry_count("whole_fish") > 0, 30.0)
		check(line, "we see client 1 fishing")
	place(player, back)
	sync.send("forage_seen")

func host_visit() -> void:
	var v: Node = ship.get_node("PatientVisit")
	# The preceding hand-over can itself trigger a puffin greeting.
	await wait_for(func() -> bool: return not v.active, 12)
	var bird: Node3D = load("res://scenes/props/injured_eider.tscn").instantiate()
	scene.add_child(bird)
	bird.aided = true
	place(player,deck(Vector3(0,8.15,-14)))
	bird.global_position = player.global_position
	player.pick_up(bird)
	var welcomed := await wait_for(func() -> bool: return v.patient == bird and v.speaking and v.line.contains("eider"), 8)
	check(welcomed,"host sent the patient's welcome (%s)" % v.line)
	await seconds(1.7)
	net.push_now()
	sync.send("welcome",[v.line,v.wren.position])
	await wait_for(func() -> bool: return sync.count("greeted") == clients,10)
	player.net_let_go()
	bird.queue_free()
	check(await wait_for(func() -> bool: return not v.active,8),"host greeter returned")
	net.push_now()

func client_visit() -> void:
	var v: Node = ship.get_node("PatientVisit")
	if not await wait_for(func() -> bool: return sync.count("welcome") > 0,30):
		check(false,"missing welcome")
		return
	var data: Array = sync.received("welcome")[0][1]
	check(await wait_for(func() -> bool: return v.active and v.line == data[0] and v.line.contains("eider") and v.wren.position.distance_to(data[1]) < 0.3,2),"client sees Wren beside patient and host's line")
	sync.send("greeted")
	check(await wait_for(func() -> bool: return not v.active and v.wren.position == v.home,8),"client greeter returned")
