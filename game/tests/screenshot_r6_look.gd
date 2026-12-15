extends SceneTree
# Round 6 look check: the same few views before and after the look fixes (meadow at
# eye level, Puffin Isle from the deck, a swimmer beside the ship, Saltmere roofs and
# chimneys, flying into a cloud bank). Needs a display (xvfb-run). From the game folder:
#   godot --path . --resolution 1600x900 --script res://tests/screenshot_r6_look.gd -- <out_dir> <prefix> [only,names]
# Saves <out_dir>/<prefix><name>.png.

const SHOTS := [
	# name, hour
	["meadow", 10.5],
	["grass", 10.0],
	["from_ship", 11.0],
	["swim", 11.5],
	["saltmere", 14.0],
	["saltmere_roofs", 14.0],
	["bank", 11.0],
	["haze", 12.0],
]

var out_dir := "/tmp/shots"
var prefix := "r6_"
var only := []
var world: Node3D
var cam: Camera3D
var clock: Node
var hour := 11.0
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


func go() -> void:
	clock = root.get_node("GameClock")
	var tut := root.get_node_or_null("Tutorial")
	if tut and tut.has_method("skip"):
		tut.call("skip")
	player = world.get_node("Player") as CharacterBody3D
	cam = Camera3D.new()
	cam.far = 4000.0
	cam.fov = 60.0
	world.add_child(cam)
	cam.current = true
	await frames(10)
	var weather: GDScript = load("res://scripts/art/look_weather.gd")
	var grass: GDScript = load("res://scripts/art/look_grass.gd")
	var ship := world.get_node_or_null("Pelicarn") as Node3D
	var ship_home := ship.global_transform
	for s in SHOTS:
		if not only.is_empty() and not (s[0] in only):
			continue
		hour = s[1]
		weather.call("set_weather", self, "clear", true)
		ship.global_transform = ship_home
		var swim: bool = s[0] == "swim"
		player.visible = swim
		player.process_mode = Node.PROCESS_MODE_INHERIT if swim else Node.PROCESS_MODE_DISABLED
		var pl: Array = _place(s[0], ship)
		if pl.is_empty():
			print("skip ", s[0])
			continue
		if swim:
			player.global_position = pl[2]
			player.velocity = Vector3.ZERO
		else:
			player.global_position = pl[0] + Vector3(0, -30, 0)   # keeps wildlife and the grass near
		cam.global_position = pl[0]
		cam.look_at(pl[1], Vector3.UP)
		await frames(20)
		grass.call("build_all_now", self)
		await frames(50)
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("%s/%s%s.png" % [out_dir, prefix, s[0]])
		print("shot ", s[0], " player y ", player.global_position.y)
	quit()


func _area(island_id: String, area: String) -> Vector3:
	for n in world.find_children("*", "Node3D", true, false):
		if n.get("island_id") == island_id and n.has_meta("areas"):
			var ar: Dictionary = n.get_meta("areas")
			if ar.has(area):
				return ar[area].global
	return Vector3.INF


## [camera position, look-at point, (swimmer position)]
func _place(where: String, ship: Node3D) -> Array:
	match where:
		"meadow":
			return [Vector3(-10, 3.2, -10), Vector3(-20, 8, -60)]
		"grass":
			return [Vector3(12, 4.2, 2), Vector3(4, 2.6, -10)]
		"from_ship":
			return [ship.global_position + Vector3(-6, 13, 4), Vector3(-10, 8, -30)]
		"swim":
			var at := ship.global_position + Vector3(17, -0.6, -4)
			return [at + Vector3(3.5, 1.0, 4.5), at + Vector3(-4, 1.2, -6), at]
		"saltmere":
			var c := _area("saltmere", "Old Town")
			if c == Vector3.INF:
				return []
			return [c + Vector3(-8, 3.2, 14), c + Vector3(2, 1.5, -6)]
		"saltmere_roofs":
			var c := _area("saltmere", "Old Town")
			if c == Vector3.INF:
				return []
			return [c + Vector3(-40, 28, 55), c + Vector3(0, 6, 0)]
		"bank":
			ship.global_position = _on_route(_before_bank(0.0))
			return [ship.global_position + Vector3(-9, 12, 5), ship.global_position + Vector3(-60, 8, -55)]
		"haze":
			return [Vector3(120, 70, 420), Vector3(-30, 0, -250)]
	return []


## A spot on the Puffin Isle -> Bramble Isle route `ahead` m before a cloud bank
## (same as screenshot_air.gd).
func _before_bank(ahead: float) -> Vector3:
	var air = world.get_node_or_null("LookAir")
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


## The point on the Puffin Isle -> Bramble Isle autopilot line (cruise height) nearest
## to `p`: where the ship really flies past that cloud bank.
func _on_route(p: Vector3) -> Vector3:
	var a := Vector3.INF
	var b := Vector3.INF
	for n in get_nodes_in_group("anchor"):
		if n.get("island_id") == "puffin_isle":
			a = (n as Node3D).global_position
		elif n.get("island_id") == "bramble_isle":
			b = (n as Node3D).global_position
	if a == Vector3.INF or b == Vector3.INF:
		return p
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	var q := a + ab * t
	q.y += 45.0
	print("  route point ", q, " (bank spot ", p, ")")
	return q
