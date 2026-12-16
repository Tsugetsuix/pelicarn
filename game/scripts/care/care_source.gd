class_name CareSource
extends StaticBody3D
## Where hands-on care things come from (placeholder looks built in code):
##
##   kind "pump":       fill a bucket (or get a filled one). Pick the fill.
##                      An empty bucket in hand is put back instead.
##   kind "nook_store": Nell's store of nook kits. Pick one to carry.
##   kind "broom_rack": take a broom, or hang it back.
##   kind "pantry":     a crate of food. Pick a food to carry to a bowl.
##                      (The food crate next to each pen is a station of kind
##                      "food_type" and uses the same code: see station.gd.)
##
## Pickers open with Events.request_options(self, "pick"); the HUD calls
## `picker_spec()` to fill the list and `picker_choose()` when you click.
## Co-op: a client's choice goes to the host (Net.request_pick), which runs
## `pick_for(player, ...)` for that player.

const CareItemScript := preload("res://scripts/care/care_item.gd")
const Enclosure := preload("res://scripts/ship/enclosure.gd")
const CareArtScript := preload("res://scripts/art/care_art.gd")

@export var kind: String = "pump"
## For a pantry: the pen whose patient the hints talk about (optional).
@export var enclosure: Node3D

const NAMES := {"pump": "Water pump", "nook_store": "Nook store", "broom_rack": "Broom rack", "pantry": "Pantry"}


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("care_source")
	_build()


func usable_while_carrying() -> bool:
	return true


func can_interact(player: Node3D) -> bool:
	return accepts(Held.of(player) as Node3D)


## True if this source can be used while holding `held` (null = empty hands).
func accepts(held: Node3D) -> bool:
	if held == null:
		return true
	var item := held as CareItem
	if item == null:
		return false
	match kind:
		"pump":
			return item.kind == "bucket"
		"nook_store":
			return item.kind == "nook"
		"broom_rack":
			return item.kind == "broom"
		"pantry":
			return item.kind == "food"
	return false


func get_prompt() -> String:
	var held := _local_held() as CareItem
	match kind:
		"pump":
			if held and str(held.value) == "":
				return "E: Put the empty bucket back"
			if held:
				return "E: Fill the bucket (pick the water)"
			return "E: Fill a bucket at the pump"
		"nook_store":
			return "E: Put the nook kit back" if held else "E: Take a nook kit from Nell's store"
		"broom_rack":
			return "E: Hang the broom back" if held else "E: Take a broom"
		"pantry":
			return "E: Put the food back" if held else "E: Take food from the pantry"
	return ""


func interact(player: Node3D) -> void:
	InteractFX.press(self)
	var held := Held.of(player) as CareItem
	match kind:
		"pump", "nook_store", "pantry":
			# An empty bucket goes back on its hook at the pump (round 4, B12);
			# E again with free hands gives a fresh, filled one.
			if held and (kind != "pump" or (held.kind == "bucket" and str(held.value) == "")):
				return_fresh(held)
				held.consume()
				InteractFX.float_text(self, "Put back", 1.4)
				return
			Events.request_options(self, "pick")
		"broom_rack":
			if held:
				held.consume()
				InteractFX.float_text(self, "Hung up", 1.4)
			else:
				give(player, "broom", "")


# --- The picker --------------------------------------------------------------------

func picker_spec(_setting: String) -> Dictionary:
	var setting: String = {"pump": "basin", "nook_store": "nook", "pantry": "food"}.get(kind, "")
	var options: Array = []
	for v in Enclosure.OPTIONS.get(setting, []):
		if v not in ["empty", "none"]:
			options.append(v)
	var titles := {"pump": "Water pump: what goes in the bucket?", "nook_store": "Nell's nook store: which kit?",
		"pantry": "Pantry: which food?"}
	var labels: Dictionary = fresh_labels(Enclosure.LABELS) if kind == "pantry" else Enclosure.LABELS
	var spec := {"title": titles.get(kind, ""), "options": options, "labels": labels, "current": "",
		"hint": hint_for(get_tree(), setting, enclosure), "read_only": false,
		"footer": "Click one to carry it. Wrong choice? Just swap it later. Esc to close."}
	return with_known(spec, get_tree(), setting, enclosure)


## The HUD on this machine picked `value`.
func picker_choose(setting: String, value: String) -> void:
	if not multiplayer.is_server():
		get_node("/root/Net").request_pick(self, setting, value)
		return
	var net := get_node_or_null("/root/Net")
	var player: Node3D = net.local_player() if net else get_tree().get_first_node_in_group("player")
	if player:
		pick_for(player, setting, value)


## Host: `player` picked `value` here.
func pick_for(player: Node3D, _setting: String, value: String) -> void:
	var held := Held.of(player) as CareItem
	match kind:
		"pump":
			if held and held.kind == "bucket":
				held.set_value(value)
				InteractFX.float_text(self, "Sploosh!", 1.6)
				_gush()
				Events.notify("The bucket is full: %s. Pour it into a basin." % Enclosure.LABELS.get(value, value))
			elif player.get("carried") == null:
				give(player, "bucket", value)
				InteractFX.float_text(self, "Sploosh!", 1.6)
				_gush()
		"nook_store":
			if player.get("carried") == null:
				give(player, "nook", value)
		"pantry":
			if player.get("carried") == null and value in Enclosure.OPTIONS.food:
				give_food(player, value)


## Host: a food from the pantry into `player`'s hands: a fresh portion the
## crew gathered (Progress.pantry) when there is one, else ship's stores.
static func give_food(player: Node3D, value: String) -> CareItem:
	if player.get("carried") != null:
		Events.notify("Your hands are full.")
		return null
	var progress := player.get_tree().root.get_node_or_null("Progress")
	var fresh: bool = progress != null and progress.take_pantry(value)
	var item := give(player, "food", value)
	if item and fresh:
		item.fresh = true
		item.display_name = item.describe()
	return item


## Host: food put back at a pantry goes back into the fresh stock if it was fresh.
static func return_fresh(item: CareItem) -> void:
	if item == null or item.kind != "food" or not item.fresh:
		return
	var progress := item.get_tree().root.get_node_or_null("Progress")
	if progress:
		progress.add_pantry(item.value, 1)


## Shorter food names for the picker when "(3 fresh)" follows them.
const FRESH_SHORT := {"shellfish": "mussels and crabs", "sea_greens": "seaweed", "worms_grubs": "grubs and snails",
	"night_nectar": "night nectar", "whole_fish": "whole fish", "cloud_moss": "cloud moss", "insects": "insects and worms"}


## The food labels with the fresh portions waiting in the pantry
## ("berries (3 fresh)"), so the picker shows what was gathered.
static func fresh_labels(labels: Dictionary) -> Dictionary:
	var out := labels.duplicate()
	var progress: Node = Engine.get_main_loop().root.get_node_or_null("Progress") if Engine.get_main_loop() is SceneTree else null
	if progress == null:
		return out
	for food in progress.pantry:
		var n: int = progress.pantry_count(food)
		if n > 0:
			var short_name: String = FRESH_SHORT.get(food, labels.get(food, str(food).replace("_", " ")))
			out[food] = "%s (%d fresh)" % [short_name, n]
	return out


func _gush() -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("pump_gush", global_position)


## Host: put a new item in `player`'s hands.
static func give(player: Node3D, item_kind: String, value: String) -> CareItem:
	if player.get("carried") != null:
		Events.notify("Your hands are full.")
		return null
	var item := CareItemScript.make(item_kind, value)
	var ship := player.get_tree().get_first_node_in_group("ship") as Node3D
	var parent: Node = ship if ship and ship.is_aboard(player) else player.get_parent()
	parent.add_child(item)
	item.global_position = player.global_position
	player.call("pick_up", item)
	if item_kind == "food":
		Events.notify("You take %s. Put it in a feeding bowl." % item.describe())
	elif item_kind == "nook":
		Events.notify("You take the %s. Set it down at a pen's nook spot." % item.describe())
	elif item_kind == "bucket":
		Events.notify("A %s. Pour it into a pen's basin." % item.describe())
	elif item_kind == "broom":
		Events.notify(HudStyle.keys_plain("Broom in hand. Walk up to droppings in a pen and press {interact} to sweep."))
	return item


## What the archive and your notes say about this setting, for each patient.
static func hint_for(tree: SceneTree, setting: String, pen: Node3D = null) -> String:
	var lines: Array = []
	for c in tree.get_nodes_in_group("creature"):
		if c.get("enclosure") == null or (pen != null and c.get("enclosure") != pen):
			continue
		var id: String = c.species_id
		var need_id := SpeciesDB.need_for_setting(id, setting)
		if need_id == "":
			continue
		var who: String = c.species_short_name().capitalize()
		if Archive.knows(id, need_id):
			lines.append("%s - archive: %s" % [who, SpeciesDB.need(id, need_id).archive])
		elif Archive.has_note(id, need_id):
			lines.append("%s - your note: %s" % [who, SpeciesDB.need(id, need_id).clue])
		else:
			lines.append("%s - not known yet: watch one bathe in the wild, or check the notebook." % who if setting == "basin" else "%s - not known yet. Watch how it behaves, or look for clues." % who)
	if lines.is_empty():
		return HudStyle.keys_plain("Not sure? Press {open_archive} to read the archive and your field notes.")
	return "\n".join(lines)


## Round 5 video review (6.1 "Simplify the pantry"): what the archive already
## knows the current patient(s) want for `setting`: value -> short names
## ("puffin"). Patients are the pen's (when `pen` is given), else everyone in
## care; with none, the animal this machine's player carries. Only needs that
## are known (an archive entry) count, not field notes.
static func known_values(tree: SceneTree, setting: String, pen: Node3D = null) -> Dictionary:
	var patients: Array = []
	for c in tree.get_nodes_in_group("creature"):
		var e: Variant = c.get("enclosure")
		if e == null or (pen != null and e != pen) or int(c.get("state")) != 1:
			continue
		patients.append(c)
	if patients.is_empty():
		var net := tree.root.get_node_or_null("Net")
		var held := Held.of(net.local_player() if net else null)
		if held and held.is_in_group("creature"):
			patients.append(held)
	var archive := tree.root.get_node_or_null("Archive")
	var out := {}
	for c in patients:
		var id := str(c.get("species_id"))
		var need_id := SpeciesDB.need_for_setting(id, setting)
		# A field note counts too (round 8, B8: Wren's water line writes one).
		if need_id == "" or archive == null or not (archive.knows(id, need_id) or archive.has_note(id, need_id)):
			continue
		var v := str(SpeciesDB.need(id, need_id).get("value", ""))
		if v == "":
			continue
		var who: Array = out.get(v, [])
		var short_name: String = c.species_short_name() if c.has_method("species_short_name") else id
		if short_name not in who:
			who.append(short_name)
		out[v] = who
	return out


## Adds the known choices to a picker spec: "known" (values, in option order),
## "known_who" (value -> names) and "browse" (the button that shows the rest).
## The HUD shows only the known ones first when there are any.
static func with_known(spec: Dictionary, tree: SceneTree, setting: String, pen: Node3D = null) -> Dictionary:
	var known := known_values(tree, setting, pen)
	var order: Array = []
	for v in spec.get("options", []):
		if known.has(v):
			order.append(v)
	spec["known"] = order
	spec["known_who"] = known
	spec["browse"] = {"food": "Browse other foods", "basin": "Other kinds of water", "nook": "Other nook kits"}.get(setting, "Show everything")
	spec["kind"] = setting
	return spec


func _local_held() -> Node3D:
	var net := get_node_or_null("/root/Net")
	var p: Node3D = net.local_player() if net else null
	return Held.of(p) as Node3D if p else null


# --- Placeholder look --------------------------------------------------------------

func _build() -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var wood := _mat(Color(0.55, 0.38, 0.22))
	var brass := _mat(Color(0.85, 0.65, 0.28))
	match kind:
		"pump":
			box.size = Vector3(0.8, 1.3, 0.8)
			_mesh(_cyl(0.16, 0.2, 1.1), Vector3(0, 0.55, 0), brass)
			var spout := _mesh(_cyl(0.06, 0.06, 0.5), Vector3(0, 0.95, -0.25), brass)
			spout.rotation.x = PI / 2
			var lever := _mesh(_cyl(0.035, 0.035, 0.7), Vector3(0, 1.25, 0.2), wood)
			lever.rotation.x = -0.6
			_mesh(_box_mesh(Vector3(0.8, 0.12, 0.8)), Vector3(0, 0.06, 0), wood)
			# Little coloured taps hint that there are many kinds of water.
			var taps := [Color("87d9ef"), Color("19619b"), Color("6b4a2e"), Color("d59950")]
			for i in taps.size():
				var t := _mesh(SphereMesh.new(), Vector3(-0.3 + i * 0.2, 0.7, -0.22), _mat(taps[i]))
				t.scale = Vector3.ONE * 0.12
		"nook_store":
			box.size = Vector3(1.6, 1.4, 0.6)
			_mesh(_box_mesh(Vector3(1.6, 0.08, 0.6)), Vector3(0, 0.5, 0), wood)
			_mesh(_box_mesh(Vector3(1.6, 0.08, 0.6)), Vector3(0, 1.1, 0), wood)
			for x in [-0.78, 0.78]:
				_mesh(_box_mesh(Vector3(0.06, 1.4, 0.6)), Vector3(x, 0.7, 0), wood)
			var kits := [Color(0.85, 0.5, 0.15), Color(0.5, 0.5, 0.55), Color(0.95, 0.85, 0.75), Color(0.3, 0.2, 0.12), Color(0.55, 0.7, 0.3)]
			for i in kits.size():
				var k := _mesh(SphereMesh.new(), Vector3(-0.55 + i * 0.28, 0.66 + (i % 2) * 0.6, 0), _mat(kits[i]))
				k.scale = Vector3(0.22, 0.16, 0.22)
		"broom_rack":
			box.size = Vector3(0.9, 1.5, 0.3)
			_mesh(_box_mesh(Vector3(0.9, 0.1, 0.15)), Vector3(0, 1.3, 0), wood)
			for x in [-0.4, 0.4]:
				_mesh(_box_mesh(Vector3(0.08, 1.4, 0.08)), Vector3(x, 0.7, 0), wood)
			for x in [-0.15, 0.15]:
				_mesh(_cyl(0.025, 0.025, 1.1), Vector3(x, 0.75, 0.1), _mat(Color(0.6, 0.42, 0.25)))
				_mesh(_box_mesh(Vector3(0.2, 0.25, 0.08)), Vector3(x, 0.15, 0.1), _mat(Color(0.88, 0.75, 0.4)))
		"pantry":
			box.size = Vector3(0.9, 0.7, 0.9)
			_mesh(_box_mesh(Vector3(0.9, 0.7, 0.9)), Vector3(0, 0.35, 0), wood)
	shape.shape = box
	shape.position = Vector3(0, box.size.y * 0.5, 0)
	add_child(shape)
	# Art: the model from assets/care/<kind>.glb replaces the placeholder meshes.
	var art := CareArtScript.model(kind)
	if art:
		for c in get_children():
			if c is MeshInstance3D:
				c.free()
		art.name = "Visual"
		# Pump and rack are placed with their -Z side to the rail: turn the
		# model so the spout and brooms face the deck.
		if kind in ["pump", "broom_rack"]:
			art.rotation.y = PI
		add_child(art)
	var label := Label3D.new()
	label.text = NAMES.get(kind, "")
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 32
	label.outline_size = 8
	label.pixel_size = 0.004
	label.visibility_range_end = 10.0
	label.position = Vector3(0, box.size.y + 0.4, 0)
	add_child(label)


func _mesh(mesh: Mesh, at: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	add_child(m)
	return m


func _cyl(top: float, bottom: float, height: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	return c


func _box_mesh(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	return m
