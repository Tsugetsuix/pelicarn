extends SceneTree
# Round 7 effects check (playtests/round7_fix_list.md items 3, 5-10): the same
# views before and after: the north landing under Puffin Isle's cliffs, the
# shore rim and sea from the cliff path, wind streams from the ship at dusk,
# Gullrock's updrafts from the ship at dusk and night, clue sparkles, wildlife
# and the lighthouse beam at night. Needs a display (xvfb-run). From game/:
#   godot --path . --resolution 1600x900 --script res://tests/screenshot_r7_fx.gd -- <out_dir> <prefix> [only,names]
# Saves <out_dir>/<prefix><name>.png.

const SHOTS := [
	# name, hour
	["cliff", 15.0],
	["shore", 15.0],
	["sea_edge", 15.0],
	["streams", 19.2],
	["streams_day", 12.0],
	["stream_helm", 12.0],
	["updraft_dusk", 19.6],
	["updraft_night", 21.5],
	["updraft_glide", 21.5],
	["clue_night", 22.0],
	["clue_day", 12.0],
	["animal_night", 22.0],
	["lighthouse", 22.0],
]

var out_dir := "/tmp/shots"
var prefix := "r7_"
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
	var hap := root.get_node_or_null("Happenings")
	for s in SHOTS:
		if not only.is_empty() and not (s[0] in only):
			continue
		hour = s[1]
		weather.call("set_weather", self, "clear", true)
		if hap and hap.get("today") is Dictionary:
			hap.today["cloudy"] = false
			hap.today["moonlit"] = true
		player.visible = false
		player.process_mode = Node.PROCESS_MODE_DISABLED
		player.set("gliding", false)
		var pl: Array = await _place(s[0])
		if pl.is_empty():
			print("skip ", s[0])
			continue
		player.global_position = pl[2] if pl.size() > 2 else pl[0] + Vector3(0, -30, 0)
		cam.global_position = pl[0]
		cam.look_at(pl[1], Vector3.UP)
		await frames(10)
		grass.call("build_all_now", self)
		await frames(14)
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("%s/%s%s.png" % [out_dir, prefix, s[0]])
		print("shot ", s[0])
	quit()


func _center(island_id: String) -> Vector3:
	for n in get_nodes_in_group("anchor"):
		if n.get("island_id") == island_id:
			return (n as Node3D).global_position - Vector3(0, 0, 80)
	return Vector3.INF


func _area(island_id: String, area: String) -> Vector3:
	for n in world.find_children("*", "Node3D", true, false):
		if n.get("island_id") == island_id and n.has_meta("areas"):
			var ar: Dictionary = n.get_meta("areas")
			if ar.has(area):
				return ar[area].global
	return Vector3.INF


## Puts the player (hidden, frozen) at `p` and lets wildlife and ambient life
## come out round it.
func _visit(p: Vector3, n := 120) -> void:
	player.global_position = p
	await frames(n)


## [camera position, look-at point, (player position)]
func _place(where: String) -> Array:
	var cliffs := world.get_node_or_null("Island/PuffinCliffs")
	match where:
		"cliff":
			var land: Vector3 = cliffs.path_point(0.05)
			var out := Vector3(land.x, 0, land.z).normalized()
			var side := out.cross(Vector3.UP)
			return [land + out * 10.0 + side * 3.0 + Vector3(0, 2.2, 0), land + Vector3(0, 1.5, 0) - out * 2.0, land]
		"shore":
			var p: Vector3 = cliffs.path_point(0.45)
			var q: Vector3 = cliffs.path_point(0.0)
			var out := Vector3(q.x, 0, q.z).normalized()
			return [p + Vector3(0, 2.0, 0) + out * 1.0, q + out * 14.0 + Vector3(0, -2, 0), p]
		"sea_edge":
			var a := deg_to_rad(200.0)
			var top := Vector3(sin(a) * 78.0, 0, cos(a) * 78.0)
			top.y = cliffs._height_at(top)
			var out := Vector3(top.x, 0, top.z).normalized()
			return [top + Vector3(0, 3.0, 0) - out * 4.0, top + out * 60.0 + Vector3(0, -18, 0), top]
		"streams", "streams_day":
			var s: Dictionary = SkyDB.STREAMS[0]
			var along: Vector3 = (s.to - s.from).normalized()
			var side: Vector3 = along.cross(Vector3.UP).normalized()
			var at: Vector3 = s.from - along * 60.0 + side * 25.0 + Vector3(0, 4, 0)
			return [at, s.to + Vector3(0, -20, 0), at + Vector3(0, -40, 0)]
		"stream_helm":
			# Where a pilot sees a stream: just above and behind, looking along it.
			var s: Dictionary = SkyDB.STREAMS[0]
			var along: Vector3 = (s.to - s.from).normalized()
			var at: Vector3 = s.from + along * 40.0 + Vector3(0, 9, 0)
			return [at, at + along * 100.0 + Vector3(0, -8, 0), at + Vector3(0, -40, 0)]
		"updraft_dusk", "updraft_night":
			var c := _center("gullrock")
			if c == Vector3.INF:
				return []
			await _visit(c + Vector3(0, 30, 160), 30)
			return [c + Vector3(30, 55, 150), c + Vector3(0, 6, 0), c + Vector3(30, 20, 150)]
		"updraft_glide":
			# Gliding near a column: it shows, but stays thin and faint at night.
			var c := _center("gullrock")
			var u: Node3D = null
			for n in get_nodes_in_group("updraft"):
				if String(n.name).begins_with("Updraft_gullrock") and not String(n.name).ends_with("dock"):
					u = n
					break
			if u == null:
				return []
			player.set("gliding", true)
			var b := u.global_position
			return [b + Vector3(22, 10, 18), b + Vector3(0, 8, 0), b + Vector3(22, 6, 18)]
		"clue_night", "clue_day":
			var c := _center("gullrock")
			var best: Node3D = null
			for n in world.find_children("*", "Node3D", true, false):
				if n.get_script() and String(n.get_script().resource_path).ends_with("clue_spot.gd") \
						and (n as Node3D).global_position.distance_to(c) < 120.0 and n.is_active():
					best = n
					break
			if best == null:
				return []
			var p := best.global_position
			var dir := Vector3(p.x - c.x, 0, p.z - c.z).normalized()
			var eye := p + dir * 9.0 + Vector3(0, 2.0, 0)
			await _visit(eye, 30)
			return [eye, p + Vector3(0, 0.6, 0) - dir * 10.0, eye + Vector3(0, -1.6, 0)]
		"animal_night":
			var cove := _area("gullrock", "Seal Cove")
			if cove == Vector3.INF:
				return []
			await _visit(cove + Vector3(0, 1.0, 0), 90)
			var best: Node3D = null
			var bd := INF
			for n in get_nodes_in_group("wildlife"):
				var d := (n as Node3D).global_position.distance_to(cove)
				if d < bd:
					bd = d
					best = n
			if best == null:
				return []
			var p := best.global_position
			var eye := p + Vector3(5.0, 2.2, 5.0)
			player.global_position = eye + Vector3(0, -1.6, 0)
			await frames(10)
			return [eye, p + Vector3(0, 0.4, 0), eye + Vector3(0, -1.6, 0)]
		"lighthouse":
			var c := _center("gullrock")
			await _visit(c + Vector3(0, 5, 40), 40)
			var beam: Node3D = null
			for n in world.find_children("LighthouseBeam", "Node3D", true, false):
				if (n as Node3D).global_position.distance_to(c) < 150.0:
					beam = n
			if beam == null:
				return []
			var b := beam.global_position
			var away := Vector3(c.x - b.x, 0, c.z - b.z).normalized()
			var eye := b + away * 45.0
			eye.y = b.y - 4.0
			return [eye, b + Vector3(0, -2, 0), eye + Vector3(0, -10, 0)]
	return []
