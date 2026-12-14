extends SceneTree
# Character close-ups, NPC lineups and in-game shots of the people.
#   xvfb-run -a godot --path . --resolution 1600x900 --script res://tests/screenshot_characters.gd -- <mode> <out_dir> <prefix> [glb]
# Modes:
#   player  <glb>  full body front / 3/4 / back (<prefix>player_body.png) and the face
#                  front + 3/4 (<prefix>player_face.png); env SHOT_LOOK=0..3 picks the crew look.
#   npcs           every named NPC (crew, islanders, guides) and some villagers, two rows,
#                  through scenes/npc/npc.tscn + npc_look.gd (<prefix>npcs_named.png,
#                  <prefix>npcs_villagers.png, <prefix>npcs_faces.png).
#   hats           every NPC hat on both bodies with long and short hair, close up
#                  (<prefix>hats_<M|F>_<long|short>.png; env SHOT_GLB picks another npc glb): checks hair and heads poking through.
#   clips          the player (env SHOT_LOOK; or SHOT_GLB an npc glb, SHOT_FEM=1 for RigF) at two
#                  moments of each moving clip, front and back (<prefix>clip_<clip>_<t>_<side>.png):
#                  arms, sleeves, hands.
#   world          in the game: the player with Old Maren on Puffin Isle, and at the
#                  Saltmere quay with Tam and the townsfolk (<prefix>world_*.png).
# Uses LookToonify in the studio shots too, so materials look as in the game.

const TOONIFY := "res://scripts/art/look_toonify.gd"
const NPC_SCENE := "res://scenes/npc/npc.tscn"

## [npc_id, display_name, coat, hat ("" = none)]
const NAMED := [
	["maren", "Old Maren, fisher", "4d6180", "f2c71a"],
	["bo", "Bo, cook", "e6e6d9", "f2f2f2"],
	["nell", "Nell, engineer", "404d59", "d9a640"],
	["", "Archivist Wren", "733373", ""],
	["ada", "Dr. Ada, vet", "d9e6f2", "cc3340"],
	["juno", "Juno, cartographer", "59734d", "334073"],
	["lio", "Lio, net mender", "0f8787", "ffa11f"],
	["tobias", "Tobias, beekeeper", "8c7333", "406633"],
	["", "Orin, ridge keeper", "5a4a3a", ""],
	["gullrock_guide", "Agnes, lighthouse keeper", "2f4f6f", "d8d8d8"],
	["saltmere_guide", "Tam, harbourmaster", "7a2f2f", "1f2a44"],
	["hollowwood_guide", "Bram, woodcutter", "4f6b2f", "8a5a2b"],
	["reedmarsh_guide", "Wynn, reed cutter", "5d6b3a", "c9b26b"],
	["coral_guide", "Mele, reef diver", "1f8a8a", "f2c14e"],
	["dune_guide", "Zahra, caravan scout", "b5652e", "efe3c2"],
	["eagle_guide", "Sigrun, mountain guide", "3b5a7a", "d94f4f"],
	["cloudreach_guide", "Ilo, sky shepherd", "6b5fa8", "f5f0ff"],
]
const FOLK := [
	["Hettie", "c0433a", "f2c14e"], ["Pim", "2f6f73", ""], ["Dorrit", "6b5fa8", "e8402a"], ["Ossian", "4f6b2f", "8a5a2b"],
	["Wenna", "d9822b", ""], ["Fitz", "1f2a44", "d8d8d8"], ["Marigold", "a8442a", "f6f1e4"], ["Bertil", "3b5a7a", ""],
	["Nettie", "8a3f6b", "ffd23a"],
]

var out_dir := "/tmp/shots"
var prefix := "r5-chars_"
var world: Node3D
var cam: Camera3D


func _initialize() -> void:
	go.call_deferred()


func go() -> void:
	var a := OS.get_cmdline_user_args()
	var mode: String = a[0] if a.size() > 0 else "player"
	out_dir = a[1] if a.size() > 1 else out_dir
	prefix = a[2] if a.size() > 2 else prefix
	DirAccess.make_dir_recursive_absolute(out_dir)
	match mode:
		"player":
			await _player_shots(a[3] if a.size() > 3 else "res://assets/characters/player/player.glb")
		"npcs":
			await _npc_shots()
		"hats":
			await _hat_shots()
		"clips":
			await _clip_shots()
		"world":
			await _world_shots()
	quit()


func _studio() -> void:
	world = Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.66, 0.77, 0.84)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.78, 0.8, 0.9)
	e.ambient_light_energy = 0.45
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -32, 0)
	sun.light_energy = 1.0
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.shadow_enabled = OS.get_environment("SHOT_NO_SHADOW") == ""
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.55, 0.62, 0.45)
	pm.material = gm
	ground.mesh = pm
	world.add_child(ground)
	if ResourceLoader.exists(TOONIFY):
		load(TOONIFY).call("attach", world)
	cam = Camera3D.new()
	world.add_child(cam)
	cam.current = true


func _shot(name: String, n := 20) -> void:
	for i in n:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	var path := out_dir.path_join(prefix + name + ".png")
	img.save_png(path)
	print("saved ", path)


func _pose(m: Node, clip: String, at: float) -> void:
	var ap := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap and ap.has_animation(clip):
		ap.play(clip)
		ap.seek(at, true)
		ap.pause()


func _player_shots(glb: String) -> void:
	_studio()
	var look := int(OS.get_environment("SHOT_LOOK")) if OS.get_environment("SHOT_LOOK") != "" else 0
	var yaws := [0.0, -35.0, 180.0]
	var ms := []
	for i in yaws.size():
		var m: Node3D = load(glb).instantiate()
		world.add_child(m)
		m.position = Vector3((i - 1) * 0.95, 0, 0)
		m.rotation_degrees.y = 180.0 + yaws[i]
		var cl: Script = load("res://scripts/art/crew_look.gd")
		cl.call("use_vertex_colors", m)
		if cl.call("has_looks", m):
			cl.call("apply", m, look)
		_pose(m, "idle", 0.4)
		ms.append(m)
	cam.fov = 30.0
	cam.position = Vector3(0, 1.0, 5.6)
	cam.look_at(Vector3(0, 0.92, 0))
	await _shot("player_body")
	# Face: front and 3/4, close.
	ms[0].position = Vector3(-0.2, 0, 0)
	ms[1].position = Vector3(0.2, 0, 0)
	ms[1].rotation_degrees.y = 180.0 - 40.0
	ms[2].visible = false
	cam.fov = 22.0
	cam.position = Vector3(0, 1.62, 1.25)
	cam.look_at(Vector3(0, 1.6, 0))
	await _shot("player_face")


func _npc(id: String, dn: String, coat: String, hat: String, pos: Vector3) -> Node3D:
	var n: Node3D = load(NPC_SCENE).instantiate()
	n.set("npc_id", id)
	n.set("display_name", dn)
	n.set("coat_color", Color(coat))
	n.set("hat_color", Color(hat) if hat != "" else Color(0, 0, 0, 0))
	n.position = pos
	n.rotation.y = PI
	world.add_child(n)
	var nl := n.get_node_or_null("NameLabel") as Label3D
	if nl:
		nl.visible = false
	var l := Label3D.new()
	l.text = dn.get_slice(",", 0)
	l.pixel_size = 0.0028
	l.font_size = 40
	l.outline_size = 10
	l.position = Vector3(0, 0.05, -0.45)
	l.rotation_degrees.y = 180
	l.rotation_degrees.x = -60
	n.add_child(l)
	return n


func _npc_shots() -> void:
	_studio()
	var per_row := 9
	var nodes := []
	for i in NAMED.size():
		var r: Array = NAMED[i]
		var row := i / per_row
		var col := i % per_row
		var x := (col - (per_row - 1) * 0.5) * 0.95 + (0.0 if row == 0 else 0.47)
		nodes.append(_npc(r[0], r[1], r[2], r[3], Vector3(x, 0, -row * 2.6)))
	cam.fov = 34.0
	cam.position = Vector3(0, 3.6, 10.5)
	cam.look_at(Vector3(0, 0.6, -1.3))
	await _shot("npcs_named", 40)
	# Faces of the first row, close.
	cam.fov = 26.0
	for k in 2:
		var x0: float = (nodes[k * 4] as Node3D).position.x
		var x1: float = (nodes[k * 4 + 3] as Node3D).position.x
		cam.position = Vector3((x0 + x1) * 0.5, 1.55, 3.2)
		cam.look_at(Vector3((x0 + x1) * 0.5, 1.45, 0))
		await _shot("npcs_faces_%d" % k, 6)
	for n in nodes:
		(n as Node3D).queue_free()
	await process_frame
	for i in FOLK.size():
		var f: Array = FOLK[i]
		var x := (i - (FOLK.size() - 1) * 0.5) * 0.95
		_npc("ambient_saltmere_%d" % i, f[0], f[1], f[2], Vector3(x, 0, 0))
	cam.fov = 34.0
	cam.position = Vector3(0, 1.6, 8.6)
	cam.look_at(Vector3(0, 0.9, 0))
	await _shot("npcs_villagers", 40)


# --- In the game ------------------------------------------------------------

var clock: Node


func _hold() -> void:
	if clock:
		clock.set("time_of_day", 10.5)
	for c in root.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false


func _frames(n: int) -> void:
	for i in n:
		_hold()
		await process_frame


func _ground(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 40, 0), at - Vector3(0, 40, 0))
	var hit := world.get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position as Vector3).y if not hit.is_empty() else at.y


func _find_npc(key: String) -> Node3D:
	for n in root.find_children("*", "", true, false):
		if n is Node3D and n.get("display_name") != null and str(n.get("display_name")).begins_with(key):
			return n
	return null


func _face_yaw(n: Node3D, d: Vector3) -> void:
	var vis := n.get_node_or_null("Visual") as Node3D
	(vis if vis else n).global_rotation.y = atan2(-d.x, -d.z) + PI


## Player beside `npc` (1.3 m to its right), both facing along the NPC's forward;
## a wide shot and a close one from in front.
func _pair_shot(player: Node3D, npc: Node3D, name: String) -> void:
	var np := npc.global_position
	var fwd := -npc.global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var model := npc.get_node_or_null("Model") as Node3D
	if model:
		fwd = -model.global_transform.basis.z
		fwd.y = 0
		fwd = fwd.normalized()
	var side := Vector3(-fwd.z, 0, fwd.x)
	var pp := np + side * 1.3
	pp.y = _ground(pp) + 0.05
	player.global_position = pp
	await _frames(20)
	_face_yaw(player, -fwd)
	await _frames(20)
	var mid := (pp + np) * 0.5 + Vector3(0, 1.0, 0)
	cam.fov = 45.0
	cam.global_position = mid + fwd * 4.2 + side * 0.8 + Vector3(0, 0.5, 0)
	cam.look_at(mid)
	await _shot(name, 4)
	cam.fov = 30.0
	cam.global_position = mid + fwd * 3.0 + Vector3(0, 0.62, 0)
	cam.look_at(mid + Vector3(0, 0.58, 0))
	await _shot(name + "_close", 4)


func _world_shots() -> void:
	world = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(world)
	clock = root.get_node_or_null("GameClock")
	var tut := root.get_node_or_null("Tutorial")
	if tut and tut.has_method("skip"):
		tut.call("skip")
	await _frames(30)
	var player := world.get_node("Player") as Node3D
	cam = Camera3D.new()
	world.add_child(cam)
	cam.current = true
	cam.fov = 45.0
	# Puffin Isle: the player standing beside Old Maren, both facing the camera.
	var maren := _find_npc("Old Maren")
	await _pair_shot(player, maren, "world_puffin")
	# Saltmere: the quay with Tam, harbourmaster.
	var tam := _find_npc("Tam")
	if tam == null:
		print("no Tam found")
		return
	await _pair_shot(player, tam, "world_saltmere_quay")
	var tp := tam.global_position
	# Townsfolk: look from above the guide towards the town centre.
	var folk := []
	for n in root.find_children("*", "", true, false):
		if n is Node3D and n.get("anim_request") != null and (n as Node3D).global_position.distance_to(tp) < 140.0:
			folk.append(n)
	print("villagers near Saltmere: ", folk.size())
	if folk.size() > 0:
		var best: Node3D = folk[0]
		for f in folk:
			if (f as Node3D).global_position.distance_to(tp) < best.global_position.distance_to(tp):
				best = f
		var bp := best.global_position
		player.global_position = Vector3(bp.x + 2.0, _ground(bp + Vector3(2, 0, 0)) + 0.05, bp.z + 1.0)
		await _frames(20)
		var c := bp + Vector3(0, 1.0, 0)
		cam.global_position = c + Vector3(3.5, 1.6, 4.5)
		cam.look_at(c)
		await _shot("world_saltmere_town", 4)


const HATS := ["Hat_Bandana", "Hat_Beanie", "Hat_Brim", "Hat_Cap", "Hat_Souwester", "Hat_Top"]


func _hat_shots() -> void:
	_studio()
	var glb := OS.get_environment("SHOT_GLB")
	if glb == "":
		glb = "res://assets/characters/npc/npc.glb"
	for sex in ["M", "F"]:
		for hair_base in ["Hair_Long", "Hair_Bald"]:
			var nodes := []
			for i in HATS.size():
				var m: Node3D = load(glb).instantiate()
				world.add_child(m)
				m.position = Vector3((i - 2.5) * 0.6, 0, 0)
				m.rotation.y = PI - 0.45
				var hair: String = hair_base
				if not m.find_children(hair + "Hat", "Node3D", true, false).is_empty():
					hair += "Hat"
				var head := "Head_A" if sex == "M" else "Head_B"
				for c in m.find_children("*", "Node3D", true, false):
					var nm := str(c.name)
					if nm == "RigM" or nm == "RigF":
						c.visible = nm == "Rig" + sex
					elif nm.begins_with("Hair_"):
						c.visible = nm == hair
					elif nm.begins_with("Hat_"):
						c.visible = nm == HATS[i]
					elif nm.begins_with("Head_"):
						c.visible = nm == head
					elif c is MeshInstance3D and nm != "Body":
						c.visible = false
				_pose(m, "idle", 0.4)
				nodes.append(m)
			cam.fov = 24.0
			cam.position = Vector3(0, 1.75, 4.6)
			cam.look_at(Vector3(0, 1.55, 0))
			await _shot("hats_%s_%s" % [sex, "long" if hair_base == "Hair_Long" else "short"], 10)
			for n in nodes:
				(n as Node3D).queue_free()
			await process_frame


const CLIPS := ["walk", "run", "sprint", "carry_walk", "wave", "cheer", "clap", "pickup", "talk", "swim", "sit", "point"]


func _clip_shots() -> void:
	_studio()
	var look := int(OS.get_environment("SHOT_LOOK")) if OS.get_environment("SHOT_LOOK") != "" else 0
	var glb := OS.get_environment("SHOT_GLB")
	if glb == "":
		glb = "res://assets/characters/player/player.glb"
	var cl: Script = load("res://scripts/art/crew_look.gd")
	var m: Node3D = load(glb).instantiate()
	world.add_child(m)
	if cl.call("has_looks", m):
		cl.call("use_vertex_colors", m)
		cl.call("apply", m, look)
	else:
		# NPC model: one body, short hair, no hat (arms are what we look at).
		var fem := OS.get_environment("SHOT_FEM") != ""
		for c in m.find_children("*", "Node3D", true, false):
			var nm := str(c.name)
			if nm == "RigM" or nm == "RigF":
				c.visible = nm == ("RigF" if fem else "RigM")
			elif nm.begins_with("Head_"):
				c.visible = nm == ("Head_B" if fem else "Head_A")
			elif c is MeshInstance3D and nm != "Body" and nm != "Hair_Short":
				c.visible = false
	var ap := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
	cam.fov = 34.0
	for clip in CLIPS:
		if ap == null or not ap.has_animation(clip):
			continue
		for t in [0.2, 0.6]:
			_pose(m, clip, ap.get_animation(clip).length * t)
			for side in ["front", "back"]:
				m.rotation_degrees.y = 180.0 - 25.0 if side == "front" else 25.0
				var y := 0.55 if clip == "sit" or clip == "swim" else 1.15
				cam.position = Vector3(0, y + 0.35, 2.9)
				cam.look_at(Vector3(0, y, 0))
				await _shot("clip_%s_%d_%s" % [clip, int(t * 10), side], 4)
