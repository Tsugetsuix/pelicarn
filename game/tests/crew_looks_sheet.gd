extends SceneTree
# Crew looks + emotes for the player model: checks and screenshot sheets.
#   xvfb-run -a godot --path . --resolution 1600x900 --script res://tests/crew_looks_sheet.gd -- <mode> [out_dir]
# Modes:
#   looks   the four crew looks, each from the front and the back (use --resolution 1800x620)
#   group   the four looks standing together seen from about 30 m
#   emotes  every emote in EMOTES, one per person (use --resolution 1800x620)
#   check   headless-safe logic check (no PNG): looks switch, body properties
#           crew_look / emote / emote_serial are followed, emotes stop on moving.
# PNGs go to out_dir (default /tmp/shots) as crew_<mode>.png. Prints FAILURES n.

const ANIM := "res://scripts/art/character_anim.gd"
const MODEL := "res://assets/characters/player/player.glb"
const BODY_SRC := """extends CharacterBody3D
var crew_look: int = 0
var emote: String = ""
var emote_serial: int = 0
var riding := false
var first_person := false
var carried = null
var walk := Vector3.ZERO
func _physics_process(delta: float) -> void:
	velocity.x = walk.x
	velocity.z = walk.z
	velocity.y -= 9.8 * delta
	move_and_slide()
"""
## Seconds into each emote clip for the pose sheet.
const POSE_AT := {"wave": 0.3, "cheer": 0.2, "point": 0.8, "clap": 0.25, "dance": 0.5, "shrug": 0.75, "sit": 1.0}

var failures := 0
var world: Node3D
var body_script: GDScript


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failures += 1


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var mode: String = args[0] if args.size() > 0 else "check"
	var out_dir: String = args[1] if args.size() > 1 else "/tmp/shots"
	body_script = GDScript.new()
	body_script.source_code = BODY_SRC
	body_script.reload()
	_make_world(mode != "check")
	match mode:
		"check":
			await _logic_check()
		"looks":
			await _sheet_looks(out_dir)
		"group":
			await _sheet_group(out_dir)
		"emotes":
			await _sheet_emotes(out_dir)
	print("FAILURES %d" % failures)
	quit(1 if failures > 0 else 0)


func _make_world(pretty: bool) -> void:
	world = Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	world.add_child(floor_body)
	if not pretty:
		return
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.62, 0.78, 0.86)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.8, 0.9)
	e.ambient_light_energy = 0.4
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.55, 0.72, 0.42)
	pm.material = gm
	ground.mesh = pm
	world.add_child(ground)
	# Same toon surface as in the game.
	var toon := load("res://scripts/art/look_toonify.gd")
	if toon:
		toon.call("attach", world)


## A body with Visual/Model like the player scene. Returns [body, model].
func _person(pos: Vector3, yaw_deg: float, look: int) -> Array:
	var body := CharacterBody3D.new()
	body.set_script(body_script)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.7
	cs.shape = cap
	cs.position.y = 0.85
	body.add_child(cs)
	var visual := Node3D.new()
	visual.name = "Visual"
	visual.rotation_degrees.y = yaw_deg
	body.add_child(visual)
	var model: Node3D = (load(MODEL) as PackedScene).instantiate()
	model.name = "Model"
	model.set_script(load(ANIM))
	visual.add_child(model)
	body.position = pos
	body.set("crew_look", look)
	world.add_child(body)
	return [body, model]


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _hat_shown(model: Node, i: int) -> bool:
	var h := model.find_child("Look%d_Hat" % i, true, false) as Node3D
	return h != null and h.visible


func _logic_check() -> void:
	var p := _person(Vector3.ZERO, 0.0, 0)
	var body: CharacterBody3D = p[0]
	var model: Node3D = p[1]
	await _frames(5)
	for i in 4:
		_check(model.find_child("Look%d_Hat" % i, true, false) != null, "model has Look%d_Hat" % i)
	_check(_hat_shown(model, 0) and not _hat_shown(model, 1), "look 0 by default")
	var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	for e in model.EMOTES:
		_check(ap.has_animation(str(model.EMOTE_CLIPS.get(e, e))), "clip for emote " + e)
	# Body property drives the look.
	body.set("crew_look", 2)
	await _frames(3)
	_check(model.get_crew_look() == 2 and _hat_shown(model, 2) and not _hat_shown(model, 0), "crew_look 2 from the body")
	var coat_ok := false
	for mi in model.find_children("Body", "MeshInstance3D", true, false):
		for s in (mi as MeshInstance3D).mesh.get_surface_count():
			var m := (mi as MeshInstance3D).get_surface_override_material(s)
			if (mi as MeshInstance3D).mesh.surface_get_material(s).resource_name == "coat" and m != null:
				coat_ok = true
	_check(coat_ok, "coat recoloured")
	# Two players with the same look share materials.
	var q := _person(Vector3(3, 0, 0), 0.0, 2)
	await _frames(3)
	var a_mat := _coat_mat(model)
	var b_mat := _coat_mat(q[1])
	_check(a_mat != null and a_mat == b_mat, "same look shares the coat material")
	body.set("crew_look", 0)
	await _frames(3)
	_check(_hat_shown(model, 0) and not _hat_shown(model, 2), "back to look 0")
	# Emotes through the body (as the network would).
	await _frames(10)
	body.set("emote", "dance")
	body.set("emote_serial", 1)
	await _frames(3)
	_check(model.current_emote() == "dance", "emote from body serial")
	await _frames(20)
	_check(_cur(ap) == "dance", "dance clip playing (got %s)" % _cur(ap))
	body.set("walk", Vector3(2, 0, 0))
	await _frames(6)
	body.set("walk", Vector3.ZERO)
	_check(model.current_emote() == "", "dance stops when moving")
	await _frames(20)
	model.play_emote("point")
	await _frames(10)
	_check(_cur(ap) == "point", "point plays (got %s)" % _cur(ap))
	var t0 := Time.get_ticks_msec()
	while model.current_emote() != "" and Time.get_ticks_msec() - t0 < 5000:
		await process_frame
	_check(model.current_emote() == "", "point ends by itself")
	model.play_emote("wave")
	await _frames(3)
	_check(model.current_emote() == "wave", "wave plays")
	model.play_emote("nonsense")
	_check(model.current_emote() == "", "unknown emote stops")
	body.set("emote", "sit")
	body.set("emote_serial", 2)
	await _frames(30)
	_check(_cur(ap) == "sit_ground", "sit uses sit_ground (got %s)" % _cur(ap))


func _cur(ap: AnimationPlayer) -> String:
	return str(ap.current_animation)


func _coat_mat(model: Node) -> Material:
	for mi in model.find_children("Body", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for s in m.mesh.get_surface_count():
			if m.mesh.surface_get_material(s).resource_name == "coat":
				return m.get_surface_override_material(s)
	return null


func _camera(from: Vector3, at: Vector3, fov: float) -> void:
	var cam := Camera3D.new()
	cam.fov = fov
	world.add_child(cam)
	cam.look_at_from_position(from, at)
	cam.make_current()


func _save(out_dir: String, name: String) -> void:
	await _frames(4)
	var img := root.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var path := out_dir.path_join("crew_%s.png" % name)
	img.save_png(path)
	print("saved ", path)


func _sheet_looks(out_dir: String) -> void:
	# Pairs: each look from the front, then from the back.
	for i in 4:
		var x := (i - 1.5) * 2.4
		_person(Vector3(x - 0.55, 0, 0), 180.0, i)
		_person(Vector3(x + 0.55, 0, 0), 0.0, i)
	_camera(Vector3(0, 1.8, 7.4), Vector3(0, 0.85, 0), 30)
	await _frames(30)
	await _save(out_dir, "looks")


func _sheet_group(out_dir: String) -> void:
	var spots := [Vector3(-1.2, 0, 0.3), Vector3(-0.3, 0, -0.4), Vector3(0.6, 0, 0.4), Vector3(1.4, 0, -0.3)]
	var yaws := [200.0, 170.0, 195.0, 155.0]
	for i in 4:
		_person(spots[i], yaws[i], i)
	# About 30 m away: zoomed in, then with a normal game camera (fov 70).
	_camera(Vector3(6, 9, 28), Vector3(0, 0.8, 0), 12)
	await _frames(30)
	await _save(out_dir, "group30")
	for c in world.get_children():
		if c is Camera3D:
			c.queue_free()
	_camera(Vector3(6, 9, 28), Vector3(0, 0.8, 0), 70)
	await _frames(6)
	await _save(out_dir, "group30_fov70")
	# The same from a normal game-camera distance.
	for c in world.get_children():
		if c is Camera3D:
			c.queue_free()
	_camera(Vector3(1.5, 3.2, 7.5), Vector3(0, 0.9, 0), 40)
	await _frames(6)
	await _save(out_dir, "group_near")


func _sheet_emotes(out_dir: String) -> void:
	var people := []
	var emotes: Array = ["wave", "cheer", "point", "clap", "dance", "shrug", "sit"]
	for i in emotes.size():
		var p := _person(_emote_spot(i), 125.0 if emotes[i] == "point" else 180.0, i % 4)
		people.append(p)
	await _frames(20)
	for i in emotes.size():
		people[i][1].play_emote(emotes[i])
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 500:
		await process_frame
	# Freeze each in its best moment.
	for i in emotes.size():
		var model: Node3D = people[i][1]
		model.set_process(false)
		var ap: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
		var clip: String = str(model.EMOTE_CLIPS.get(emotes[i], emotes[i]))
		ap.play(clip, 0.0)
		ap.seek(float(POSE_AT[emotes[i]]), true)
		ap.advance(0.0)
		var lbl := Label3D.new()
		lbl.text = emotes[i]
		lbl.font_size = 64
		lbl.pixel_size = 0.004
		lbl.position = _emote_spot(i) + Vector3(0, 0.05, 0.7)
		lbl.rotation_degrees.x = -60
		lbl.modulate = Color(0.15, 0.12, 0.1)
		world.add_child(lbl)
	_camera(Vector3(0, 1.7, 6.2), Vector3(0, 0.8, 0), 30)
	await _frames(6)
	await _save(out_dir, "emotes")


func _emote_spot(i: int) -> Vector3:
	return Vector3((i - 3.0) * 1.3, 0, 0)
