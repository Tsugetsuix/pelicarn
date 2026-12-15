class_name LookRock
extends Node
## Island rock: gives every island its own stone. Cliffs, banks and rock props are
## drawn by toon_surface.gdshader's `rock_face()` (strata bands with ledges and
## crevices, blocky joints, rain streaks, moss/scrub/snow on ledges, a wet band
## with algae at the sea) in the colours of the island's theme, set here per node
## as shader instance uniforms (rock_a, rock_b, rock_moss, rock_x). Looks only:
## no mesh, collision or position changes.
##
## Attached by day_night.gd; it paints the islands once they are built (one frame
## after the world is ready) and again a moment later for anything added late.
## Other code can paint a node it builds on an island with
## `LookRock.apply(node, LookRock.theme_of(island))`.
##
## To tune an island's stone, change its theme's line in PALETTES:
## [stone A, stone B, palette strength 0..1, band contrast 0..1.5, growth colour,
##  growth amount 0..1, strata per metre, sea waterline (0/1), cracks 0..1.5, block size].

const PALETTES := {
	# Hearthwater sea cliffs (Puffin Isle, Gullrock): warm cream limestone, sea-green moss.
	"cliffs": ["c2b59a", "8e8574", 0.9, 0.95, "728f48", 0.5, 0.72, 1.0, 1.0, 1.25],
	# Puffin Isle (v1 art pass, toward the concept pictures): soft grey stone with a
	# warm cast, turf growing on the ledges. Guesses. Round 6: growth 79ad45 -> 809a55
	# (the lime ledges read "fluorescent" in the video review).
	"puffin": ["aca8a0", "7e7a73", 0.9, 0.45, "809a55", 0.28, 0.45, 1.0, 1.4, 1.8],
	# Saltmere: honey sandstone, a little moss.
	"harbour": ["bfa47f", "8c7a66", 0.85, 0.8, "6c8f3e", 0.38, 0.9, 1.0, 1.0, 1.0],
	# Hollowwood / Bramble: dark mossy stone.
	"woodland": ["958a74", "6f6656", 0.85, 0.7, "4d7d2a", 0.85, 0.8, 1.0, 0.8, 1.1],
	# Reedmarsh: peat-brown banks, wet green growth.
	"marsh": ["7d6c53", "5a4e3e", 0.85, 0.6, "5f7f32", 0.7, 1.1, 1.0, 0.6, 0.9],
	# Coral Isles / Shell Cay: pale coral limestone, sparse dune grass.
	"reef": ["f0dcb8", "cfa98a", 0.85, 0.7, "86ad5c", 0.2, 0.8, 1.0, 0.7, 1.0],
	# Dune Spur / Redrock: rust and ochre bands, a little dry scrub.
	"badlands": ["b9653f", "dca673", 0.9, 1.0, "a09352", 0.1, 0.7, 1.0, 0.8, 1.4],
	# Eagle Crags / Frostbell: blue-grey granite, snow lying on the ledges.
	"peaks": ["c0c8d2", "97a1ae", 0.9, 0.8, "f3f7fb", 0.42, 0.55, 1.0, 1.0, 1.6],
	# Cloudreach: lilac stone with mint moss, no sea.
	"sky": ["a898c8", "75689a", 0.9, 0.9, "7cc68c", 0.45, 0.8, 0.0, 1.0, 1.1],
}
## Hand-made islands under the world root: node name -> theme.
const HAND := {"Island": "puffin", "BrambleIsle": "woodland", "ShellCay": "reef", "Redrock": "badlands",
	"Frostbell": "peaks"}

static var enabled := true


static func attach(world: Node) -> LookRock:
	var existing := world.get_node_or_null("LookRock") as LookRock
	if existing:
		return existing
	var lr := LookRock.new()
	lr.name = "LookRock"
	world.add_child(lr)
	return lr


func _ready() -> void:
	await get_tree().process_frame
	paint_world(get_parent())
	# Props some islands add a moment later (ambient life, deferred settling).
	await get_tree().create_timer(2.0).timeout
	paint_world(get_parent())


## Paints every island under the world root.
static func paint_world(world: Node) -> void:
	if world == null or not enabled:
		return
	for c in world.get_children():
		if HAND.has(String(c.name)):
			apply(c, HAND[String(c.name)])
	var wild := world.get_node_or_null("WildIslands")
	if wild:
		for island in wild.get_children():
			var th := theme_of(island)
			if th != "":
				apply(island, th)


## The rock theme of an island node ("" if unknown).
static func theme_of(island: Node) -> String:
	if island == null:
		return ""
	if HAND.has(String(island.name)):
		return HAND[String(island.name)]
	var t := island.get_node_or_null("Terrain")
	if t and t.get("theme") != null:
		return String(t.get("theme"))
	if island.get("theme") != null:
		return String(island.get("theme"))
	return ""


## Sets the island's rock palette on every mesh under `node` (instance uniforms;
## materials without them ignore it).
static func apply(node: Node, theme: String) -> void:
	var p: Array = PALETTES.get(theme, [])
	if p.is_empty() or node == null:
		return
	var a := Color(p[0]).srgb_to_linear()
	var b := Color(p[1]).srgb_to_linear()
	var m := Color(p[4]).srgb_to_linear()
	var va := Vector4(a.r, a.g, a.b, float(p[2]))
	var vb := Vector4(b.r, b.g, b.b, float(p[3]))
	var vm := Vector4(m.r, m.g, m.b, float(p[5]))
	var vx := Vector4(float(p[6]), float(p[7]), float(p[8]), float(p[9]))
	_paint(node, va, vb, vm, vx)


static func _paint(n: Node, va: Vector4, vb: Vector4, vm: Vector4, vx: Vector4) -> void:
	# Low sandy rims of the hand-made discs (Beach) stay sand.
	if n is GeometryInstance3D and not n.is_in_group("no_rock") and String(n.name) != "Beach":
		var g := n as GeometryInstance3D
		g.set_instance_shader_parameter("rock_a", va)
		g.set_instance_shader_parameter("rock_b", vb)
		g.set_instance_shader_parameter("rock_moss", vm)
		g.set_instance_shader_parameter("rock_x", vx)
	for c in n.get_children():
		# Creatures and people keep their own look.
		if c is CharacterBody3D or c.is_in_group("creature") or c.is_in_group("wildlife") or c.is_in_group("npc"):
			continue
		_paint(c, va, vb, vm, vx)
