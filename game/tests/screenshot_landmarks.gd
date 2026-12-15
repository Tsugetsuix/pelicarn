extends SceneTree
# Approach, aerial and close views of the four hand-built islands (Bramble Isle, Shell Cay,
# Redrock, Frostbell) for the landmark pass. Needs a display (xvfb-run -a):
#   godot --path . --resolution 1600x900 --script res://tests/screenshot_landmarks.gd -- <out dir> <prefix> [island ...]
# Islands: BrambleIsle ShellCay Redrock Frostbell. Views are [camera, target] in island-local metres.
const VIEWS := {
	"BrambleIsle": {
		"approach": [Vector3(0, 12, 78), Vector3(0, 4, -20)],
		"aerial": [Vector3(60, 55, 70), Vector3(0, 1, -10)],
		"oak": [Vector3(22, 6, -4), Vector3(3, 8, -31)],
		"hives": [Vector3(-9, 3.2, -9), Vector3(-17, 1.8, -20)],
		"path": [Vector3(2, 3.2, 34), Vector3(0, 1.6, 8)],
	},
	"ShellCay": {
		"approach": [Vector3(0, 12, 78), Vector3(0, 3, -10)],
		"aerial": [Vector3(60, 55, 70), Vector3(0, 1, -10)],
		"shell": [Vector3(8, 3.5, 46), Vector3(15, 2, 31)],
		"shell_side": [Vector3(30, 3, 38), Vector3(15, 2.5, 30)],
		"jetty": [Vector3(-34, 4, 34), Vector3(-45, 1.8, 17)],
		"palms": [Vector3(20, 3, 8), Vector3(36, 3, -6)],
	},
	"Redrock": {
		"approach": [Vector3(0, 12, 78), Vector3(0, 5, -20)],
		"aerial": [Vector3(60, 55, 70), Vector3(0, 1, -10)],
		"arch": [Vector3(4, 4, -6), Vector3(0, 6, -31)],
		"banks": [Vector3(-16, 3, 12), Vector3(-33, 1.8, 20)],
	},
	"Frostbell": {
		"approach": [Vector3(0, 12, 78), Vector3(0, 5, -20)],
		"aerial": [Vector3(60, 55, 70), Vector3(0, 1, -10)],
		"boulders": [Vector3(-8, 3, 0), Vector3(-20, 2, -22)],
		"bell": [Vector3(6, 3.5, -8), Vector3(12, 2.5, -24)],
		"tracks": [Vector3(12, 6, 16), Vector3(6, 1.5, -2)],
	},
}
var scene
var out_dir := "/tmp/shots"
var prefix := ""
var only: Array = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	if args.size() > 1:
		prefix = args[1]
	if args.size() > 2:
		only = args.slice(2)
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
	for id in VIEWS:
		if not only.is_empty() and not (id in only):
			continue
		var island: Node3D = scene.get_node(id)
		var c := island.global_position
		player.global_position = c + Vector3(0, 2.5, 50)
		for v in VIEWS[id]:
			cam.global_position = c + VIEWS[id][v][0]
			cam.look_at(c + VIEWS[id][v][1], Vector3.UP)
			await frames(30)
			root.get_viewport().get_texture().get_image().save_png("%s/%s%s_%s.png" % [out_dir, prefix, id, v])
			print("shot ", id, " ", v)
	quit()
