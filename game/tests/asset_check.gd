extends SceneTree
## Checks every model the Blender scripts made (everything under res://assets
## that is a .glb) against simple budgets, so a rebuilt model that got much
## heavier, or a prop that lost its collision entry, is caught before it ships.
##
##   godot --headless --path game --script res://tests/asset_check.gd
##   godot --headless --path game --script res://tests/asset_check.gd -- list
##
## "list" prints every model with its numbers, heaviest first.
## Prints PASS/FAIL lines and "TOTAL FAILURES: n" at the end.
##
## Budgets (per model, for one folder of res://assets). "tris" = triangles
## drawn, "surfaces" = mesh pieces with their own material (roughly draw calls).
## They are set a bit above the heaviest model when the check was written
## (2026-12-13), so they guard against surprises, not against today's models.
## Raise one on purpose, with a note, when a heavier model is wanted.
const BUDGETS := {
	# 56 creatures: average 15k tris, 24 surfaces (after joining parts per
	# pivot, 2026-12-13; was 43). Many can be on screen at once (wildlife),
	# so this is the folder where lighter models pay off most.
	"creatures": {"tris": 42000, "surfaces": 72},
	"props": {"tris": 2000, "surfaces": 16},
	"care": {"tris": 19000, "surfaces": 52},
	"stations": {"tris": 5500, "surfaces": 80},
	"flight": {"tris": 9500, "surfaces": 22},
	"life": {"tris": 4500, "surfaces": 42},
	# npc.glb holds every face, hair, hat and extra; one NPC draws about 20k of it.
	"characters": {"tris": 100000, "surfaces": 110},
	"ship": {"tris": 90000, "surfaces": 210},
}
const DEFAULT_BUDGET := {"tris": 30000, "surfaces": 24}
const COLLISION_JSON := "res://assets/props/collision.json"

var failures := 0


func _initialize() -> void:
	var list_mode := "list" in OS.get_cmdline_user_args()
	var files: Array[String] = []
	_find_glbs("res://assets", files)
	files.sort()
	var rows: Array[Dictionary] = []
	for path in files:
		var packed := load(path) as PackedScene
		if packed == null:
			_fail("%s does not load" % path)
			continue
		var root := packed.instantiate()
		var stats := {"tris": 0, "surfaces": 0, "meshes": 0}
		_measure(root, stats)
		root.free()
		stats["path"] = path
		stats["folder"] = path.trim_prefix("res://assets/").get_slice("/", 0)
		rows.append(stats)
		if stats.meshes == 0:
			_fail("%s has no meshes" % path)
	_check_budgets(rows)
	_check_collision_list(files)
	if list_mode:
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.tris > b.tris)
		for r in rows:
			print("%7d tris %3d surfaces  %s" % [r.tris, r.surfaces, r.path])
	var heaviest := {}
	for r in rows:
		if not heaviest.has(r.folder) or r.tris > heaviest[r.folder].tris:
			heaviest[r.folder] = r
	for folder in heaviest:
		print("heaviest in %s: %s (%d tris, %d surfaces)" % [folder, heaviest[folder].path.get_file(),
			heaviest[folder].tris, heaviest[folder].surfaces])
	print("%d models checked" % rows.size())
	print("TOTAL FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)


func _find_glbs(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_find_glbs(dir_path.path_join(sub), out)
	for f in dir.get_files():
		if f.ends_with(".glb"):
			out.append(dir_path.path_join(f))


func _measure(node: Node, stats: Dictionary) -> void:
	var mi := node as MeshInstance3D
	# Invisible collider meshes (named -convcolonly in Blender, or hidden) aren't drawn.
	if mi and mi.mesh and mi.visible and mi.layers != 0:
		stats.meshes += 1
		var mesh := mi.mesh
		for s in mesh.get_surface_count():
			stats.surfaces += 1
			var arrays := mesh.surface_get_arrays(s)
			var idx: Variant = arrays[Mesh.ARRAY_INDEX]
			if idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0:
				stats.tris += (idx as PackedInt32Array).size() / 3
			else:
				stats.tris += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	for child in node.get_children():
		_measure(child, stats)


func _check_budgets(rows: Array[Dictionary]) -> void:
	var over := 0
	for r in rows:
		var b: Dictionary = BUDGETS.get(r.folder, DEFAULT_BUDGET)
		if r.tris > b.tris:
			_fail("%s has %d triangles (budget for %s: %d)" % [r.path, r.tris, r.folder, b.tris])
			over += 1
		if r.surfaces > b.surfaces:
			_fail("%s has %d surfaces (budget for %s: %d)" % [r.path, r.surfaces, r.folder, b.surfaces])
			over += 1
	if over == 0:
		print("PASS every model is within its folder's budget")


## Props get their solid collider from collision.json (see Solidify). A prop
## missing there is walked through; an entry without a model is a leftover.
func _check_collision_list(files: Array[String]) -> void:
	var f := FileAccess.open(COLLISION_JSON, FileAccess.READ)
	if f == null:
		_fail("%s is missing" % COLLISION_JSON)
		return
	var data: Variant = JSON.parse_string(f.get_as_text())
	if not data is Dictionary:
		_fail("%s is not a JSON object" % COLLISION_JSON)
		return
	var props: Array[String] = []
	for path in files:
		if path.begins_with("res://assets/props/"):
			props.append(path.get_file().get_basename())
	var missing: Array[String] = []
	for p in props:
		if not (data as Dictionary).has(p):
			missing.append(p)
	var stale: Array[String] = []
	for key: String in (data as Dictionary).keys():
		if not key.begins_with("_") and not key in props:
			stale.append(key)
	if missing.is_empty():
		print("PASS every prop model has a collision entry")
	else:
		_fail("props without a collision entry in collision.json: %s" % ", ".join(missing))
	if stale.is_empty():
		print("PASS every collision entry has a prop model")
	else:
		_fail("collision.json entries without a model: %s" % ", ".join(stale))


func _fail(msg: String) -> void:
	failures += 1
	print("FAIL ", msg)
