extends SceneTree
# Maren's lookout (scripts/world/puffin_lookout.gd): the split rock by day, the
# dusk flight from the rock (eye level and the group overhead), from behind a
# player crouched at the rock, and from the beach. Needs a display (xvfb-run).
# From game/:
#   godot --path . --resolution 1600x900 --script res://tests/screenshot_lookout.gd -- <out_dir> [prefix] [names]
# Saves <out_dir>/<prefix><name>.png.

const SHOTS := ["rock_day", "pair", "overhead", "crouched", "landing", "beach", "day_trip"]

var out_dir := "/tmp/shots"
var prefix := "lk_"
var only := []
var world: Node3D
var cam: Camera3D
var clock: Node
var hour := 12.0
var lk: Node3D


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
	if lk:
		lk.set("_hour", hour)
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


func at(f: float, s: float, y: float) -> Vector3:
	return lk.to_global(lk._at(f, s, y))


func go() -> void:
	clock = root.get_node("GameClock")
	var tut := root.get_node_or_null("Tutorial")
	if tut and tut.has_method("skip"):
		tut.call("skip")
	lk = world.get_node("Island/PuffinLookout")
	var player := world.get_node("Player") as CharacterBody3D
	cam = Camera3D.new()
	cam.far = 4000.0
	cam.fov = 62.0
	world.add_child(cam)
	cam.current = true
	await frames(10)
	var hps: float = lk.hours_per_second()
	var dusk0: float = lk.DUSK_PASSES[0]
	var dur: float = lk.PASS_SECONDS * hps
	var cross: float = lk._cross_u()
	for name in SHOTS:
		if not only.is_empty() and not only.has(name):
			continue
		player.global_position = Vector3(0, -50, 0)
		match name:
			"rock_day":
				hour = 15.0
				cam.global_position = at(-9.0, -6.0, 3.0)
				cam.look_at(at(2.0, 0.0, 0.8))
			"pair":
				hour = dusk0 + dur * 0.40
				cam.global_position = at(0.6, 0.0, 1.0)
				cam.look_at(at(14.0, 8.0, -4.5))
			"overhead":
				hour = dusk0 + dur * (cross - 0.012)
				cam.global_position = at(-0.8, -0.4, 0.9)
				cam.look_at(at(10.0, -2.0, 3.5))
			"crouched":
				hour = dusk0 + dur * (cross - 0.006)
				player.global_position = at(-1.4, 0.0, 0.0) + Vector3(0, 0.1, 0)
				player.set("crouching", true)
				cam.global_position = at(-6.5, -3.0, 2.4)
				cam.look_at(at(3.0, 0.5, 1.6))
			"landing":
				hour = dusk0 + dur * 0.985
				cam.global_position = at(-4.0, -3.0, 2.0)
				cam.look_at(lk.to_global(lk.near_burrow))
			"beach":
				hour = dusk0 + dur * (cross - 0.01)
				cam.global_position = Vector3(-6, 3.2, -30)
				cam.look_at(lk.to_global(lk.spot + Vector3(0, 3, 0)))
			"day_trip":
				hour = lk.DAY_TRIPS[0] + lk.TRIP_SECONDS * hps * 0.3
				cam.global_position = at(-3.0, -5.0, 2.2)
				cam.look_at(at(4.0, 8.0, 2.5))
		await frames(30)
		var img := root.get_viewport().get_texture().get_image()
		img.save_png(out_dir.path_join(prefix + name + ".png"))
		print("saved ", name)
	quit(0)
