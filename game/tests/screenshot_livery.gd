extends SceneTree
# Screenshots of "make the ship yours": the ship in a few paint jobs, the
# figurehead close up, deck lights at night, the paint locker picker, a cabin
# with a pinned photo and the photo camera's viewfinder.
#   xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --resolution 1600x900 --script res://tests/screenshot_livery.gd -- [dir] [names]
# Saves <dir>/liv_*.png (default /tmp/shots).
var scene; var ship; var player; var cam; var Lv; var Ks; var Clock
var out := "/tmp/shots"
var only: Array = []

## name -> [eye, look at] in ship space.
const VIEWS := {
	"side": [Vector3(-100, 22, 8), Vector3(0, 18, 8)],
	"three": [Vector3(-70, 34, -62), Vector3(0, 14, 6)],
	"figure": [Vector3(-11, 26, -47), Vector3(0, 23.4, -37.6)],
	"deck": [Vector3(3, 15, 40), Vector3(0, 11, -6)],
	"locker": [Vector3(1.5, 10.6, 11.1), Vector3(7.2, 9.2, 11.1)],
}

## Paint jobs: [suffix, picks]. Index numbers as in LiveryDB.
const JOBS := [
	["plain", {"hull": 0, "feathers": 0, "balloon": 0, "balloon_paint": 0, "lights": 0, "figurehead": "none"}],
	["teal", {"hull": 1, "feathers": 0, "balloon": 1, "balloon_paint": 0, "lights": 1, "figurehead": "sun"}],
	["berry", {"hull": 3, "feathers": 1, "balloon": 4, "balloon_paint": 5, "lights": 2, "figurehead": "species:puffin"}],
	["blue", {"hull": 2, "feathers": 2, "balloon": 3, "balloon_paint": 2, "lights": 3, "figurehead": "bell"}],
	["patches", {"hull": 4, "feathers": 0, "balloon": 2, "balloon_paint": 3, "lights": 2, "figurehead": "star"}],
	["feathers", {"hull": 7, "feathers": 4, "balloon": 5, "balloon_paint": 1, "lights": 1, "figurehead": "species:puffin"}],
]

func _initialize():
	root.get_node("Wildlife").enabled = false
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
		only = args.slice(1)
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	go.call_deferred()

func frames(n):
	for i in n: await process_frame

func want(n: String) -> bool:
	return only.is_empty() or only.has(n)

func shot(n: String):
	await frames(6)
	await RenderingServer.frame_post_draw
	var img = root.get_viewport().get_texture().get_image()
	img.save_png("%s/liv_%s.png" % [out, n])
	print("saved %s/liv_%s.png" % [out, n])

func view(v: Array):
	cam.global_position = ship.to_global(v[0])
	cam.look_at(ship.to_global(v[1]), Vector3.UP)
	cam.make_current()

func apply(picks: Dictionary):
	Lv.picks = picks.duplicate()
	Lv.changed.emit()

func go():
	DirAccess.make_dir_recursive_absolute(out)
	Clock = root.get_node("GameClock")
	Clock.skip_to_hour(15.5)
	Lv = root.get_node("Livery"); Ks = root.get_node("Keepsakes")
	await frames(10)
	ship = scene.get_node("Pelicarn")
	player = scene.get_node("Player")
	player.global_position = ship.to_global(Vector3(-3, 8.4, 20))
	Ks.on_release("puffin", ship.global_position, player, "puffin_isle")
	cam = Camera3D.new()
	cam.fov = 55.0
	cam.far = 4000.0
	scene.add_child(cam)
	var hud = scene.get_tree().get_first_node_in_group("hud")
	if hud:
		hud.visible = false
	for job in JOBS:
		if not want("side_" + job[0]) and not want("job"):
			continue
		apply(job[1])
		view(VIEWS.side)
		await shot("side_" + job[0])
	if want("three"):
		apply(JOBS[1][1])
		view(VIEWS.three)
		await shot("three_teal")
	for job in [JOBS[1], JOBS[2], JOBS[3], JOBS[4]]:
		if want("figure"):
			apply(job[1])
			view(VIEWS.figure)
			await shot("figure_" + str(job[1].figurehead).replace("species:", ""))
	if want("night"):
		apply(JOBS[2][1])
		Clock.skip_to_hour(21.5)
		await frames(30)
		view(VIEWS.deck)
		await shot("deck_night_lanterns")
		apply(JOBS[1][1])
		await frames(4)
		await shot("deck_night_bulbs")
		view(VIEWS.three)
		await shot("three_night")
		Clock.skip_to_hour(15.5)
		await frames(30)
	if want("locker"):
		apply(JOBS[0][1])
		view(VIEWS.locker)
		await shot("locker")
	if want("picker"):
		apply(JOBS[1][1])
		if hud:
			hud.visible = true
		player.global_position = ship.to_global(Vector3(5.2, 8.4, 11.1))
		await frames(4)
		var locker = ship.get_node("PaintLocker")
		locker.interact(player)
		await frames(40)
		await shot("picker")
		var screen = scene.get_node("LiveryScreen")
		screen._look_at("figurehead")
		await frames(90)
		await shot("picker_figure")
		screen.close()
		await frames(4)
		if hud:
			hud.visible = false
	if want("cabin"):
		Ks.assign_cabins()
		var mine: int = Ks.cabin_of(Ks.name_of(player))
		# A photo of the ship taken from the beach.
		view(VIEWS.three)
		await frames(6)
		await RenderingServer.frame_post_draw
		var img = root.get_viewport().get_texture().get_image()
		var jpg := PhotoAlbum.thumbnail_jpg(img, Lv.THUMB_SIZE)
		Lv.cabin_photos[Ks.name_of(player)] = Marshalls.raw_to_base64(jpg)
		Lv.changed.emit()
		var cab: Node3D = ship.get_node("CrewCabins/Cabin%d" % mine)
		cam.global_position = cab.to_global(Vector3(0.4, 1.6, -3.2))
		cam.look_at(cab.to_global(Vector3(-0.3, 1.1, 0.6)), Vector3.UP)
		cam.make_current()
		await shot("cabin_photo")
	if want("photo"):
		if hud:
			hud.visible = true
		player.global_position = ship.to_global(Vector3(0, 8.4, 30))
		player.get_node("Visual").global_rotation = Vector3(0, ship.global_rotation.y, 0)
		var pc = player.get_node("CameraPivot/SpringArm3D/Camera3D")
		pc.make_current()
		await frames(10)
		var pm = scene.get_node("PhotoMode")
		pm.start()
		await frames(20)
		await shot("viewfinder")
		pm.stop()
	quit()
