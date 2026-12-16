class_name CareItem
extends Carryable
## Hands-on care things you carry around the ship: food (from a pantry
## crate), a bucket (filled at the pump), a nook item (from Nell's store) and
## a broom (for sweeping pens). Out on the islands: "junk" (wreckage from a
## damaged patch, value "<site id>|<look>", carried to the landing's salvage
## crate) and "seedling" (value = the plant, planted in a trampled patch);
## see scripts/world/restoration.gd.
##
## `kind` is "food", "bucket", "nook" or "broom"; `value` is the food, the
## bucket's fill ("" = empty) or the nook it makes. The look is placeholder
## meshes built in code (art request: real models with the same node names).
##
## Co-op: only the host creates, fills and uses items. Net section
## "care_items" (`net_list` / `net_apply`) sends every item's kind, value,
## carrier and place; clients rebuild theirs from it, like creatures.

const KINDS := ["food", "bucket", "nook", "broom", "junk", "seedling"]
## Food dropped on the deck and left alone goes stale and is tidied away
## after this many seconds (so the deck doesn't fill up with snacks).
const FOOD_LIFETIME := 240.0
## Buckets, brooms and nook kits left lying about are put away by the crew
## (back at the pump, rack or store) after this long.
const TIDY_TIME := 600.0

const FOOD_COLORS := {
	"fish": Color(0.75, 0.8, 0.85), "insects": Color(0.4, 0.3, 0.2), "berries": Color(0.75, 0.15, 0.35),
	"whole_fish": Color(0.55, 0.65, 0.75), "fresh_greens": Color(0.45, 0.8, 0.3), "lichen": Color(0.7, 0.75, 0.55),
	"shellfish": Color(0.3, 0.3, 0.45), "sea_greens": Color(0.2, 0.55, 0.35), "scraps": Color(0.7, 0.6, 0.45),
	"grain": Color(0.9, 0.78, 0.45), "nuts": Color(0.6, 0.4, 0.2), "worms_grubs": Color(0.85, 0.5, 0.5),
	"small_prey": Color(0.6, 0.55, 0.5), "milk_bottle": Color(0.98, 0.97, 0.92), "night_nectar": Color(0.6, 0.35, 0.85),
	"cloud_moss": Color(0.85, 0.9, 0.95), "sky_plankton": Color(0.55, 0.85, 1.0),
}
const NOOK_COLORS := {
	"burrow": Color(0.3, 0.2, 0.12), "leaves": Color(0.85, 0.5, 0.15), "high_branch": Color(0.5, 0.35, 0.2),
	"spare_shells": Color(0.95, 0.85, 0.75), "rock_ledge": Color(0.5, 0.5, 0.55), "rock_den": Color(0.4, 0.4, 0.45),
	"tree_hollow": Color(0.45, 0.3, 0.15), "tall_cover": Color(0.55, 0.7, 0.3), "ground_nest": Color(0.8, 0.72, 0.55),
	"sand_haulout": Color(0.92, 0.82, 0.55), "roof_eaves": Color(0.6, 0.3, 0.25), "basking_rock": Color(0.7, 0.55, 0.45),
	"boiler_nook": Color(0.75, 0.55, 0.25), "cloud_canopy": Color(0.9, 0.93, 1.0),
}

const CareArtScript := preload("res://scripts/art/care_art.gd")

static var _next_id: int = 1

@export var kind: String = "food"
@export var value: String = ""
## Food: gathered on an island (ForageDB) rather than from the ship's stores.
## A patient fed fresh food heals a little faster (Creature.FRESH_BONUS).
@export var fresh: bool = false

var net_id: int = 0
var _visual: Node3D
var _fill: MeshInstance3D
var _age: float = 0.0


## Host: a new item. Give it a parent afterwards (or hand it to a player).
static func make(item_kind: String, item_value: String) -> CareItem:
	var item := CareItem.new()
	item.kind = item_kind
	item.value = item_value
	item.net_id = _next_id
	_next_id += 1
	item.name = "CareItem%d" % item.net_id
	return item


## The colour of a basin fill (shared with the enclosure's basin water).
static func fill_color(fill: String) -> Color:
	match fill:
		"dust_bath": return Color("d59950")
		"snow_bank": return Color("e1f7ff")
		"mud_wallow": return Color("6b4a2e")
		"mist_spray": return Color("d4eef7")
		"shallow_dish", "fresh": return Color("87d9ef")
	return Color("19619b")


func _ready() -> void:
	super._ready()
	add_to_group("care_item")
	if net_id == 0:
		net_id = _next_id
		_next_id += 1
	_next_id = maxi(_next_id, net_id + 1)
	display_name = describe()
	_build()


## "a bucket of seawater", "sand eels", "a broom" ...
func describe() -> String:
	var labels: Dictionary = load("res://scripts/ship/enclosure.gd").LABELS
	match kind:
		"food":
			return ("fresh " if fresh else "") + str(labels.get(value, value)).replace("_", " ")
		"bucket":
			return "empty bucket" if value == "" else "bucket (%s)" % labels.get(value, value)
		"nook":
			return "nook kit (%s)" % labels.get(value, value)
		"broom":
			return "broom"
		"junk":
			return str(RestoreDB.JUNK.get(junk_look(), "piece of wreckage"))
		"seedling":
			return str(RestoreDB.PLANT_NAMES.get(value, "seedling"))
	return "thing"


## Junk: the damaged patch it came from ("" for anything else).
func junk_site() -> String:
	return value.get_slice("|", 0) if kind == "junk" else ""


func junk_look() -> String:
	return value.get_slice("|", 1) if kind == "junk" else ""


func get_prompt() -> String:
	match kind:
		"bucket":
			return "E: Pick up the " + describe() + ("  (fill it at the pump)" if value == "" else "")
		"broom":
			return "E: Pick up the broom (sweep pens with it)"
		"junk":
			# Round 8 (Romke couldn't tell what loose things were for): say it.
			return "E: Pick up the %s (take it to the salvage crate at the landing)" % describe()
		"seedling":
			return "E: Pick up the %s (plant it in the trampled patch)" % describe()
	return "E: Pick up " + describe()


## Host: change what it holds (bucket fill) and update the look.
func set_value(v: String) -> void:
	value = v
	display_name = describe()
	_update_look()


## Host: used up (put in a bowl, built into a nook). Gone from the hands.
func consume() -> void:
	var by := carrier
	if by and is_instance_valid(by) and by.get("carried") == self:
		by.set("carried", null)
		by.set("_drop_plan", {})
		if by.has_signal("put_down"):
			by.emit_signal("put_down", self)
	carrier = null
	remove_from_group("care_item")
	remove_from_group("interactable")
	queue_free()


func _process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	# Wreckage stays where it is put until it reaches the salvage crate.
	if kind == "junk":
		return
	_age = 0.0 if carrier != null else _age + delta
	if _age > (FOOD_LIFETIME if kind == "food" else TIDY_TIME):
		consume()


# --- Look (placeholder meshes) --------------------------------------------------

func _build() -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	match kind:
		"food":
			box.size = Vector3(0.45, 0.25, 0.45)
			_part(_cyl(0.22, 0.17, 0.1), Vector3(0, 0.05, 0), _mat(Color(0.7, 0.5, 0.28)))
			for i in 5:
				var a := TAU * i / 5.0
				var s := SphereMesh.new()
				s.radius = 0.07
				s.height = 0.12
				_part(s, Vector3(cos(a) * 0.09, 0.13, sin(a) * 0.09), _mat(FOOD_COLORS.get(value, Color(0.8, 0.6, 0.3))))
		"bucket":
			box.size = Vector3(0.45, 0.45, 0.45)
			_part(_cyl(0.2, 0.15, 0.36), Vector3(0, 0.18, 0), _mat(Color(0.55, 0.38, 0.22)))
			var band := _cyl(0.205, 0.2, 0.04)
			_part(band, Vector3(0, 0.3, 0), _mat(Color(0.8, 0.62, 0.3)))
			var handle := TorusMesh.new()
			handle.inner_radius = 0.17
			handle.outer_radius = 0.2
			var h := _part(handle, Vector3(0, 0.36, 0), _mat(Color(0.8, 0.62, 0.3)))
			h.rotation.x = PI / 2
			h.scale = Vector3(1, 1, 1)
			_fill = _part(_cyl(0.185, 0.185, 0.02), Vector3(0, 0.33, 0), _mat(Color.WHITE))
		"nook":
			box.size = Vector3(0.6, 0.4, 0.5)
			var crate := BoxMesh.new()
			crate.size = Vector3(0.55, 0.22, 0.45)
			_part(crate, Vector3(0, 0.11, 0), _mat(Color(0.62, 0.45, 0.25)))
			var heap := SphereMesh.new()
			heap.radius = 0.24
			heap.height = 0.28
			_part(heap, Vector3(0, 0.25, 0), _mat(NOOK_COLORS.get(value, Color(0.6, 0.5, 0.4))))
		"broom":
			box.size = Vector3(0.35, 0.2, 1.3)
			var stick := _part(_cyl(0.025, 0.025, 1.2), Vector3(0, 0.06, -0.15), _mat(Color(0.6, 0.42, 0.25)))
			stick.rotation.x = PI / 2
			var bristles := BoxMesh.new()
			bristles.size = Vector3(0.3, 0.08, 0.25)
			_part(bristles, Vector3(0, 0.05, 0.55), _mat(Color(0.88, 0.75, 0.4)))
		"junk":
			box.size = _build_junk(junk_look())
		"seedling":
			box.size = Vector3(0.35, 0.5, 0.35)
			_part(_cyl(0.13, 0.1, 0.18), Vector3(0, 0.09, 0), _mat(Color(0.62, 0.36, 0.22)))
			_part(_cyl(0.12, 0.12, 0.02), Vector3(0, 0.18, 0), _mat(Color(0.32, 0.22, 0.14)))
			var stem := _part(_cyl(0.012, 0.015, 0.22), Vector3(0, 0.29, 0), _mat(Color(0.35, 0.5, 0.22)))
			stem.name = "Stem"
			for i in 4:
				var leaf := SphereMesh.new()
				leaf.radius = 0.06
				leaf.height = 0.05
				var a := TAU * i / 4.0
				_part(leaf, Vector3(cos(a) * 0.06, 0.34 + i * 0.03, sin(a) * 0.06), _mat(Color(0.4, 0.68, 0.3)))
	shape.shape = box
	shape.position = Vector3(0, box.size.y * 0.5, 0)
	add_child(shape)
	_swap_in_model()
	_update_look()


## Art: replace the placeholder meshes with the model from assets/care/ if
## there is one (same size and origin, so the collision box still fits).
func _swap_in_model() -> void:
	if kind in ["junk", "seedling"]:
		return
	var file: String = {"food": "food_bowl", "bucket": "bucket", "nook": "nook_kit_" + value, "broom": "broom"}.get(kind, "")
	var art := CareArtScript.model(file) if file != "" else null
	if art == null:
		return
	for c in _visual.get_children():
		c.free()
	art.name = "Model"
	_visual.add_child(art)
	_fill = art.get_node_or_null("Fill") as MeshInstance3D
	if _fill:
		var water := StandardMaterial3D.new()
		water.roughness = 0.15
		_fill.material_override = water
	if kind == "food":
		CareArtScript.show_food(art, value, FOOD_COLORS.get(value, Color(0.8, 0.6, 0.3)))


## Placeholder wreckage; returns the collision box size.
func _build_junk(look: String) -> Vector3:
	var wood := _mat(Color(0.48, 0.36, 0.24))
	match look:
		"barrel":
			_part(_cyl(0.26, 0.26, 0.6), Vector3(0, 0.3, 0), wood)
			for y in [0.12, 0.48]:
				_part(_cyl(0.27, 0.27, 0.04), Vector3(0, y, 0), _mat(Color(0.35, 0.3, 0.28)))
			return Vector3(0.55, 0.6, 0.55)
		"rope":
			for i in 3:
				var t := TorusMesh.new()
				t.inner_radius = 0.16 - i * 0.03
				t.outer_radius = 0.24 - i * 0.03
				_part(t, Vector3(0.03 * i, 0.04 + i * 0.07, 0), _mat(Color(0.72, 0.62, 0.42)))
			return Vector3(0.5, 0.25, 0.5)
		"sail":
			var cloth := BoxMesh.new()
			cloth.size = Vector3(0.75, 0.12, 0.55)
			var c := _part(cloth, Vector3(0, 0.06, 0), _mat(Color(0.86, 0.82, 0.72)))
			c.rotation.y = 0.4
			var fold := BoxMesh.new()
			fold.size = Vector3(0.45, 0.1, 0.4)
			_part(fold, Vector3(0.1, 0.15, 0.05), _mat(Color(0.78, 0.72, 0.6)))
			return Vector3(0.75, 0.25, 0.6)
		"chain":
			for i in 5:
				var link := TorusMesh.new()
				link.inner_radius = 0.05
				link.outer_radius = 0.08
				var l := _part(link, Vector3(-0.3 + i * 0.13, 0.05, sin(i) * 0.08), _mat(Color(0.45, 0.32, 0.24)))
				l.rotation.x = PI / 2 if i % 2 == 0 else 0.0
			return Vector3(0.75, 0.15, 0.3)
		"plank":
			for i in 2:
				var b := BoxMesh.new()
				b.size = Vector3(0.9, 0.06, 0.18)
				var pl := _part(b, Vector3(0, 0.04 + i * 0.06, i * 0.1), wood)
				pl.rotation.y = 0.3 * i
			return Vector3(0.9, 0.15, 0.4)
	# A broken crate.
	var crate := BoxMesh.new()
	crate.size = Vector3(0.5, 0.4, 0.5)
	var cr := _part(crate, Vector3(0, 0.2, 0), wood)
	cr.rotation.z = 0.12
	var slat := BoxMesh.new()
	slat.size = Vector3(0.6, 0.05, 0.12)
	var s := _part(slat, Vector3(0.1, 0.43, 0.1), _mat(Color(0.56, 0.42, 0.28)))
	s.rotation.y = 0.7
	return Vector3(0.55, 0.45, 0.55)


func _update_look() -> void:
	if _fill:
		_fill.visible = value != ""
		(_fill.material_override as StandardMaterial3D).albedo_color = fill_color(value)


func on_picked_up(by: Node3D, carry_point: Node3D) -> void:
	super.on_picked_up(by, carry_point)
	# A broom is held upright, ready to sweep.
	if kind == "broom" and _visual:
		_visual.rotation.x = -1.1


func on_dropped(world: Node, spot: Vector3, facing_y: float) -> void:
	super.on_dropped(world, spot, facing_y)
	if _visual:
		_visual.rotation = Vector3.ZERO


func _part(mesh: Mesh, at: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	_visual.add_child(m)
	return m


func _cyl(top: float, bottom: float, height: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = height
	return c


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	return m


# --- Co-op ------------------------------------------------------------------------

## Host: one record per item: [id, kind, value, where, carrier peer, pos, yaw].
static func net_list(net: Node) -> Array:
	var tree := net.get_tree()
	var ship := tree.get_first_node_in_group("ship") as Node3D
	var out: Array = []
	for n in tree.get_nodes_in_group("care_item"):
		var it := n as CareItem
		if it == null or it.is_queued_for_deletion() or not it.is_inside_tree():
			continue
		var peer := 0
		if it.carrier != null and is_instance_valid(it.carrier):
			peer = it.carrier.get_multiplayer_authority()
		var where := "world"
		var pos := it.global_position
		var yaw := it.global_rotation.y
		if peer != 0:
			where = "carried"
		elif ship and it.get_parent() == ship:
			where = "ship"
			pos = it.position
			yaw = it.rotation.y
		out.append([it.net_id, it.kind, it.value, where, peer,
			[snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)], snappedf(yaw, 0.01), it.fresh])
	return out


## Client: make the items here match the host's list.
static func net_apply(net: Node, list: Array) -> void:
	var tree := net.get_tree()
	var world: Node = tree.current_scene
	var ship := tree.get_first_node_in_group("ship") as Node3D
	var mine: Dictionary = {}
	for n in tree.get_nodes_in_group("care_item"):
		var it := n as CareItem
		if it:
			mine[it.net_id] = it
	var keep: Dictionary = {}
	for r in list:
		var rec: Array = r
		var id := int(rec[0])
		var item_kind := str(rec[1])
		var it: CareItem = mine.get(id)
		if it != null and it.kind != item_kind:
			_net_remove(it)
			it = null
		keep[id] = true
		if it == null:
			it = CareItem.new()
			it.kind = item_kind
			it.value = str(rec[2])
			it.net_id = id
			it.name = "CareItem%d" % id
		if rec.size() > 7 and it.fresh != bool(rec[7]):
			it.fresh = bool(rec[7])
			it.display_name = it.describe()
		if it.value != str(rec[2]):
			it.set_value(str(rec[2]))
		var peer := int(rec[4])
		var p: Array = rec[5]
		var pos := Vector3(float(p[0]), float(p[1]), float(p[2]))
		if str(rec[3]) == "carried":
			var by: Node3D = net.call("player_for_peer", peer)
			if by == null:
				continue
			if not it.is_inside_tree():
				world.add_child(it)
			if it.carrier != by:
				_let_go(it)
				by.call("net_take", it)
		else:
			_let_go(it)
			var on_ship := str(rec[3]) == "ship" and ship != null
			it.net_place(ship if on_ship else world, pos, float(rec[6]), on_ship)
	for id in mine:
		if not keep.has(id) and is_instance_valid(mine[id]):
			_net_remove(mine[id])


static func _let_go(it: CareItem) -> void:
	var by: Node3D = it.carrier
	if by != null and is_instance_valid(by) and by.get("carried") == it:
		by.call("net_let_go")


static func _net_remove(it: CareItem) -> void:
	_let_go(it)
	it.remove_from_group("care_item")
	it.remove_from_group("interactable")
	it.queue_free()
