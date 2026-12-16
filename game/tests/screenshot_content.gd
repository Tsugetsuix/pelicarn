extends SceneTree
# Content plan after round 7: the bird hide on Puffin Isle's beach (and a gull
# at the scraps), Biscuit with Nell's glove and its hiding places, the spare
# glove on its hook, the basket stand with a patient, a hand-over between two
# players, and the tide pool on Gullrock at low and high water. Needs a
# display (xvfb-run). From game/:
#   godot --path . --resolution 1600x900 --script res://tests/screenshot_content.gd -- <out_dir> [prefix] [names]
# Saves <out_dir>/<prefix><name>.png.

const SHOTS := ["hide", "hide_behind", "cat_glove", "glove_boot", "glove_basket", "spare_glove", "stand", "handoff", "tide_low", "tide_high", "tide_sea_low", "tide_sea_high"]

var out_dir := "/tmp/shots"
var prefix := "ct_"
var only := []
var world: Node3D
var cam: Camera3D
var clock: Node
var hour := 12.0
var day := 1
var ship: Node3D
var player: CharacterBody3D


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out_dir = a[0]
	if a.size() > 1:
		prefix = a[1]
	if a.size() > 2 and a[2] != "" and a[2] != "all":
		only = Array(a[2].split(","))
	DirAccess.make_dir_recursive_absolute(out_dir)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://pelicarn_save.json"))
	world = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	go.call_deferred()


func _hold() -> void:
	clock.set("time_of_day", hour)
	clock.set("day", day)
	if cam and root.get_viewport().get_camera_3d() != cam:
		cam.make_current()
	for l in world.find_children("*", "Label3D", true, false):
		(l as Label3D).visible = false
	for c in root.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false


func frames(n: int) -> void:
	for i in n:
		_hold()
		await process_frame


func look(from: Vector3, at: Vector3) -> void:
	cam.global_position = from
	cam.look_at(at)


func shipp(local: Vector3) -> Vector3:
	return ship.to_global(local)


func go() -> void:
	clock = root.get_node("GameClock")
	var tut := root.get_node_or_null("Tutorial")
	if tut and tut.has_method("skip"):
		tut.call("skip")
	ship = world.get_node("Pelicarn")
	player = world.get_node("Player") as CharacterBody3D
	cam = Camera3D.new()
	cam.far = 4000.0
	cam.fov = 60.0
	world.add_child(cam)
	cam.current = true
	await frames(20)
	var rest := root.get_node("Restoration")
	var story: Node3D = ship.get_node("GloveStory")
	for name in SHOTS:
		if not only.is_empty() and not only.has(name):
			continue
		hour = 15.0
		day = 1
		player.global_position = Vector3(0, -50, 0)
		match name:
			"hide", "hide_behind":
				rest._mend("puffin_beach", null)
				await frames(30)
				var h: Node3D = world.get_node_or_null("Restoration/Hide_puffin_beach")
				if h == null:
					continue
				var gull: Node3D = load("res://scenes/props/injured_herring_gull.tscn").instantiate()
				gull.wild_healthy = true
				world.add_child(gull)
				gull.global_position = h.forage_point()
				gull.found_position = gull.global_position
				gull.brain.settle(999.0)
				if name == "hide":
					look(h.to_global(Vector3(5.5, 2.2, 7.5)), h.to_global(Vector3(0, 0.7, 0)))
				else:
					player.global_position = h.to_global(Vector3(-0.3, 0.2, -0.9))
					player.crouching = true
					look(h.to_global(Vector3(0.8, 1.3, -3.4)), h.to_global(Vector3(0, 0.6, 4.0)))
			"cat_glove":
				story.start("boot")
				await frames(40)
				var pet: Node3D = null
				for n in world.find_children("*", "Node3D", true, false):
					var sc: Script = n.get_script()
					if sc and sc.resource_path.ends_with("ambient_ship_pet.gd"):
						pet = n
				if pet:
					look(pet.to_global(Vector3(0.9, 0.8, -2.2)), pet.to_global(Vector3(0, 0.3, -0.2)))
				else:
					look(shipp(story.START + Vector3(1.6, 1.0, -1.6)), shipp(story.START + Vector3(0, 0.3, 0)))
			"glove_boot", "glove_basket":
				var which: String = "boot" if name == "glove_boot" else "basket"
				story.from_dict({"stage": "hidden", "spot": which})
				var at: Vector3 = story.SPOTS[which].at
				look(shipp(at + Vector3(1.4, 1.2, 1.0)), shipp(at + Vector3(0, 0.3, 0)))
			"spare_glove":
				story.from_dict({"stage": "done", "spot": "boot"})
				var sp: Vector3 = story._spare.position
				look(shipp(sp + Vector3(2.6, -0.5, -1.2)), shipp(sp + Vector3(0, -0.6, 0)))
			"stand", "handoff":
				story.reset()
				var stand: Node3D = ship.get_node("BasketStand")
				var c: Node3D = null
				for n in get_nodes_in_group("creature"):
					if n.species_id == "puffin":
						c = n
				if c == null:
					continue
				c.brain.settle()
				c.aided = true
				if name == "stand":
					if c.carrier:
						c.carrier.carried = null
					c.on_dropped(ship, stand.top_point(), 0.6)
					look(stand.to_global(Vector3(1.6, 1.5, 1.8)), stand.top_point())
				else:
					player.global_position = stand.global_position + ship.global_basis * Vector3(0.5, 0.3, 2.2)
					player.get_node("Visual").global_rotation.y = ship.global_rotation.y + PI / 2
					player.pick_up(c)
					var f: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
					f.name = "Player2"
					f.set_multiplayer_authority(2)
					world.add_child(f)
					var fp: Vector3 = player.global_position + ship.global_basis * Vector3(-1.4, 0, 0)
					f.net_pos = fp
					f.global_position = fp
					f.get_node("Visual").global_rotation.y = ship.global_rotation.y - PI / 2
					look(player.global_position + ship.global_basis * Vector3(-0.7, 1.6, 3.4), player.global_position + ship.global_basis * Vector3(-0.7, 0.9, 0))
			"tide_low", "tide_high", "tide_sea_low", "tide_sea_high":
				var pool: Node3D = null
				for n in get_nodes_in_group("tide_pool"):
					pool = n
				if pool == null:
					continue
				var T = load("res://scripts/world/tides.gd")
				# Find an hour of day 3 at low / high water.
				day = 3
				var want := 0.0 if name.ends_with("low") else 1.0
				var best := 9.0
				for i in 96:
					var hh := 7.0 + i * 0.1
					var d := absf(T.level_at(day, hh) - want)
					if d < best:
						best = d
						hour = hh
				if name.begins_with("tide_sea"):
					# From the channel, up the cove into the pool.
					look(pool.to_global(Vector3(1.5, 2.6, -pool.RZ - 9.0)), pool.to_global(Vector3(0, 0.4, 0)))
				else:
					look(pool.to_global(Vector3(-pool.RX - 4.0, 4.5, -pool.RZ - 6.0)), pool.to_global(Vector3(0, 0.3, 0)))
		await frames(40)
		var img := root.get_viewport().get_texture().get_image()
		img.save_png(out_dir.path_join(prefix + name + ".png"))
		print("saved ", name)
	quit(0)
