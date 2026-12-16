extends SceneTree
# Top-down, aerial and eye-level screenshots of the generated islands (terrain check).
# From the game folder (needs a display, e.g. xvfb-run -a):
#   godot --path . --resolution 1280x720 --script res://tests/screenshot_islands.gd -- <out dir> <prefix> [ids...]
# Default islands: gullrock saltmere hollowwood reedmarsh cloudreach.
var scene
var out_dir := "/tmp/shots"
var prefix := "island_"
var ids := ["gullrock", "saltmere", "hollowwood", "reedmarsh", "cloudreach"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	if args.size() > 1:
		prefix = args[1]
	if args.size() > 2:
		ids = args.slice(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://pelicarn_save.json"))
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	go.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func go() -> void:
	await frames(5)
	var tut: Variant = root.get_node_or_null("Tutorial")
	if tut:
		tut.skip()
	root.get_node("GameClock").skip_to_hour(11.0)
	load("res://scripts/art/look_weather.gd").set_weather(self, "clear", true)
	var hud: Variant = scene.get_node_or_null("HUD")
	if hud:
		hud.visible = false
	var cam := Camera3D.new()
	cam.far = 3000.0
	cam.fov = 60.0
	scene.add_child(cam)
	cam.make_current()
	var player: Node3D = scene.get_node("Player")
	DirAccess.make_dir_recursive_absolute(out_dir)
	for id in ids:
		var island: Node3D = scene.get_node("WildIslands/" + id)
		var c := island.global_position
		player.global_position = c + Vector3(0, 2.5, 50)
		var views := {
			"top": [c + Vector3(0, 240, 0.01), c],
			"aerial": [c + Vector3(85, 75, 150), c + Vector3(0, 0, -10)],
			"eye": [c + Vector3(0, 3.6, 45), c + Vector3(0, 3.0, 0)],
		}
		# "land": a close look at the island's landmark from the landing side (pass 2).
		var lm: Node3D = null
		var lmk: Node = island.get_node_or_null("Landmarks")
		if lmk:
			for nm in ["FlowerArch", "ClockTower", "HollowOak", "StiltHut", "Market", "Butte", "EagleSpire", "Waterfall", "KeeperCottage"]:
				if lmk.get_node_or_null(nm):
					lm = lmk.get_node(nm)
					break
		if lm:
			var lp := lm.global_position
			var to_land := (c + Vector3(0, 0, 28) - lp)
			to_land.y = 0.0
			to_land = to_land.normalized()
			views["land"] = [lp + to_land * 34.0 + Vector3(0, 8, 0), lp + Vector3(0, 6, 0)]
		var only := OS.get_environment("SHOT_VIEWS")  # e.g. "land,aerial"
		for v in views:
			if only != "" and not (v in only.split(",")):
				continue
			cam.global_position = views[v][0]
			cam.look_at(views[v][1], Vector3.UP if v != "top" else Vector3.FORWARD)
			await frames(30 if v == "top" else 12)
			var img := root.get_viewport().get_texture().get_image()
			img.save_png("%s/%s%s_%s.png" % [out_dir, prefix, id, v])
			print("shot ", id, " ", v)
	quit()
