extends SceneTree
# Cliff and terrain look sheet for every island: an aerial three-quarter view and
# a low view from the sea at the island's highest coast (cliffs, crags, mesas).
# From the game folder (needs a display, e.g. xvfb-run -a):
#   godot --path . --resolution 1280x720 --script res://tests/screenshot_cliffs.gd -- <out dir> <prefix> [ids...] [views=aerial,coast,close]
# Ids: puffin_isle bramble_isle shell_cay redrock frostbell + the IslandsDB ids.
var scene
var out_dir := "/tmp/shots/cliffs"
var prefix := "cl_"
var ids := ["puffin_isle", "gullrock", "saltmere", "hollowwood", "reedmarsh", "bramble_isle", "coral_isles",
	"shell_cay", "dune_spur", "redrock", "eagle_crags", "frostbell", "cloudreach"]
var views := ["aerial", "coast", "close"]
## Hand-made islands: node path and the direction (from the centre) of their rocky side.
const HAND := {
	"puffin_isle": ["Island", Vector3(-0.35, 0, -1)],
	"bramble_isle": ["BrambleIsle", Vector3(0.3, 0, -1)],
	"shell_cay": ["ShellCay", Vector3(-1, 0, -0.4)],
	"redrock": ["Redrock", Vector3(0.2, 0, -1)],
	"frostbell": ["Frostbell", Vector3(-0.2, 0, -1)],
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var rest: Array = []
	for a in args:
		if a.begins_with("views="):
			views = a.substr(6).split(",")
		else:
			rest.append(a)
	if rest.size() > 0:
		out_dir = rest[0]
	if rest.size() > 1:
		prefix = rest[1]
	if rest.size() > 2:
		ids = rest.slice(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://pelicarn_save.json"))
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	go.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


## Centre and the outward direction of the island's highest coast.
func _target(id: String) -> Array:
	if HAND.has(id):
		var n: Node3D = scene.get_node(HAND[id][0])
		return [n.global_position, (HAND[id][1] as Vector3).normalized(), 10.0]
	var island: Node3D = scene.get_node("WildIslands/" + id)
	var c := island.global_position
	var best := Vector3(0, 0, -1)
	var best_h := -99.0
	var areas: Dictionary = load("res://scripts/world/island_terrain.gd").areas(island)
	for name in areas:
		var ar: Dictionary = areas[name]
		if not (ar.kind in ["cliffs", "crag", "plateau", "point", "rocks", "hill"]):
			continue
		var g: Vector3 = ar.global
		var d := Vector3(g.x - c.x, 0, g.z - c.z)
		var score := g.y - c.y + d.length() * 0.05 + (6.0 if ar.kind == "cliffs" else 0.0)
		if score > best_h and d.length() > 5.0:
			best_h = score
			best = d.normalized()
	return [c, best, maxf(best_h, 6.0)]


## Distance from the centre to where the land along `dir` meets the sea (or the rim).
func _coast(c: Vector3, dir: Vector3, _h: float) -> float:
	var space := root.world_3d.direct_space_state
	var last := 30.0
	var r := 20.0
	while r < 160.0:
		var p := c + dir * r
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 120, 0), p + Vector3(0, -40, 0))
		var hit := space.intersect_ray(q)
		if hit.is_empty() or (hit.position as Vector3).y < c.y + 0.6:
			return last
		last = r
		r += 2.0
	return last


func go() -> void:
	await frames(5)
	var tut: Variant = root.get_node_or_null("Tutorial")
	if tut:
		tut.skip()
	var wl: Variant = root.get_node_or_null("Wildlife")
	if wl:
		wl.enabled = false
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
	var player: Node3D = scene.get_node("Player")
	DirAccess.make_dir_recursive_absolute(out_dir)
	for id in ids:
		var t := _target(id)
		var c: Vector3 = t[0]
		var dir: Vector3 = t[1]
		var side := dir.cross(Vector3.UP).normalized()
		player.global_position = c + Vector3(0, 2.5, 30)
		var R := _coast(c, dir, t[2])
		var shots := {
			"aerial": [c + dir * (R + 75.0) + side * 60.0 + Vector3(0, 62, 0), c + dir * R * 0.55],
			"coast": [c + dir * (R + 42.0) + side * 24.0 + Vector3(0, 6, 0), c + dir * R + Vector3(0, 5, 0)],
			"close": [c + dir * (R + 13.0) - side * 13.0 + Vector3(0, 3, 0), c + dir * (R - 2.0) + side * 5.0 + Vector3(0, 6, 0)],
		}
		for v in views:
			if not shots.has(v):
				continue
			cam.global_position = shots[v][0]
			cam.look_at(shots[v][1], Vector3.UP)
			await frames(14)
			var img := root.get_viewport().get_texture().get_image()
			img.save_png("%s/%s%s_%s.png" % [out_dir, prefix, id, v])
			print("shot ", id, " ", v)
	quit()
