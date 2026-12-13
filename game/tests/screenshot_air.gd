extends SceneTree
# Air / weather look sheet: renders a set of fixed views (distant islands, a voyage
# shot from the ship mid-flight, morning mist, drizzle, dusk, cliffs close up) with a
# free camera. Needs a display (xvfb-run). From the game folder:
#   godot --path . --resolution 1280x720 --script res://tests/screenshot_air.gd -- <prefix> [only_name]
# Saves /tmp/shots/<prefix>_<name>.png. Weather is set through LookWeather when it exists.

# name, camera position, yaw, pitch (degrees), hour, weather, ship offset (or null)
const SHOTS := [
	["isles_noon", Vector3(10, 26, 150), 8.0, -4.0, 12.0, "clear", null],
	["isles_wide", Vector3(120, 70, 420), 20.0, -7.0, 15.0, "clear", null],
	["isles_east", Vector3(150, 40, 60), -70.0, -5.0, 10.0, "clear", null],
	["isles_west", Vector3(220, 55, 120), 85.0, -4.0, 9.5, "clear", null],
	["voyage", Vector3(0, 0, 0), 45.0, -3.0, 11.0, "clear", "bank"],
	["voyage_in", Vector3(0, 0, 0), 45.0, -3.0, 11.0, "clear", "bank_in"],
	["voyage_dusk", Vector3(0, 0, 0), 60.0, -4.0, 17.6, "clear", Vector3(-160, 45, -120)],
	["mist_morning", Vector3(30, 14, 140), -20.0, -6.0, 7.0, "mist", null],
	["drizzle", Vector3(30, 12, 140), 10.0, -5.0, 14.0, "drizzle", null],
	["dusk", Vector3(-20, 22, 150), 60.0, -3.0, 18.2, "clear", null],
	["night", Vector3(120, 70, 420), 20.0, -7.0, 22.5, "clear", null],
	["cliffs_close", Vector3(-275, 22, 420), 30.0, -14.0, 10.5, "clear", null],
]

var args: PackedStringArray
var prefix := "shot"
var only := ""


func _initialize() -> void:
	args = OS.get_cmdline_user_args()
	if args.size() > 0:
		prefix = args[0]
	if args.size() > 1:
		only = args[1]
	var scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	go.call_deferred(scene)


func go(scene: Node) -> void:
	for i in 5:
		await process_frame
	var clock = root.get_node("GameClock")
	var cam := Camera3D.new()
	cam.far = 4000.0
	cam.fov = 70.0
	scene.add_child(cam)
	cam.current = true
	var weather_script = null
	if ResourceLoader.exists("res://scripts/art/look_weather.gd"):
		weather_script = load("res://scripts/art/look_weather.gd")
	var ship: Node3D = scene.get_node_or_null("Pelicarn")
	var ship_home: Transform3D = ship.global_transform if ship else Transform3D.IDENTITY
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	# No HUD in these shots.
	for n in scene.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	for s in SHOTS:
		if only != "" and not (s[0] in only.split(",")):
			continue
		clock.skip_to_hour(float(s[4]))
		if weather_script:
			weather_script.set_weather(self, s[5], true)
		var pos: Vector3 = s[1]
		if ship:
			ship.global_transform = ship_home
		if s[6] != null and ship:
			ship.global_position = s[6] if s[6] is Vector3 else _before_bank(scene, 75.0 if s[6] == "bank" else 0.0)
			# Camera at the port rail, looking out ahead to the left.
			pos = ship.global_position + Vector3(-9, 12, 5)
		cam.global_position = pos
		cam.global_rotation = Vector3(deg_to_rad(float(s[3])), deg_to_rad(float(s[2])), 0)
		for i in 50:
			await process_frame
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("/tmp/shots/%s_%s.png" % [prefix, s[0]])
		print("shot ", s[0])
	quit()


## A spot on the Puffin Isle -> Bramble Isle route `ahead` m before a cloud bank
## (so the voyage shot looks into the clouds), at cruising height.
func _before_bank(scene: Node, ahead: float) -> Vector3:
	var air = scene.get_node_or_null("LookAir")
	# Without LookAir (older builds): where its first bank on this route sits.
	var best := Vector3(16.0 + ahead, 42.0, -261.0 + ahead)
	if air == null:
		return best
	var best_d := INF
	for b in air.get("_banks"):
		var c: Vector3 = b.centre
		if c.z > -60.0 or c.z < -460.0:
			continue
		if absf(c.x) < best_d:
			best_d = absf(c.x)
			best = Vector3(c.x + ahead, c.y - 8.0, c.z + ahead)
	return best
