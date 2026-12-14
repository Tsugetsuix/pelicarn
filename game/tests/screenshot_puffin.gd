extends SceneTree
# Puffin Isle look sheet: wide views of the home island and its tall cliffs.
# From the game folder (needs a display, e.g. xvfb-run -a):
#   godot --path . --resolution 1280x720 --script res://tests/screenshot_puffin.gd -- <out dir> <prefix> [views]
var scene
var out_dir := "/tmp/shots/puffin"
var prefix := "pi_"
## Optional third argument: comma-separated view names to shoot (default all).
var only: PackedStringArray = []
## name -> [camera position, look-at point]
const VIEWS := {
	"arrival": [Vector3(70, 45, 165), Vector3(0, 6, -10)],
	"north": [Vector3(-40, 30, -190), Vector3(0, 12, -40)],
	"west": [Vector3(-170, 22, 10), Vector3(-40, 12, -10)],
	"top": [Vector3(0, 260, 0.01), Vector3(0, 0, 0)],
	"slope": [Vector3(4, 4.5, -8), Vector3(16, 12, -60)],
	"clifftop": [Vector3(-30, 24, -70), Vector3(20, 10, -60)],
	"ledges": [Vector3(30, 6, -118), Vector3(0, 10, -82)],
	"beach": [Vector3(-8, 3.2, 26), Vector3(-30, 8, -30)],
	# Round 4: the ramp west from the colony slope's top, and the cliff path
	# up from the north sea landing.
	"ramp": [Vector3(26, 21, -86), Vector3(-20, 20, -76)],
	"landing": [Vector3(-80, 9, -108), Vector3(-40, 5, -78)],
	"path": [Vector3(-60, 30, -150), Vector3(-30, 8, -85)],
	# v1 art pass: the concept pictures' framings (island from above the
	# south-east sea; the landing beach and rock pools; the burrow meadow).
	"concept_aerial": [Vector3(135, 105, 75), Vector3(-5, 0, -8)],
	"concept_hut": [Vector3(-14.5, 5.5, 21.5), Vector3(-27, 3, 11)],
	"concept_pools": [Vector3(12, 5.5, 44), Vector3(30, 1.0, 18)],
	"concept_beach": [Vector3(-14, 4.5, 40), Vector3(20, 2, 10)],
	"concept_meadow": [Vector3(-10, 3.2, -10), Vector3(-20, 8, -60)],
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	if args.size() > 1:
		prefix = args[1]
	if args.size() > 2:
		only = args[2].split(",")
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
	root.get_node("GameClock").skip_to_hour(10.5)
	load("res://scripts/art/look_weather.gd").set_weather(self, "clear", true)
	var hud: Variant = scene.get_node_or_null("HUD")
	if hud:
		hud.visible = false
	var cam := Camera3D.new()
	cam.far = 3000.0
	cam.fov = 55.0
	scene.add_child(cam)
	cam.make_current()
	DirAccess.make_dir_recursive_absolute(out_dir)
	await frames(30)
	for v in VIEWS:
		if not only.is_empty() and not v in only:
			continue
		cam.global_position = VIEWS[v][0]
		cam.look_at(VIEWS[v][1], Vector3.UP if v != "top" else Vector3.FORWARD)
		await frames(14 if v != "top" else 30)
		root.get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, v])
		print("shot ", v)
	quit()
