extends SceneTree
# "Make the ship yours" (v1 push 4): the paint locker opens the picker, picks
# repaint the hull/feathers, put a pattern on the balloon, a figurehead on the
# chest and lights over the deck; options unlock with releases (a brass statue
# of each species set free); the photo camera saves a picture and the cabin
# frame pins it; everything saves and loads.
# Run from the game folder:
#   godot --headless --path . --script res://tests/smoke_livery.gd
var scene; var player; var ship; var look; var locker
var Lv; var Ks; var saves; var Ev
var failures := 0
var msgs: Array = []

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func _initialize():
	saves = root.get_node("SaveGame")
	saves.save_path = "user://livery_test_%d.json" % OS.get_process_id()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.save_path))
	root.get_node("Wildlife").enabled = false
	scene = load("res://scenes/world/test_island.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player"); ship = scene.get_node("Pelicarn")
	Lv = root.get_node("Livery"); Ks = root.get_node("Keepsakes"); Ev = root.get_node("Events")
	Ev.message.connect(func(t):
		msgs.append(t)
		print("  [msg] ", t))
	run.call_deferred()

func frames(n):
	for i in n: await physics_frame
	await process_frame

## The hull paint over a surface (black if none).
func hull_paint(mi: MeshInstance3D, s: int) -> Color:
	var m = mi.get_surface_override_material(s)
	if m and m.next_pass is ShaderMaterial:
		return Color(m.next_pass.get_shader_parameter("paint"))
	return Color.BLACK

func surface_colour(mi: MeshInstance3D, s: int) -> Color:
	var m = mi.get_surface_override_material(s)
	if m is ShaderMaterial:
		return Color(m.get_shader_parameter("albedo"))
	if m is BaseMaterial3D:
		return m.albedo_color
	return Color.BLACK

func run():
	await frames(20)
	Lv.reset()
	Ks.reset()
	await frames(3)
	look = ship.get_node_or_null("ShipLook")
	locker = ship.get_node_or_null("PaintLocker")
	check(look != null, "ShipLook is on the ship")
	check(locker != null and locker.is_in_group("interactable"), "the paint locker is on deck and usable")
	check(look._hull.size() > 0, "found the hull paint surfaces (%d)" % look._hull.size())
	check(look._feathers.size() > 0, "found the feather surfaces (%d)" % look._feathers.size())
	check(look._balloon.size() > 0, "found the balloon canvas (%d)" % look._balloon.size())

	# --- Round 7 (video 2:12): only from the front, where the doors are.
	for side in [["beside it, aft", Vector3(-0.2, 0.4, 1.45)], ["beside it, forward", Vector3(-0.2, 0.4, -1.45)],
			["behind it (over the rail)", Vector3(0.9, 0.4, 0.0)]]:
		var spot: Vector3 = locker.global_position + ship.global_basis * side[1]
		player.global_position = spot
		await frames(3)
		check(not locker.in_front(spot) and not locker.can_interact(player), "no locker from %s" % side[0])
	player.global_position = locker.global_position + ship.global_basis * Vector3(-1.4, 0.4, 0.6)
	await frames(3)
	check(locker.can_interact(player), "the locker works from in front, a little to one side")

	# --- The locker opens the picker on this machine.
	var opened := [false]
	Lv.locker_opened.connect(func(): opened[0] = true)
	player.global_position = locker.global_position + ship.global_basis * Vector3(-1.6, 0.4, 0)
	await frames(5)
	check(locker.can_interact(player), "the locker can be used")
	locker.interact(player)
	await frames(3)
	var screen = scene.get_node_or_null("LiveryScreen")
	check(opened[0], "using the locker opens the picker")
	check(screen != null and screen.is_open(), "the picker screen is open")
	check(root.get_node("Events").ui_open, "the player stands still while picking")
	check(get_cam_name() == "LiveryCamera", "the camera swings out to look at the ship")
	var btns: Array = screen._buttons.get("hull", [])
	check(btns.size() == LiveryDB.HULLS.size(), "one picture per hull paint (%d)" % btns.size())
	check(btns.size() > 0 and btns[0].icon != null, "the buttons have pictures")
	var locked := btns.filter(func(b): return b.disabled).size()
	check(locked > 0, "some paints wait for releases (%d locked)" % locked)

	# --- Hull paint.
	var e = look._hull[0]
	var before := surface_colour(e[0], e[1])
	check(hull_paint(e[0], e[1]) == Color.BLACK, "no hull paint to start with")
	screen._pick("hull", 1)
	await frames(2)
	check(Lv.current("hull") == 1, "picked Sea teal")
	var after := hull_paint(e[0], e[1])
	check(after.is_equal_approx(LiveryDB.HULLS[1][1]), "the hull is painted teal (%s)" % after)
	check(surface_colour(e[0], e[1]).is_equal_approx(before), "the pelican itself keeps its white")
	Lv.choose("hull", 4)
	await frames(2)
	check(Lv.current("hull") == 1, "a locked paint can't be picked")
	Lv.choose("hull", 0)
	await frames(2)
	check(hull_paint(e[0], e[1]) == Color.BLACK and surface_colour(e[0], e[1]).is_equal_approx(before), "back to white takes the paint off")

	# --- Feathers.
	Lv.choose("feathers", 1)
	await frames(2)
	var f = look._feathers[0]
	check(surface_colour(f[0], f[1]).is_equal_approx(LiveryDB.FEATHERS[1][1]), "the feathers are cream")

	# --- Balloon pattern and colours.
	Lv.choose("balloon", 1)
	Lv.choose("balloon_paint", 1)
	await frames(2)
	var b = look._balloon[0]
	var bm = b[0].get_surface_override_material(b[1])
	check(bm != null and bm.next_pass != null, "the balloon has a painted pattern")
	check(bm != null and bm.next_pass and int(bm.next_pass.get_shader_parameter("pattern")) == 1, "the pattern is stripes")
	check(bm != null and bm.next_pass and Color(bm.next_pass.get_shader_parameter("paint_a")).is_equal_approx(LiveryDB.BALLOON_PAINTS[1][1][0]),
		"the stripes are in the sunny colours")
	var wing: MeshInstance3D = ship.get_node("Model").find_child("WingL_mesh", true, false)
	var wing_has_pattern := false
	if wing:
		for s in wing.mesh.get_surface_count():
			var wm = wing.get_surface_override_material(s)
			if wm and wm.next_pass:
				wing_has_pattern = true
	check(not wing_has_pattern, "the wings (same canvas) stay unpainted")
	Lv.choose("balloon", 0)
	await frames(2)
	bm = b[0].get_surface_override_material(b[1])
	check(bm != null and bm.next_pass == null, "plain canvas takes the pattern off")

	# --- Figurehead.
	check(look.get_node_or_null("Figurehead") == null, "no figurehead to start with")
	Lv.choose("figurehead", 1)
	await frames(2)
	check(look.get_node_or_null("Figurehead/Figure/Disc") != null, "the brass sun stands on the chest")
	check(Lv.options("figurehead").size() == LiveryDB.FIGUREHEADS.size(), "no animal figureheads before any release")

	# --- Releases unlock more: a brass puffin.
	Ks.on_release("puffin", ship.global_position, player, "puffin_isle")
	await frames(2)
	check(Lv.released_count() == 1, "one animal set free")
	check(Lv.is_unlocked("hull", 3), "Berry red unlocks after one release")
	var opts: Array = Lv.options("figurehead")
	var puffin := -1
	for i in opts.size():
		if str(opts[i][1]) == "species:puffin":
			puffin = i
	check(puffin >= 0, "a brass puffin figurehead after setting a puffin free")
	Lv.choose("figurehead", puffin)
	await frames(2)
	check(str(Lv.picks.figurehead) == "species:puffin", "the figurehead is the brass puffin")
	var fig = look.get_node_or_null("Figurehead/Figure/Animal")
	check(fig != null, "the brass puffin model stands on the plinth")
	if fig:
		var box: AABB = ShipLook._bounds(fig)
		print("  puffin statue size ", box.size * fig.scale)
		var mesh_ok := true
		for mi in fig.find_children("*", "MeshInstance3D", true, false):
			if mi.material_override == null:
				mesh_ok = false
		check(mesh_ok, "the statue is all brass")
	check(Lv.current("figurehead") == puffin, "current() finds the figurehead by kind")

	# --- Deck lights.
	Lv.choose("lights", 1)
	await frames(2)
	var bulbs = look.get_node_or_null("DeckLights/Bulbs")
	check(bulbs != null and bulbs.multimesh.instance_count > 40, "warm bulbs strung over the deck (%d)" % (bulbs.multimesh.instance_count if bulbs else 0))
	root.get_node("GameClock").time_of_day = 22.0
	await frames(3)
	var glow = look.get_node("DeckLights/Glow0")
	check(glow.visible and glow.light_energy > 0.5, "the lights glow at night")
	root.get_node("GameClock").time_of_day = 12.0
	await frames(3)
	check(not glow.visible, "and rest by day")
	Lv.choose("lights", 2)
	await frames(2)
	check(look.get_node_or_null("DeckLights/Bulbs") != null and Lv.current("lights") == 2, "paper lanterns instead")

	# --- The picker closes on Esc and gives the camera back.
	var esc := InputEventAction.new()
	esc.action = "ui_release_mouse"
	esc.pressed = true
	screen._input(esc)
	await frames(3)
	check(not screen.is_open(), "Esc closes the picker")
	check(not root.get_node("Events").ui_open, "the player can walk again")
	check(get_cam_name() != "LiveryCamera", "the player's camera is back")

	# --- Photo camera.
	var pm = scene.get_node_or_null("PhotoMode")
	check(pm != null, "photo mode is in the world")
	check(InputMap.has_action("photo"), "a photo key exists")
	var had := PhotoAlbum.count()
	pm.start()
	await frames(2)
	check(pm.active and get_cam_name() == "PhotoCamera", "the photo camera is up")
	var hud = scene.get_tree().get_first_node_in_group("hud")
	check(hud == null or not hud.visible, "the HUD hides for photos")
	pm.zoom(-20)
	await frames(10)
	check(pm._cam.fov < pm._old_cam.fov - 5.0, "the camera zooms in (%.1f -> %.1f)" % [pm._old_cam.fov, pm._cam.fov])
	pm.snap()
	for i in 30:
		await process_frame
		if PhotoAlbum.count() > had:
			break
	check(PhotoAlbum.count() == had + 1, "a photo was saved (%s)" % PhotoAlbum.newest())
	pm.stop()
	await frames(2)
	check(not pm.active and (hud == null or hud.visible), "the camera goes away and the HUD is back")
	var thumb: PackedByteArray = Lv.newest_thumbnail()
	check(thumb.size() > 500 and thumb.size() <= Lv.PHOTO_MAX_BYTES, "a small thumbnail for the cabin (%d bytes)" % thumb.size())

	# --- Pin it in the cabin.
	Ks.assign_cabins()
	var mine: int = Ks.cabin_of(Ks.name_of(player))
	check(mine >= 0, "the player has a cabin")
	var frame = ship.get_node_or_null("CrewCabins/Cabin%d/Photo" % mine)
	check(frame != null, "the cabin has a photo frame")
	if frame:
		check(frame.get_prompt().contains("photo"), "the frame offers to pin a photo")
		frame.interact(player)
		await frames(3)
		check(Lv.cabin_photos.has(Ks.name_of(player)), "the photo is pinned")
		var pic = frame.get_node_or_null("Look/Picture")
		check(pic != null and pic.material_override.albedo_texture != null, "the frame shows the photo")

	# --- Save and load.
	saves.save()
	Lv.reset()
	check(Lv.current("hull") == 0 and Lv.cabin_photos.is_empty(), "reset clears the picks")
	saves.load_into(scene)
	await frames(3)
	check(Lv.current("lights") == 2 and Lv.current("feathers") == 1, "picks come back after loading")
	check(str(Lv.picks.figurehead) == "species:puffin", "the figurehead comes back")
	check(Lv.cabin_photos.has(Ks.name_of(player)), "the cabin photo comes back")

	# --- Old saves without a livery section.
	Lv.from_dict({})
	check(Lv.current("hull") == 0 and str(Lv.picks.figurehead) == "none", "an old save starts plain")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(PhotoAlbum.newest()))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.save_path))
	print("TOTAL FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)

func get_cam_name() -> String:
	var c = root.get_viewport().get_camera_3d()
	return str(c.name) if c else ""
