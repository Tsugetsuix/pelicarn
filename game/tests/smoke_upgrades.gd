extends SceneTree
# Ship upgrades and progression (2026-12-14): ordering a part at Nell's
# workbench (built overnight, scaffolding meanwhile), tools handed over at
# once, the sea upgrades as ship parts that change flying (Full steam, storm
# climb, plated bumps, lantern beam), the first crossing of a sea barrier,
# saving an order, and old saves.
# Run from the game folder:
#   godot --headless --path . --script res://tests/smoke_upgrades.gd
var scene; var player; var ship; var flight; var helm; var sky; var parts
var Ev; var Pr; var Clock; var saves
var failures := 0
var msgs: Array = []

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func _initialize():
	saves = root.get_node("SaveGame")
	saves.save_path = "user://upgrades_test_%d.json" % OS.get_process_id()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.save_path))
	root.get_node("Wildlife").enabled = false
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn")
	Ev = root.get_node("Events"); Pr = root.get_node("Progress"); Clock = root.get_node("GameClock")
	Ev.message.connect(func(t):
		msgs.append(t)
		print("  [msg] ", t))
	run.call_deferred()

func frames(n):
	for i in n: await physics_frame

func seconds(s: float):
	await frames(int(s * 60.0))

func heard(part: String) -> bool:
	return msgs.any(func(t): return String(t).contains(part))

func put_ship(pos: Vector3, yaw: float):
	ship.global_transform = Transform3D(Basis.from_euler(Vector3(0, yaw, 0)), pos)
	flight._yaw = yaw
	flight.speed = 0.0
	flight.vspeed = 0.0
	flight.yaw_rate = 0.0
	flight.wind = Vector3.ZERO
	await frames(3)

func take_helm():
	player.global_position = ship.to_global(Vector3(5, 8.4, -1.5))
	player.velocity = Vector3.ZERO
	player.get_node("Visual").global_rotation = Vector3(0, ship.global_rotation.y, 0)
	await frames(6)
	flight.take_helm(player)
	for i in 120:
		if helm.piloting:
			break
		await frames(1)

func run():
	await frames(30)
	flight = ship.get_node("Flight"); helm = ship.get_node("HelmControl")
	sky = scene.get_node("Sky"); parts = ship.get_node_or_null("ShipParts")
	Pr.reset()
	await frames(3)
	check(parts != null, "the ship has its ShipParts node")

	print("1. ordering a ship part at the workbench")
	Pr.supplies = 20
	Pr.reputation = 20
	Clock.skip_to_hour(14.0)
	check(Pr.order_upgrade("fog_lantern"), "order the fog lantern")
	check(Pr.order == "fog_lantern" and not Pr.is_built("fog_lantern"), "it is on order, not built yet")
	check(Pr.supplies == 16, "the supplies are paid when ordering")
	check(heard("ready in the morning"), "Nell says when it'll be ready")
	await frames(3)
	var site: Node3D = parts.get_node_or_null("BuildSite")
	check(site != null and site.get_meta("upgrade", "") == "fog_lantern", "scaffolding goes up for it")
	check(Pr.why_not("steam_boiler").contains("busy"), "only one part at a time")
	check(not Pr.order_upgrade("galley") and Pr.order == "fog_lantern", "a second order is refused")
	check(Pr.why_not("fog_lantern").contains("tonight"), "the workbench card says it's being built")
	var goals_script = load("res://scripts/world/goals.gd")
	print("   goal: ", goals_script.current(self))
	check(Pr.order_upgrade("binoculars") and Pr.is_built("binoculars"), "tools are handed over at once")

	print("2. Nell builds it overnight")
	Clock.skip_to_hour(23.0)
	check(not Pr.is_built("fog_lantern"), "not ready in the evening")
	Clock.skip_to_hour(6.5)
	await frames(3)
	check(Pr.is_built("fog_lantern") and Pr.order == "", "ready the next morning")
	check(not heard("worked through the night"), "no separate toast for Nell's overnight work")
	check(parts.get_node_or_null("BuildSite") == null or parts.get_node("BuildSite").is_queued_for_deletion(), "the scaffolding is gone")
	var report = load("res://scripts/world/morning_report.gd")
	var lines: Array = report.lines(self)
	check(not heard("lookout spotted"), "no separate lookout toasts")
	var five := [["pelican", "Gullrock"], ["crab", "Shell Cay"], ["fox", "Bramble Isle"], ["owl", "Redrock"], ["tortoise", "Saltmere"]]
	var folded: String = report.lookout_line(five)
	print("   ", folded)
	check(folded == "The lookout spotted hurt animals: a pelican on Gullrock, a crab on Shell Cay and 3 more.", "five lookout finds fold into one line")
	check(report.lookout_line([five[0]]) == "The lookout spotted a hurt pelican on Gullrock.", "one find reads plainly")
	check(report.lookout_line([five[0], five[1]]).ends_with("a pelican on Gullrock and a crab on Shell Cay."), "two finds read plainly")
	check(lines.any(func(l): return String(l[1]).contains("finished the fog lantern")), "the morning note mentions it")
	var ach: Node = root.get_node("Achievements")
	await seconds(1.5)
	check(ach.earned.has("overnight_delivery"), "Overnight Delivery achievement")

	print("3. an order placed at 05:00 waits one more night")
	Pr.supplies = 30
	Clock.skip_to_hour(5.0)
	check(Pr.order_upgrade("steam_boiler"), "order the boiler before dawn")
	Clock.skip_to_hour(6.5)
	check(not Pr.is_built("steam_boiler"), "too late for this morning")
	print("4. an order is saved")
	saves.save()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(saves.save_path))
	check(String(data.progress.get("order", "")) == "steam_boiler", "the save holds the order")
	Clock.skip_to_hour(6.5)
	check(Pr.is_built("steam_boiler"), "ready the morning after")

	print("5. the parts show on the ship")
	for id in ["brass_plating", "storm_sails"]:
		Pr.build(id)
	await frames(3)
	check(parts.get_node("SteamBoiler").visible, "the boilers are on the engines")
	check(parts.get_node("BrassPlating").visible, "the hull is plated")
	check(parts.get_node("StormRig").visible, "the storm fins are on the gasbag")
	var env: Node3D = ship.get_node_or_null("Model/Pelicarn/Envelope/Envelope_mesh")
	check(env == null or env.scale.z > 1.05, "the gasbag is bigger")

	print("6. they change how she flies")
	check(flight.max_throttle() == 4, "the boiler adds a Full steam notch")
	await put_ship(Vector3(-50, 60, 420), 0.0)
	await take_helm()
	check(helm.piloting, "at the helm")
	helm.test_controls(4, 0.0, 0.0)
	await seconds(10.0)
	print("   speed at Full steam ", flight.speed)
	check(flight.speed > flight.MAX_SPEED * 1.1, "Full steam is faster than Full ahead")
	check(ach.earned.has("full_steam"), "Full Steam Ahead achievement")
	check(parts.get_node("../FogLantern/Beam").visible, "the lantern beam is on in flight")
	helm.test_controls(0, 0.0, 0.0)
	Input.action_press("jump")
	await seconds(2.5)
	print("   climb ", flight.vspeed)
	Input.action_release("jump")
	check(flight.vspeed > flight.MAX_CLIMB * 1.2, "the big gasbag climbs faster")
	helm.test_controls(0, 0.0, 0.0)
	await seconds(2.0)
	flight.speed = 15.0
	flight._bump(Vector3(0, 0, -1))
	check(flight._stun < 1.0, "a plated hull shrugs off a bump")

	print("7. the first crossing of the Mistbank")
	var bramble: Node3D = ship.find_anchor("bramble_isle")
	check(bramble.is_reachable(), "Greenmantle is open")
	check(not Pr.has_crossed("greenmantle"), "not crossed yet")
	var wall: Node3D = sky.get_node_or_null("Barriers/Barrier_bramble_isle")
	check(wall != null and wall.visible, "the Mistbank still stands until you fly through")
	var centre: Vector3 = bramble.global_transform * Vector3(0, 0, -80)
	await put_ship(Vector3(centre.x, 60, centre.z + 330), 0.0)
	helm.test_controls(3, 0.0, 0.0)
	await seconds(9.0)
	var dist := Vector2(ship.global_position.x - centre.x, ship.global_position.z - centre.z).length()
	print("   distance from Bramble Isle ", dist)
	check(dist < 265.0, "she flies into the Mistbank")
	check(Pr.has_crossed("greenmantle"), "the crossing is remembered")
	check(heard("cuts a bright path"), "the crossing line")
	await seconds(5.0)
	check(not wall.visible, "the wall parts and goes")
	check(ach.earned.has("through_the_weather"), "Through the Weather achievement")
	helm.test_controls(0, 0.0, 0.0)

	print("8. saves from before crossings count open seas as crossed")
	var d: Dictionary = Pr.to_dict()
	d.erase("crossed")
	Pr.from_dict(d)
	check(Pr.has_crossed("greenmantle") and Pr.has_crossed("sunspill") and Pr.has_crossed("frostcrown"), "open seas crossed")
	check(not Pr.has_crossed("skyreach") or Pr.is_built("storm_sails"), "only open ones")

	print("9. the reputation ladder (round 4, B2)")
	Pr.reset()
	check(int(UpgradesDB.upgrade("fog_lantern").reputation) <= 1, "the fog lantern is in reach after the first release")
	Pr.reputation = 1
	Pr.supplies = 4
	check(Pr.why_not("fog_lantern") == "", "reputation 1 and 4 supplies can order the fog lantern")
	check(Pr.reputation_sources().contains("home") and Pr.reputation_sources().contains("mend") and Pr.reputation_sources().length() < 100, "the workshop can say how reputation is earned: " + Pr.reputation_sources())
	for id in ["enclosure_2", "galley", "crows_nest", "fog_lantern", "binoculars", "carry_crate"]:
		Pr.built.append(id)
	Pr.supplies = 7
	check(Pr.affordable_upgrade().is_empty(), "nothing left to order at reputation 1")
	var step: Dictionary = Pr.next_reputation_step()
	check(not step.is_empty() and int(step.reputation) > 1, "the next reputation step is named: " + Pr.next_reputation_line())
	var rep_goal := false
	for g in goals_script._progress_goals(Pr, self, ship):
		if String(g[1]) == Pr.next_reputation_line():
			rep_goal = true
	check(rep_goal, "the goal list offers the reputation step")
	root.get_node("Happenings").today.erase("sighting")  # a rare sighting would take the line's place
	print("   morning note: ", report.lines(self))
	check(report.lines(self).any(func(l): return String(l[1]) == Pr.next_reputation_line()), "the morning note names the next reputation step")
	Pr.supplies = 1
	check(Pr.next_reputation_line() == "", "no reputation line while supplies are short")

	print("10. the wait key, a few times a day (round 4, B4)")
	Clock.skip_to_hour(9.0)
	Clock.waited_today = 0
	var h0: float = Clock.time_of_day
	var waits := 0
	for i in Clock.WAIT_HOURS_PER_DAY:
		if Clock.wait_hour():
			waits += 1
	check(waits == Clock.WAIT_HOURS_PER_DAY and absf(Clock.time_of_day - h0 - waits) < 0.01, "waits %d hours" % waits)
	check(not Clock.wait_hour() and heard("waited enough"), "then says the day is yours")
	Clock.skip_to_hour(8.0)
	check(Clock.waited_today == 0 and Clock.wait_hour(), "a new day, new waits")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.save_path))
	print("TOTAL FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
