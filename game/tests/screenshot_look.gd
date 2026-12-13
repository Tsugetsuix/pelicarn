extends SceneTree
# Grounded look sheet (art round 5): fixed views of the islands, the ship and the
# light at different hours, with a free camera and no HUD. Needs a display (xvfb-run):
#   godot --path . --resolution 1280x720 --script res://tests/screenshot_look.gd -- <out_dir> <prefix> [only,names] [classic]
# Saves <out_dir>/<prefix><name>.png. "classic" renders with LookProfile off (old toon look).
# Each shot: name, where (see _place), hour, weather.

const SHOTS := [
	["puffin_hill_11", "puffin_hill", 11.0, "clear"],
	["puffin_hill_golden", "puffin_hill", 17.3, "clear"],
	["puffin_beach_11", "puffin_beach", 11.0, "clear"],
	["puffin_beach_golden", "puffin_beach", 17.5, "clear"],
	["puffin_grass_close", "puffin_grass", 10.0, "clear"],
	["bramble_wood", "bramble", 10.5, "clear"],
	["saltmere_street", "saltmere", 14.0, "clear"],
	["gullrock_cliffs", "gullrock", 11.5, "clear"],
	["eagle_crags_snow", "eagle", 11.0, "clear"],
	["shell_cay", "shell", 12.0, "clear"],
	["ship_deck", "deck", 11.0, "clear"],
	["ship_planks", "planks", 15.0, "clear"],
	["ship_from_island", "ship_view", 16.0, "clear"],
	["creature", "creature", 11.0, "clear"],
	["night", "puffin_hill", 22.5, "clear"],
	["drizzle", "puffin_hill", 14.0, "drizzle"],
]

var out_dir := "/tmp/shots"
var prefix := "look_"
var only := []
var classic := false
var world: Node3D
var cam: Camera3D
var clock: Node
var hour := 11.0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out_dir = a[0]
	if a.size() > 1:
		prefix = a[1]
	if a.size() > 2 and a[2] != "" and a[2] != "all":
		only = Array(a[2].split(","))
	classic = "classic" in a
	DirAccess.make_dir_recursive_absolute(out_dir)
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
	var p := world.get_node("Player") as Node3D
	p.process_mode = Node.PROCESS_MODE_DISABLED
	p.visible = false
	cam = Camera3D.new()
	cam.far = 4000.0
	cam.fov = 60.0
	world.add_child(cam)
	cam.current = true
	await frames(10)
	var profile: GDScript = load("res://scripts/art/look_profile.gd") if ResourceLoader.exists("res://scripts/art/look_profile.gd") else null
	if profile and classic:
		profile.call("set_grounded", self, false)
	var weather: GDScript = load("res://scripts/art/look_weather.gd")
	var ship := world.get_node_or_null("Pelicarn") as Node3D
	for s in SHOTS:
		if not only.is_empty() and not (s[0] in only):
			continue
		hour = s[2]
		weather.call("set_weather", self, s[3], true)
		var pl: Array = _place(s[1], ship)
		if pl.is_empty():
			print("skip ", s[0])
			continue
		p.global_position = pl[0] + Vector3(0, -30, 0)   # keeps wildlife and the grass near
		cam.global_position = pl[0]
		cam.look_at(pl[1], Vector3.UP)
		var grass: GDScript = load("res://scripts/art/look_grass.gd") if ResourceLoader.exists("res://scripts/art/look_grass.gd") else null
		await frames(20)
		if grass:
			grass.call("build_all_now", self)
		await frames(40)
		var lg := world.get_node_or_null("LookGrass")
		if lg:
			var built := 0
			var inst := 0
			for c in lg.get_children():
				built += 1
				inst += (c as MultiMeshInstance3D).multimesh.instance_count
			print("  grass patches ", built, " clumps ", inst, " fields ", get_nodes_in_group("grass_field").size(), " queued ", lg.get("_queue").size())
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("%s/%s%s.png" % [out_dir, prefix, s[0]])
		print("shot ", s[0])
	quit()


func _area(island_id: String, area: String) -> Vector3:
	for n in world.find_children("*", "Node3D", true, false):
		if n.get("island_id") == island_id and n.has_meta("areas"):
			var ar: Dictionary = n.get_meta("areas")
			if ar.has(area):
				return ar[area].global
	return Vector3.INF


## [camera position, look-at point]
func _place(where: String, ship: Node3D) -> Array:
	match where:
		"puffin_hill":
			return [Vector3(30, 5.0, 14), Vector3(6, 2.5, -12)]
		"puffin_beach":
			return [Vector3(-8, 3.4, 42), Vector3(-26, 4.0, 14)]
		"puffin_grass":
			return [Vector3(12, 4.2, 2), Vector3(4, 2.6, -10)]
		"bramble":
			return [Vector3(-4, 3.6, -588), Vector3(-24, 2.5, -612)]
		"saltmere":
			var c := _area("saltmere", "Old Town")
			if c == Vector3.INF:
				return []
			return [c + Vector3(-8, 3.2, 14), c + Vector3(2, 1.5, -6)]
		"gullrock":
			var c := _area("gullrock", "Bird Cliffs")
			var m := _area("gullrock", "Clifftop Meadow")
			if c == Vector3.INF or m == Vector3.INF:
				return []
			var d := (c - m)
			d.y = 0
			return [m - d.normalized() * 6.0 + Vector3(0, 4.0, 0) + d.cross(Vector3.UP).normalized() * 6.0, c + Vector3(0, 4, 0)]
		"eagle":
			var c := _area("eagle_crags", "Snowfield")
			var s := _area("eagle_crags", "Summit Crags")
			if c == Vector3.INF:
				return []
			return [c + (c - s).normalized() * 18.0 + Vector3(0, 6, 0), s + Vector3(0, 6, 0)]
		"shell":
			return [Vector3(532, 4.0, -262), Vector3(510, 1.5, -300)]
		"deck":
			if ship == null:
				return []
			return [ship.to_global(Vector3(4, 10.6, 6)), ship.to_global(Vector3(-2, 8.5, 34))]
		"planks":
			if ship == null:
				return []
			return [ship.to_global(Vector3(3.5, 9.5, 12)), ship.to_global(Vector3(6.0, 8.0, 18))]
		"ship_view":
			if ship == null:
				return []
			return [Vector3(-22, 4.5, 40), ship.global_position + Vector3(0, 10, 0)]
		"creature":
			var c := world.get_node_or_null("InjuredPuffin") as Node3D
			if c == null:
				c = get_first_node_in_group("creature") as Node3D
			if c == null:
				return []
			var at := c.global_position
			return [at + Vector3(2.2, 1.3, 2.2), at + Vector3(0, 0.3, 0)]
	return []
