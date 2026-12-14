extends SceneTree
## People (art round 6): the NPC model has every part npc_look.gd switches,
## named people wear at most one neck option and never with a scarf, nobody
## shows two neck options, and the talk clips take turns (talk3 included).
##   godot --headless --path game --script res://tests/smoke_people.gd

const NPC_SCENE := "res://scenes/npc/npc.tscn"
const NPC_GLB := "res://assets/characters/npc/npc.glb"
const LOOK := "res://scripts/art/npc_look.gd"

var failures := 0
## Parts npc_look may switch that the Quaternius build leaves out (a held hammer doesn't follow the new hands).
const OPTIONAL_PARTS := ["Hammer"]


func _initialize() -> void:
	go.call_deferred()


func check(ok: bool, what: String) -> void:
	if ok:
		print("PASS ", what)
	else:
		failures += 1
		print("FAIL ", what)


func go() -> void:
	var look: GDScript = load(LOOK)
	var consts: Dictionary = look.get_script_constant_map()
	var extras: Array = consts["EXTRAS"]
	var necks: Array = consts["NECKS"]
	var people: Dictionary = consts["PEOPLE"]

	# Every switchable part is in the model, and the third talk clip is there.
	var model: Node = (load(NPC_GLB) as PackedScene).instantiate()
	for e in extras + necks:
		if str(e) in OPTIONAL_PARTS:
			continue
		check(model.find_child(str(e), true, false) != null, "npc.glb has " + str(e))
	for r in ["RigM", "RigF"]:
		check(model.find_child(r, true, false) != null, "npc.glb has body " + r)
	var ap := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for c in ["talk", "talk2", "talk3"]:
		check(ap != null and ap.has_animation(c), "npc.glb has clip " + c)
	model.free()

	# Named people: at most one neck option, never together with a scarf.
	for k in people:
		var ex: Array = people[k].get("extras", [])
		var n := 0
		for x in necks:
			if x in ex:
				n += 1
		check(n <= 1 and not (n == 1 and "Scarf" in ex), "%s wears at most one neck option, no scarf with it" % k)

	# Dress a crowd of villagers and the named crew, then look at what shows.
	var world := Node3D.new()
	root.add_child(world)
	var names := ["Hettie", "Pim", "Dorrit", "Ossian", "Wenna", "Fitz", "Marigold", "Bertil", "Nettie", "Clem",
		"Tilly", "Archivist Wren", "Bo, cook", "Old Maren, fisher"]
	var ids := ["", "", "", "", "", "", "", "", "", "", "", "", "bo", "maren"]
	var npcs: Array[Node3D] = []
	for i in names.size():
		var n: Node3D = load(NPC_SCENE).instantiate()
		n.set("npc_id", ids[i])
		n.set("display_name", names[i])
		n.set("coat_color", Color(0.3, 0.4, 0.6))
		n.set("hat_color", Color(0, 0, 0, 0))
		n.position = Vector3(i * 2.0, 0, 0)
		world.add_child(n)
		npcs.append(n)
	for f in 6:
		await process_frame
	var any_neck := false
	for n in npcs:
		var shown := 0
		for x in necks:
			if _shown(n, str(x)):
				shown += 1
		var scarf_on := _shown(n, "Scarf")
		check(shown <= 1 and not (shown == 1 and scarf_on), "%s shows at most one neck option" % n.get("display_name"))
		any_neck = any_neck or shown == 1
		check(int(_shown(n, "RigM")) + int(_shown(n, "RigF")) == 1, "%s shows one body" % n.get("display_name"))
	check(any_neck, "some of the crowd wear a jumper, neckerchief or shawl")

	# Talk clips take turns.
	var m: Node = npcs[0].find_child("Model", true, false)
	if m == null or not m.has_method("_next_talk_clip"):
		check(false, "the NPC look has _next_talk_clip")
	else:
		var seen := {}
		for k in 3:
			var c: String = m.call("_next_talk_clip")
			seen[c] = true
			m.set("_talk_clip", c)
		check(seen.size() == 3, "talk, talk2 and talk3 all come round (got %s)" % str(seen.keys()))
	world.queue_free()
	await process_frame
	print("FAILURES ", failures)
	quit(1 if failures > 0 else 0)


## True when a part of this name shows on the NPC (each body has its own copy).
func _shown(n: Node, part: String) -> bool:
	for p in n.find_children(part, "Node3D", true, false):
		if (p as Node3D).is_visible_in_tree():
			return true
	return false
