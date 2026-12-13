extends SceneTree
# Screenshots of the ship's rooms with everything built, from a free camera
# placed in ship-local coordinates (so it works wherever the ship is moored).
#   xvfb-run -a godot --path . --resolution 1280x720 --script res://tests/screenshot_rooms.gd -- hour prefix [room ...]
# Rooms: head, head_back, workshop, galley, sickbay, maproom, aft (see VIEWS).
const VIEWS := {
	# name: [camera position, look-at point] in ship-local Godot coordinates
	"head": [Vector3(0, 10.6, -8.6), Vector3(0, 9.6, -17.5)],
	"head_back": [Vector3(-1.5, 10.4, -19.6), Vector3(1.0, 9.4, -10)],
	"workshop": [Vector3(-3.4, 10.4, 41.6), Vector3(-4.2, 9.2, 48.5)],
	"galley": [Vector3(4.6, 10.4, 41.6), Vector3(3.8, 9.2, 48.5)],
	"sickbay": [Vector3(-3.6, 10.4, 73.6), Vector3(-4.2, 9.2, 80.5)],
	"maproom": [Vector3(4.4, 10.4, 73.6), Vector3(3.8, 9.2, 80.5)],
	"aft": [Vector3(0, 13, 52), Vector3(0, 8.5, 72)],
}
var args: PackedStringArray
func _initialize() -> void:
	args = OS.get_cmdline_user_args()
	setup.call_deferred()
func setup() -> void:
	var progress: Node = root.get_node("Progress")
	progress.reset()
	progress.reputation = 20
	for id in ["enclosure_2", "galley", "workshop", "enclosure_3", "sick_bay", "map_room", "binoculars", "carry_crate", "rescue_cart", "crows_nest", "fog_lantern"]:
		if not progress.built.has(id):
			progress.built.append(id)
	var scene: Node = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	go.call_deferred(scene)
func go(scene: Node) -> void:
	root.get_node("GameClock").skip_to_hour(float(args[0]))
	for i in 5: await process_frame
	var ship: Node3D = scene.get_node("Pelicarn")
	var p: Node3D = scene.get_node("Player")
	p.global_position = ship.to_global(Vector3(0, 8.2, 20))
	var cam := Camera3D.new()
	cam.fov = 70
	scene.add_child(cam)
	cam.current = true
	var names: Array = Array(args.slice(2)) if args.size() > 2 else VIEWS.keys()
	DirAccess.make_dir_recursive_absolute("/tmp/r3_rooms_shots")
	for n in names:
		var v: Array = VIEWS[n]
		cam.global_position = ship.to_global(v[0])
		cam.look_at(ship.to_global(v[1]), Vector3.UP)
		for i in 30: await process_frame
		var img: Image = root.get_viewport().get_texture().get_image()
		img.save_png("/tmp/r3_rooms_shots/%s_%s.png" % [args[1], n])
		print("shot ", n)
	quit()
